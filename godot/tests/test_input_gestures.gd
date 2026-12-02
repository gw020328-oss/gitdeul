extends TestCase
## 몸짓 읽개(input/gestures.gd)가 가짜 손가락을 몸짓으로 바꾸는지. 약속은 input/README.md.


func _g() -> Gestures:
	var g := Gestures.new()
	g.set_process(false)
	g.set_process_unhandled_input(false)
	add_node(g)
	return g


func _rec(g: Gestures) -> Array:
	var log: Array = []
	for s in ["tap", "double_tap", "drag_start", "drag", "drag_end", "long_press", "long_press_move", "long_press_end", "cancel", "two_start", "pinch", "twist", "pan2", "two_end"]:
		var nm: String = s
		g.connect(nm, func(a = null, b = null): log.append([nm, a, b]))
	return log


static func _names(log: Array) -> Array:
	return log.map(func(x): return x[0])


func _down(g: Gestures, i: int, p: Vector2) -> void:
	var e := InputEventScreenTouch.new()
	e.index = i
	e.position = p
	e.pressed = true
	g.feed(e)


func _up(g: Gestures, i: int, p: Vector2) -> void:
	var e := InputEventScreenTouch.new()
	e.index = i
	e.position = p
	e.pressed = false
	g.feed(e)


func _move(g: Gestures, i: int, p: Vector2) -> void:
	var e := InputEventScreenDrag.new()
	e.index = i
	e.position = p
	g.feed(e)


func test_누르기와_두_번_누르기() -> bool:
	var g := _g()
	var log := _rec(g)
	_down(g, 0, Vector2(100, 100))
	g.advance(0.1)
	_move(g, 0, Vector2(110, 105))  # 문턱 안의 떨림
	_up(g, 0, Vector2(110, 105))
	eq(_names(log), ["tap"], "짧게 누르면 tap 하나")
	g.advance(0.15)
	_down(g, 0, Vector2(120, 110))
	_up(g, 0, Vector2(120, 110))
	eq(_names(log), ["tap", "tap", "double_tap"], "곧 또 누르면 tap 뒤에 double_tap")
	g.advance(1.0)
	_down(g, 0, Vector2(120, 110))
	_up(g, 0, Vector2(120, 110))
	eq(_names(log).count("double_tap"), 1, "시간이 지나면 두 번 누르기가 아님")
	return true


func test_끌기() -> bool:
	var g := _g()
	var log := _rec(g)
	_down(g, 0, Vector2(100, 100))
	_move(g, 0, Vector2(140, 100))
	_move(g, 0, Vector2(200, 120))
	_up(g, 0, Vector2(200, 120))
	eq(_names(log), ["drag_start", "drag", "drag", "drag_end"], "끌기의 차례")
	eq(log[0][2], Vector2(100, 100), "drag_start의 처음 자리")
	eq(log[1][2], Vector2(40, 0), "첫 drag는 넘은 몫까지")
	eq(log[2][2], Vector2(60, 20), "다음 drag는 움직인 만큼")
	g.advance(1.0)
	eq(_names(log).count("long_press"), 0, "끄는 중에는 길게 누르기가 안 됨")
	return true


func test_길게_누르기() -> bool:
	var g := _g()
	var log := _rec(g)
	_down(g, 0, Vector2(300, 300))
	g.advance(0.3)
	eq(_names(log), [], "0.3초는 아직")
	g.advance(0.2)
	eq(_names(log), ["long_press"], "0.45초를 넘으면 길게 누르기")
	_move(g, 0, Vector2(380, 300))
	_up(g, 0, Vector2(380, 300))
	eq(_names(log), ["long_press", "long_press_move", "long_press_end"], "길게 누른 뒤 움직이고 뗌. 누르기나 끌기는 안 감")
	return true


func test_벌리기와_비틀기() -> bool:
	var g := _g()
	var log := _rec(g)
	_down(g, 0, Vector2(400, 500))
	_down(g, 1, Vector2(600, 500))
	eq(_names(log), ["two_start"], "둘째 손가락이 닿으면 누르기 없이 두 손가락")
	_move(g, 1, Vector2(605, 500))  # 2.5%: 문턱 아래
	eq(_names(log).count("pinch"), 0, "작은 떨림은 벌리기가 아님")
	_move(g, 1, Vector2(640, 500))  # 20%
	eq(_names(log).count("pinch"), 1, "벌리기 시작")
	var f: float = log.filter(func(x): return x[0] == "pinch")[0][1]
	near(f, 240.0 / 200.0, 1e-6, "첫 pinch는 처음 닿은 때에 대한 비")
	eq(_names(log).count("twist"), 0, "벌리기만 하면 비틀기는 없음")
	# 오른쪽 손가락을 아래로: 화면에서 시계 방향
	_move(g, 1, Vector2(640, 540))
	var tw := log.filter(func(x): return x[0] == "twist")
	eq(tw.size(), 1, "9도 넘게 돌면 비틀기")
	ok(tw.size() == 1 and tw[0][1] > 0.0, "시계 방향이 +")
	_up(g, 1, Vector2(640, 540))
	eq(_names(log)[-1], "two_end", "하나를 떼면 two_end")
	_move(g, 0, Vector2(300, 300))
	_up(g, 0, Vector2(300, 300))
	eq(_names(log)[-1], "two_end", "남은 손가락은 몸짓을 내지 않음")
	eq(_names(log).count("tap") + _names(log).count("drag_start"), 0, "누르기도 끌기도 없음")
	return true


func test_끌다가_둘째_손가락() -> bool:
	var g := _g()
	var log := _rec(g)
	_down(g, 0, Vector2(100, 100))
	_move(g, 0, Vector2(160, 100))
	_down(g, 1, Vector2(400, 100))
	eq(_names(log), ["drag_start", "drag", "cancel", "two_start"], "끌던 것은 cancel, 그 뒤 두 손가락")
	_down(g, 2, Vector2(500, 100))
	eq(g.fingers.size(), 2, "셋째 손가락은 무시")
	_up(g, 0, Vector2(160, 100))
	_up(g, 1, Vector2(400, 100))
	_up(g, 2, Vector2(500, 100))
	eq(g.state, Gestures.IDLE, "다 떼면 처음으로")
	return true


func test_날것_손가락() -> bool:
	var g := _g()
	var got: Array = []
	g.finger_down.connect(func(i, p): got.append(["down", i, g.state]))
	g.finger_move.connect(func(i, p, r): got.append(["move", i, r]))
	g.finger_up.connect(func(i, p): got.append(["up", i]))
	_down(g, 3, Vector2(10, 10))
	_move(g, 3, Vector2(15, 12))
	_up(g, 3, Vector2(15, 12))
	eq(got, [["down", 3, Gestures.PENDING], ["move", 3, Vector2(5, 2)], ["up", 3]], "날것은 손가락 번호와 함께. down 때 state는 이미 정해짐")
	return true


func test_마우스는_읽지_않음() -> bool:
	var g := _g()
	var e := InputEventMouseButton.new()
	e.button_index = MOUSE_BUTTON_LEFT
	e.pressed = true
	ok(not g.feed(e), "마우스 사건은 손가락이 아님")
	eq(g.state, Gestures.IDLE, "상태가 그대로")
	return true
