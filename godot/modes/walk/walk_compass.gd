class_name WalkCompass
extends Node
## 걷는 화면의 이웃 쪽 표시(GD-64. 3차 회의 영현 6번, 준형 바닷가 7번).
##   도감에 적은(Game.state.rec 1 이상) 이웃이 화면 밖에 있으면, 그 쪽 화면 가장자리(왼쪽 또는 오른쪽)에 작은 새 기호와 바깥을 가리키는 세모.
##   몸을 돌려 화면 안에 들어오면 표시가 사라짐. 아직 안 적은 이웃은 표시하지 않음(찾는 재미).
##   많아도 화면을 덮지 않게: 바라보는 쪽에서 각이 GROUP 안으로 모인 이웃은 하나로 묶어 수를 적고, 가까운 MAX_MARKS 묶음만 보임.
##   뒤에 있을수록(바라보는 쪽에서 각이 클수록) 가장자리의 아래쪽에 놓임.
## 사진기나 쌍안경을 든 동안, 창이 열린 동안(walk.active() 거짓)에는 숨김.
## 고르는 셈은 정적 함수 pick(화면 없이 시험함). 그리는 것은 _Draw.

## 표시가 뜨는 가장 먼 거리(미터). 구역 지름쯤
const RANGE := 60.0
## 이만큼(라디안, 약 23도) 안으로 모인 이웃은 하나로 묶음(바로 뒤의 한 무리가 양쪽에 따로 뜨지 않게)
const GROUP := 0.4
## 한 번에 보이는 묶음 수
const MAX_MARKS := 3
## 화면 안으로 치는 폭: 가로 시야의 반에 이만큼을 곱함(가장자리에 걸친 이웃은 아직 표시)
const IN_VIEW := 0.85

var walk  # WalkMode
var layer: CanvasLayer
var draw: Control
## 지금 보이는 표시들(시험이 읽음). pick 의 답
var marks: Array = []


func _ready() -> void:
	layer = CanvasLayer.new()
	layer.name = "WalkCompass"
	layer.layer = 5
	add_child(layer)
	draw = _Draw.new()
	draw.compass = self
	draw.set_anchors_preset(Control.PRESET_FULL_RECT)
	draw.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(draw)


func set_on(on: bool) -> void:
	if layer:
		layer.visible = on
	if not on:
		marks = []


func _process(_dt: float) -> void:
	refresh()


## 지금의 표시를 다시 셈
func refresh() -> void:
	if walk == null or not walk.is_inside_tree() or not walk.active() or walk.cam_on or walk.binoc or not Game.state.has("rec"):
		marks = []
	else:
		var cam: Camera3D = walk.cam
		var sz: Vector2 = draw.get_viewport_rect().size if draw != null else Vector2(1920, 1080)
		var half := h_half_fov(cam.fov if cam != null else WalkCfg.FOV, sz)
		# 바라보기(WalkWatch.pick)와 같은 자리와 쪽
		marks = pick(walk.actor_list(), walk.pos, float(walk.yaw), half, Game.state.rec)
	if draw != null:
		draw.queue_redraw()


## 가로 시야의 반(라디안). 고도 카메라의 fov 는 세로(keep_height)
static func h_half_fov(fov_deg: float, size: Vector2) -> float:
	var aspect := size.x / maxf(size.y, 1.0)
	return atan(tan(deg_to_rad(fov_deg) * 0.5) * aspect)


## 바라보는 쪽(yaw)에서 본 이웃 쪽의 각. 오른쪽이 +, 왼쪽이 -. -PI~PI
static func bearing(pos: Vector2, yaw: float, p: Vector2) -> float:
	var f := Vector2(-sin(yaw), -cos(yaw))
	var r := Vector2(cos(yaw), -sin(yaw))
	var d := p - pos
	return atan2(d.dot(r), d.dot(f))


