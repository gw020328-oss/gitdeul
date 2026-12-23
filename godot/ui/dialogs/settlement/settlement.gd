class_name UiSettlement
extends Control
## 오늘의 결산 창(웹 판 UI.sleep). 줄의 글은 Game.sim.settlement() 그대로(웹 판 SIM.settlement()와 같은 글).
## 수첩의 하루치 쪽: 손글씨 날짜 머리와 붉은 도장, 온 이웃의 얼굴 그림(UiPortrait), 손글씨 돈 셈, 꼴이 다른 내일 예보,
## 테이프와 살짝 기운 종이 한 장으로 장면 위에 얹음.
## 열린 동안 시간이 멈춤(웹 판 SIM.paused). 그룹 ui_modal 에 들어 있어 화면 바꾸기가 막힘.

var ui: GameUi
var m: Dictionary
var _mg: Rect2
var forced := false
var sheet: PanelContainer
var _decor: PageDecor
## 시험이 읽는 것: 마지막으로 보인 줄([무엇, 그래서])과 아래 글
var shown_rows: Array = []
var shown_note := ""
## 자세히를 펼쳤는가(창을 새로 열면 접음)
var _more := false
## 처음 한 번만 하는 말을 이번에 연 창 안에서는 다시 지어도 같게
var _note_once := ""
## 다음 장면에서 창 높이를 내용에 맞추기 위한 값(코루틴 없이 한 번만 실행)
var _fit_pending := false
var _fit_w := 0.0
var _fit_scroll: ScrollContainer
var _fit_body: Control


func setup(u: GameUi, metrics: Dictionary, mg: Rect2) -> void:
	ui = u
	m = metrics
	_mg = mg
	name = "Settlement"
	add_to_group("ui_modal")
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	visible = false
	var scrim := ColorRect.new()
	scrim.name = "Scrim"
	scrim.color = NotebookTheme.C.scrim
	scrim.set_anchors_preset(Control.PRESET_FULL_RECT)
	scrim.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(scrim)
	sheet = PanelContainer.new()
	sheet.name = "Sheet"
	sheet.theme_type_variation = "Sheet"
	sheet.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(sheet)
	# 창 바깥 귀퉁이에 붙인 테이프와 접힌 귀 장식(sheet 바깥을 반듯한 네모로만 두지 않음)
	_decor = PageDecor.new()
	_decor.name = "Decor"
	_decor.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_decor)


func open(is_forced: bool) -> void:
	forced = is_forced
	_more = false
	_note_once = ""
	# 폰은 결산이 뒤의 AI 서랍을 덮으니 접어 둠(덮인 글이 결산의 글자 수에 얹히지 않게)
	if ui.is_phone() and bool(ui.state.ai_open):
		ui.state.ai_open = false
		ui.refresh()
	# 하루 끝에 지금 구역의 전경을 한 장 찍어 둠(지도 카드의 그림. 화면 없는 실행과 걷는 화면에서는 건너뜀)
	ZoneShot.shoot(ui, ui.zone_id())
	_build()
	visible = true
	Game.sim.paused = true
	Bus.ui.emit()


func close() -> void:
	_fit_pending = false
	_fit_scroll = null
	_fit_body = null
	visible = false
	Game.sim.paused = false
	Bus.ui.emit()


