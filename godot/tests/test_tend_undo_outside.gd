extends TestCase
## 가꾸는 화면의 되돌리기와 붓 밖의 일(G3).
## 붓 밖에서 판이나 돈이 바뀌면(땅 넓히기, 벌이, 손님, 불청객 걷기, 흔적, 해 넘김, 다른 데서 칸 바꾸기)
## 되돌리기 기록을 비움. 그러지 않으면 "이번에 N 씀"에 붓 밖의 돈이 섞이고, 되돌리면 붓 밖의 일까지 함께 뒤집힘.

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
	game.state.money = 500.0
	tend.undo.clear()
	tend.ask_here = false  # 이웃이 있는 칸 묻기는 test_tend_ask.gd에서 봄
	tend.set_tool("")
	await frames(2)


func _done() -> void:
	tend.set_tool("")
	UiLayout.override_kind = ""
	tree.root.size = _size0
	game.sim.paused = false


func _Z() -> Dictionary:
	return game.state.z.field


func _paddy() -> String:
	for k in _Z().tiles.keys():
		if _Z().tiles[k] == "paddy":
			return k
	return ""


## 한 붓(누르기 한 번)으로 논 한 칸을 습지로 칠함. 칠한 칸을 돌려줌
func _paint_one() -> String:
	tend.set_tool("marsh")
	var k := _paddy()
	tend._begin_stroke()
	tend.use_cell(k)
	tend._end_stroke()
	tend.set_tool("")
	return k


func _undo_btn() -> Button:
	ui.refresh()
	return ui.tools.find_child("Undo", true, false)


func _changed_text() -> String:
	var l: Label = ui.tools.find_child("Changed", true, false)
	return l.text if l != null and l.visible else ""


func _bar_on_earn() -> void:
	ui.state.tab = "earn"
	ui.refresh()
	await frames(1)


func test_칠하고_넓히면_기록이_비고_쓴_돈이_섞이지_않음() -> bool:
	await _boot()
	var k := _paint_one()
	eq(_Z().tiles[k], "marsh", "칠함")
	ok(tend.can_undo(), "되돌릴 것이 있음")
	await _bar_on_earn()
	ok(not _undo_btn().disabled, "칠한 뒤 되돌리기 단추가 켜짐")
	var t0 := _changed_text()
	ok(t0.contains("1칸 바뀜") and t0.contains("이번에 3 씀"), "칠한 뒤 글: " + t0)
	# 영현이 본 길: 벌이 칸에서 땅 넓히기를 누름(G7 도구 칸의 단추)
	var chip: Button = ui.tools.find_child("Chip_expand", true, false)
	ok(chip != null and not chip.disabled, "땅 넓히기 단추가 있음")
	var m0 := float(game.state.money)
	var r0 := int(_Z().rings)
	chip.pressed.emit()
	await frames(1)
	eq(int(_Z().rings), r0 + 1, "한 겹 넓힘")
	ok(float(game.state.money) < m0, "넓히는 데 돈이 듦")
	ok(not tend.can_undo(), "넓히면 되돌리기 기록을 비움")
	ok(_undo_btn().disabled, "되돌리기 단추가 꺼짐")
	eq(_changed_text(), "", "N칸 바뀜과 이번에 N 씀이 사라짐")
	eq(ui.tools.spent(), null, "쓴 돈을 셈하지 않음")
	_done()
	return true


func test_칠하고_넓히고_되돌려도_돈과_칸과_둘레가_맞음() -> bool:
	await _boot()
	var k := _paint_one()
	var r0 := int(_Z().rings)
	var r := game.sim.expand("field") as Dictionary
	ok(r.get("ok", false), "넓힘")
	var money := float(game.state.money)
	var tiles: Dictionary = _Z().tiles.duplicate()
	ok(not tend.undo_last(), "되돌릴 것이 없음")
	eq(float(game.state.money), money, "돈 그대로(넓힌 값을 돌려받지 않음)")
	eq(int(_Z().rings), r0 + 1, "둘레 그대로")
	eq(_Z().tiles.size(), tiles.size(), "늘어난 칸 그대로")
	eq(_Z().tiles[k], "marsh", "칠한 칸 그대로")
	var outer := 0
	for kk in Hex.ring(r0 + 1):
		if _Z().tiles.has(kk):
			outer += 1
	eq(outer, Hex.ring(r0 + 1).size(), "새 둘레 칸이 모두 판에 있음")
	_done()
	return true


