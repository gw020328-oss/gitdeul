extends TestCase
## 겨울 들녘의 놓는 것 다섯(GD-46 구역 꾸미기 첫 차례): 놓을 칸, 값, 편안함만 조금(예보는 그대로), 끄는 스위치, 땅 위의 모형, 완성의 솟대

var game: Node
var main: Node
var ui: GameUi


func _boot() -> void:
	game = tree.root.get_node("Game")
	main = add_node((load("res://main.tscn") as PackedScene).instantiate())
	ui = main.get_node("UI")
	await frames(2)
	game.new_game()
	game.set_mode(Game.MODE_TEND)
	await frames(2)


func _cell(tile: String, far_from_house := -1) -> String:
	var Z: Dictionary = game.state.z.field
	var houses: Array = Z.tiles.keys().filter(func(k): return Z.tiles[k] == "house")
	for k in Z.tiles:
		if Z.tiles[k] != tile or Z.decor.has(k):
			continue
		if far_from_house >= 0:
			var b := Hex.parse(k)
			if houses.any(func(h):
					var c := Hex.parse(h)
					return Hex.dist(c.x - b.x, c.y - b.y) <= far_from_house):
				continue
		return k
	return ""


## 물 칸 하나(처음 판에는 물이 없어 풀밭을 물로 바꿈)
func _water(far_from_house := -1) -> String:
	var w := _cell("water", far_from_house)
	if w != "":
		return w
	var g := _cell("grass", far_from_house)
	game.state.money = float(game.state.money) + 50.0
	game.sim.apply("field", g, {"t": "tile", "id": "water"})
	return g


func test_들녘에_다섯이_있고_다른_구역은_없음() -> bool:
	await _boot()
	var z: Dictionary = game.content.zone("field")
	eq(z.decor.map(func(d): return d.id), ["perch", "restisle", "fence", "ricestack", "bench"], "들녘의 다섯")
	eq(z.decor.filter(func(d): return d.kind == "habitat").size(), 2, "서식지 요소 둘")
	for zid in ["stream", "forest", "coast"]:
		eq(game.content.zone(zid).decor.size(), 0, zid + ": 아직 없음")
	return true


func test_놓을_칸과_값과_거두기() -> bool:
	await _boot()
	var Z: Dictionary = game.state.z.field
	game.state.money = 100.0
	var w := _water()
	var g := _cell("grass")
	game.state.money = 100.0
	ok(g != "" and w != "" and g != w, "풀밭과 물 칸이 있음")
	var r: Dictionary = game.sim.apply("field", w, {"t": "decor", "id": "perch"})
	ok(not r.ok, "횃대는 물에 못 놓음: " + str(r.get("msg")))
	r = game.sim.apply("field", g, {"t": "decor", "id": "perch"})
	ok(r.ok and Z.decor.get(g) == "perch", "횃대를 풀밭에 놓음")
	eq(float(game.state.money), 100.0 - float(game.cfg.decorCost.perch), "값만큼 듦")
	ok(str(r.get("sub", "")).contains(Sim.DECOR_NOTE), "예보와 상관없다는 말")
	r = game.sim.apply("field", w, {"t": "decor", "id": "restisle"})
	ok(r.ok, "쉼섬은 물에")
	r = game.sim.apply("field", g, {"t": "decor", "id": "perch"})
	ok(r.ok and not Z.decor.has(g), "한 번 더 누르면 거둠")
	# 땅을 바꾸면 놓일 수 없는 것은 거둠
	game.sim.apply("field", w, {"t": "tile", "id": "grass"})
	ok(not Z.decor.has(w), "물을 풀밭으로 바꾸면 쉼섬이 거둬짐")
	return true


