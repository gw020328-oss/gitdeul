class_name UiHand
extends Control
## 길잡이의 손가락. 손끝이 to(화면 점)를 콕콕 누름. 게임의 손그림 결로 직접 그린 것(먹빛 선, 종이빛 속, 소매 끝).
## 다음 자리가 바뀌면 그리로 미끄러져 감. 움직임을 줄이면(TendPlan.still) 짚은 채 멈춘 그림.

const BEAT := 1.15
## 손끝이 (0, 0), 위를 가리키는 손의 바깥 선
const OUTLINE := [
	Vector2(0.0, 0.0), Vector2(0.12, 0.07), Vector2(0.15, 0.3), Vector2(0.16, 0.6), Vector2(0.25, 0.53), Vector2(0.37, 0.58), Vector2(0.41, 0.7),
	Vector2(0.5, 0.64), Vector2(0.6, 0.7), Vector2(0.63, 0.82), Vector2(0.71, 0.78), Vector2(0.8, 0.87), Vector2(0.81, 1.05), Vector2(0.77, 1.28), Vector2(0.66, 1.5),
	Vector2(0.64, 1.62), Vector2(0.1, 1.62), Vector2(0.08, 1.5), Vector2(-0.08, 1.3), Vector2(-0.28, 1.08), Vector2(-0.37, 0.93), Vector2(-0.29, 0.83), Vector2(-0.18, 0.9),
	Vector2(-0.12, 0.98), Vector2(-0.13, 0.65), Vector2(-0.14, 0.3), Vector2(-0.11, 0.07)]
const CREASES := [[Vector2(0.16, 0.6), Vector2(0.17, 0.84)], [Vector2(0.41, 0.7), Vector2(0.41, 0.9)], [Vector2(0.63, 0.82), Vector2(0.61, 0.98)]]
const CUFF := [Vector2(0.03, 1.56), Vector2(0.71, 1.53), Vector2(0.73, 1.84), Vector2(0.0, 1.86)]
const TURN := -0.42

var s := 60.0
var to := Vector2.ZERO
var _at := Vector2.INF
var _t := 0.0


func _init(scale_px: float = 60.0) -> void:
	s = scale_px
	name = "Hand"
	mouse_filter = Control.MOUSE_FILTER_IGNORE


## 짚을 점. 처음이거나 움직임을 줄이면 바로 그 자리
func aim(p: Vector2) -> void:
	to = p
	if not visible or not _at.is_finite() or TendPlan.still():
		_at = p
	visible = true


func _process(dt: float) -> void:
	if not visible:
		return
	if not TendPlan.still():
		_t += dt
		_at = _at.lerp(to, 1.0 - exp(-dt * 9.0))
	queue_redraw()


## 누름의 깊이 0(뗌)~1(닿음)
func press() -> float:
	if TendPlan.still():
		return 1.0
	return pow(0.5 - 0.5 * cos(TAU * _t / BEAT), 1.6)


func _draw() -> void:
	if not _at.is_finite():
		return
	var C := NotebookTheme.C
	var k := press()
	var ph := fposmod(_t / BEAT - 0.5, 1.0)
	# 닿을 때 퍼지는 동그라미
	if not TendPlan.still() and ph < 0.55:
		var u := ph / 0.55
		draw_arc(_at, s * (0.15 + 0.5 * u), 0.0, TAU, 28, Color(C.paper_hi, 0.9 * (1.0 - u)), s * 0.07, true)
	var away := Vector2(0.32, 0.42) * s * (1.0 - k)
	draw_set_transform(_at + away + Vector2(s * 0.05, s * 0.09), TURN, Vector2(s, s))
	var body := _smooth(OUTLINE)
	draw_colored_polygon(body, Color(C.ink, 0.28))
	draw_set_transform(_at + away, TURN, Vector2(s, s))
	draw_colored_polygon(PackedVector2Array(CUFF), C.accent)
	var cuff := PackedVector2Array(CUFF)
	cuff.append(CUFF[0])
	draw_polyline(cuff, C.ink, 0.05, true)
	draw_colored_polygon(body, C.paper_hi)
	var line := body.duplicate()
	line.append(body[0])
	draw_polyline(line, C.ink, 0.06, true)
	for c in CREASES:
		draw_line(c[0], c[1], C.ink, 0.045, true)
	draw_set_transform(Vector2.ZERO)


## 점들을 지나는 부드러운 선(닫힘)
static func _smooth(pts: Array) -> PackedVector2Array:
	var out := PackedVector2Array()
	var n := pts.size()
	for i in n:
		for j in 4:
			out.append((pts[i] as Vector2).cubic_interpolate(pts[(i + 1) % n], pts[(i - 1 + n) % n], pts[(i + 2) % n], j / 4.0))
	return out
