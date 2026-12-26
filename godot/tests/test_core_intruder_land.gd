extends TestCase
## 불청객이 땅을 보고 옴(GD-46, core/intruder_land.gd): 치우침과 배, 끄면 전과 같음, 난수의 횟수, 까닭과 소식의 글, 저장의 꼴

const ZONES := ["stream", "forest", "coast"]
## 불청객이 좋아하지 않는 땅 하나씩
const PLAIN := {"stream": "riffle", "forest": "broadleaf", "coast": "channel"}


func _setup(on: bool) -> Dictionary:
	var c := Content.new()
	var st := Store.new(c, "user://test_intruder_land.json")
	st.disabled = true
	var rl := Rules.new(c, st, FieldModel.shared())
	var sim := Sim.new(c, st, rl)
	if on:
		sim.intruder_land = IntruderLand.new(c)
	st.reset()
	for z in c.zones:
		if st.S.z.has(z.id):
			st.S.z[z.id].open = true
	st.S.started = true
	st.S.today = Sim.fresh_today()
	return {"c": c, "st": st, "rl": rl, "sim": sim, "il": IntruderLand.new(c)}


## 땅의 수만 있는 판(37칸)
func _n(c: Content, zid: String, want: Dictionary) -> Dictionary:
	var n := {"cells": 37}
	for t in c.zone(zid).tiles:
		n[t.id] = float(want.get(t.id, 0))
	return n


## 칸 종류를 같은 수로
func _even(c: Content, zid: String) -> Dictionary:
	var ids: Array = c.zone(zid).tiles.filter(func(t): return not t.fixed and not t.decor).map(func(t): return t.id)
	var want := {}
	for i in 37:
		var id: String = ids[i % ids.size()]
		want[id] = want.get(id, 0) + 1
	return _n(c, zid, want)


## 판의 칸을 want 의 땅으로 채움
func _board(o: Dictionary, zid: String, want: Dictionary) -> void:
	var Z: Dictionary = o.st.S.z[zid]
	var list := []
	for t in want:
		for i in int(want[t]):
			list.append(t)
	var i := 0
	for k in Z.tiles:
		Z.tiles[k] = list[i % list.size()]
		i += 1


func _leaned(il: IntruderLand, zid: String) -> Dictionary:
	var want := {}
	var ids: Array = IntruderLand.liked_tiles(il.D.zones[zid])
	for i in 37:
		want[ids[i % ids.size()]] = want.get(ids[i % ids.size()], 0) + 1
	return want


func test_치우치면_더_자주_고르면_드물게() -> bool:
	var o := _setup(true)
	var il: IntruderLand = o.il
	ok(not il.has("field"), "들녘의 구경꾼은 그대로")
	for zid in ZONES:
		var even := _even(o.c, zid)
		var side := _n(o.c, zid, _leaned(il, zid))
		for n in [even, side, _n(o.c, zid, {})]:
			var l := il.lean(zid, n)
			eq(l.keys(), il.D.zones[zid].ids, zid + ": 불청객마다 하나씩")
			ok(l.values().all(func(v): return v >= 0.0 and v <= 1.0), zid + ": 치우침은 0~1")
			var f := il.factor(zid, n)
			ok(f >= 0.3 - 1e-9 and f <= 1.6 + 1e-9, zid + ": 배는 0.3~1.6")
		ok(il.factor(zid, side) > 2.0 * il.factor(zid, even), "%s: 한쪽으로 %.2f, 고르게 %.2f" % [zid, il.factor(zid, side), il.factor(zid, even)])
		ok(not il.is_high(zid, even) and il.is_high(zid, side), zid + ": 치우쳤을 때만 미리 알림")
		near(il.chance_factor(zid, side, false), 1.0, 1e-9, zid + ": 미리 알리지 않은 날은 전보다 자주 오지 않음")
	return true


func test_스위치를_끄면_전과_같음() -> bool:
	ok(IntruderLand.is_on(), "이 판은 켬")
	Cfg.override({"intruderLand": false})
	ok(not IntruderLand.is_on(), "config 하나로 끔")
	Cfg.reload()
	var o := _setup(false)
	_board(o, "stream", _leaned(o.il, "stream"))
	o.st.S.zone = "stream"
	var Z: Dictionary = o.st.S.z.stream
	Z.intruder = {"id": "bass", "days": 1}
	o.st.S.money = 50
	eq(o.sim.intruder_why("stream"), "", "까닭 줄이 없음")
	eq(o.sim.fix_intruder("stream").sub, "이웃이 다시 편히 지내요.", "걷어 낸 뒤의 글이 그대로")
	Z.hardCame = true
	for d in [3, 4]:
		o.st.S.day = d
		eq(o.sim.make_news().any(func(x): return x.id == "strange_fish"), d % 2 == 0, "미리 알리는 소식은 이틀마다")
	return true


