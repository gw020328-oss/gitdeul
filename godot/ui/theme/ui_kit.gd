class_name UiKit
extends RefCounted
## 화면 조각을 만드는 작은 도움들. 기호(웹 판의 SVG 26개), 세 단계 표시, 가능성 막대, 근거 도장, 칸 견본.

const ICON_DIR := "res://ui/theme/icons/"
## 구역 기호(웹 판 ZICON)
const ZONE_ICON := {"field": "snow", "stream": "drop", "forest": "leaf", "coast": "wave"}
## 세 단계의 기호(웹 판 STI)와 빛깔 이름
const STAGE_ICON := ["", "track", "nest", "feather"]
const STAGE_COLOR := ["", "stg_visit", "stg_stay", "stg_settle"]

static var _tex := {}


static func tex(name: String) -> Texture2D:
	if not _tex.has(name):
		_tex[name] = load(ICON_DIR + name + ".svg")
	return _tex[name]


## 기호 하나. 흰 선 그림을 color 빛으로 물들임
static func icon(name: String, size: float, color: Color = NotebookTheme.C.ink) -> TextureRect:
	var r := TextureRect.new()
	r.texture = tex(name)
	r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	r.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	r.custom_minimum_size = Vector2(size, size)
	r.self_modulate = color
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return r


static func label(text: String, variation: String = "", color: Variant = null) -> Label:
	var l := Label.new()
	l.text = text
	if variation != "":
		l.theme_type_variation = variation
	if color != null:
		l.add_theme_color_override("font_color", color)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


## 줄바꿈하는 글. 한글은 글자마다 줄이 바뀔 수 있어 "'높 / 음'"처럼 낱말이 끊김. 띄어쓰기에서만 바뀌게
## 낱말 안의 글자 사이에 잇는 글자(U+2060)를 넣음(화면에는 안 보임). 낱말 하나가 줄보다 길면 그때만 낱말 안에서 끊음
static func para(text: String, variation: String = "") -> Label:
	var l := label(keep_words(text), variation)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return l


const WJ := "\u2060"


## 낱말 안에서 줄이 바뀌지 않게 함(띄어쓰기와 줄바꿈 글자 옆은 그대로)
static func keep_words(text: String) -> String:
	if text == "" or text.contains(WJ):
		return text
	var out := PackedStringArray()
	var n := text.length()
	for i in n:
		var c := text[i]
		out.append(c)
		if i + 1 < n and c != " " and c != "\n" and text[i + 1] != " " and text[i + 1] != "\n":
			out.append(WJ)
	return "".join(out)


## 잇는 글자를 뺀 글(시험과 비교할 때)
static func plain(text: String) -> String:
	return text.replace(WJ, "")


static func hbox(gap: float) -> HBoxContainer:
	var b := HBoxContainer.new()
	b.add_theme_constant_override("separation", int(gap))
	b.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return b


static func vbox(gap: float) -> VBoxContainer:
	var b := VBoxContainer.new()
	b.add_theme_constant_override("separation", int(gap))
	b.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return b


## 단추. 높이는 배치의 btn 이상. 기호가 있으면 앞에
static func button(text: String, icon_name: String, m: Dictionary, variation: String = "") -> Button:
	var b := Button.new()
	b.text = text
	if icon_name != "":
		b.icon = tex(icon_name)
		# 기호는 96화소 그림. 테마의 icon_max_width(배치의 icon)로 줄여 그림
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(float(m.btn), float(m.btn))
	if variation != "":
		b.theme_type_variation = variation
	b.mouse_filter = Control.MOUSE_FILTER_STOP
	return b


## 근거 도장(웹 판 .tag): 기운 네모. kind 는 model, literature, temp, game
## variation: 글 꼴(기본 "Small"). 도감의 폰은 ""(본문 크기)
## 굴림 칸 안에서 손가락 밀기가 막히지 않게 함(GD-46, 3차 회의: 사진첩과 AI 판단 목록이 밀리지 않던 것).
## 누름을 먹는 조각(STOP: 단추, 카드)에 손가락을 대고 밀면 굴림 칸이 움직임을 받지 못함. 넘기게(PASS) 바꾸면 굴림 칸이 밀리고,
## 고도는 밀기가 시작되면 단추의 누름을 취소함(4.7.2에서 화면 없이 확인. 민 뒤에 단추가 눌리지 않음). 짧게 누르면 단추는 그대로 눌림.
## 글 칸(LineEdit, TextEdit)과 막대(Range), 안의 굴림 칸은 그대로 둠. 굴림 칸 바깥 어딘가에 STOP인 조각(창 틀)이 있어야 누름이 땅으로 새지 않음
static func let_scroll(root: Node) -> void:
	for c in root.get_children():
		if c is Control and not (c is LineEdit or c is TextEdit or c is Range or c is ScrollContainer):
			if (c as Control).mouse_filter == Control.MOUSE_FILTER_STOP:
				(c as Control).mouse_filter = Control.MOUSE_FILTER_PASS
		let_scroll(c)


