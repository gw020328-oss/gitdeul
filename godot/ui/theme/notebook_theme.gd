class_name NotebookTheme
extends RefCounted
## 관찰 수첩(UI 방향 A)을 고도 테마로 옮긴 것. 웹 판 game/demo/css/style.css 맨 위의 :root 변수와 같은 값.
## 테마는 배치(PC, 폰)마다 글자 크기가 달라 코드로 지음: NotebookTheme.build(UiLayout.metrics())
## 다른 방향(B, C)으로 바꾸려면 아래 C의 색과 FONT_*의 자리만 바꾸면 됨(웹 판의 :root 와 같은 이름).

## 빛깔(웹 판 변수 이름의 -를 _로)
const C := {
	"page_bg": Color("e9dcc6"),
	"paper": Color("f7f1e3"), "paper_2": Color("ede3cc"), "paper_hi": Color("fffaf0"),
	"ink": Color("2c2823"), "ink_2": Color("574e41"), "line": Color("c9b994"),
	"accent": Color("3b6a4b"), "accent_ink": Color("fffdf6"), "accent_edge": Color("24462f"),
	"stamp": Color("a23f29"), "link": Color("2d4c6c"),
	# 구역 색
	"zone_field": Color("46678a"), "zone_stream": Color("2c7670"), "zone_forest": Color("477131"), "zone_coast": Color("a45a26"),
	# 가능성 단계
	"lv_low_bg": Color("e9dfca"), "lv_low": Color("574a33"), "lv_mid_bg": Color("f2e0a6"), "lv_mid": Color("5a430e"),
	"lv_high_bg": Color("cfe1c4"), "lv_high": Color("2a5032"), "lv_unk": Color("3f4a5a"),
	# 판단의 근거 도장
	"b_model": Color("2a5032"), "b_lit": Color("2d4c6c"), "b_temp": Color("57437a"), "b_game": Color("6b4f15"),
	# 하루의 때
	"t_dawn": Color("e7c9a8"), "t_day": Color("efe2b8"), "t_dusk": Color("d9a47c"), "t_night": Color("6f7a8f"),
	# 세 단계: 들름 갈색, 머묾 노랑, 깃듦 초록(3차 회의 민영: 가장 좋은 단계가 빨강이라 어색함). 땅이 익어 가는 차례
	"stg_visit": Color("7a5c3a"), "stg_stay": Color("b0820f"), "stg_settle": Color("3b6a4b"), "stg_on": Color("fffaf0"), "stg_off": Color("b3a689"),
	# 가능성 막대
	"lvm_low": Color("9c8a66"), "lvm_mid": Color("b88a1e"), "lvm_high": Color("3b6a4b"),
	# 동전
	"coin": Color("8a6a2a"),
	# 그림자와 뒤 흐림(웹 판 --shadow, --scrim)
	"shadow": Color(70 / 255.0, 50 / 255.0, 25 / 255.0, 0.18),
	"scrim": Color(44 / 255.0, 40 / 255.0, 35 / 255.0, 0.42),
	"tape": Color(214 / 255.0, 196 / 255.0, 150 / 255.0, 0.6),
}

## 근거 도장이 기운 정도(웹 판 --tilt -1.5deg), 깃듦 도장(--stg-tilt -8deg)
const TILT := -1.5
const STG_TILT := -8.0

## 글꼴의 자리(설계 6장). 파일이 들어오면 이 자리에 두면 됨(godot/tools/fonts/README.md).
## 파일이 없으면 시스템 글꼴로 넘어감(맥은 애플 명조와 애플 산돌고딕, 윈도는 바탕과 맑은 고딕)
const FONT_BODY := "res://assets/fonts/GowunDodum-Regular.ttf"
const FONT_TITLE := "res://assets/fonts/GowunBatang-Bold.ttf"
const FONT_NOTE := "res://assets/fonts/NanumPenScript-Regular.ttf"
const SYS_BODY := ["Gowun Dodum", "Apple SD Gothic Neo", "Noto Sans KR", "Noto Sans CJK KR", "Malgun Gothic", "sans-serif"]
const SYS_TITLE := ["Gowun Batang", "AppleMyungjo", "Nanum Myeongjo", "Noto Serif KR", "Noto Serif CJK KR", "Batang", "serif"]
const SYS_NOTE := ["Nanum Pen Script", "Gowun Dodum", "Apple SD Gothic Neo", "Noto Sans KR", "Malgun Gothic", "sans-serif"]

static var _fonts := {}


static func zone_color(zone_id: String) -> Color:
	return C.get("zone_" + zone_id, C.zone_field)


