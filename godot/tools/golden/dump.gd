extends SceneTree
## 금본 비교의 고도 쪽: 날마다의 상태를 한 줄씩 적음(설계 4장, 끝 기준 2). 웹 판 쪽은 dump_web.js.
##   godot --headless --no-header --path godot --script res://tools/golden/dump.gd -- --out=<폴더> [--zones=field] [--policies=diligent] [--seeds=0-9] [--days=84]
## 한 줄의 꼴은 dump_web.js 머리말. 둘을 tools/golden/diff.py로 견줌. 돌리는 차례는 tools/golden/README.md.

const Driver := preload("res://tools/golden/driver.gd")


func _initialize() -> void:
	var args := {}
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--") and a.contains("="):
			args[a.substr(2, a.find("=") - 2)] = a.substr(a.find("=") + 1)
	if not args.has("out"):
		printerr("--out=<폴더> 가 있어야 함")
		quit(2)
		return
	var zones: PackedStringArray = args.get("zones", "field,stream,forest,coast").split(",")
	var pols: PackedStringArray = args.get("policies", "diligent,light,idle").split(",")
	var seeds := _seeds(args.get("seeds", "0-9"))
	var days := int(args.get("days", "84"))
	var out_dir: String = args.out
	DirAccess.make_dir_recursive_absolute(out_dir)
	var dr := Driver.new()
	var t0 := Time.get_ticks_msec()
	for zid in zones:
		for p in pols:
			var lines := PackedStringArray()
			for seed in seeds:
				dr.run(zid, p, seed, days, false, func(d, res, st): lines.append(line(dr, zid, p, seed, d, res, st)))
			var f := FileAccess.open(out_dir.path_join(zid + "_" + p + ".jsonl"), FileAccess.WRITE)
			f.store_string("\n".join(lines) + "\n")
			f.close()
			print(zid, " ", p, " ", lines.size(), " 줄")
	print("고도 판 금본 %.1f초" % ((Time.get_ticks_msec() - t0) / 1000.0))
	quit(0)


static func _seeds(s: String) -> Array:
	var out := []
	for part in s.split(","):
		var ab := part.split("-")
		var a := int(ab[0])
		var b := int(ab[1]) if ab.size() > 1 else a
		for i in range(a, b + 1):
			out.append(i)
	return out


## 그날의 한 줄. 웹 판 dump_web.js의 line과 같은 꼴
static func line(dr, zid: String, policy: String, seed: int, d: int, res: String, st: Dictionary) -> String:
	var rules: Rules = dr.rules
	var z: Dictionary = dr.content.zone(zid)
	var n := rules.counts(zid)
	var sc := {}
	var ex := {}
	for sp in z.species:
		if sp.stub:
			continue
		sc[sp.id] = [Num.bits(rules.score(sp.id, n)), Num.bits(rules.stay_score(sp.id, n, zid)), rules.unknown_sp(sp.id, n)]
		ex[sp.id] = rules.explain(zid, sp.id, n)
	return Num.js_json({"z": zid, "p": policy, "s": seed, "d": d, "r": res, "st": st, "S": dr.store.S, "sc": sc, "ex": ex})
