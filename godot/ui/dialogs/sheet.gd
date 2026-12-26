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
## 이번 짓기가 새로 연 것인가(굴림을 맨 위부터). 열린 채 다시 지으면 굴림 자리를 지킴
var _sheet_fresh := true
## 다시 지은 뒤 굴림 자리를 되돌렸음(도감이 펼친 칸을 보이게 할 때 씀)
signal scroll_restored
var btn_row: HBoxContainer
## 넓은 창(도감)
var wide := false
## 닫기 단추와 Esc 로 닫을 수 있는가
var closable := true
## 내용만큼의 작은 창(시작 화면, 한 해의 끝). 뒤의 들녘이 보이게 흐림도 옅게. compact_side 가 "left"면 왼쪽에 붙임
var compact := false
var compact_side := "center"
var compact_w := 0.46
## 화면 자판이 글 칸을 가리지 않게 창을 올린 만큼(설계 화소)
var _lift := 0.0
## 시험용: 화면 자판의 높이(설계 화소). 0 이상이면 기기 값 대신 씀
static var test_keyboard_h := -1.0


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


## 화면 틀이 다시 지어질 때(GameUi.relayout) 지우지 않고 남기는 창의 그룹. 화면 틀이 아니라 다른 곳(집 안)이 붙인 창이 듦.
## 지우면 창은 사라지고 시간은 멈춘 채 남았음(GD-46: 일지 창을 연 뒤 첫 손가락)
const KEEP := "ui_keep"
var _vp_was := Vector2.ZERO


## 화면 틀이 다시 지어진 뒤: 배치의 값이 그대로면 손대지 않고(막 누른 단추와 쓰던 글이 남음), 바뀌었으면 다시 채움
func refit(metrics: Dictionary, mg: Rect2) -> void:
	var vp := get_viewport_rect().size
	if metrics == m and mg == _mg and vp == _vp_was:
		return
	m = metrics
	_mg = mg
	_vp_was = vp
	if visible:
		rebuild()


## 몸을 다시 채움(열린 채로 고른 것이 바뀔 때)
func rebuild() -> void:
	# 열린 창을 다시 지을 때(자세히, 갈래 고르기 등)는 굴림 자리를 지킴. 새로 열 때는 맨 위부터(GD-46, 3차 회의 영현
	# "도감 아래 클릭할때 잘리는 부분": 아래쪽의 자세히를 누르면 굴림이 맨 위로 돌아가 누른 칸이 화면 밖으로 나갔음)
	var keep := scroll.scroll_vertical if not _sheet_fresh and is_instance_valid(scroll) else 0
	_sheet_fresh = false
	_vp_was = get_viewport_rect().size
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
	# 넘친 쪽 끝에 그늘(GD-15). 고도 4.7의 ScrollContainer.scroll_hint_mode
	scroll.scroll_hint_mode = ScrollContainer.SCROLL_HINT_MODE_ALL
	scroll.name = "Scroll"
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(scroll)
	body = UiKit.vbox(m.gap)
	body.name = "Body"
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(body)
	_fill(body)
	# 단추와 카드 위에 손가락을 대고 밀어도 굴림 칸이 밀리게(GD-46)
	UiKit.let_scroll(body)
	btn_row = UiKit.hbox(m.gap)
	btn_row.name = "Buttons"
	btn_row.alignment = BoxContainer.ALIGNMENT_END
	v.add_child(btn_row)
	for b in buttons():
		btn_row.add_child(b)
	btn_row.visible = btn_row.get_child_count() > 0
	_place()
	if keep > 0:
		_restore_sheet_scroll.call_deferred(scroll, keep)


## 새로 지은 굴림 칸은 자리가 잡힌 뒤에야 굴릴 수 있음(그 전에는 끝이 0이라 잘림)
func _restore_sheet_scroll(sc: ScrollContainer, v: int) -> void:
	if not is_instance_valid(sc) or not sc.is_inside_tree():
		return
	await get_tree().process_frame
	if is_instance_valid(sc) and sc.is_inside_tree():
		sc.scroll_vertical = v
		scroll_restored.emit()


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
	_sheet_fresh = not visible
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