func test_편안함만_조금_예보는_그대로() -> bool:
	await _boot()
	var z: Dictionary = game.content.zone("field")
	var Z: Dictionary = game.state.z.field
	game.state.money = 200.0
	var g := _cell("grass")
	Z.here["kestrel"] = {"cell": g}
	var n0: Dictionary = game.rules.counts("field")
	var sc0 := [game.rules.score("kestrel", n0), game.rules.stay_score("kestrel", n0, "field")]
	eq(game.sim.decor_comfort(z, Z, "kestrel"), 0.0, "놓기 전 0")
	game.sim.apply("field", g, {"t": "decor", "id": "perch"})
	eq(game.sim.decor_comfort(z, Z, "kestrel"), 2.0, "두 칸 안의 횃대 하나 +2")
	var g2 := ""
	for k in Hex.neighbors(g):
		if Z.tiles.get(k) in ["grass", "paddy"] and not Z.decor.has(k):
			g2 = k
			break
	if g2 != "":
		game.sim.apply("field", g2, {"t": "decor", "id": "perch"})
		eq(game.sim.decor_comfort(z, Z, "kestrel"), 3.0, "둘이어도 +3까지")
	eq(game.sim.decor_comfort(z, Z, "crane"), 0.0, "기대지 않는 이웃은 0")
	var n1: Dictionary = game.rules.counts("field")
	eq([game.rules.score("kestrel", n1), game.rules.stay_score("kestrel", n1, "field")], sc0, "예보(점수)는 그대로")
	game.cfg.decorEffect.perch = false
	eq(game.sim.decor_comfort(z, Z, "kestrel"), 0.0, "config에서 끄면 0")
	game.cfg.decorEffect.perch = true
	# 쉼섬은 집에서 세 칸 넘게 떨어져야
	var near := ""
	var houses: Array = Z.tiles.keys().filter(func(k): return Z.tiles[k] == "house")
	for k in Z.tiles:
		if Z.tiles[k] == "water" and houses.any(func(h):
				var a := Hex.parse(h)
				var b := Hex.parse(k)
				return Hex.dist(a.x - b.x, a.y - b.y) <= 3):
			near = k
			break
	if near != "":
		Z.here["mallard"] = {"cell": near}
		game.sim.apply("field", near, {"t": "decor", "id": "restisle"})
		eq(game.sim.decor_comfort(z, Z, "mallard"), 0.0, "집 가까운 쉼섬은 효과 없음")
	return true


func test_꾸밈_갈래와_칩() -> bool:
	await _boot()
	ui.state.tab = "decor"
	ui.refresh()
	await frames(2)
	var tab: Button = ui.tools.find_child("Tab_decor", true, false)
	ok(tab != null, "들녘에는 꾸밈 갈래")
	ok(tab.tooltip_text.contains("예보와는 상관이 없어요"), "갈래 풀이에 예보와 상관없다는 말")
	for id in ["perch", "restisle", "fence", "ricestack", "bench"]:
		var c: Button = ui.tools.find_child("Chip_" + id, true, false)
		ok(c != null, "칩 " + id)
		if c != null:
			ok(c.tooltip_text.contains(Sim.DECOR_NOTE), id + ": 풀이에 예보와 상관없다는 말")
	return true


func test_땅_위의_모형과_솟대() -> bool:
	await _boot()
	var world: Node = main.find_child("World", true, false)
	ok(world != null and world.decor_props != null, "모형 자리가 있음")
	var Z: Dictionary = game.state.z.field
	game.state.money = 200.0
	var ids := ["perch", "fence", "ricestack", "bench"]
	for id in ids:
		game.sim.apply("field", _cell("grass"), {"t": "decor", "id": id})
	game.sim.apply("field", _water(3), {"t": "decor", "id": "restisle"})
	await frames(1)
	var names: Array = world.decor_props.get_children().map(func(n): return str(n.name))
	for id in ids + ["restisle"]:
		ok(names.any(func(nm): return nm.begins_with("Decor_" + id)), "땅 위에 " + id)
	ok(world.decor_props.get_node_or_null("Sotdae") == null, "완성 전에는 솟대 없음")
	Z.done = true
	game.sim.zone_done.emit("field")
	ok(world.decor_props.get_node_or_null("Sotdae") != null, "완성하면 솟대")
	# 솟대는 꾸밈 목록에 없음(옮기거나 팔 수 없음)
	ok(not game.content.zone("field").decorBy.has("sotdae"), "솟대는 놓는 것 목록에 없음")
	# 크기: 칸을 넘지 않음
	for n in world.decor_props.get_children():
		var aabb := _aabb(n)
		ok(maxf(aabb.size.x, aabb.size.z) <= WorldHex.R * 2.0 * Terrain.U, str(n.name) + ": 칸 안")
	Z.done = false
	return true


func _aabb(n: Node) -> AABB:
	var out := AABB()
	var first := true
	for c in n.find_children("*", "MeshInstance3D", true, false):
		var mi: MeshInstance3D = c
		var b: AABB = (n as Node3D).global_transform.affine_inverse() * mi.global_transform * mi.get_aabb()
		out = b if first else out.merge(b)
		first = false
	return out
