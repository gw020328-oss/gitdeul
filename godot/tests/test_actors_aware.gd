extends TestCase
## 사람을 알아채는 것(G6): 정한 거리에서 경계하고, 더 다가오면 물러나거나 날아감. 4초 서 있으면 경계를 품,
## 길 위에서는 0.6배, 탐조대 안에서는 알아채지 않음, 뛰면 더 멀리서 알아챔. 숫자는 웹 판 config.js 의 것 그대로(땅 단위 x 2.7).
## 대역 땅(actors/dev/actors_fake_world.gd)에서 화면 없이 돎.

const U := 2.7
const DT := 0.05
const POND := Vector2(12.0, 0.0)


func _rig() -> ActorsRoot:
	Game.new_game("", "")
	var root := ActorsRoot.new()
	root.anim_enabled = false
	root.throttle = false
	root.land = ActorLand.new(ActorsFakeWorld.new())
	add_node(root)
	return root


## 이웃 하나를 at 에 세우고 먹는 중으로 둠
func _put(root: ActorsRoot, sp: String, kind: String, mv: String, stage: int, at: Vector2, i: int = 1) -> Actor:
	var a := root.spawn_one(sp, kind, mv, "0,0", i, stage)
	a.p = at
	a.home = at
	a.spot = at
	a.tgt = at
	return a


func _P(x: float, z: float = 0.0, still: float = 0.0, fast: bool = false, hide: bool = false, k: float = 1.0) -> Dictionary:
	return {"on": true, "x": x, "z": z, "still": still, "fast": fast, "hide": hide, "k": k}


## 사람이 at 에서 dist 떨어진 곳(+x 쪽)에 있을 때 한 번 셈한 뒤의 이웃. 늘 같은 처음에서 시작함
func _probe(a: Actor, dist: float, P: Dictionary) -> String:
	var at := a.spot
	a.gone = false
	a.visible = true
	a.p = at
	a.state = "feed"
	a.t = 100.0
	a.calm = 0.0
	a.alt = 0.0
	a.base_y = NAN
	a.fly = {}
	var p := P.duplicate()
	p.x = at.x + dist
	p.z = at.y
	a.tick(DT, p)
	return a.state


## 사람이 멀리서(10m 밖) 다가올 때, 이웃이 want 상태가 되는 첫 거리(0.01m 단위로 좁힘)
func _edge(a: Actor, want: String, P: Dictionary) -> float:
	var lo := 0.0
	var hi := 14.0
	for n in 30:
		var mid := (lo + hi) / 2.0
		if _probe(a, mid, P) == want:
			lo = mid
		else:
			hi = mid
	return lo


## 사람이 멀리서 다가올 때, 이웃이 먹이 찾기(feed)를 멈추고 무언가 하는 첫 거리
func _first_reaction(a: Actor, P: Dictionary) -> float:
	var lo := 0.0
	var hi := 14.0
	for n in 30:
		var mid := (lo + hi) / 2.0
		if _probe(a, mid, P) != "feed":
			lo = mid
		else:
			hi = mid
	return hi


func test_걷는_새는_정한_거리에서_경계하고_더_다가오면_물러남() -> bool:
	var root := _rig()
	var a := _put(root, "crane", "bird", "walker", 2, Vector2(2, 0))  # 머묾은 wary 1.0
	near(a.wary, 1.0, 1e-9, "머묾의 배율")
	eq(_probe(a, 4.0, _P(0)), "feed", "알아채는 거리(3.645m) 밖이면 먹이 찾기")
	eq(_probe(a, 3.5, _P(0)), "alert", "3.5m 에서는 경계")
	eq(_probe(a, 2.5, _P(0)), "alert", "물러나는 거리(2.295m) 밖은 경계만")
	eq(_probe(a, 2.2, _P(0)), "away", "2.2m 에서는 물러남")
	near(_edge(a, "alert", _P(0)), 1.35 * U, 0.02, "걸을 때 알아채는 거리 1.35 땅 단위")
	near(_edge(a, "away", _P(0)), 0.85 * U, 0.02, "걸을 때 달아나는 거리 0.85 땅 단위")
	# 물러나면 사람에게서 멀어짐(사람은 +x 쪽)
	_probe(a, 2.0, _P(0))
	ok(a.p.x < a.spot.x, "사람 반대쪽으로 한 걸음 물러남")
	# 단계마다: 들름 1.45배, 깃듦 0.7배
	var s1 := _put(root, "crane", "bird", "walker", 1, Vector2(2, 0), 0)
	near(_edge(s1, "alert", _P(0)), 1.35 * U * 1.45, 0.03, "들름은 1.45배 멀리서 알아챔")
	var s3 := _put(root, "crane", "bird", "walker", 3, Vector2(2, 0), 2)
	near(_edge(s3, "alert", _P(0)), 1.35 * U * 0.7, 0.03, "깃듦은 0.7배 가까이까지")
	return true


