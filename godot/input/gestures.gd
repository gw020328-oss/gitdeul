class_name Gestures
extends Node
## 손가락 몸짓 읽개. 주인은 G3, G4도 씀. 약속은 input/README.md.
## 손가락(InputEventScreenTouch, InputEventScreenDrag)만 읽고, 마우스와 키는 읽지 않음.

signal tap(pos: Vector2)
signal double_tap(pos: Vector2)
signal drag_start(pos: Vector2, start: Vector2)
signal drag(pos: Vector2, rel: Vector2)
signal drag_end(pos: Vector2)
signal long_press(pos: Vector2)
signal long_press_move(pos: Vector2)
signal long_press_end(pos: Vector2)
signal cancel
signal two_start(center: Vector2)
signal pinch(factor: float, center: Vector2)
signal twist(angle: float, center: Vector2)
signal pan2(rel: Vector2, center: Vector2)
signal two_end
signal finger_down(index: int, pos: Vector2)
signal finger_move(index: int, pos: Vector2, rel: Vector2)
signal finger_up(index: int, pos: Vector2)

## 누르기로 치는 움직임의 끝(뷰포트 좌표). 폰 크기 창(뷰포트 2400x1080)에서 손가락 폭의 4분의 1쯤
const SLOP := 24.0
## 길게 누르기로 치는 시간(초)
const LONG_SEC := 0.45
## 두 번 누르기의 사이(초)와 거리
const DOUBLE_SEC := 0.3
const DOUBLE_DIST := 60.0
## 두 손가락 몸짓이 시작되는 문턱: 거리 비 4%, 각 8도
const PINCH_START := 0.04
const TWIST_START := deg_to_rad(8.0)

enum { IDLE, PENDING, DRAG, LONG, TWO, WAIT_UP }

## 거짓이면 아무것도 읽지 않음
@export var enabled := true

var state := IDLE
## 닿아 있는 손가락: index -> 자리
var fingers: Dictionary = {}
var _now := 0.0
var _down_at := 0.0
var _start := Vector2.ZERO
var _pos := Vector2.ZERO
var _first := -1
var _last_tap_at := -10.0
var _last_tap_pos := Vector2.ZERO
var _two := PackedInt32Array()
var _two_d0 := 0.0
var _two_a0 := 0.0
var _two_d := 0.0
var _two_a := 0.0
var _two_c := Vector2.ZERO
var _pinch_on := false
var _twist_on := false


func _unhandled_input(event: InputEvent) -> void:
	if feed(event):
		get_viewport().set_input_as_handled()


func _process(delta: float) -> void:
	advance(delta)


## 남은 손가락과 몸짓을 비움(화면을 다시 켤 때)
func reset() -> void:
	fingers.clear()
	state = IDLE
	_first = -1
	_two = PackedInt32Array()


## 지금 손가락이 닿아 있는가
func busy() -> bool:
	return not fingers.is_empty()


## 사건 하나를 읽음. 손가락 사건이면 참
func feed(event: InputEvent) -> bool:
	if not enabled:
		return false
	if event is InputEventScreenTouch:
		var t := event as InputEventScreenTouch
		if t.pressed:
			_on_down(t.index, t.position)
		else:
			_on_up(t.index, t.position, t.canceled)
		return true
	if event is InputEventScreenDrag:
		var d := event as InputEventScreenDrag
		_on_move(d.index, d.position)
		return true
	return false


## 시간을 흘림(초). 길게 누르기를 셈
func advance(sec: float) -> void:
	_now += sec
	if state == PENDING and _now - _down_at >= LONG_SEC:
		state = LONG
		long_press.emit(_pos)


func _on_down(index: int, pos: Vector2) -> void:
	if fingers.has(index):
		return
	if fingers.size() >= 2:
		return  # 셋째 손가락부터는 무시
	fingers[index] = pos
	match state:
		IDLE:
			state = PENDING
			_first = index
			_start = pos
			_pos = pos
			_down_at = _now
		PENDING, DRAG, LONG:
			if state != PENDING:
				cancel.emit()
			_begin_two(_first, index)
		WAIT_UP:
			pass
	# 날것은 몸짓의 상태를 바꾼 뒤에 보냄(받는 쪽이 state로 첫 손가락인지 알 수 있게)
	finger_down.emit(index, pos)


func _on_move(index: int, pos: Vector2) -> void:
	if not fingers.has(index):
		return
	var old: Vector2 = fingers[index]
	fingers[index] = pos
	finger_move.emit(index, pos, pos - old)
	match state:
		PENDING:
			if index != _first:
				return
			_pos = pos
			if pos.distance_to(_start) > SLOP:
				state = DRAG
				drag_start.emit(pos, _start)
				drag.emit(pos, pos - _start)
		DRAG:
			if index == _first:
				drag.emit(pos, pos - old)
				_pos = pos
		LONG:
			if index == _first:
				_pos = pos
				long_press_move.emit(pos)
		TWO:
			_update_two()


func _on_up(index: int, pos: Vector2, canceled: bool) -> void:
	if not fingers.has(index):
		return
	fingers.erase(index)
	finger_up.emit(index, pos)
	match state:
		PENDING:
			if canceled:
				pass
			elif _now - _down_at < LONG_SEC:
				tap.emit(pos)
				if _now - _last_tap_at <= DOUBLE_SEC and pos.distance_to(_last_tap_pos) <= DOUBLE_DIST:
					double_tap.emit(pos)
					_last_tap_at = -10.0
				else:
					_last_tap_at = _now
					_last_tap_pos = pos
		DRAG:
			if canceled:
				cancel.emit()
			else:
				drag_end.emit(pos)
		LONG:
			if canceled:
				cancel.emit()
			else:
				long_press_end.emit(pos)
		TWO:
			two_end.emit()
	if state == TWO or state == WAIT_UP:
		state = IDLE if fingers.is_empty() else WAIT_UP
	else:
		state = IDLE
	if state == IDLE:
		_first = -1


func _begin_two(a: int, b: int) -> void:
	state = TWO
	_two = PackedInt32Array([a, b])
	var pa: Vector2 = fingers[a]
	var pb: Vector2 = fingers[b]
	_two_d0 = maxf(pa.distance_to(pb), 1.0)
	_two_a0 = (pb - pa).angle()
	_two_d = _two_d0
	_two_a = _two_a0
	_two_c = (pa + pb) * 0.5
	_pinch_on = false
	_twist_on = false
	two_start.emit(_two_c)


func _update_two() -> void:
	var pa: Vector2 = fingers[_two[0]]
	var pb: Vector2 = fingers[_two[1]]
	var d := maxf(pa.distance_to(pb), 1.0)
	var a := (pb - pa).angle()
	var c := (pa + pb) * 0.5
	if c != _two_c:
		pan2.emit(c - _two_c, c)
	_two_c = c
	if not _pinch_on and absf(d / _two_d0 - 1.0) > PINCH_START:
		_pinch_on = true
		_two_d = _two_d0
	if _pinch_on and d != _two_d:
		pinch.emit(d / _two_d, c)
	_two_d = d
	if not _twist_on and absf(angle_difference(_two_a0, a)) > TWIST_START:
		_twist_on = true
		_two_a = _two_a0
	if _twist_on:
		var da := angle_difference(_two_a, a)
		if da != 0.0:
			twist.emit(da, c)
	_two_a = a
