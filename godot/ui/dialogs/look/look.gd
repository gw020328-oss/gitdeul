class_name UiLook
extends UiSheet
## 주인공 꾸미기(GD-67, 1.1). 모자, 옷, 가방 세 칸마다 빛깔 견본 일곱 개에서 하나를 고름. 자유 색상환은 두지 않음(그림 방향의 빛깔을 지키려고).
## 창은 고른 값을 밖으로 내보내기만 함. 받는 쪽(걷는 화면의 set_look)이 모형에 입히고 저장함.
## 약속(godot/modes/walk/README.md "주인공 꾸미기"):
##   열 때 open_with(look), 바꿀 때 신호 picked(look)(견본을 누를 때마다 바뀐 값 전체), 닫을 때 UiSheet.closed.
##   값은 {"hat": "#RRGGBB", "coat": "#RRGGBB", "bag": "#RRGGBB"}. 빈 값이나 빠진 열쇠는 첫 값(Store.LOOK_FIRST)
## 여는 곳: 설정 창의 "이름" 칸 아래 "주인공 꾸미기" 단추(ui/dialogs/settings/settings.gd)
## 모형이 오기 전이라 창 안에는 작은 그림(모자, 옷, 가방을 동그라미 셋으로)만 보임. 3D 모형은 띄우지 않음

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
	# PC는 작은 창(한 장면 뒤 내용 높이에 맞춤). 큰 창의 높이는 견본 줄의 높이가 정해지기 전에 재여 화면의 30%로 낮아져
	# 가방 칸이 굴림 아래로 숨었음. 폰은 화면을 채우는 큰 창 그대로
	compact = ui != null and not ui.is_phone()
	compact_w = 0.5
	open()


## 조각 하나의 빛깔을 바꾸고 바뀐 값 전체를 내보냄
func pick(part: String, hex: String) -> void:
	if not look.has(part):
		return
	look[part] = Store.fill_look({part: hex})[part]
	picked.emit(look.duplicate())
	rebuild()


func _fill(b: VBoxContainer) -> void:
	var top := UiKit.hbox(float(m.gap) * 2.0)
	top.name = "LookRow"
	b.add_child(top)
	# 왼쪽: 작은 그림(모자, 옷, 가방 동그라미 셋)
	var pv := Preview.new()
	pv.name = "Preview"
	pv.look = look
	var side := float(m.btn) * 2.2
	pv.custom_minimum_size = Vector2(side, side * 1.5)
	pv.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	top.add_child(pv)
	# 오른쪽: 칸 셋
	var v := UiKit.vbox(float(m.gap) * 1.0)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(v)
	for p in PARTS:
		var part: String = p[0]
		v.add_child(UiKit.label(str(p[1]), "Title"))
		var row := HFlowContainer.new()
		row.name = "Row_" + part
		row.add_theme_constant_override("h_separation", int(float(m.gap) * 0.6))
		row.add_theme_constant_override("v_separation", int(float(m.gap) * 0.6))
		v.add_child(row)
		for hex: String in SWATCHES[part]:
			row.add_child(_swatch(part, hex))


## 견본 단추 하나. 크기는 다른 단추와 같은 높이(m.btn)의 정사각. 고른 것은 ChipOn 테두리와 가운데 점
func _swatch(part: String, hex: String) -> Button:
	var on := str(look.get(part, "")).to_upper() == hex.to_upper()
	var b := UiKit.button("", "", m, "ChipOn" if on else "")
	b.name = "Swatch_" + part + "_" + hex.trim_prefix("#")
	b.custom_minimum_size = Vector2(float(m.btn), float(m.btn))
	b.tooltip_text = hex
	b.toggle_mode = false
	b.set_meta("on", on)
	var dot := Dot.new()
	dot.col = Color.html(hex)
	dot.on = on
	dot.set_anchors_preset(Control.PRESET_FULL_RECT)
	dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(dot)
	b.pressed.connect(func(): pick(part, hex))
	return b


func buttons() -> Array:
	var b := make_button("다 했어요", close, true)
	b.name = "Done"
	return [b]


## 견본의 빛깔 동그라미. 고른 것이면 가운데에 흰 점
class Dot:
	extends Control
	var col := Color.WHITE
	var on := false

	func _draw() -> void:
		var c := size * 0.5
		var r := minf(size.x, size.y) * 0.34
		draw_circle(c, r, col)
		draw_arc(c, r, 0, TAU, 32, Color(NotebookTheme.C.ink, 0.35), 1.5, true)
		if on:
			draw_circle(c, r * 0.3, Color(1, 0.99, 0.95))


## 작은 그림: 위에서부터 모자, 옷, 가방 동그라미. 모형이 오기 전의 자리
class Preview:
	extends Control
	var look: Dictionary = {}

	func _draw() -> void:
		var w := size.x
		var h := size.y
		var ink := Color(NotebookTheme.C.ink, 0.4)
		var spots := [["hat", Vector2(w * 0.5, h * 0.2), w * 0.26], ["coat", Vector2(w * 0.5, h * 0.55), w * 0.34], ["bag", Vector2(w * 0.8, h * 0.78), w * 0.17]]
		for s in spots:
			var col := Color.html(str(look.get(s[0], Store.LOOK_FIRST[s[0]])))
			draw_circle(s[1], s[2], col)
			draw_arc(s[1], s[2], 0, TAU, 40, ink, 1.5, true)
