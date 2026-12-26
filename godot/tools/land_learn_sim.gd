extends SceneTree
## 내 땅을 배우는 예보(core/land_learn.gd)의 모의. 화면 없이 규칙만 돌림. 모의 속 사람은 tools/golden/driver.gd.
##   godot --headless --no-header --path godot --script res://tools/land_learn_sim.gd -- --zone=field --from=0 --n=250 --policy=light --out=/자리/field.jsonl
## 저장과 크기 하나가 한 줄(JSON). v는 표준편차/가장 큰 치우침/뚜렷한 이웃의 몫. 같은 씨앗으로 성격이 없는 판도 함께 돌려 하루에 오는 이웃 수를 견줌.
##   loss0, loss1: 살펴본 날 7번 뒤의 날들에 이웃이 오는지의 로그 손실(예보 그대로, 7번까지 배운 대로 굳힘)을 더한 값. m: 그 수
## 아래 셋은 말하는 문턱마다(열쇠가 문턱).
##   first: 처음 말한 것 [종, 말한 쪽, 참 치우침, 날]. daily: 날마다 떠 있던 표시 [맞음, 틀림]. last: 마지막 날의 표시 [맞음, 틀림]
##   on, off: 하루에 온 이웃 수의 더한 값(성격 있음, 없음)
## --sure=0.8,0.9 말하는 문턱을 여럿, --sizes=0.8/2.5/0.3,1.2/3.5/0.5 성격의 크기(sd/max/strongShare)를 여럿 견줌. 파일은 그대로임
## 표로 모으기: tools/land_learn_table.py

const Driver := preload("res://tools/golden/driver.gd")
const DAYS := 30
const LOOKS := 7


func _initialize() -> void:
	var a := {"zone": "field", "from": "0", "n": "20", "policy": "light", "out": "", "sure": "", "sizes": ""}
	for s in OS.get_cmdline_user_args():
		var kv := s.trim_prefix("--").split("=")
		a[kv[0]] = kv[1]
	LandLearn.test_on = 1
	var c := LandLearn.cfg()
	var sures: PackedStringArray = str(a.sure if a.sure != "" else c.sure).split(",")
	var sizes: PackedStringArray = str(a.sizes if a.sizes != "" else "%s/%s/%s" % [c.sd, c.max, c.strongShare]).split(",")
	var dr := Driver.new()
	var f := FileAccess.open(a.out, FileAccess.WRITE)
	for i in range(int(a["from"]), int(a["from"]) + int(a.n)):
		# 성격이 없는 판은 크기와 상관없으니 한 번만
		var off := [0]
		dr.look_on = func(d): return d % 2 == 1
		dr.at_night = func(_d): off[0] += dr.store.S.z[a.zone].here.size()
		dr.run(a.zone, a.policy, i, DAYS, false)
		for v in sizes:
			var sm := v.split("/")
			Cfg.override({"landLearn": {"sd": float(sm[0]), "max": float(sm[1]), "strongShare": float(sm[2]), "sure": 0.0}})
			var o := _one(dr, a.zone, a.policy, i, sures)
			o.v = v
			o.off = off[0]
			f.store_line(JSON.stringify(o))
	f.close()
	quit(0)


func _one(dr: Object, zid: String, policy: String, i: int, sures: PackedStringArray) -> Dictionary:
	var out := {"zone": zid, "i": i, "loss0": 0.0, "loss1": 0.0, "m": 0, "first": {}, "daily": {}, "last": {}, "on": 0, "off": 0}
	for t in sures:
		out.first[t] = []
		out.daily[t] = [0, 0]
		out.last[t] = [0, 0]
	var species: Array = dr.content.zone(zid).species.filter(func(s): return not s.stub)
	var st := {"looks": 0, "table": {}, "seen": {}}
	dr.look_on = func(d): return d % 2 == 1
	dr.at_start = func(): LandLearn.ensure(dr.store.S, dr.content, hash("%s#%d" % [zid, i]))
	dr.at_night = func(d):
		var S: Dictionary = dr.store.S
		var L: Dictionary = S.land
		out.on += S.z[zid].here.size()
		if st.looks >= LOOKS:
			if st.table.is_empty():
				for sp in species:
					st.table[sp.id] = range(3).map(func(lv): return LandLearn.learned_p(S, sp, lv))
			var today: Dictionary = L.day.get(zid, {})
			for sp in species:
				if today.has(sp.id):
					var lv := int(today[sp.id][0])
					var came := int(today[sp.id][1]) == 1
					var p0 := float(dr.CFG.arriveP[sp.tier][lv])
					var p1 := float(st.table[sp.id][lv])
					out.loss0 -= log(p0 if came else 1.0 - p0)
					out.loss1 -= log(p1 if came else 1.0 - p1)
					out.m += 1
		# 문턱을 0으로 두고 한 번 셈한 뒤 문턱마다 거름
		for sp in species:
			var said := LandLearn.said(S, sp)
			var dir := int(said.dir)
			if dir == 0:
				continue
			var b := LandLearn.bias_of(S, sp.id)
			var wrong := 0 if b * dir > 0.0 else 1
			for t in sures:
				if said.sure < float(t):
					continue
				out.daily[t][wrong] += 1
				if d == DAYS:
					out.last[t][wrong] += 1
				if not st.seen.has([t, sp.id, dir]):
					st.seen[[t, sp.id, dir]] = 1
					out.first[t].append([sp.id, dir, b, d])
		if L.look.has(zid):
			st.looks += 1
	dr.run(zid, policy, i, DAYS, false)
	dr.at_start = Callable()
	dr.at_night = Callable()
	dr.look_on = Callable()
	return out
