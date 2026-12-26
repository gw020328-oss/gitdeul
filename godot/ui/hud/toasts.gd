class_name UiToasts
extends VBoxContainer
## 잠깐 뜨는 알림(웹 판 #notes). PC는 위 띠 아래 가운데에 셋까지, 폰은 위 띠 줄의 빈자리에 하나만.
## 폰은 글을 줄여 첫 줄만 보이고, 누르면 둘째 줄(sub)이 펼쳐짐. 다시 누르면 닫힘.
## Bus.toast(msg, sub, ms) 를 GameUi 가 받아 push 를 부름. ms 가 0 이면 5.2초(웹 판과 같음)

const DEFAULT_MS := 5200

var ui: GameUi
var m: Dictionary
var _mg: Rect2


func setup(u: GameUi, metrics: Dictionary, mg: Rect2) -> void:
	ui = u
	m = metrics
	_mg = mg
	name = "Toasts"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_theme_constant_override("separation", int(m.gap) / 2)
	alignment = BoxContainer.ALIGNMENT_BEGIN
	set_anchors_preset(Control.PRESET_CENTER_TOP)
	custom_minimum_size.x = float(m.toast_w)
	_place.call_deferred()


## PC: 위 띠 아래 가운데. 폰: 위 띠의 줄에서 정보 종이 오른쪽 빈자리(아래의 서랍과 겹치지 않게)
func _place() -> void:
	if not is_inside_tree():
		return
	var vp := get_viewport_rect().size
	var w := float(m.toast_w)
	var x := (vp.x - w) * 0.5
	var y := _mg.position.y + float(m.top_h) + float(m.gap) * 1.5
	if ui.is_phone() and ui.top != null and ui.top.info != null:
		var left := ui.top.info.get_global_rect().end.x + float(m.gap) * 2.0
		var right := vp.x - _mg.size.x
		if ui.top.right != null and ui.top.right.get_global_rect().size.x > 1.0:
			right = ui.top.right.get_global_rect().position.x - float(m.gap) * 2.0
		w = maxf(float(m.btn) * 4.0, minf(w, right - left))
		x = left
		y = _mg.position.y
	# 길잡이의 할 일 카드와 겹치지 않게 그 아래로
	if ui.guide != null and ui.guide.visible:
		y = maxf(y, ui.guide.get_global_rect().end.y + float(m.gap))
	custom_minimum_size.x = w
	size.x = w
	# GD-46: 종이 띠는 글 길이만큼만(짧은 글에 긴 칸이 남지 않게). 눌러 펼친 것은 다 씀
	for c in get_children():
		var hd := c.find_child("Msg", true, false) as Label
		if hd == null:
			continue
		var held: bool = c.get_meta("hold", false)
		c.size_flags_horizontal = Control.SIZE_FILL if held else Control.SIZE_SHRINK_CENTER
		var pad: float = c.get_theme_stylebox("panel").get_minimum_size().x
		if int(c.get_meta("stage", 0)) > 0:
			pad += float(m.stg) * 1.3 + float(m.gap)
		var fs := hd.get_theme_font_size("font_size")
		var tw := hd.get_theme_font("font").get_string_size(UiKit.plain(hd.text), HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x + 6.0
		# 풀이(sub)가 보이면 그 폭도 셈. 제목 폭으로만 좁히면 긴 풀이가 길쭉하게 쌓여 장면과 누름을 가림
		var sl := c.find_child("Sub", true, false) as Label
		if sl != null and sl.visible:
			var ss := sl.get_theme_font_size("font_size")
			tw = maxf(tw, sl.get_theme_font("font").get_string_size(UiKit.plain(sl.text), HORIZONTAL_ALIGNMENT_LEFT, -1, ss).x + 6.0)
		hd.custom_minimum_size.x = 1.0 if held else maxf(1.0, minf(tw, w - pad))
	position = Vector2(x, y)


## 알림 하나. kind: "", "morning", "rec", "two"(폰에서도 두 줄이 처음부터 보임. 불청객을 걷어 낸 뒤의 한 줄). stage: 도감에 적은 단계(rec)
func push(msg: String, sub: String = "", ms: int = 0, kind: String = "", stage: int = 0) -> Control:
	var card := PanelContainer.new()
	card.name = "Toast"
	card.theme_type_variation = "Card"
	# GD-46: 알림마다 다르게 찢긴 종이 띠
	card.add_theme_stylebox_override("panel", UiShape.torn(m, NotebookTheme.C.paper_hi, 60 + hash(msg) % 40))
	card.mouse_filter = Control.MOUSE_FILTER_STOP
	card.set_meta("msg", msg)
	card.set_meta("sub", sub)
	card.set_meta("kind", kind)
	card.set_meta("stage", stage)
	var phone := ui.is_phone()
	var row := UiKit.hbox(m.gap)
	card.add_child(row)
	if stage > 0:
		row.add_child(UiKit.Stage.new(stage, "done", float(m.stg) * 1.3))
	var v := UiKit.vbox(2)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(v)
	var head := UiKit.para(msg, "")
	head.name = "Msg"
	head.add_theme_font_override("font", NotebookTheme.font("title"))
	head.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT if kind == "morning" or stage > 0 else HORIZONTAL_ALIGNMENT_CENTER
	if phone and kind in ["morning", "two"]:
		# 아침 띠는 폰에서도 다 읽히게: 위 띠 줄의 빈자리에 작은 글 두 줄(위 띠의 단추와 팀 열쇠 꼬리표로 자리가 좁아져도).
		# 이웃 이름은 셋까지라(GameUi.name_list) 두 줄이면 들어감. 그래도 넘치면 줄임표, 누르면 다 펼침
		head.add_theme_font_size_override("font_size", int(m.small))
		head.max_lines_visible = 2
		head.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		head.custom_minimum_size.x = 1
		# 두 줄이 위 띠 줄의 높이 안에 들게 위아래 여백을 줄임
		var sb := card.get_theme_stylebox("panel")
		if sb != null:
			sb = sb.duplicate()
			sb.content_margin_top = minf(sb.content_margin_top, float(m.gap) * 0.5)
			sb.content_margin_bottom = minf(sb.content_margin_bottom, float(m.gap) * 0.5)
			card.add_theme_stylebox_override("panel", sb)
	elif phone:
		# 폰은 위 띠 줄에 한 줄로(아래의 서랍과 겹치지 않게). 넘치면 줄임표, 누르면 둘째 줄과 함께 펼침
		head.autowrap_mode = TextServer.AUTOWRAP_OFF
		head.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		head.clip_text = true
		head.custom_minimum_size.x = 1
	v.add_child(head)
	var sl: Label = null
	if sub != "":
		sl = UiKit.para(sub, "Small")
		sl.name = "Sub"
		sl.horizontal_alignment = head.horizontal_alignment
		sl.visible = not phone
		v.add_child(sl)
	add_child(card)
	var life := float(ms if ms > 0 else DEFAULT_MS) / 1000.0
	# 알림의 수명은 카드 안의 Timer로 잼(카드나 알림 칸이 먼저 사라져도 남은 셈이 없음)
	var timer := Timer.new()
	timer.name = "Life"
	timer.one_shot = true
	timer.wait_time = life
	timer.autostart = true
	card.add_child(timer)
	card.set_meta("until", Time.get_ticks_msec() + int(life * 1000.0))
	timer.timeout.connect(func():
		if card.get_meta("hold", false) == false:
			_kill(card))
	card.gui_input.connect(func(e):
		if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
			card.accept_event()
			if phone and (head.autowrap_mode == TextServer.AUTOWRAP_OFF or head.max_lines_visible > 0):
				head.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
				head.clip_text = false
				head.max_lines_visible = -1
				if sl != null:
					sl.visible = true
				card.set_meta("hold", true)
			elif sl != null and not sl.visible:
				sl.visible = true
				card.set_meta("hold", true)
			else:
				_kill(card)
			_place())
	var mx := int(m.toasts)
	while get_child_count() > mx:
		var c := get_child(0)
		remove_child(c)
		c.queue_free()
	card.modulate.a = 0.0
	create_tween().tween_property(card, "modulate:a", 1.0, 0.3)
	_place.call_deferred()
	return card


## 그 갈래(kind)의 알림을 걷음. 구역을 옮기면 앞 구역의 아침 띠를 걷는 데 씀
func drop_kind(kind: String) -> void:
	for c in get_children():
		if str(c.get_meta("kind", "")) == kind:
			_kill(c)


func _kill(card: Control) -> void:
	if not is_instance_valid(card) or card.is_queued_for_deletion():
		return
	card.set_meta("dying", true)
	var tw := create_tween()
	tw.tween_property(card, "modulate:a", 0.0, 0.35)
	tw.tween_callback(card.queue_free)


## 다시 지을 때 남은 알림을 옮김
func snapshot() -> Array:
	var out := []
	for c in get_children():
		if c.is_queued_for_deletion() or c.get_meta("dying", false):
			continue
		var left := int(c.get_meta("until", 0)) - Time.get_ticks_msec()
		if left > 300:
			out.append([c.get_meta("msg"), c.get_meta("sub"), left, c.get_meta("kind"), c.get_meta("stage")])
	return out


func restore(items: Array) -> void:
	for it in items:
		push(it[0], it[1], it[2], it[3], it[4])