func _build() -> void:
	for c in sheet.get_children():
		sheet.remove_child(c)
		c.queue_free()
	var s: Dictionary = Game.state
	var zid := ui.zone_id()
	var st: Dictionary = Game.sim.settlement()
	var phone := ui.is_phone()
	var gap := float(m.gap)
	var v := UiKit.vbox(gap * 0.75)
	sheet.add_child(v)

	# 수첩 머리: 구역 기호 + 손글씨 날짜 제목(크게) + 오른쪽 붉은 하루 도장(살짝 기움)
	var head := UiKit.hbox(gap * 0.7)
	var zic := UiKit.icon(UiKit.ZONE_ICON.get(zid, "snow"), float(m.icon) * 1.05, NotebookTheme.zone_color(zid))
	zic.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	head.add_child(zic)
	var ttl := UiKit.label(Num.js_str(s.day) + "일째의 결산", "Note")
	ttl.name = "Title"
	ttl.add_theme_font_size_override("font_size", roundi(float(m.note) * 1.38))
	ttl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ttl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	head.add_child(ttl)
	var stamp_side := float(m.btn) * (0.96 if phone else 1.25)
	var day_stamp := DayStamp.new(Num.js_str(s.get("year", 1)) + "해째", Num.js_str(s.day) + "일", stamp_side)
	day_stamp.name = "DayStamp"
	head.add_child(day_stamp)
	v.add_child(head)
	v.add_child(RuleLine.new(true, 8.0 if phone else 6.0))

	var scroll := ScrollContainer.new()
	# 넘친 쪽 끝에 그늘(GD-15). 고도 4.7의 ScrollContainer.scroll_hint_mode
	scroll.scroll_hint_mode = ScrollContainer.SCROLL_HINT_MODE_ALL
	scroll.name = "Scroll"
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(scroll)
	var body := UiKit.vbox(gap * 0.75)
	body.name = "Body"
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(body)

	var lbl_w := float(m.small) * (6.2 if phone else 6.6)
	var md := float(st.moneyDelta)
	var recs: Array = Game.state.today.get("recs", [])

	# 1. 오늘 온 이웃 (작은 얼굴 그림 + 이름 + 오른 날은 세 단계 도장)
	body.add_child(_row_came(zid, recs, lbl_w))

	body.add_child(RuleLine.new(false, 6.0 if phone else 4.0))

	# 2. 오늘 돈 (동전 그림 + 손글씨 숫자 한 줄 셈)
	body.add_child(_row_money(md, lbl_w))

	body.add_child(RuleLine.new(false, 6.0 if phone else 4.0))

	# 3. 내일 예보 (오르는 것과 내려가는 것이 빛깔·꼴 모두 다르게)
	var shown_sp: Array = GameUi.shown_species(zid).map(func(x): return x.id)
	body.add_child(_row_tomorrow(zid, st, shown_sp, lbl_w))

	# 다른 구역(열린 것만. 첫 판은 한 구역이라 없음)
	var others: Array = GameUi.open_zone_ids().filter(func(o): return o != zid)
	if others.size() > 0:
		var hi := 0
		for o in others:
			for t in st.tomorrow:
				if t.zone == o and not Num.truthy(t.get("silent")) and int(t.lv) == 2:
					hi += 1
		body.add_child(UiKit.label("다른 구역에서 높음 " + str(hi) + "종", "Small", NotebookTheme.C.ink_2))

	body.add_child(RuleLine.new(false, 6.0 if phone else 4.0))

	# 자세히: 오늘 한 일과 달라진 것, 내일의 표(웹 판 그대로의 글)
	var more := _ink_button("자세히" if not _more else "접기", "", false, true)
	more.name = "More"
	more.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	more.pressed.connect(func():
		_more = not _more
		_build())
	body.add_child(more)
	var detail := UiKit.vbox(gap)
	detail.name = "Detail"
	detail.visible = _more
	body.add_child(detail)

	# 오늘 한 일 | 달라진 것
	var rows: Array = st.rows
	if rows.is_empty():
		rows = [["둘러보기만 했어요", "땅은 그대로예요"]]
	shown_rows = rows.duplicate(true)
	var g := GridContainer.new()
	g.name = "Today"
	g.columns = 2
	g.add_theme_constant_override("h_separation", int(m.gap) * 2)
	g.add_theme_constant_override("v_separation", int(m.gap) / 2)
	detail.add_child(g)
	g.add_child(UiKit.label("오늘 한 일", "Small"))
	g.add_child(UiKit.label("달라진 것", "Small"))
	for r in rows:
		# 흔적 조사(GD-46)의 두 줄은 글 대신 기호와 수: 돋보기와 찾은 수, 조사함과 낸 수 | 동전과 받은 돈
		var icons := _survey_row(r)
		if not icons.is_empty():
			g.add_child(icons[0])
			g.add_child(icons[1])
			continue
		var a := UiKit.para(str(r[0]), "")
		a.name = "What"
		a.custom_minimum_size.x = float(m.body) * (8.5 if phone else 9.5)
		g.add_child(a)
		var b := UiKit.para(str(r[1]), "")
		b.name = "Then"
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.custom_minimum_size.x = float(m.body) * (12.0 if phone else 15.0)
		g.add_child(b)

	detail.add_child(RuleLine.new(false, 4.0))

	var tg := GridContainer.new()
	tg.name = "Tomorrow"
	tg.columns = 4
	tg.add_theme_constant_override("h_separation", int(m.gap) * 2)
	tg.add_theme_constant_override("v_separation", int(m.gap) / 2)
	detail.add_child(tg)
	for h in ["이웃", "올", "머묾", ""]:
		tg.add_child(UiKit.label(h, "Small"))
	for t in st.tomorrow:
		if t.zone != zid or not (t.sp in shown_sp):
			continue
		var sp: Dictionary = Game.content.sp[t.sp]
		var nm := UiKit.hbox(float(m.gap) * 0.5)
		nm.add_child(UiKit.label(str(sp.name), ""))
		if Num.truthy(t.get("here")) and int(t.get("stage", 0)) > 0:
			nm.add_child(UiKit.Stage.new(int(t.stage), UiKit.stage_state(t.sp, int(t.stage)), float(m.stg)))
		tg.add_child(nm)
		var silent := Num.truthy(t.get("silent"))
		tg.add_child(UiKit.Meter.new(int(t.lv), silent, float(m.meter)))
		tg.add_child(UiKit.Meter.new(int(t.stay), silent, float(m.meter)))
		var chg := ""
		if not silent:
			chg = "오름" if t.lv > t.lv0 else ("내림" if t.lv < t.lv0 else "")
		tg.add_child(UiKit.label(chg, "Small"))

	# 아래 글(처음 한 번만 하는 말)과 단추 줄
	var seen: Dictionary = s.get("seen", {})
	var first := not Num.truthy(seen.get("settle_note"))
	if _note_once != "":
		first = _note_once == "first"
	_note_once = "first" if first else "again"
	shown_note = ("높아도 매번 오지는 않아요. 예보는 가능성이에요. " if first else "") + "오늘 돈 " + ("+" if md >= 0 else "") + Num.js_str(md)
	if first and s.has("seen"):
		s.seen["settle_note"] = 1
		Game.store.save()

	var foot := UiKit.hbox(gap)
	foot.name = "Footer"
	v.add_child(foot)
	var note := UiKit.para("높아도 매번 오지는 않아요. 예보는 가능성이에요." if first else "", "Small")
	note.name = "Note"
	note.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	note.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	foot.add_child(note)

	var br := UiKit.hbox(gap * 1.2)
	br.alignment = BoxContainer.ALIGNMENT_END
	foot.add_child(br)
	if not forced:
		var stay := _ink_button("조금 더 있기", "", false, false)
		stay.name = "Stay"
		stay.custom_minimum_size.x = float(m.btn) * 3.0
		stay.pressed.connect(close)
		br.add_child(stay)
	var go := _ink_button("잠자리에 들기", "moon", true, false)
	go.name = "Sleep"
	go.custom_minimum_size.x = float(m.btn) * 3.4
	go.pressed.connect(_sleep)
	br.add_child(go)
	# 단추와 카드 위에 손가락을 대고 밀어도 굴림 칸이 밀리게(GD-46)
	UiKit.let_scroll(body)
	_place(scroll, body)


