extends TestCase
## AI 판단의 근거 창(3차 회의 민영: "근거 보기 누르면 모달창"). 상자 안에 펼치지 않고 따로 뜨는 창으로.
## 닫는 법이 셋(제목 옆 X, 아래 "닫기", 뒤로 가기)이고, 닫으면 시간이 다시 흐름. 폰과 작은 폰, PC에서 창이 화면 안.

var main: Node
var ui: GameUi
var _size0: Vector2i


func _boot(kind: String, size: Vector2i) -> void:
	_size0 = tree.root.size
	UiLayout.override_kind = kind
	GameUi.test_bars_folded = 0
	UiAiPanel.test_more = {}
	UiLayout.use_override_insets = kind == UiLayout.PHONE
	UiLayout.override_insets = Rect2(162, 0, 162, 58) if kind == UiLayout.PHONE else Rect2()
	main = add_node((load("res://main.tscn") as PackedScene).instantiate())
	ui = main.get_node("UI")
	await frames(2)
	Game.new_game("", "")
	Game.state.tut = {"done": true, "step": 0}
	Game._set_input_kind(Game.INPUT_TOUCH if kind == UiLayout.PHONE else Game.INPUT_PC)
	Game.set_mode(Game.MODE_TEND)
	tree.root.size = size
	ui.state.ai_open = true
	ui.state.ai_pc_open = true
	ui.state.basis_open = false
	ui.relayout()
	await frames(3)


func _done() -> void:
	if is_instance_valid(ui) and is_instance_valid(ui.ai) and is_instance_valid(ui.ai.basis):
		ui.ai.basis.close()
	ui.state.basis_open = false
	GameUi.test_bars_folded = -1
	UiLayout.use_override_insets = false
	UiLayout.override_insets = Rect2()
	UiLayout.override_kind = ""
	tree.root.size = _size0
	Game.sim.paused = false
	main.queue_free()
	await frames(2)


func _wait_busy() -> void:
	for i in 300:
		await frames(1)
		if ui.ai.find_child("Busy", true, false) == null:
			break
	await frames(4)


func _press_basis() -> void:
	var b: Button = ui.ai.find_child("Basis", true, false)
	ok(b != null and b.is_visible_in_tree(), "근거 보기 단추가 보임")
	if b != null:
		b.pressed.emit()
	await frames(4)


func _in_screen(tag: String) -> void:
	var s: Rect2 = ui.ai.basis.sheet.get_global_rect()
	var vp := Rect2(Vector2.ZERO, ui.ai.basis.get_viewport_rect().size).grow(1.0)
	ok(vp.encloses(s), tag + ": 창이 화면 안 " + str(s))
	for nm in ["Close", "CloseBottom"]:
		var c: Control = ui.ai.basis.find_child(nm, true, false)
		ok(c != null and c.is_visible_in_tree() and vp.encloses(c.get_global_rect()), tag + ": 닫기(" + nm + ")가 보임")


func _run(kind: String, size: Vector2i, tag: String) -> void:
	await _boot(kind, size)
	ok(is_instance_valid(ui.ai.basis) and ui.ai.basis.is_inside_tree(), tag + ": 근거 창이 화면 틀에 붙음")
	ok(not ui.ai.basis.visible, tag + ": 처음에는 닫힘")
	# 고른 이웃 없이: 구역의 근거만
	await _press_basis()
	ok(ui.ai.basis.visible, tag + ": 근거 보기를 누르면 창이 뜸")
	ok(Game.sim.paused, tag + ": 창이 떠 있는 동안 시간이 멈춤")
	ok(ui.ai.basis.find_child("BasisNote", true, false) != null, tag + ": 구역의 근거")
	ok(ui.ai.basis.find_child("BasisSp", true, false) == null, tag + ": 고른 이웃이 없으면 이웃의 몫이 없음")
	ok(ui.ai.find_child("BasisNote", true, false) == null, tag + ": 상자 안에는 펼치지 않음")
	_in_screen(tag + " 구역")
	(ui.ai.basis.find_child("CloseBottom", true, false) as Button).pressed.emit()
	await frames(2)
	ok(not ui.ai.basis.visible and not Game.sim.paused, tag + ": 아래 닫기로 닫히고 시간이 다시 흐름")
	# 두루미를 고르고
	ui.state.sel_sp = ""
	ui.ai._pick("crane")
	await _wait_busy()
	await _press_basis()
	ok(ui.ai.basis.visible, tag + ": 두루미의 근거 창")
	eq(UiKit.plain(ui.ai.basis.title_lbl.text), "두루미 판단의 근거", tag + ": 제목")
	ok(ui.ai.basis.find_child("BasisSp", true, false) != null, tag + ": 두루미의 몫")
	ok(ui.ai.basis.find_child("Levels", true, false) != null, tag + ": 올 가능성과 머묾")
	_in_screen(tag + " 두루미")
	(ui.ai.basis.find_child("Close", true, false) as Button).pressed.emit()
	await frames(2)
	ok(not ui.ai.basis.visible, tag + ": 위 X로 닫힘")
	# 뒤로 가기(Esc)
	await _press_basis()
	var e := InputEventAction.new()
	e.action = "back"
	e.pressed = true
	Input.parse_input_event(e)
	await frames(3)
	ok(not ui.ai.basis.visible, tag + ": 뒤로 가기로 닫힘")
	# 열린 채로 화면 틀을 다시 지어도 다시 뜸
	await _press_basis()
	ui.relayout()
	await frames(4)
	ok(is_instance_valid(ui.ai.basis) and ui.ai.basis.visible and ui.ai.basis.sp_id == "crane", tag + ": 다시 지어도 열린 채")
	await _done()


func test_폰_근거_창() -> bool:
	await _run(UiLayout.PHONE, Vector2i(1200, 540), "폰")
	return true


func test_작은_폰_근거_창() -> bool:
	await _run(UiLayout.PHONE, Vector2i(1280, 720), "작은 폰")
	return true


func test_PC_근거_창() -> bool:
	await _run(UiLayout.PC, Vector2i(1920, 1080), "PC")
	return true