func test_4초_서_있으면_경계를_품() -> bool:
	var root := _rig()
	var a := _put(root, "crane", "bird", "walker", 2, Vector2(2, 0))
	eq(_probe(a, 3.0, _P(0, 0, 3.9)), "alert", "3.9초 서 있으면 아직 경계")
	eq(_probe(a, 3.0, _P(0, 0, 4.1)), "feed", "4초를 넘기면 3m 에서도 경계하지 않음")
	eq(_probe(a, 1.5, _P(0, 0, 4.1)), "feed", "1.5m 에서도 물러나지 않음")
	near(_edge(a, "away", _P(0, 0, 4.1)), 0.4 * U, 0.02, "서 있으면 달아나는 거리가 0.4 땅 단위")
	eq(_probe(a, 3.0, _P(0, 0, 4.1)), "feed", "알아채는 거리는 0")
	# 기러기 무리도 서 있으면 0.3 땅 단위까지 품음
	var g := _put(root, "wfgoose", "bird", "ground", 2, Vector2(-4, 0))
	eq(_probe(g, 2.0, _P(0, 0, 4.1)), "feed", "서 있는 사람 앞에서 기러기는 2m 에서도 가만함")
	return true


func test_길_위에서는_0점6배() -> bool:
	var root := _rig()
	var a := _put(root, "crane", "bird", "walker", 2, Vector2(2, 0))
	near(_edge(a, "alert", _P(0, 0, 0, false, false, 0.6)), 1.35 * U * 0.6, 0.02, "길 위에서 알아채는 거리는 0.6배")
	near(_edge(a, "away", _P(0, 0, 0, false, false, 0.6)), 0.85 * U * 0.6, 0.02, "길 위에서 달아나는 거리도 0.6배")
	# 길이 아니면(1.0) 3.0m 에서 경계지만 길 위(0.6)에서는 가만함
	eq(_probe(a, 3.0, _P(0)), "alert", "길 밖 3.0m 는 경계")
	eq(_probe(a, 3.0, _P(0, 0, 0, false, false, 0.6)), "feed", "길 위 3.0m 는 가만함")
	return true


func test_탐조대_안에서는_알아채지_않음() -> bool:
	var root := _rig()
	var swan := _put(root, "swan", "bird", "floater", 2, POND)
	for pair in [["crane", "walker", Vector2(2, 0)], ["stork", "walker", Vector2(-3, 0)], ["wfgoose", "ground", Vector2(0, 4)]]:
		var a := _put(root, pair[0], "bird", pair[1], 2, pair[2])
		for d in [0.3, 1.0, 2.0, 3.0]:
			eq(_probe(a, d, _P(0, 0, 0, false, true)), "feed", "%s: 탐조대 안에서 %.1fm" % [pair[0], d])
		eq(_probe(a, 1.0, _P(0, 0, 0, true, true)), "feed", pair[0] + ": 탐조대 안에서 뛰어도 가만함")
	eq(_probe(swan, 1.0, _P(0, 0, 0, false, true)), "feed", "큰고니도 탐조대 안에서는 가만함")
	# 걷는 화면이 아니면(on 거짓) 아무도 알아채지 않음
	var a2 := _put(root, "crane", "bird", "walker", 2, Vector2(2, 0))
	var off := _P(0)
	off.on = false
	eq(_probe(a2, 0.5, off), "feed", "걷는 화면이 아니면 알아채지 않음")
	return true


