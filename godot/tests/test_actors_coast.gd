extends TestCase
## 바닷가 이웃의 움직임(G6): 게의 구멍과 숨기, 물범의 눕기와 물로 달아남, 갯벌 새의 물때 따라 자리 옮김과 먹는 법.
## 대역 땅의 갯벌(z 18 이상, z 25 쯤부터 바다)에서 화면 없이 돎.

const U := 2.7
const DT := 0.1
const NOBODY := {"on": false}


func _rig() -> ActorsRoot:
	Game.new_game("", "")
	var root := ActorsRoot.new()
	root.anim_enabled = false
	root.throttle = false
	root.land = ActorLand.new(ActorsFakeWorld.new())
	add_node(root)
	return root


func _P(x: float, z: float, still: float = 0.0, fast: bool = false) -> Dictionary:
	return {"on": true, "x": x, "z": z, "still": still, "fast": fast, "hide": false, "k": 1.0}


func _put(root: ActorsRoot, sp: String, kind: String, stage: int, at: Vector2, i: int = 0) -> Actor:
	var a := root.spawn_one(sp, kind, ActorCfg.move_of(sp, kind), "0,0", i, stage)
	a.p = at
	a.home = at
	a.spot = at
	a.tgt = at
	return a


func test_움직임_표() -> bool:
	for sp in ["ghostcrab", "fiddler", "sandbubbler", "mudcrab"]:
		eq(ActorCfg.move_of(sp, "crab"), "burrower", sp + " 는 구멍으로 숨음")
	eq(ActorCfg.move_of("seal", "mammal"), "lounger", "물범은 누워 쉼(웹 판 그대로)")
	for sp in ["spoonbill", "heron", "spoonbillsandpiper"]:
		eq(ActorCfg.move_of(sp, "bird"), "shore", sp + " 는 갯벌의 새")
	return true


func test_게는_구멍_가까이에서_먹고_옆으로_걸음() -> bool:
	var root := _rig()
	var c := _put(root, "fiddler", "crab", 2, Vector2(0, 20))
	var states := {}
	var far := 0.0
	var sideways := false
	for t in 6000:
		root.update(DT, NOBODY)
		states[c.state] = true
		far = maxf(far, c.p.distance_to(c.spot))
		if c.state == "scuttle":
			var e := c.tgt - c.p
			if e.length() > 0.05:
				var diff := absf(wrapf(c.yaw - (atan2(e.x, e.y) + PI / 2.0), -PI, PI))
				sideways = sideways or diff < 0.6
	ok(states.has("feed") and states.has("scuttle"), "먹고 걸음")
	ok(states.has("claw"), "농게는 가끔 집게를 흔듦")
	ok(far <= 0.33 * U + 0.1, "구멍 가까이에서만 다님 (가장 먼 %.2fm)" % far)
	ok(sideways, "옆으로 걸음(몸이 가는 쪽의 직각)")
	var s := _put(root, "sandbubbler", "crab", 2, Vector2(2, 20))
	var sstates := {}
	for t in 3000:
		root.update(DT, NOBODY)
		sstates[s.state] = true
	ok(not sstates.has("claw"), "엽낭게는 집게를 흔들지 않음")
	return true


func test_게는_사람이_오면_구멍으로_숨고_조용하면_나옴() -> bool:
	var root := _rig()
	var c := _put(root, "mudcrab", "crab", 2, Vector2(0, 20))
	var hole := c.spot
	c.p = hole + Vector2(0.4, 0.0)  # 구멍에서 조금 떨어져 있음
	c.state = "feed"
	c.t = 100.0
	var P := _P(c.p.x, c.p.y - 1.5)  # 1.5m. 달아나는 거리 2.3*0.7=1.6m 안
	root.update(DT, P)
	eq(c.state, "hide", "구멍으로 달려감")
	var guard := 0
	while not c.gone and guard < 100:
		root.update(DT, P)
		guard += 1
	ok(c.gone and not c.visible, "구멍에 들어가 안 보임")
	ok(c.p.distance_to(hole) < 0.2, "구멍에서 사라짐")
	var quiet := _P(hole.x, hole.y - 12.0, 5.0)
	var t := 0.0
	while c.gone and t < 30.0:
		root.update(DT, quiet)
		t += DT
	ok(not c.gone and c.visible, "조용하면 구멍에서 나옴 (%.1f초)" % t)
	ok(t >= 7.0 and t <= 10.0, "14초의 0.6배쯤 (%.1f초)" % t)
	ok(c.p.distance_to(hole) < 0.2, "나온 자리가 구멍")
	return true


func test_물범은_누워_쉬고_사람이_오면_고개를_듦() -> bool:
	var root := _rig()
	var s := _put(root, "seal", "mammal", 2, Vector2(0, 22))
	var states := {}
	var modes := {}
	for t in 6000:
		root.update(DT, NOBODY)
		states[s.state] = true
		modes[s.mode] = true
	ok(states.has("rest") and states.has("scan"), "누워 쉬다 가끔 고개를 듦")
	ok(modes.has("rest") and modes.has("alert"), "몸짓 rest, alert")
	s.state = "rest"
	s.t = 100.0
	root.update(DT, _P(s.p.x, s.p.y - 4.0))  # 알아채는 거리 1.35*1.3*2.7=4.7m 안
	eq(s.state, "alert", "고개를 들어 바라봄")
	return true