## 글꼴 셋: "body", "title", "note"
## 파일(assets/fonts/)이 있으면 그것. 남긴 글자(tools/fonts/chars.txt) 밖의 글자(이름 짓기 칸에 친 것 등)는
## 대체 글꼴로 넘어감: 제목과 손글씨는 본문 글꼴로, 본문은 시스템 글꼴로
static func font(which: String) -> Font:
	if _fonts.has(which):
		return _fonts[which]
	var path: String = {"body": FONT_BODY, "title": FONT_TITLE, "note": FONT_NOTE}[which]
	var f: Font = null
	if ResourceLoader.exists(path):
		f = load(path)
	if f == null:
		f = _system(which)
	else:
		var fb: Array[Font] = []
		if which != "body":
			fb.append(font("body"))
		fb.append(_system("body"))
		f.fallbacks = fb
	_fonts[which] = f
	return f


## 글꼴 파일이 쓰이는가(시험이 봄)
static func is_file_font(which: String) -> bool:
	return font(which) is FontFile


static func _system(which: String) -> SystemFont:
	var sf := SystemFont.new()
	sf.font_names = PackedStringArray({"body": SYS_BODY, "title": SYS_TITLE, "note": SYS_NOTE}[which])
	sf.font_weight = 700 if which == "title" else 400
	sf.antialiasing = TextServer.FONT_ANTIALIASING_GRAY
	return sf


## 종이 판의 비침(1이면 안 비침)과 둥근 정도(단추보다 둥긂)
const CARD_ALPHA := 0.9
## GD-46: 웹 카드처럼 둥글던 것(1.8배)을 종이처럼 거의 각지게
static func card_radius(m: Dictionary) -> int:
	return maxi(1, int(round(float(m.radius) * 0.35)))


## 종이 판(웹 판 .card). 테두리 빛(edge)에 뜻이 있는 판(도감의 이웃 빛, 이름 짓기의 깃듦 빛)이 씀.
## GD-46(AI 티 걷기): 둥글고 부드러운 그림자의 웹 카드 대신, 모서리가 거의 각진 종이에 오른쪽 아래로 붙은 얇은 그림자.
## 줄 빛(line) 테두리는 그리지 않음(종이의 가장자리로 충분). 뜻이 있는 테두리 빛은 그대로 그림.
## 찢은 종이는 UiShape.torn(테마의 Card, Sheet가 씀)
static func card(m: Dictionary, bg: Color = C.paper, edge: Color = C.line) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(bg, bg.a * CARD_ALPHA)
	sb.border_color = edge
	sb.set_border_width_all(0 if edge == C.line else int(m.border))
	sb.set_corner_radius_all(card_radius(m))
	var k := 2.0 if m.get("kind") == UiLayout.PHONE else 1.0
	sb.shadow_color = Color(C.shadow, 0.3)
	sb.shadow_size = 1
	sb.shadow_offset = Vector2(2, 2) * k
	var p := float(m.gap)
	sb.content_margin_left = p * 1.4
	sb.content_margin_right = p * 1.4
	sb.content_margin_top = p
	sb.content_margin_bottom = p
	sb.anti_aliasing = true
	return sb


static func _box(m: Dictionary, bg: Color, edge: Color, bw: int, shadow: bool = false) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = edge
	sb.set_border_width_all(bw)
	# GD-46: 네모 칸 대신 왼쪽 두 귀를 비스듬히 자른 꼬리표(corner_detail 1 이면 둥긂 대신 잘림)
	sb.corner_detail = 1
	var cut := int(float(m.btn) * 0.3)
	sb.corner_radius_top_left = cut
	sb.corner_radius_bottom_left = cut
	sb.corner_radius_top_right = maxi(1, int(m.radius * 0.3))
	sb.corner_radius_bottom_right = maxi(1, int(m.radius * 0.3))
	sb.anti_aliasing = true
	var p := float(m.gap)
	sb.content_margin_left = p
	sb.content_margin_right = p
	sb.content_margin_top = p * 0.4
	sb.content_margin_bottom = p * 0.4
	if shadow:
		sb.shadow_color = C.line
		sb.shadow_size = 0
		sb.shadow_offset = Vector2(2, 2) * (2.0 if m.kind == UiLayout.PHONE else 1.0)
	return sb


## Flat 단추의 올려놓은 꼴과 누른 꼴: _box 와 같은 상자인데 안 여백이 없음(보통 꼴과 같아 글 자리가 줄지 않음).
## 글이 상자 가장자리에 붙지 않게 상자만 좌우로 FLAT_GROW 만큼 넓혀 그림. 그리는 자리만 넓어지고 단추의 크기와 자리는 그대로
const FLAT_GROW := 0.5  # m.gap 의 몫

