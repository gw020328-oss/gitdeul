class_name UiShape
extends StyleBox
## 네모가 아닌 바탕(GD-46, 규원: "저 네모난 글자 칸이나 그런게 AI 티 나는거 같은데"). 글자를 네모 칸에 넣는 대신 쓰는 꼴들.
##   BRUSH  붓으로 한 번 그은 자국. 두 끝이 마르고 위아래가 고르지 않음(위 띠의 날과 돈, 고른 것의 칠)
##   TORN   손으로 찢은 종이. 네 변이 모두 고르지 않고 찢긴 속살이 옅게 보임(알림, 안내, 예보, 도구 줄)
##   DISC   둥근 종이 한 점(기호 단추). 기호 쪽 끝에만 그리고 글은 바탕 없이 곁에 둠(disc, side)
##   RING   연필로 두른 동그라미(고른 갈래)
##   HALO   바탕 없이 기호 둘레에 종이빛 번짐만(tex 를 둘레로 여러 번 옅게)
## 그림 파일과 셰이더를 쓰지 않고 삼각형 수백 개로 그림. 만든 꼴은 크기마다 기억해 다시 셈하지 않음(폰에서 가볍게). 꼴은 seed 로 정해져 크기가 같으면 늘 같음.
## 고도가 duplicate() 할 때 값이 따라오게 모두 @export 로 둠(UiTileIcons 가 바탕을 베껴 여백을 고침)

##   WASH   바탕 없는 글 뒤의 종이빛 번짐만(가장자리가 풀어져 네모로 안 보임)
enum { BRUSH, TORN, DISC, RING, HALO, WASH }

@export var shape := TORN
@export var color := Color.WHITE
@export var edge := Color(0, 0, 0, 0)
@export var seed_n := 1
## 고르지 않은 정도(화소). 0이면 배치의 배율로 정함
@export var rough := 6.0
@export var shadow := Color(0, 0, 0, 0)
## BRUSH: 끝이 둥글게 마르는 길이(높이의 몇 배)
@export var cap_k := 0.55
## BRUSH: 끝의 붓털이 삐져나온 정도(0이면 없음)
@export var hair := 1.0
## DISC: 지름과 자리(-1 왼쪽, 0 가운데, 1 오른쪽). 지름이 0이면 짧은 변
@export var disc := 0.0
@export var side := 0
## 바탕을 칸의 바깥으로 넓히는 만큼(글 자리와 누르는 자리는 그대로)
@export var grow := Vector2.ZERO
## DISC, WASH: 바탕 없는 글의 크기(그 뒤에 번짐을 깖). 0이면 안 깖
@export var text_size := Vector2.ZERO
## HALO 의 기호와 크기
@export var tex: Texture2D
@export var tex_size := 0.0


func _draw(ci: RID, r0: Rect2) -> void:
	var r := r0.grow_individual(grow.x, grow.y, grow.x, grow.y)
	if r.size.x < 4.0 or r.size.y < 4.0:
		return
	match shape:
		BRUSH: _brush(ci, r)
		TORN: _torn(ci, r)
		DISC: _disc(ci, r)
		RING: _ring(ci, r)
		HALO: _halo(ci, r)
		WASH: _wash(ci, r.get_center())


func _get_draw_rect(r: Rect2) -> Rect2:
	return r.grow_individual(grow.x, grow.y, grow.x, grow.y).grow(rough * 2.0 + 6.0)


## 0~1 의 부드러운 잡음. 왼쪽 위에서부터 재므로 글이 바뀌어 폭이 달라져도 왼쪽 꼴은 그대로
func _n(line: int, t: float) -> float:
	var i := floori(t)
	var f := t - i
	f = f * f * (3.0 - 2.0 * f)
	return lerpf(_h(line, i), _h(line, i + 1), f)


func _h(line: int, i: int) -> float:
	return float(hash(Vector3i(seed_n, line, i)) % 1000) / 1000.0


