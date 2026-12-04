class_name TendDevBar
extends CanvasLayer
## 개발용 작은 도구 띠. G7의 도구 칸이 서면 지움(G7은 Tend.set_tool, Tend.undo_last, Tend.stroke_info를 부르면 됨).
## 아래 가운데: 땅 고르기 단추들, 되돌리기, 돈과 "N칸 바뀜". 폰 배치면 단추가 손가락 폭(높이 96)임.

signal tool_picked(id: String)
signal undo_pressed

var _row: HBoxContainer
var _buttons: Dictionary = {}
var _undo: Button
var _info: Label
var _say: Label
var _hint: PanelContainer
var _hint_label: Label
var _phone := false


func build(tiles: Array, swatch: Callable) -> void:
	layer = 5
	_phone = Game.ui_layout() == Game.LAYOUT_PHONE or Game.input_kind == Game.INPUT_TOUCH
	var h := 96 if _phone else 52
	var fs := 30 if _phone else 20
	var box := VBoxContainer.new()
	box.name = "Box"
	box.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM, Control.PRESET_MODE_KEEP_SIZE)
	box.grow_horizontal = Control.GROW_DIRECTION_BOTH
	box.grow_vertical = Control.GROW_DIRECTION_BEGIN
	box.offset_bottom = -16
	box.alignment = BoxContainer.ALIGNMENT_END
	add_child(box)
	_say = Label.new()
	_say.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_say.add_theme_font_size_override("font_size", fs)
	_say.add_theme_color_override("font_color", Color("3b3226"))
	_say.add_theme_color_override("font_outline_color", Color(1, 0.98, 0.92, 0.9))
	_say.add_theme_constant_override("outline_size", 8)
	box.add_child(_say)
	var panel := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.98, 0.95, 0.88, 0.92)
	sb.set_corner_radius_all(18)
	sb.set_content_margin_all(10)
	panel.add_theme_stylebox_override("panel", sb)
	box.add_child(panel)
	_row = HBoxContainer.new()
	_row.add_theme_constant_override("separation", 8)
	panel.add_child(_row)
	_buttons[""] = _button("손", Color("e9dfca"), h, fs)
	for t in tiles:
		_buttons[t.id] = _button(t.name, swatch.call(t.id), h, fs)
	for id in _buttons:
		(_buttons[id] as Button).pressed.connect(func(): tool_picked.emit(id))
	_undo = _button("되돌리기", Color("d8cdb8"), h, fs)
	_undo.pressed.connect(func(): undo_pressed.emit())
	_info = Label.new()
	_info.add_theme_font_size_override("font_size", fs)
	_info.add_theme_color_override("font_color", Color("3b3226"))
	_info.custom_minimum_size = Vector2(h * 2.2, h)
	_info.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_info.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_row.add_child(_info)
	# 칸의 풀이(PC는 마우스를 올리면, 손가락은 길게 누르면)
	_hint = PanelContainer.new()
	var hs := StyleBoxFlat.new()
	hs.bg_color = Color(0.99, 0.97, 0.91, 0.96)
	hs.set_corner_radius_all(14)
	hs.set_content_margin_all(14)
	hs.border_color = Color("8c7a60")
	hs.set_border_width_all(2)
	_hint.add_theme_stylebox_override("panel", hs)
	_hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hint_label = Label.new()
	_hint_label.add_theme_font_size_override("font_size", fs)
	_hint_label.add_theme_color_override("font_color", Color("3b3226"))
	_hint_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_hint_label.custom_minimum_size = Vector2(fs * 14, 0)
	_hint.add_child(_hint_label)
	_hint.visible = false
	add_child(_hint)


func _button(text: String, col: Color, h: int, fs: int) -> Button:
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(h * 1.3, h)
	b.add_theme_font_size_override("font_size", fs)
	for st in ["normal", "hover", "pressed", "disabled"]:
		var s := StyleBoxFlat.new()
		s.bg_color = col if st != "pressed" else col.darkened(0.12)
		s.set_corner_radius_all(14)
		s.set_content_margin_all(8)
		s.border_color = Color("3b3226")
		s.set_border_width_all(0)
		b.add_theme_stylebox_override(st, s)
	var dark := col.get_luminance() < 0.45
	b.add_theme_color_override("font_color", Color("fbf6ea") if dark else Color("3b3226"))
	b.add_theme_color_override("font_hover_color", Color("fbf6ea") if dark else Color("3b3226"))
	b.add_theme_color_override("font_pressed_color", Color("fbf6ea") if dark else Color("3b3226"))
	b.add_theme_color_override("font_disabled_color", Color("3b3226"))
	_row.add_child(b)
	return b


## 든 도구를 굵은 테두리로
func show_tool(id: String) -> void:
	for k in _buttons:
		var b: Button = _buttons[k]
		for st in ["normal", "hover", "pressed"]:
			var s: StyleBoxFlat = b.get_theme_stylebox(st)
			s.set_border_width_all(5 if k == id else 0)


func show_info(money: float, changed: int, can_undo: bool) -> void:
	var t := "돈 %s" % Num.js_str(money)
	if changed > 0:
		t += "\n%d칸 바뀜" % changed
	_info.text = t
	_undo.disabled = not can_undo
	_undo.modulate.a = 1.0 if can_undo else 0.45


func say(msg: String) -> void:
	_say.text = msg


## 칸의 풀이를 pos 가까이에. 손가락이면 손가락에 가리지 않게 위로 띄움
func show_hint(text: String, pos: Vector2, touch: bool) -> void:
	if text == "":
		_hint.visible = false
		return
	_hint_label.text = text
	_hint.visible = true
	_hint.reset_size()
	var vs := _hint.get_viewport_rect().size
	var sz := _hint.get_combined_minimum_size()
	var p := pos + (Vector2(-sz.x * 0.5, -sz.y - 150) if touch else Vector2(24, 24))
	p.x = clampf(p.x, 8, vs.x - sz.x - 8)
	p.y = clampf(p.y, 8, vs.y - sz.y - 8)
	_hint.position = p


func hint_visible() -> bool:
	return _hint.visible


## 띠(아래 가운데의 단추 줄)를 보이고 숨김. 칸의 풀이는 따로 늘 됨
func show_strip(on: bool) -> void:
	var box: Control = get_node_or_null("Box")
	if box != null:
		box.visible = on


## 이 자리가 보이는 띠 위인가(띠 위의 손가락은 판에 닿지 않게)
func hit(pos: Vector2) -> bool:
	var box: Control = get_node_or_null("Box")
	return box != null and box.is_visible_in_tree() and box.get_global_rect().has_point(pos)