## 네모 상자 없는 수첩 단추: 강조는 초록 붓 자국 + 이중 밑줄, 보조는 연필 밑줄
func _ink_button(text: String, icon_name: String, primary: bool, quiet: bool) -> Button:
	var b := UiKit.button(text, icon_name, m, "Flat")
	var empty := StyleBoxEmpty.new()
	empty.content_margin_left = float(m.gap) * (1.2 if primary else 0.7)
	empty.content_margin_right = float(m.gap) * (1.2 if primary else 0.7)
	empty.content_margin_top = float(m.gap) * 0.35
	empty.content_margin_bottom = float(m.gap) * 0.35
	for st in ["normal", "hover", "pressed", "disabled", "focus", "hover_pressed"]:
		b.add_theme_stylebox_override(st, empty)
	var ink_col: Color = NotebookTheme.C.accent_edge if primary else (NotebookTheme.C.ink_2 if quiet else NotebookTheme.C.ink)
	for k in ["font_color", "font_hover_color", "font_pressed_color", "font_hover_pressed_color", "font_focus_color", "icon_normal_color", "icon_hover_color", "icon_pressed_color", "icon_hover_pressed_color", "icon_focus_color"]:
		b.add_theme_color_override(k, ink_col)
	if primary:
		b.add_theme_font_override("font", NotebookTheme.font("title"))
	var bg := BrushButtonBg.new(primary, quiet)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.show_behind_parent = true
	b.add_child(bg)
	b.mouse_entered.connect(func():
		bg.hovered = true
		bg.queue_redraw())
	b.mouse_exited.connect(func():
		bg.hovered = false
		bg.queue_redraw())
	return b


func _sleep() -> void:
	visible = false
	ui.sleep_to_morning()


func _place(scroll: ScrollContainer, body: Control) -> void:
	# 빈 곳이 남지 않게 내용에 맞춘 수첩 한 쪽 크기. 살짝 기울어 장면 위에 놓이되 노치 안전 영역(_mg)을 지킴
	var vp := get_viewport_rect().size
	var phone := ui.is_phone()
	var avail_w := vp.x - _mg.position.x - _mg.size.x
	var avail_h := vp.y - _mg.position.y - _mg.size.y
	var w_frac := (0.80 if _more else 0.66) if phone else (0.60 if _more else 0.48)
	var w := minf(avail_w - 24.0, vp.x * w_frac)
	if not phone:
		w = minf(avail_w - 24.0, maxf(w, body.get_combined_minimum_size().x + float(m.pad) * 2.0))
	var est_h := minf(avail_h - 24.0, vp.y * (0.84 if _more else 0.66))
	scroll.custom_minimum_size.y = 0
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	sheet.set_anchors_preset(Control.PRESET_TOP_LEFT)
	sheet.rotation_degrees = 0.0
	sheet.offset_left = _mg.position.x + (avail_w - w) * 0.5
	sheet.offset_right = sheet.offset_left + w
	sheet.offset_top = _mg.position.y + (avail_h - est_h) * 0.5
	sheet.offset_bottom = sheet.offset_top + est_h
	_sync_decor(false)
	_fit_scroll = scroll
	_fit_body = body
	_fit_w = w
	_fit_pending = true


