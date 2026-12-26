extends TestCase
## 가꾸는 화면의 조작(G3). 가짜 손가락과 가짜 마우스가 같은 칸을 바꾸고, 돈이 같이 줄고, 규칙(Sim)의 답이 같은지.
## 표시(같은 땅 무리, 손끝 칸, 바꿀 수 없는 칸), 되돌리기, 손가락의 처음 당김도 봄.

var main: Node
var tend: Node
var game: Node


func _boot() -> void:
	game = tree.root.get_node("Game")
	main = add_node((load("res://main.tscn") as PackedScene).instantiate())
	tend = main.get_node("Modes/Tend")
	await frames(2)
	game.set_mode("tend")
	await frames(1)


func _fresh() -> void:
	game.new_game()
	tend.undo.clear()
	tend.ask_here = false  # 이웃이 있는 칸 묻기는 test_tend_ask.gd에서 봄
	tend.set_tool("")
	tend.az = tend.CAM_AZ
	tend.el = tend.CAM_EL
	tend.pan = Vector2.ZERO
	tend.set_zoom(1.0)
	tend.gestures.reset()
	# 손가락이 처음 닿을 때의 처음 당김(카메라를 세우고 당김)이 끼지 않게. 두 판의 카메라를 같게 둠
	tend._touch_zoom_set = true
	await frames(2)


## 뷰포트 자리를 parse_input_event가 받는 창 자리로
func _win(p: Vector2) -> Vector2:
	return p * (Vector2(tree.root.size) / tree.root.get_visible_rect().size)


func _send(e: InputEvent) -> void:
	Input.parse_input_event(e)
	Input.flush_buffered_events()
	await frames(1)


func _touch(i: int, p: Vector2, down: bool) -> void:
	var e := InputEventScreenTouch.new()
	e.index = i
	e.position = _win(p)
	e.pressed = down
	await _send(e)


func _tdrag(i: int, p: Vector2) -> void:
	var e := InputEventScreenDrag.new()
	e.index = i
	e.position = _win(p)
	await _send(e)


func _mbtn(b: int, p: Vector2, down: bool) -> void:
	var e := InputEventMouseButton.new()
	e.button_index = b
	e.position = _win(p)
	e.pressed = down
	e.button_mask = MOUSE_BUTTON_MASK_LEFT if (down and b == MOUSE_BUTTON_LEFT) else 0
	await _send(e)


func _mmove(p: Vector2, mask: int = 0, rel: Vector2 = Vector2.ZERO) -> void:
	var e := InputEventMouseMotion.new()
	e.position = _win(p)
	e.relative = rel
	e.button_mask = mask
	await _send(e)


func _pos(k: String) -> Vector2:
	return tend.cell_screen_pos(k)


func _answer() -> Dictionary:
	var s: Dictionary = game.state
	return {
		"tiles": s.z.field.tiles.duplicate(),
		"money": s.money,
		"counts": game.rules.counts("field"),
		"levels": game.sim.levels("field"),
	}


## 손가락: 누르기, 끌기, 길게 누르기, 벌리기 뒤 누르기, 비틀기 뒤 누르기
func _by_touch() -> Dictionary:
	await _fresh()
	tend.set_tool("water")
	await _touch(0, _pos("0,1"), true)
	await _touch(0, _pos("0,1"), false)
	# 끌기: -1,0 에서 1,-1 까지
	var a := _pos("-1,0")
	var b := _pos("1,-1")
	await _touch(0, a, true)
	for i in range(1, 9):
		await _tdrag(0, a.lerp(b, i / 8.0))
	await _touch(0, b, false)
	# 길게 누르기: 칸을 바꾸지 않고 풀이만
	await _touch(0, _pos("2,0"), true)
	tend.gestures.advance(0.5)
	await frames(1)
	ok(tend.bar.hint_visible(), "길게 누르면 풀이가 뜸")
	await _touch(0, _pos("2,0"), false)
	ok(not tend.bar.hint_visible(), "떼면 풀이가 닫힘")
	# 벌리기: 당김
	var z0: float = tend.zoom
	var c := Vector2(900, 500)
	await _touch(0, c - Vector2(100, 0), true)
	await _touch(1, c + Vector2(100, 0), true)
	await _tdrag(0, c - Vector2(160, 0))
	await _tdrag(1, c + Vector2(160, 0))
	await _touch(0, c - Vector2(160, 0), false)
	await _touch(1, c + Vector2(160, 0), false)
	ok(tend.zoom < z0, "벌리면 당겨짐(줌이 작아짐)")
	await _touch(0, _pos("-2,2"), true)
	await _touch(0, _pos("-2,2"), false)
	# 비틀기: 판이 돎
	var az0: float = tend.az
	await _touch(0, c - Vector2(150, 0), true)
	await _touch(1, c + Vector2(150, 0), true)
	await _tdrag(1, c + Vector2(150, 60))
	await _tdrag(0, c - Vector2(150, 60))
	await _touch(0, c - Vector2(150, 60), false)
	await _touch(1, c + Vector2(150, 60), false)
	ok(absf(tend.az - az0) > 0.1, "비틀면 판이 돎")
	await _touch(0, _pos("1,1"), true)
	await _touch(0, _pos("1,1"), false)
	return _answer()