## 표시 고르기. list 는 WalkWatch.info 꼴의 사전들. rec 는 Game.state.rec.
## 답: 가까운 차례의 묶음 [{ "a": 각, "side": -1 또는 1, "n": 이웃 수, "sp": 가장 가까운 이웃의 종, "d": 거리 }]
static func pick(list: Array, pos: Vector2, yaw: float, half_fov: float, rec: Dictionary) -> Array:
	var cand := []
	for e in list:
		if bool(e.get("gone", false)):
			continue
		var sp := str(e.get("sp", ""))
		if sp == "" or float(rec.get(sp, 0)) < 1.0:
			continue
		var p := Vector2(float(e.get("x", 0.0)), float(e.get("z", 0.0)))
		var d := pos.distance_to(p)
		if d > RANGE:
			continue
		var a := bearing(pos, yaw, p)
		if absf(a) < half_fov * IN_VIEW:
			continue
		cand.append({"a": a, "d": d, "sp": sp})
	cand.sort_custom(func(x, y): return x.d < y.d)
	var groups := []
	for c in cand:
		var joined := false
		for g in groups:
			if absf(angle_difference(float(g.a), float(c.a))) < GROUP:
				g.n += 1
				joined = true
				break
		if not joined:
			groups.append({"a": c.a, "side": 1 if c.a >= 0.0 else -1, "n": 1, "sp": c.sp, "d": c.d})
	return groups.slice(0, MAX_MARKS)


## 표시 하나가 놓이는 화면 자리. 옆 가장자리에서, 뒤에 있을수록 아래로.
## 높이는 화면의 0.24~0.44: 폰에서 왼쪽 위 기호 칸과 오른쪽 단추 줄(걷는 띠)을 비킴
static func spot(m: Dictionary, half_fov: float, size: Vector2, pad: float) -> Vector2:
	var back := clampf((absf(float(m.a)) - half_fov) / maxf(PI - half_fov, 0.01), 0.0, 1.0)
	var y := lerpf(size.y * 0.24, size.y * 0.44, back)
	var x := size.x - pad if int(m.side) > 0 else pad
	return Vector2(x, y)


class _Draw:
	extends Control
	var compass: WalkCompass

	func _draw() -> void:
		if compass == null or compass.marks.is_empty():
			return
		var sz := get_viewport_rect().size
		var s := clampf(sz.y * 0.07, 30.0, 60.0)  # 기호 크기
		var pad := s * 1.6
		var cam: Camera3D = compass.walk.cam if compass.walk != null else null
		var half := WalkCompass.h_half_fov(cam.fov if cam != null else WalkCfg.FOV, sz)
		var used := []
		var bird: Texture2D = UiKit.tex("bird")
		var font := NotebookTheme.font("body")
		for m in compass.marks:
			var p := WalkCompass.spot(m, half, sz, pad)
			# 같은 쪽에서 겹치면 아래로 비킴
			for q in used:
				if absf(q.x - p.x) < 1.0 and absf(q.y - p.y) < s * 1.6:
					p.y = q.y + s * 1.6
			used.append(p)
			var near_k := clampf(1.0 - float(m.d) / WalkCompass.RANGE, 0.0, 1.0)
			var alpha := lerpf(0.6, 0.95, near_k)
			# 바탕 동그라미
			draw_circle(p, s * 0.72, Color(0.17, 0.15, 0.13, 0.6 * alpha))
			draw_arc(p, s * 0.72, 0, TAU, 32, Color(1, 0.97, 0.88, 0.7 * alpha), 2.0, true)
			if bird != null:
				draw_texture_rect(bird, Rect2(p - Vector2(s, s) * 0.45, Vector2(s, s) * 0.9), false, Color(1, 0.97, 0.88, alpha))
			# 바깥을 가리키는 세모
			var dx := float(m.side)
			var tip := p + Vector2(dx * s * 1.2, 0)
			var base := p + Vector2(dx * s * 0.82, 0)
			var tri := PackedVector2Array([tip, base + Vector2(0, -s * 0.32), base + Vector2(0, s * 0.32)])
			draw_colored_polygon(tri, Color(1, 0.97, 0.88, alpha))
			# 묶인 수
			if int(m.n) > 1:
				var fs := int(s * 0.55)
				var txt := str(int(m.n))
				var tp := p + Vector2(-dx * s * 0.95 - (font.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x if dx > 0 else 0.0), fs * 0.35)
				draw_string_outline(font, tp, txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, maxi(2, fs / 6), Color(0.17, 0.15, 0.13, 0.8))
				draw_string(font, tp, txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(1, 0.99, 0.95))
