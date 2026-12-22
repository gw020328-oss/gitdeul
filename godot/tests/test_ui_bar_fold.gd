extends TestCase
## 아래 띠 접기(12월 8일, 팀 대화 "밑에 바 버튼 하나로 만들어서 나타났다 안 나타났다").
## 가꾸기 도구 칸과 걷기 단추 줄(손가락), 글쇠 안내(PC)를 단추 하나로 접고 폄. 접은 상태는 설정(hud/bars_folded)에 남음.
## 접어도 든 도구는 그대로이고 접힌 단추에 그 이름이 보임. 첫 아침 안내가 띠의 단추를 가리키면 저절로 펴짐.

var main: Node
var ui: GameUi
var _kind0: String


func _boot(kind: String, input: String) -> void:
	_kind0 = Game.input_kind
	# 앞의 그림 찍기 시험(ui_shots.gd)이 남긴 값을 지움
	GameUi.test_bars_folded = -1
	UiLayout.override_kind = kind
	main = add_node((load("res://main.tscn") as PackedScene).instantiate())
	await frames(2)
	Game.new_game("", "")
	Game.state.tut = {"done": true, "step": 0}
	Game._set_input_kind(input)
	Game.set_mode(Game.MODE_TEND)
	ui = tree.get_first_node_in_group("game_ui") as GameUi
	ui.relayout()
	await frames(2)


func _done() -> void:
	Game.settings.set_value("hud/bars_folded", false)
	UiLayout.override_kind = ""
	Game._set_input_kind(_kind0)
	Game.sim.paused = false
	if is_instance_valid(main):
		main.queue_free()
	await frames(2)


func _fold(n: Node) -> Button:
	return n.find_child("Fold", true, false) as Button


func test_가꾸기_띠를_접고_폄() -> bool:
	for kind in [UiLayout.PHONE, UiLayout.PC]:
		await _boot(kind, Game.INPUT_TOUCH if kind == UiLayout.PHONE else Game.INPUT_PC)
		eq(Game.settings.get_value("hud/bars_folded"), false, kind + ": 처음은 펴짐")
		ok(ui.tools.visible and ui.tools.chips != null and ui.tools.chips.get_child_count() > 0, kind + ": 펴진 띠에 칩")
		var wide := ui.tools.size.x
		# 도구를 든 채 접음
		ui.tools.pick({"t": "tile", "id": "marsh"})
		await frames(1)
		var b := _fold(ui.tools)
		ok(b != null and b.text.contains("접기"), kind + ": 접기 단추")
		b.pressed.emit()
		await frames(2)
		eq(Game.settings.get_value("hud/bars_folded"), true, kind + ": 설정에 남음")
		ok(ui.tools.visible, kind + ": 단추 하나는 남음")
		eq(ui.tools.find_children("Chip_*", "Button", true, false).size(), 0, kind + ": 칩이 사라짐")
		ok(ui.tools.find_child("Undo", true, false) == null, kind + ": 되돌리기도 사라짐")
		ok(ui.tools.size.x < wide * 0.6, kind + ": 접으면 좁아짐 " + str(ui.tools.size.x) + " < " + str(wide))
		eq(str(ui.tend_node().tool.get("id", "")), "marsh", kind + ": 든 도구 그대로")
		var fb := _fold(ui.tools)
		ok(fb != null and fb.text.contains(ui.tools.tool_name({"t": "tile", "id": "marsh"})) and fb.text.contains("펴기"), kind + ": 접힌 단추에 든 도구 이름 " + (fb.text if fb else ""))
		# 다시 지어도(창 크기 바뀜 등) 접힌 그대로
		ui.relayout()
		await frames(2)
		eq(ui.tools.find_children("Chip_*", "Button", true, false).size(), 0, kind + ": 다시 지어도 접힘")
		# 폄
		_fold(ui.tools).pressed.emit()
		await frames(2)
		eq(Game.settings.get_value("hud/bars_folded"), false, kind + ": 펴짐이 남음")
		ok(ui.tools.find_children("Chip_*", "Button", true, false).size() > 0, kind + ": 칩이 돌아옴")
		eq(str(ui.tend_node().tool.get("id", "")), "marsh", kind + ": 펴도 든 도구 그대로")
		await _done()
	return true


