extends TestCase
## 화면 틀(G7)의 배치: 폰 배치(1200x540, 1280x720)와 PC 배치(1920x1080, 1280x720)에서
## 조각들이 겹치거나 화면(노치 안쪽) 밖으로 잘리지 않는지, 가장 작은 글자와 누르는 것의 높이가 설계 6장 기준 위인지.

const CASES := [
	# 배치, 창, 노치 흉내
	[UiLayout.PHONE, Vector2i(1200, 540), true],
	[UiLayout.PHONE, Vector2i(1280, 720), true],
	[UiLayout.PC, Vector2i(1920, 1080), false],
	[UiLayout.PC, Vector2i(1280, 720), false],
]
## 아이폰 가로의 안전 영역을 기준 화소로 어림(노치 쪽 59pt, 아래 21pt를 높이 393pt에 맞춤)
const PHONE_INSETS := Rect2(162, 0, 162, 58)

var game: Node
var main: Node
var ui: GameUi
var _size0: Vector2i


func _boot() -> void:
	game = tree.root.get_node("Game")
	_size0 = tree.root.size
	main = add_node((load("res://main.tscn") as PackedScene).instantiate())
	ui = main.get_node("UI")
	await frames(2)
	game.new_game()
	game.set_mode(Game.MODE_TEND)
	await frames(2)


func _cfg(kind: String, win: Vector2i, notch: bool, input: String, mode: String) -> void:
	UiLayout.override_kind = kind
	UiLayout.use_override_insets = notch
	UiLayout.override_insets = PHONE_INSETS if notch else Rect2()
	tree.root.size = win
	if game.mode != mode:
		game.set_mode(mode)
	game._set_input_kind(input)
	ui.relayout()
	await frames(2)
	ui.relayout()
	await frames(1)


func _done() -> void:
	UiLayout.override_kind = ""
	UiLayout.use_override_insets = false
	tree.root.size = _size0
	game._set_input_kind(Game.INPUT_PC)
	game.set_mode(Game.MODE_TEND)


## 화면 위의 큰 조각들(겹치면 안 되는 것)
func _boxes(mode: String) -> Dictionary:
	var b := {}
	b["화면 바꾸기"] = ui.top.mode_btn
	b["위 띠"] = ui.top.info
	if ui.top.sleep_btn.visible:
		b["잠자리"] = ui.top.sleep_btn
	b["소식 단추"] = ui.news.head_btn
	if ui.news.card.visible:
		b["소식"] = ui.news.card
	if ui.news.guest.visible:
		b["손님"] = ui.news.guest
	if mode == Game.MODE_TEND:
		b["AI"] = ui.ai.sheet if ui.ai.sheet.visible else ui.ai.tab
		b["도구 칸"] = ui.tools
	else:
		if ui.walkbar.buttons.visible:
			b["걷기 단추"] = ui.walkbar.buttons
		if ui.walkbar.hint.visible:
			b["키 안내"] = ui.walkbar.hint
	return b


func _check_case(kind: String, win: Vector2i, notch: bool, input: String, mode: String) -> void:
	await _cfg(kind, win, notch, input, mode)
	var tag := "%s %dx%d %s %s" % [kind, win.x, win.y, input, mode]
	var vp := tree.root.get_visible_rect().size
	var ins: Rect2 = PHONE_INSETS if notch else Rect2()
	var safe := Rect2(ins.position.x, ins.position.y, vp.x - ins.position.x - ins.size.x, vp.y - ins.position.y - ins.size.y)
	var boxes := _boxes(mode)
	var names: Array = boxes.keys()
	for n in names:
		var c: Control = boxes[n]
		ok(c.is_visible_in_tree(), tag + ": " + n + " 보임")
		var r := c.get_global_rect()
		ok(safe.grow(0.5).encloses(r), tag + ": " + n + " 이(가) 화면(안전 영역) 안 " + str(r) + " / " + str(safe))
	for i in names.size():
		for j in range(i + 1, names.size()):
			var a: Rect2 = (boxes[names[i]] as Control).get_global_rect()
			var bb: Rect2 = (boxes[names[j]] as Control).get_global_rect()
			var hit := a.grow(-0.5).intersects(bb.grow(-0.5))
			ok(not hit, tag + ": " + names[i] + "와 " + names[j] + " 겹치지 않음 " + str(a) + " " + str(bb))
	_check_text(tag, kind)
	# 알림은 다른 조각과 겹치지 않음(폰은 위 띠 줄의 빈자리)
	Bus.toast.emit("2일째 아침 · 큰고니와 쇠기러기가 새로 왔어요", "둘째 줄", 0)
	await frames(2)
	var live: Array = ui.toasts.get_children().filter(func(c): return not c.is_queued_for_deletion())
	if live.size() > 0:
		var tr: Rect2 = (live[-1] as Control).get_global_rect()
		ok(safe.grow(0.5).encloses(tr), tag + ": 알림이 화면 안 " + str(tr))
		for n in names:
			if n in ["소식", "손님"] and kind == UiLayout.PC:
				continue
			ok(not tr.grow(-0.5).intersects((boxes[n] as Control).get_global_rect().grow(-0.5)), tag + ": 알림과 " + n + " 겹치지 않음")
	# 결산 창과 그 단추가 화면 안
	if mode == Game.MODE_TEND:
		ui.open_settlement(true)
		await frames(2)
		var sh: Control = ui.settlement.get_node("Sheet")
		ok(safe.grow(0.5).encloses(sh.get_global_rect()), tag + ": 결산 창이 화면 안 " + str(sh.get_global_rect()))
		var sl: Control = ui.settlement.find_child("Sleep", true, false)
		ok(safe.grow(0.5).encloses(sl.get_global_rect()), tag + ": 잠자리에 들기 단추가 화면 안 " + str(sl.get_global_rect()))
		ui.settlement.close()
		await frames(1)


