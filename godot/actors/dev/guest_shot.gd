extends RefCounted
## 찍기 도구: 걷는 화면에서 손님(사람 둘)과 마을 집을 한 화면에 담음(사람과 집의 키를 견주는 그림).
## zone_view.gd 로 구역을 차린 뒤 손님을 세우고, 걷는 사람을 손님 너머에 집이 보이는 자리(dist m)에 세움.

const ZONE_VIEW := "res://tools/shots/zone_view.gd"


func shot_setup(main: Node, scene: Dictionary) -> void:
	await (load(ZONE_VIEW) as GDScript).new().call("shot_setup", main, scene)
	var a: Dictionary = scene.get("args", {})
	var tree := main.get_tree()
	var game: Node = tree.root.get_node("Game")
	var bus: Node = tree.root.get_node("Bus")
	var zid := str(scene.get("zone", "stream"))
	var Z: Dictionary = game.state.z[zid]
	Z.here.clear()
	Z.intruder = null
	Z.guest = {"state": "waiting"}
	game.state.tut.done = true
	bus.actors.emit()
	for i in 8:
		await tree.process_frame
	var w: WalkMode = main.get_node("Modes/Walk")
	w.switch.finish()
	var root: ActorsRoot = main.get_node("Actors")
	var list: Array = root.of_species("visitors")
	var house := ""
	for k in Z.tiles:
		if String(Z.tiles[k]) == "house":
			house = k
			break
	if list.is_empty() or house == "":
		push_warning("손님이나 집이 없음")
		return
	var hp := WorldHex.center_k(house) * ActorCfg.U
	var gp: Vector2 = ((list[0] as Actor).p + (list[1] as Actor).p) * 0.5
	var d := (gp - hp).normalized()
	w.pos = gp + d * float(a.get("dist", 5.0))
	var look := (hp - w.pos).normalized()
	w.yaw = atan2(-look.x, -look.y)
	w.pitch = 0.0
	w.eye_y = w.body.ground(w.pos.x, w.pos.y) + w.cfg.eye
	w.step(0.0)
	for i in 8:
		await tree.process_frame