func test_접은_상태는_다음에_켜도_남음() -> bool:
	var path := "user://test_bar_fold.cfg"
	var s := Settings.new(path)
	s.load_file()
	s.set_value("hud/bars_folded", true)
	var t := Settings.new(path)
	t.load_file()
	eq(t.get_value("hud/bars_folded"), true, "다시 읽어도 접힘")
	var cfg := ConfigFile.new()
	cfg.load(path)
	eq(cfg.get_value("hud", "bars_folded"), true, "파일 안의 꼴: [hud] bars_folded")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	return true


func test_걷기_띠를_접어도_걷는_조작은_그대로() -> bool:
	for kind in [UiLayout.PHONE, UiLayout.PC]:
		var touch: bool = kind == UiLayout.PHONE
		await _boot(kind, Game.INPUT_TOUCH if touch else Game.INPUT_PC)
		Game.set_mode(Game.MODE_WALK)
		(main.get_node("Modes/Walk") as WalkMode).switch.finish()
		ui.relayout()
		await frames(2)
		if not touch and UiToolBar.compact_on() and UiWalkBar.tut_done():
			# 글 줄인 화면(GD-67): 첫 아침을 마친 PC는 글쇠 안내가 접힌 채로 시작함. 이 시험은 펼친 데서 접고 펴 봄
			ok(ui.walkbar.hint.find_child("Key_WASD", true, false) == null, kind + ": 첫 아침을 마쳤으면 글쇠 안내는 접혀 시작")
			_fold(ui.walkbar.hint).pressed.emit()
			await frames(2)
			ok(ui.walkbar.hint.find_child("Key_WASD", true, false) != null, kind + ": 펴면 글쇠 기호")
		var holder: Control = ui.walkbar.buttons if touch else ui.walkbar.hint
		ok(holder.visible, kind + ": 걷는 아래 줄")
		if touch:
			ok(holder.find_child("Sit", true, false) != null, kind + ": 앉기 단추")
		var b := _fold(holder)
		ok(b != null, kind + ": 접기 단추")
		b.pressed.emit()
		await frames(2)
		holder = ui.walkbar.buttons if touch else ui.walkbar.hint
		ok(holder.visible, kind + ": 접어도 단추 하나는 남음")
		ok(holder.find_child("Sit", true, false) == null and holder.find_child("Binoc", true, false) == null, kind + ": 앉기, 쌍안경 단추가 사라짐")
		eq(holder.find_children("*", "Button", true, false).size(), 1, kind + ": 단추는 펴기 하나")
		ok(holder.find_children("*", "Label", true, false).filter(func(l): return (l as Label).text == "걷기").is_empty(), kind + ": 글쇠 안내가 사라짐")
		# 걷는 화면(G4)의 조작은 띠와 따로임. 걷는 화면이 켜져 있고 입력을 받음
		var w = ui.walk_node()
		ok(w != null and (w.is_processing_unhandled_input() or w.is_processing_input() or w.is_processing()), kind + ": 걷는 화면이 그대로 돎")
		ok(ui.walkbar.mouse_filter == Control.MOUSE_FILTER_IGNORE, kind + ": 아래 줄 바탕은 손가락을 막지 않음")
		_fold(holder).pressed.emit()
		await frames(2)
		holder = ui.walkbar.buttons if touch else ui.walkbar.hint
		if touch:
			ok(holder.find_child("Sit", true, false) != null, kind + ": 펴면 앉기 단추가 돌아옴")
		else:
			# 글 줄인 화면(GD-67 기본)은 낱말 대신 기호라 글쇠 칸(Key_WASD)을 찾음. 글 꼴이면 "걷기" 낱말
			var back: bool = holder.find_child("Key_WASD", true, false) != null if UiToolBar.compact_on() else not holder.find_children("*", "Label", true, false).filter(func(l): return (l as Label).text == "걷기").is_empty()
			ok(back, kind + ": 펴면 글쇠 안내가 돌아옴")
		await _done()
	return true


