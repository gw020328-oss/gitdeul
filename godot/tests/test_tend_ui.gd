extends TestCase
## 가꾸는 화면과 화면 틀(G7)의 맞물림(G3): 개발용 띠 스위치, UI 위의 손가락은 땅에 쓰지 않음, 아이템과 작은 벌이 들기.

var main: Node
var tend: Node
var game: Node


func _boot() -> void:
	game = tree.root.get_node("Game")
	main = add_node((load("res://main.tscn") as PackedScene).instantiate())
	tend = main.get_node("Modes/Tend")
	await frames(2)
	game.set_mode("tend")
	game.new_game()
	tend.undo.clear()
	tend.ask_here = false  # 이웃이 있는 칸 묻기는 test_tend_ask.gd에서 봄
	tend.set_tool("")
	tend._touch_zoom_set = true
	await frames(2)


func _win(p: Vector2) -> Vector2:
	return p * (Vector2(tree.root.size) / tree.root.get_visible_rect().size)


func _send(e: InputEvent) -> void:
	Input.parse_input_event(e)
	Input.flush_buffered_events()
	await frames(1)


func _tap(p: Vector2) -> void:
	for down in [true, false]:
		var e := InputEventScreenTouch.new()
		e.position = _win(p)
		e.pressed = down
		await _send(e)


func _click(p: Vector2) -> void:
	for down in [true, false]:
		var e := InputEventMouseButton.new()
		e.button_index = MOUSE_BUTTON_LEFT
		e.position = _win(p)
		e.pressed = down
		await _send(e)


func _tiles() -> Dictionary:
	return game.state.z.field.tiles.duplicate()


func test_개발용_띠는_처음에_꺼짐() -> bool:
	await _boot()
	var box: Control = tend.bar.get_node("Box")
	ok(not tend.dev_bar_on, "처음에는 끔")
	ok(not box.is_visible_in_tree(), "띠가 안 보임")
	ok(not tend.bar.hit(box.get_global_rect().get_center()), "안 보이는 띠는 누름을 막지 않음")
	tend.set_dev_bar(true)
	ok(box.is_visible_in_tree(), "켜면 보임")
	ok(tend.bar.hit(box.get_global_rect().get_center()), "보이는 띠는 막음")
	tend._make_bar()
	ok(tend.bar.get_node("Box").is_visible_in_tree(), "띠를 다시 만들어도 켠 채")
	tend.set_dev_bar(false)
	return true


func test_UI_위의_손가락은_땅에_쓰지_않음() -> bool:
	await _boot()
	tend.set_tool("marsh")
	var p: Vector2 = tend.cell_screen_pos("0,0")
	# 칸 위에 누르는 것을 받는 UI 조각 하나를 덮음
	var layer := CanvasLayer.new()
	var c := Panel.new()
	c.mouse_filter = Control.MOUSE_FILTER_STOP
	c.position = p - Vector2(60, 60)
	c.size = Vector2(120, 120)
	layer.add_child(c)
	add_node(layer)
	await frames(1)
	ok(UiHit.blocks(tree, p), "UiHit이 막는 자리")
	var before := _tiles()
	var m0: float = game.state.money
	await _tap(p)
	eq(_tiles(), before, "손가락: 칸이 그대로")
	eq(game.state.money, m0, "손가락: 돈이 그대로")
	await _click(p)
	eq(_tiles(), before, "마우스: 칸이 그대로")
	# 끌기가 UI 위에서 시작하면 칠하지 않음
	var e := InputEventScreenTouch.new()
	e.position = _win(p)
	e.pressed = true
	await _send(e)
	var d := InputEventScreenDrag.new()
	d.position = _win(tend.cell_screen_pos("2,-1"))
	await _send(d)
	e = e.duplicate()
	e.pressed = false
	e.position = d.position
	await _send(e)
	eq(_tiles(), before, "UI에서 시작한 끌기도 칠하지 않음")
	# 걷어 내면 바뀜
	layer.free()
	await frames(1)
	await _tap(p)
	eq(game.state.z.field.tiles["0,0"], "marsh", "UI가 없으면 바뀜")
	return true


func test_화면_틀의_도구_칸_위() -> bool:
	await _boot()
	var ui: Node = tree.get_first_node_in_group("game_ui")
	ok(ui != null, "화면 틀이 있음")
	if ui == null or ui.get("tools") == null:
		return true
	ui.refresh()
	await frames(2)
	var tb: Control = ui.tools
	ok(tb.is_visible_in_tree(), "가꾸는 화면에서 도구 칸이 보임")
	var p := tb.get_global_rect().get_center()
	ok(UiHit.blocks(tree, p), "도구 칸 가운데는 UiHit이 막음")
	tend.set_tool("water")
	var before := _tiles()
	await _tap(p)
	eq(_tiles(), before, "도구 칸 위를 누르면 땅이 그대로")
	return true


