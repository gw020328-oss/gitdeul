extends RefCounted
## 찍기 도구: 걷는 화면에서 마을 칸(들녘은 집 칸)의 집과 손님(사람 둘)을 나란히 담음(사람과 집의 키를 견주는 그림).
## zone_view.gd 로 구역을 차린 뒤, 집 칸이 없으면 물이 아닌 가운데 가까운 칸을 마을로 바꾸고, 손님을 집 옆에 세움.
## args: dist(m, 집에서 걷는 사람까지)

const ZONE_VIEW := "res://tools/shots/zone_view.gd"
const WET := ["riffle", "pool", "weir", "water"]


func shot_setup(main: Node, scene: Dictionary) -> void:
	await (load(ZONE_VIEW) as GDScript).new().call("shot_setup", main, scene)
	var a: Dictionary = scene.get("args", {})
	var tree := main.get_tree()
	var game: Node = tree.root.get_node("Game")
	var bus: Node = tree.root.get_node("Bus")
	var zid := str(scene.get("zone", "stream"))
	var Z: Dictionary = game.state.z[zid]
	var keys: Array = Z.tiles.keys()
	keys.sort_custom(func(x, y): return WorldHex.center_k(x).length() + absf(WorldHex.center_k(x).y) * 0.01 < WorldHex.center_k(y).length() + absf(WorldHex.center_k(y).y) * 0.01)
	var house := ""
	for k in keys:
		if str(Z.tiles[k]) in ["house", "village"]:
			house = k
			break
	if house == "":
		for k in keys:
			if not str(Z.tiles[k]) in WET:
				house = k
				break
		Z.tiles[house] = "village"
		bus.land.emit(zid, PackedStringArray([house]), false)
	Z.here.clear()
	Z.intruder = null
	Z.guest = {"state": "waiting"}
	game.state.tut.done = true
	bus.actors.emit()
	for i in 12:
		await tree.process_frame
	var w: WalkMode = main.get_node("Modes/Walk")
	w.switch.finish()
	var root: ActorsRoot = main.get_node("Actors")
	var list: Array = root.of_species("visitors")
	if list.is_empty():
		push_warning("손님이 없음")
		return
	var hp := WorldHex.center_k(house) * ActorCfg.U
	var d := Vector2(sin(0.675), cos(0.675))
	var side := Vector2(d.y, -d.x)
	for i in list.size():
		(list[i] as Actor).p = hp + side * (2.0 + 0.7 * i) + d * 0.3
	w.pos = hp + d * float(a.get("dist", 7.0)) + side * 0.8
	var look := (hp + side * 0.8 - w.pos).normalized()
	w.yaw = atan2(-look.x, -look.y)
	w.pitch = 0.0
	w.eye_y = w.body.ground(w.pos.x, w.pos.y) + w.cfg.eye
	w.step(0.0)
	for i in 8:
		await tree.process_frame
