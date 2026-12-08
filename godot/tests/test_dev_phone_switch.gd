extends TestCase
## 실행 스위치 -- --phone(디버그 판만): 폰 크기 창에 폰 배치를 띄움. 사람의 설정 파일(settings.cfg)은 그대로.
## 팀원이 치는 명령: godot --path godot --resolution 1200x540 -- --touch --phone

var _launch0: String
var _layout0: Variant


func _keep() -> void:
	_launch0 = Game.launch_layout
	_layout0 = Game.settings.get_value("ui/layout")
	UiLayout.override_kind = ""


func _back() -> void:
	Game.launch_layout = _launch0
	UiLayout.override_kind = ""


func _file_text() -> String:
	var p: String = Game.settings.path
	if not FileAccess.file_exists(p):
		return "(없음)"
	return FileAccess.get_file_as_string(p)


func test_스위치를_읽음() -> bool:
	eq(Game.layout_from_args(PackedStringArray(["--phone"]), true), Game.LAYOUT_PHONE, "--phone 이면 폰")
	eq(Game.layout_from_args(PackedStringArray(["--touch", "--phone"]), true), Game.LAYOUT_PHONE, "--touch와 함께")
	eq(Game.layout_from_args(PackedStringArray(["--phone", "--touch"]), true), Game.LAYOUT_PHONE, "차례가 바뀌어도")
	eq(Game.layout_from_args(PackedStringArray(["--touch"]), true), "", "--touch만이면 배치는 그대로")
	eq(Game.layout_from_args(PackedStringArray(), true), "", "스위치 없음")
	eq(Game.layout_from_args(PackedStringArray(["--phone"]), false), "", "출시 판에서는 안 먹음")
	return true


func test_스위치가_있으면_폰_배치() -> bool:
	_keep()
	var before := _file_text()
	Game.launch_layout = Game.layout_from_args(PackedStringArray(["--touch", "--phone"]), true)
	eq(Game.ui_layout(), Game.LAYOUT_PHONE, "Game.ui_layout()이 폰(걷기 띠, 걷기 바꾸기 단추, 가꾸기 개발 띠가 바로 읽는 값)")
	eq(UiLayout.kind(), UiLayout.PHONE, "UI 배치도 폰")
	eq(int(UiLayout.metrics().body), int(UiLayout.VALUES[UiLayout.PHONE].body * UiLayout.metrics().scale), "폰 글자 크기")
	Game.launch_layout = ""
	var none := Game.ui_layout()
	var want := Game.LAYOUT_PHONE if OS.has_feature("mobile") else Game.LAYOUT_PC
	if _layout0 == Game.LAYOUT_PC or _layout0 == Game.LAYOUT_PHONE:
		want = str(_layout0)
	eq(none, want, "스위치가 없으면 지금과 같음(설정과 기기로 고름)")
	eq(Game.settings.get_value("ui/layout"), _layout0, "설정 값은 그대로")
	eq(_file_text(), before, "설정 파일이 바뀌지 않음")
	_back()
	return true


func test_F4로_오가도_파일은_그대로() -> bool:
	_keep()
	var before := _file_text()
	var main := add_node((load("res://main.tscn") as PackedScene).instantiate())
	var ui: GameUi = main.get_node("UI")
	await frames(2)
	Game.new_game("", "")
	Game.state.tut = {"done": true, "step": 0}
	Game.launch_layout = Game.LAYOUT_PC
	ui.relayout()
	await frames(2)
	var pc_h := (ui.top as Control).size.y
	Game.toggle_launch_layout()
	await frames(3)
	eq(Game.ui_layout(), Game.LAYOUT_PHONE, "F4 한 번이면 폰")
	ok((ui.top as Control).size.y > pc_h, "위 띠가 폰 크기로 다시 지어짐 " + str(pc_h) + " -> " + str((ui.top as Control).size.y))
	Game.toggle_launch_layout()
	await frames(2)
	eq(Game.ui_layout(), Game.LAYOUT_PC, "한 번 더 누르면 PC")
	eq(Game.settings.get_value("ui/layout"), _layout0, "설정 값은 그대로")
	eq(_file_text(), before, "설정 파일이 바뀌지 않음")
	_back()
	ui.relayout()
	Game.sim.paused = false
	main.queue_free()
	await frames(2)
	return true