func _fill(ci: RID, pts: PackedVector2Array, c: Color, off: Vector2 = Vector2.ZERO) -> void:
	var p := pts
	if off != Vector2.ZERO:
		p = PackedVector2Array()
		for q in pts:
			p.append(q + off)
	RenderingServer.canvas_item_add_polygon(ci, p, PackedColorArray([c]))
	# 가장자리의 계단을 지움
	if c.a > 0.6:
		var l := p.duplicate()
		l.append(p[0])
		RenderingServer.canvas_item_add_polyline(ci, l, PackedColorArray([Color(c, c.a * 0.8)]), 1.5, true)


## 만든 꼴(점과 삼각형)을 크기마다 기억함. 같은 크기로 다시 그릴 때 셈하지 않게. 알림처럼 크기가 자주 바뀌면 비우고 새로
var _cache := {}


func _mesh(key: Array, build: Callable) -> Array:
	if not _cache.has(key):
		if _cache.size() >= 8:
			_cache.clear()
		_cache[key] = build.call()
	return _cache[key]


## [점, 삼각형, 둘레]를 그림. 고도의 다각형 쪼개기는 점이 많으면 느려서(창 하나에 18ms) 삼각형을 직접 엮어 넘김
func _put(ci: RID, me: Array, at: Vector2, c: Color, smooth_edge: bool = true) -> void:
	RenderingServer.canvas_item_add_set_transform(ci, Transform2D(0.0, at))
	RenderingServer.canvas_item_add_triangle_array(ci, me[1], me[0], PackedColorArray([c]))
	if smooth_edge and c.a > 0.6:
		RenderingServer.canvas_item_add_polyline(ci, me[2], PackedColorArray([Color(c, c.a * 0.8)]), 1.5, true)
	RenderingServer.canvas_item_add_set_transform(ci, Transform2D.IDENTITY)


## 위아래 선(점 수가 같고 x 도 같음) 사이를 엮음
static func _strip(idx: PackedInt32Array, a0: int, b0: int, n: int) -> void:
	for i in n - 1:
		idx.append_array([a0 + i, a0 + i + 1, b0 + i + 1, a0 + i, b0 + i + 1, b0 + i])


## 찢은 종이: 큰 물결(손이 간 자리)과 잔 결(섬유)을 더함. inset 은 안으로 들어간 만큼
func _torn_mesh(w: float, h: float, inset: float) -> Array:
	# 변이 들어가는 만큼은 많아야 2.5a(옆은 3.25a), 모서리는 3.5a. 작은 칸에서도 선이 엇갈리지 않게 a 를 묶음
	var a := minf(rough, minf(w, h) * 0.12)
	var ins := minf(inset, a * 0.5)
	var c0 := a * 3.5
	var step := maxf(4.0, rough * 1.1)
	var nx := clampi(int(w / step), 4, 180) + 1
	var ny := clampi(int(h / step), 4, 100) + 1
	var top := PackedVector2Array()
	var bot := PackedVector2Array()
	var lf := PackedVector2Array()
	var rt := PackedVector2Array()
	var li := PackedVector2Array()
	var ri := PackedVector2Array()
	for i in nx:
		var x := lerpf(c0, w - c0, float(i) / (nx - 1))
		top.append(Vector2(x, _off(1, x, a, ins)))
		bot.append(Vector2(x, h - _off(3, x, a, ins)))
	for i in ny:
		var y := lerpf(c0, h - c0, float(i) / (ny - 1))
		lf.append(Vector2(_off(4, y, a, ins) * 1.3, y))
		li.append(Vector2(c0, y))
		ri.append(Vector2(w - c0, y))
		rt.append(Vector2(w - _off(2, y, a, ins) * 1.3, y))
	var pts := top + bot + lf + li + ri + rt
	var idx := PackedInt32Array()
	var L := nx * 2
	_strip(idx, 0, nx, nx)
	_strip(idx, L, L + ny, ny)
	_strip(idx, L + ny * 2, L + ny * 3, ny)
	# 비스듬한 네 귀
	idx.append_array([0, L + ny, L, nx, L + ny * 2 - 1, L + ny - 1])
	idx.append_array([nx - 1, L + ny * 2, L + ny * 3, nx * 2 - 1, L + ny * 3 - 1, L + ny * 4 - 1])
	bot.reverse()
	lf.reverse()
	var line := top + rt + bot + lf
	line.append(line[0])
	return [pts, idx, line]