## 글자의 크기, 잘림, 누르는 것의 높이
func _check_text(tag: String, kind: String) -> void:
	var min_small: int = UiLayout.MIN_SMALL[kind]
	var min_btn: int = UiLayout.MIN_BTN[kind]
	var smallest := 9999
	var short_btn := ""
	var clipped := ""
	for c in ui.root.find_children("*", "Control", true, false):
		var ctl := c as Control
		if not ctl.is_visible_in_tree():
			continue
		if ctl is Label or ctl is Button:
			var fs := ctl.get_theme_font_size("font_size")
			if (ctl is Label and (ctl as Label).text != "") or (ctl is Button and (ctl as Button).text.strip_edges() != ""):
				smallest = mini(smallest, fs)
		if ctl is Button and ctl.size.y < min_btn - 0.5:
			short_btn += " " + str(ctl.name) + "(" + str(ctl.size.y) + ")"
		if ctl is Label:
			var l := ctl as Label
			if l.autowrap_mode == TextServer.AUTOWRAP_OFF and l.text != "" and l.get_minimum_size().x > l.size.x + 1.0:
				clipped += " " + l.text
	ok(smallest >= min_small, tag + ": 가장 작은 글자 " + str(smallest) + " >= " + str(min_small))
	ok(short_btn == "", tag + ": 누르는 것의 높이 " + str(min_btn) + " 이상." + short_btn)
	ok(clipped == "", tag + ": 잘린 글 없음." + clipped)


func test_네_크기에서_겹침과_잘림이_없음() -> bool:
	await _boot()
	for cs in CASES:
		var kind: String = cs[0]
		var input := Game.INPUT_TOUCH if kind == UiLayout.PHONE else Game.INPUT_PC
		ui.state.ai_open = false
		ui.state.news_open = false
		await _check_case(kind, cs[1], cs[2], input, Game.MODE_TEND)
		await _check_case(kind, cs[1], cs[2], input, Game.MODE_WALK)
	_done()
	return true


func test_폰에서_펼친_서랍도_겹치지_않음() -> bool:
	await _boot()
	for win in [Vector2i(1200, 540), Vector2i(1280, 720)]:
		ui.state.ai_open = false
		ui.state.news_open = false
		await _cfg(UiLayout.PHONE, win, true, Game.INPUT_TOUCH, Game.MODE_TEND)
		ui.news.head_btn.pressed.emit()
		await frames(1)
		ok(ui.news.card.visible, "소식을 펼침")
		await _check_case(UiLayout.PHONE, win, true, Game.INPUT_TOUCH, Game.MODE_TEND)
		ui.ai._set_open(true)
		await frames(1)
		ok(not ui.news.card.visible, "AI를 펼치면 소식은 접힘(폰은 하나만)")
		await _check_case(UiLayout.PHONE, win, true, Game.INPUT_TOUCH, Game.MODE_TEND)
	ui.state.ai_open = false
	ui.state.news_open = false
	_done()
	return true


