class_name UiWalkBar
extends Control
## 걷는 화면의 아래(설계 5장, 6장).
## 손가락: 오른쪽 아래 큰 단추(기다리기(숨죽이고 앉기), 쌍안경, 사진기가 서면 사진기). PC: 아래 가운데 키 안내 한 줄.
## 둘 다: 쌍안경을 들었거나 탐조대 안, 길 위이면 그 상태를 한 줄로(웹 판 #tag 의 둘째 줄).
## '접기'를 누르면 단추 줄(또는 글쇠 안내)이 단추 하나(Fold)로 줆. 막대와 누른 곳으로 걷기는 걷는 화면(G4)의 것이라 그대로 됨.
## 바라보는 이웃의 이름 카드(12월 10일 회의: 하얀 고리만 차서 렉인 줄 앎, 이름과 오늘 봤는지 모름): 화면 가운데 고리 바로 아래에
##   "두루미 · 머묾" / "가만히 바라보는 중" + 차오르는 막대 / 오늘 이미 적었는지. 걷는 화면의 look_sp, look_mode, obs, look_k 를 읽음(Bus.obs).

## 숨는 자리(world.hide_at 의 이름)마다 상태 한 줄. 없는 이름은 hide 의 글
const HIDE_STATUS := {
	"hide": "탐조대 안 · 이웃이 알아채지 않아요",
	"pavilion": "정자 위 · 이웃이 알아채지 않아요",
	"water_cam": "물속 카메라 앞 · 물속 이웃이 놀라지 않아요",
	"mud_cam": "갯벌 카메라 앞 · 게가 놀라지 않아요",
	"tree_hide": "나무 위 관찰대 · 이웃이 알아채지 않아요",
}

var ui: GameUi
var m: Dictionary
var _mg: Rect2
var buttons: VBoxContainer
var hint: PanelContainer
var status: Label
var fold_btn: Button
var card: PanelContainer
var card_title: Label
var card_line: Label
var card_bar: _Bar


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
	card = PanelContainer.new()
	card.name = "WatchCard"
	card.theme_type_variation = "Card"
	card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.visible = false
	add_child(card)
	var cv := UiKit.vbox(float(m.gap) * 0.4)
	cv.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_child(cv)
	card_title = UiKit.label("", "")
	card_title.name = "Name"
	card_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	cv.add_child(card_title)
	card_line = UiKit.label("", "Small")
	card_line.name = "Line"
	card_line.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	cv.add_child(card_line)
	card_bar = _Bar.new()
	card_bar.name = "Bar"
	card_bar.custom_minimum_size = Vector2(float(m.btn) * 3.2, maxf(6.0, float(m.gap) * 0.8))
	cv.add_child(card_bar)
	Bus.obs.connect(_on_obs)


func _on_obs() -> void:
	if not visible or not is_inside_tree() or not is_instance_valid(ui) or ui.is_queued_for_deletion():
		return
	_card()
	var w = ui.walk_node()
	if w != null and status != null:
		var st := _status_text(w)
		if st != status.text:
			refresh()


