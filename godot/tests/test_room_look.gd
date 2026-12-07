extends TestCase
## 방의 모습(G13): 지어지고, 때마다 빛이 다르고, 좁은 화면에서도 가로로 잘리지 않음.


var main: Node
var room: RoomRoot


func _boot() -> void:
	main = add_node((load("res://main.tscn") as PackedScene).instantiate())
	await frames(2)
	Game.new_game("", "")
	room = main.get_node("Room") as RoomRoot
	room.fade_sec = 0.0
	room.enter_now()
	await frames(2)


func test_방이_지어짐() -> bool:
	await _boot()
	for k in ["shell", "window", "stove", "chair", "rug", "bed", "wood", "line", "decor", "tag", "picks"]:
		ok(room.refs.has(k), "지어진 것 %s" % k)
	ok(room.refs.shell is MeshInstance3D, "껍데기는 한 덩이 그물")
	ok(room.light != null and room.light.env != null, "빛과 환경")
	ok(room.cam != null and room.cam.environment == room.light.env, "카메라가 방의 환경을 씀")
	var tris := 0
	for c in room.get_children():
		if c is MeshInstance3D and (c as MeshInstance3D).mesh != null:
			tris += (c as MeshInstance3D).mesh.get_faces().size() / 3
	ok(tris > 2000 and tris < 120000, "세모 수가 알맞음(%d)" % tris)
	room.exit_now(true)
	return true


func test_때마다_빛이_다름() -> bool:
	await _boot()
	var out := {}
	for t in [["dawn", 0.06], ["day", 0.36], ["dusk", 0.71], ["night", 0.90]]:
		room.time_override = t[1]
		room._apply_light()
		out[t[0]] = {"sun": room.light.sun.light_energy, "lamp": room.light.lamp.light_energy, "ex": room.light.env.tonemap_exposure}
	ok(out.day.lamp < out.night.lamp, "등불은 밤에 더 밝음")
	ok(out.day.lamp < 0.05, "낮에는 등불이 거의 꺼짐")
	ok(out.dusk.lamp > out.day.lamp, "해 질 녘부터 등불을 켬")
	ok(out.day.sun > out.night.sun, "해는 낮에 가장 셈")
	ok(room.light.fire.light_energy > 0.0, "난로는 늘 탐")
	room.time_override = -1.0
	room.exit_now(true)
	return true


func test_좁은_화면에서도_가로가_안_잘림() -> bool:
	await _boot()
	var c: Dictionary = RoomCfg.VIEWS.main
	for asp in [2.2, 1.78, 1.33]:
		var vfov := rad_to_deg(2.0 * atan(tan(deg_to_rad(float(c.hfov)) * 0.5) / asp))
		ok(maxf(float(c.fov), vfov) >= vfov - 0.001, "비율 %.2f 에서 가로 시야 %d도를 지킴" % [asp, int(c.hfov)])
	room.exit_now(true)
	return true


func test_누를_것이_화면_안에서_잡힘() -> bool:
	await _boot()
	for v in ["main", "wall", "rest", "bed"]:
		room.set_view(v, true)
		await frames(1)
		var seen := 0
		for id in room.refs.picks:
			var p := room.cam.unproject_position((room.refs.picks[id] as AABB).get_center())
			var vp := room.get_viewport().get_visible_rect().size
			if p.x >= 0 and p.y >= 0 and p.x <= vp.x and p.y <= vp.y and not room.cam.is_position_behind((room.refs.picks[id] as AABB).get_center()):
				seen += 1
		ok(seen >= 1, "%s 시점에서 누를 것이 하나 이상 보임" % v)
	room.exit_now(true)
	return true