func test_붓_밖의_돈과_판의_일은_기록을_비움() -> bool:
	await _boot()
	var Z := _Z()
	var cases := {
		"도감에 적기": func(): game.sim.record("wfgoose"),
		"폐비닐 줍기": func():
			Z.trash.append({"key": "0,0", "got": false})
			game.sim.pick_trash("field", Z.trash.size() - 1),
		"손님 받기": func():
			Z.guest = {"state": "waiting"}
			game.sim.answer_guest("field", true),
		"불청객 걷기": func():
			Z.intruder = {"id": game.content.intruder.keys()[0]}
			game.sim.fix_intruder("field"),
		"흔적 찾기": func():
			Z.traces.append({"sp": "wfgoose", "type": "foot", "found": false, "key": "0,0"})
			game.sim.find_trace("field", Z.traces.size() - 1),
		"다른 데서 칸 바꾸기": func():
			game.sim.apply("field", _paddy(), {"t": "tile", "id": "marsh"}),
		"해 넘김": func(): game.sim.new_year(),
		"돈만 바뀜(개발 설정)": func(): game.state.money = float(game.state.money) + 50,
	}
	for name in cases:
		_paint_one()
		ok(tend.can_undo(), name + ": 칠한 뒤 되돌릴 것이 있음")
		var money_before := float(game.state.money)
		var tally_before = game.state.get("tally", {}).duplicate(true)
		(cases[name] as Callable).call()
		await frames(1)
		var money_after := float(game.state.money)
		ok(not tend.can_undo(), name + ": 기록을 비움")
		ok(not tend.undo_last(), name + ": 되돌려도 아무것도 바뀌지 않음")
		eq(float(game.state.money), money_after, name + ": 돈이 그대로")
		if name == "흔적 찾기" or name == "폐비닐 줍기":
			ok(game.state.get("tally", {}) != tally_before, name + ": 쌓인 셈이 그대로")
		ok(_undo_btn().disabled, name + ": 단추가 꺼짐")
		eq(_changed_text(), "", name + ": 글이 사라짐")
		if name != "흔적 찾기" and name != "다른 데서 칸 바꾸기" and name != "해 넘김":
			ok(money_after != money_before, name + ": 돈이 실제로 바뀐 길임")
	_done()
	return true


func test_붓_밖에서_아무_일도_없으면_되돌릴_수_있음() -> bool:
	await _boot()
	var m0 := float(game.state.money)
	var k1 := _paint_one()
	var m1 := float(game.state.money)
	var k2 := _paint_one()
	ok(float(game.state.money) < m1, "둘째 붓에도 돈이 듦")
	eq(tend.undo.stack.size(), 2, "붓 둘")
	ui.refresh()
	game.sim.tick(0.5)
	await frames(1)
	ok(tend.can_undo(), "시간만 흐르면 그대로")
	ok(tend.undo_last(), "되돌림")
	eq(_Z().tiles[k2], "paddy", "둘째 칸이 돌아옴")
	eq(float(game.state.money), m1, "둘째 붓의 돈이 돌아옴")
	ok(tend.can_undo(), "되돌린 뒤에도 첫 붓은 남음")
	ok(tend.undo_last(), "첫 붓도 되돌림")
	eq(_Z().tiles[k1], "paddy", "첫 칸이 돌아옴")
	eq(float(game.state.money), m0, "첫 붓의 돈도 돌아옴")
	_done()
	return true


## 되돌리기가 건드리는 몫(돈, 칸, 둘레, 셈)을 바꾸지 않는 일은 기록을 남김. 되돌려도 그 일은 그대로임
func test_손님을_돌려보내도_칠한_것은_되돌릴_수_있음() -> bool:
	await _boot()
	var m0 := float(game.state.money)
	var k := _paint_one()
	_Z().guest = {"state": "waiting"}
	game.sim.answer_guest("field", false)
	await frames(1)
	ok(tend.can_undo(), "기록이 남음")
	ok(tend.undo_last(), "되돌림")
	eq(_Z().tiles[k], "paddy", "칸이 돌아옴")
	eq(float(game.state.money), m0, "돈이 돌아옴")
	eq(_Z().guest.state, "sent", "돌려보낸 손님은 그대로")
	_done()
	return true
