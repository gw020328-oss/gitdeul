class_name UiLook
extends UiSheet
## 주인공 꾸미기(GD-67, 1.1). 모자, 옷, 가방 세 칸마다 빛깔 견본 일곱 개에서 하나를 고름. 자유 색상환은 두지 않음(그림 방향의 빛깔을 지키려고).
## 창은 고른 값을 밖으로 내보내기만 함. 받는 쪽(걷는 화면의 set_look)이 모형에 입히고 저장함.
## 약속(godot/modes/walk/README.md "주인공 꾸미기"):
##   열 때 open_with(look), 바꿀 때 신호 picked(look)(견본을 누를 때마다 바뀐 값 전체), 닫을 때 UiSheet.closed.
##   값은 {"hat": "#RRGGBB", "coat": "#RRGGBB", "bag": "#RRGGBB"}. 빈 값이나 빠진 열쇠는 첫 값(Store.LOOK_FIRST)
## 여는 곳: 설정 창의 "이름" 칸 아래 "주인공 꾸미기" 단추(ui/dialogs/settings/settings.gd)
## 네모 칸과 꽉 찬 네모 단추 없이, 왼쪽에 수첩 스케치 미리보기를 크게 두고 오른쪽에 물감 자국·붓 자국·가죽 견본을 놓음.

## 바꾼 값 전체(세 열쇠). 견본을 누를 때마다
signal picked(look: Dictionary)

## 조각 이름과 칸 제목. 이름은 민영의 모형 조각 이름(WalkAvatar.PARTS)과 같음
const PARTS := [["hat", "모자"], ["coat", "옷"], ["bag", "가방"]]
## 칸마다 견본. 첫째는 지금 임시 모형의 빛깔(Store.LOOK_FIRST), 나머지는 game/demo/tools/blender/palette.py(docs/그림_방향.md와 같은 표)에서 고름.
## 뒤의 이름은 표의 구역과 열쇠
const SWATCHES := {
	"hat": [
		"#DBCCA8",  # 첫 값
		"#EEDDBD",  # FIELD plume
		"#D7B36D",  # FIELD straw
		"#B4553F",  # FIELD accent
		"#9C8BC4",  # COAST aster
		"#6F7A8C",  # STREAM roof
		"#4D6E5B",  # FIELD pine
	],
	"coat": [
		"#6B8566",  # 첫 값
		"#557F45",  # STREAM leaf_dark
		"#4D6E5B",  # FIELD pine
		"#6E8FA8",  # STREAM glass
		"#6B6F82",  # COAST roof
		"#9C5A45",  # STREAM roof2
		"#C9663F",  # COAST accent
	],
	"bag": [
		"#8C5C3D",  # 첫 값
		"#9C7759",  # FIELD wood
		"#A8754F",  # STREAM board
		"#784229",  # STREAM jar
		"#6C5548",  # FIELD bark
		"#5F7A7E",  # COAST net
		"#49474C",  # FIELD iron_dark
	],
}

## 지금 고른 값(늘 세 열쇠)
var look: Dictionary = Store.LOOK_FIRST.duplicate()


func title() -> String:
	return "주인공 꾸미기"


## 지금 값을 받아 엶. 빈 값이면 첫 값. 받은 값이 견본에 없는 빛깔이어도 그대로 지니고(표시만 없음) 바꾸지 않음
func open_with(v: Dictionary) -> void:
	look = Store.fill_look(v)
	# 폰과 PC 모두 내용에 맞춘 작은 창으로(절반이 비지 않게). 20:9 폰(2400)은 더 아담하게, 16:9 폰(1920)은 일곱 견본이 한 줄에 들게
	compact = true
	var vp := get_viewport_rect().size
	compact_w = (0.50 if vp.x >= 2100.0 else 0.60) if (ui != null and ui.is_phone()) else 0.44
	open()


