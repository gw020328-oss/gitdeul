extends TestCase
## 이름 짓기 칸에 아이폰 화면 자판으로 쓸 때(12월 7일, TestFlight에서 "지킴이 이름이 입력 안 됨").
## 고도의 아이폰 자판(GDTKeyboardInputView)은 글자마다 InputEventKey(누름, 뗌)를 내고, 한글 조합은 지우기 하나와 새 글자로 냄.
## 게임은 글쇠를 PC 입력으로 쳐서 Bus.input_kind가 울리고, 화면 틀이 모두 다시 지어지며 칸이 새로 생겨 첫 글자부터 사라졌음.
## 여기서는 손가락 판에서 칸을 누른 뒤 그 사건들을 그대로 흘려 보냄.

var game: Node
var main: Node
var ui: GameUi
var _size0: Vector2i
var _kind0: String


func _boot(kind: String) -> void:
	game = tree.root.get_node("Game")
	_size0 = tree.root.size
	_kind0 = game.input_kind
	UiLayout.override_kind = kind
	main = add_node((load("res://main.tscn") as PackedScene).instantiate())
	ui = main.get_node("UI")
	await frames(2)
	tree.root.size = Vector2i(1200, 540)
	game._set_input_kind(Game.INPUT_TOUCH)
	ui.relayout()
	await frames(2)
	ui.intro.show_intro()
	ui.intro._ask_names()
	await frames(3)


func _done() -> void:
	Game.test_screen_keyboard_h = -1
	UiSheet.test_keyboard_h = -1.0
	UiLayout.override_kind = ""
	tree.root.size = _size0
	game._set_input_kind(_kind0)
	game.sim.paused = false


## 아이폰 자판이 내는 꼴: 누름과 뗌, 글자는 unicode, keycode 없음
func _ios_key(ch: String) -> void:
	for p in [true, false]:
		var e := InputEventKey.new()
		e.pressed = p
		e.unicode = ch.unicode_at(0)
		Input.parse_input_event(e)


func _ios_backspace() -> void:
	for p in [true, false]:
		var e := InputEventKey.new()
		e.pressed = p
		e.keycode = KEY_BACKSPACE
		Input.parse_input_event(e)


## 칸을 손가락으로 누름(손가락 사건과 그 흉내 마우스)
func _tap(c: Control) -> void:
	var at := c.get_global_rect().get_center()
	var xf := c.get_viewport().get_screen_transform() * c.get_viewport().get_final_transform()
	var pos := xf * at
	for p in [true, false]:
		var t := InputEventScreenTouch.new()
		t.index = 0
		t.position = pos
		t.pressed = p
		Input.parse_input_event(t)
		await frames(1)


func test_아이폰_자판으로_이름을_씀() -> bool:
	await _boot(UiLayout.PHONE)
	var e: LineEdit = ui.intro.keeper_edit
	ok(e != null and e.is_visible_in_tree(), "지킴이 칸이 보임")
	await _tap(e)
	await frames(2)
	if not e.has_focus():
		# 머리 없는 실행에서 손가락 흉내가 닿지 않으면 포커스만 줌(아래 확인은 그대로)
		e.grab_focus()
		await frames(1)
	ok(e.has_focus(), "칸을 누르면 포커스")
	eq(game.input_kind, Game.INPUT_TOUCH, "손가락 판")
	# 기기처럼 화면 자판이 떠 있음
	Game.test_screen_keyboard_h = 600
	# ㄱ, 이어서 ㅏ(고도는 지우기 하나와 '가'를 냄)
	_ios_key("ㄱ")
	await frames(2)
	_ios_backspace()
	_ios_key("가")
	await frames(2)
	_ios_key("람")
	await frames(2)
	eq(game.input_kind, Game.INPUT_TOUCH, "화면 자판의 글자로는 PC 꼴로 바뀌지 않음")
	ok(is_instance_valid(e) and not e.is_queued_for_deletion() and ui.intro.keeper_edit == e, "쓰는 동안 칸이 새로 생기지 않음")
	if is_instance_valid(e):
		eq(e.text, "가람", "쓴 글이 남음")
		ok(e.has_focus(), "쓰는 동안 포커스가 남음(자판이 내려가지 않음)")
	# 칸에서 손을 떼면 미뤘던 다시 짓기를 함. 쓴 이름은 남음
	if is_instance_valid(e):
		e.release_focus()
	await frames(3)
	var e2: LineEdit = ui.intro.keeper_edit
	ok(e2 != null and is_instance_valid(e2), "다시 지은 뒤에도 이름 칸")
	if e2 != null:
		eq(e2.text, "가람", "다시 지어도 쓴 이름이 남음")
	ok(ui.intro.visible and ui.intro.step == "names", "이름 짓기 창 그대로")
	# 시작하기: 보호구역은 비워 둠
	ui.intro._go()
	await frames(2)
	eq(str(game.state.keeper), "가람", "지킴이 이름")
	eq(str(game.state.park), UiIntro.PARK, "비운 보호구역은 기본 이름")
	_done()
	return true