func _off(line: int, d: float, a: float, ins: float) -> float:
	return ins + a * (_n(line, d / (rough * 14.0)) * 1.5 + _n(line + 10, d / (rough * 1.1)) * 0.5)


func _torn(ci: RID, r: Rect2) -> void:
	var w := r.size.x
	var h := r.size.y
	var outer := _mesh([TORN, w, h, 0, rough], _torn_mesh.bind(w, h, 0.0))
	if shadow.a > 0.0:
		_put(ci, outer, r.position + Vector2(1.0, 2.0) * maxf(1.0, rough / 4.0), shadow)
	# 찢긴 자리의 속살(밝은 테)이 먼저, 그 위에 종이
	if edge.a > 0.0:
		_put(ci, outer, r.position, edge)
		_put(ci, _mesh([TORN, w, h, 1, rough], _torn_mesh.bind(w, h, rough * 0.35)), r.position, color, false)
	else:
		_put(ci, outer, r.position, color)


func _brush_mesh(w: float, h: float) -> Array:
	var cap := minf(h * cap_k, w * 0.25)
	var a := minf(rough, h * 0.14)
	var n := clampi(int(w / maxf(6.0, rough * 1.6)), 16, 160)
	var top := PackedVector2Array()
	var bot := PackedVector2Array()
	for i in n + 1:
		var x := w * float(i) / n
		var k := 1.0
		if x < cap:
			k = sqrt(maxf(0.0, 1.0 - pow(1.0 - x / cap, 2.0)))
		elif x > w - cap:
			k = pow(maxf(0.0, (w - x) / cap), 0.7)
		# 손이 지나간 완만한 휨
		var bend := (_n(5, x / (h * 2.6)) - 0.5) * a * 1.4
		var hh := h * 0.5 * (0.12 + 0.88 * k)
		top.append(Vector2(x, h * 0.5 - hh + a * k * _n(6, x / (h * 0.7)) + bend))
		bot.append(Vector2(x, h * 0.5 + hh - a * k * _n(7, x / (h * 0.55)) + bend))
	var idx := PackedInt32Array()
	_strip(idx, 0, n + 1, n + 1)
	var pts := top + bot
	# 마른 붓털: 오른쪽 끝에서 길게, 왼쪽 끝에서 짧게. 끝이 뾰족한 세모로 함께 엮어 한 번에 그림
	for i in (7 if hair > 0.0 else 0):
		var y := h * (0.2 + 0.6 * float(i) / 6.0)
		var l := h * (0.12 + 0.4 * _h(8, i)) * hair
		var th := maxf(1.5, h * 0.05 * (0.5 + _h(9, i)))
		var x1 := w - cap * (0.35 + 0.35 * absf(float(i) / 3.0 - 1.0))
		var at := pts.size()
		pts.append_array([Vector2(x1, y - th), Vector2(w + l * 0.5, y - a * 0.4), Vector2(x1, y + th)])
		idx.append_array([at, at + 1, at + 2])
		if i % 2 == 0:
			pts.append_array([Vector2(cap * 0.5, y - th), Vector2(-l * 0.2, y + a * 0.3), Vector2(cap * 0.5, y + th)])
			idx.append_array([at + 3, at + 4, at + 5])
	bot.reverse()
	var line := top + bot
	line.append(line[0])
	return [pts, idx, line]


## 붓 자국: 가운데가 도톰하고 두 끝이 둥글게 마르며, 끝에 붓털 자국 몇 가닥
func _brush(ci: RID, r: Rect2) -> void:
	var w := r.size.x
	var h := r.size.y
	_put(ci, _mesh([BRUSH, w, h, cap_k, rough, hair], _brush_mesh.bind(w, h)), r.position, color)