static func _flat_box(m: Dictionary, bg: Color, edge: Color, bw: int) -> StyleBoxFlat:
	var sb := _box(m, bg, edge, bw)
	for side in [SIDE_LEFT, SIDE_TOP, SIDE_RIGHT, SIDE_BOTTOM]:
		sb.set_content_margin(side, 0.0)
	var grow := roundf(float(m.gap) * FLAT_GROW)
	sb.expand_margin_left = grow
	sb.expand_margin_right = grow
	return sb


## 강조 단추(GD-46): 초록 먹을 묻혀 한 번 그은 붓 자국
static func _ink(m: Dictionary, bg: Color) -> UiShape:
	var sb := UiShape.brush(m, bg, 14)
	sb.cap_k = 0.4
	sb.hair = 0.3
	var p := float(m.gap)
	sb.content_margin_left = p * 2.0
	sb.content_margin_right = p * 2.2
	sb.content_margin_top = p * 0.4
	sb.content_margin_bottom = p * 0.4
	return sb


## 적는 칸(GD-46): 네모 테 없이 밑줄만
static func _line_edit(m: Dictionary, col: Color, bw: int) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(C.paper_hi, 0.5)
	sb.border_color = col
	sb.border_width_bottom = bw + 1
	sb.content_margin_left = float(m.gap)
	sb.content_margin_right = float(m.gap)
	sb.content_margin_top = float(m.gap) * 0.4
	sb.content_margin_bottom = float(m.gap) * 0.4
	return sb