func _process(_dt: float) -> void:
	if not _fit_pending:
		return
	_fit_pending = false
	var scroll := _fit_scroll
	var body := _fit_body
	_fit_scroll = null
	_fit_body = null
	if not visible or not is_inside_tree() or not is_instance_valid(scroll) or not is_instance_valid(body):
		return
	var vp := get_viewport_rect().size
	var avail_w := vp.x - _mg.position.x - _mg.size.x
	var avail_h := vp.y - _mg.position.y - _mg.size.y
	var chrome := sheet.get_combined_minimum_size().y - scroll.custom_minimum_size.y
	var want := body.get_combined_minimum_size().y
	var max_h := avail_h - 24.0
	scroll.custom_minimum_size.y = minf(want, maxf(0.0, max_h - chrome))
	var h := minf(max_h, chrome + scroll.custom_minimum_size.y)
	var x := _mg.position.x + (avail_w - _fit_w) * 0.5
	var y := _mg.position.y + (avail_h - h) * 0.5
	sheet.offset_left = x
	sheet.offset_right = x + _fit_w
	sheet.offset_top = y
	sheet.offset_bottom = y + h
	# 안전 영역에 여유가 있을 때만 살짝(-0.55도) 기울여 장면 위에 놓인 종이 한 장 느낌
	var can_tilt := (avail_h - h) >= 32.0 and (avail_w - _fit_w) >= 32.0
	sheet.pivot_offset = Vector2(_fit_w * 0.5, h * 0.5)
	sheet.rotation_degrees = -0.55 if can_tilt else 0.0
	_sync_decor(can_tilt)


## 테이프와 접힌 귀 장식을 지금 종이 자리에 맞춤
func _sync_decor(tilted: bool) -> void:
	if _decor == null:
		return
	var r := Rect2(sheet.offset_left, sheet.offset_top, sheet.offset_right - sheet.offset_left, sheet.offset_bottom - sheet.offset_top)
	_decor.target = r
	_decor.tilt_deg = -0.55 if tilted else 0.0
	_decor.queue_redraw()


## 수첩 한 줄의 틀: 왼쪽 꼬리표 + 오른쪽 내용
func _entry(id: String, head: Control, lbl_w: float) -> Array:
	var row := UiKit.hbox(float(m.gap) * 1.0)
	row.name = id
	head.custom_minimum_size.x = lbl_w
	head.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(head)
	return [row, head]


## 이 종의 3D 얼굴 그림이 있는가(sp_portrait.gd와 같은 길로 확인)
func _has_portrait(sp_id: String) -> bool:
	var plant := Game.content != null and Game.content.sp.has(sp_id) and str(Game.content.sp[sp_id].get("kind", "")) == "plant"
	var path := ActorModels.path_for(sp_id, false, 3 if plant else 0)
	if not plant and ActorModels.has_meshy(sp_id):
		path = ActorModels.path_for(sp_id, true)
	return not ActorModels.info(path).is_empty()