func test_뛰면_더_멀리서_알아채고_날아오름() -> bool:
	var root := _rig()
	var a := _put(root, "crane", "bird", "walker", 2, Vector2(2, 0))
	near(_first_reaction(a, _P(0, 0, 0, true)), 2.3 * U, 0.02, "뛸 때 알아채는 거리 2.3 땅 단위")
	near(_edge(a, "fly", _P(0, 0, 0, true)), 1.5 * U, 0.02, "뛸 때 달아나는 거리 1.5 땅 단위에서 날아오름")
	# 걸을 때는 날아오르지 않고 물러남
	eq(_probe(a, 2.0, _P(0)), "away", "걸을 때는 물러남")
	# 날아오를 때 받은 몸 그대로 날개를 폄
	var b := _put(root, "crane", "bird", "walker", 2, Vector2(2, 0), 0)
	ok(b.meshy, "처음 모형은 그림에서 만든 것")
	eq(_probe(b, 3.0, _P(0, 0, 0, true)), "fly", "3.0m 에서 뛰어오면 날아오름")
	ok(b.meshy and not b.swapped and b.wings != null and b.wings.clip == "fly", "모형을 바꾸지 않고 날개를 폄")
	ok(ActorModels.can_fly("crane"), "간단한 모형에는 fly 몸짓이 있음")
	eq(b.mode, "fly", "날갯짓")
	return true


func test_떠_있는_새는_조용히_물러나고_뛰면_날아오름() -> bool:
	var root := _rig()
	var swan := _put(root, "swan", "bird", "floater", 2, POND)
	near(_edge(swan, "alert", _P(0)), 1.3 * U, 0.02, "떠 있는 새가 알아채는 거리 1.3 땅 단위")
	eq(_probe(swan, 3.0, _P(0)), "alert", "3m 에서는 경계")
	_probe(swan, 2.0, _P(0))
	ok(swan.p.x < POND.x, "2m 까지 오면 사람 반대쪽으로 비켜 감")
	near(_edge(swan, "fly", _P(0, 0, 0, true)), 1.5 * U * 0.8, 0.02, "뛰면 0.8배의 달아나는 거리에서 날아오름")
	var duck := _put(root, "mallard", "bird", "floater", 2, POND, 0)
	near(_first_reaction(duck, _P(0, 0, 0, true)), 2.3 * U * 0.8, 0.02, "뛰면 알아채는 거리가 0.8배 x 뛸 때")
	return true


func test_기러기는_달아나는_거리_안에서_날아오름() -> bool:
	var root := _rig()
	var g := _put(root, "wfgoose", "bird", "ground", 2, Vector2(-4, 0))
	near(_edge(g, "alert", _P(0)), 1.35 * U, 0.02, "기러기가 알아채는 거리")
	near(_edge(g, "fly", _P(0)), 0.85 * U, 0.02, "달아나는 거리 안에서 날아오름")
	var b := _put(root, "beangoose", "bird", "ground", 2, Vector2(-4, 0), 0)
	eq(_probe(b, 4.0, _P(0)), "feed", "알아채는 거리 밖")
	eq(_probe(b, 3.4, _P(0)), "alert", "알아챔")
	eq(_probe(b, 2.0, _P(0)), "fly", "날아오름")
	return true


func test_황조롱이는_사람을_알아채지_않음() -> bool:
	var root := _rig()
	var k := _put(root, "kestrel", "bird", "hover", 2, Vector2(3, 0))
	var before := k.p
	for i in 20:
		k.tick(DT, _P(k.p.x + 0.5))
	ok(k.state != "away" and k.state != "fly", "가까이 가도 떠서 살핌")
	ok(k.p.distance_to(k.home) <= 0.5 * U + 1e-6, "둥글게 돎")
	ok(before.distance_to(k.p) >= 0.0, "움직임")
	return true


func test_놀라면_하루에_한_번_알림이_감() -> bool:
	var root := _rig()
	var heard := []
	var cb := func(sp: String) -> void: heard.append(sp)
	Bus.spooked.connect(cb)
	var a := _put(root, "crane", "bird", "walker", 2, Vector2(2, 0))
	for i in 5:
		_probe(a, 1.5, _P(0))
	eq(heard.size(), 1, "여러 번 놀라도 알림은 하루에 한 번")
	eq(heard[0], "crane", "종 id 가 감")
	ok(Num.truthy(Game.state.today.spooked.get("crane")), "규칙(Sim)에 오늘 놀람이 적힘(편안함이 깎임)")
	var s := _put(root, "stork", "bird", "walker", 2, Vector2(-5, 0))
	_probe(s, 1.0, _P(0))
	eq(heard.size(), 2, "다른 종은 따로 알림")
	Bus.spooked.disconnect(cb)
	return true