func _disc_at(r: Rect2) -> Array:
	var d := disc if disc > 0.0 else minf(r.size.x, r.size.y)
	var cx := r.get_center().x
	if side < 0:
		cx = r.position.x + d * 0.5
	elif side > 0:
		cx = r.end.x - d * 0.5
	return [Vector2(cx, r.get_center().y), d * 0.5]


func _round_pts(c: Vector2, rad: float, wob: float, line: int) -> PackedVector2Array:
	var pts := PackedVector2Array()
	var n := 40
	for i in n:
		var t := TAU * i / n
		# 한 바퀴를 돌아 이어지는 잡음: 낮은 물결 둘
		var k := sin(t * 2.0 + _h(line, 1) * TAU) * 0.6 + sin(t * 3.0 + _h(line, 2) * TAU) * 0.4
		pts.append(c + Vector2(cos(t), sin(t)) * (rad + k * wob))
	return pts


func _disc(ci: RID, r: Rect2) -> void:
	var at := _disc_at(r)
	var rad: float = at[1] - 2.0
	if side != 0:
		var x: float = at[0].x - float(side) * (at[1] + rough * 1.4 + text_size.x * 0.5)
		_wash(ci, Vector2(x, r.get_center().y))
	var pts := _round_pts(at[0], rad, rad * 0.035, 11)
	var acc := [PackedVector2Array(), PackedColorArray(), PackedInt32Array()]
	if shadow.a > 0.0:
		var c2: Vector2 = at[0] + Vector2(1.0, 2.0) * maxf(1.0, rough / 4.0)
		_fan(_round_pts(c2, rad - 1.0, rad * 0.035, 11), _round_pts(c2, rad + 2.0, rad * 0.035, 11), c2, shadow, acc)
	_fan(pts, _round_pts(at[0], rad + 1.2, rad * 0.035, 11), at[0], color, acc)
	_flush(ci, acc)
	if edge.a > 0.0:
		_loop(ci, at[0], rad * 0.99, edge, maxf(1.5, rough * 0.5))


## 가운데 c 의 부채꼴 하나와 바깥으로 풀리는 고리. 한 번에 그림. pts 는 둘레, out 은 풀린 끝의 둘레
static func _fan(pts: PackedVector2Array, out: PackedVector2Array, c: Vector2, col: Color, acc: Array) -> void:
	var at: int = acc[0].size()
	var n := pts.size()
	acc[0].append(c)
	acc[1].append(col)
	for i in n:
		acc[0].append(pts[i])
		acc[1].append(col)
	for i in n:
		acc[0].append(out[i])
		acc[1].append(Color(col, 0.0))
	for i in n:
		var j := (i + 1) % n
		acc[2].append_array([at, at + 1 + i, at + 1 + j])
		acc[2].append_array([at + 1 + i, at + 1 + n + i, at + 1 + n + j, at + 1 + i, at + 1 + n + j, at + 1 + j])


static func _flush(ci: RID, acc: Array) -> void:
	RenderingServer.canvas_item_add_triangle_array(ci, acc[2], acc[0], acc[1])


## 연필 획 여럿을 한 번에 그림. 획은 [시작, 끝, 굵기, 빛깔]
static func strokes(ci: RID, list: Array) -> void:
	var acc := [PackedVector2Array(), PackedColorArray(), PackedInt32Array()]
	for q in list:
		var p0: Vector2 = q[0]
		var p1: Vector2 = q[1]
		var rad := float(q[2]) * 0.5
		var base := (p1 - p0).angle() + PI * 0.5
		var a := PackedVector2Array()
		var b := PackedVector2Array()
		for i in 12:
			# 앞 여섯 점은 시작 쪽 반원, 뒤 여섯 점은 끝 쪽 반원
			var t := base + PI * float(i if i < 6 else i - 1) / 5.0
			var c := p0 if i < 6 else p1
			a.append(c + Vector2.from_angle(t) * maxf(0.5, rad - 0.5))
			b.append(c + Vector2.from_angle(t) * (rad + 0.7))
		_fan(a, b, (p0 + p1) * 0.5, q[3], acc)
	_flush(ci, acc)


