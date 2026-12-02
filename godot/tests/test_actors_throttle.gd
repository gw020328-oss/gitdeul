extends TestCase
## 폰이 목표라 가볍게(G6): 화면에 안 보이거나 먼 이웃은 덜 자주 셈하고 몸짓도 멈춤. 가까운 이웃과 사람 곁의 이웃은 매 장면 셈함.
## 시간은 줄지 않음(덜 자주 셈해도 쌓아 둔 시간을 한꺼번에 흘림).

const DT := 1.0 / 60.0
const FRAMES := 120


func _rig() -> Array:
	Game.new_game("", "")
	var root := ActorsRoot.new()
	root.anim_enabled = true
	root.throttle = true
	root.show_in_tend = true  # 시험은 가꾸는 화면(기본)에서도 이웃을 보이게 둠
	root.land = ActorLand.new(ActorsFakeWorld.new())
	add_node(root)
	var cam := Camera3D.new()
	root.add_child(cam)
	cam.look_at_from_position(Vector3(0, 1.5, 0), Vector3(10, 1.5, 0))  # +x 쪽을 봄
	cam.current = true
	return [root, cam]


func _put(root: ActorsRoot, sp: String, kind: String, mv: String, at: Vector2, i: int) -> Actor:
	var a := root.spawn_one(sp, kind, mv, "0,0", i, 2)
	a.p = at
	a.home = at
	a.spot = at
	a.tgt = at
	a.place()
	return a


func _run(root: ActorsRoot, P: Dictionary) -> void:
	for i in FRAMES:
		root._process(DT)


func test_멀거나_안_보이는_이웃은_덜_자주_셈함() -> bool:
	var r := _rig()
	var root: ActorsRoot = r[0]
	await frames(2)
	var near_a := _put(root, "wfgoose", "bird", "ground", Vector2(8, 1), 0)  # 8m 앞
	var mid_a := _put(root, "wfgoose", "bird", "ground", Vector2(28, 1), 1)  # 28m 앞
	var far_a := _put(root, "wfgoose", "bird", "ground", Vector2(60, 1), 2)  # 60m 앞
	var behind := _put(root, "wfgoose", "bird", "ground", Vector2(-20, 1), 3)  # 등 뒤
	root.observer_fn = func() -> Dictionary: return {"on": false}
	var c0 := [near_a.clock, mid_a.clock, far_a.clock, behind.clock]
	_run(root, {})
	eq(near_a.ticks, FRAMES, "가까운 이웃은 매 장면")
	ok(mid_a.ticks >= FRAMES / 2 - 2 and mid_a.ticks <= FRAMES / 2 + 2, "18~45m 는 두 장면에 한 번 (%d)" % mid_a.ticks)
	ok(far_a.ticks >= FRAMES / 4 - 2 and far_a.ticks <= FRAMES / 4 + 2, "45m 넘게 멀면 네 장면에 한 번 (%d)" % far_a.ticks)
	ok(behind.ticks >= FRAMES / 6 - 2 and behind.ticks <= FRAMES / 6 + 2, "화면 밖은 여섯 장면에 한 번 (%d)" % behind.ticks)
	var all := [near_a, mid_a, far_a, behind]
	for k in 4:
		near(all[k].clock - c0[k], FRAMES * DT, 0.1 + 6.0 * DT, "덜 셈해도 이웃의 시간은 같이 흐름 (%.2f)" % (all[k].clock - c0[k]))
	ok(near_a.anim.tree.active and mid_a.anim.tree.active, "보이는 이웃은 몸짓이 돎")
	ok(not behind.anim.tree.active, "화면 밖 이웃은 몸짓을 멈춤")
	return true


func test_사람_곁의_이웃은_화면_밖이어도_매_장면_셈함() -> bool:
	var r := _rig()
	var root: ActorsRoot = r[0]
	await frames(2)
	var behind := _put(root, "wfgoose", "bird", "ground", Vector2(-10, 1), 0)
	root.observer_fn = func() -> Dictionary: return {"on": true, "x": -4.0, "z": 1.0, "still": 0.0, "fast": false, "hide": false, "k": 1.0}
	_run(root, {})
	eq(behind.ticks, FRAMES, "사람 16m 안의 이웃은 등 뒤여도 매 장면 (놀라는 것을 놓치지 않게)")
	ok(behind.anim.tree.active, "몸짓도 돎")
	return true


func test_위에서_볼_때는_모두_덜_자주_셈함() -> bool:
	var r := _rig()
	var root: ActorsRoot = r[0]
	await frames(2)
	var a := _put(root, "wfgoose", "bird", "ground", Vector2(8, 1), 0)
	root.observer_fn = func() -> Dictionary: return {"on": false}
	root.visible = false
	root.show_in_tend = false
	_run(root, {})
	ok(a.ticks <= FRAMES / 6 + 2, "숨긴 동안은 여섯 장면에 한 번 (%d)" % a.ticks)
	return true