## 오늘 온 이웃: 작은 얼굴 그림(UiPortrait)과 이름, 오늘 단계가 오른 이웃은 세 단계 도장을 얼굴 옆에
func _row_came(zid: String, recs: Array, lbl_w: float) -> Control:
	var came: Array = Game.state.today.get("came", {}).get(zid, [])
	var rec_map := {}
	for r in recs:
		var sp_k := str(r.sp)
		rec_map[sp_k] = maxi(int(rec_map.get(sp_k, 0)), int(r.k))
	var head := UiKit.hbox(float(m.gap) * 0.45)
	head.add_child(UiKit.label("오늘 온 이웃", "Small", NotebookTheme.C.ink_2))
	var cnt := UiKit.label(str(came.size()), "Note", NotebookTheme.C.accent if not came.is_empty() else NotebookTheme.C.ink_2)
	cnt.add_theme_font_size_override("font_size", roundi(float(m.note) * 1.05))
	cnt.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	head.add_child(cnt)
	var e := _entry("Came", head, lbl_w)
	var row: HBoxContainer = e[0]
	var flow := HFlowContainer.new()
	flow.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	flow.size_flags_vertical = Control.SIZE_FILL
	flow.add_theme_constant_override("h_separation", int(float(m.gap) * 1.4))
	flow.add_theme_constant_override("v_separation", int(float(m.gap) * 0.6))
	row.add_child(flow)
	if came.is_empty():
		flow.add_child(UiKit.label("아무도 오지 않았어요", "Small", NotebookTheme.C.ink_2))
		return row
	var phone := ui.is_phone()
	var p_side := float(m.btn) * (0.94 if phone else 1.2)
	for id in came.slice(0, 4):
		var sp_id := str(id)
		var seen := UiNewsBox.seen_today(sp_id)
		var item := UiKit.hbox(float(m.gap) * 0.5)
		item.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		if _has_portrait(sp_id):
			# 수채화 얼룩 바탕 위에 얼굴 그림(네모 테두리 없음)
			var spot := PortraitSpot.new(seen, p_side)
			var port := UiPortrait.make(sp_id, p_side)
			port.set_anchors_preset(Control.PRESET_FULL_RECT)
			spot.add_child(port)
			item.add_child(spot)
		var info := UiKit.vbox(float(m.gap) * 0.15)
		info.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		var nm_row := UiKit.hbox(float(m.gap) * 0.3)
		var ic := UiKit.icon("eye", float(m.icon) * 0.68, NotebookTheme.C.accent if seen else Color(NotebookTheme.C.line, 0.9))
		ic.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		nm_row.add_child(ic)
		nm_row.add_child(UiKit.label(str(Game.content.sp[sp_id].name), "", NotebookTheme.C.ink if seen else NotebookTheme.C.ink_2))
		if rec_map.has(sp_id):
			nm_row.add_child(UiKit.Stage.new(int(rec_map[sp_id]), "done", float(m.stg) * 0.85))
		info.add_child(nm_row)
		item.add_child(info)
		flow.add_child(item)
	if came.size() > 4:
		var rest := UiKit.label("외 " + str(came.size() - 4), "Small", NotebookTheme.C.ink_2)
		rest.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		flow.add_child(rest)
	return row


## 오늘 돈: 동전 그림 + 손글씨 숫자 한 줄의 셈
func _row_money(md: float, lbl_w: float) -> Control:
	var head := UiKit.hbox(float(m.gap) * 0.4)
	head.add_child(UiKit.label("오늘 돈", "Small", NotebookTheme.C.ink_2))
	var e := _entry("Money", head, lbl_w)
	var row: HBoxContainer = e[0]
	var T: Dictionary = Game.state.today
	var I: Dictionary = Game.cfg.income
	var got := float(T.get("soldMoney", 0)) + float(T.get("trash", 0)) * float(I.trash) + float(T.get("journal", 0))
	for r in T.get("recs", []):
		got += float(I.record[int(r.k) - 1])
	for zid in T.get("guest", {}):
		if T.guest[zid] == "taken":
			got += float(I.guest)
	var spent := got - md
	if spent < 0.0:
		got -= spent
		spent = 0.0
	var line := UiKit.hbox(float(m.gap) * 0.6)
	line.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	line.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var ic := UiKit.icon("coin", float(m.icon) * 0.95, NotebookTheme.C.coin)
	ic.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	line.add_child(ic)
	var amt := UiKit.label(("+" if md >= 0 else "") + Num.js_str(md), "Note", NotebookTheme.C.ink if md >= 0 else NotebookTheme.C.stamp)
	amt.add_theme_font_size_override("font_size", roundi(float(m.note) * 1.28))
	amt.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	line.add_child(amt)
	var spacer := Control.new()
	spacer.custom_minimum_size.x = float(m.gap) * 0.7
	spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	line.add_child(spacer)
	var parts := PackedStringArray()
	if got > 0.0 or spent <= 0.0:
		parts.append("들어옴 " + Num.js_str(got))
	if spent > 0.0:
		parts.append("나감 " + Num.js_str(spent))
	var sub := UiKit.label(" · ".join(parts), "Small", NotebookTheme.C.ink_2)
	sub.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	line.add_child(sub)
	row.add_child(line)
	return row


