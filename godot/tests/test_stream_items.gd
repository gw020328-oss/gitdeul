extends TestCase
## 봄 냇가의 아이템 버그(3차 회의, 나영): 물고기 길은 보에 놓여야 함. 보는 돈 되는 칸이라 막혔었음.


func _setup() -> Dictionary:
	var c := Content.new()
	var st := Store.new(c, "user://test_stream_items.json")
	var rl := Rules.new(c, st, FieldModel.shared())
	var sim := Sim.new(c, st, rl)
	st.reset()
	var S := st.S
	S.started = true
	S.tut.done = true
	for zid in S.z:
		S.z[zid].open = zid == "stream"
	S.zone = "stream"
	sim.start_day()
	S.money = 1000
	return {"c": c, "st": st, "sim": sim}


func test_물고기_길은_보에_놓임() -> bool:
	var o := _setup()
	var sim: Sim = o.sim
	var Z: Dictionary = o.st.S.z.stream
	var bank := ""
	for k in Z.tiles:
		if Z.tiles[k] == "bank":
			bank = k
			break
	# 보가 아닌 칸에서는 안내 글
	var r: Dictionary = sim.apply("stream", bank, {"t": "item", "id": "fishway"})
	ok(not r.ok, "둔치에는 못 놓음")
	eq(r.get("msg"), "물고기 길은 보에만 놓을 수 있어요", "안내 글")
	# 보를 짓고 그 칸에 놓음
	ok(sim.apply("stream", bank, {"t": "tile", "id": "weir"}).ok, "보를 지음")
	var m0: float = o.st.S.money
	r = sim.apply("stream", bank, {"t": "item", "id": "fishway"})
	ok(r.ok, "보에는 놓임: %s" % r.get("msg", ""))
	ok(Num.truthy(Z.items.get(bank, {}).get("fishway")), "칸에 물고기 길이 있음")
	eq(o.st.S.money, m0 - sim.item_cost("stream", "fishway"), "값만큼 돈이 줆")
	eq(int(o.sim.rules.counts("stream").get("@fishway", 0)), 1, "규칙이 물고기 길을 셈")
	# 다시 누르면 거둠
	r = sim.apply("stream", bank, {"t": "item", "id": "fishway"})
	ok(r.ok and not Z.items.has(bank), "다시 누르면 거둠")
	# 어디에나 놓는 아이템(쉴 자리)은 돈 되는 칸에 여전히 못 놓음
	r = sim.apply("stream", bank, {"t": "item", "id": "rest"})
	ok(not r.ok, "보에는 쉴 자리를 못 놓음")
	return true


func test_가꾸는_화면의_보_커서() -> bool:
	var game: Node = tree.root.get_node("Game")
	var main: Node = add_node((load("res://main.tscn") as PackedScene).instantiate())
	var tend: Node = main.get_node("Modes/Tend")
	await frames(2)
	game.set_mode("tend")
	game.new_game()
	for zid in game.state.z:
		game.state.z[zid].open = true
	game.state.zone = "stream"
	game.state.money = 1000
	var Z: Dictionary = game.state.z.stream
	var bank := ""
	for k in Z.tiles:
		if Z.tiles[k] == "bank":
			bank = k
			break
	tend.set_item("fishway")
	eq(tend.cursor_style(bank), "block", "둔치는 막힘")
	ok(game.sim.apply("stream", bank, {"t": "tile", "id": "weir"}).ok, "보를 지음")
	eq(tend.cursor_style(bank), "ok", "보는 놓을 수 있음")
	tend.set_item("rest")
	eq(tend.cursor_style(bank), "block", "보에 쉴 자리는 막힘")
	tend.set_item("")
	return true


func test_쉴_자리가_보임() -> bool:
	var c := Content.new()
	var land := StreamLand.new(WorldHex.SQ3 * WorldHex.R * 3.5, c.vis_wl(), c.vis_h("bank"))
	var sc := StreamScatter.new(land, func(x: float, z: float) -> float:
		var b := land.brook.at(x, z)
		return minf(c.vis_h("bank"), land.brook.carve(b)), 1.0)
	ok(ResourceLoader.exists(StreamScatter.props().rest_post.path), "쉴 자리 표시 모형이 있음")
	for tile in ["bank", "pool", "bankwood", "farm"]:
		var plain := sc.board_cell("1,-1", tile)
		var with_rest := sc.board_cell("1,-1", tile, {"rest": true})
		ok(not plain.any(func(it): return it[0] == "rest_post"), "%s: 쉴 자리가 없으면 표시도 없음" % tile)
		var posts := with_rest.filter(func(it): return it[0] == "rest_post")
		eq(posts.size(), 1, "%s: 쉴 자리 칸에 푯말 하나" % tile)
		eq(with_rest.size(), plain.size() + 1, "%s: 다른 물건은 그대로" % tile)
		if posts.size() == 1:
			var o: Vector3 = posts[0][1].origin
			eq(WorldHex.at_k(o.x / StreamScatter.U, o.z / StreamScatter.U), "1,-1", "%s: 푯말이 그 칸 안" % tile)
	return true


func test_칸_풀이에_놓인_것() -> bool:
	var game: Node = tree.root.get_node("Game")
	var main: Node = add_node((load("res://main.tscn") as PackedScene).instantiate())
	var tend: Node = main.get_node("Modes/Tend")
	await frames(2)
	game.set_mode("tend")
	game.new_game()
	ok(game.sim.apply("field", "-1,-1", {"t": "item", "id": "rest"}).ok, "쉴 자리를 놓음")
	ok("놓인 것: 쉴 자리" in tend.hint_text("-1,-1"), "칸 풀이에 쉴 자리가 나옴: %s" % tend.hint_text("-1,-1"))
	ok(not "놓인 것" in tend.hint_text("0,0"), "빈 칸에는 없음")
	return true
