extends SceneTree
## 불청객: 걷어 내기만 하는 사람과 땅을 바꾸는 사람을 견줌(GD-46, core/intruder_stay.gd). 서른 날, 1~6칸을 줄이면 떠나는 판에서 시작함.
##   godot --headless --no-header --path godot --script res://tools/intruder_stay_sim.gd -- --zone=stream --runs=200 [--from=0] [--days=30] [--set={"costMax":20}]
## 재는 것: days 불청객이 한때라도 있던 날, night 잠들 때까지 있던 날, fix 걷어 낸 값, land 땅을 바꾼 값, money 마지막 돈, broke 저녁 돈이 3 아래로 사흘 넘게 이어진 판

const Driver := preload("res://tools/golden/driver.gd")
const PLAIN := {"stream": "riffle", "forest": "broadleaf"}


func _initialize() -> void:
	var a := {"zone": "stream", "runs": "200", "from": "0", "days": "30", "set": "{}"}
	for x in OS.get_cmdline_user_args():
		var kv := x.trim_prefix("--").split("=", true, 1)
		a[kv[0]] = kv[1]
	var zid: String = a.zone
	var dr := Driver.new()
	for z in dr.content.zones:
		if z.id != "field":
			dr.rules.set_model(z.id, Rules.load_model(z.id))
	var il := IntruderLand.new(dr.content)
	il.D.stay.merge(JSON.parse_string(a.set), true)
	var stay := IntruderStay.new(il)
	dr.sim.intruder_land = il
	var res := {"zone": zid, "runs": int(a.runs), "from": int(a.from)}
	for who in ["off", "fix", "land"]:
		dr.sim.intruder_stay = null if who == "off" else stay
		var o := {"days": 0, "night": 0, "fix": 0.0, "land": 0.0, "money": 0.0, "broke": 0, "backs": 0, "low3": 0}
		for i in range(int(a.from), int(a.from) + int(a.runs)):
			var poor := [0, false]
			dr.at_start = func():
				LandLearn.ensure(dr.store.S, dr.content, hash("%s#%d" % [zid, i]))
				_board(dr, stay, zid, i)
			dr.fix_on = func() -> bool:
				var S: Dictionary = dr.store.S
				var Z: Dictionary = S.z[zid]
				o.days += 1
				if Z.get("intr") is Dictionary and Z.intr.news is Dictionary and Z.intr.news.what == "back" and int(Z.intruder.days) == 1:
					o.backs += 1
				var st := dr.sim.intruder_status(zid)
				if who == "land" and st in ["stay", "leaving"]:
					if st == "stay":
						var p: Dictionary = stay.plan(zid, dr.rules.counts(zid), str(Z.intruder.id))
						for t in p:
							for k in int(p[t]):
								var cells: Array = Z.tiles.keys().filter(func(c): return Z.tiles[c] == t)
								if dr.sim.apply(zid, cells[0], {"t": "tile", "id": PLAIN[zid]}).get("ok", false):
									o.land += dr.sim.tile_cost(zid, PLAIN[zid])   # 헐어서 돌려받은 돈은 빼지 않음
					return false
				var c := dr.sim.intruder_cost(zid)
				if float(S.money) >= c:
					o.fix += c
				return true
			dr.at_night = func(_d):
				var S: Dictionary = dr.store.S
				if Num.truthy(S.z[zid].intruder):
					o.night += 1
				poor[0] = poor[0] + 1 if float(S.money) < 3.0 else 0
				if poor[0] >= 3:
					poor[1] = true
				if float(S.money) < 3.0:
					o.low3 += 1
			dr.run(zid, "idle", i, int(a.days), false)
			o.money += float(dr.store.S.money)
			if poor[1]:
				o.broke += 1
		for k in ["days", "night", "fix", "land", "money", "backs", "low3"]:
			o[k] = o[k] / float(a.runs)
		res[who] = o
	for k in ["at_start", "fix_on", "at_night"]:
		dr.set(k, Callable())
	print(JSON.stringify(res))
	quit(0)


## 불청객이 좋아하는 땅이 많고, 그 구역의 어느 불청객이든 1~6칸을 줄이면 떠나는 판
func _board(dr: Driver, stay: IntruderStay, zid: String, i: int) -> void:
	var r := Rng.new(i * 104729 + 7)
	var Z: Dictionary = dr.store.S.z[zid]
	Z.hardCame = true
	var liked: Array = stay.il.D.zones[zid].names.keys()
	var plain: Array = dr.content.zone(zid).paintTiles.map(func(t): return t.id).filter(func(t): return not t in liked)
	var keys: Array = Z.tiles.keys()
	for tries in 500:
		var list := []
		for t in liked:
			for k in r.index(16):
				list.append(t)
		if list.size() > keys.size() - 6:
			continue
		while list.size() < keys.size():
			list.append(plain[r.index(plain.size())])
		for k in keys.size():
			Z.tiles[keys[k]] = list[k]
		var n := dr.rules.counts(zid)
		if stay.il.D.zones[zid].ids.all(func(id):
			var p = stay.plan(zid, n, id)
			return p is Dictionary and not p.is_empty()):
			return
	push_error("판을 못 만듦")
