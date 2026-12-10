class_name UiSettlement
extends Control
## 오늘의 결산 창(웹 판 UI.sleep). 줄의 글은 Game.sim.settlement() 그대로(웹 판 SIM.settlement()와 같은 글).
## PC: 가운데 띄운 창(화면의 70%쯤), 뒤가 흐림. 폰: 화면 거의 전부를 덮는 한 장.
## 열린 동안 시간이 멈춤(웹 판 SIM.paused). 그룹 ui_modal 에 들어 있어 화면 바꾸기가 막힘.

var ui: GameUi
var m: Dictionary
var _mg: Rect2
var forced := false
var sheet: PanelContainer
## 시험이 읽는 것: 마지막으로 보인 줄([무엇, 그래서])과 아래 글
var shown_rows: Array = []
var shown_note := ""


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


func open(is_forced: bool) -> void:
	forced = is_forced
	# 폰은 결산이 화면 거의 전부를 덮으니 뒤의 AI 서랍을 접음(덮인 글이 결산의 글자 수에 얹히지 않게)
	if ui.is_phone() and bool(ui.state.ai_open):
		ui.state.ai_open = false
		ui.refresh()
	_build()
	visible = true
	Game.sim.paused = true
	Bus.ui.emit()


func close() -> void:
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
	var v := UiKit.vbox(m.gap)
	sheet.add_child(v)
	var ttl := UiKit.label(Num.js_str(s.day) + "일째의 결산", "Title")
	ttl.name = "Title"
	v.add_child(ttl)

	var scroll := ScrollContainer.new()
	# 넘친 쪽 끝에 그늘(GD-15). 고도 4.7의 ScrollContainer.scroll_hint_mode
	scroll.scroll_hint_mode = ScrollContainer.SCROLL_HINT_MODE_ALL
	scroll.name = "Scroll"
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(scroll)
	var body := UiKit.vbox(m.gap)
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(body)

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
	body.add_child(g)
	g.add_child(UiKit.label("오늘 한 일", "Small"))
	g.add_child(UiKit.label("달라진 것", "Small"))
	for r in rows:
		var a := UiKit.para(str(r[0]), "")
		a.name = "What"
		a.custom_minimum_size.x = float(m.body) * (9.0 if phone else 10.0)
		g.add_child(a)
		var b := UiKit.para(str(r[1]), "")
		b.name = "Then"
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.custom_minimum_size.x = float(m.body) * (16.0 if phone else 18.0)
		g.add_child(b)

	# 내일
	var hd := UiKit.hbox(float(m.gap) * 0.6)
	hd.add_child(UiKit.label("내일", "Title"))
	hd.add_child(UiKit.stamp("model" if zid == "field" and Game.rules.fm != null else "temp", m))
	body.add_child(hd)
	var tg := GridContainer.new()
	tg.name = "Tomorrow"
	tg.columns = 4
	tg.add_theme_constant_override("h_separation", int(m.gap) * 2)
	tg.add_theme_constant_override("v_separation", int(m.gap) / 2)
	body.add_child(tg)
	for h in ["이웃", "올", "머묾", ""]:
		tg.add_child(UiKit.label(h, "Small"))
	var shown_sp: Array = GameUi.shown_species(zid).map(func(x): return x.id)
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

	# 다른 구역(열린 것만. 첫 판은 한 구역이라 없음)
	var others: Array = GameUi.open_zone_ids().filter(func(o): return o != zid)
	if others.size() > 0:
		var hi := 0
		for o in others:
			for t in st.tomorrow:
				if t.zone == o and not Num.truthy(t.get("silent")) and int(t.lv) == 2:
					hi += 1
		body.add_child(UiKit.label("다른 구역에서 높음 " + str(hi) + "종", "Small"))

	# 아래 글: 처음 한 번만 하는 말과 오늘 돈
	var seen: Dictionary = s.get("seen", {})
	var first := not Num.truthy(seen.get("settle_note"))
	var md := float(st.moneyDelta)
	shown_note = ("높아도 매번 오지는 않아요. AI가 정해요. " if first else "") + "오늘 돈 " + ("+" if md >= 0 else "") + Num.js_str(md)
	if first and s.has("seen"):
		s.seen["settle_note"] = 1
		Game.store.save()
	var note := UiKit.para(shown_note, "Small")
	note.name = "Note"
	v.add_child(note)

	# 단추
	var br := UiKit.hbox(m.gap)
	br.alignment = BoxContainer.ALIGNMENT_END
	v.add_child(br)
	if not forced:
		var stay := UiKit.button("조금 더 있기", "", m)
		stay.name = "Stay"
		stay.custom_minimum_size.x = float(m.btn) * 3.0
		stay.pressed.connect(close)
		br.add_child(stay)
	var go := UiKit.button("잠자리에 들기", "moon", m, "Primary")
	go.name = "Sleep"
	go.custom_minimum_size.x = float(m.btn) * 3.4
	go.pressed.connect(_sleep)
	br.add_child(go)
	# 단추와 카드 위에 손가락을 대고 밀어도 굴림 칸이 밀리게(GD-46)
	UiKit.let_scroll(body)
	_place(scroll, body)


func _sleep() -> void:
	visible = false
	ui.sleep_to_morning()


func _place(scroll: ScrollContainer, body: Control) -> void:
	# 줄바꿈하는 글은 너비가 정해진 뒤에야 높이가 정해져서, 창의 틀은 자리(앵커)로 정하고 굴림 칸이 남는 높이를 가짐
	var vp := get_viewport_rect().size
	var phone := ui.is_phone()
	scroll.custom_minimum_size.y = 0
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	if phone:
		sheet.set_anchors_preset(Control.PRESET_FULL_RECT)
		sheet.offset_left = _mg.position.x
		sheet.offset_top = _mg.position.y
		sheet.offset_right = -_mg.size.x
		sheet.offset_bottom = -_mg.size.y
		return
	var w := minf(vp.x * 0.7, maxf(vp.x * 0.45, body.get_combined_minimum_size().x + float(m.pad) * 2.0))
	var want := body.get_combined_minimum_size().y + float(m.btn) * 2.0 + float(m.title) + float(m.small) * 3.0 + float(m.pad) * 2.0
	var h := minf(vp.y * 0.82, want)
	sheet.set_anchors_preset(Control.PRESET_TOP_LEFT)
	sheet.offset_left = (vp.x - w) * 0.5
	sheet.offset_right = (vp.x + w) * 0.5
	sheet.offset_top = (vp.y - h) * 0.5
	sheet.offset_bottom = (vp.y + h) * 0.5
