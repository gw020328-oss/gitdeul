class_name WalkTouch
extends Node
## 걷는 화면의 손가락 조작. 몸짓 읽개(input/gestures.gd, G3)를 자식으로 두고 두 방식을 가름(설계 5장).
##
## 가. 누른 곳으로 걷기(tap, 처음 설정)
##   - 땅을 누르면 그곳까지 걸어감. 두 번 누르면 뜀(뛰면 이웃이 놀람)
##   - 한 손가락 끌기는 둘러보기. 걷는 동안에도 됨
##   - 폐비닐 가까이를 누르면, 손이 닿는 거리면 주움. 흔적(돋보기)을 누르면 살핌(멀면 걸어가서. walk_survey.gd)
## 나. 왼손 막대, 오른손 끌기(sticks)
##   - 화면 왼쪽 반에 손가락을 대면 그 자리에 막대가 생김. 끝까지 밀면 뜀
##   - 오른쪽 반 끌기는 둘러보기. 오른쪽을 짧게 누르면 그 자리의 폐비닐을 줍거나 흔적을 살핌
## 두 손가락 벌리기는 사진기의 렌즈 자리로 비워 둠(G10). 쌍안경을 든 동안 끌기는 느려짐(walk.gd 의 look)

const LOOK_PER_H := 1.7  # 화면 높이만큼 끌면 도는 라디안(약 97도)
const STICK_R := 0.12  # 막대의 반지름(화면 높이의 비)
const STICK_DEAD := 0.12  # 이만큼 안쪽은 서 있음
const STICK_RUN := 1.05  # 손가락이 막대 끝을 이만큼 넘으면 뜀
const STICK_FOLLOW := 1.5  # 이보다 멀리 끌면 막대의 가운데가 손가락을 따라옴

var walk  # WalkMode
var gestures: Gestures
var mode := Settings.WALK_TAP
## 막대 방식의 지금 값. stick 은 x 오른쪽, y 아래(화면 쪽). 길이 0~1
var stick := Vector2.ZERO
var stick_run := false
var stick_on := false
var stick_origin := Vector2.ZERO
var stick_pos := Vector2.ZERO
var _stick_i := -1
var _look_i := -1
var _look_moved := 0.0
var _on_ui := {}  # UI 위에 닿은 손가락
## 끌기의 첫 사건은 누른 자리에서 문턱(Gestures.SLOP 24화소)을 넘기까지 쌓인 거리가 한꺼번에 옴. 둘러보기에 그대로 쓰면 끌 때마다 2도 넘게 튐
var _drag_first := false


func _ready() -> void:
	gestures = Gestures.new()
	gestures.name = "Gestures"
	add_child(gestures)
	gestures.set_process_unhandled_input(false)  # 손가락은 이 노드가 먼저 보고 넘김(_unhandled_input)
	gestures.tap.connect(_on_tap)
	gestures.double_tap.connect(_on_double_tap)
	gestures.drag_start.connect(func(_p, _s): _drag_first = true)
	gestures.drag.connect(_on_drag)
	gestures.finger_down.connect(_on_finger_down)
	gestures.finger_move.connect(_on_finger_move)
	gestures.finger_up.connect(_on_finger_up)
	gestures.pinch.connect(_on_pinch)


func set_mode(m: String) -> void:
	if m != Settings.WALK_STICKS:
		m = Settings.WALK_TAP
	if m == mode:
		return
	mode = m
	reset()


func reset() -> void:
	if gestures:
		gestures.reset()
	stick = Vector2.ZERO
	stick_run = false
	stick_on = false
	_stick_i = -1
	_look_i = -1
	_on_ui.clear()


## 시험과 개발용: 가짜 사건을 곧바로 넣음
func feed(event: InputEvent) -> void:
	gestures.feed(event)