static func build(m: Dictionary) -> Theme:
	var t := Theme.new()
	var body := font("body")
	t.default_font = body
	t.default_font_size = int(m.body)
	var bw := int(m.border)

	t.set_color("font_color", "Label", C.ink)

	# 단추(웹 판 .btn, .chip)
	for st in ["normal", "hover", "pressed", "disabled", "focus", "hover_pressed"]:
		var sb: StyleBox
		match st:
			"normal": sb = _box(m, C.paper_2, C.paper_2.lerp(C.line, 0.55), bw)
			"hover": sb = _box(m, C.paper_hi, C.ink_2, bw)
			"pressed", "hover_pressed": sb = _box(m, C.paper_hi, C.ink, bw + 1, true)
			"disabled": sb = _box(m, C.paper_2, C.line, bw)
			"focus": sb = StyleBoxEmpty.new()
		t.set_stylebox(st, "Button", sb)
	for k in ["font_color", "font_hover_color", "font_pressed_color", "font_hover_pressed_color", "font_focus_color"]:
		t.set_color(k, "Button", C.ink)
	t.set_color("font_disabled_color", "Button", C.ink_2.lerp(C.paper, 0.35))
	for k in ["icon_normal_color", "icon_hover_color", "icon_pressed_color", "icon_hover_pressed_color", "icon_focus_color"]:
		t.set_color(k, "Button", C.ink)
	t.set_color("icon_disabled_color", "Button", C.ink_2.lerp(C.paper, 0.45))
	t.set_constant("h_separation", "Button", int(m.gap * 0.7))
	t.set_constant("icon_max_width", "Button", int(m.icon))

	# 강조 단추(결산의 "잠자리에 들기"). GD-46: 꽉 찬 초록 네모(웹 단추) 대신 초록 붓 자국에 종이빛 글
	t.add_type("Primary")
	t.set_type_variation("Primary", "Button")
	t.set_stylebox("normal", "Primary", _ink(m, C.accent))
	t.set_stylebox("hover", "Primary", _ink(m, C.accent.lightened(0.08)))
	t.set_stylebox("pressed", "Primary", _ink(m, C.accent_edge))
	t.set_stylebox("hover_pressed", "Primary", _ink(m, C.accent_edge))
	t.set_stylebox("disabled", "Primary", _ink(m, Color(C.accent, 0.35)))
	for k in ["font_color", "font_hover_color", "font_focus_color", "font_pressed_color", "font_hover_pressed_color",
			"icon_normal_color", "icon_hover_color", "icon_focus_color", "icon_pressed_color", "icon_hover_pressed_color"]:
		t.set_color(k, "Primary", C.accent_ink)

	# 고른 칩(웹 판 .chip.sel). GD-46: 굵은 테 대신 형광펜처럼 붓으로 한 번 칠함
	t.add_type("ChipOn")
	t.set_type_variation("ChipOn", "Button")
	for st in ["normal", "hover", "pressed", "hover_pressed"]:
		var on := UiShape.brush(m, Color(C.lv_mid_bg.lerp(C.tape, 0.45), 1.0), 17)
		on.cap_k = 0.25
		on.hair = 0.0
		on.content_margin_left = float(m.gap)
		on.content_margin_right = float(m.gap)
		on.content_margin_top = float(m.gap) * 0.4
		on.content_margin_bottom = float(m.gap) * 0.4
		t.set_stylebox(st, "ChipOn", on)

	# 수첩에 적은 줄 같은 칩(GD-46, 도구 줄의 고르지 않은 칸 칩): 상자 없이 글과 견본만. 올려놓거나 누르면 종이가 살짝 밝아짐.
	# 고른 칩은 ChipOn(테이프). 칸마다 상자가 되풀이되던 것(꼬리표 알약)을 걷음
	t.add_type("Slip")
	t.set_type_variation("Slip", "Button")
	var slip := _box(m, Color(C.paper_hi, 0.0), Color(C.line, 0.0), 0)
	t.set_stylebox("normal", "Slip", slip)
	t.set_stylebox("hover", "Slip", _box(m, Color(C.paper_hi, 0.7), C.line, 0))
	t.set_stylebox("pressed", "Slip", _box(m, Color(C.tape, 0.6), C.line, 0))
	t.set_stylebox("hover_pressed", "Slip", _box(m, Color(C.tape, 0.6), C.line, 0))
	t.set_stylebox("disabled", "Slip", slip)

	# 기호만 있는 단추(위 띠). 글을 넣은 단추도 씀(구역 갈래, "까닭 보기", "40 사기", 설정의 판 번호).
	# 보통 꼴은 안 여백이 없는데 올려놓은 꼴과 누른 꼴에만 있어서, 누르는 동안 글 자리가 줄어 글이 잘렸음("까닭 보기" -> "까닭", 12월 26일).
	# 그래서 모든 꼴의 안 여백을 0으로 맞춤(_flat_box): 단추의 크기와 자리는 그대로, 글 자리도 그대로.
	# 손가락은 뗀 뒤에도 올려놓은 꼴이 남으므로(흰 네모와 잘린 글이 남았음) 그때는 올려놓은 꼴을 그리지 않음. 누르는 동안의 꼴은 그대로 보임
	t.add_type("Flat")
	t.set_type_variation("Flat", "Button")
	t.set_stylebox("normal", "Flat", StyleBoxEmpty.new())
	t.set_stylebox("hover", "Flat", StyleBoxEmpty.new() if UiLayout.touch() else _flat_box(m, C.paper_hi, C.paper_2, bw))
	t.set_stylebox("pressed", "Flat", _flat_box(m, C.paper_2, C.line, bw))
	t.set_stylebox("hover_pressed", "Flat", _flat_box(m, C.paper_2, C.line, bw))
	t.set_stylebox("disabled", "Flat", StyleBoxEmpty.new())

	# 종이 판. GD-46: 네모 카드 대신 손으로 찢은 종이(UiShape.TORN)
	t.set_stylebox("panel", "PanelContainer", UiShape.torn(m, C.paper, 3))
	t.add_type("Card")
	t.set_type_variation("Card", "PanelContainer")
	t.set_stylebox("panel", "Card", UiShape.torn(m, C.paper, 5))
	t.add_type("Sheet")
	t.set_type_variation("Sheet", "PanelContainer")
	var sheet := UiShape.torn(m, C.paper, 9, 0.98)   # 긴 글을 읽는 창은 거의 안 비침
	sheet.content_margin_left = float(m.pad)
	sheet.content_margin_right = float(m.pad)
	sheet.content_margin_top = float(m.pad) * 0.7
	sheet.content_margin_bottom = float(m.pad) * 0.7
	t.set_stylebox("panel", "Sheet", sheet)
	# 고른 줄(웹 판 .row.on)
	t.add_type("RowOn")
	t.set_type_variation("RowOn", "PanelContainer")
	# GD-46: 상자 안의 상자이던 것을 옅은 물감 번짐으로
	var ro := UiShape.torn(m, C.paper_2, 12, 0.85)
	ro.edge = Color(0, 0, 0, 0)
	ro.shadow = Color(0, 0, 0, 0)
	ro.content_margin_left = float(m.gap)
	ro.content_margin_right = float(m.gap)
	ro.content_margin_top = float(m.gap) * 0.6
	ro.content_margin_bottom = float(m.gap) * 0.6
	t.set_stylebox("panel", "RowOn", ro)
	t.add_type("Row")
	t.set_type_variation("Row", "PanelContainer")
	var rw := StyleBoxEmpty.new()
	rw.content_margin_left = float(m.gap)
	rw.content_margin_right = float(m.gap)
	rw.content_margin_top = float(m.gap) * 0.6
	rw.content_margin_bottom = float(m.gap) * 0.6
	t.set_stylebox("panel", "Row", rw)

	# 글의 갈래
	t.add_type("Title")
	t.set_type_variation("Title", "Label")
	t.set_font("font", "Title", font("title"))
	t.set_font_size("font_size", "Title", int(m.title))
	t.add_type("Small")
	t.set_type_variation("Small", "Label")
	t.set_font_size("font_size", "Small", int(m.small))
	t.set_color("font_color", "Small", C.ink_2)
	t.add_type("Note")
	t.set_type_variation("Note", "Label")
	t.set_font("font", "Note", font("note"))
	t.set_font_size("font_size", "Note", int(m.note))
	t.add_type("Big")
	t.set_type_variation("Big", "Label")
	t.set_font("font", "Big", font("title"))
	t.set_font_size("font_size", "Big", int(m.big))
	t.add_type("Key")
	t.set_type_variation("Key", "Label")
	t.set_font_size("font_size", "Key", int(m.small))
	t.set_color("font_color", "Key", C.ink_2)

	t.set_color("font_color", "RichTextLabel", C.ink)
	t.set_color("default_color", "RichTextLabel", C.ink)
	t.set_font("normal_font", "RichTextLabel", body)
	t.set_font("bold_font", "RichTextLabel", font("title"))
	t.set_font_size("normal_font_size", "RichTextLabel", int(m.body))
	t.set_font_size("bold_font_size", "RichTextLabel", int(m.body))

	# 띠 막대(스크롤)
	# 굵기는 막대 상자의 여백에서 나옴. 여백이 0이면 막대가 켜져도 폭이 0이라 안 보임(GD-15에서 찾음)
	# 막대 빛깔: line(바탕과 1.6:1)은 폰에서 안 보여 ink_2를 반쯤 비침
	var bar_w := maxi(6, int(m.gap * 0.7))
	var grab := StyleBoxFlat.new()
	grab.bg_color = Color(C.ink_2, 0.45)
	grab.set_corner_radius_all(int(bar_w / 2.0))
	var grab_on := grab.duplicate() as StyleBoxFlat
	grab_on.bg_color = Color(C.ink_2, 0.7)
	for sc in ["VScrollBar", "HScrollBar"]:
		var track := StyleBoxEmpty.new()
		if sc == "VScrollBar":
			track.content_margin_left = bar_w / 2.0
			track.content_margin_right = bar_w / 2.0
		else:
			track.content_margin_top = bar_w / 2.0
			track.content_margin_bottom = bar_w / 2.0
		t.set_stylebox("scroll", sc, track)
		t.set_stylebox("grabber", sc, grab)
		t.set_stylebox("grabber_highlight", sc, grab_on)
		t.set_stylebox("grabber_pressed", sc, grab_on)
	t.set_stylebox("panel", "ScrollContainer", StyleBoxEmpty.new())
	# 넘친 쪽 끝의 그늘(scroll_hint_mode를 켠 창). 고도 기본은 검은 그늘이라 ink_2로 옅게(GD-15)
	t.set_color("scroll_hint_vertical_color", "ScrollContainer", Color(NotebookTheme.C.ink_2, 0.6))
	t.set_color("scroll_hint_horizontal_color", "ScrollContainer", Color(NotebookTheme.C.ink_2, 0.6))
	# 막대와 글 사이(막대가 카드 테두리에 붙지 않게)
	t.set_constant("scrollbar_h_separation", "ScrollContainer", int(m.gap * 0.5))
	t.set_constant("scrollbar_v_separation", "ScrollContainer", int(m.gap * 0.5))

	# 마우스를 올리면 뜨는 풀이(PC)
	t.set_stylebox("panel", "TooltipPanel", UiShape.torn(m, C.paper_hi, 4, 1.0))
	t.set_color("font_color", "TooltipLabel", C.ink)
	t.set_font_size("font_size", "TooltipLabel", int(m.small))

	# 이름 짓기 같은 입력 칸(G11이 씀)
	t.set_stylebox("normal", "LineEdit", _line_edit(m, Color(C.ink_2, 0.5), bw))
	t.set_stylebox("focus", "LineEdit", _line_edit(m, C.ink, bw + 1))
	t.set_color("font_color", "LineEdit", C.ink)
	# 빈 칸의 안내 글(설정의 "지킴이"). 고도 기본값은 거의 안 보여서 ink_2를 옅게
	t.set_color("font_placeholder_color", "LineEdit", Color(C.ink_2, 0.6))
	return t