## 마우스: 왼쪽 누르기, 왼쪽 끌기, 올려 두기, 휠 뒤 누르기, 오른쪽 끌기 뒤 누르기
func _by_mouse() -> Dictionary:
	await _fresh()
	tend.set_tool("water")
	await _mmove(_pos("0,1"))
	await _mbtn(MOUSE_BUTTON_LEFT, _pos("0,1"), true)
	await _mbtn(MOUSE_BUTTON_LEFT, _pos("0,1"), false)
	var a := _pos("-1,0")
	var b := _pos("1,-1")
	await _mmove(a)
	await _mbtn(MOUSE_BUTTON_LEFT, a, true)
	for i in range(1, 9):
		await _mmove(a.lerp(b, i / 8.0), MOUSE_BUTTON_MASK_LEFT)
	await _mbtn(MOUSE_BUTTON_LEFT, b, false)
	# 올려 두면 풀이
	await _mmove(_pos("2,0"))
	tend._process(0.5)
	ok(tend.bar.hint_visible(), "마우스를 올려 두면 풀이가 뜸")
	var z0: float = tend.zoom
	for i in 4:
		await _mbtn(MOUSE_BUTTON_WHEEL_UP, Vector2(900, 500), true)
	ok(tend.zoom < z0, "휠을 올리면 당겨짐")
	await _mmove(_pos("-2,2"))
	await _mbtn(MOUSE_BUTTON_LEFT, _pos("-2,2"), true)
	await _mbtn(MOUSE_BUTTON_LEFT, _pos("-2,2"), false)
	var az0: float = tend.az
	await _mbtn(MOUSE_BUTTON_RIGHT, Vector2(900, 500), true)
	await _mmove(Vector2(1000, 500), MOUSE_BUTTON_MASK_RIGHT, Vector2(100, 0))
	await _mbtn(MOUSE_BUTTON_RIGHT, Vector2(1000, 500), false)
	ok(absf(tend.az - az0) > 0.1, "오른쪽 끌기로 판이 돎")
	await _mmove(_pos("1,1"))
	await _mbtn(MOUSE_BUTTON_LEFT, _pos("1,1"), true)
	await _mbtn(MOUSE_BUTTON_LEFT, _pos("1,1"), false)
	return _answer()


func test_손가락과_마우스가_같은_답() -> bool:
	await _boot()
	var start: Dictionary
	await _fresh()
	start = _answer()
	var t := await _by_touch()
	var m := await _by_mouse()
	var want := ["0,1", "-1,0", "1,-1", "-2,2", "1,1"]
	var changed: Array = []
	for k in t.tiles:
		if t.tiles[k] != start.tiles[k]:
			changed.append(k)
	for k in want:
		ok(k in changed, "손가락이 바꾼 칸 " + k)
		eq(t.tiles[k], "water", "물이 된 칸 " + k)
	ok(changed.size() >= 6, "끌기가 사이 칸도 칠함(%d칸)" % changed.size())
	eq(m.tiles, t.tiles, "마우스도 같은 칸")
	eq(m.money, t.money, "돈이 같음")
	ok(t.money < start.money, "돈이 줄었음")
	eq(m.counts, t.counts, "칸 개수(규칙의 셈)가 같음")
	eq(m.levels, t.levels, "규칙의 답(종마다의 수준)이 같음")
	return true


func test_흉내_마우스는_한_번만() -> bool:
	await _boot()
	await _fresh()
	tend.set_tool("marsh")
	var m0: float = game.state.money
	# 손가락 하나는 고도가 흉내 마우스(device -1)도 냄. 그것으로 두 번 칠하지 않음
	await _touch(0, _pos("0,0"), true)
	await _touch(0, _pos("0,0"), false)
	eq(game.state.z.field.tiles["0,0"], "marsh", "바뀜")
	eq(tend.undo.stack.size(), 1, "되돌리기 하나")
	ok(m0 - game.state.money <= 3.0, "한 칸 값만 듦")
	return true


func test_표시() -> bool:
	await _boot()
	await _fresh()
	tend.set_tool("wood")
	var woods: Array = []
	for k in game.state.z.field.tiles:
		if game.state.z.field.tiles[k] == "wood":
			woods.append(k)
	eq(tend.marks.group_keys.size(), woods.size(), "숲을 고르면 숲 칸 무리가 표시됨")
	ok(tend.marks._group.mesh != null, "무리 테두리 그물이 있음")
	await _mmove(_pos("3,-3"))
	eq(tend.marks.cursor_key, "3,-3", "마우스가 올라간 칸")
	eq(tend.marks.cursor_style, "block", "집 칸은 바꿀 수 없게 보임")
	await _mmove(_pos("0,0"))
	eq(tend.marks.cursor_style, "ok", "논 칸은 바꿀 수 있게 보임")
	await _mmove(_pos("-2,0"))
	eq(tend.marks.cursor_style, "same", "이미 숲인 칸")
	# 손가락이 닿은 칸은 마우스보다 먼저
	await _touch(0, _pos("1,0"), true)
	eq(tend.marks.cursor_key, "1,0", "손가락이 닿은 칸")
	await _touch(0, _pos("1,0"), false)
	# 칸을 바꾸면 무리가 늘어남
	eq(tend.marks.group_keys.size(), woods.size() + 1, "바꾼 칸이 무리에 들어감")
	tend.set_tool("")
	eq(tend.marks.group_keys.size(), 0, "손이면 무리 표시 없음")
	return true