## 조각 하나의 빛깔을 바꾸고 바뀐 값 전체를 내보냄
func pick(part: String, hex: String) -> void:
	if not look.has(part):
		return
	look[part] = Store.fill_look({part: hex})[part]
	picked.emit(look.duplicate())
	rebuild()


func _fill(b: VBoxContainer) -> void:
	var phone := ui != null and ui.is_phone()
	var gap := float(m.gap)
	var top := UiKit.hbox(gap * (1.8 if phone else 2.2))
	top.name = "LookRow"
	b.add_child(top)

	# 왼쪽: 수첩 종이 위에 직접 그린 지킴이 스케치 미리보기(네모 테두리 없음)
	var pv := Preview.new()
	pv.name = "Preview"
	pv.look = look
	var pw := float(m.btn) * (3.85 if phone else 4.8)
	var ph := float(m.btn) * (4.55 if phone else 5.6)
	pv.custom_minimum_size = Vector2(pw, ph)
	pv.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	top.add_child(pv)

	# 수첩 가운데 접힌 선
	top.add_child(FoldLine.new(10.0 if phone else 8.0))

	# 오른쪽: 물감 자국(모자) / 붓 자국(옷) / 둥근 가죽 택(가방)
	var v := UiKit.vbox(gap * (0.85 if phone else 1.0))
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	top.add_child(v)
	for pi in PARTS.size():
		if pi > 0:
			v.add_child(RuleLine.new(4.0))
		var p: Array = PARTS[pi]
		var part: String = p[0]
		var hd := UiKit.label(str(p[1]), "Title", NotebookTheme.C.ink_2)
		hd.add_theme_font_size_override("font_size", int(m.body))
		v.add_child(hd)
		var row := HFlowContainer.new()
		row.name = "Row_" + part
		row.add_theme_constant_override("h_separation", int(gap * 0.6))
		row.add_theme_constant_override("v_separation", int(gap * 0.55))
		v.add_child(row)
		var list: Array = SWATCHES[part]
		for si in list.size():
			row.add_child(_swatch(part, str(list[si]), si))


## 견본 단추 하나. 둥근 네모 상자를 벗기고 물감 자국·붓 자국·둥근 가죽 견본으로 그림. 누르는 영역은 m.btn 정사각을 지킴
func _swatch(part: String, hex: String, idx: int) -> Button:
	var on := str(look.get(part, "")).to_upper() == hex.to_upper()
	var b := UiKit.button("", "", m, "Flat")
	b.name = "Swatch_" + part + "_" + hex.trim_prefix("#")
	b.custom_minimum_size = Vector2(float(m.btn), float(m.btn))
	b.tooltip_text = hex
	b.toggle_mode = false
	b.set_meta("on", on)
	var empty := StyleBoxEmpty.new()
	for st in ["normal", "hover", "pressed", "disabled", "focus", "hover_pressed"]:
		b.add_theme_stylebox_override(st, empty)
	var mk := SwatchMark.new()
	mk.part = part
	mk.col = Color.html(hex)
	mk.on = on
	mk.idx = idx
	mk.set_anchors_preset(Control.PRESET_FULL_RECT)
	mk.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(mk)
	b.mouse_entered.connect(func():
		mk.hovered = true
		mk.queue_redraw())
	b.mouse_exited.connect(func():
		mk.hovered = false
		mk.queue_redraw())
	b.pressed.connect(func(): pick(part, hex))
	return b


