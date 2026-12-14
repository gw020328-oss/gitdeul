extends TestCase
## 놀라기 직전 알림(GD-63): 걷는 화면에서 이웃이 사람을 알아채면(alert) "더 다가가면 놀라요"가 한 번 뜸.
## 같은 종에게는 ActorMove.WARN_GAP 초 안에, 다른 종이어도 WARN_GAP_ANY 초 안에 다시 뜨지 않음.
## 가꾸는 화면과 탐조대 안에서는 뜨지 않고, 방금 놀란 종에게도 뜨지 않음.
## 대역 땅(actors/dev/actors_fake_world.gd)에서 화면 없이 돎. test_actors_aware.gd 를 본뜸.

const DT := 0.05

var _heard: Array = []
var _cb: Callable


func _rig() -> ActorsRoot:
	Game.new_game("", "")
	Game.mode = Game.MODE_WALK
	ActorMove.warned.clear()
	ActorMove.warned_at = -1e9
	_heard = []
	_cb = func(msg: String, sub: String, _ms: int) -> void:
		if msg == "더 다가가면 놀라요":
			_heard.append(sub)
	Bus.toast.connect(_cb)
	var root := ActorsRoot.new()
	root.anim_enabled = false
	root.throttle = false
	root.land = ActorLand.new(ActorsFakeWorld.new())
	add_node(root)
	return root


func _done() -> void:
	Bus.toast.disconnect(_cb)
	_cb = Callable()  # 자기를 쥔 함수를 놓아야 시험이 끝날 때 남는 것이 없음
	Game.mode = Game.MODE_TEND
	ActorMove.warned.clear()
	ActorMove.warned_at = -1e9


func _put(root: ActorsRoot, sp: String, kind: String, stage: int, at: Vector2, i: int = 1) -> Actor:
	var a := root.spawn_one(sp, kind, ActorCfg.move_of(sp, kind), "0,0", i, stage)
	a.p = at
	a.home = at
	a.spot = at
	a.tgt = at
	return a


func _P(x: float, z: float, hide: bool = false) -> Dictionary:
	return {"on": true, "x": x, "z": z, "still": 0.0, "fast": false, "hide": hide, "k": 1.0}


## 먹는 중인 이웃에게 사람이 +x 쪽 dist 만큼 떨어진 곳에 나타난 뒤 한 번 셈함
func _probe(a: Actor, dist: float, hide: bool = false) -> String:
	a.gone = false
	a.visible = true
	a.p = a.spot
	a.state = "feed"
	a.t = 100.0
	a.calm = 0.0
	a.tick(DT, _P(a.spot.x + dist, a.spot.y, hide))
	return a.state


func test_알아채면_한_번_뜨고_이름이_들어감() -> bool:
	var root := _rig()
	var a := _put(root, "crane", "bird", 2, Vector2(2, 0))
	eq(_probe(a, 6.0), "feed", "멀리서는 먹이 찾기")
	eq(_heard.size(), 0, "알아채기 전에는 안 뜸")
	eq(_probe(a, 3.5), "alert", "3.5m 에서 알아챔")
	eq(_heard.size(), 1, "알아챈 순간 한 번")
	var nm: String = str(Game.content.sp["crane"].name)
	eq(_heard[0], Text.josa(nm, "이/가") + " 나를 알아챘어요. 멈추거나 천천히 움직여요.", "둘째 줄에 이웃 이름")
	# 경계하는 동안 계속 셈해도 다시 뜨지 않음
	for n in 40:
		a.tick(DT, _P(a.spot.x + 3.5, a.spot.y))
	eq(_heard.size(), 1, "경계하는 동안에는 다시 안 뜸")
	_done()
	return true


