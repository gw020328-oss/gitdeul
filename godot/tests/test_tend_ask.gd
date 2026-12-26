extends TestCase
## 이웃이 와 있는 칸을 바꾸려 하면 한 번 물음(3차 회의, 규원이 고름). 판 위의 이웃 자리 표시는 test_tend_neighbour_marks.gd(GD-64).
## 같은 날 같은 칸은 다시 묻지 않음.

var game: Node
var main: Node
var ui: GameUi
var tend: Node
var _size0: Vector2i


func _boot() -> void:
	game = tree.root.get_node("Game")
	_size0 = tree.root.size
	UiLayout.override_kind = UiLayout.PC
	main = add_node((load("res://main.tscn") as PackedScene).instantiate())
	ui = main.get_node("UI")
	tend = main.get_node("Modes/Tend")
	await frames(2)
	game.new_game()
	game.set_mode(Game.MODE_TEND)
	tree.root.size = Vector2i(1920, 1080)
	ui.relayout()
	game.state.money = 100.0
	tend.undo.clear()
	tend.set_tool("")
	tend._touch_zoom_set = true
	await frames(2)


func _done() -> void:
	tend.set_tool("")
	UiLayout.override_kind = ""
	tree.root.size = _size0
	game.sim.paused = false


func _Z() -> Dictionary:
	return game.state.z.field


## 이웃이 없는 논 칸 하나에 두루미를 앉힘
func _sit() -> String:
	_Z().here.clear()
	for k in _Z().tiles.keys():
		if _Z().tiles[k] == "paddy":
			_Z().here["crane"] = {"cell": k}
			return k
	return ""


func _tap_cell(k: String) -> Dictionary:
	tend._begin_stroke()
	var r: Dictionary = tend.use_cell(k)
	tend._end_stroke()
	return r


func test_이웃이_있는_칸은_한_번_물음() -> bool:
	await _boot()
	var k := _sit()
	eq(tend.neighbour_at(k), "crane", "두루미가 앉은 칸")
	tend.set_tool("marsh")
	var r := _tap_cell(k)
	ok(r.get("ask", false), "바꾸지 않고 물음")
	eq(_Z().tiles[k], "paddy", "칸 그대로")
	ok(tend.overlay.asking(), "묻기가 뜸")
	ok(tend.overlay.ask_label.text.contains("이웃이 있어요") and tend.overlay.ask_label.text.contains("놀라요"), "묻는 글: " + tend.overlay.ask_label.text)
	ok(not tend.overlay.tag.visible, "묻는 동안 값 꼬리표는 숨김")
	var p: Vector2 = tend.overlay.ask_yes.get_global_rect().get_center()
	ok(UiHit.blocks(tree, p), "묻기 위를 눌러도 땅으로 가지 않음")
	tend.overlay.ask_yes.pressed.emit()
	await frames(1)
	ok(not tend.overlay.asking(), "답하면 닫힘")
	eq(_Z().tiles[k], "marsh", "바꾸기를 고르면 바뀜")
	ok(Num.truthy(_Z().here.crane.get("away")), "이웃은 놀라 자리를 비킴(규칙 그대로)")
	ok(tend.can_undo(), "되돌리기에 쌓임")
	_done()
	return true


func test_두기를_고르면_그대로이고_같은_날은_다시_묻지_않음() -> bool:
	await _boot()
	var k := _sit()
	tend.set_tool("marsh")
	_tap_cell(k)
	ok(tend.overlay.asking(), "물음")
	tend.overlay.ask_no.pressed.emit()
	await frames(1)
	eq(_Z().tiles[k], "paddy", "두기면 그대로")
	ok(not tend.can_undo(), "쌓인 것 없음")
	var r := _tap_cell(k)
	ok(not r.get("ask", false), "같은 날 같은 칸은 다시 묻지 않음")
	eq(_Z().tiles[k], "marsh", "바로 바뀜")
	_done()
	return true


func test_이웃이_없거나_돌봄이면_묻지_않음() -> bool:
	await _boot()
	var k := _sit()
	var other := ""
	for kk in _Z().tiles.keys():
		if _Z().tiles[kk] == "paddy" and kk != k:
			other = kk
			break
	tend.set_tool("marsh")
	var r := _tap_cell(other)
	ok(not r.get("ask", false) and r.get("ok", false), "이웃이 없는 칸은 바로 바뀜")
	_Z().here.crane.away = true
	ok(tend.neighbour_at(k) == "", "비킨 이웃은 치지 않음")
	_Z().here.crane.erase("away")
	tend.set_item("watergate")
	r = _tap_cell(k)
	ok(not r.get("ask", false) and r.get("ok", false), "돌봄 놓기는 이웃을 놀래지 않으므로 묻지 않음")
	_done()
	return true


func test_다른_날에는_다시_물음() -> bool:
	await _boot()
	var k := _sit()
	tend.set_tool("marsh")
	_tap_cell(k)
	tend.overlay.ask_no.pressed.emit()
	game.state.day = int(game.state.day) + 1
	var r := _tap_cell(k)
	ok(r.get("ask", false), "날이 바뀌면 다시 물음")
	tend.set_tool("")
	ok(not tend.overlay.asking(), "도구를 바꾸면 묻기를 닫음")
	_done()
	return true