func test_물범은_가까이_가면_물로_기어가_사라지고_조용하면_돌아와_다시_누움() -> bool:
	var root := _rig()
	var s := _put(root, "seal", "mammal", 2, Vector2(0, 22))  # 물(z 25 쯤)까지 3m
	var rest_spot := s.p
	s.state = "rest"
	s.t = 100.0
	var P := _P(0.0, 20.5)  # 사람이 물 반대쪽 1.5m
	root.update(DT, P)
	eq(s.state, "flee", "물로 달아남")
	var guard := 0
	while not s.gone and guard < 400:
		root.update(DT, P)
		guard += 1
	ok(s.gone and not s.visible, "물에 들어가 사라짐")
	ok(s.spot.y > 24.5, "물 쪽으로 갔음 (z %.1f)" % s.spot.y)
	var quiet := _P(0.0, 5.0, 5.0)
	var t := 0.0
	while s.gone and t < 60.0:
		root.update(DT, quiet)
		t += DT
	ok(not s.gone, "조용하면 나옴 (%.1f초)" % t)
	ok(t >= 18.0 and t <= 24.0, "14초의 1.5배쯤 (%.1f초)" % t)
	ok(s.land.is_water(s.p.x, s.p.y, 0.03 * U), "물에서 나옴")
	for i in 600:
		root.update(DT, quiet)
	ok(s.p.distance_to(rest_spot) < 0.5, "누웠던 자리로 돌아옴 (%.1fm)" % s.p.distance_to(rest_spot))
	ok(s.state in ["rest", "idle", "scan"], "다시 누움 (%s)" % s.state)
	return true


func test_갯벌_새는_물때에_따라_먹는_자리를_옮김() -> bool:
	var root := _rig()
	var low := _put(root, "spoonbill", "bird", 2, Vector2(0, 21))
	var high := _put(root, "spoonbill", "bird", 2, Vector2(3, 21), 1)
	var tide := {"v": 0.0}
	low.land.tide_fn = func() -> float: return tide.v
	for t in 600:
		root.update(DT, NOBODY)
	var d_low := low.land.water_distance(low.home, 14.0)
	tide.v = 1.0
	for t in 2000:
		root.update(DT, NOBODY)
	var d_high := high.land.water_distance(high.home, 14.0)
	ok(d_low <= 3.5, "썰물에는 물가 가까이 (%.1fm)" % d_low)
	ok(d_high >= 6.0, "밀물에는 물에서 떨어진 높은 곳 (%.1fm)" % d_high)
	var moved := high.p.distance_to(high.land.nearest_water(high.p, 14.0))
	ok(moved >= 4.0, "몸도 그쪽으로 옮김 (물까지 %.1fm)" % moved)
	return true


func test_물때_어림은_바닷가_계획과_같음() -> bool:
	var root := _rig()
	Game.state.day = 1
	Game.state.clock = 168.0
	near(root.land.tide_level(), 0.0, 1e-6, "첫날 한낮(0.4)은 썰물")
	Game.state.clock = 168.0 + 140.0
	near(root.land.tide_level(), 1.0, 1e-6, "그로부터 140초 뒤는 밀물")
	Game.state.day = 2
	Game.state.clock = 0.0 + 28.0  # 둘째 날 새벽(0.067): 첫날 시작에서 448초 -> 썰물
	near(root.land.tide_level(), 0.0, 1e-3, "둘째 날 새벽은 썰물")
	return true


func test_먹는_법이_종마다_다름() -> bool:
	var root := _rig()
	var heron := _put(root, "heron", "bird", 2, Vector2(0, 21))
	var spoon := _put(root, "spoonbill", "bird", 2, Vector2(4, 21))
	var sand := _put(root, "spoonbillsandpiper", "bird", 2, Vector2(-4, 21))
	var hs := {}
	var ss := {}
	var ms := {}
	var hold := 0
	var cur := 0
	var dash_run := 0
	var dash_stop := 0
	var last := sand.p
	for t in 8000:
		root.update(DT, NOBODY)
		hs[heron.state] = true
		ss[spoon.state] = true
		if spoon.state == "sweep":
			ms[spoon.mode] = true
		if heron.state == "stalk":
			cur += 1
			hold = maxi(hold, cur)
		else:
			cur = 0
		if sand.state == "stroll":
			if sand.p.distance_to(last) > 1e-4:
				dash_run += 1
			else:
				dash_stop += 1
		last = sand.p
	ok(hs.has("stalk") and hs.has("strike"), "왜가리는 오래 서서 노리다 찌름")
	ok(hold >= 80, "노리는 시간이 길다 (가장 긴 %.1f초)" % (hold * DT))
	ok(ss.has("sweep") and ms.has("move") and ms.has("feed"), "저어새는 걸으며 부리를 저음")
	ok(dash_run > 100 and dash_stop > 100, "도요는 달리다 멈춤 (달림 %d, 멈춤 %d)" % [dash_run, dash_stop])
	return true


func test_갯벌_새는_다가가면_날아오름() -> bool:
	var root := _rig()
	var h := _put(root, "heron", "bird", 2, Vector2(0, 21))
	h.state = "stalk"
	h.t = 100.0
	root.update(DT, _P(0.0, 19.0))  # 2m. 달아나는 거리 2.3m 안
	eq(h.state, "fly", "날아오름")
	return true
