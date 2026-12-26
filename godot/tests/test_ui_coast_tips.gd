extends TestCase
## 바닷가의 위 띠에 보이는 물때(3차 회의 준형 1번). 처음 들어갔을 때의 하는 법과 불청객 안내는 해 보기로 올라감(test_ui_tutorial_lessons_zone.gd)

var game: Node
var main: Node
var ui: GameUi
var _settings0: Variant
var tut: UiTutorial:
	get:
		return ui.tutorial


func _boot() -> void:
	game = tree.root.get_node("Game")
	_settings0 = ShotKit.use_temp_settings(tree)
	main = add_node((load("res://main.tscn") as PackedScene).instantiate())
	ui = main.get_node("UI")
	await frames(2)
	ui.intro.start_new("지킴이", "깃들 보호구역")
	tut.finish(false)


func test_위_띠의_물때() -> bool:
	await _boot()
	var top: UiTopBar = ui.top
	ui.top.tick()
	ok(not top.tide.visible, "들녘에서는 물때가 없음")
	game.state.z["coast"].open = true
	game.state.zone = "coast"
	var dl := float(game.cfg.dayLen)
	game.state.day = 1
	game.state.clock = 0.4 * dl  # 홀수 날 한낮은 썰물
	top.tick()
	ok(top.tide.visible, "바닷가에서는 보임")
	eq(top.tide.text, "썰물", "홀수 날 한낮")
	game.state.day = 2
	top.tick()
	eq(top.tide.text, "밀물", "짝수 날 한낮")
	var got := []
	var f := func(msg: String, sub: String, _ms: int): got.append(msg + " / " + sub)
	Bus.toast.connect(f)
	top.tide.pressed.emit()
	Bus.toast.disconnect(f)
	ok(got.size() == 1 and got[0].contains("썰물에 갯벌이 드러나야 게가 나와요"), "누르면 까닭 한 줄 " + str(got))
	# 가꾸는 화면의 아침(하루의 처음)
	game.set_mode(game.MODE_TEND)
	game.state.day = 1
	game.state.clock = 0.0
	top.refresh()
	ok(top.tide.visible, "가꾸는 화면의 아침에도 보임")
	eq(top.tide.text, "밀물", "1일째 처음 때는 밀물(Tide: 첫날 한낮이 썰물)")
	game.state.z["coast"].open = false
	game.state.zone = "field"
	top.tick()
	ok(not top.tide.visible, "들녘으로 오면 숨음")
	return true
