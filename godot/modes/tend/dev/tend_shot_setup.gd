extends RefCounted
## 찍기 도구(tools/shots/)의 가꾸는 화면 장면 넷(G3). sets.json의 tend_* 줄이 부름.
## args.step: 1 처음, 2 물을 고르고 칸 하나에 닿음, 3 끌어 칠하는 중, 4 바꿀 수 없는 칸(집)과 칸의 풀이
##   5 이웃이 앉은 논을 습지로 바꾸려 해 묻기가 뜸, 6 물꼬를 들어 풀이 알림과 칸의 값, 7 돌봄 갈래를 처음 열어 풀이 알림
## 폰 크기 창(size phone)이면 손가락, 아니면 마우스로 함. 판은 장면마다 새로 엶

const DEV := 7

var tree: SceneTree
var tend: Node


func shot_setup(main: Node, scene: Dictionary) -> void:
	tree = main.get_tree()
	var game: Node = tree.root.get_node("Game")
	var phone: bool = scene.get("size", "pc") == "phone"
	var step: int = int(scene.get("args", {}).get("step", 1))
	tend = main.get_node("Modes/Tend")
	tend.only_mouse_device = DEV
	game.new_game()
	if phone:
		game.settings.set_value("ui/layout", "phone")  # 찍기 도구가 바꿔 끼운 임시 설정
		game._set_input_kind("touch")
		tend._make_bar()
		tend.fit_touch_zoom()
	else:
		game._set_input_kind("pc")
	await _wait(2)
	# 글 줄인 화면 초안(args.compact): 칸 갈래를 펴고, 켰으면 논 칩을 길게 누른 말풍선까지
	if scene.get("args", {}).has("compact"):
		var ui: Node = main.get_node("UI")
		UiToolBar.compact = bool(scene.args.compact)
		ui.state.tab = "tile"
		ui.refresh()
		await _wait(2)
		var c: Button = ui.tools.find_child("Chip_paddy", true, false)
		if UiToolBar.compact and c != null:
			UiTileIcons.show_balloon(c, str(c.get_meta("line")), ui.m, ui.tools)
		await _wait(2)
		return
	if step == 1:
		return
	if step >= 5:
		await _night(main, game, phone, step)
		return
	tend.set_tool("water")
	if step == 2:
		var p: Vector2 = tend.cell_screen_pos("0,1")
		if phone:
			await _touch(p, true)  # 손가락을 댄 채 찍음
		else:
			await _move(p)
		return
	var a: Vector2 = tend.cell_screen_pos("-1,1")
	var b: Vector2 = tend.cell_screen_pos("2,-1")
	if phone:
		await _touch(a, true)
		for i in range(1, 13):
			await _drag(a.lerp(b, i / 12.0))
	else:
		await _move(a)
		await _button(a, true)
		for i in range(1, 13):
			await _move(a.lerp(b, i / 12.0), MOUSE_BUTTON_MASK_LEFT)
	if step == 3:
		return
	if phone:
		await _touch(b, false)
	else:
		await _button(b, false)
	var h: Vector2 = tend.cell_screen_pos("3,-3")
	if phone:
		await _touch(h, true)  # 기다리는 동안 길게 누르기가 됨
	else:
		await _move(h)  # 기다리는 동안 풀이가 뜸


## 3차 회의 피드백 장면(5~7)
func _night(main: Node, game: Node, phone: bool, step: int) -> void:
	var ui: Node = main.get_node("UI")
	var Z: Dictionary = game.state.z.field
	var k := ""
	for kk in ["0,1", "1,0", "-1,1", "1,-1", "0,-1"]:
		if Z.tiles.get(kk) == "paddy":
			k = kk
			break
	if k == "":
		for kk in Z.tiles:
			if Z.tiles[kk] == "paddy":
				k = kk
				break
	var p: Vector2 = tend.cell_screen_pos(k)
	match step:
		5:
			Z.here.clear()
			Z.here["crane"] = {"cell": k}
			game.state.money = 40.0
			ui.tools.pick({"t": "tile", "id": "marsh"})
			await _wait(2)
			if phone:
				await _touch(p, true)
				await _touch(p, false)
			else:
				await _move(p)
				await _button(p, true)
				await _button(p, false)
		6:
			game.state.money = 40.0
			ui.state.tab = "care"
			ui.refresh()
			ui.tools.pick({"t": "item", "id": "watergate"})
			await _wait(2)
			if phone:
				await _touch(p, true)
			else:
				await _move(p)
		7:
			UiToolBar._care_told = false
			ui.refresh()
			await _wait(1)
			var tab: Button = ui.tools.find_child("Tab_care", true, false)
			if tab != null:
				tab.pressed.emit()
	await _wait(3)


func _wait(n: int) -> void:
	for i in n:
		await tree.process_frame


func _win(p: Vector2) -> Vector2:
	return p * (Vector2(tree.root.size) / tree.root.get_visible_rect().size)


func _send(e: InputEvent) -> void:
	Input.parse_input_event(e)
	Input.flush_buffered_events()
	await _wait(1)


func _touch(p: Vector2, down: bool) -> void:
	var e := InputEventScreenTouch.new()
	e.position = _win(p)
	e.pressed = down
	await _send(e)


func _drag(p: Vector2) -> void:
	var e := InputEventScreenDrag.new()
	e.position = _win(p)
	await _send(e)


func _move(p: Vector2, mask: int = 0) -> void:
	var e := InputEventMouseMotion.new()
	e.position = _win(p)
	e.button_mask = mask
	e.device = DEV
	await _send(e)


func _button(p: Vector2, down: bool) -> void:
	var e := InputEventMouseButton.new()
	e.button_index = MOUSE_BUTTON_LEFT
	e.position = _win(p)
	e.pressed = down
	e.device = DEV
	await _send(e)