## 꽉 찬 초록 네모 대신 수채화 붓 자국 + 초록 잉크 이중 밑줄 단추
func buttons() -> Array:
	var b := UiKit.button("다 했어요", "", m, "Flat")
	b.name = "Done"
	b.custom_minimum_size.x = maxf(float(m.btn) * 2.6, b.custom_minimum_size.x)
	var empty := StyleBoxEmpty.new()
	empty.content_margin_left = float(m.gap) * 1.2
	empty.content_margin_right = float(m.gap) * 1.2
	empty.content_margin_top = float(m.gap) * 0.35
	empty.content_margin_bottom = float(m.gap) * 0.35
	for st in ["normal", "hover", "pressed", "disabled", "focus", "hover_pressed"]:
		b.add_theme_stylebox_override(st, empty)
	for k in ["font_color", "font_hover_color", "font_pressed_color", "font_hover_pressed_color", "font_focus_color"]:
		b.add_theme_color_override(k, NotebookTheme.C.accent_edge)
	b.add_theme_font_override("font", NotebookTheme.font("title"))
	var bg := BrushDoneBg.new()
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.show_behind_parent = true
	b.add_child(bg)
	b.mouse_entered.connect(func():
		bg.hovered = true
		bg.queue_redraw())
	b.mouse_exited.connect(func():
		bg.hovered = false
		bg.queue_redraw())
	b.pressed.connect(close)
	return [b]


## 강조 단추 뒤의 초록 붓 자국 + 이중 잉크 밑줄
class BrushDoneBg:
	extends Control
	var hovered := false

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var w := size.x
		var h := size.y
		var C := NotebookTheme.C
		var pad_y := h * 0.12
		var pad_x := w * 0.04
		var pts := PackedVector2Array([
			Vector2(pad_x + 4.0, pad_y + 2.0),
			Vector2(w * 0.34, pad_y - 1.0),
			Vector2(w * 0.72, pad_y + 1.0),
			Vector2(w - pad_x, pad_y + 3.0),
			Vector2(w - pad_x - 3.0, h * 0.52),
			Vector2(w - pad_x - 6.0, h - pad_y - 1.0),
			Vector2(w * 0.64, h - pad_y + 1.0),
			Vector2(w * 0.28, h - pad_y - 1.5),
			Vector2(pad_x, h - pad_y - 3.0),
			Vector2(pad_x + 2.0, h * 0.48),
		])
		draw_colored_polygon(pts, Color(C.lv_high_bg, 0.92 if hovered else 0.78))
		var y := h - maxf(6.0, h * 0.14)
		draw_line(Vector2(w * 0.08, y), Vector2(w * 0.92, y - 1.2), C.accent, maxf(2.4, h * 0.042), true)
		draw_line(Vector2(w * 0.16, y + 3.4), Vector2(w * 0.86, y + 2.4), Color(C.accent, 0.5), maxf(1.2, h * 0.02), true)


## 수첩 접힘 세로선
class FoldLine:
	extends Control

	func _init(w: float = 8.0) -> void:
		custom_minimum_size = Vector2(w, 0.0)
		size_flags_vertical = Control.SIZE_EXPAND_FILL
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var x := size.x * 0.5
		draw_line(Vector2(x, 6.0), Vector2(x, size.y - 6.0), Color(NotebookTheme.C.line, 0.78), 1.3, true)
		draw_line(Vector2(x + 2.0, 10.0), Vector2(x + 2.0, size.y - 10.0), Color(NotebookTheme.C.paper_hi, 0.55), 1.0, true)


## 줄 사이의 옅은 연필 가로줄
class RuleLine:
	extends Control

	func _init(h: float = 4.0) -> void:
		custom_minimum_size = Vector2(0.0, h)
		size_flags_horizontal = Control.SIZE_EXPAND_FILL
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		draw_line(Vector2(0.0, size.y * 0.5), Vector2(size.x, size.y * 0.5), Color(NotebookTheme.C.line, 0.45), 1.0, true)