func test_같은_종에게는_틈이_지나야_다시_뜸() -> bool:
	var root := _rig()
	var a := _put(root, "crane", "bird", 2, Vector2(2, 0))
	_probe(a, 3.5)
	eq(_heard.size(), 1, "처음 한 번")
	_probe(a, 3.5)
	eq(_heard.size(), 1, "경계를 풀었다가 곧바로 다시 알아채도 안 뜸")
	var b := _put(root, "crane", "bird", 2, Vector2(2, 9), 2)
	_probe(b, 3.5)
	eq(_heard.size(), 1, "같은 종의 다른 한 마리에게도 안 뜸")
	ActorMove.warned["crane"] = float(ActorMove.warned["crane"]) - ActorMove.WARN_GAP - 1.0
	ActorMove.warned_at -= ActorMove.WARN_GAP + 1.0
	_probe(a, 3.5)
	eq(_heard.size(), 2, "틈(WARN_GAP 초)이 지나면 다시 뜸")
	var s := _put(root, "stork", "bird", 2, Vector2(-8, 0))
	_probe(s, 3.5)
	eq(_heard.size(), 2, "다른 종이어도 곧바로는 안 뜸(여러 종이 모여 있을 때 줄줄이 뜨지 않게)")
	ActorMove.warned_at -= ActorMove.WARN_GAP_ANY + 1.0
	_probe(s, 3.5)
	eq(_heard.size(), 3, "짧은 틈(WARN_GAP_ANY 초)이 지나면 다른 종에게 뜸")
	_done()
	return true


func test_가꾸는_화면과_탐조대_안에서는_안_뜸() -> bool:
	var root := _rig()
	var a := _put(root, "crane", "bird", 2, Vector2(2, 0))
	Game.mode = Game.MODE_TEND
	eq(_probe(a, 3.5), "alert", "가꾸는 화면이어도 이웃은 경계함")
	eq(_heard.size(), 0, "가꾸는 화면에서는 안 뜸")
	Game.mode = Game.MODE_WALK
	eq(_probe(a, 3.5, true), "feed", "탐조대 안에서는 알아채지 않음")
	eq(_heard.size(), 0, "탐조대 안에서는 안 뜸")
	eq(_probe(a, 3.5), "alert", "탐조대 밖 걷는 화면")
	eq(_heard.size(), 1, "걷는 화면에서는 뜸")
	_done()
	return true


func test_방금_놀란_종에게는_안_뜸() -> bool:
	var root := _rig()
	var a := _put(root, "crane", "bird", 2, Vector2(2, 0))
	eq(_probe(a, 2.0), "away", "달아나는 거리 안으로 바로 들어오면 놀람")
	eq(_heard.size(), 0, "놀랄 때는 '더 다가가면'이 아님")
	eq(_probe(a, 3.5), "alert", "놀란 뒤 다시 알아챔")
	eq(_heard.size(), 0, "방금 놀란 종에게는 틈 동안 안 뜸")
	_done()
	return true


func test_게와_물범도_뜸() -> bool:
	var root := _rig()
	var c := _put(root, "fiddler", "crab", 2, Vector2(0, 20))
	# 게가 알아채는 거리는 1.35 x 0.8 x 2.7 = 2.9m, 숨는 거리는 0.85 x 0.7 x 2.7 = 1.6m
	eq(_probe(c, 2.3), "alert", "농게가 알아챔")
	eq(_heard.size(), 1, "농게에게 뜸")
	ok(str(_heard[0]).begins_with(str(Game.content.sp["fiddler"].name)), "농게 이름으로 시작")
	ActorMove.warned_at -= ActorMove.WARN_GAP_ANY + 1.0
	var s := _put(root, "seal", "mammal", 2, Vector2(0, 22))
	s.hole = s.p
	s.gone = false
	s.visible = true
	s.state = "rest"
	s.t = 100.0
	s.tick(DT, _P(s.p.x, s.p.y - 4.0))  # 물범이 알아채는 거리 4.7m 안, 물로 가는 거리 2.3m 밖
	eq(s.state, "alert", "물범이 고개를 듦")
	eq(_heard.size(), 2, "물범에게도 뜸")
	_done()
	return true
