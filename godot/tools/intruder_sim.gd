extends SceneTree
## 불청객이 땅을 보고 오는지의 모의(GD-46). 게임과 같은 모델을 꽂고, 스위치(config intruderLand)를 끈 판과 켠 판을 같은 씨앗으로 견줌.
##   godot --headless --no-header --path godot --script res://tools/intruder_sim.gd -- --zone=stream --policy=even --runs=200 [--days=84] [--from=0] [--out=/어디/한줄.json]
## 가꾸기: normal(균형 모의의 꾸준히), even(칸 종류를 같은 수로), lean(불청객이 좋아하는 땅만), random(아무렇게나)
## 구역, 가꾸기, 씨앗의 토막(--from)은 따로따로 함께 돌림. 한꺼번에: python3 godot/tools/intruder_sim.py. 불청객은 온 날 걷어 냄(tools/golden/driver.gd)

const Driver := preload("res://tools/golden/driver.gd")
## 한쪽으로 가꾸기가 늘리는 땅은 data/intruder_land.json 에서 w 가 0보다 큰 땅

var dr: Driver
var zid := "stream"
var policy := "even"
var _r: Rng


func _initialize() -> void:
	var runs := 200
	var days := 84
	var from := 0
	var stay := false
	var out := ""
	for a in OS.get_cmdline_user_args():
		var kv := a.trim_prefix("--").split("=")
		match kv[0]:
			"zone": zid = kv[1]
			"policy": policy = kv[1]
			"runs": runs = int(kv[1])
			"days": days = int(kv[1])
			"from": from = int(kv[1])
			"stay": stay = kv[1] == "1"
			"out": out = kv[1]
	dr = Driver.new()
	for z in dr.content.zones:
		if z.id != "field":
			dr.rules.set_model(z.id, Rules.load_model(z.id))
	var il := IntruderLand.new(dr.content)
	if policy != "normal":
		dr.at_night = func(d): _tend(d, il)
	var res := {"zone": zid, "policy": policy, "from": from, "runs": runs, "days": days}
	for on in [false, true]:
		dr.sim.intruder_land = il if on else null
		# --stay=1 이면 켠 판에 땅을 바꿔야 떠나는 규칙까지
		dr.sim.intruder_stay = IntruderStay.new(il) if on and stay else null
		var o := {"came": 0, "chance": 0, "settled": 0.0, "warn": 0, "who": {}, "days_in": 0, "blamed": 0}
		var skews := []
		var facs := []
		for i in range(from, from + runs):
			_r = Rng.new(i * 7919 + 13)
			var on_day := func(_d) -> bool:   # driver 의 until 자리(결산을 셈하지 않아 빠름)
				var Z: Dictionary = dr.store.S.z[zid]
				var n := dr.rules.counts(zid)
				skews.append(il.skew(zid, n))
				facs.append(il.factor(zid, n))
				if Num.truthy(Z.hardCame) and Z.here.size() > 0:
					o.chance += 1
				if Num.truthy(Z.intruder):
					o.days_in += 1
					if int(Z.intruder.days) == 1:
						o.came += 1
						o.who[Z.intruder.id] = o.who.get(Z.intruder.id, 0) + 1
						if on and not dr.sim.intruder_blame(zid).is_empty():
							o.blamed += 1
				if dr.store.S.today.news.any(func(x): return x.id == Sim.WARN_NEWS[zid]):
					o.warn += 1
				return false
			# 게임처럼 땅의 성격(core/land_learn.gd)을 넣음. 끈 판과 켠 판이 같은 성격
			dr.at_start = func(): LandLearn.ensure(dr.store.S, dr.content, hash("%s#%d" % [zid, i]))
			dr.run(zid, "diligent" if policy == "normal" else "idle", i, days, false, Callable(), on_day)
			for sp in dr.content.zone(zid).species:
				if float(dr.store.S.rec.get(sp.id, 0)) >= 3:
					o.settled += 1
		var N := float(runs)
		skews.sort()
		facs.sort()
		var qs := func(a: Array) -> Array: return [0.1, 0.25, 0.5, 0.75, 0.9].map(func(p): return snappedf(a[int(a.size() * p)], 0.01))
		res["on" if on else "off"] = {"came": o.came / N, "day_share": o.days_in / N / days, "per_chance": o.came / maxf(1.0, o.chance), "settled": o.settled / N,
			"warn_share": o.warn / N / days, "who": o.who, "blamed": o.blamed / maxf(1.0, o.came), "skew_q": qs.call(skews), "factor_q": qs.call(facs)}
	res["board"] = dr.rules.counts(zid)
	print(JSON.stringify(res))
	if out != "":
		var f := FileAccess.open(out, FileAccess.WRITE)
		f.store_string(JSON.stringify(res))
	quit(0)


func _tend(_d: int, il: IntruderLand) -> void:
	var z: Dictionary = dr.content.zone(zid)
	var Z: Dictionary = dr.store.S.z[zid]
	var ids: Array = z.tiles.filter(func(t): return not t.fixed and not t.decor).map(func(t): return t.id)
	for i in 3:
		var n := dr.rules.counts(zid)
		var to := ""
		var from := ""
		if policy == "random":
			to = ids[_r.index(ids.size())]
			from = ids[_r.index(ids.size())]
		else:
			var goal: Array = ids if policy == "even" else IntruderLand.liked_tiles(il.D.zones[zid])
			var can := goal.filter(func(t): return dr.sim.tile_cost(zid, t) <= float(dr.store.S.money))
			var src := ids if policy == "even" else ids.filter(func(t): return not t in goal)
			for t in can:
				if to == "" or float(n[t]) < float(n[to]):
					to = t
			for t in src:
				if from == "" or float(n[t]) > float(n[from]):
					from = t
			if to == "" or from == "" or (policy == "even" and float(n[from]) - float(n[to]) < 2.0):
				return
		var cells := []
		for k in Z.tiles:
			if Z.tiles[k] == from:
				cells.append(k)
		if cells.is_empty() or to == from:
			continue
		dr.sim.apply(zid, cells[_r.index(cells.size())], {"t": "tile", "id": to})
