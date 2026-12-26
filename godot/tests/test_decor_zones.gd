extends TestCase
## 냇가, 숲, 바닷가의 놓는 것(GD-46 구역 꾸미기 둘째 차례): 놓을 칸, 편안함, 꺼 둔 효과, 해가 바뀐 자갈, 모형의 크기, 솟대 자리

const WANT := {
	"stream": ["gravel", "bigrock", "duckbox", "platform", "stonemark"],
	"forest": ["snag", "goralshelter", "shrubs", "logbench", "woodmark"],
	"coast": ["sealrock", "tideroost", "spoonbillisle", "boat", "netrack"],
}
const OFF := ["goralshelter", "spoonbillisle"]

var game: Node
var main: Node
var ui: GameUi
var world: Node


func _boot(zid: String) -> Dictionary:
	game = tree.root.get_node("Game")
	main = add_node((load("res://main.tscn") as PackedScene).instantiate())
	ui = main.get_node("UI")
	world = main.get_node("World")
	await frames(2)
	game.new_game()
	game.set_mode(Game.MODE_TEND)
	game.state.z[zid].open = true
	game.sim.set_zone(zid)
	game.state.money = 900.0
	await frames(2)
	return game.state.z[zid]


func _put(zid: String, k: String, id: String) -> Dictionary:
	return game.sim.apply(zid, k, {"t": "decor", "id": id})


func test_놓을_칸과_모형과_칩() -> bool:
	for zid in WANT:
		var Z := await _boot(zid)
		var z: Dictionary = game.content.zone(zid)
		eq(z.decor.filter(func(d): return not d.get("hidden", false)).map(func(d): return d.id), WANT[zid], zid + "의 다섯")
		ui.state.tab = "decor"
		ui.refresh()
		await frames(1)
		ok(ui.tools.find_child("Chip_gravel_old", true, false) == null, zid + ": 쓸린 자갈은 고르는 곳에 없음")
		for id in WANT[zid]:
			var def: Dictionary = z.decorBy[id]
			var chip: Button = ui.tools.find_child("Chip_" + id, true, false)
			ok(chip != null and chip.tooltip_text.contains(Sim.DECOR_NOTE), id + ": 칩과 예보 이야기")
			eq(chip.tooltip_text.contains("편안해져요"), game.sim.decor_on(def), id + ": 효과가 켜진 것만 편안해진다고 적음")
			ok(game.cfg.decorCost.has(id), id + ": 값")
			for tid in z.tile:
				var t: Dictionary = z.tile[tid]
				eq(game.sim.decor_fits(z, def, tid), tid in def.placeOn or ("*" in def.placeOn and not t.money), id + " / " + tid)
			for tid in def.placeOn:
				if tid == "*":
					continue
				var k := "1,1"
				Z.decor.erase(k)
				Z.tiles[k] = tid
				world.update_cells(PackedStringArray([k]))
				ok(_put(zid, k, id).ok, id + ": " + tid + "에 놓임")
				var n: Node3D = world.decor_props.get_node_or_null("Decor_" + id + "_1_1")
				ok(n != null, id + ": 땅 위에 섬")
				if n == null:
					continue
				var bx := _box(n)
				var c := WorldHex.center_k(k) * Terrain.U
				ok(maxf(bx.size.x, bx.size.z) <= WorldHex.R * 2.0 * Terrain.U, "%s / %s: 칸보다 크지 않음 %s" % [id, tid, bx.size])
				ok(absf(bx.get_center().x - c.x) < Terrain.U * 0.5 and absf(bx.get_center().z - c.y) < Terrain.U * 0.5, id + ": 칸 안")
				var top := bx.end.y
				var lv: float = (Tide.MEAN + Tide.AMP) * Terrain.U if zid == "coast" else float(world.water_at(n.position.x, n.position.z).level)
				ok(top > maxf(lv, world.height_at(n.position.x, n.position.z)) + 0.05, id + " / " + tid + ": 물과 땅 위로 드러남")
	return true