## 물감 자국(모자), 수채화 붓 자국(옷), 둥근 가죽 물방울(가방). 네모 없이 고르는 맛 + 손그림 잉크 동그라미
class SwatchMark:
	extends Control
	var part := "hat"
	var col := Color.WHITE
	var on := false
	var hovered := false
	var idx := 0

	func _draw() -> void:
		var c := size * 0.5
		var s := minf(size.x, size.y)
		var r := s * (0.37 if (on or hovered) else 0.34)
		var seed_a := float(idx) * 1.73 + (0.4 if part == "coat" else (1.1 if part == "bag" else 0.0))

		if part == "hat":
			# 수채화 물감 자국: 유기적 붓방울 + 바깥 옅은 번짐
			var halo := _blob(c, r * 1.10, seed_a + 0.5, 0.09)
			draw_colored_polygon(halo, Color(col, 0.24))
			var body := _blob(c, r, seed_a, 0.08)
			draw_colored_polygon(body, col)
			var hi := _blob(c + Vector2(-r * 0.22, -r * 0.22), r * 0.42, seed_a + 1.2, 0.07)
			draw_colored_polygon(hi, Color(NotebookTheme.C.paper_hi, 0.18))
			_stroke_closed(body, Color(NotebookTheme.C.ink, 0.24), maxf(1.1, s * 0.016))
		elif part == "coat":
			# 비스듬히 슥 그은 수채화 붓 자국(네모 대신 양끝이 부드러운 브러시 스트로크 + 바느질 결)
			var ang := -0.26 + sin(seed_a * 2.1) * 0.08
			var halo := _brush_stroke(c, r * 1.18, r * 0.80, ang, seed_a + 0.7)
			draw_colored_polygon(halo, Color(col, 0.22))
			var pts := _brush_stroke(c, r * 1.10, r * 0.72, ang, seed_a)
			draw_colored_polygon(pts, col)
			# 붓결 밝은 획 2줄
			for k: float in [-0.26, 0.24]:
				var p1 := c + Vector2(-r * 0.68, r * k).rotated(ang)
				var p2 := c + Vector2(r * 0.68, r * k).rotated(ang)
				draw_line(p1, p2, Color(NotebookTheme.C.paper_hi, 0.22), maxf(1.2, s * 0.018), true)
			_stroke_closed(pts, Color(NotebookTheme.C.ink, 0.24), maxf(1.1, s * 0.016))
		else:
			# 둥글고 유기적인 가죽 물방울/택 + 위쪽 작은 구멍
			var ang := sin(seed_a * 1.9) * 0.08
			var pts := _pebble_tag(c, r * 0.88, r * 0.98, ang)
			draw_colored_polygon(pts, col)
			_stroke_closed(pts, Color(NotebookTheme.C.ink, 0.30), maxf(1.2, s * 0.018))
			var hole := c + Vector2(0.0, -r * 0.50).rotated(ang)
			draw_circle(hole, maxf(2.0, s * 0.044), NotebookTheme.C.paper)
			draw_arc(hole, maxf(2.0, s * 0.044), 0.0, TAU, 16, Color(NotebookTheme.C.ink, 0.38), 1.2, true)

		# 호버: 옅은 연필 고리
		if hovered and not on:
			draw_arc(c, s * 0.44, 0.0, TAU, 32, Color(NotebookTheme.C.ink_2, 0.4), maxf(1.4, s * 0.022), true)

		# 고른 견본: 손으로 동그라미 친 잉크 선(끝이 살짝 겹쳐 넘어감)
		if on:
			var ring_pts := PackedVector2Array()
			var rr := s * 0.45
			var steps := 36
			for i in range(steps + 7):
				var t := float(i) / float(steps) * TAU - 0.55
				var wob := 1.0 + 0.032 * sin(t * 2.0 + seed_a) + 0.018 * cos(t * 3.0)
				ring_pts.append(c + Vector2(cos(t), sin(t)) * (rr * wob))
			draw_polyline(ring_pts, NotebookTheme.C.ink, maxf(2.6, s * 0.042), true)

	func _blob(c: Vector2, r: float, sd: float, amp: float) -> PackedVector2Array:
		var pts := PackedVector2Array()
		var n := 20
		for i in n:
			var a := TAU * float(i) / float(n)
			var k := 1.0 + amp * sin(a * 3.0 + sd) + (amp * 0.6) * cos(a * 5.0 - sd * 1.4)
			pts.append(c + Vector2(cos(a) * r * k * 1.04, sin(a) * r * k * 0.96))
		return pts

	func _brush_stroke(c: Vector2, rx: float, ry: float, ang: float, sd: float) -> PackedVector2Array:
		var pts := PackedVector2Array()
		var n := 22
		for i in n:
			var a := TAU * float(i) / float(n)
			var wob := 1.0 + 0.07 * sin(a * 3.0 + sd) + 0.04 * cos(a * 5.0 - sd)
			var local := Vector2(cos(a) * rx * wob, sin(a) * ry * (1.0 - 0.14 * absf(cos(a))) * wob)
			pts.append(c + local.rotated(ang))
		return pts

	func _pebble_tag(c: Vector2, rx: float, ry: float, ang: float) -> PackedVector2Array:
		var pts := PackedVector2Array()
		var n := 20
		for i in n:
			var a := TAU * float(i) / float(n)
			# 위쪽은 좁고 아래쪽은 넉넉한 둥근 가죽 물방울 모양
			var taper := 0.84 + 0.22 * (sin(a) * 0.5 + 0.5)
			var local := Vector2(cos(a) * rx * taper, sin(a) * ry)
			pts.append(c + local.rotated(ang))
		return pts

	func _stroke_closed(pts: PackedVector2Array, col_s: Color, lw: float) -> void:
		var p2 := pts.duplicate()
		p2.append(pts[0])
		draw_polyline(p2, col_s, lw, true)