func test_안내가_띠를_가리키면_저절로_폄() -> bool:
	await _boot(UiLayout.PHONE, Game.INPUT_TOUCH)
	ui.set_bars_folded(true)
	await frames(1)
	eq(Game.settings.get_value("hud/bars_folded"), true, "접힘")
	# 걷기를 가리키는 줄은 띠를 펴지 않음
	ui.tutorial.say("화면을 끌어 들녘을 둘러보세요.")
	eq(Game.settings.get_value("hud/bars_folded"), true, "띠와 상관없는 줄은 그대로")
	# 첫 아침 여섯째 차례(가꾸는 화면에서 칸 둘을 바꿈)
	Game.state.tut = {"done": false, "step": 6, "day0": Game.state.day, "year0": Game.state.year, "t0": float(Game.state.get("tally", {}).get("tiles", 0)), "straw": "", "ai": false, "replay": false}
	Game.state.money = 50
	ui.tutorial.t = 0.0
	ui.tutorial.frame(0.1)
	await frames(2)
	ok(ui.tutorial.visible and ui.tutorial.said().contains("칸"), "칸을 고르라는 줄 " + ui.tutorial.said())
	eq(Game.settings.get_value("hud/bars_folded"), false, "띠의 칩을 가리키면 저절로 폄")
	ok(ui.tools.find_children("Chip_*", "Button", true, false).size() > 0, "칩이 보임")
	ok(ui.tutorial.get_global_rect().end.y <= ui.tools.get_global_rect().position.y + 1.0, "안내 줄이 띠 위에 놓임")
	# 안내가 띠를 가리키는 동안에는 접기 단추가 없음(눌러도 곧 다시 펴지는 죽은 단추였음, 12월 8일 폰 시험)
	ok(ui.tutorial.points_at_bar(), "안내가 띠를 가리킴")
	ok(_fold(ui.tools) == null, "가리키는 동안 접기 단추를 숨김")
	for i in 3:
		ui.tutorial.frame(0.1)
		await frames(1)
	ok(_fold(ui.tools) == null, "여러 장면 뒤에도 숨김")
	# 안내를 건너뛰면 접기가 돌아오고 접힘
	ui.tutorial.finish(true)
	await frames(2)
	ok(not ui.tutorial.points_at_bar(), "건너뛰면 가리키지 않음")
	var fb := _fold(ui.tools)
	ok(fb != null and fb.text.contains("접기"), "건너뛴 뒤 접기 단추")
	if fb != null:
		fb.pressed.emit()
		await frames(2)
		eq(Game.settings.get_value("hud/bars_folded"), true, "건너뛴 뒤에는 접힘")
	await _done()
	return true


## 접힌 단추와 펴진 띠가 폰의 안전 영역과 AI 패널, 소식 카드에 겹치지 않음
func test_접기_단추가_다른_카드와_겹치지_않음() -> bool:
	UiLayout.override_insets = Rect2(88, 0, 88, 42)
	UiLayout.use_override_insets = true
	for folded in [false, true]:
		await _boot(UiLayout.PHONE, Game.INPUT_TOUCH)
		ui.set_bars_folded(folded)
		ui.relayout()
		await frames(3)
		var vp := ui.tools.get_viewport_rect().size
		var r := ui.tools.get_global_rect()
		var tag := "접힘" if folded else "펴짐"
		ok(r.position.x >= 88.0 - 0.5 and r.end.x <= vp.x - 88.0 + 0.5, tag + ": 노치 안쪽 " + str(r))
		ok(r.end.y <= vp.y - 42.0 + 0.5, tag + ": 아래 안전 영역 위 " + str(r))
		for c in [ui.ai, ui.news]:
			var cr: Rect2 = (c as Control).get_global_rect()
			if (c as Control).visible:
				ok(not r.intersects(cr), tag + ": " + str((c as Control).name) + "와 겹치지 않음 " + str(r) + " / " + str(cr))
		await _done()
	UiLayout.override_insets = Rect2()
	UiLayout.use_override_insets = false
	return true
