class_name UiWalkBar
extends Control
## 걷는 화면의 아래(설계 5장, 6장).
## 손가락: 오른쪽 아래 큰 단추(앉기, 쌍안경, 사진기가 서면 사진기). PC: 아래 가운데 키 안내 한 줄.
## 둘 다: 쌍안경을 들었거나 탐조대 안, 길 위이면 그 상태를 한 줄로(웹 판 #tag 의 둘째 줄).
## '접기'를 누르면 단추 줄(또는 글쇠 안내)이 단추 하나(Fold)로 줆. 막대와 누른 곳으로 걷기는 걷는 화면(G4)의 것이라 그대로 됨.

var ui: GameUi
var m: Dictionary
var _mg: Rect2
var buttons: VBoxContainer
var hint: PanelContainer
var status: Label
var fold_btn: Button


func setup(u: GameUi, metrics: Dictionary, mg: Rect2) -> void:
	ui = u
	m = metrics
	_mg = mg
	name = "WalkBar"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_FULL_RECT)
	buttons = UiKit.vbox(float(m.gap) * 1.2)
	buttons.name = "Buttons"
	add_child(buttons)
	hint = PanelContainer.new()
	hint.name = "Keys"
	hint.theme_type_variation = "Card"
	hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(hint)
	status = UiKit.label("", "")
	status.name = "Status"
	status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	status.add_theme_color_override("font_color", Color(1, 0.99, 0.95))
	status.add_theme_color_override("font_outline_color", Color(0.17, 0.15, 0.13, 0.8))
	status.add_theme_constant_override("outline_size", int(m.small) / 3)
	add_child(status)


func refresh() -> void:
	var w = ui.walk_node()
	var touch := UiLayout.touch()
	var vp := get_viewport_rect().size
	for c in buttons.get_children():
		buttons.remove_child(c)
		c.queue_free()
	for c in hint.get_children():
		hint.remove_child(c)
		c.queue_free()
	# 사진기를 든 동안은 사진기 장치(G10, 층 6)가 셔터, 렌즈, 내리기 단추를 그림. 같은 오른쪽 아래에 겹치지 않게 걷는 단추를 감춤
	buttons.visible = touch and w != null and not bool(w.get("cam_on"))
	hint.visible = not touch
	var sit: bool = w != null and bool(w.sit)
	var binoc: bool = w != null and bool(w.binoc)
	var folded := ui.bars_folded()
	fold_btn = null
	if buttons.visible and folded:
		fold_btn = _fold_button("단추 펴기", false)
		buttons.add_child(fold_btn)
		buttons.reset_size()
		buttons.position = vp - Vector2(_mg.size.x, _mg.size.y) - buttons.get_combined_minimum_size()
	elif buttons.visible:
		var bw := float(m.walk_btn) if float(m.walk_btn) > 0 else float(m.btn) * 1.4
		var bs := UiKit.button("일어서기" if sit else "앉기", "eye", m, "ChipOn" if sit else "")
		bs.name = "Sit"
		bs.custom_minimum_size = Vector2(bw * 2.0, bw)
		bs.pressed.connect(func():
			w.set_sit(not w.sit)
			refresh())
		buttons.add_child(bs)
		var bb := UiKit.button("쌍안경 내리기" if binoc else "쌍안경", "", m, "ChipOn" if binoc else "")
		bb.name = "Binoc"
		bb.custom_minimum_size = Vector2(bw * 2.0, bw)
		bb.pressed.connect(func():
			w.set_binoc(not w.binoc)
			refresh())
		buttons.add_child(bb)
		if bool(w.get("cam_ready")):
			var bc := UiKit.button("사진기", "cam", m, "ChipOn" if bool(w.cam_on) else "")
			bc.name = "Camera"
			bc.custom_minimum_size = Vector2(bw * 2.0, bw)
			bc.pressed.connect(func():
				w.set_cam(not w.cam_on)
				refresh())
			buttons.add_child(bc)
		# 장면 위에 바로 놓이므로 바탕이 있는 단추로(글이 풀숲에 묻히지 않게)
		fold_btn = _fold_button("접기", true, "")
		fold_btn.size_flags_horizontal = Control.SIZE_SHRINK_END
		buttons.add_child(fold_btn)
		buttons.reset_size()
		buttons.position = vp - Vector2(_mg.size.x, _mg.size.y) - buttons.get_combined_minimum_size()
	if hint.visible and folded:
		# 접힌 글쇠 안내: 단추 하나. 글쇠는 그대로 들음
		fold_btn = _fold_button("글쇠 안내 펴기", false)
		hint.add_child(fold_btn)
		hint.reset_size()
		var fs := hint.get_combined_minimum_size()
		hint.size = fs
		hint.position = Vector2((vp.x - fs.x) * 0.5, vp.y - _mg.size.y - fs.y)
	elif hint.visible:
		var row := UiKit.hbox(float(m.gap) * 1.4)
		hint.add_child(row)
		var keys := [["W A S D", "걷기"], ["F", "쌍안경"], ["C", "일어서기" if sit else "앉기"], ["Shift", "뛰기"], ["M", "가꾸기"]]
		if w != null and bool(w.get("cam_ready")):
			keys.insert(2, ["V", "사진기"])
		for k in keys:
			var h := UiKit.hbox(float(m.gap) * 0.4)
			h.add_child(_kbd(k[0]))
			h.add_child(UiKit.label(k[1], "Small"))
			row.add_child(h)
		fold_btn = _fold_button("접기", true)
		row.add_child(fold_btn)
		hint.reset_size()
		var hs := hint.get_combined_minimum_size()
		hint.size = hs
		hint.position = Vector2((vp.x - hs.x) * 0.5, vp.y - _mg.size.y - hs.y)
	# 상태 한 줄
	var st := ""
	if w != null:
		if binoc:
			st = "쌍안경으로 보는 중 · 가만히 바라보면 도감에 적혀요"
		elif str(w.hide) != "":
			st = "탐조대 안 · 이웃이 알아채지 않아요"
		elif bool(w.on_path):
			st = "길 위 · 이웃이 덜 놀라요"
	status.text = st
	status.visible = st != ""
	status.add_theme_font_size_override("font_size", int(m.body))
	status.reset_size()
	var ss := status.get_combined_minimum_size()
	var above := (hint.position.y if hint.visible else vp.y - _mg.size.y) - float(m.gap)
	status.size = ss
	status.position = Vector2((vp.x - ss.x) * 0.5, above - ss.y)


## 접기 단추(펴진 띠의 끝)와 펴기 단추(접힌 띠의 전부)
func _fold_button(text: String, fold: bool, variation: String = "Flat") -> Button:
	var b := UiKit.button(text, "", m, variation if fold else "")
	b.name = "Fold"
	b.tooltip_text = "아래 단추를 접어요. 걷기와 둘러보기는 그대로예요." if fold else "아래 단추를 다시 펴요."
	b.pressed.connect(func(): ui.set_bars_folded(fold))
	return b


## 키 모양(웹 판 kbd)
func _kbd(text: String) -> Control:
	var pc := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = NotebookTheme.C.paper
	sb.border_color = NotebookTheme.C.line
	sb.set_border_width_all(maxi(1, int(m.border)))
	sb.set_corner_radius_all(3)
	sb.content_margin_left = float(m.gap) * 0.5
	sb.content_margin_right = float(m.gap) * 0.5
	pc.add_theme_stylebox_override("panel", sb)
	pc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pc.add_child(UiKit.label(text, "Key"))
	return pc