## 수첩 종이 위에 직접 그린 지킴이 스케치 미리보기(네모 테두리·그림자 없이 옅은 수채화 번짐 바탕만)
class Preview:
	extends Control
	var look: Dictionary = {}

	func _draw() -> void:
		var w := size.x
		var h := size.y
		var C := NotebookTheme.C
		var ink := Color(C.ink, 0.78)
		var lw := maxf(1.6, minf(w, h) * 0.011)

		var hat_col := Color.html(str(look.get("hat", Store.LOOK_FIRST.hat)))
		var coat_col := Color.html(str(look.get("coat", Store.LOOK_FIRST.coat)))
		var bag_col := Color.html(str(look.get("bag", Store.LOOK_FIRST.bag)))

		# 네모 종이 틀 대신 지킴이 뒤로 부드럽게 번진 유기적 수채화 얼룩 + 위쪽 테이프 한 조각
		var cx := w * 0.49
		var wash := _wash_blob(Vector2(cx, h * 0.53), w * 0.40, h * 0.37)
		draw_colored_polygon(wash, Color(C.paper_2, 0.55))
		var wash2 := _wash_blob(Vector2(cx + w * 0.03, h * 0.48), w * 0.32, h * 0.30)
		draw_colored_polygon(wash2, Color(C.paper_hi, 0.55))

		# 위쪽 가운데 비스듬히 붙인 마스킹 테이프 한 조각
		var tape_c := Vector2(w * 0.5, h * 0.105)
		var tape := _rot_rect(tape_c, w * 0.16, h * 0.034, 0.05)
		draw_colored_polygon(tape, C.tape)

		# 발밑 연필 그림자
		_fill_ellipse(Vector2(cx, h * 0.855), w * 0.22, h * 0.034, Color(C.ink_2, 0.14))

		# 두 발(탐조 장화)
		var boot: Color = (C.ink_2 as Color).darkened(0.28)
		for sx: float in [-1.0, 1.0]:
			var bx := cx + sx * w * 0.075
			var by := h * 0.825
			_fill_ellipse(Vector2(bx, by), w * 0.055, h * 0.034, boot)
			_stroke_ellipse(Vector2(bx, by), w * 0.055, h * 0.034, ink, lw * 0.85)

		# 옷(야외 탐조 코트 + 소매)
		var l_arm := PackedVector2Array([
			Vector2(cx - w * 0.14, h * 0.49),
			Vector2(cx - w * 0.25, h * 0.63),
			Vector2(cx - w * 0.19, h * 0.67),
			Vector2(cx - w * 0.12, h * 0.58),
		])
		var r_arm := PackedVector2Array([
			Vector2(cx + w * 0.14, h * 0.49),
			Vector2(cx + w * 0.25, h * 0.63),
			Vector2(cx + w * 0.19, h * 0.67),
			Vector2(cx + w * 0.12, h * 0.58),
		])
		draw_colored_polygon(l_arm, coat_col.darkened(0.06))
		_stroke_closed(l_arm, ink, lw)
		draw_colored_polygon(r_arm, coat_col.darkened(0.06))
		_stroke_closed(r_arm, ink, lw)

		var coat_pts := PackedVector2Array([
			Vector2(cx - w * 0.13, h * 0.46),
			Vector2(cx + w * 0.13, h * 0.46),
			Vector2(cx + w * 0.20, h * 0.78),
			Vector2(cx + w * 0.14, h * 0.81),
			Vector2(cx - w * 0.14, h * 0.81),
			Vector2(cx - w * 0.20, h * 0.78),
		])
		draw_colored_polygon(coat_pts, coat_col)
		var coat_hi := PackedVector2Array([
			Vector2(cx - w * 0.11, h * 0.48),
			Vector2(cx - w * 0.02, h * 0.48),
			Vector2(cx - w * 0.05, h * 0.76),
			Vector2(cx - w * 0.16, h * 0.75),
		])
		draw_colored_polygon(coat_hi, Color(C.paper_hi, 0.14))
		_stroke_closed(coat_pts, ink, lw)
		draw_line(Vector2(cx, h * 0.49), Vector2(cx, h * 0.80), Color(C.ink, 0.45), lw * 0.8, true)
		draw_line(Vector2(cx - w * 0.075, h * 0.46), Vector2(cx, h * 0.515), ink, lw * 0.8, true)
		draw_line(Vector2(cx + w * 0.075, h * 0.46), Vector2(cx, h * 0.515), ink, lw * 0.8, true)
		for by_f: float in [0.57, 0.66]:
			draw_circle(Vector2(cx - w * 0.028, h * by_f), maxf(2.0, w * 0.012), Color(C.ink, 0.5))
		draw_line(Vector2(cx - w * 0.13, h * 0.69), Vector2(cx - w * 0.05, h * 0.69), Color(C.ink, 0.4), lw * 0.75, true)

		# 가방 끈 + 탐조 가방
		var strap := PackedVector2Array([
			Vector2(cx - w * 0.11, h * 0.46),
			Vector2(cx - w * 0.07, h * 0.46),
			Vector2(cx + w * 0.16, h * 0.67),
			Vector2(cx + w * 0.12, h * 0.69),
		])
		draw_colored_polygon(strap, bag_col.darkened(0.16))
		_stroke_closed(strap, ink, lw * 0.75)

		var bc := Vector2(cx + w * 0.18, h * 0.70)
		var bw := w * 0.115
		var bh := h * 0.092
		var b_ang := -0.08
		var bag_body := _rot_rect(bc, bw, bh, b_ang)
		draw_colored_polygon(bag_body, bag_col)
		_stroke_closed(bag_body, ink, lw)
		var flap := PackedVector2Array([
			bc + Vector2(-bw, -bh).rotated(b_ang),
			bc + Vector2(bw, -bh).rotated(b_ang),
			bc + Vector2(bw * 0.96, -bh * 0.08).rotated(b_ang),
			bc + Vector2(0.0, bh * 0.12).rotated(b_ang),
			bc + Vector2(-bw * 0.96, -bh * 0.08).rotated(b_ang),
		])
		draw_colored_polygon(flap, bag_col.lightened(0.09))
		_stroke_closed(flap, ink, lw * 0.85)
		var buckle := bc + Vector2(0.0, bh * 0.05).rotated(b_ang)
		draw_circle(buckle, maxf(2.4, w * 0.017), C.coin)
		draw_arc(buckle, maxf(2.4, w * 0.017), 0.0, TAU, 16, ink, lw * 0.6, true)

		# 얼굴(따뜻한 빛깔 + 까만 두 눈 + 작은 미소)
		var fc := Vector2(cx, h * 0.37)
		var fr := w * 0.125
		draw_circle(fc, fr, C.t_dawn)
		draw_arc(fc, fr, 0.0, TAU, 36, ink, lw, true)
		var eye_r := maxf(2.2, w * 0.014)
		for sx: float in [-1.0, 1.0]:
			draw_circle(fc + Vector2(sx * fr * 0.36, fr * 0.08), eye_r, C.ink)
			_fill_ellipse(fc + Vector2(sx * fr * 0.56, fr * 0.28), fr * 0.18, fr * 0.10, Color(C.stamp, 0.18))
		draw_arc(fc + Vector2(0.0, fr * 0.28), fr * 0.20, 0.25, PI - 0.25, 10, Color(C.ink, 0.65), lw * 0.75, true)

		# 모자(챙 있는 탐조 모자)
		var brim_c := Vector2(cx, h * 0.305)
		_fill_ellipse(brim_c, w * 0.235, h * 0.048, hat_col.darkened(0.08))
		_stroke_ellipse(brim_c, w * 0.235, h * 0.048, ink, lw)
		var crown := PackedVector2Array()
		var cr_x := w * 0.155
		var cr_y := h * 0.105
		var cr_base := h * 0.30
		for i in 17:
			var a := PI + PI * float(i) / 16.0
			crown.append(Vector2(cx + cos(a) * cr_x, cr_base + sin(a) * cr_y))
		crown.append(Vector2(cx + cr_x * 0.96, cr_base + h * 0.01))
		crown.append(Vector2(cx - cr_x * 0.96, cr_base + h * 0.01))
		draw_colored_polygon(crown, hat_col)
		_fill_ellipse(Vector2(cx - cr_x * 0.28, cr_base - cr_y * 0.48), cr_x * 0.36, cr_y * 0.24, Color(C.paper_hi, 0.2))
		draw_line(Vector2(cx - cr_x * 0.92, cr_base - h * 0.008), Vector2(cx + cr_x * 0.92, cr_base - h * 0.008), Color(C.ink_2, 0.6), maxf(2.4, lw * 1.6), true)
		_stroke_closed(crown, ink, lw)

	func _wash_blob(c: Vector2, rx: float, ry: float) -> PackedVector2Array:
		var pts := PackedVector2Array()
		var n := 28
		for i in n:
			var a := TAU * float(i) / float(n)
			var k := 1.0 + 0.07 * sin(a * 3.0 + 0.6) + 0.04 * cos(a * 5.0 - 0.8)
			pts.append(c + Vector2(cos(a) * rx * k, sin(a) * ry * k))
		return pts

	func _rot_rect(c: Vector2, hw: float, hh: float, ang: float) -> PackedVector2Array:
		var pts := PackedVector2Array()
		for p in [Vector2(-hw, -hh), Vector2(hw, -hh), Vector2(hw, hh), Vector2(-hw, hh)]:
			pts.append(c + (p as Vector2).rotated(ang))
		return pts

	func _stroke_closed(pts: PackedVector2Array, col_s: Color, lw: float) -> void:
		var p2 := pts.duplicate()
		p2.append(pts[0])
		draw_polyline(p2, col_s, lw, true)

	func _fill_ellipse(c: Vector2, rx: float, ry: float, col_f: Color) -> void:
		var pts := PackedVector2Array()
		for i in 28:
			var a := TAU * float(i) / 28.0
			pts.append(c + Vector2(cos(a) * rx, sin(a) * ry))
		draw_colored_polygon(pts, col_f)

	func _stroke_ellipse(c: Vector2, rx: float, ry: float, col_s: Color, lw: float) -> void:
		var pts := PackedVector2Array()
		for i in 29:
			var a := TAU * float(i) / 28.0
			pts.append(c + Vector2(cos(a) * rx, sin(a) * ry))
		draw_polyline(pts, col_s, lw, true)
