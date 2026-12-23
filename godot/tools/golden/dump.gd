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
	return web_words(Num.js_json({"z": zid, "p": policy, "s": seed, "d": d, "r": res, "st": st, "S": dr.store.S, "sc": sc, "ex": ex}))


## 고도 판만 쉬운 말로 바꾼 글(GD-46)을 웹 판의 말로 되돌려 견줌. 숫자와 나머지 글은 그대로 견주어짐
const WEB_WORDS := {
	"예보는 그대로임": "가능성의 단계는 그대로임",
	" 잘 올 것 같아요. 그래도": " 올 가능성이 높아요. 그래도",
	"지켜보고 돌봄을 놓아": "지켜보고 돌봄 아이템을 놓아",
}


static func web_words(s: String) -> String:
	for k in WEB_WORDS:
		s = s.replace(k, WEB_WORDS[k])
	# "두루미 예보가 오름" -> "두루미가 올 가능성이 오름"
	var re := RegEx.create_from_string("(\\S) 예보가 (오름|내림|')")
	var out := ""
	var at := 0
	for m in re.search_all(s):
		out += s.substr(at, m.get_start() - at) + Text.josa(m.get_string(1), "이/가") + " 올 가능성이 " + m.get_string(2)
		at = m.get_end()
	return out + s.substr(at)
