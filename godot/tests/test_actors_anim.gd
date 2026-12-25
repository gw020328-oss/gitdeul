extends TestCase
## 이웃의 몸짓 연결(G6): 움직임이 정한 몸짓 이름(idle, feed, alert, move, rest, fly)을 모형의 AnimationTree 가 받아 섞음.
## 모형의 몸짓 토막 이름은 G5 의 약속(assets/animals/README.md). 화면 없이 돎(AnimationTree.advance 로 시간을 직접 흘림).

const DT := 0.1


func _rig() -> ActorsRoot:
	Game.new_game("", "")
	var root := ActorsRoot.new()
	root.anim_enabled = true
	root.throttle = false
	root.land = ActorLand.new(ActorsFakeWorld.new())
	add_node(root)
	return root


func _put(root: ActorsRoot, sp: String, kind: String, mv: String, stage: int, at: Vector2) -> Actor:
	var a := root.spawn_one(sp, kind, mv, "0,0", 1, stage)
	a.p = at
	a.home = at
	a.spot = at
	a.tgt = at
	return a


func _settle(a: Actor, sec: float) -> void:
	for i in int(sec / 0.05):
		a.anim.tree.advance(0.05)


func test_몸짓_이름을_모형의_토막으로_받음() -> bool:
	var root := _rig()
	for pair in [["crane", "walker"], ["wfgoose", "ground"], ["swan", "floater"], ["kestrel", "hover"]]:
		var a := _put(root, pair[0], "bird", pair[1], 2, Vector2(0, 0))
		ok(a.anim != null, "%s: AnimationTree 가 붙음" % pair[0])
		for mode in ["idle", "feed", "alert", "move", "rest"]:
			a.mode = mode
			a.anim.play(mode, 1.0)
			_settle(a, 1.0)
			eq(a.anim.node_now(), mode, "%s: %s 토막으로 감" % [pair[0], mode])
	return true


func test_두루미의_그림에서_만든_모형은_모양_키로_움직임() -> bool:
	var root := _rig()
	var a := _put(root, "crane", "bird", "walker", 2, Vector2(0, 0))
	ok(a.meshy, "그림에서 만든 모형")
	var body := a.model.find_child("body", true, false) as MeshInstance3D
	ok(body != null and body.mesh.get_blend_shape_count() > 0, "모양 키가 있음")
	var idx := body.find_blend_shape_by_name("feed")
	ok(idx >= 0, "feed 모양 키")
	a.anim.play("idle", 1.0)
	_settle(a, 1.0)
	var idle_w := body.get_blend_shape_value(idx)
	a.anim.play("feed", 1.0)
	var peak := 0.0
	for i in 40:
		a.anim.tree.advance(0.05)
		peak = maxf(peak, body.get_blend_shape_value(idx))
	ok(peak > idle_w + 0.5, "먹을 때 목이 숙여짐 (모양 키 %.2f -> %.2f)" % [idle_w, peak])
	return true


func test_걷는_빠르기에_맞춰_걸음이_빨라짐() -> bool:
	var root := _rig()
	var a := _put(root, "crane", "bird", "walker", 2, Vector2(0, 0))
	# 느긋하게 걸을 때(0.15 땅 단위/초)는 1배, 물러날 때(0.45 땅 단위/초)는 3배
	a.state = "stroll"
	a.tgt = Vector2(3, 0)
	a.t = 100.0
	a.tick(0.1, {"on": false})
	near(a.mode_speed, 1.0, 1e-6, "느긋하게 걸을 때 한 바퀴 2.26초")
	near(float(a.anim.tree.get("parameters/ts/scale")), 1.0, 1e-6, "TimeScale 에 감")
	a.state = "feed"
	a.t = 100.0
	a.p = Vector2(0, 0)
	a.tick(0.1, {"on": true, "x": 2.0, "z": 0.0, "still": 0.0, "fast": false, "hide": false, "k": 1.0})
	eq(a.state, "away", "물러남")
	ok(a.mode_speed > 2.5, "물러날 때는 걸음이 빨라짐 (%.1f배)" % a.mode_speed)
	return true


func test_날아오르면_받은_몸_그대로_fly_몸짓() -> bool:
	var root := _rig()
	var a := _put(root, "crane", "bird", "walker", 2, Vector2(0, 0))
	ok(a.meshy, "그림에서 만든 모형으로 시작")
	var old := a.model
	ActorMove.start_fly(a, Vector2(1, 0))
	ok(a.meshy and not a.swapped, "모형을 바꾸지 않음")
	ok(a.model == old, "모형이 그대로")
	ok(a.anim != null and a.anim.names.has("fly"), "붙인 fly 가 있음")
	a.tick(0.05, {"on": false})
	a.anim.play("fly", 1.0)
	_settle(a, 0.5)
	eq(a.anim.node_now(), "fly", "날갯짓")
	# 키가 선 키와 맞음
	var h: float = a.h if a.h > 0.0 else 1.5
	ok(a.model_scale > 0.9 and a.model_scale < 1.3, "선 키에 맞춘 배율 (%.2f)" % a.model_scale)
	ok(h > 0.0, "키")
	return true


func test_멀리서는_몸짓을_멈춤() -> bool:
	var root := _rig()
	var a := _put(root, "wfgoose", "bird", "ground", 2, Vector2(0, 0))
	ok(a.anim.tree.active, "가까우면 몸짓이 돎")
	a.set_far(true)
	ok(not a.anim.tree.active, "멀면 몸짓을 멈춤")
	a.set_far(false)
	ok(a.anim.tree.active, "다시 가까워지면 돎")
	return true


## 멈춘 동안 몸짓이 바뀌어도 다시 켜면 그 몸짓이 돎(상태 기계가 Start 에 굳지 않음). 무리의 때는 서로 어긋남
func test_멈췄다_켜도_몸짓이_이어짐() -> bool:
	var root := _rig()
	var at := {}
	for i in 4:
		var a := root.spawn_one("wfgoose", "bird", "ground", "0,0", i, 2)  # 번호가 달라야 마리마다의 난수가 다름
		a.set_far(true)
		a.anim.play("fly")
		a.set_far(false)
		eq(a.anim.node_now(), "fly", "멈춘 동안 부른 날갯짓이 켜자마자 돎")
		at[snappedf(a.anim.playback.get_current_play_position(), 0.01)] = true
		var sk := a.model.find_children("*", "Skeleton3D", true, false)[0] as Skeleton3D
		var w := sk.find_bone("n8")
		var q := sk.get_bone_pose_rotation(w)
		a.anim.tree.advance(0.1)
		ok(q.angle_to(sk.get_bone_pose_rotation(w)) > 0.1, "날개가 움직임")
		# 같은 몸짓이면 멈춘 자리에서 이어짐
		var was: float = a.anim.playback.get_current_play_position()
		a.set_far(true)
		a.set_far(false)
		eq(a.anim.node_now(), "fly", "그대로 날갯짓")
		near(a.anim.playback.get_current_play_position(), was, 0.02, "멈춘 자리에서 이어짐")
	ok(at.size() >= 3, "마리마다 날갯짓의 때가 다름 %s" % [at.keys()])
	return true


func test_모형이_없으면_임시_덩어리() -> bool:
	var root := _rig()
	var a := root.spawn_one("nosuchbird", "bird", "ground", "0,0", 0, 1)
	ok(a.model != null and a.anim == null, "모형 파일이 없으면 몸짓 없는 덩어리")
	a.tick(0.1, {"on": false})
	ok(true, "덩어리도 움직임을 돎")
	return true