func test_폰은_접고_PC는_펼침() -> bool:
	await _boot()
	ui.state.ai_open = false
	ui.state.news_open = false
	ui.state.ai_pc_open = true
	ui.state.news_pc_open = true
	await _cfg(UiLayout.PHONE, Vector2i(1200, 540), true, Game.INPUT_TOUCH, Game.MODE_TEND)
	ok(ui.ai.tab.visible and not ui.ai.sheet.visible, "폰: AI는 접혀 개수만")
	ok(not ui.news.card.visible, "폰: 소식은 접힘")
	ok(not ui.top.ttl.visible, "폰: 구역 이름은 빼고 기호만")
	await _cfg(UiLayout.PC, Vector2i(1920, 1080), false, Game.INPUT_PC, Game.MODE_TEND)
	ok(ui.ai.sheet.visible and not ui.ai.tab.visible, "PC: AI는 펼침")
	# 글 줄인 화면(GD-67 기본)이면 PC도 소식은 접힌 단추, 구역 이름은 기호만. 글 꼴이면 1.0대로 펼침과 이름
	var small := UiToolBar.compact_on()
	eq(ui.news.card.visible, not small, "PC: 소식은 글 꼴이면 펼침, 글 줄인 화면이면 접힘")
	eq(ui.top.ttl.visible, not small, "PC: 구역 이름은 글 꼴에서만")
	_done()
	return true


func test_손가락과_PC로_바꾸면_단추와_안내가_바뀜() -> bool:
	await _boot()
	await _cfg(UiLayout.PC, Vector2i(1280, 720), false, Game.INPUT_PC, Game.MODE_WALK)
	ok(ui.walkbar.hint.visible, "PC: 키 안내")
	ok(not ui.walkbar.buttons.visible, "PC: 큰 단추 없음")
	ok(ui.top.mode_btn.text.contains("M"), "PC: 화면 바꾸기에 키 M")
	game._set_input_kind(Game.INPUT_TOUCH)
	await frames(2)
	ok(ui.walkbar.buttons.visible, "손가락: 큰 단추")
	ok(not ui.walkbar.hint.visible, "손가락: 키 안내 없음")
	ok(not ui.top.mode_btn.text.contains("M"), "손가락: 키 글자 없음")
	var sit: Button = ui.walkbar.buttons.get_node("Sit")
	ok(sit.size.y >= UiLayout.MIN_BTN[UiLayout.PC], "손가락: 앉기 단추")
	game._set_input_kind(Game.INPUT_PC)
	await frames(2)
	ok(ui.walkbar.hint.visible and not ui.walkbar.buttons.visible, "다시 PC")
	_done()
	return true


func test_배치_값의_기준() -> bool:
	UiLayout.override_kind = UiLayout.PHONE
	var m := UiLayout.metrics()
	ok(int(m.body) >= 32 and int(m.small) >= 26 and int(m.btn) >= 96, "폰: 본문 32, 작은 글 26, 단추 96 이상")
	UiLayout.override_kind = UiLayout.PC
	m = UiLayout.metrics()
	ok(int(m.body) >= 20 and int(m.small) >= 16 and int(m.btn) >= 48, "PC: 본문 20, 작은 글 16, 단추 48 이상")
	UiLayout.override_kind = ""
	return true


func test_작은_창은_내용만큼이고_화면_안() -> bool:
	await _boot()
	for cs in CASES:
		await _cfg(cs[0], cs[1], cs[2], Game.INPUT_TOUCH if cs[0] == UiLayout.PHONE else Game.INPUT_PC, Game.MODE_TEND)
		var tag := "%s %dx%d" % [cs[0], cs[1].x, cs[1].y]
		var vp := tree.root.get_visible_rect().size
		var ins: Rect2 = PHONE_INSETS if cs[2] else Rect2()
		var safe := Rect2(ins.position.x, ins.position.y, vp.x - ins.position.x - ins.size.x, vp.y - ins.position.y - ins.size.y)
		for which in ["intro", "year_end", "ending"]:
			var sh: UiSheet = ui.get(which)
			match which:
				"intro": sh.show_intro()
				"year_end": sh.show_summary(game.sim.year_summary())
				"ending": sh.show_done("field")
			await frames(3)
			var r := sh.sheet.get_global_rect()
			ok(safe.grow(0.5).encloses(r), tag + " " + which + ": 창이 화면 안 " + str(r))
			ok(r.size.y < vp.y * 0.9, tag + " " + which + ": 내용만큼(뒤의 들녘이 보임) " + str(r.size.y))
			for b in sh.btn_row.get_children():
				ok(r.grow(0.5).encloses((b as Control).get_global_rect()), tag + " " + which + ": 단추가 창 안")
			sh.visible = false
			game.sim.paused = false
	_done()
	return true
