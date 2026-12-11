extends TestCase
## 돌봄 도구의 풀이(3차 회의, 민영: 설명이 물꼬만 뜬다). 네 구역의 돌봄 도구 모두
## 무엇을 하는지, 어디에 놓는지, 어느 이웃에게 좋은지(또는 이 구역 이웃 모두에게 좋다는 것)가 뜸.

var game: Node
var main: Node
var ui: GameUi
var tend: Node
var _size0: Vector2i
var _toasts: Array = []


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
	await frames(2)


func _done() -> void:
	tend.set_tool("")
	UiLayout.override_kind = ""
	tree.root.size = _size0
	game.sim.paused = false


func test_네_구역의_돌봄_도구_모두_풀이가_있음() -> bool:
	await _boot()
	for zid in ["field", "stream", "forest", "coast"]:
		var z: Dictionary = game.content.zone(zid)
		ok(z.items.size() > 0, zid + ": 돌봄 도구가 있음")
		for it in z.items:
			var d := TendText.item_desc(zid, it.id)
			var nm: String = zid + " " + str(it.name)
			ok(d.contains(str(it.get("does", "")).trim_suffix(".")), nm + ": 무엇을 하는지")
			ok(d.contains("놓아요"), nm + ": 어디에 놓는지")
			ok(d.contains("좋아해요") or d.contains(TendText.CARE_LINE), nm + ": 누구에게 좋은지")
			for who in TendText.item_likers(zid, it.id):
				ok(d.contains(who), nm + ": 좋아하는 이웃 " + who)
			ok(d.contains("돈"), nm + ": 돈")
	_done()
	return true


func test_돌봄_도구를_들면_풀이가_알림으로_뜸() -> bool:
	await _boot()
	_toasts.clear()
	var f := func(msg, sub, _ms): _toasts.append([msg, sub])
	Bus.toast.connect(f)
	var zid: String = ui.zone_id()
	for it in game.content.zone(zid).items:
		_toasts.clear()
		ui.tools.pick({"t": "item", "id": it.id})
		ok(_toasts.size() == 1 and str(_toasts[0][1]) == TendText.item_desc(zid, it.id), str(it.name) + ": 들면 풀이가 뜸")
		ui.tools.pick({"t": "item", "id": it.id})
	ui.state.tab = "care"
	ui.refresh()
	await frames(1)
	var chip: Button = ui.tools.find_child("Chip_watergate", true, false)
	ok(chip != null and chip.tooltip_text.contains("놓아요"), "단추 풀이에도 같은 글")
	Bus.toast.disconnect(f)
	_done()
	return true


## '돌봄'이 무엇인지 풀어 씀(3차 회의, 준형: 돌봄을 놓으면 뭐가 좋은지 설명이 부족하다)
func test_돌봄_갈래의_뜻을_풀어_씀() -> bool:
	await _boot()
	UiToolBar._care_told = false
	ui.refresh()
	await frames(1)
	var tab: Button = ui.tools.find_child("Tab_care", true, false)
	ok(tab != null and tab.tooltip_text.contains(TendText.CARE_LINE.trim_suffix(".").substr(0, 8)), "갈래 단추 풀이: " + (tab.tooltip_text if tab != null else ""))
	_toasts.clear()
	var f := func(msg, sub, _ms): _toasts.append([msg, sub])
	Bus.toast.connect(f)
	tab.pressed.emit()
	ok(_toasts.size() == 1 and str(_toasts[0][1]).contains("칸에 놓는 물건"), "처음 열면 풀이가 뜸")
	_toasts.clear()
	tab = ui.tools.find_child("Tab_care", true, false)
	tab.pressed.emit()
	eq(_toasts.size(), 0, "두 번째부터는 띄우지 않음")
	Bus.toast.disconnect(f)
	var tut := UiTutorial.new()
	for tip in tut._tip_list():
		if tip[0] == "care":
			ok(str(tip[2]).contains("날마다 더 편안해져요"), "첫 아침 안내의 돌봄 줄이 무엇이 좋은지 말함")
		if tip[0] == "watergate":
			ok(str(tip[2]).contains("좋아해요"), "물꼬 줄이 누구에게 좋은지 말함")
	tut.free()
	_done()
	return true