func test_되돌리기() -> bool:
	await _boot()
	await _fresh()
	var s0: Dictionary = _answer()
	var paint0: Dictionary = game.state.today.paint.duplicate(true)
	tend.set_tool("reedbed")
	await _touch(0, _pos("0,0"), true)
	await _touch(0, _pos("0,0"), false)
	var a := _pos("1,0")
	var b := _pos("2,-1")
	await _touch(0, a, true)
	for i in range(1, 6):
		await _tdrag(0, a.lerp(b, i / 5.0))
	await _touch(0, b, false)
	eq(tend.undo.stack.size(), 2, "붓 둘이 되돌리기 둘")
	eq(tend.stroke_info().changed, 2, "마지막 붓이 바꾼 칸 수")
	tend.set_tool("")
	# 키 Ctrl+Z
	var k := InputEventKey.new()
	k.physical_keycode = KEY_Z
	k.keycode = KEY_Z
	k.ctrl_pressed = true
	k.meta_pressed = OS.get_name() == "macOS"
	k.pressed = true
	await _send(k)
	k = k.duplicate()
	k.pressed = false
	await _send(k)
	eq(tend.undo.stack.size(), 1, "Ctrl+Z로 하나 되돌림")
	eq(game.state.z.field.tiles["1,0"], s0.tiles["1,0"], "끌어 바꾼 칸이 돌아옴")
	eq(game.state.z.field.tiles["0,0"], "reedbed", "앞의 붓은 그대로")
	ok(tend.undo_last(), "단추로 또 되돌림")
	eq(_answer(), s0, "칸, 돈, 규칙의 답이 처음과 같음")
	eq(game.state.today.paint, paint0, "오늘의 바꾼 기록도 처음과 같음")
	ok(not tend.undo_last(), "더 되돌릴 것이 없음")
	return true


func test_아침이면_되돌리기를_비움() -> bool:
	await _boot()
	await _fresh()
	tend.set_tool("grass")
	tend._begin_stroke()
	tend.use_cell("0,0")
	tend._end_stroke()
	ok(tend.can_undo(), "되돌릴 것이 있음")
	Bus.morning.emit()
	ok(not tend.can_undo(), "아침이 오면 비움")
	return true


func test_손가락의_처음_당김() -> bool:
	await _boot()
	await _fresh()
	tend._touch_zoom_set = false
	var z: float = tend.fit_touch_zoom()
	ok(z <= 1.0 and z >= tend.ZOOM_MIN, "줌이 범위 안")
	ok(tend.median_cell() >= tend.FINGER or is_equal_approx(z, tend.ZOOM_MIN), "칸의 가운데값이 손가락 폭보다 작지 않음")
	near(tend.el, tend.TOUCH_EL, 1e-9, "손가락이면 카메라를 세움")
	# 당긴 채 누른 자리의 칸이 그 칸
	eq(tend.cell_at(_pos("2,1")), "2,1", "칸 고르기가 땅 높이를 따라 맞음")
	eq(tend.cell_at(_pos("-3,3")), "-3,3", "숲 칸(높은 땅)도 맞음")
	return true


func test_비틀기는_손가락을_따라_돎() -> bool:
	await _boot()
	await _fresh()
	# 판 가운데에 대한 칸 하나의 화면 각을 봄. 손가락을 시계 방향(+)으로 비틀면 판도 화면에서 시계 방향으로
	var c0 := _pos("0,0")
	var p0 := _pos("3,0") - c0
	tend.gestures.twist.emit(0.2, Vector2.ZERO)
	await frames(1)
	var p1 := _pos("3,0") - _pos("0,0")
	var d := angle_difference(p0.angle(), p1.angle())
	ok(d > 0.0, "판이 화면에서 시계 방향으로 돎(%.3f)" % d)
	return true


func test_한_손가락_끌기로_판을_돌림() -> bool:
	await _boot()
	await _fresh()
	# 도구 없이 끌면 판이 돎. 화면 아래쪽(가까운) 칸이 손가락을 따라 같은 쪽으로 감(웹 판 마우스와 같은 방향)
	var near_k := ""
	var best := -INF
	for k in game.state.z.field.tiles:
		if _pos(k).y > best:
			best = _pos(k).y
			near_k = k
	var x0 := _pos(near_k).x
	var a := Vector2(700, 300)
	await _touch(0, a, true)
	for i in range(1, 6):
		await _tdrag(0, a + Vector2(40 * i, 0))
	await _touch(0, a + Vector2(200, 0), false)
	ok(_pos(near_k).x > x0, "가까운 칸이 오른쪽으로 감")
	ok(not tend.can_undo(), "손이면 칸을 바꾸지 않음")
	return true