## 화면 자판의 높이(설계 화소). 고도는 화소로 줌(DisplayServer.virtual_keyboard_get_height), 창 크기로 나눠 설계 화소로 바꿈
func keyboard_h() -> float:
	if test_keyboard_h >= 0.0:
		return test_keyboard_h
	if not DisplayServer.has_feature(DisplayServer.FEATURE_VIRTUAL_KEYBOARD):
		return 0.0
	var px := float(DisplayServer.virtual_keyboard_get_height())
	var win := DisplayServer.window_get_size()
	if px <= 0.0 or win.y <= 0:
		return 0.0
	return px * get_viewport_rect().size.y / float(win.y)


## 가로 화면의 폰에서는 화면 자판이 아래 절반 넘게 덮음. 글 칸에 쓰는 동안 그 칸이 자판 위에 보이게 창을 올림
func _process(_dt: float) -> void:
	if not visible or sheet == null:
		return
	var want := 0.0
	var f := get_viewport().gui_get_focus_owner()
	if f != null and (f is LineEdit or f is TextEdit) and sheet.is_ancestor_of(f):
		var kh := keyboard_h()
		if kh > 0.0:
			var r := f.get_global_rect()
			var bottom := r.end.y + _lift
			var limit := get_viewport_rect().size.y - kh - float(m.gap)
			want = clampf(bottom - limit, 0.0, maxf(0.0, r.position.y + _lift - _mg.position.y))
	if absf(want - _lift) > 0.5:
		sheet.position.y += _lift - want
		_lift = want


func _unhandled_input(e: InputEvent) -> void:
	if visible and closable and e.is_action_pressed("back", false, true):
		close()
		get_viewport().set_input_as_handled()


func _place() -> void:
	_lift = 0.0
	var vp := get_viewport_rect().size
	if compact:
		_place_compact.call_deferred(vp)
		return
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


## 작은 창: 너비를 먼저 주고 한 장면 뒤(줄바꿈 글의 높이가 정해진 뒤) 높이를 내용에 맞춤
func _place_compact(vp: Vector2) -> void:
	if not is_inside_tree() or sheet == null:
		return
	var scrim: ColorRect = get_node_or_null("Scrim")
	if scrim != null:
		scrim.color = Color(NotebookTheme.C.scrim, 0.16)
	var avail_w := vp.x - _mg.position.x - _mg.size.x
	var w := minf(avail_w, vp.x * compact_w)
	if ui.is_phone():
		w = minf(avail_w, vp.x * (compact_w + 0.08))
	sheet.set_anchors_preset(Control.PRESET_TOP_LEFT)
	# 높이를 재는 한 장면 동안에도 제자리에 둠(열린 창을 다시 지을 때 왼쪽 위로 튀어 보이지 않게)
	var x := _mg.position.x if compact_side == "left" else (vp.x - w) * 0.5
	sheet.offset_left = x
	sheet.offset_right = x + w
	if sheet.offset_bottom <= sheet.offset_top:
		sheet.offset_top = vp.y * 0.25
		sheet.offset_bottom = vp.y * 0.75
	scroll.custom_minimum_size.y = 0
	await get_tree().process_frame
	if not is_instance_valid(body) or not is_inside_tree():
		return
	# 한 장면 안에 두 번 지었으면 앞의 것이 정한 높이가 남아 있음. 지우고 잼(남기면 창 아래가 비었음)
	scroll.custom_minimum_size.y = 0
	var avail_h := vp.y - _mg.position.y - _mg.size.y
	var chrome := sheet.get_combined_minimum_size().y
	var want := body.get_combined_minimum_size().y
	scroll.custom_minimum_size.y = minf(want, maxf(0.0, avail_h - chrome))
	var h := minf(avail_h, chrome + scroll.custom_minimum_size.y)
	var y := (vp.y - h) * 0.5
	_lift = 0.0
	sheet.offset_left = x
	sheet.offset_right = x + w
	sheet.offset_top = y
	sheet.offset_bottom = y + h