## 내일 예보: 오르는 이웃(위 펜 화살표+실선)과 내려가는 이웃(아래 펜 화살표+점선)
func _row_tomorrow(zid: String, st: Dictionary, shown_sp: Array, lbl_w: float) -> Control:
	var head := UiKit.hbox(float(m.gap) * 0.5)
	head.add_child(UiKit.label("내일", "Small", NotebookTheme.C.ink_2))
	var e := _entry("TomorrowHead", head, lbl_w)
	var row: HBoxContainer = e[0]
	var moved := HFlowContainer.new()
	moved.name = "Changes"
	moved.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	moved.size_flags_vertical = Control.SIZE_FILL
	moved.add_theme_constant_override("h_separation", int(float(m.gap) * 1.15))
	moved.add_theme_constant_override("v_separation", int(float(m.gap) * 0.5))
	var ups: Array = []
	var downs: Array = []
	for t in st.tomorrow:
		if t.zone != zid or not (t.sp in shown_sp) or Num.truthy(t.get("silent")) or int(t.lv) == int(t.lv0):
			continue
		if int(t.lv) > int(t.lv0):
			ups.append(t.sp)
		else:
			downs.append(t.sp)
	for sp_id in ups:
		moved.add_child(_forecast_item(str(Game.content.sp[sp_id].name), true))
	for sp_id in downs:
		moved.add_child(_forecast_item(str(Game.content.sp[sp_id].name), false))
	if moved.get_child_count() == 0:
		moved.add_child(UiKit.label("올 가능성은 오늘과 같아요", "Small", NotebookTheme.C.ink_2))
	row.add_child(moved)
	return row


## 예보 이웃 하나: 오름은 위로 뻗는 붓 화살표 + 실선 밑줄, 내림은 아래로 꺾인 화살표 + 점선 밑줄(빛깔과 꼴 둘 다 다름)
func _forecast_item(sp_name: String, up: bool) -> Control:
	var wrap := MarginContainer.new()
	wrap.add_theme_constant_override("margin_bottom", 4)
	wrap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var chip := UiKit.hbox(float(m.gap) * 0.28)
	chip.add_child(PenTrend.new(1 if up else -1, float(m.icon) * 0.68))
	chip.add_child(UiKit.label(sp_name, "", NotebookTheme.C.ink if up else NotebookTheme.C.ink_2))
	wrap.add_child(chip)
	var line := ForecastUnderline.new(up)
	line.set_anchors_preset(Control.PRESET_FULL_RECT)
	line.show_behind_parent = true
	wrap.add_child(line)
	return wrap


## 종이 한 장의 바깥 장식: 왼쪽 위 모서리의 반투명 마스킹 테이프 한 조각 + 오른쪽 아래 접힌 귀
class PageDecor:
	extends Control
	var target := Rect2()
	var tilt_deg := 0.0

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		if target.size.x <= 10.0 or target.size.y <= 10.0:
			return
		var C := NotebookTheme.C
		var piv := target.get_center()
		var rad := deg_to_rad(tilt_deg)
		# 왼쪽 위 모서리에 비스듬히 붙인 마스킹 테이프 한 조각
		var tl := piv + (target.position - piv).rotated(rad)
		var tc := tl + Vector2(target.size.x * 0.06, 4.0).rotated(rad)
		var tw := clampf(target.size.x * 0.075, 42.0, 96.0)
		var th := clampf(target.size.y * 0.036, 12.0, 24.0)
		var t_ang := -0.42 + rad
		var pts := PackedVector2Array()
		for p in [Vector2(-tw, -th), Vector2(tw, -th), Vector2(tw, th), Vector2(-tw, th)]:
			pts.append(tc + (p as Vector2).rotated(t_ang))
		draw_colored_polygon(pts, C.tape)
		# 오른쪽 위 귀퉁이에 아주 작은 접힌 귀 표시
		var tr := piv + (Vector2(target.end.x, target.position.y) - piv).rotated(rad)
		var fold := clampf(target.size.y * 0.055, 16.0, 32.0)
		var p_a := tr + Vector2(-fold, 0.0).rotated(rad)
		var p_b := tr + Vector2(0.0, fold).rotated(rad)
		var p_c := tr + Vector2(-fold * 0.88, fold * 0.88).rotated(rad)
		draw_colored_polygon(PackedVector2Array([p_a, p_b, p_c]), Color(C.paper_2, 0.92))
		draw_polyline(PackedVector2Array([p_a, p_c, p_b]), Color(C.line, 0.85), 1.2, true)


