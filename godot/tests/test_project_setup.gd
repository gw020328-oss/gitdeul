extends TestCase
## 프로젝트 설정과 뼈대 장면이 정한 대로인지 봄(G0). 정한 까닭은 godot/README.md.


func test_화면_설정() -> bool:
	eq(ProjectSettings.get_setting("display/window/size/viewport_width"), 1920, "기준 너비")
	eq(ProjectSettings.get_setting("display/window/size/viewport_height"), 1080, "기준 높이")
	eq(ProjectSettings.get_setting("display/window/stretch/mode"), "canvas_items", "늘이기")
	eq(ProjectSettings.get_setting("display/window/stretch/aspect"), "expand", "비율")
	eq(ProjectSettings.get_setting("display/window/handheld/orientation"), DisplayServer.SCREEN_SENSOR_LANDSCAPE, "가로 고정(두 가로 방향)")
	return true


func test_렌더러_설정() -> bool:
	eq(ProjectSettings.get_setting("rendering/renderer/rendering_method.web"), "gl_compatibility", "웹은 Compatibility")
	eq(ProjectSettings.get_setting("rendering/renderer/rendering_method"), "mobile", "PC는 Mobile(README의 렌더러)")
	eq(ProjectSettings.get_setting("rendering/renderer/rendering_method.mobile"), "mobile", "폰은 Mobile")
	eq(ProjectSettings.get_setting("importer_defaults/scene")["import_script/path"], "res://tools/import/glb_import.gd", "glb 가져오기 스크립트")
	eq(ProjectSettings.get_setting("rendering/textures/vram_compression/import_etc2_astc"), true, "ETC2/ASTC 압축 켬(없으면 아이폰과 안드로이드 내보내기가 이유 글 없이 거절됨)")
	return true


func test_자동_로드는_둘() -> bool:
	var names := []
	for p in ProjectSettings.get_property_list():
		if str(p.name).begins_with("autoload/"):
			names.append(str(p.name).trim_prefix("autoload/"))
	names.sort()
	eq(names, ["Bus", "Game"], "자동 로드 목록")
	ok(tree.root.has_node("Bus") and tree.root.has_node("Game"), "나무에 Bus와 Game이 있음")
	return true


func test_bus_알림() -> bool:
	var bus := tree.root.get_node("Bus")
	for s in ["land", "objects", "actors", "phase", "morning", "zone", "record", "toast", "ui", "mode", "input_kind", "settings_changed"]:
		ok(bus.has_signal(s), "Bus." + s)
	return true


## 설계 5장의 조작 이름과 웹 판의 키. 손가락 몸짓은 G3이 같은 이름으로 넘김
const ACTIONS := {
	"cell_use": [], "view_drag": [], "turn_left": [KEY_Q, KEY_LEFT], "turn_right": [KEY_E, KEY_RIGHT],
	"zoom_in": [], "zoom_out": [], "undo": [KEY_Z],
	"move_forward": [KEY_W, KEY_UP], "move_back": [KEY_S, KEY_DOWN], "move_left": [KEY_A], "move_right": [KEY_D],
	"run": [KEY_SHIFT], "sit": [KEY_C], "binoculars": [KEY_F], "camera": [KEY_V], "shoot": [KEY_SPACE],
	"lens_1": [KEY_1], "lens_2": [KEY_2], "lens_3": [KEY_3], "door": [KEY_R], "back": [KEY_ESCAPE],
	"toggle_mode": [KEY_M], "open_dex": [KEY_B], "open_album": [KEY_P], "open_map": [KEY_T], "sleep": [KEY_Z],
	"toggle_sound": [KEY_N], "dev_panel": [KEY_F1], "dev_touch": [KEY_F2], "dev_fps": [KEY_F3], "dev_layout": [KEY_F4], "dev_screenshot": [KEY_F12],
}


