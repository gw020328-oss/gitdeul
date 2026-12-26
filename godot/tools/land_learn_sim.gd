extends SceneTree
## 내 땅을 배우는 예보(core/land_learn.gd)의 모의. 화면 없이 규칙만 돌림. 모의 속 사람은 tools/golden/driver.gd.
##   godot --headless --no-header --path godot --script res://tools/land_learn_sim.gd -- --zone=field --from=0 --n=250 --policy=light --out=/자리/field.jsonl
## 저장 하나가 한 줄(JSON). 같은 씨앗으로 성격이 없는 판도 함께 돌려 하루에 오는 이웃 수를 견줌.
##   loss0, loss1: 살펴본 날 7번 뒤의 날들에 이웃이 오는지의 로그 손실(예보 그대로, 7번까지 배운 대로 굳힘)을 더한 값. m: 그 수
##   first: 처음 말한 것 [종, 말한 쪽, 참 치우침, 날]. daily: 날마다 떠 있던 표시 [맞음, 틀림]. last: 마지막 날의 표시 [맞음, 틀림]
##   on, off: 하루에 온 이웃 수의 더한 값(성격 있음, 없음)
## --sure=0.9 처럼 말하는 문턱을 바꿔 봄(파일은 그대로)
## 표로 모으기: tools/land_learn_table.py

const Driver := preload("res://tools/golden/driver.gd")
const DAYS := 30
const LOOKS := 7


func _initialize() -> void:
	var a := {"zone": "field", "from": "0", "n": "20", "policy": "light", "out": "", "sure": ""}
	for s in OS.get_cmdline_user_args():
		var kv := s.trim_prefix("--").split("=")
		a[kv[0]] = kv[1]
	LandLearn.test_on = 1
	if a.sure != "":
		Cfg.override({"landLearn": {"sure": float(a.sure)}})
	var dr := Driver.new()
	var f := FileAccess.open(a.out, FileAccess.WRITE)
	for i in range(int(a["from"]), int(a["from"]) + int(a.n)):
		f.store_line(JSON.stringify(_one(dr, a.zone, a.policy, i)))
	f.close()
	quit(0)


func _one(dr: Object, zid: String, policy: String, i: int) -> Dictionary:
	var out := {"zone": zid, "i": i, "loss0": 0.0, "loss1": 0.0, "m": 0, "first": [], "daily": [0, 0], "last": [0, 0], "on": 0, "off": 0}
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
		if d == DAYS:
			out.last = [0, 0]
		for sp in species:
			var dir := int(LandLearn.said(S, sp).dir)
			if dir == 0:
				continue
			var b := LandLearn.bias_of(S, sp.id)
			var wrong := 0 if b * dir > 0.0 else 1
			out.daily[wrong] += 1
			if d == DAYS:
				out.last[wrong] += 1
			if not st.seen.has([sp.id, dir]):
				st.seen[[sp.id, dir]] = 1
				out.first.append([sp.id, dir, b, d])
		if L.look.has(zid):
			st.looks += 1
	dr.run(zid, policy, i, DAYS, false)
	dr.at_start = Callable()
	dr.at_night = func(_d): out.off += dr.store.S.z[zid].here.size()
	dr.run(zid, policy, i, DAYS, false)
	dr.at_night = Callable()
	dr.look_on = Callable()
	return out
