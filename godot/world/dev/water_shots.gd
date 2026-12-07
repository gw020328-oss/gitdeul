extends RefCounted
## 찍기 도구(tools/shots/)의 물 장면(그래픽 올리기, 12월 7일). sets.json 의 gfx 묶음이 "setup"으로 부름.
## args.paint: {"q,r": 칸 id} 그 칸들을 바꿈(들녘은 처음 땅에 물 칸이 없어 물과 습지를 칠함). 사람의 저장은 건드리지 않음(도구가 저장을 쓰지 않음)
## args.tide: 바닷가 물때 low, high, mid(coast_shot_setup.gd 와 같은 길)
## args.ui: 참이면 화면 틀을 둠. 없으면 숨겨 물만 봄
## args.sun_spot: [x, y, z] 를 주면 그 자리를 해 반대쪽에서 해를 마주 보고 찍는 카메라를 얹음(물 위 해 반짝임의 길을 보려고).
##                args.sun_back(뒤로 물러나는 m, 기본 8), args.sun_h(카메라 높이 m, 기본 1.5), args.fov(기본 50)

const COAST_SETUP := "res://world/zones/coast/dev/coast_shot_setup.gd"


func shot_setup(main: Node, scene: Dictionary) -> void:
	var a: Dictionary = scene.get("args", {})
	var tree := main.get_tree()
	var game: Node = tree.root.get_node("Game")
	var bus: Node = tree.root.get_node("Bus")
	var world: Node = main.get_node("World")
	var zid := str(scene.get("zone", "field"))
	if not bool(a.get("ui", false)):
		var ui: Node = main.get_node_or_null("UI")
		if ui != null and "visible" in ui:
			ui.set("visible", false)
	var paint: Dictionary = a.get("paint", {})
	if not paint.is_empty() and game.state.has("z"):
		var tiles: Dictionary = game.state.z[zid].tiles
		var keys := PackedStringArray()
		for k in paint:
			tiles[k] = str(paint[k])
			keys.append(str(k))
		bus.land.emit(zid, keys, false)
		await tree.process_frame
	if a.has("tide"):
		var s2: Dictionary = scene.duplicate(true)
		s2["args"] = {"tide": a["tide"], "ui": true}
		await (load(COAST_SETUP) as GDScript).new().call("shot_setup", main, s2)
	world.set_time(world.time_of_day)
	if a.has("sun_spot"):
		var sp: Array = a["sun_spot"]
		var spot := Vector3(float(sp[0]), float(sp[1]), float(sp[2]))
		var sd: Vector3 = world.keys_now["sun_dir"]
		var flat := Vector2(sd.x, sd.z).normalized()
		var back := float(a.get("sun_back", 8.0))
		var cam := Camera3D.new()
		cam.name = "WaterSunCam"
		cam.fov = float(a.get("fov", 50.0))
		cam.far = 400.0
		main.add_child(cam)
		cam.global_position = Vector3(spot.x - flat.x * back, float(a.get("sun_h", 1.5)), spot.z - flat.y * back)
		cam.look_at(spot, Vector3.UP)
		cam.make_current()
