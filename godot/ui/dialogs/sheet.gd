class_name UiSheet
extends Control
## 창 하나의 틀(웹 판 UI.modal): 뒤 흐림, 종이 한 장, 제목, 굴림 칸의 몸, 아래 단추 줄.
## PC: 가운데 띄운 창(너비 wide 면 70%, 아니면 45~55%). 폰: 화면 거의 전부를 덮는 한 장. 겹쳐 띄우지 않음.
## 열린 동안 시간이 멈추고(Game.sim.paused), 그룹 ui_modal 에 들어 화면 바꾸기가 막힘.
## 쓰는 법: 상속해서 _fill(body) 에 몸을, buttons() 로 단추를 채우고 open() 을 부름.

signal closed

var ui: GameUi
var m: Dictionary
var _mg: Rect2
var sheet: PanelContainer
var title_lbl: Label
var body: VBoxContainer
var scroll: ScrollContainer
var btn_row: HBoxContainer
## 넓은 창(도감)
var wide := false
## 닫기 단추와 Esc 로 닫을 수 있는가
var closable := true


func setup(u: GameUi, metrics: Dictionary, mg: Rect2) -> void:
	ui = u
	m = metrics
	_mg = mg
	add_to_group("ui_modal")
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	visible = false
	var scrim := ColorRect.new()
	scrim.name = "Scrim"
	scrim.color = NotebookTheme.C.scrim
	scrim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	scrim.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(scrim)
	sheet = PanelContainer.new()
	sheet.name = "Sheet"
	sheet.theme_type_variation = "Sheet"
	sheet.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(sheet)


## 몸을 다시 채움(열린 채로 고른 것이 바뀔 때)
func rebuild() -> void:
	for c in sheet.get_children():
		sheet.remove_child(c)
		c.queue_free()
	var v := UiKit.vbox(m.gap)
	sheet.add_child(v)
	var hd := UiKit.hbox(m.gap)
	v.add_child(hd)
	title_lbl = UiKit.label(title(), "Title")
	title_lbl.name = "Title"
	title_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hd.add_child(title_lbl)
	if closable:
		var x := UiKit.button("", "close", m, "Flat")
		x.name = "Close"
		x.tooltip_text = "닫기"
		x.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
		x.pressed.connect(close)
		hd.add_child(x)
	scroll = ScrollContainer.new()
	scroll.name = "Scroll"
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(scroll)
	body = UiKit.vbox(m.gap)
	body.name = "Body"
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(body)
	_fill(body)
	btn_row = UiKit.hbox(m.gap)
	btn_row.name = "Buttons"
	btn_row.alignment = BoxContainer.ALIGNMENT_END
	v.add_child(btn_row)
	for b in buttons():
		btn_row.add_child(b)
	btn_row.visible = btn_row.get_child_count() > 0
	_place()


## 상속하는 쪽이 채움
func title() -> String:
	return ""


func _fill(_b: VBoxContainer) -> void:
	pass


func buttons() -> Array:
	return []


func open() -> void:
	if ui.modal_open() and not visible:
		return
	visible = true
	rebuild()
	Game.sim.paused = true
	Bus.ui.emit()


func close() -> void:
	if not visible:
		return
	visible = false
	Game.sim.paused = ui.modal_open()
	closed.emit()
	Bus.ui.emit()


## 단추 하나(배치의 높이). primary 면 강조
func make_button(text: String, cb: Callable, primary: bool = false, icon_name: String = "") -> Button:
	var b := UiKit.button(text, icon_name, m, "Primary" if primary else "")
	b.custom_minimum_size.x = maxf(float(m.btn) * 2.4, b.custom_minimum_size.x)
	if cb.is_valid():
		b.pressed.connect(cb)
	return b


func _unhandled_input(e: InputEvent) -> void:
	if visible and closable and e.is_action_pressed("back", false, true):
		close()
		get_viewport().set_input_as_handled()


func _place() -> void:
	var vp := get_viewport_rect().size
	if ui.is_phone():
		sheet.set_anchors_preset(Control.PRESET_TOP_LEFT)
		sheet.offset_left = _mg.position.x
		sheet.offset_top = _mg.position.y
		sheet.offset_right = vp.x - _mg.size.x
		sheet.offset_bottom = vp.y - _mg.size.y
		return
	var w := vp.x * (0.7 if wide else 0.5)
	var want := body.get_combined_minimum_size().y + float(m.btn) * 2.4 + float(m.title) * 1.6 + float(m.pad) * 2.0
	var h := minf(vp.y * 0.86, maxf(vp.y * 0.3, want))
	if wide:
		h = vp.y * 0.86
	sheet.set_anchors_preset(Control.PRESET_TOP_LEFT)
	sheet.offset_left = (vp.x - w) * 0.5
	sheet.offset_right = (vp.x + w) * 0.5
	sheet.offset_top = (vp.y - h) * 0.5
	sheet.offset_bottom = (vp.y + h) * 0.5