func test_아이템_들기() -> bool:
	await _boot()
	tend.set_item("watergate")
	eq(tend.tool, {"t": "item", "id": "watergate"}, "도구 사전")
	eq(tend.tool_kind(), "item", "갈래")
	eq(tend.tool_id, "watergate", "id")
	eq(tend.cursor_style("0,0"), "ok", "논에는 물꼬를 놓을 수 있음")
	eq(tend.cursor_style("-1,-1"), "block", "풀밭에는 못 놓음")
	eq(tend.cursor_style("3,-3"), "block", "집 칸에는 못 놓음")
	var m0: float = game.state.money
	await _tap(tend.cell_screen_pos("0,0"))
	ok(Num.truthy(game.state.z.field.items.get("0,0", {}).get("watergate")), "누르면 놓임")
	eq(game.state.money, m0 - game.sim.item_cost("field", "watergate"), "돈이 아이템 값만큼 줆")
	eq(tend.group_keys(), ["0,0"], "놓인 칸이 무리로 표시됨")
	eq(tend.cursor_style("0,0"), "ok", "놓인 칸은 거둘 수 있음")
	# 아이템을 든 채 끌면 칠하지 않고 판을 돎
	var az0: float = tend.az
	var a: Vector2 = tend.cell_screen_pos("1,0")
	var e := InputEventScreenTouch.new()
	e.position = _win(a)
	e.pressed = true
	await _send(e)
	for i in range(1, 6):
		var d := InputEventScreenDrag.new()
		d.position = _win(a + Vector2(40 * i, 0))
		await _send(d)
	e = e.duplicate()
	e.pressed = false
	await _send(e)
	ok(not game.state.z.field.items.has("1,0"), "끌어도 놓이지 않음")
	ok(absf(tend.az - az0) > 0.05, "판이 돎")
	# 다시 누르면 거둠, 되돌리기는 놓기 전으로
	await _tap(tend.cell_screen_pos("0,0"))
	ok(not game.state.z.field.items.has("0,0"), "놓인 칸을 누르면 거둠")
	eq(int(game.state.z.field.stock.get("watergate", 0)), 1, "거둔 것은 창고에")
	ok(tend.undo_last(), "되돌림")
	ok(Num.truthy(game.state.z.field.items.get("0,0", {}).get("watergate")), "거두기 전으로")
	ok(tend.undo_last(), "또 되돌림")
	ok(not game.state.z.field.items.has("0,0"), "놓기 전으로")
	eq(game.state.money, m0, "돈도 돌아옴")
	# 아직 열리지 않은 아이템
	tend.set_item("sign")
	eq(tend.cursor_style("0,0"), "block", "살 수 없는 아이템은 막힘")
	return true


func test_작은_벌이_들기() -> bool:
	await _boot()
	tend.set_small()
	eq(tend.tool, {"t": "small"}, "도구 사전")
	var paddies := 0
	for k in game.state.z.field.tiles:
		if game.state.z.field.tiles[k] == "paddy":
			paddies += 1
	eq(tend.group_keys().size(), paddies, "거둘 수 있는 논이 무리로 표시됨")
	eq(tend.cursor_style("-1,-1"), "block", "풀밭은 막힘")
	var m0: float = game.state.money
	# 끌면 이어서 거둠
	var a: Vector2 = tend.cell_screen_pos("0,0")
	var b: Vector2 = tend.cell_screen_pos("2,-1")
	var e := InputEventScreenTouch.new()
	e.position = _win(a)
	e.pressed = true
	await _send(e)
	for i in range(1, 7):
		var d := InputEventScreenDrag.new()
		d.position = _win(a.lerp(b, i / 6.0))
		await _send(d)
	e = e.duplicate()
	e.pressed = false
	e.position = _win(b)
	await _send(e)
	ok(Num.truthy(game.state.z.field.sold.get("0,0")), "첫 칸을 거둠")
	ok(Num.truthy(game.state.z.field.sold.get("2,-1")), "끝 칸을 거둠")
	ok(game.state.money > m0, "돈이 늚")
	eq(tend.cursor_style("0,0"), "block", "거둔 칸은 막힘")
	eq(tend.group_keys().size(), paddies - tend.stroke_info().changed, "거둔 칸은 무리에서 빠짐")
	ok(tend.undo_last(), "되돌림")
	eq(game.state.money, m0, "돈이 돌아옴")
	ok(not game.state.z.field.sold.has("0,0"), "거둔 표시가 지워짐")
	return true


func test_모르는_도구는_손() -> bool:
	await _boot()
	tend.set_tool_dict({"t": "bulldozer"})
	eq(tend.tool, {}, "모르는 갈래는 손으로")
	tend.set_tool_dict({"t": "tile", "id": "wood"})
	eq(tend.tool_id, "wood", "사전으로 땅도 듦")
	tend.set_tool("")
	eq(tend.tool_kind(), "", "손")
	return true


## 도구 없이 칸을 누르면 아래 도구 띠가 한 번 알아보이고 저절로 사라짐. 도구를 들었거나 칸 밖이면 뜨지 않음(마지막 점검)
func test_도구_없이_누르면_도구_띠를_알아보임() -> bool:
	await _boot()
	game.state.tut = {"done": true, "step": 0}
	var ui: GameUi = main.get_node("UI")
	ui.refresh()
	await frames(2)
	var p: Vector2 = tend.cell_screen_pos("0,0")
	var before := _tiles()
	var money: float = game.state.money
	await _tap(p)
	ok(ui.tools._nudge_t >= 0.0, "손가락: 띠가 알아보임")
	eq(_tiles(), before, "땅은 그대로")
	eq(float(game.state.money), money, "돈도 그대로")
	var t0: float = ui.tools._nudge_t
	await _tap(p)
	ok(ui.tools._nudge_t >= t0 or ui.tools._nudge_t < 0.0, "거듭 눌러도 처음부터 다시 하지 않음")
	ui.tools._process(UiToolBar.NUDGE)
	ok(ui.tools._nudge_t < 0.0, "저절로 사라짐")
	await _click(p)
	ok(ui.tools._nudge_t >= 0.0, "마우스도 같음")
	ui.tools._process(UiToolBar.NUDGE)
	tend._on_tap(Vector2(2, 2))
	ok(ui.tools._nudge_t < 0.0, "칸 밖이면 뜨지 않음")
	tend.set_tool("marsh")
	await _tap(p)
	ok(ui.tools._nudge_t < 0.0, "도구를 들었으면 뜨지 않음")
	tend.set_tool("")
	return true