## 같은 아침을 끈 판과 켠 판으로: 이웃, 흔적, 손님은 같고 불청객만 다름
func test_다른_것의_운은_바뀌지_않음() -> bool:
	var a := _setup(false)
	var b := _setup(true)
	var diff := 0
	for zid in ZONES:
		for seed in 60:
			var got := []
			for o in [a, b]:
				var Z: Dictionary = o.st.S.z[zid]
				_board(o, zid, _leaned(a.il, zid) if seed % 2 == 0 else {"riffle": 1, "bankwood": 1} if zid == "stream" else {o.c.zone(zid).base: 1})
				o.sim.hash_suffix = "#%d" % seed
				Z.hardCame = true
				Z.intruder = null
				o.sim.arrive(o.c.zone(zid))
				got.append([JSON.stringify([Z.here, Z.traces, Z.trash, Z.guest]), Z.intruder])
				if Z.intruder != null:
					eq(Z.intruder.keys(), ["id", "days"], "저장의 꼴이 그대로")
			eq(got[0][0], got[1][0], "%s %d: 이웃과 손님은 같음" % [zid, seed])
			if (got[0][1] == null) != (got[1][1] == null):
				diff += 1
	ok(diff > 0, "불청객이 오는 날은 달라짐(%d)" % diff)
	return true


func test_난수는_하나만_뽑음() -> bool:
	var o := _setup(true)
	for zid in ZONES:
		var r := Rng.new(7)
		var r2 := Rng.new(7)
		o.il.pick(zid, _even(o.c, zid), r)
		r2.pick([1, 2])
		eq(r.next(), r2.next(), zid + ": 다음 난수가 같음")
	return true


func test_까닭과_줄일_땅() -> bool:
	var o := _setup(true)
	for zid in ZONES:
		var il: IntruderLand = o.sim.intruder_land
		var Z: Dictionary = o.st.S.z[zid]
		o.st.S.zone = zid
		o.st.S.money = 50
		Z.hardCame = true
		_board(o, zid, _leaned(il, zid))
		var n: Dictionary = o.rl.counts(zid)
		var tiles := il.blame(zid, n)
		ok(tiles.size() in [1, 2] and tiles.all(func(t): return il.D.zones[zid].names.has(t)), zid + ": 탓할 땅이 있음")
		# 말한 대로 줄이면 정말 덜 옴
		var m := n.duplicate()
		for t in tiles:
			m[PLAIN[zid]] += m[t]
			m[t] = 0.0
		ok(il.skew(zid, m) < il.skew(zid, n), zid + ": 줄이면 치우침이 내려감")
		# 오기 전의 소식: 날마다, 줄일 땅과 함께
		for d in [3, 4]:
			o.st.S.day = d
			var w: Array = o.sim.make_news().filter(func(x): return x.id == Sim.WARN_NEWS[zid])
			ok(w.size() == 1 and w[0].text.contains("뽑아 주세요" if zid == "coast" else "줄이면"), zid + ": 미리 알리는 소식")
		# 온 날
		Z.intruder = {"id": il.D.zones[zid].ids[0], "days": 1}
		var why: String = o.sim.intruder_why(zid)
		ok(why == "펄이 넓어 번지기 쉬워요." if zid == "coast" else why.ends_with("많아 들어왔어요."), zid + ": " + why)
		ok(not o.sim.make_news().any(func(x): return x.id == Sim.WARN_NEWS[zid]), zid + ": 와 있으면 미리 알리지 않음")
		var said: Dictionary = o.sim.fix_intruder(zid)
		ok(said.ok and str(said.sub).ends_with("다행이에요." if zid == "coast" else "줄이면 덜 와요."), zid + ": " + str(said.sub))
		eq(o.sim.intruder_why(zid), "", "걷어 내면 까닭도 없음")
		# 고른 땅: 미리 알리지 않고, 와도 탓하지 않음
		var even := _even(o.c, zid)
		eq(il.blame(zid, even), [], zid + ": 고른 땅은 탓하지 않음")
		eq(il.why_text(zid, []), "이런 땅에도 가끔 들어와요.", zid + ": 탓할 땅이 없을 때")
		# 한 가지 땅만 넓어도 불청객이 좋아하는 땅이 아니면 더 오지 않음
		var plain: Dictionary = _n(o.c, zid, {PLAIN[zid]: 37})
		near(il.factor(zid, plain), float(il.D.zones[zid].min), 1e-9, zid + ": 좋아하지 않는 땅만 넓은 판")
	return true


## 들어온 뒤에 땅을 고쳐도 까닭은 들어온 아침의 땅
func test_까닭은_들어온_아침의_땅() -> bool:
	var o := _setup(true)
	var il: IntruderLand = o.sim.intruder_land
	_board(o, "forest", _leaned(il, "forest"))
	var Z: Dictionary = o.st.S.z.forest
	Z.intruder = {"id": "sika", "days": 1}
	il.came("forest", o.rl.counts("forest"), "sika", o.sim._day_no())
	var why: String = o.sim.intruder_why("forest")
	_board(o, "forest", {"broadleaf": 1, "conifer": 1, "valley": 1, "rock": 1})
	eq(o.sim.intruder_why("forest"), why, "그날 고쳐도 그대로")
	o.st.S.day += 1
	Z.intruder.days += 1
	eq(o.sim.intruder_why("forest"), why, "다음 날도 그대로")
	# 이어 하기(기억이 없음)면 지금 땅으로
	o.sim.intruder_land = IntruderLand.new(o.c)
	ok(o.sim.intruder_why("forest") != why and o.sim.intruder_why("forest") != "", "이어 하면 지금 땅으로 말함")
	return true