func test_입력_지도() -> bool:
	for a in ACTIONS:
		ok(InputMap.has_action(a), "입력 " + a)
		if not InputMap.has_action(a):
			continue
		var keys := []
		for e in InputMap.action_get_events(a):
			if e is InputEventKey:
				keys.append(e.physical_keycode)
		for k in ACTIONS[a]:
			ok(k in keys, "%s에 %s" % [a, OS.get_keycode_string(k)])
	var undo_cmd := InputMap.action_get_events("undo").any(func(e): return e is InputEventKey and e.command_or_control_autoremap)
	ok(undo_cmd, "되돌리기는 Ctrl+Z, 맥은 Cmd+Z")
	var mb := func(a, b): return InputMap.action_get_events(a).any(func(e): return e is InputEventMouseButton and e.button_index == b)
	ok(mb.call("cell_use", MOUSE_BUTTON_LEFT), "칸 고르기는 왼쪽 단추")
	ok(mb.call("view_drag", MOUSE_BUTTON_RIGHT), "판 돌리기는 오른쪽 단추 끌기")
	ok(mb.call("zoom_in", MOUSE_BUTTON_WHEEL_UP) and mb.call("zoom_out", MOUSE_BUTTON_WHEEL_DOWN), "휠")
	eq(ProjectSettings.get_setting("input_devices/pointing/emulate_mouse_from_touch"), true, "손가락이 마우스도 냄(UI 단추용)")
	eq(ProjectSettings.get_setting("input_devices/pointing/emulate_touch_from_mouse"), false, "마우스는 손가락을 내지 않음")
	return true


func test_메인_장면_틀() -> bool:
	var main: Node = (load("res://main.tscn") as PackedScene).instantiate()
	add_node(main)
	for p in ["World", "Actors", "Modes", "Modes/Tend", "Modes/Walk", "Room", "UI"]:
		ok(main.has_node(p), "Main/" + p)
	ok(main.get_node("World") is Node3D, "World는 Node3D")
	ok(main.get_node("Room") is Node3D and not main.get_node("Room").visible, "Room은 숨긴 Node3D")
	ok(main.get_node("UI") is CanvasLayer, "UI는 CanvasLayer")
	ok(main.get_node("World").find_children("*", "WorldEnvironment", true, false).size() == 1, "WorldEnvironment 하나(Compatibility가 검게 나오지 않게)")
	return true


func test_화면_오가기() -> bool:
	var game := tree.root.get_node("Game")
	var main: Node = (load("res://main.tscn") as PackedScene).instantiate()
	add_node(main)
	await frames(1)
	var tend: Node3D = main.get_node("Modes/Tend")
	var walk: Node3D = main.get_node("Modes/Walk")
	ok(tend.get_node("Camera").current and tend.visible and not walk.visible, "처음은 가꾸는 화면")
	game.set_mode("walk")
	ok(walk.get_node("Camera").current and walk.visible and not tend.visible, "걷는 화면으로")
	eq(walk.process_mode, Node.PROCESS_MODE_INHERIT, "걷는 화면이 돎")
	eq(tend.process_mode, Node.PROCESS_MODE_DISABLED, "가꾸는 화면은 멈춤")
	game.set_mode("tend")
	ok(tend.get_node("Camera").current, "다시 가꾸는 화면")
	return true


## 창 크기를 바꿔도 기준 판 1920x1080이 늘 보이고, 넓거나 긴 화면에서는 그만큼 더 보임(늘이기 canvas_items, 비율 expand)
func test_창_크기와_보이는_판() -> bool:
	ok(ProjectSettings.get_setting("display/window/size/resizable"), "PC 창 크기를 바꿀 수 있음")
	var before := tree.root.size
	var cases := {
		Vector2i(1280, 720): Vector2(1920, 1080),    # 작은 PC 창
		Vector2i(2560, 1080): Vector2(2560, 1080),   # 넓은 모니터
		Vector2i(1200, 540): Vector2(2400, 1080),    # 폰 크기 창(20:9)
		Vector2i(1600, 1000): Vector2(1920, 1200),   # 16:10 노트북
	}
	for s in cases:
		tree.root.size = s
		await frames(2)
		var v := tree.root.get_visible_rect().size
		near(v.x, cases[s].x, 0.5, "%s 창의 보이는 너비" % s)
		near(v.y, cases[s].y, 0.5, "%s 창의 보이는 높이" % s)
	tree.root.size = before
	await frames(1)
	return true
