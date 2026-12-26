extends TestCase
## 예보 창의 부르는 길 찾기 단추(12월 9일, GD-50 영현이 폰에서 눌러 봄).
## 답 아래의 "칸을 더 적게", "더 많이"는 작은 글이지만 누르는 크기는 btn 이상이고 창 안에 있음.
## 귀띔 칩("습지 +1")과 그 아래 "부르는 길 찾기"가 각자 글 길이만큼이라 어긋났음: 폭이 같음.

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
	var seen_chip := false
	var seen_bar := false
	for id in GameUi.shown_species("field").map(func(s): return s.id):
		if not UiAiPanel.plan_available("field", id):
			continue
		ui.state.sel_sp = ""
		ui.ai._pick(id)
		await _wait_busy()
		var chip: Control = ui.ai.find_child("HintChip", true, false)
		var go: Control = ui.ai.find_child("PlanGo", true, false)
		if chip != null and go != null and chip.is_visible_in_tree():
			seen_chip = true
			ok(absf(chip.size.x - go.size.x) <= 1.0, tag + " " + id + ": 칩과 부르는 길 찾기의 폭이 같음 " + str(chip.size.x) + " / " + str(go.size.x))
			var sr: Rect2 = ui.ai.sheet.get_global_rect().grow(1.0)
			ok(sr.encloses(go.get_parent().get_global_rect()), tag + ": 계획 줄이 창 안")
		ui.ai._ask_plan("field", id)
		for i in 1200:
			await frames(1)
			if ui.ai._plan.res != null:
				break
		await frames(3)
		for nm in ["PlanLess", "PlanMore"]:
			var b: Button = ui.ai.find_child(nm, true, false)
			if b == null:
				continue
			seen_bar = true
			var least := float(UiLayout.MIN_BTN[UiLayout.kind()]) - 0.5
			ok(b.size.x >= least and b.size.y >= least, tag + ": " + nm + " 누르는 크기 " + str(b.size))
			var br := b.get_global_rect()
			ok(br.position.x >= ui.ai.sheet.get_global_rect().position.x and br.end.x <= ui.ai.sheet.get_global_rect().end.x, tag + ": " + nm + "가 창 안")
	ok(seen_bar, tag + ": 더 적게, 더 많이가 나온 판을 지남")
	ok(seen_chip, tag + ": 칩과 부르는 길 찾기가 함께 나온 판을 지남")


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