## 바라보는 이웃의 이름 카드를 채우고 화면 가운데 고리 바로 아래에 둠
func _card() -> void:
	var w = ui.walk_node()
	var sp: String = str(w.get("look_sp")) if w != null and w.get("look_sp") != null else ""
	card.visible = sp != "" and bool(w.active())
	if not card.visible:
		return
	var mode := str(w.look_mode)
	var st: int = Game.sim.stage(sp) if Game.sim != null else 0
	var stage_nm: String = ["", "들름", "머묾", "깃듦"][clampi(st, 0, 3)]
	card_title.text = WalkWatch.display_name(sp) + (" · " + stage_nm if stage_nm != "" else "")
	var k := 0.0
	var col: Color = NotebookTheme.C.accent
	var line := ""
	if mode == "record":
		var next := clampi(int(float(Game.state.rec.get(sp, 0))) + 1, 1, 3)
		col = NotebookTheme.C[UiKit.STAGE_COLOR[next]]
		k = float(w.obs)
		var what: String = ["", "들름", "머묾", "깃듦"][next]
		line = ("가만히 바라보는 중 · 다 차면 도감에 '%s'이 적혀요" % what) if k > 0.0 else ("멈춰 서서 바라보면 도감에 '%s'이 적혀요" % what)
	elif mode == "watch":
		k = float(w.look_k)
		line = "조용히 지켜보는 중" if k > 0.0 else "이미 적은 이웃이에요. 지켜보면 조금 더 편안해해요"
	elif mode == "calm":
		line = "이미 적은 이웃이에요. 아주 편안히 지내고 있어요"
	else:
		var rec_today := Num.truthy(Game.state.get("today", {}).get("recToday", {}).get(sp))
		line = "오늘 도감에 적었어요" if rec_today else "지켜봤어요. 밤사이 조금 더 편안해져요"
	card_line.text = line
	card_bar.visible = mode == "record" or mode == "watch"
	card_bar.k = k
	card_bar.col = col
	card_bar.queue_redraw()
	card_title.add_theme_font_size_override("font_size", int(m.body))
	card_line.add_theme_font_size_override("font_size", int(m.small))
	card.reset_size()
	var vp := get_viewport_rect().size
	var cs := card.get_combined_minimum_size()
	card.size = cs
	card.position = Vector2((vp.x - cs.x) * 0.5, vp.y * 0.5 + 34.0 + 8.0 + float(m.gap))


## 상태 한 줄. 쌍안경의 "가만히 바라보면 도감에 적혀요"는 지금 적을 수 있는 이웃이 있을 때만(12월 10일 회의: 이미 본 이웃에게도 떠서 계속 보게 됨)
func _status_text(w) -> String:
	if w == null:
		return ""
	if bool(w.binoc):
		return "쌍안경으로 보는 중 · 가만히 바라보면 도감에 적혀요" if _any_recordable(w) else "쌍안경으로 보는 중"
	if str(w.hide) != "":
		return str(HIDE_STATUS.get(str(w.hide), HIDE_STATUS.hide))
	if bool(w.sit):
		return "숨죽이고 기다리는 중 · 시간이 빨리 가요"
	if bool(w.on_path):
		return "길 위 · 이웃이 덜 놀라요"
	return ""


## 이 구역에 지금 도감에 적을 수 있는 이웃이 있는가
func _any_recordable(w) -> bool:
	if Game.sim == null or Game.content == null:
		return false
	var zid := str(w.zone_id)
	var Z = Game.state.get("z", {}).get(zid)
	if Z == null:
		return false
	for sp in Z.here:
		if Game.sim.can_record(zid, str(sp)):
			return true
	return false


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
		var bs := UiKit.button("일어서기" if sit else "기다리기", "eye", m, "ChipOn" if sit else "")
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
		var keys := [["W A S D", "걷기"], ["F", "쌍안경"], ["C", "일어서기" if sit else "기다리기"], ["Shift", "뛰기"], ["M", "가꾸기"]]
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
	var st := _status_text(w)
	status.text = st
	status.visible = st != ""
	status.add_theme_font_size_override("font_size", int(m.body))
	status.reset_size()
	var ss := status.get_combined_minimum_size()
	var above := (hint.position.y if hint.visible else vp.y - _mg.size.y) - float(m.gap)
	status.size = ss
	status.position = Vector2((vp.x - ss.x) * 0.5, above - ss.y)
	_card()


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


## 바라보기의 차오르는 막대
class _Bar:
	extends Control
	var k := 0.0
	var col := Color(0.23, 0.42, 0.29)

	func _draw() -> void:
		var r := Rect2(Vector2.ZERO, size)
		draw_rect(r, Color(NotebookTheme.C.line, 0.55), true)
		if k > 0.0:
			draw_rect(Rect2(Vector2.ZERO, Vector2(size.x * clampf(k, 0.0, 1.0), size.y)), col, true)
