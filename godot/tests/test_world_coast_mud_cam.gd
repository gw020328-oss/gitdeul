extends TestCase
## 바닷가 갯벌 카메라: 처음부터 있는 자리, world.hide_at 의 "mud_cam", 둘레의 게 구멍, 걷는 화면에서 서면 뜨는 창.

const DT := 1.0 / 30.0


func _rig() -> WalkMode:
	var main: Node = add_node((load("res://main.tscn") as PackedScene).instantiate())
	main.name = "Main"
	Game.new_game("", "")
	await frames(2)
	Game.state.z["coast"].open = true
	Game.sim.set_zone("coast")
	var world = main.get_node("World")
	if str(world.zone_id) != "coast":
		world.build("coast")
	var dl := Cfg.num("dayLen")
	world.zone.fixed_level = Tide.level(1, 0.4 * dl, dl)  # 첫날 한낮, 썰물
	var actors := main.get_node_or_null("Actors")
	if actors != null:
		actors.set_process(false)
	Game.set_mode(Game.MODE_WALK)
	await frames(2)
	var w: WalkMode = main.get_node("Modes/Walk")
	w.switch.finish()
	w.set_process(false)
	w.to_spawn()
	return w


func _done(w: WalkMode) -> void:
	Game.set_mode(Game.MODE_TEND)
	w.release_mouse()
	Game.state.z["coast"].open = false
	Game.state.zone = "field"
	Game.new_game("", "")


func test_갯벌_카메라_자리() -> bool:
	var w: WalkMode = await _rig()
	var world = w.world
	var cam: MudCam = world.find_child("MudCam", true, false)
	ok(cam != null, "갯벌 카메라가 처음부터 있음")
	var s := cam.spot
	eq(world.hide_at(s.x, s.y), "mud_cam", "카메라 자리는 mud_cam (%.1f, %.1f)" % [s.x, s.y])
	eq(world.hide_at(s.x + 2.0, s.y), "", "2m 옆은 아님")
	ok(world.tile_at(s.x, s.y) == "" or not world.in_zone(s.x, s.y), "판 칸 밖(칠하기와 겹치지 않음)")
	ok(w.body.ok_spot(s.x, s.y) and w.body.depth(s.x, s.y) < 0.0, "썰물에는 마른 갯벌에 설 수 있음")
	var near := 0
	for k in world.zone.crab_holes:
		for h: Vector3 in world.zone.crab_holes[k]:
			if Vector2(h.x, h.z).distance_to(s) < 8.0:
				near += 1
	ok(near >= 6, "8m 안에 게 구멍 %d곳" % near)
	# 서면 창이 뜨고, 사람이 보는 쪽을 담음. 떠나면 닫힘
	w.pos = s
	w.step(DT)
	eq(w.hide, "mud_cam", "걷는 화면도 mud_cam 으로 앎")
	ok(bool(w.observer().hide), "이웃이 알아채지 않음")
	await frames(2)
	ok(cam.view_on, "창이 뜸")
	ok(cam.target == "", "게가 없으면 따라가지 않음")
	# 낮에 게가 와 있으면 앞쪽의 가까운 게를 따라가 당겨 찍음
	var Z: Dictionary = Game.state.z["coast"]
	Z.here.clear()
	Z.here["sandbubbler"] = {"cell": "0,-3"}
	Game.state.clock = Game.sim.phase_start("day") + 1
	Bus.actors.emit()
	await frames(4)
	var root: ActorsRoot = w.get_tree().root.find_child("Actors", true, false)
	var crab: Actor = root.of_species("sandbubbler")[0]
	var d := (crab.p - s).normalized()
	w.yaw = atan2(-d.x, -d.y)
	w.step(DT)
	await frames(2)
	eq(cam.target, "sandbubbler", "앞의 엽낭게를 따라감")
	w.yaw += PI
	w.step(DT)
	await frames(2)
	eq(cam.target, "", "뒤돌면 따라가지 않음")
	w.pos = s + Vector2(3.0, 0.0)
	w.step(DT)
	await frames(2)
	ok(not cam.view_on, "떠나면 창이 닫힘")
	_done(w)
	return true