## 오른쪽 위의 붉은 하루 도장(테마의 stamp 빛, 살짝 기움)
class DayStamp:
	extends Control
	var top_text := ""
	var sub_text := ""

	func _init(top_t: String = "", sub_t: String = "", side: float = 72.0) -> void:
		top_text = top_t
		sub_text = sub_t
		custom_minimum_size = Vector2(side, side)
		size_flags_vertical = Control.SIZE_SHRINK_CENTER
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		rotation_degrees = -7.5
		pivot_offset = Vector2(side * 0.5, side * 0.5)

	func _draw() -> void:
		var c := size * 0.5
		var r := minf(size.x, size.y) * 0.45
		var col := Color(NotebookTheme.C.stamp, 0.86)
		var soft := Color(NotebookTheme.C.stamp, 0.42)
		# 바깥 이중 도장 원(살짝 손맛 있는 불규칙성)
		_wobble_ring(c, r, col, maxf(2.0, r * 0.065), 0.3)
		_wobble_ring(c, r * 0.84, soft, maxf(1.1, r * 0.03), 1.4)
		# 가운데 가로 도장선
		draw_line(c + Vector2(-r * 0.66, 0.0), c + Vector2(r * 0.66, 0.0), soft, maxf(1.0, r * 0.03), true)
		var f := NotebookTheme.font("note")
		var fs_top := maxi(16, roundi(r * 0.68))
		var fs_sub := maxi(18, roundi(r * 0.82))
		var w1 := f.get_string_size(top_text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs_top).x
		var w2 := f.get_string_size(sub_text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs_sub).x
		draw_string(f, Vector2(c.x - w1 * 0.5, c.y - r * 0.14), top_text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs_top, col)
		draw_string(f, Vector2(c.x - w2 * 0.5, c.y + r * 0.62), sub_text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs_sub, col)

	func _wobble_ring(c: Vector2, r: float, col: Color, lw: float, sd: float) -> void:
		var pts := PackedVector2Array()
		var n := 32
		for i in range(n + 1):
			var a := TAU * float(i) / float(n)
			var k := 1.0 + 0.022 * sin(a * 3.0 + sd) + 0.015 * cos(a * 5.0 - sd)
			pts.append(c + Vector2(cos(a), sin(a)) * (r * k))
		draw_polyline(pts, col, lw, true)


## 이웃 얼굴 그림 뒤의 수채화 얼룩 바탕(네모 테두리 없음)
class PortraitSpot:
	extends Control
	var seen := false

	func _init(is_seen: bool = false, side: float = 72.0) -> void:
		seen = is_seen
		custom_minimum_size = Vector2(side, side)
		size_flags_vertical = Control.SIZE_SHRINK_CENTER
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var c := size * 0.5
		var r := minf(size.x, size.y) * 0.46
		var C := NotebookTheme.C
		var pts := PackedVector2Array()
		var n := 22
		for i in n:
			var a := TAU * float(i) / float(n)
			var k := 1.0 + 0.06 * sin(a * 3.0 + 0.8) + 0.03 * cos(a * 5.0)
			pts.append(c + Vector2(cos(a), sin(a)) * (r * k))
		var bg: Color = Color(C.lv_high_bg, 0.72) if seen else Color(C.paper_2, 0.82)
		draw_colored_polygon(pts, bg)


## 예보 이웃 아래의 꼴 구분 밑줄(오름은 초록 실선, 내림은 붉은 점선)
class ForecastUnderline:
	extends Control
	var up := true

	func _init(is_up: bool = true) -> void:
		up = is_up
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var w := size.x
		var y := size.y - 2.0
		if up:
			draw_line(Vector2(2.0, y), Vector2(w - 2.0, y - 0.8), Color(NotebookTheme.C.accent, 0.62), 1.6, true)
		else:
			var step := 8.0
			var x := 2.0
			while x < w - 3.0:
				draw_line(Vector2(x, y), Vector2(minf(x + 3.6, w - 2.0), y), Color(NotebookTheme.C.stamp, 0.62), 1.5, true)
				x += step


## 단추 뒤의 붓 자국/연필 밑줄(네모 테두리 없음)
class BrushButtonBg:
	extends Control
	var primary := false
	var quiet := false
	var hovered := false

	func _init(is_primary: bool = false, is_quiet: bool = false) -> void:
		primary = is_primary
		quiet = is_quiet
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var w := size.x
		var h := size.y
		var C := NotebookTheme.C
		if primary:
			var pts := _brush_poly(w, h)
			var fill: Color = Color(C.lv_high_bg, 0.92 if hovered else 0.78)
			draw_colored_polygon(pts, fill)
			var y := h - maxf(6.0, h * 0.14)
			var col: Color = C.accent
			draw_line(Vector2(w * 0.08, y), Vector2(w * 0.92, y - 1.2), col, maxf(2.4, h * 0.042), true)
			draw_line(Vector2(w * 0.16, y + 3.4), Vector2(w * 0.86, y + 2.4), Color(col, 0.5), maxf(1.2, h * 0.02), true)
		else:
			if hovered:
				draw_colored_polygon(_brush_poly(w, h), Color(C.tape, 0.35))
			var y := h - maxf(6.0, h * 0.16)
			var col: Color = Color(C.ink_2, 0.42 if quiet else 0.72)
			draw_line(Vector2(w * 0.06, y), Vector2(w * 0.94, y - 0.8), col, maxf(1.4, h * 0.024), true)

	func _brush_poly(w: float, h: float) -> PackedVector2Array:
		var pad_y := h * 0.12
		var pad_x := w * 0.03
		return PackedVector2Array([
			Vector2(pad_x + 4.0, pad_y + 2.0),
			Vector2(w * 0.35, pad_y - 1.0),
			Vector2(w * 0.72, pad_y + 1.0),
			Vector2(w - pad_x, pad_y + 3.0),
			Vector2(w - pad_x - 3.0, h * 0.52),
			Vector2(w - pad_x - 6.0, h - pad_y - 1.0),
			Vector2(w * 0.64, h - pad_y + 1.0),
			Vector2(w * 0.28, h - pad_y - 1.5),
			Vector2(pad_x, h - pad_y - 3.0),
			Vector2(pad_x + 2.0, h * 0.48),
		])