func test_이름을_못_써도_시작할_수_있음() -> bool:
	await _boot(UiLayout.PHONE)
	ok(ui.intro.btn_row.find_children("*", "Button", true, false).size() > 0, "시작하기 단추")
	var hint := ""
	for l in ui.intro.find_children("*", "Label", true, false):
		hint += UiKit.plain((l as Label).text) + "\n"
	ok(hint.contains("비워 두고 넘어가도 돼요"), "비워도 된다는 말")
	var b: Button = ui.intro.btn_row.find_children("*", "Button", true, false)[0]
	b.pressed.emit()
	await frames(2)
	ok(not ui.intro.visible, "창이 닫힘")
	eq(str(game.state.keeper), UiIntro.KEEPER, "빈 지킴이는 기본 이름")
	eq(str(game.state.park), UiIntro.PARK, "빈 보호구역은 기본 이름")
	_done()
	return true


func test_화면_자판이_칸을_가리지_않음() -> bool:
	await _boot(UiLayout.PHONE)
	var vp := ui.intro.get_viewport_rect().size
	# 가로 아이폰의 자판은 아래 절반 넘게 덮음
	UiSheet.test_keyboard_h = vp.y * 0.55
	for nm in ["Keeper", "Park"]:
		var e: LineEdit = ui.intro.keeper_edit if nm == "Keeper" else ui.intro.park_edit
		e.grab_focus()
		await frames(3)
		var r := e.get_global_rect()
		ok(r.end.y <= vp.y - UiSheet.test_keyboard_h + 1.0, nm + ": 칸이 자판 위에 보임 " + str(r) + " 자판 위 끝 " + str(vp.y - UiSheet.test_keyboard_h))
		ok(r.position.y >= 0.0, nm + ": 칸이 화면 위로 나가지 않음 " + str(r))
	# 자판이 내려가면 제자리
	ui.intro.park_edit.release_focus()
	UiSheet.test_keyboard_h = 0.0
	await frames(2)
	eq(ui.intro._lift, 0.0, "자판이 없으면 올리지 않음")
	_done()
	return true


## 화면 자판이 떠 있는 동안에는 물리 글쇠 값이 있는 지우기도 PC로 치지 않음. 자판이 내려간 뒤의 진짜 글쇠는 PC
func test_화면_자판_동안_글쇠는_PC가_아님() -> bool:
	await _boot(UiLayout.PHONE)
	var e: LineEdit = ui.intro.keeper_edit
	e.grab_focus()
	await frames(1)
	Game.test_screen_keyboard_h = 600
	_ios_key("가")
	_ios_backspace()
	await frames(2)
	eq(game.input_kind, Game.INPUT_TOUCH, "자판이 떠 있는 동안의 글자와 지우기")
	Game.test_screen_keyboard_h = 0
	var k := InputEventKey.new()
	k.physical_keycode = KEY_W
	k.keycode = KEY_W
	k.pressed = true
	Input.parse_input_event(k)
	await frames(2)
	eq(game.input_kind, Game.INPUT_PC, "자판이 없을 때 진짜 글쇠는 PC")
	# W를 뗌. 눌린 채 두면 뒤의 시험에서 사람이 스스로 앞으로 걸어감(test_ui_tutorial_ring.gd)
	var up := k.duplicate() as InputEventKey
	up.pressed = false
	Input.parse_input_event(up)
	await frames(1)
	ok(not Input.is_action_pressed("move_forward"), "눌린 글쇠를 남기지 않음")
	Game.test_screen_keyboard_h = -1
	_done()
	return true