## 손가락이 화면의 단추(UI) 위에 닿으면 그 손가락은 걷기와 둘러보기에 쓰지 않음.
## 고도는 손가락을 UI 에 흉내 낸 마우스로도 주지만, 손가락 사건 자체는 3D 쪽(_unhandled_input)까지 내려오기 때문
func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		var t := event as InputEventScreenTouch
		if t.pressed and ui_at(t.position) != null:
			_on_ui[t.index] = true
			return
		if _on_ui.has(t.index):
			if not t.pressed:
				_on_ui.erase(t.index)
			return
	elif event is InputEventScreenDrag:
		if _on_ui.has((event as InputEventScreenDrag).index):
			return
	else:
		return
	gestures.feed(event)
	get_viewport().set_input_as_handled()


## 화면의 한 점 위에 있는, 누르는 것을 받는 UI(보임, mouse_filter 가 STOP). 화면을 거의 다 덮는 바탕 판은 치지 않음
func ui_at(pos: Vector2) -> Control:
	var vp := get_viewport().get_visible_rect().size
	for layer in get_tree().root.find_children("*", "CanvasLayer", true, false):
		if not (layer as CanvasLayer).visible:
			continue
		for c in layer.find_children("*", "Control", true, false):
			var ctl := c as Control
			if ctl.mouse_filter != Control.MOUSE_FILTER_STOP or not ctl.is_visible_in_tree():
				continue
			var r := ctl.get_global_rect()
			if r.size.x * r.size.y > vp.x * vp.y * 0.6:
				continue
			if r.has_point(pos):
				return ctl
	return null


func _vh() -> float:
	return maxf(1.0, get_viewport().get_visible_rect().size.y) if is_inside_tree() else 1080.0


func _vw() -> float:
	return maxf(1.0, get_viewport().get_visible_rect().size.x) if is_inside_tree() else 2400.0


# ---------------------------------------------------------------- 가. 누른 곳으로 걷기

func _on_tap(pos: Vector2) -> void:
	if mode == Settings.WALK_TAP:
		walk.tap_at(pos, false)
	elif pos.x >= _vw() * 0.5:
		walk.pick_tap(pos)


func _on_double_tap(pos: Vector2) -> void:
	if mode == Settings.WALK_TAP:
		walk.tap_at(pos, true)


func _on_drag(_pos: Vector2, rel: Vector2) -> void:
	if _drag_first:
		_drag_first = false
		return
	if mode == Settings.WALK_TAP:
		walk.look(rel * LOOK_PER_H / _vh(), true)


func _on_pinch(factor: float, _center: Vector2) -> void:
	# 사진기의 렌즈(G10). 사진기를 든 동안만
	if walk.cam_on:
		Input.action_press("zoom_in" if factor > 1.0 else "zoom_out")
		Input.action_release("zoom_in" if factor > 1.0 else "zoom_out")


# ---------------------------------------------------------------- 나. 왼손 막대, 오른손 끌기

func _on_finger_down(index: int, pos: Vector2) -> void:
	if mode != Settings.WALK_STICKS:
		return
	if pos.x < _vw() * 0.5 and _stick_i < 0:
		_stick_i = index
		stick_on = true
		stick_origin = pos
		stick_pos = pos
		stick = Vector2.ZERO
		stick_run = false
	elif _look_i < 0 and index != _stick_i:
		_look_i = index
		_look_moved = 0.0


func _on_finger_move(index: int, pos: Vector2, rel: Vector2) -> void:
	if mode != Settings.WALK_STICKS:
		return
	if index == _stick_i:
		var r := STICK_R * _vh()
		var d := pos - stick_origin
		if d.length() > r * STICK_FOLLOW:
			stick_origin = pos - d.normalized() * r * STICK_FOLLOW
			d = pos - stick_origin
		stick_pos = pos
		var k := d.length() / r
		stick_run = k > STICK_RUN
		stick = Vector2.ZERO if k < STICK_DEAD else d.normalized() * minf(1.0, (k - STICK_DEAD) / (1.0 - STICK_DEAD))
	elif index == _look_i:
		_look_moved += rel.length()
		walk.look(rel * LOOK_PER_H / _vh(), true)


func _on_finger_up(index: int, _pos: Vector2) -> void:
	if index == _stick_i:
		_stick_i = -1
		stick_on = false
		stick = Vector2.ZERO
		stick_run = false
	elif index == _look_i:
		_look_i = -1