## variation: 글 꼴(기본 "Small"). 도감의 폰은 ""(본문 크기)
static func stamp(kind: String, m: Dictionary, variation: String = "Small") -> Control:
	var words: Dictionary = {}
	var g = Engine.get_main_loop().root.get_node_or_null("Game") if Engine.get_main_loop() is SceneTree else null
	if g != null and g.content != null:
		words = g.content.words.get("BASIS", {})
	var col: Color = {"model": NotebookTheme.C.b_model, "literature": NotebookTheme.C.b_lit, "temp": NotebookTheme.C.b_temp, "game": NotebookTheme.C.b_game}.get(kind, NotebookTheme.C.ink_2)
	var pc := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	# GD-46: 알약 꼬리표 대신 색연필 밑줄. 살짝 기울임(칸이 자리를 맞춰도 남는 offset_transform 으로)
	sb.bg_color = Color(1, 1, 1, 0)
	sb.border_color = col
	sb.border_width_bottom = maxi(2, int(m.border) + 1)
	sb.content_margin_left = float(m.gap) * 0.3
	sb.content_margin_right = float(m.gap) * 0.3
	sb.content_margin_top = 1
	sb.content_margin_bottom = 1
	pc.add_theme_stylebox_override("panel", sb)
	pc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var l := label(str(words.get(kind, kind)), variation, col)
	pc.add_child(l)
	pc.offset_transform_enabled = true
	pc.offset_transform_rotation = deg_to_rad(NotebookTheme.TILT * 1.6)
	pc.offset_transform_pivot_ratio = Vector2(0.5, 0.5)
	pc.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return pc


## 칸 견본(웹 판 .chip i): 육각형
class Swatch:
	extends Control
	var color := Color.GRAY

	func _init(c: Color = Color.GRAY, s: float = 18.0) -> void:
		color = c
		custom_minimum_size = Vector2(s * 0.9, s)
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var w := size.x
		var h := size.y
		var pts := PackedVector2Array([Vector2(w * 0.5, 0), Vector2(w, h * 0.25), Vector2(w, h * 0.75), Vector2(w * 0.5, h), Vector2(0, h * 0.75), Vector2(0, h * 0.25)])
		draw_colored_polygon(pts, color)


## 가능성 막대(웹 판 .lvm): 낮음 하나, 보통 둘, 높음 셋. silent 면 점선 동그라미 물음표
class Meter:
	extends Control
	var lv := 0
	var silent := false

	func _init(level: int = 0, is_silent: bool = false, s: float = 18.0) -> void:
		lv = level
		silent = is_silent
		custom_minimum_size = Vector2(s * 1.05, s)
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		size_flags_vertical = Control.SIZE_SHRINK_CENTER

	func set_level(level: int, is_silent: bool) -> void:
		lv = level
		silent = is_silent
		queue_redraw()

	func _draw() -> void:
		var C := NotebookTheme.C
		var h := size.y
		if silent:
			var r := h * 0.46
			var c := size * 0.5
			var n := 14
			for i in n:
				if i % 2 == 0:
					draw_arc(c, r, TAU * i / n, TAU * (i + 1) / n, 4, C.lv_unk, maxf(1.0, h / 14.0), true)
			var f := get_theme_default_font()
			var fs := int(h * 0.62)
			draw_string(f, Vector2(c.x - fs * 0.28, c.y + fs * 0.36), "?", HORIZONTAL_ALIGNMENT_LEFT, -1, fs, C.lv_unk)
			return
		var bw := size.x / 3.6
		var col: Color = [C.lvm_low, C.lvm_mid, C.lvm_high][clampi(lv, 0, 2)]
		var hs := [h * 0.375, h * 0.69, h]
		var list := []
		for i in 3:
			var on := i <= lv
			var x := i * (bw + bw * 0.3)
			var c2: Color = col if on else Color(C.line, 0.55)
			# GD-46: 신호 세기 같은 네모 막대 대신 연필로 비스듬히 그은 획 셋(뜻과 빛깔은 그대로)
			var p0 := Vector2(x + bw * 0.4, h - bw * 0.45)
			var p1 := Vector2(x + bw * 0.4 + hs[i] * 0.16, h - hs[i] + bw * 0.45)
			list.append([p0, p1, bw * 0.8, c2])
		UiShape.strokes(get_canvas_item(), list)


