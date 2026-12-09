extends TestCase
## AI 판단 창의 계획 줄(12월 9일, GD-50 영현이 폰에서 눌러 봄).
## "- 3칸 +"의 -, +가 테두리 없는 Flat이라 바탕에 그냥 써진 것처럼 보였음: 테두리 있는 단추, 누르는 크기는 btn 이상.
## 귀띔 칩("습지 +1")과 그 아래 "계획 세우기"가 각자 글 길이만큼이라 어긋났음: 폭이 같음.

var main: Node
var ui: GameUi
var _size0: Vector2i


func _boot(kind: String, size: Vector2i) -> void:
	_size0 = tree.root.size
	UiLayout.override_kind = kind
	GameUi.test_bars_folded = 0
	UiLayout.use_override_insets = kind == UiLayout.PHONE
	UiLayout.override_insets = Rect2(162, 0, 162, 58) if kind == UiLayout.PHONE else Rect2()
	main = add_node((load("res://main.tscn") as PackedScene).instantiate())
	ui = main.get_node("UI")
	await frames(2)
	Game.new_game("", "")
	Game.state.tut = {"done": true, "step": 0}
	Game.set_mode(Game.MODE_TEND)
	tree.root.size = size
	ui.state.ai_open = true
	ui.state.ai_pc_open = true
	ui.relayout()
	await frames(2)


func _done() -> void:
	GameUi.test_bars_folded = -1
	UiLayout.use_override_insets = false
	UiLayout.override_insets = Rect2()
	UiLayout.override_kind = ""
	tree.root.size = _size0
	Game.sim.paused = false
	ui.ai._plan = {"key": "", "busy": false, "res": null}
	main.queue_free()
	await frames(2)


func _wait_busy() -> void:
	for i in 300:
		await frames(1)
		if ui.ai.find_child("Busy", true, false) == null:
			break
	await frames(6)


func _check(tag: String) -> void:
	var m: Dictionary = ui.ai.m
	var seen_chip := false
	for id in GameUi.shown_species("field").map(func(s): return s.id):
		if not UiAiPanel.plan_available("field", id):
			continue
		ui.state.sel_sp = ""
		ui.ai._pick(id)
		await _wait_busy()
		for nm in ["PlanLess", "PlanMore"]:
			var b: Button = ui.ai.find_child(nm, true, false)
			ok(b != null, tag + " " + id + ": " + nm)
			if b == null:
				continue
			ok(b.theme_type_variation != "Flat", tag + ": " + nm + "는 Flat이 아님")
			var sb := b.get_theme_stylebox("normal")
			ok(sb is StyleBoxFlat and (sb as StyleBoxFlat).border_width_top > 0, tag + ": " + nm + "에 테두리")
			ok(b.size.x >= float(UiLayout.MIN_BTN[UiLayout.kind()]) - 0.5 and b.size.y >= float(UiLayout.MIN_BTN[UiLayout.kind()]) - 0.5, tag + ": " + nm + " 누르는 크기 " + str(b.size))
		var chip: Control = ui.ai.find_child("HintChip", true, false)
		var go: Control = ui.ai.find_child("PlanGo", true, false)
		if chip != null and go != null and chip.is_visible_in_tree():
			seen_chip = true
			ok(absf(chip.size.x - go.size.x) <= 1.0, tag + " " + id + ": 칩과 계획 세우기의 폭이 같음 " + str(chip.size.x) + " / " + str(go.size.x))
			var sr: Rect2 = ui.ai.sheet.get_global_rect().grow(1.0)
			ok(sr.encloses(go.get_parent().get_global_rect()), tag + ": 계획 줄이 창 안")
	ok(seen_chip, tag + ": 칩과 계획 세우기가 함께 나온 판을 지남")


func test_폰_계획_줄() -> bool:
	await _boot(UiLayout.PHONE, Vector2i(1200, 540))
	await _check("폰")
	await _done()
	return true


func test_PC_계획_줄() -> bool:
	await _boot(UiLayout.PC, Vector2i(1920, 1080))
	await _check("PC")
	await _done()
	return true