func test_편안함과_꺼_둔_효과() -> bool:
	for zid in WANT:
		var Z := await _boot(zid)
		var z: Dictionary = game.content.zone(zid)
		for id in WANT[zid]:
			var def: Dictionary = z.decorBy[id]
			if def.kind != "habitat":
				continue
			Z.decor.clear()
			Z.items.clear()
			for nb in Hex.neighbors("1,1"):
				Z.tiles[nb] = z.base
			Z.tiles["1,1"] = def.placeOn[0]
			var n0: Dictionary = game.rules.counts(zid)
			ok(_put(zid, "1,1", id).ok, id + " 놓음")
			for sp in def.helps:
				Z.here[sp] = {"cell": "1,1"}
				eq(game.sim.decor_comfort(z, Z, sp), 0.0 if id in OFF else float(def.get("each", 2)), id + " -> " + sp)
				eq(game.rules.score(sp, game.rules.counts(zid)), game.rules.score(sp, n0), sp + ": 예보는 그대로")
				var keep = game.cfg.decorEffect[id]
				game.cfg.decorEffect[id] = not keep
				eq(game.sim.decor_comfort(z, Z, sp) > 0.0, not keep, id + ": config 스위치가 들음")
				game.cfg.decorEffect[id] = keep
				Z.here[sp] = {"cell": "-2,0"}
				eq(game.sim.decor_comfort(z, Z, sp), 0.0, id + ": 두 칸보다 멀면 0")
			if def.has("notWithItem"):
				Z.here[def.helps[0]] = {"cell": "1,1"}
				Z.items["1,1"] = {def.notWithItem: 1}
				eq(game.sim.decor_comfort(z, Z, def.helps[0]), 0.0, id + ": 같은 칸의 둥지 상자와 더해지지 않음")
			if def.has("notNear"):
				Z.here[def.helps[0]] = {"cell": "1,1"}
				Z.tiles["2,1"] = def.notNear
				eq(game.sim.decor_comfort(z, Z, def.helps[0]), 0.0, id + ": 바로 옆이 양식장이면 0")
	return true


func test_해가_바뀌면_자갈이_절반() -> bool:
	var Z := await _boot("stream")
	var z: Dictionary = game.content.zone("stream")
	ok(_put("stream", "-1,0", "gravel").ok, "자갈을 깖")
	ok(_put("stream", "1,1", "platform").ok, "평상을 놓음")
	game.sim.new_year()
	eq(Z.decor.get("-1,0"), "gravel_old", "쓸린 자갈이 됨")
	eq(Z.decor.get("1,1"), "platform", "꾸밈은 그대로")
	Z.here["gamdol"] = {"cell": "-1,0"}
	eq(game.sim.decor_comfort(z, Z, "gamdol"), 1.0, "효과가 절반")
	game.state.money = 100.0
	ok(_put("stream", "-1,0", "gravel").ok and Z.decor["-1,0"] == "gravel", "다시 깖")
	eq(float(game.state.money), 100.0 - float(game.cfg.decorCost.gravel), "다시 깔 때도 값이 듦")
	return true


func test_솟대와_숲의_나무() -> bool:
	for zid in WANT:
		var Z := await _boot(zid)
		ok(world.decor_props.get_node_or_null("Sotdae") == null, zid + ": 완성 전에는 없음")
		Z.done = true
		world._on_zone_done(zid)
		var s: Node3D = world.decor_props.get_node_or_null("Sotdae")
		ok(s != null, zid + ": 솟대")
		ok(Z.tiles.has(world.cell_key_at(s.position.x, s.position.z)), zid + ": 판 위에 섬(가꾸는 화면에서 보임)")
		ok(float(world.water_at(s.position.x, s.position.z).depth) < 0.2, zid + ": 깊은 물에 서지 않음")
	# 고사목을 놓으면 그 자리의 나무만 빠지고, 거두면 되돌아옴
	await _boot("forest")
	var before: int = world.scatter.cell_items["0,2"].size()
	_put("forest", "0,2", "snag")
	var at: Array = world.scatter.clearings["0,2"]
	ok(world.scatter.cell_items["0,2"].all(func(it): return Vector2(it[1].origin.x, it[1].origin.z).distance_to(at[0]) >= at[1]), "고사목 자리가 빔")
	_put("forest", "0,2", "snag")
	eq(world.scatter.cell_items["0,2"].size(), before, "거두면 나무가 되돌아옴")
	return true


func _box(n: Node3D) -> AABB:
	var out := AABB()
	var first := true
	for mi: MeshInstance3D in n.find_children("*", "MeshInstance3D", true, false):
		# 돌린 꼴의 모서리까지 재면 커지므로 꼭짓점으로 잼
		for v: Vector3 in mi.mesh.get_faces():
			var p := mi.global_transform * v
			if first:
				out = AABB(p, Vector3.ZERO)
				first = false
			else:
				out = out.expand(p)
	return out