## 수첩의 연필 가로줄(이중선이면 머리 밑줄, 아니면 옅은 항목 괘선)
class RuleLine:
	extends Control
	var double_line := false

	func _init(dbl: bool = false, h: float = 6.0) -> void:
		double_line = dbl
		custom_minimum_size = Vector2(0.0, h)
		size_flags_horizontal = Control.SIZE_EXPAND_FILL
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var w := size.x
		var y := size.y * 0.5
		if double_line:
			draw_line(Vector2(0.0, y - 1.5), Vector2(w, y - 1.2), Color(NotebookTheme.C.ink_2, 0.45), 1.6, true)
			draw_line(Vector2(2.0, y + 2.2), Vector2(w - 2.0, y + 2.0), Color(NotebookTheme.C.line, 0.85), 1.0, true)
		else:
			draw_line(Vector2(0.0, y), Vector2(w, y), Color(NotebookTheme.C.line, 0.6), 1.0, true)


## 수첩다운 오르내림 펜 획(오름은 위로 뻗는 이중 꺾쇠 ↗, 내림은 아래로 처지는 곡선 화살표 ↘)
class PenTrend:
	extends Control
	var dir := 1

	func _init(d: int = 1, s: float = 18.0) -> void:
		dir = d
		custom_minimum_size = Vector2(s, s)
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		size_flags_vertical = Control.SIZE_SHRINK_CENTER

	func _draw() -> void:
		var w := size.x
		var h := size.y
		var lw := maxf(2.0, minf(w, h) * 0.13)
		var col: Color = NotebookTheme.C.accent if dir > 0 else NotebookTheme.C.stamp
		if dir > 0:
			var a := Vector2(w * 0.14, h * 0.80)
			var b := Vector2(w * 0.82, h * 0.18)
			draw_line(a, b, col, lw, true)
			draw_line(b, Vector2(w * 0.34, h * 0.20), col, lw, true)
			draw_line(b, Vector2(w * 0.80, h * 0.64), col, lw, true)
		else:
			# 내림은 점 꺾임 + 아래로 향한 펜 획으로 꼴도 다르게
			var a := Vector2(w * 0.16, h * 0.20)
			var mid := Vector2(w * 0.46, h * 0.50)
			var b := Vector2(w * 0.82, h * 0.82)
			draw_polyline(PackedVector2Array([a, mid, b]), col, lw, true)
			draw_line(b, Vector2(w * 0.36, h * 0.80), col, lw, true)
			draw_line(b, Vector2(w * 0.80, h * 0.36), col, lw, true)


## 흔적 조사의 줄이면 [무엇, 그래서] 두 조각(기호와 수), 아니면 빈 배열. 글은 Game.sim.settlement()의 것 그대로 두고(금본 비교) 보이는 것만 바꿈
func _survey_row(r: Array) -> Array:
	var T: Dictionary = Game.state.get("today", {})
	var what := str(r[0])
	if what.begins_with("흔적 ") and what.ends_with("개 찾음"):
		var a := _chip("magnifier", str((T.get("traces", []) as Array).size()), NotebookTheme.C.ink)
		a.name = "Traces"
		var b := Control.new()
		b.name = "Then"
		b.mouse_filter = Control.MOUSE_FILTER_IGNORE
		return [a, b]
	if what.begins_with("조사 기록 "):
		var a2 := _chip("survey_box", Num.js_str(T.get("surveyN", 0)), NotebookTheme.C.ink)
		a2.name = "Survey"
		var b2 := _chip("coin", "+" + Num.js_str(T.get("survey", 0)), NotebookTheme.C.coin)
		b2.name = "SurveyPay"
		return [a2, b2]
	return []


func _chip(icon: String, text: String, col: Color) -> HBoxContainer:
	var h := UiKit.hbox(float(m.gap) * 0.4)
	h.add_child(UiKit.icon(icon, float(m.icon), col))
	h.add_child(UiKit.label(text, ""))
	return h