## 글 뒤의 번짐: 글 자리는 고르게 옅고 바깥으로 풀려 가장자리가 안 보임
func _wash(ci: RID, c: Vector2) -> void:
	if text_size.x <= 0.0:
		return
	var half := text_size * 0.5
	var a := PackedVector2Array()
	var b := PackedVector2Array()
	for k in 36:
		var t := TAU * k / 36.0
		# 네모와 동그라미의 사이(초타원)
		var v := Vector2(signf(cos(t)) * pow(absf(cos(t)), 0.6), signf(sin(t)) * pow(absf(sin(t)), 0.75))
		a.append(c + v * half)
		b.append(c + v * (half + Vector2(rough * 3.0, rough * 1.8)))
	var acc := [PackedVector2Array(), PackedColorArray(), PackedInt32Array()]
	_fan(a, b, c, Color(NotebookTheme.C.paper_hi, 0.6), acc)
	_flush(ci, acc)


func _ring(ci: RID, r: Rect2) -> void:
	var at := _disc_at(r)
	if color.a > 0.0:
		_fill(ci, _round_pts(at[0], at[1] - 3.0, at[1] * 0.05, 12), color)
	_loop(ci, at[0], at[1] - 3.0, edge, maxf(2.0, rough * 0.5))


## 연필로 한 바퀴 넘게 두른 줄(끝이 시작과 어긋나 겹침)
func _loop(ci: RID, c: Vector2, rad: float, col: Color, w: float) -> void:
	var pts := PackedVector2Array()
	var n := 46
	for i in n + 1:
		var u := float(i) / n
		var t := -2.2 + u * (TAU + 0.55)
		var k := 1.0 + 0.04 * sin(t * 2.0 + float(seed_n)) - 0.07 * u + 0.03
		pts.append(c + Vector2(cos(t), sin(t)) * rad * k)
	RenderingServer.canvas_item_add_polyline(ci, pts, PackedColorArray([col]), w, true)


func _halo(ci: RID, r: Rect2) -> void:
	if tex == null:
		return
	var s := Vector2(tex_size, tex_size)
	var p := r.get_center() - s * 0.5
	for ring in [[rough * 0.95, 0.30], [rough * 0.5, 0.75]]:
		for i in 10:
			var d: Vector2 = Vector2.from_angle(TAU * i / 10.0) * float(ring[0])
			RenderingServer.canvas_item_add_texture_rect(ci, Rect2(p + d, s), tex.get_rid(), false, Color(color, color.a * float(ring[1])))


# ---- 만드는 곳 ----

static func _new(m: Dictionary, kind: int, c: Color, s: int) -> UiShape:
	var sb := UiShape.new()
	sb.shape = kind
	sb.color = c
	sb.seed_n = s
	sb.rough = 6.5 if m.get("kind") == UiLayout.PHONE else 4.0
	var p := float(m.gap)
	sb.content_margin_left = p * 1.6
	sb.content_margin_right = p * 1.6
	sb.content_margin_top = p
	sb.content_margin_bottom = p
	return sb


## 찢은 종이(판, 알림, 안내)
static func torn(m: Dictionary, bg: Color, s: int = 1, alpha: float = 0.95) -> UiShape:
	var sb := _new(m, TORN, Color(bg, bg.a * alpha), s)
	sb.edge = Color(NotebookTheme.C.paper_hi, 0.8)
	sb.shadow = Color(NotebookTheme.C.shadow, 0.22)
	return sb


## 붓 자국
static func brush(m: Dictionary, bg: Color, s: int = 1) -> UiShape:
	return _new(m, BRUSH, bg, s)