## 편안함 막대(GD-63, 웹 판 .cf): 가는 줄을 편안함만큼 채우고, 머묾이 되는 자리에 눈금을 세움. 오른쪽 끝이 깃듦.
## 숫자는 적지 않음(3차 회의: 글이 너무 많다). 채운 빛깔은 지금 단계의 빛깔
class Comfort:
	extends Control
	var value := 0.0  # 채운 만큼 0~1. 1 이 깃듦
	var mark := 0.5  # 머묾 눈금의 자리 0~1
	var st := 1

	func _init(comfort: float = 0.0, stay: float = 50.0, settle: float = 100.0, stage: int = 1, h: float = 8.0) -> void:
		var top := maxf(settle, 1.0)
		value = clampf(comfort / top, 0.0, 1.0)
		mark = clampf(stay / top, 0.0, 1.0)
		st = clampi(stage, 1, 3)
		custom_minimum_size = Vector2(0.0, h)
		size_flags_horizontal = Control.SIZE_EXPAND_FILL
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var C := NotebookTheme.C
		var w := size.x
		var h := size.y
		var bh := maxf(3.0, h * 0.6)
		var y := (h - bh) * 0.5
		# 빈 줄: line 은 폰에서 안 보여 ink_2 를 옅게(굴림 막대와 같은 까닭)
		draw_rect(Rect2(0.0, y, w, bh), Color(C.ink_2, 0.22))
		var col: Color = C[UiKit.STAGE_COLOR[st]]
		draw_rect(Rect2(0.0, y, w * value, bh), col)
		var tw := maxf(2.0, h * 0.3)
		draw_rect(Rect2(clampf(w * mark - tw * 0.5, 0.0, w - tw), 0.0, tw, h), C.ink_2)


## 세 단계 표시(웹 판 .stg): 동그라미 안의 기호. state 는 done(채움), due(점선), off(흐림)
class Stage:
	extends Control
	var i := 1
	var state := "done"

	func _init(stage_i: int = 1, st: String = "done", s: float = 24.0) -> void:
		i = stage_i
		state = st
		var k: float = [0.0, 0.75, 0.86, 1.0][clampi(stage_i, 0, 3)]
		custom_minimum_size = Vector2(s, s) * k
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		size_flags_vertical = Control.SIZE_SHRINK_CENTER
		if stage_i == 3:
			rotation_degrees = NotebookTheme.STG_TILT
			pivot_offset = custom_minimum_size * 0.5

	func _draw() -> void:
		if i <= 0:
			return
		var C := NotebookTheme.C
		var col: Color = C[UiKit.STAGE_COLOR[i]]
		if state == "off":
			col = Color(C.stg_off, 0.6)
		var c := size * 0.5
		var r := minf(size.x, size.y) * 0.5 - 1.0
		var w := maxf(1.5, r / 8.0)
		if state == "done":
			draw_circle(c, r, col)
			if i == 3:
				draw_arc(c, r + w * 1.4, 0, TAU, 32, col, w * 0.8, true)
		elif state == "due":
			var n := 16
			for k in n:
				if k % 2 == 0:
					draw_arc(c, r - w * 0.5, TAU * k / n, TAU * (k + 1) / n, 4, col, w, true)
		else:
			draw_arc(c, r - w * 0.5, 0, TAU, 32, col, w, true)
		var tx := UiKit.tex(UiKit.STAGE_ICON[i])
		var s := r * 1.32
		var ic: Color = C.stg_on if state == "done" else col
		draw_texture_rect(tx, Rect2(c - Vector2(s, s) * 0.5, Vector2(s, s)), false, ic)


## 단계 기호의 상태(웹 판 stgState): 도감에 적었으면 done, 다다랐지만 안 적었으면 due, 아직이면 off
static func stage_state(sp_id: String, i: int) -> String:
	var g = Engine.get_main_loop().root.get_node_or_null("Game")
	var rec := float(g.state.get("rec", {}).get(sp_id, 0))
	if rec >= i:
		return "done"
	if g.sim.stage(sp_id) >= i:
		return "due"
	return "off"
