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
## 자세히를 펼쳤는가(창을 새로 열면 접음)
var _more := false
## 처음 한 번만 하는 말을 이번에 연 창 안에서는 다시 지어도 같게
var _note_once := ""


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
	_more = false
	_note_once = ""
	# 폰은 결산이 화면 거의 전부를 덮으니 뒤의 AI 서랍을 접음(덮인 글이 결산의 글자 수에 얹히지 않게)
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

	# 한눈에: 오늘 온 이웃, 단계가 오른 이웃, 돈의 드나듦(GD-46, 3차 회의 민영 "그림으로, 오르내림은 화살표로, 글은 최대한 줄이기")
	var md := float(st.moneyDelta)
	var sum := UiKit.hbox(m.gap)
	sum.name = "Summary"
	body.add_child(sum)
	sum.add_child(_tile_came(zid))
	sum.add_child(_tile_stage())
	sum.add_child(_tile_money(md))
	# 내일: 가능성이 바뀐 이웃만 오르내림 표시와 함께
	var hd := UiKit.hbox(float(m.gap) * 0.6)
	hd.add_child(UiKit.label("내일", "Title"))
	hd.add_child(UiKit.stamp("model" if Game.rules.model(zid) != null else "temp", m))
	var shown_sp: Array = GameUi.shown_species(zid).map(func(x): return x.id)
	var moved := UiKit.hbox(float(m.gap) * 1.2)
	moved.name = "Changes"
	for t in st.tomorrow:
		if t.zone != zid or not (t.sp in shown_sp) or Num.truthy(t.get("silent")) or int(t.lv) == int(t.lv0):
			continue
		var chip := UiKit.hbox(float(m.gap) * 0.3)
		chip.add_child(Trend.new(1 if int(t.lv) > int(t.lv0) else -1, float(m.icon) * 0.7))
		chip.add_child(UiKit.label(str(Game.content.sp[t.sp].name), ""))
		moved.add_child(chip)
	if moved.get_child_count() == 0:
		moved.add_child(UiKit.label("올 가능성은 오늘과 같아요", "Small", NotebookTheme.C.ink_2))
	hd.add_child(moved)
	body.add_child(hd)
	# 자세히: 오늘 한 일과 달라진 것, 내일의 표(웹 판 그대로의 글)
	var more := UiKit.button("자세히" if not _more else "접기", "", m, "Flat")
	more.name = "More"
	more.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	more.pressed.connect(func():
		_more = not _more
		_build())
	body.add_child(more)
	var detail := UiKit.vbox(m.gap)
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
		a.custom_minimum_size.x = float(m.body) * (9.0 if phone else 10.0)
		g.add_child(a)
		var b := UiKit.para(str(r[1]), "")
		b.name = "Then"
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.custom_minimum_size.x = float(m.body) * (16.0 if phone else 18.0)
		g.add_child(b)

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
	if _note_once != "":
		first = _note_once == "first"
	_note_once = "first" if first else "again"
	shown_note = ("높아도 매번 오지는 않아요. 예보는 가능성이에요. " if first else "") + "오늘 돈 " + ("+" if md >= 0 else "") + Num.js_str(md)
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


## 칸 하나(제목 작은 글 + 내용)
func _tile(id: String, head: String) -> Array:
	var pc := PanelContainer.new()
	pc.name = id
	pc.add_theme_stylebox_override("panel", NotebookTheme.card(m, NotebookTheme.C.paper_hi, NotebookTheme.C.line))
	pc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var v := UiKit.vbox(float(m.gap) * 0.4)
	pc.add_child(v)
	v.add_child(UiKit.label(head, "Small", NotebookTheme.C.ink_2))
	return [pc, v]


## 오늘 온 이웃: 수와 이름, 오늘 적었거나 지켜본 이웃은 눈 기호
func _tile_came(zid: String) -> Control:
	var t := _tile("Came", "오늘 온 이웃")
	var v: VBoxContainer = t[1]
	var came: Array = Game.state.today.get("came", {}).get(zid, [])
	v.add_child(UiKit.label(str(came.size()), "Title"))
	if came.is_empty():
		v.add_child(UiKit.label("아무도 오지 않았어요", "Small", NotebookTheme.C.ink_2))
	for id in came.slice(0, 4):
		var r := UiKit.hbox(float(m.gap) * 0.3)
		var seen := UiNewsBox.seen_today(str(id))
		var ic := UiKit.icon("eye", float(m.icon) * 0.7, NotebookTheme.C.accent if seen else Color(NotebookTheme.C.line, 0.9))
		ic.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		r.add_child(ic)
		r.add_child(UiKit.label(str(Game.content.sp[id].name), "Small"))
		v.add_child(r)
	if came.size() > 4:
		v.add_child(UiKit.label("외 " + str(came.size() - 4), "Small", NotebookTheme.C.ink_2))
	return t[0]


## 단계가 오른 이웃: 오늘 도감에 적은 단계(세 단계 표시와 이름)
func _tile_stage() -> Control:
	var t := _tile("Stages", "단계가 오른 이웃")
	var v: VBoxContainer = t[1]
	var recs: Array = Game.state.today.get("recs", [])
	v.add_child(UiKit.label(str(recs.size()), "Title"))
	if recs.is_empty():
		v.add_child(UiKit.label("오늘은 없어요", "Small", NotebookTheme.C.ink_2))
	for r in recs.slice(0, 4):
		var row := UiKit.hbox(float(m.gap) * 0.3)
		row.add_child(UiKit.Stage.new(int(r.k), "done", float(m.icon) * 0.8))
		row.add_child(UiKit.label(str(Game.content.sp[r.sp].name), "Small"))
		v.add_child(row)
	return t[0]


## 돈: 오늘 남은 것(크게)과 들어온 것, 나간 것(오르내림 표시)
func _tile_money(md: float) -> Control:
	var t := _tile("Money", "오늘 돈")
	var v: VBoxContainer = t[1]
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
	var top := UiKit.hbox(float(m.gap) * 0.3)
	top.add_child(UiKit.icon("coin", float(m.icon), NotebookTheme.C.coin))
	top.add_child(UiKit.label(("+" if md >= 0 else "") + Num.js_str(md), "Title"))
	v.add_child(top)
	for pair in [[1, got, "들어옴"], [-1, spent, "나감"]]:
		var row := UiKit.hbox(float(m.gap) * 0.3)
		row.name = "In" if pair[0] > 0 else "Out"
		row.add_child(Trend.new(int(pair[0]), float(m.icon) * 0.6))
		row.add_child(UiKit.label(Num.js_str(pair[1]) + " " + str(pair[2]), "Small"))
		v.add_child(row)
	return t[0]


## 오르내림 표시: 위로(초록) 또는 아래로(붉음) 향한 세모. 글자 화살표 대신 그림
class Trend:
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
		var col: Color = NotebookTheme.C.accent if dir > 0 else NotebookTheme.C.stamp
		var pts := PackedVector2Array([Vector2(w * 0.5, h * 0.15), Vector2(w * 0.92, h * 0.85), Vector2(w * 0.08, h * 0.85)]) if dir > 0 else PackedVector2Array([Vector2(w * 0.08, h * 0.15), Vector2(w * 0.92, h * 0.15), Vector2(w * 0.5, h * 0.85)])
		draw_colored_polygon(pts, col)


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
