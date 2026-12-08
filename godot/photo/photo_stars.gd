class_name PhotoStars
extends Control
## 별 셋(G10): 찍힌 별은 채우고 안 찍힌 별은 옅은 테만. 결과 카드와 사진첩이 같이 씀.

var n := 0
var big := 24.0


static func row(count: int, size: float) -> Control:
	var s := PhotoStars.new()
	s.n = count
	s.big = size
	s.custom_minimum_size = Vector2(size * 3.2, size)
	s.mouse_filter = Control.MOUSE_FILTER_IGNORE
	s.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return s


static func points(c: Vector2, r: float) -> PackedVector2Array:
	var out := PackedVector2Array()
	for i in 10:
		var a := -PI / 2.0 + float(i) * PI / 5.0
		var rr := r if i % 2 == 0 else r * 0.45
		out.append(c + Vector2(cos(a), sin(a)) * rr)
	return out


func _draw() -> void:
	var on: Color = NotebookTheme.C.stamp
	var off: Color = NotebookTheme.C.stg_off
	var r := big * 0.5
	for i in 3:
		var c := Vector2(r + float(i) * big * 1.1, big * 0.5)
		var pts := points(c, r)
		if i < n:
			draw_colored_polygon(pts, on)
		else:
			pts.append(pts[0])
			draw_polyline(pts, off, maxf(1.5, big / 12.0), true)
