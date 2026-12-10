extends TestCase
## 가꾸는 화면의 드는 돈 표시(3차 회의, 나영: "얼마인지 몰라서 그냥 무지성으로 가꾸게 된다").
## 칸을 바꾸거나 도구를 놓기 전에 드는 돈, 헐면 돌아오는 돈, 돈이 모자라면 그 까닭이 고르는 단추와 칸 위에 보임.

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
	tend.ask_here = false  # 이웃이 있는 칸 묻기는 test_tend_ask.gd에서 봄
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


func _first(id: String) -> String:
	for k in _Z().tiles.keys():
		if _Z().tiles[k] == id:
			return k
	return ""


func test_칸에_드는_돈이_보임() -> bool:
	await _boot()
	var k := _first("paddy")
	var cost: float = game.sim.tile_cost("field", "marsh")
	var pv := TendText.preview("field", k, {"t": "tile", "id": "marsh"})
	eq(pv.state, "pay", "돈을 내고 바꿈")
	eq(float(pv.cost), cost, "드는 돈이 규칙의 값")
	ok(str(pv.text).contains("돈 " + Num.js_str(cost)), "글에 값: " + str(pv.text))
	# 칸 꼬리표: 마우스를 올린 칸 위에
	tend.set_tool("marsh")
	tend._hover_key = k
	tend._refresh_cursor()
	ok(tend.overlay.tag.visible, "칸 위에 꼬리표가 뜸")
	ok(tend.overlay.tag_label.text.contains("돈 " + Num.js_str(cost)), "꼬리표에 값: " + tend.overlay.tag_label.text)
	tend.set_tool("")
	tend._refresh_cursor()
	ok(not tend.overlay.tag.visible, "도구를 내려놓으면 꼬리표가 사라짐")
	_done()
	return true


func test_헐면_돌아오는_돈이_보임() -> bool:
	await _boot()
	var k := _first("paddy")
	ok(game.sim.apply("field", k, {"t": "tile", "id": "greenhouse"}).get("ok", false), "비닐하우스를 지음")
	var back := TendText.refund_at("field", k)
	var pv := TendText.preview("field", k, {"t": "tile", "id": "marsh"})
	eq(float(pv.back), back, "헐 때 돌아오는 돈은 한 곳(refund_at)에서 읽음")
	if back > 0:
		ok(str(pv.text).contains("헐면 " + Num.js_str(back)), "글에 돌아오는 돈: " + str(pv.text))
	else:
		ok(str(pv.text).contains(TendText.NO_REFUND_LINE), "돌아오지 않으면 그렇다고: " + str(pv.text))
	var m0 := float(game.state.money)
	tend.set_tool("marsh")
	tend._begin_stroke()
	tend.use_cell(k)
	tend._end_stroke()
	eq(float(game.state.money), m0 + float(pv.net), "미리 보인 대로 돈이 바뀜")
	ok(TendText.tile_desc("field", "greenhouse").contains("헐"), "벌이 단추의 풀이에 헐 때 이야기")
	_done()
	return true


func test_돈이_모자라면_까닭이_보임() -> bool:
	await _boot()
	var k := _first("paddy")
	game.state.money = 0.0
	var pv := TendText.preview("field", k, {"t": "tile", "id": "marsh"})
	eq(pv.state, "poor", "돈이 모자람")
	ok(str(pv.text).contains("모자라요") and str(pv.text).contains("지금 0"), "까닭: " + str(pv.text))
	tend.set_tool("marsh")
	tend._begin_stroke()
	var res: Dictionary = tend.use_cell(k)
	tend._end_stroke()
	ok(not res.get("ok", false), "바뀌지 않음")
	ok(str(res.get("sub", "")).contains("들어요"), "알림에 드는 돈: " + str(res.get("sub", "")))
	eq(_Z().tiles[k], "paddy", "칸 그대로")
	# 고르는 단추: 값이 붉고 풀이에 까닭
	ui.state.tab = "tile"
	ui.refresh()
	await frames(1)
	var chip: Button = ui.tools.find_child("Chip_marsh", true, false)
	ok(chip != null and chip.has_meta("poor"), "단추에 돈 모자람 표시")
	ok(chip.tooltip_text.contains("모자라요"), "단추 풀이에 까닭")
	_done()
	return true


func test_돌봄_도구의_값과_거두기() -> bool:
	await _boot()
	var k := _first("paddy")
	var pv := TendText.preview("field", k, {"t": "item", "id": "watergate"})
	eq(pv.state, "pay", "물꼬는 돈을 냄")
	eq(float(pv.cost), game.sim.item_cost("field", "watergate"), "값")
	ok(game.sim.apply("field", k, {"t": "item", "id": "watergate"}).get("ok", false), "놓음")
	eq(TendText.preview("field", k, {"t": "item", "id": "watergate"}).state, "take", "놓인 칸은 거둠")
	game.sim.apply("field", k, {"t": "item", "id": "watergate"})
	var k2 := ""
	for kk in _Z().tiles.keys():
		if _Z().tiles[kk] == "paddy" and kk != k:
			k2 = kk
			break
	eq(TendText.preview("field", k2, {"t": "item", "id": "watergate"}).state, "free", "가진 것이 있으면 돈이 안 듦")
	var w := _first("water")
	if w != "":
		var b := TendText.preview("field", w, {"t": "item", "id": "watergate"})
		eq(b.state, "block", "논이 아닌 칸에는 못 놓음")
		ok(str(b.text).contains("논"), "어디에 놓는지: " + str(b.text))
	_done()
	return true
