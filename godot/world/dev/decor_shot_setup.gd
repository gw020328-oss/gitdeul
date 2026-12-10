extends RefCounted
## 구역 꾸미기 첫 차례의 그림(tools/shots/sets.json의 decor_*). 겨울 들녘에 다섯을 놓고 완성의 솟대를 세움.
## args.view: "tend" 가꾸는 화면(꾸밈 갈래를 펴 둠), "walk" 걷는 화면(장면의 camera 앞에 놓음)

const IDS := ["perch", "restisle", "fence", "ricestack", "bench"]
## 걷는 화면은 가까운 칸부터 작은 것을 놓음(울타리가 앞을 가리지 않게)
const WALK_IDS := ["bench", "ricestack", "perch", "restisle", "fence"]


func shot_setup(main: Node, scene: Dictionary) -> void:
	var tree := main.get_tree()
	var game: Node = tree.root.get_node("Game")
	var view: String = str(scene.get("args", {}).get("view", "tend"))
	game.new_game()
	game.set_mode(scene.get("mode", "tend"))
	if scene.get("size", "pc") == "phone":
		game.settings.set_value("ui/layout", "phone")
		game._set_input_kind("touch")
	await tree.process_frame
	var Z: Dictionary = game.state.z.field
	game.state.money = 999.0
	var cells: Array = []
	if view == "walk":
		var c: Dictionary = scene.get("camera", {})
		var a := Vector3(c.from[0], c.from[1], c.from[2])
		var b := Vector3(c.at[0], c.at[1], c.at[2])
		var side := (b - a).cross(Vector3.UP).normalized()
		for i in 12:
			var p := a.lerp(b, 0.7 + 0.22 * (i / 2)) + side * (2.2 if i % 2 == 0 else -2.2)
			var k := WorldHex.at_k(p.x / Terrain.U, p.z / Terrain.U)
			if Z.tiles.has(k) and not k in cells and Z.tiles[k] != "house":
				cells.append(k)
	else:
		# 판 가운데 둘레에서 집이 아닌 칸을 고루
		for k in ["1,0", "-1,1", "0,-1", "2,-1", "-2,1", "1,1", "-1,0", "0,1"]:
			if Z.tiles.has(k) and Z.tiles[k] != "house":
				cells.append(k)
	var used := 0
	for id in (WALK_IDS if view == "walk" else IDS):
		if used >= cells.size():
			break
		var k: String = cells[used]
		used += 1
		var need: String = {"restisle": "water", "perch": "grass", "ricestack": "paddy", "bench": "grass", "fence": "grass"}[id]
		if Z.tiles[k] != need:
			game.sim.apply("field", k, {"t": "tile", "id": need})
		game.sim.apply("field", k, {"t": "decor", "id": id})
	# 완성의 맺음 창은 띄우지 않고 솟대만 세움
	Z.done = true
	var world: Node = main.find_child("World", true, false)
	if world != null and world.decor_props != null:
		world.decor_props.rebuild()
	if view == "tend":
		var ui: Node = main.get_node("UI")
		ui.state.tab = "decor"
		ui.refresh()
	for i in 4:
		await tree.process_frame