## 둥근 기호 단추. d 는 동그라미의 지름, where 는 기호가 있는 쪽. 글은 동그라미 밖
static func round_btn(m: Dictionary, bg: Color, d: float, where: int, ring: Color = Color(0, 0, 0, 0), s: int = 1) -> UiShape:
	var sb := _new(m, DISC, bg, s)
	sb.disc = d
	sb.side = where
	sb.edge = ring
	sb.shadow = Color(NotebookTheme.C.shadow, 0.3)
	var pad := (d - float(m.icon)) * 0.5
	sb.content_margin_left = pad if where <= 0 else float(m.gap) * 0.7
	sb.content_margin_right = pad if where >= 0 else float(m.gap) * 0.7
	return sb


## 연필 동그라미
static func pencil(m: Dictionary, col: Color, wash: Color = Color(0, 0, 0, 0), s: int = 1) -> UiShape:
	var sb := _new(m, RING, wash, s)
	sb.edge = col
	return sb


## 바탕 없는 기호의 종이빛 번짐
static func halo(m: Dictionary, t: Texture2D, size: float) -> UiShape:
	var sb := _new(m, HALO, NotebookTheme.C.paper_hi, 1)
	sb.tex = t
	sb.tex_size = size
	return sb


const STATES := ["normal", "hover", "pressed", "hover_pressed", "disabled"]


## 바탕 없이 장면 위에 바로 놓는 글: 먹빛 글자에 종이빛 번짐(눈 위와 마른 풀 위에서 모두 읽히게)
static func bare_text(c: Control, m: Dictionary) -> void:
	# 본문 글꼴은 획이 가늘어 장면에 묻힘. 제목 글꼴(굵은 바탕)로
	c.add_theme_font_override("font", NotebookTheme.font("title"))
	c.add_theme_color_override("font_outline_color", NotebookTheme.C.paper_hi)
	c.add_theme_constant_override("outline_size", int(float(m.body) * 0.34))


## 바탕 없는 글이 차지하는 크기(제목 글꼴, 본문 크기)
static func text_box(text: String, m: Dictionary) -> Vector2:
	if text.strip_edges() == "":
		return Vector2.ZERO
	return Vector2(NotebookTheme.font("title").get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, int(m.body)).x, float(m.body))


## 둥근 기호 단추로 꾸밈(글은 곁에)
static func style_round(b: Button, m: Dictionary, d: float, where: int, on: bool = false, s: int = 1) -> void:
	var C := NotebookTheme.C
	for st in STATES:
		var bg: Color = C.paper if st == "normal" else C.paper_hi
		if on or st.contains("pressed"):
			bg = C.tape.lerp(C.paper_hi, 0.25)
		bg.a = 0.96
		var sb := round_btn(m, bg, d, where, C.ink if on else Color(0, 0, 0, 0), s)
		sb.text_size = text_box(b.text, m)
		b.add_theme_stylebox_override(st, sb)
	b.add_theme_constant_override("h_separation", int((d - float(m.icon)) * 0.5 + float(m.gap) * 0.8))
	bare_text(b, m)


## 바탕 없는 기호 단추로 꾸밈
static func style_halo(b: Button, m: Dictionary) -> void:
	for st in STATES:
		var sb := halo(m, b.icon, float(m.icon))
		if st == "hover" or st.contains("pressed"):
			sb = round_btn(m, Color(NotebookTheme.C.paper_hi, 0.9), 0.0, 0)
		b.add_theme_stylebox_override(st, sb)


## 바탕 없는 글 단추로 꾸밈
static func style_text(b: Button, m: Dictionary) -> void:
	for st in STATES:
		var sb := _new(m, WASH, NotebookTheme.C.paper_hi, 1)
		sb.text_size = text_box(b.text, m)
		sb.content_margin_top = 0.0
		sb.content_margin_bottom = 0.0
		sb.content_margin_left = float(m.gap)
		sb.content_margin_right = float(m.gap)
		b.add_theme_stylebox_override(st, sb)
	bare_text(b, m)
