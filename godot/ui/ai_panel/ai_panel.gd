class_name UiAiPanel
extends Control
## AI 패널(웹 판 #ai). 오른쪽.
## PC: 붙박이 종이, 처음에 펼침(머리의 단추로 접음). 폰: 서랍. 처음에 접혀 높음, 보통, 낮음의 개수만 보임.
## 줄마다 이름, 와 있음, 단계, 어려운 발길, 올 가능성 막대. 고른 이웃만 까닭 한 줄과 귀띔(칸 기호와 한 문장).
## 귀띔 셈은 무거워 Game.request_explain 으로 따로 돌림. 늦으면 "살펴보는 중".
## 길잡이(G1의 Game.request_plan): 학생 모델이 있는 구역(들녘)에서 고른 이웃 아래 단추 하나. 누를 때만 셈하고, 길이 있으면 이 창을 접고 시작함.
## 할 일 카드는 ui/tutorial/guide.gd, 밝은 칸과 손가락은 modes/tend/tend_plan.gd. 판을 스스로 고치지 않고 칠하는 것은 사람.
## 글과 막대는 plan_look.gd, 칠한 칸 짝짓기는 plan_steps.gd
## 깃듦 조건(GD-66, Sim.settle_need): 어려운 발길 줄의 편안함 막대 아래에 기호(그림과 채워지는 칸이나 점). 글은 누르면 말풍선(ai_need.gd).
## 글 줄인 꼴(brief. 가꾸는 화면과 같은 스위치 UiToolBar.compact_on): 고르지 않은 줄에는 문장이 없고 고른 줄에는 하나까지.
## 막대의 뜻과 길잡이의 설명은 한 겹 뒤(근거 창). 스위치를 끄면 1.0의 글 그대로

var ui: GameUi
var m: Dictionary
var tab: PanelContainer        # 접혔을 때(폰)와 접은 머리(PC)
var sheet: PanelContainer      # 펼친 판
var rows_box: VBoxContainer
var scroll: ScrollContainer
var basis_box: VBoxContainer
var _exp := {"sp": "", "key": "", "text": "", "busy": false}
## 길잡이: 청한 때의 열쇠(구역|이웃|판|돈), 기다리는 중인가(busy), 답(res). 시작하면 steps(PlanSteps), 카드에 쓰는 fill, cost, rose, done.
## 칠하는 동안 화면 틀을 다시 지어도 이어지게 화면의 상태(ui.state.plan)에 둠
var _plan: Dictionary:
	get:
		if not ui.state.has("plan"):
			ui.state.plan = {"key": "", "busy": false, "res": null}
		return ui.state.plan
	set(v):
		ui.state.plan = v
var _mg: Rect2
## 근거 창(따로 뜨는 시트. ai_basis.gd)
var basis: UiAiBasis
## 펼친 줄(고른 이웃). 창 높이가 바뀌어도 이 줄의 머리(이름, 올 가능성)가 보이게 다시 맞춤
var _sel_row: Control
## 시험, 찍기용: "모름" 뒤 문장(unknown, 배열)과 절충 한 줄(tradeoff)을 이 글로 바꿈. 비면 규칙의 글. 견본 글 자체는 ui/dev와 시험에만 둠
static var test_more := {}
## 열린 말풍선의 열쇠("need:crane"). 비면 닫힘. 창을 다시 그려도 그 단추가 남아 있으면 다시 엶
var _tip := ""
var tip_box: PanelContainer


## 글 줄인 꼴인가(가꾸는 화면의 칸 칩, 소식 줄과 같은 스위치 하나를 봄)
static func brief() -> bool:
	return UiToolBar.compact_on()


func setup(u: GameUi, metrics: Dictionary, mg: Rect2) -> void:
	ui = u
	m = metrics
	_mg = mg
	name = "AiPanel"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_FULL_RECT)
	Game.explain_ready.connect(_on_ready)
	Game.explain_busy.connect(_on_busy)
	if Game.has_signal("plan_ready"):
		Game.plan_ready.connect(_on_plan_ready)
	Bus.morning.connect(_plan_morning)
	Bus.land.connect(_plan_land)

	tab = PanelContainer.new()
	tab.name = "Tab"
	tab.theme_type_variation = "Card"
	tab.mouse_filter = Control.MOUSE_FILTER_STOP
	tab.gui_input.connect(_tab_input)
	tab.tooltip_text = "예보 펼치기"
	add_child(tab)

	sheet = PanelContainer.new()
	sheet.name = "Sheet"
	sheet.theme_type_variation = "Card"
	sheet.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(sheet)

	# 근거 창(3차 회의 민영): 다른 창들 위에 뜨게 화면 틀(ui.root)의 맨 끝에 붙임. 화면 틀을 다시 지으면 이 패널과 함께 새로 생김
	basis = UiAiBasis.new()
	basis.name = "AiBasis"
	basis.panel = self
	basis.setup(u, metrics, mg)
	_attach_basis.call_deferred()


## 패널이 지워질 때, 아직 화면 틀에 붙지 못한 근거 창도 지움(붙기 전에 화면 틀을 다시 지으면 나무 밖에 남아 끝날 때 새어 나왔음)
func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE and is_instance_valid(basis) and not basis.is_inside_tree():
		basis.free()


## 근거 창을 화면 틀에 붙임. 다시 짓기 전에 열려 있었으면 그 이웃으로 다시 엶
func _attach_basis() -> void:
	if not is_instance_valid(basis) or basis.is_inside_tree() or not is_instance_valid(ui):
		return
	if not is_inside_tree() or is_queued_for_deletion():
		basis.free()
		return
	var host: Node = ui.root if ui.root != null else get_parent()
	host.add_child(basis)
	if bool(ui.state.get("basis_open", false)):
		basis.show_for(str(ui.state.get("basis_sp", "")))


func _is_open() -> bool:
	return bool(ui.state.ai_open) if ui.is_phone() else bool(ui.state.ai_pc_open)


func _set_open(on: bool) -> void:
	if ui.is_phone():
		# 폰은 좁아 서랍을 하나만 펼침(소식을 접음)
		ui.state.ai_open = on
		if on:
			ui.state.news_open = false
	else:
		ui.state.ai_pc_open = on
	ui.refresh()


func _tab_input(e: InputEvent) -> void:
	if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
		_set_open(true)
		accept_event()


## 오른쪽 자리: 위 띠 아래부터 도구 칸 위까지
func _place(c: Control, w: float, full_h: bool) -> void:
	var vp := get_viewport_rect().size
	var top := _top_y()
	c.set_anchors_preset(Control.PRESET_TOP_LEFT)
	var sz := c.get_combined_minimum_size()
	var cw := w if w > 0 else sz.x
	var room := _bottom_y(cw) - top
	var h := room if full_h else minf(sz.y, room)
	c.size = Vector2(cw, h)
	c.position = Vector2(vp.x - _mg.size.x - c.size.x, top)


## 펼친 창의 너비. PC는 굴림 막대가 보이면 막대와 사이 띄움(테마 값)만큼 넓혀 줄들의 폭을 막대가 없을 때와 같게 함.
## 막대 폭만큼 글이 좁아지면 한 줄이 두 줄로 꺾이고 목록 끝이 밀려 잘리던 것(GD-15, PR 30 뒤). 폰은 판을 덜 덮게 그대로
## 한 번 넓히면 창을 다시 그릴 때(refresh)까지 그대로 둠. 넓혀서 막대가 사라졌다고 좁히면 다시 막대가 생겨 끝없이 오감
var _bar_room := 0.0


func _sheet_w() -> float:
	var w := float(m.ai_w)
	if w <= 0.0 or ui == null or ui.is_phone() or not is_instance_valid(scroll):
		return w
	var bar := scroll.get_v_scroll_bar()
	if _bar_room <= 0.0 and bar != null and bar.visible:
		_bar_room = bar.get_combined_minimum_size().x + float(scroll.get_theme_constant("scrollbar_v_separation"))
	return w + _bar_room


func _top_y() -> float:
	return _mg.position.y + float(m.top_h) + float(m.gap) * 1.5


## 창의 아래 끝이 닿아도 되는 곳. 도구 칸이 창 밑에 있으면 그 위까지, 띠를 접어 창 밑이 비면 안전 영역 위까지
func _bottom_y(w: float) -> float:
	var vp := get_viewport_rect().size
	var y := vp.y - _mg.size.y - float(m.gap)
	var t: Control = ui.tools if ui != null else null
	if t == null or not t.is_visible_in_tree() or t.size.y <= 0.0:
		# 도구 칸이 아직 자리를 잡기 전이면 펴진 띠의 몫을 비워 둠
		return vp.y - (_mg.size.y + float(m.btn) + float(m.gap) * 3.2) if t != null and t.visible else y
	var x0 := vp.x - _mg.size.x - w
	var tr := t.get_global_rect()
	if tr.end.x > x0 and tr.position.x < vp.x - _mg.size.x:
		y = minf(y, tr.position.y - float(m.gap))
	return y


func refresh() -> void:
	var zid := ui.zone_id()
	var z: Dictionary = Game.content.zone(zid)
	var n: Dictionary = Game.rules.counts(zid)
	var rows := _rows(zid, z, n)
	_sync_plan(zid, n)
	var open := _is_open()
	tab.visible = not open
	sheet.visible = open
	if not open:
		close_tip()
		_fill_tab(rows)
		_place(tab, 0, false)
		return
	_bar_room = 0.0
	_fill_sheet(zid, z, n, rows)
	if _tip != "":
		_retip.call_deferred()
	# 폰도 PC처럼 줄들의 높이에 맞춤(판을 덜 덮게). 폰의 너비(ai_w)는 판의 오른쪽 끝만 덮을 만큼 좁힘
	_place(sheet, _sheet_w(), false)
	# 줄바꿈 글의 높이는 너비가 정해진 뒤에야 맞음. 한 번 더 맞춤(판 아래가 비어 늘어나지 않게)
	_fit.call_deferred()


func _fit() -> void:
	if not is_inside_tree() or not is_instance_valid(ui) or ui.is_queued_for_deletion() or is_queued_for_deletion():
		return
	if not is_instance_valid(scroll) or not is_instance_valid(rows_box) or not is_instance_valid(sheet) or not sheet.visible:
		return
	var w := _sheet_w() if float(m.ai_w) > 0 else sheet.get_combined_minimum_size().x
	var avail := _bottom_y(w) - _top_y()
	scroll.custom_minimum_size.y = 0.0
	sheet.reset_size()
	var other := sheet.get_combined_minimum_size().y
	scroll.custom_minimum_size.y = clampf(rows_box.get_combined_minimum_size().y, 0.0, maxf(0.0, avail - other))
	_place(sheet, _sheet_w(), false)
	# 굴림 칸의 높이가 바뀌었으니 펼친 줄의 머리가 보이게 다시 맞춤
	if is_instance_valid(_sel_row) and _sel_row.is_inside_tree():
		_show_row(scroll, _sel_row)
	# 줄바꿈 글은 너비를 받은 뒤 높이를 다시 셈함. 줄의 높이가 바뀌면 한 번 더 맞춤(창이 도구 칸 뒤로 넘치지 않게)
	if not rows_box.minimum_size_changed.is_connected(_refit):
		rows_box.minimum_size_changed.connect(_refit)


var _refit_queued := false


func _refit() -> void:
	if _refit_queued:
		return
	_refit_queued = true
	(func():
		_refit_queued = false
		_fit()).call_deferred()


## 줄마다 셈(웹 판 aiPanel 의 for)
func _rows(zid: String, z: Dictionary, n: Dictionary) -> Array:
	var R: Rules = Game.rules
	var s: Dictionary = Game.state
	var Z: Dictionary = s.z[zid]
	var unk := R.unknown(zid, n)
	var out := []
	for sp in GameUi.shown_species(zid):
		var usp := not unk and R.unknown_sp(sp.id, n)
		var unc := not unk and not usp and R.uncertain_sp(sp.id, n)
		var silent := R.silent(sp.id) or unk or usp
		out.append({
			"id": sp.id, "name": sp.name, "tier": sp.tier, "stub": Num.truthy(sp.get("stub")),
			"silent": silent, "unc": unc, "usp": usp, "unk": unk,
			"L": R.level(R.score(sp.id, n)), "SL": R.level(R.stay_score(sp.id, n, zid)),
			"st": Game.sim.stage(sp.id), "here": Z.here.has(sp.id), "hw": _here_word(Z, sp),
			"c": float(s.comfort.get(sp.id, 0)),
			"need": Game.sim.settle_need(sp.id),
		})
	return out


## 웹 판 hereWord
func _here_word(Z: Dictionary, sp: Dictionary) -> String:
	var h = Z.here.get(sp.id)
	if h == null:
		return ""
	if Num.truthy(h.get("away")):
		return "자리를 비켰어요"
	if Num.truthy(sp.get("hidden")) and not Num.truthy(Game.state.rec.get(sp.id)):
		return "흔적만 있어요"
	if not (Game.sim.phase().id in sp.dayPart):
		return "지금은 보이지 않아요"
	return "지금 와 있어요"


func _counts(rows: Array) -> Array:
	var cnt := [0, 0, 0, 0]
	for r in rows:
		cnt[3 if r.silent else int(r.L)] += 1
	return cnt


## 접힌 꼴: "AI" 와 높음, 보통, 낮음(그리고 모름)의 개수
func _fill_tab(rows: Array) -> void:
	for c in tab.get_children():
		c.queue_free()
	var cnt := _counts(rows)
	var phone := ui.is_phone()
	var box: BoxContainer = UiKit.vbox(float(m.gap) * 0.5) if phone else UiKit.hbox(m.gap)
	tab.add_child(box)
	box.add_child(UiKit.label("예보", "Title"))
	for i in [2, 1, 0, 3]:
		if cnt[i] == 0:
			continue
		var h := UiKit.hbox(float(m.gap) * 0.4)
		h.add_child(UiKit.Meter.new(0 if i == 3 else i, i == 3, float(m.meter)))
		h.add_child(UiKit.label(str(cnt[i]), ""))
		box.add_child(h)
	tab.custom_minimum_size = Vector2(float(m.btn) * (1.1 if phone else 1.0), float(m.btn))


func _fill_sheet(zid: String, z: Dictionary, n: Dictionary, rows: Array) -> void:
	for c in sheet.get_children():
		sheet.remove_child(c)
		c.queue_free()
	var phone := ui.is_phone()
	var v := UiKit.vbox(float(m.gap) * 0.6)
	sheet.add_child(v)
	# 머리: AI 판단, 근거 도장, 접기
	var hd := UiKit.hbox(float(m.gap) * 0.6)
	v.add_child(hd)
	hd.add_child(UiKit.label("예보", "Title"))
	for k in _zone_basis(zid):
		var stp := UiKit.stamp(k, m)
		stp.name = "Stamp_" + str(k)
		hd.add_child(stp)
	var sp := Control.new()
	sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sp.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hd.add_child(sp)
	var close := UiKit.button("" if phone else "접기", "close" if phone else "", m, "Flat")
	close.name = "Fold"
	close.tooltip_text = "접기"
	close.pressed.connect(func(): _set_open(false))
	hd.add_child(close)
	if z.get("dilemma"):
		var d := UiKit.hbox(float(m.gap) * 0.5)
		d.add_child(UiKit.label("고민", "Note", NotebookTheme.C.stamp))
		var dl := UiKit.vbox(0.0)
		dl.add_child(UiKit.label(str(z.dilemma), "Small"))
		if str(z.get("aiDetail", "")) == "conflict":
			# 절충 귀띔(Rules.conflict)이 있는 구역(바닷가): 이웃 줄마다 말하지 않고 여기서 한 번만(3차 회의 9번)
			dl.add_child(UiKit.label("다 들어줄 수는 없어요.", "Small"))
		d.add_child(dl)
		v.add_child(d)

	scroll = ScrollContainer.new()
	scroll.name = "Scroll"
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.mouse_filter = Control.MOUSE_FILTER_PASS
	v.add_child(scroll)
	rows_box = UiKit.vbox(2)
	rows_box.name = "Rows"
	rows_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(rows_box)
	var sel: String = ui.state.sel_sp
	var ids: Array = rows.map(func(r): return r.id)
	if not (sel in ids):
		sel = ""
		ui.state.sel_sp = ""
	var sel_row: Control = null
	for r in rows:
		var rc := _row(r, r.id == sel, zid, z, n)
		rows_box.add_child(rc)
		if r.id == sel:
			sel_row = rc
	# 고른 줄이 서랍 아래로 잘리지 않게 그 줄까지 굴려 둠(손으로도 굴릴 수 있음)
	_sel_row = sel_row
	if sel_row != null:
		_show_row.call_deferred(scroll, sel_row)
	# 줄 안의 단추 위에 손가락을 대고 밀어도 굴림 칸이 밀리게(GD-46)
	UiKit.let_scroll(rows_box)
	# 근거 보기: 따로 뜨는 창(3차 회의 민영). 상자 안에서 펼치지 않음(작은 폰에서 상자가 눌리고 닫는 법이 분명하지 않았음)
	var bb := UiKit.button("까닭 보기", "", m, "Flat")
	bb.name = "Basis"
	bb.alignment = HORIZONTAL_ALIGNMENT_LEFT
	bb.tooltip_text = "예보가 무엇을 보고 나왔는지 따로 띄워 봐요"
	bb.pressed.connect(func(): open_basis(str(ui.state.sel_sp)))
	if phone:
		# 폰은 머리 줄의 접기 단추 앞에 둠(GD-67): 맨 아래 한 줄을 통째로 쓰면 글 줄인 칸 칩(기호 줄만큼 높음) 위에서
		# 굴림 칸이 고른 줄보다 짧아져 계획 설명이 잘렸음(test_ui_ai_plan_note)
		bb.alignment = HORIZONTAL_ALIGNMENT_CENTER
		hd.add_child(bb)
		hd.move_child(bb, close.get_index())
	else:
		v.add_child(bb)
	# 줄들의 높이에 맞추되 화면을 넘지 않게(넘으면 굴림)
	var want := rows_box.get_combined_minimum_size().y
	scroll.custom_minimum_size.y = 0.0
	if not phone:
		# PC: 고른 줄(귀띔과 계획)이 길어도 판이 도구 칸까지 내려가지 않게 굴림 칸의 높이를 남는 자리로 자름
		var vp := get_viewport_rect().size
		var avail := vp.y - (_mg.position.y + float(m.top_h) + float(m.gap) * 1.5) - (_mg.size.y + float(m.btn) + float(m.gap) * 3.2)
		var other := sheet.get_combined_minimum_size().y
		scroll.custom_minimum_size.y = clampf(want, 0.0, maxf(float(m.btn) * 2.0, avail - other))


func _row(r: Dictionary, on: bool, zid: String, z: Dictionary, n: Dictionary) -> Control:
	var pc := PanelContainer.new()
	pc.name = "Row_" + str(r.id)
	pc.theme_type_variation = "RowOn" if on else "Row"
	# 누름을 넘겨 굴림 칸이 밀리게 하고(PASS), 고르기는 손을 뗄 때(GD-46, 3차 회의 준형 6번, 민영).
	# 대는 순간 고르면 목록을 밀려던 손가락이 펼친 줄을 접었음
	pc.mouse_filter = Control.MOUSE_FILTER_PASS
	pc.custom_minimum_size.y = float(m.btn) if not on else 0.0
	var id: String = r.id
	pc.gui_input.connect(func(e): _row_input(e, id, pc))
	var v := UiKit.vbox(float(m.gap) * 0.4)
	pc.add_child(v)
	var l1 := UiKit.hbox(float(m.gap) * 0.5)
	l1.custom_minimum_size.y = float(m.btn) * 0.8
	v.add_child(l1)
	if r.here:
		var here: bool = r.hw == "지금 와 있어요"
		var eye := UiKit.icon("eye", float(m.icon) * 0.8, NotebookTheme.C.ink if here else NotebookTheme.C.stg_off)
		eye.tooltip_text = r.hw
		eye.name = "Here"
		l1.add_child(eye)
	var nm := UiKit.label(str(r.name), "")
	nm.add_theme_font_override("font", NotebookTheme.font("title"))
	nm.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l1.add_child(nm)
	if int(r.st) > 0:
		l1.add_child(UiKit.Stage.new(int(r.st), UiKit.stage_state(id, int(r.st)), float(m.stg)))
	if r.tier == "hard":
		var pk := UiKit.icon("peak", float(m.icon) * 0.7, NotebookTheme.C.ink_2)
		pk.name = "Hard"
		pk.tooltip_text = str(Game.content.words.TIER.hard) + ": " + str(Game.content.words.TIER_LINE.hard)
		l1.add_child(pk)
	var sp := Control.new()
	sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sp.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l1.add_child(sp)
	UiLandMark.add_to(l1, r)
	var mt := UiKit.Meter.new(int(r.L), bool(r.silent), float(m.meter))
	mt.name = "Meter"
	mt.tooltip_text = "예보: " + ("아직 모름" if r.silent else str(Game.content.words.LV[int(r.L)]))
	l1.add_child(mt)
	# 편안함 막대(GD-63): 만난 뒤부터 깃들기 전까지만 보임. 눈금이 머묾, 오른쪽 끝이 깃듦.
	# 이름 줄과 한 묶음(Head)으로 첫 칸에 둠: 줄의 둘째 칸은 그대로 "할 것 한 문장"
	if int(r.st) >= 1 and int(r.st) < 3:
		var head := UiKit.vbox(float(m.gap) * 0.25)
		head.name = "Head"
		v.remove_child(l1)
		v.add_child(head)
		head.add_child(l1)
		var cf := UiKit.Comfort.new(float(r.get("c", 0.0)), float(Game.cfg.comfort.stay), float(Game.cfg.comfort.settle), int(r.st), maxf(8.0, float(m.gap)))
		cf.name = "Comfort"
		head.add_child(cf)
		if brief():
			# 글 줄인 꼴: 막대의 뜻은 한 겹 뒤(PC는 올려놓으면, 폰은 근거 창)
			cf.mouse_filter = Control.MOUSE_FILTER_PASS
			cf.tooltip_text = COMFORT_CAP
		elif on:
			var cap := UiKit.label(COMFORT_CAP, "Small")
			cap.name = "ComfortCap"
			head.add_child(cap)
		# 깃듦 조건(GD-66): 기호만. 조건 글과 근거 한 줄은 누르면 말풍선. 도감에 깃듦을 적은 뒤에는 두지 않음
		var nd: Dictionary = r.get("need", {})
		if not nd.is_empty() and not bool(nd.done):
			var nb := UiAiNeed.row(nd, m)
			_tip_anchor(nb, "need:" + id, UiAiNeed.tip_lines(nd))
			head.add_child(nb)
	if not on:
		return pc
	# 고른 줄: 할 것 한 문장(귀띔이나 까닭), 계획. 올 가능성과 머묾의 낱말, 근거 도장, 까닭, 기여표, 모름의 까닭, 절충은
	# 근거 창으로(3차 회의 민영: 한 줄에 같은 뜻이 여러 번). 이름 줄의 기호(단계, 어려운 발길, 막대)가 한 번씩만 말함
	v.add_child(_explain(r, zid, z, n))
	return pc


## 편안함 막대의 뜻
const COMFORT_CAP := "편안함 · 눈금은 머묾, 끝은 깃듦"


## 줄을 누른 자리와 그때의 굴림. 손을 뗄 때 거의 안 움직였으면 고름
var _tap := {"id": "", "at": Vector2.ZERO, "scroll": 0}


func _row_input(e: InputEvent, id: String, pc: Control) -> void:
	if not (e is InputEventMouseButton) or e.button_index != MOUSE_BUTTON_LEFT:
		return
	if e.pressed:
		# 줄 안의 단추(길잡이 등)를 누른 것은 그 단추의 일
		var h := get_viewport().gui_get_hovered_control()
		var on_button := false
		while h != null and h != pc:
			if h is BaseButton:
				on_button = true
				break
			h = h.get_parent() as Control
		_tap = {"id": "" if on_button else id, "at": e.global_position, "scroll": scroll.scroll_vertical if is_instance_valid(scroll) else 0}
		return
	var was: Dictionary = _tap
	_tap = {"id": "", "at": Vector2.ZERO, "scroll": 0}
	if str(was.id) != id:
		return
	if (e.global_position as Vector2).distance_to(was.at) > tap_slop() or (is_instance_valid(scroll) and absi(scroll.scroll_vertical - int(was.scroll)) > 2):
		return
	pc.accept_event()
	_pick(id)


## 누른 것으로 칠 만큼 덜 움직인 거리(설계 화소)
func tap_slop() -> float:
	return float(m.gap) * 1.5


func _show_row(sc: ScrollContainer, row: Control) -> void:
	if not is_instance_valid(sc) or not is_instance_valid(row) or not sc.is_inside_tree():
		return
	# 한 장면 뒤에(자리가 잡힌 뒤) 굴림. 그사이 판이 사라지면 부르지 않음(await 대신 미룬 부름)
	_show_row_later.call_deferred(sc, row)


func _show_row_later(sc: ScrollContainer, row: Control) -> void:
	if is_instance_valid(sc) and is_instance_valid(row) and sc.is_inside_tree() and row.is_inside_tree():
		sc.scroll_vertical = row_scroll(sc.scroll_vertical, row.position.y, row.size.y, sc.size.y)


## 펼친 줄을 보이게 할 굴림 자리. 줄이 보이는 칸에 다 들어가면 줄 전체가 보이게(가장 덜 움직임),
## 칸보다 길면 줄의 위(이름과 올 가능성)에 맞춤. 아래는 손으로 굴려 봄(12월 9일 폰: 긴 "모름" 글과 계획 답에서 이름이 위로 잘렸음)
static func row_scroll(now: float, top: float, h: float, view: float) -> int:
	if view <= 0.0:
		return int(now)
	if h >= view or top < now:
		return int(top)
	if top + h > now + view:
		return int(top + h - view)
	return int(now)


func _pick(id: String) -> void:
	ui.state.sel_sp = "" if ui.state.sel_sp == id else id
	ui.state.ai_more = false
	close_tip()
	Bus.ai_pick.emit(id)
	refresh()


## 근거의 갈래: 구역(웹 판 zoneBasis)
func _zone_basis(zid: String) -> Array:
	if zid == "field" and Game.rules.fm != null:
		return ["model"]
	if Game.rules.model(zid) != null:
		# 모델이 있는 다른 구역: 종마다의 갈래를 모음(모델과 문헌 규칙, 또는 문헌 규칙)(GD-57)
		var out := []
		for sp in Game.content.zone(zid).species:
			if not sp.stub:
				for b in _sp_basis(sp.id, zid):
					if not b in out:
						out.append(b)
		return out if out.size() > 0 else ["temp"]
	return ["temp"]


## 근거의 갈래: 종(웹 판 comeBasis). 두루미는 모델과 문헌 규칙
func _sp_basis(id: String, zid: String) -> Array:
	if zid == "field" and Game.rules.fm != null and Game.rules.is_f(id):
		var b: Dictionary = Game.rules.fm.basis_of(id)
		return ["model", "literature"] if str(b.come).contains("문헌") else ["model"]
	if Game.rules.is_m(id):
		return ["model", "literature"]  # 땅은 모델, 땅 짝이 없는 칸은 문헌 규칙(Rules.lit_part)
	return [Game.rules.basis_kind(id)]


## "모름"이 한 가지 땅에 치우쳐서인가(다른 땅을 섞으면 풀리는 판). 들녘 밖의 모름은 늘 한 땅이 열에 여섯을 넘은 것(Rules.unknown).
## 들녘은 모델이 정하므로 까닭이 여럿임: 가장 많은 땅이 절반을 넘고, 나머지에 습지, 갈대밭이나 비닐하우스가 많지 않을 때만.
## 그 둘이 많으면 가장 많은 땅을 섞어도 모름이 남는 판이 있음
static func one_land(zid: String, n: Dictionary) -> bool:
	if zid != "field":
		return true
	var cells := float(Num.or_(n, "cells", 37.0))
	var top := ""
	for t in Game.content.zone(zid).paintTiles:
		if top == "" or Rules.g(n, t.id) > Rules.g(n, top):
			top = str(t.id)
	var wet := 0.0
	for id in ["marsh", "reedbed"]:
		if id != top:
			wet += Rules.g(n, id)
	return Rules.g(n, top) > cells * 0.5 and wet <= cells * 0.1 and Rules.g(n, "greenhouse") <= cells * 0.1


## 까닭 한 줄(웹 판 row p). 상자에서는 할 것이 없을 때만, 근거 창에서는 늘 보임
func _why_of(r: Dictionary, id: String, n: Dictionary) -> String:
	if r.unk or r.usp:
		return "이런 땅은 본 적이 없어요." + (" 다른 땅도 섞어 보세요." if one_land(ui.zone_id(), n) else "")
	if r.silent:
		return "아직 이야기가 없어요." if r.stub else "관찰 기록이 없어서 예보가 아직 몰라요."
	return Game.rules.why(id, n)


## 귀띔(무엇을 몇 칸). 고른 이웃에게 칸 수를 말하는 구역에서, 올 가능성이 높음이 아니면
func _hint_of(r: Dictionary, z: Dictionary, n: Dictionary, zid: String):
	var R: Rules = Game.rules
	var id: String = r.id
	var detail: String = str(z.aiDetail)
	if Num.truthy(Game.state.traceRec.get(id)):
		detail = "lack" if detail == "unknown" else "count"
	if not R.silent(id) and not r.usp and not r.unk and int(r.L) < 2 and detail == "count":
		return R.hint(id, n, zid)
	return null


## 고른 이웃의 할 것 한 문장(귀띔 칩과 글, 또는 까닭)과 계획. 무거운 셈은 따로 돌리고 그동안 "살펴보는 중".
## 한 줄에 같은 뜻을 두 번 말하지 않음: 단계, 어려운 발길, 올 가능성은 이름 줄의 기호가 말하고, 나머지 근거는 근거 창에(3차 회의 민영)
func _explain(r: Dictionary, zid: String, z: Dictionary, n: Dictionary) -> Control:
	var box := UiKit.vbox(float(m.gap) * 0.4)
	var id: String = r.id
	var key := zid + "|" + id + "|" + Rules.n_key(n)
	if _exp.key != key:
		_exp = {"sp": id, "key": key, "text": "", "busy": true}
		Game.request_explain.call_deferred(zid, id)
	if _exp.busy:
		var b := UiKit.label("살펴보는 중", "Note", NotebookTheme.C.ink_2)
		b.name = "Busy"
		box.add_child(b)
		return box
	var R: Rules = Game.rules
	var sp: Dictionary = Game.content.sp[id]
	var L := int(r.L)
	var LV: Array = Game.content.words.LV
	var known: bool = not (r.unk or r.usp or r.silent)
	var hh = _hint_of(r, z, n, zid)
	var row: BoxContainer = UiKit.hbox(float(m.gap) * 0.6)
	var chip: Button = null
	if hh != null:
		chip = _chip(zid, z, hh)
		# 칩과 글이 한 줄에 안 들어가면(좁은 폰) 글을 칩 아래로 내림
		if _hint_room() - chip.get_combined_minimum_size().x - float(m.gap) * 0.6 < float(m.body) * 7.0:
			row = UiKit.vbox(float(m.gap) * 0.4)
			chip.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		row.add_child(chip)
		row.add_child(_hint_text(Text.josa(str(sp.name), "이/가") + " '" + str(LV[mini(2, int(hh.L) + 1)]) + "'으로 올라요"))
	elif L == 2 and known and bool(Game.sim.settle_need(id).get("wait", false)):
		# 편안함은 다 찼고 깃듦 조건만 남음: 돌봄을 권하지 않음. 글 줄인 꼴은 이름 줄 아래의 기호가 말하고, 글 꼴은 조건을 한 줄로
		if not brief():
			var t := _hint_text("깃들려면 " + UiAiNeed.line(Game.sim.settle_need(id)))
			t.name = "NeedSay"
			row.add_child(t)
	elif L == 2 and known:
		row.add_child(_hint_text("머물게 하려면 돌봄을 놓아 보세요."))
	elif known and L < 2 and plan_available(zid, id):
		# 한 종류 칸 몇 개로는 안 될 때(규칙의 글은 "칸 몇 개로는 부족해요"). 잘라 말하지 않고 계획으로 이끎
		var t := _hint_text(UiPlanLook.WHY)
		t.name = "HintToPlan"
		row.add_child(t)
	else:
		# 모름이거나, 칸 수를 말하지 않는 구역(냇가, 숲, 바닷가): 까닭 한 줄. 그 뒤의 설명(절충 등)은 근거 창에
		# 글 줄인 꼴: 까닭이 여러 문장이면 첫 문장만(나머지는 까닭 창에 그대로 있음).
		# 모름일 때의 "다른 땅도 섞어 보세요."는 할 일이라 줄이지 않음(GD-46의 test_ui_ai_row_head.gd가 봄)
		var why := _why_of(r, id, n)
		var t := _hint_text(first_sentence(why) if brief() and not (r.unk or r.usp) else why)
		t.name = "Say"
		row.add_child(t)
	row.name = "Hint"
	row.visible = row.get_child_count() > 0
	box.add_child(row)
	# 길잡이(학생 모델이 있는 구역의 일곱 종만). 냇가, 숲, 바닷가는 자리도 없음(지금의 귀띔만)
	# "모름"(본 적 없는 땅, 기록 없음)일 때는 길도 말할 수 없고, 이미 높음이면 찾을 것이 없으니 두지 않음(하는 중에는 둠).
	# 첫 아침 안내가 도는 동안에도 두지 않음(짚어 주는 것은 한 번에 하나만)
	if plan_available(zid, id) and (known and L < 2 or _plan.res != null) and not (ui.tutorial != null and ui.tutorial.active()):
		var pb := _plan_box(r, zid)
		box.add_child(pb)
		# 귀띔 칩과 단추는 위아래로 놓이니 폭을 긴 쪽에 맞춤(12월 9일 폰: 각자 글 길이만큼이라 어긋나 보였음)
		var go: Control = pb.find_child("PlanGo", true, false)
		if chip != null and go != null:
			_same_width.call_deferred(chip, go)
		if brief() and _plan.res != null and not Num.truthy(_plan.res.get("ok")):
			# 글 줄인 꼴: 길이 없다는 한 문장이 귀띔의 글을 대신함(문장은 하나까지). 칩은 남김
			for c in row.get_children():
				if c is Label:
					c.visible = false
			row.visible = chip != null
	return box


# ---------------------------------------------------------------- 점수 기여표

## 펼친 이웃의 기여표(Game.contrib). explain_ready 뒤라 기억한 답이 옴. 모름이거나 들녘 일곱 종이 아니면 {}
static func contrib_of(zid: String, id: String, r: Dictionary) -> Dictionary:
	if zid != "field" or bool(r.get("unk", false)) or bool(r.get("usp", false)) or bool(r.get("silent", false)):
		return {}
	if not Game.has_method("contrib") or Game.rules == null or Game.rules.fm == null or not Game.rules.is_f(id):
		return {}
	var c: Dictionary = Game.contrib(zid, id)
	return c if bool(c.get("shown", false)) else {}


## "자세히" 안의 기여표: 밖에 못 둔 줄, 땅마다 막대(숫자 없이 길이와 방향), 끝의 한 줄
func _contrib_detail(rest: Array, bars: Array, note: String) -> Control:
	var v := UiKit.vbox(float(m.gap) * 0.3)
	v.name = "ContribDetail"
	for l in rest:
		v.add_child(UiKit.para(str(l), "Small"))
	if not bars.is_empty():
		var grid := GridContainer.new()
		grid.name = "ContribBars"
		grid.columns = 3
		grid.add_theme_constant_override("h_separation", int(float(m.gap) * 0.6))
		grid.add_theme_constant_override("v_separation", int(float(m.gap) * 0.3))
		for b in bars:
			var up := str(b.dir) == "up"
			var col: Color = NotebookTheme.C.link if up else NotebookTheme.C.stamp
			var nm := UiKit.hbox(float(m.gap) * 0.6)
			nm.name = "Bar_" + str(b.name)
			nm.add_child(UiKit.label(str(b.name) + (" 늘어" if str(b.change) == "more" else " 줄어"), "Small"))
			# 문헌 방향이 있는 땅: 작은 글로(근거 도장은 폭이 커서 폰에서 막대를 밀어냄)
			if bool(b.get("lit", false)):
				var lt := UiKit.label("연구", "Small", NotebookTheme.C.b_lit)
				lt.name = "Lit"
				lt.tooltip_text = "겨울 철새를 조사한 연구와 같은 쪽으로 봐요"
				nm.add_child(lt)
			grid.add_child(nm)
			var bar := ContribBar.new(up, float(b.len), col, float(m.small))
			bar.name = "Len_" + str(b.name)
			bar.tooltip_text = str(b.name) + (" 늘어 " if str(b.change) == "more" else " 줄어 ") + ("올렸어요" if up else "내렸어요")
			grid.add_child(bar)
			# 색만으로 가르지 않게 글로도
			var dl := UiKit.label("올림" if up else "내림", "Small", col)
			dl.name = "Dir_" + str(b.name)
			grid.add_child(dl)
		v.add_child(grid)
	if note != "":
		var nl := UiKit.para(note, "Small")
		nl.name = "ContribNote"
		v.add_child(nl)
	return v


## 가운데에서 갈라지는 막대: 올림은 오른쪽으로, 내림은 왼쪽으로(끝에 화살촉). 길이 len(0~1)만 보이고 숫자는 없음
class ContribBar:
	extends Control
	var up := true
	var amount := 0.0
	var col := Color.BLACK

	func _init(is_up: bool, length: float, c: Color, s: float) -> void:
		up = is_up
		amount = clampf(length, 0.0, 1.0)
		col = c
		custom_minimum_size = Vector2(s * 6.0, s * 0.9)
		size_flags_horizontal = Control.SIZE_EXPAND_FILL
		size_flags_vertical = Control.SIZE_SHRINK_CENTER
		mouse_filter = Control.MOUSE_FILTER_PASS

	func _draw() -> void:
		var C := NotebookTheme.C
		var w := size.x
		var h := size.y
		var mid := w * 0.5
		var th := maxf(1.0, h * 0.08)
		draw_line(Vector2(0, h * 0.5), Vector2(w, h * 0.5), C.line, th)
		draw_line(Vector2(mid, h * 0.1), Vector2(mid, h * 0.9), C.ink_2, th)
		var lw := maxf(h * 0.3, amount * (mid - h * 0.4))
		var bh := h * 0.56
		var y := (h - bh) * 0.5
		var r := Rect2(mid, y, lw, bh) if up else Rect2(mid - lw, y, lw, bh)
		draw_rect(r, col)
		# 끝에 화살촉(모양으로도 방향을 보임)
		var tip := r.end.x if up else r.position.x
		var d := h * 0.4 if up else -h * 0.4
		draw_colored_polygon(PackedVector2Array([Vector2(tip, h * 0.1), Vector2(tip + d, h * 0.5), Vector2(tip, h * 0.9)]), col)


# ---------------------------------------------------------------- 길잡이

## 이 구역, 이 이웃에 길을 물을 수 있는가(Game.request_plan 이 no_model 을 곧바로 돌려주는 경우는 단추를 두지 않음)
static func plan_available(zid: String, id: String) -> bool:
	return Game.has_method("request_plan") and Game.rules != null and Game.rules.fm != null and zid == "field" and Game.rules.is_f(id) \
		and not Num.truthy(Game.content.sp[id].get("stub"))


func _plan_key(zid: String, id: String, n: Dictionary) -> String:
	return zid + "|" + id + "|" + Rules.n_key(n) + "|" + Num.js_str(Game.state.money) + "|" + str(GuideSteps.count(Game.state))


## 판 위의 밝은 칸과 손가락(가꾸는 화면). 없으면 null
func _board() -> TendPlan:
	var t = ui.tend_node()
	return t.plan if t != null and t.get("plan") is TendPlan else null


## 길잡이를 걷음(닫기, 다른 이웃을 고름, 새 판. 안내가 처음부터 다시 보일 때도 부름)
func drop_plan() -> void:
	if bool(_plan.get("done", false)):
		GuideSteps.finish(Game.state, (_plan.steps as PlanSteps).sp)
		Game.store.save()
	_plan = {"key": "", "busy": false, "res": null}
	_sync_board()


## 카드의 닫기, 또는 다 하고 저절로 닫힘. 칠한 것은 그대로 두고, PC는 접어 둔 예보 창을 다시 폄(폰은 판을 가리지 않게 접은 채)
func close_guide() -> void:
	if bool(_plan.get("was_open", false)) and not ui.is_phone():
		ui.state.ai_pc_open = true
	drop_plan()
	ui.refresh()


## 창을 다시 그리기 전에: 칠한 칸을 답에 맞추고, 낡은 답을 걷고, 카드와 판 위를 지금 것으로 맞춤
func _sync_plan(zid: String, n: Dictionary) -> void:
	var p := _plan
	var id := str(ui.state.sel_sp)
	var steps: PlanSteps = p.get("steps")
	if steps != null and (steps.zone != zid or steps.sp != id):
		drop_plan()
	elif steps != null:
		var was := steps.done_count()
		if steps.update(Game.state.z[zid].tiles):
			_follow(steps, n, steps.done_count() != was)
		_sync_board()
	elif p.key != "" and p.key != _plan_key(zid, id, n):
		drop_plan()
	elif p.res != null and Num.truthy(p.res.get("ok")):
		steps = PlanSteps.new(zid, id, p.res, Game.state.z[zid].tiles, _cell_rate)
		p.steps = steps
		_follow(steps, n, true)
		_sync_board()
	if ui.guide != null:
		ui.guide.refresh()


## 판이 바뀐 뒤의 길잡이: 막대, 남은 돈, 다 했는가, 다음 칸의 도구
func _follow(steps: PlanSteps, n: Dictionary, moved: bool) -> void:
	var p := _plan
	var id := steps.sp
	var spd: Dictionary = steps.res.species.get(id, {})
	var before := int(spd.get("before", 0))
	var now: int = Game.rules.level(Game.rules.score(id, n))
	var then: int = Game.rules.level(Game.rules.score(id, steps.counts_after(n)))
	var fin := steps.finished()
	if not fin and (steps.lost() or then < int(spd.get("after", then))):
		# 답을 밖에서 받은 구역(start_guide)은 다시 물을 데가 없어 걷음
		if not plan_available(steps.zone, id):
			drop_plan()
			return
		# 그사이 다른 칸을 칠해 이 길로는 안 됨. 지금 판에서 다시 찾음
		p.erase("steps")
		p.again = true
		_ask_plan(steps.zone, id)
		return
	var k := float(steps.done_count()) / maxf(1.0, steps.slots.size())
	p.fill = float(now) if fin else minf(maxf(float(now), before + k * (then - before)), maxf(float(now), then - 0.1))
	p.cost = _cost_left(steps)
	p.rose = now > before
	p.done = fin
	p.done_t = 0.0
	if not moved:
		return
	var t = ui.tend_node()
	if t == null:
		return
	if fin:
		# 다 한 뒤 무심코 누른 칸이 칠해지지 않게 도구를 내려놓음
		t.set_tool_dict({})
		return
	var to: String = steps.open_slots()[0].to
	if t.tool_kind() != "tile" or t.tool_id != to:
		ui.state.tab = "tile"
		t.set_tool_dict({"t": "tile", "id": to})
		ui.tools.flash.call_deferred("Chip_" + to)


func _sync_board() -> void:
	var b := _board()
	if b != null:
		b.show_steps(null if bool(_plan.get("done", false)) else _plan.get("steps"))


## 짚을 칸의 점수: 화면 안이고 창과 카드에 가리지 않는 칸, 이웃이 앉지 않았고 놓인 것이 없는 칸을 먼저
func _cell_rate(k: String) -> float:
	var t = ui.tend_node()
	var Z: Dictionary = Game.state.z[ui.zone_id()]
	var v := 0.0
	if not Z.items.get(k, {}).is_empty() or Z.decor.has(k):
		v -= 2.0
	if t == null or not t.is_inside_tree():
		return v
	if t.neighbour_at(k) != "":
		v -= 4.0
	var at: Vector2 = t.cell_screen_pos(k)
	var half := float(m.btn) * 0.6
	if not get_viewport_rect().grow(-half).has_point(at):
		return v - 10.0
	var boxes: Array = []
	if ui.guide != null:
		boxes.append(ui.guide.rect())
	for c in [sheet if _is_open() else tab, ui.tools, ui.top, ui.news]:
		if c != null and is_instance_valid(c) and c.is_visible_in_tree():
			boxes.append(c.get_global_rect())
	for box in boxes:
		if box.size.y < get_viewport_rect().size.y * 0.9 and box.grow(half).has_point(at):
			return v - 8.0
	# 나무에 가리지 않게 숲 곁은 덜, 화면 앞쪽을 조금 더
	for nk in Hex.neighbors(k):
		if Z.tiles.get(nk, "") == "wood":
			v -= 0.25
	return v + at.y / get_viewport_rect().size.y * 0.8


func _plan_morning() -> void:
	# 하룻밤이 지나면 걷음. 발자국 하나는 그날까지임
	if is_inside_tree() and _plan.get("steps") != null:
		drop_plan()


## 판 전체가 바뀌면(새로 하기, 땅 넓히기, 해 넘김) 앞의 답은 맞지 않음
func _plan_land(_z: String, _k: PackedStringArray, all: bool) -> void:
	if all and is_inside_tree() and _plan.key != "":
		drop_plan()


## 단추 하나. 길이 없으면 그 자리에 까닭 한 줄
func _plan_box(r: Dictionary, zid: String) -> Control:
	var id: String = r.id
	var box := UiKit.vbox(float(m.gap) * 0.4)
	box.name = "Plan"
	if _plan.res != null and not Num.truthy(_plan.res.get("ok")):
		var out := UiKit.hbox(float(m.gap) * 0.6)
		out.name = "PlanAnswer"
		out.custom_minimum_size.y = float(m.btn)
		box.add_child(out)
		var ic := UiKit.icon("coin" if str(_plan.res.reason) == "money" else "track", float(m.icon) * 0.85, NotebookTheme.C.ink_2)
		ic.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		out.add_child(ic)
		var l := UiKit.para(UiPlanLook.fail_line(_plan.res), "")
		l.name = "PlanLine0"
		l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		out.add_child(l)
		if str(_plan.res.reason) == "no_step":
			var w := UiKit.button(UiPlanLook.WALK, "walk", m, "Primary")
			w.name = "GuideWalk"
			w.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
			w.pressed.connect(func(): Game.set_mode(Game.MODE_WALK))
			box.add_child(w)
		return box
	# 앞의 발자국 기호와 수는 가진 발자국. 오늘 이미 연 이웃이면 또 쓰지 않으니 수 대신 "이어 하기"
	var free := GuideSteps.opened(Game.state, id)
	var can := GuideSteps.can_open(Game.state, id) or _gift()
	var word := UiPlanLook.FINDING if _plan.busy else (UiPlanLook.AGAIN if free else str(GuideSteps.count(Game.state)) + "  " + UiPlanLook.GO)
	var go := UiKit.button(word, "track", m, "Primary" if can else "")
	if not can:
		go.modulate.a = 0.62
	go.name = "PlanBusy" if _plan.busy else "PlanGo"
	go.disabled = _plan.busy
	go.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	go.tooltip_text = Text.josa(str(r.name), "이/가") + " 오기 좋게 바꿀 칸을 땅 위에서 하나씩 짚어 줘요" + ("" if free else "\n발자국 " + Num.js_str(GuideSteps.cfg().cost) + "개를 써요")
	go.pressed.connect(func(): _ask_plan(zid, id))
	box.add_child(go)
	return box


## 남은 칸을 칠하는 데 드는 돈
func _cost_left(steps: PlanSteps) -> float:
	var c := 0.0
	for s in steps.open_slots():
		c += Game.sim.tile_cost(steps.zone, s.to) - TendText.refund_at(steps.zone, s.cell)
	return c


## 글의 첫 문장(마침표와 그 뒤의 빈칸까지가 한 문장). 한 문장이면 그대로
static func first_sentence(text: String) -> String:
	var i := text.find(". ")
	return text if i < 0 else text.substr(0, i + 1)


## 두 단추의 폭을 긴 쪽에 맞춤. 글의 넓이는 테마를 받은 뒤(창에 붙은 뒤)에야 알 수 있어 미뤄 부름
func _same_width(a: Control, b: Control) -> void:
	if not is_instance_valid(a) or not is_instance_valid(b) or not a.is_inside_tree() or not b.is_inside_tree():
		return
	a.custom_minimum_size.x = 0.0
	b.custom_minimum_size.x = 0.0
	var w := maxf(maxf(a.get_combined_minimum_size().x, b.get_combined_minimum_size().x), float(m.btn))
	a.custom_minimum_size.x = w
	b.custom_minimum_size.x = w


## 처음 해 보는 "길잡이" 해 보기에서 발자국이 없으면 한 번은 그냥 엶
func _gift() -> bool:
	return ui.lessons != null and ui.lessons.guide_gift()


## 길잡이 단추. 이미 하는 중이면(예보를 다시 펼쳐 누름) 창만 접음
func _ask_plan(zid: String, id: String) -> void:
	var p := _plan
	var steps: PlanSteps = p.get("steps")
	var n: Dictionary = Game.rules.counts(zid)
	if steps != null and steps.sp == id and not steps.lost() and _is_open():
		_fold()
		ui.refresh()
		return
	# 하던 길잡이가 다시 찾는 것(_follow)이면 또 쓰지 않음
	var again := bool(p.get("again", false))
	if not again and not GuideSteps.can_open(Game.state, id) and not _gift():
		_plan = {"key": _plan_key(zid, id, n), "busy": false, "res": {"ok": false, "reason": "no_step"}}
		refresh()
		return
	_plan = {"key": _plan_key(zid, id, n), "again": again, "busy": true, "res": null, "k": Planner.K_DEFAULT, "best": null, "was_open": bool(p.get("was_open", false)) or _is_open()}
	refresh.call_deferred()
	Game.request_plan.call_deferred(zid, [id], Planner.K_DEFAULT)


## 답이 옴. 세 칸으로 막대가 오르는 길이 없으면 넷, 다섯으로 스스로 넓힘
func _on_plan_ready(zid: String, ids: Array, result: Dictionary) -> void:
	if _plan.key == "" or not _plan.busy or ids.size() != 1 or not is_inside_tree():
		return
	var id := str(ids[0])
	var n: Dictionary = Game.rules.counts(zid)
	# 답은 청한 때의 판에 대한 것. 그사이 판이나 돈이 바뀌었으면 버림(단추가 다시 보임)
	if _plan.key != _plan_key(zid, id, n) or int(result.get("budget", 0)) != int(_plan.k):
		return
	var ok := Num.truthy(result.get("ok"))
	if ok and Num.truthy(result.get("up")):
		_start(result)
		return
	# 오르는 길이 끝내 없으면 그 가운데 점수가 가장 많이 오르는 것(같으면 칸이 적은 것)
	if ok and (_plan.best == null or float(result.species[id].score_after) > float(_plan.best.species[id].score_after) + 1e-9):
		_plan.best = result
	if int(_plan.k) < Planner.K_MAX and (ok or str(result.reason) in [Planner.NO_GAIN, Planner.NO_VALID]):
		_plan.k = int(_plan.k) + 1
		Game.request_plan.call_deferred(zid, [id], int(_plan.k))
		return
	var lack := _lack(zid, id, n) if ok or str(result.reason) in [Planner.NO_GAIN, Planner.NO_VALID] else 0.0
	if lack > 0.0:
		_no_way({"ok": false, "reason": "money", "lack": lack})
	elif _plan.best != null:
		_start(_plan.best)
	else:
		_no_way(result)


## 돈만 더 있으면 세 칸으로 오르는 길이 있는가. 있으면 모자란 돈 가운데 가장 적은 것(돈이 많을수록 닿는 판이 늘기만 하므로 반씩 좁힘)
func _lack(zid: String, id: String, n: Dictionary) -> float:
	var spend: Dictionary = Game.plan_spend(zid)
	var have := float(spend.money)
	var top := ceilf(Planner.K_DEFAULT * float(spend.cost.values().max()) - have)
	if top <= 0.0 or not _rises(id, n, spend, have + top):
		return 0.0
	var lo := 0.0
	while top - lo > 1.0:
		var mid := floorf((lo + top) * 0.5)
		if _rises(id, n, spend, have + mid):
			top = mid
		else:
			lo = mid
	return top


func _rises(id: String, n: Dictionary, spend: Dictionary, money: float) -> bool:
	var sp := spend.duplicate()
	sp.money = money
	var res: Dictionary = Game.planner.plan(n, [id], Planner.K_DEFAULT, Planner.MAX_TRY, sp, Game.plan_lit())
	return Num.truthy(res.ok) and Num.truthy(res.up)


func _fold() -> void:
	if ui.is_phone():
		ui.state.ai_open = false
	else:
		ui.state.ai_pc_open = false


## 답을 바로 받아 길잡이를 시작하는 문. 다른 구역에 붙일 때 씀(들녘은 계획기의 답이 _on_plan_ready 로 옴).
## res 에 꼭 있어야 하는 것은 moves([{from, to, n}]) 하나. 이웃의 단계(species)와 up 은 없으면 규칙의 지금 점수로 채움.
## 시작했으면 참. 지금 구역이 아니거나, 바꿀 칸이 판에 모자라거나, 발자국이 없으면 거짓(아무것도 바꾸지 않음)
func start_guide(zid: String, id: String, res: Dictionary) -> bool:
	# 다 하고 닫히기를 기다리는 카드는 먼저 닫음
	if bool(_plan.get("done", false)):
		drop_plan()
	if zid != ui.zone_id() or not GuideSteps.can_open(Game.state, id):
		return false
	var steps := PlanSteps.new(zid, id, res, Game.state.z[zid].tiles)
	if steps.slots.is_empty() or steps.lost():
		return false
	var n: Dictionary = Game.rules.counts(zid)
	var full := res.duplicate(true)
	full.ok = true
	if not full.has("species"):
		full.species = {}
	if not full.species.has(id):
		full.species[id] = {"before": Game.rules.level(Game.rules.score(id, n)), "after": Game.rules.level(Game.rules.score(id, steps.counts_after(n)))}
	if not full.has("up"):
		full.up = int(full.species[id].after) > int(full.species[id].before)
	var was_open := _is_open()
	drop_plan()
	ui.state.sel_sp = id
	_plan = {"key": _plan_key(zid, id, n), "again": false, "busy": true, "res": null, "was_open": was_open}
	_start(full)
	return true


## 길잡이를 시작함: 예보 창을 접고(짚을 칸을 가리지 않게) 도구 칸을 편 뒤 칸을 고름
func _start(res: Dictionary) -> void:
	_fold()
	if ui.lessons != null:
		ui.lessons.on_guide()
	if ui.bars_folded():
		ui.set_bars_folded(false)
	ui.refresh()
	# 짚는 동안에는 아침 띠를 걷어 할 일 카드만 보이게
	ui.toasts.drop_kind("morning")
	# 발자국은 길을 찾은 뒤에만 씀. 막대가 오르지 않는 답이면 쓰지 않음
	if not bool(_plan.get("again", false)) and Num.truthy(res.get("up")):
		GuideSteps.open(Game.state, str(ui.state.sel_sp), _gift())
		Game.store.save()
		_plan.key = _plan_key(ui.zone_id(), str(ui.state.sel_sp), Game.rules.counts(ui.zone_id()))
	_plan.busy = false
	_plan.res = res
	ui.refresh()


func _no_way(res: Dictionary) -> void:
	_plan.busy = false
	_plan.res = res
	# 하던 길잡이가 다시 찾다가 길을 잃은 때는 접었던 창을 펴 까닭을 보임
	if not _is_open():
		_set_open(true)
	refresh()


## "모름" 뒤에 붙일 문장(차례대로: 닮은 실제 땅, 낯선 까닭 한 줄, 판단의 출처). 규칙 쪽에 unknown_detail(구역, 이웃, 칸 수)이 서면
## {similar, why, source}를 읽어 비지 않은 것만 보임. 아직 없으면 빈 목록(자리만 있음)
func _unknown_lines(zid: String, id: String, n: Dictionary) -> Array:
	if test_more.has("unknown"):
		return (test_more.unknown as Array).duplicate()
	var R = Game.rules
	if R == null or not R.has_method("unknown_detail"):
		return []
	var d = R.unknown_detail(zid, id, n)
	if not (d is Dictionary):
		return []
	var out := []
	for k in ["similar", "why", "source"]:
		if str(d.get(k, "")) != "":
			out.append(str(d[k]))
	return out


## 절충 한 줄(이 이웃을 위해 바꾸면 다른 이웃이나 벌이가 무엇을 잃는가). 규칙 쪽에 tradeoff(구역, 이웃, 칸 수)가 서면 그 글. 아직 없으면 ""(줄이 안 보임)
func _tradeoff(zid: String, id: String, n: Dictionary) -> String:
	if test_more.has("tradeoff"):
		return str(test_more.tradeoff)
	var R = Game.rules
	if R == null or not R.has_method("tradeoff"):
		return ""
	return str(R.tradeoff(zid, id, n))


## 설명 글에서 "이름: 까닭"으로 시작하는 앞부분(까닭 한 줄과 같은 말)을 뺌. 겹치지 않으면 그대로
static func _without_why(text: String, sp_name: String, why: String) -> String:
	if why == "":
		return text
	for head in [sp_name + ": " + why, why]:
		if text.begins_with(head):
			return text.substr(head.length()).strip_edges()
	return text


## 권하는 칸(웹 판 hintChip): 육각 견본과 +개수. 누르면 그 칸(아이템)을 듦
## 귀띔의 글. 줄 안의 남은 넓이를 다 쓰고 줄바꿈함(넓히기가 없으면 hbox에서 한 글자 넓이로 줄어 세로로 내려감, 1.0.4)
func _hint_text(text: String) -> Label:
	var l := UiKit.para(text, "")
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	l.custom_minimum_size.x = float(m.body) * 6.0
	return l


## 귀띔 줄이 쓸 수 있는 넓이(창 너비에서 창과 줄의 안쪽 여백을 뺌). PC 창은 너비가 정해져 있지 않아 넉넉히 봄
func _hint_room() -> float:
	if float(m.ai_w) <= 0.0:
		return float(m.body) * 30.0
	return float(m.ai_w) - float(m.pad) * 2.0 - float(m.gap) * 2.0


func _chip(zid: String, z: Dictionary, h: Dictionary) -> Button:
	var T: String = h.T
	var item := T.begins_with("@")
	var id := T.substr(1) if item else T
	var def: Dictionary = (z.item if item else z.tile).get(id, {})
	var b := UiKit.button(str(def.get("name", id)) + " " + ("-" if Num.truthy(h.get("less")) else "+") + Num.js_str(h.k), "", m, "ChipOn")
	b.name = "HintChip"
	# 곁의 글이 몇 줄이든 칩은 제 높이
	b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	b.tooltip_text = "누르면 " + str(def.get("name", id)) + "을 골라요"
	var sw := UiKit.Swatch.new(ui.swatch(id) if not item else NotebookTheme.C.coin, float(m.icon) * 0.6)
	sw.position = Vector2(float(m.gap) * 0.6, (float(m.btn) - sw.custom_minimum_size.y) * 0.5)
	b.add_child(sw)
	b.add_theme_constant_override("h_separation", 0)
	b.text = "     " + b.text if not ui.is_phone() else "      " + b.text
	b.set_meta("tool", {"t": "item" if item else "tile", "id": id})
	b.set_meta("less", Num.truthy(h.get("less")))
	b.pressed.connect(func():
		if ui.lessons != null and not Num.truthy(h.get("less")):
			ui.lessons.on_hint(b.get_meta("tool"))
		if ui.tools != null:
			ui.tools.pick({"t": "item" if item else "tile", "id": id})
		if ui.is_phone():
			ui.state.ai_open = false
		ui.refresh())
	return b


## 근거 창을 엶(id 가 비면 구역의 근거만)
func open_basis(id: String) -> void:
	if not is_instance_valid(basis):
		return
	if not basis.is_inside_tree():
		_attach_basis()
	basis.show_for(id)


## 근거 창의 몸(UiAiBasis._fill 이 부름): 고른 이웃의 근거, 그 아래 구역의 근거
func fill_basis(b: VBoxContainer, id: String) -> void:
	var zid := ui.zone_id()
	var z: Dictionary = Game.content.zone(zid)
	var n: Dictionary = Game.rules.counts(zid)
	if id != "":
		for r in _rows(zid, z, n):
			if r.id == id:
				b.add_child(_basis_species(r, zid, z, n))
				break
	var zh := UiKit.label("이 구역의 예보", "Note", NotebookTheme.C.ink_2)
	zh.name = "ZoneHead"
	b.add_child(zh)
	b.add_child(_basis(zid, n))
	UiLandMark.add_zone(b, zid)


## 근거 창 안, 한 이웃의 몫
func _basis_species(r: Dictionary, zid: String, z: Dictionary, n: Dictionary) -> Control:
	var v := UiKit.vbox(float(m.gap) * 0.5)
	v.name = "BasisSp"
	var id: String = r.id
	var LV: Array = Game.content.words.LV
	# 올 가능성과 머묾의 낱말, 근거 도장(상자에서는 막대만 보임)
	var lv := UiKit.hbox(float(m.gap) * 0.6)
	lv.name = "Levels"
	lv.add_child(UiKit.Meter.new(int(r.L), bool(r.silent), float(m.meter)))
	lv.add_child(UiKit.label("예보 " + ("모름" if r.silent else str(LV[int(r.L)])) + " · 머묾 " + ("모름" if r.silent else str(LV[int(r.SL)])), ""))
	for k in _sp_basis(id, zid):
		lv.add_child(UiKit.stamp(k, m))
	v.add_child(lv)
	# 깃듦 조건(GD-66): 조건 글과 지금 값, 근거 한 줄과 도장, "방향은 연구, 숫자는 게임 값", 출처. 깃듦을 적은 뒤에는 두지 않음
	var nd: Dictionary = r.get("need", {})
	if not nd.is_empty() and not bool(nd.done):
		v.add_child(UiAiNeed.basis_block(nd, m))
	# 글 줄인 꼴에서 상자 밖으로 보낸 글: 편안함 막대의 뜻, 길잡이의 설명
	if brief():
		if int(r.st) >= 1 and int(r.st) < 3:
			var cn := UiKit.para(COMFORT_CAP, "Small")
			cn.name = "ComfortNote"
			v.add_child(cn)
		if plan_available(zid, id) and not (r.unk or r.usp or r.silent):
			var pn := UiKit.para(UiPlanLook.NOTE, "Small")
			pn.name = "PlanNoteBasis"
			v.add_child(pn)
	if _exp.busy and _exp.sp == id:
		var b := UiKit.label("살펴보는 중", "Note", NotebookTheme.C.ink_2)
		b.name = "Busy"
		v.add_child(b)
		return v
	# 점수 기여표(core/contrib.gd): 처음 땅과 견주어 어느 땅이 판단을 올리고 내렸는가. 줄 모두와 막대, 끝의 한 줄.
	# 지난 걸음이라 지금의 판단 글보다 먼저. 모름이거나 들녘 일곱 종이 아니면 자리째 없음
	var cb := contrib_of(zid, id, r)
	var c_lines: Array = cb.get("lines", [])
	if not c_lines.is_empty():
		var cbx := UiKit.vbox(float(m.gap) * 0.2)
		cbx.name = "Contrib"
		for l in c_lines:
			cbx.add_child(UiKit.para(str(l), "Small"))
		v.add_child(cbx)
	# 까닭 한 줄(상자에는 귀띔이 있으면 빠짐)
	var why := _why_of(r, id, n)
	var wl := UiKit.para(why, "Small")
	wl.name = "Why"
	v.add_child(wl)
	UiLandMark.add_why(v, r)
	# "모름" 뒤의 문장(닮은 실제 땅, 낯선 까닭, 판단의 출처)과 절충 한 줄
	var unk_lines: Array = _unknown_lines(zid, id, n) if (r.unk or r.usp or r.silent) else []
	if not unk_lines.is_empty():
		var ub := UiKit.vbox(float(m.gap) * 0.2)
		ub.name = "Unknown"
		for l in unk_lines:
			ub.add_child(UiKit.para(str(l), "Small"))
		v.add_child(ub)
	var trade := _tradeoff(zid, id, n)
	if trade != "":
		var tl := UiKit.para(trade, "Small")
		tl.name = "Tradeoff"
		v.add_child(tl)
	# 칸 수를 말하지 않는 구역의 설명(까닭 뒤에 붙는 절충 등). 까닭과 겹치는 앞부분은 뺌
	if not (r.unk or r.usp or r.silent) and _exp.sp == id and _hint_of(r, z, n, zid) == null and not plan_available(zid, id):
		var et := _without_why(str(_exp.text), str(Game.content.sp[id].name), why)
		if et != "" and et != why:
			var el := UiKit.para(et, "Small")
			el.name = "Explain"
			v.add_child(el)
	# 막대(숫자 없이 길이와 방향)
	var c_bars: Array = cb.get("bars", [])
	if not c_bars.is_empty() or str(cb.get("note", "")) != "":
		v.add_child(_contrib_detail([], c_bars, str(cb.get("note", ""))))
	return v


## 근거 보기(웹 판 #ainote)
func _basis(zid: String, n: Dictionary) -> Control:
	var v := UiKit.vbox(float(m.gap) * 0.4)
	v.name = "BasisNote"
	var care: Dictionary = Game.rules.care(zid, n)
	var lst: Array = care.list
	v.add_child(UiKit.para("돌봄: " + (", ".join(PackedStringArray(lst)) if lst.size() > 0 else "아직 없음") + ". 돌봄이 있으면 온 이웃이 더 편히 머물러요.", "Small"))
	if zid == "field" and Game.rules.fm != null:
		v.add_child(UiKit.para("예보는 사람들이 새를 본 기록에서 배웠어요. 두루미는 연구에 나온 대로 잠잘 물가도 봐요. 돌봄과 물꼬는 연구를 따랐고, 돈과 불청객은 게임 규칙이에요.", "Small"))
	elif Game.rules.model(zid) != null:
		v.add_child(UiKit.para(model_basis_text(zid), "Small"))
	else:
		v.add_child(UiKit.para("누가 오고 머물지는 연구에 나온 대로 내다봐요. 돈의 크기와 흔적이 얼마나 자주 생기는지는 게임 규칙이에요.", "Small"))
	var keys := UiKit.hbox(float(m.gap) * 0.4)
	for i in 3:
		keys.add_child(UiKit.Meter.new(i, false, float(m.meter)))
	keys.add_child(UiKit.label("예보 낮음, 보통, 높음", "Small"))
	v.add_child(keys)
	return v


## 모델이 있는 구역(들녘 밖)의 근거 글: 어느 종이 모델이고 어느 종이 문헌 규칙인가(config.json modelUse.<구역>).
## 칸 이름은 자료(구역의 칸, 아이템)와 모델의 tile2land 에서 읽음
static func model_basis_text(zid: String) -> String:
	var z: Dictionary = Game.content.zone(zid)
	var land: Dictionary = Game.rules.model(zid).M.tile2land
	var mo := PackedStringArray()
	var ru := PackedStringArray()
	var lit := {}  # 모델 종의 문헌 규칙 몫에 드는 칸과 아이템(Rules.lit_keys). 둔치, 꾸밈, 쉴 자리처럼 셈에 없는 것은 적지 않음
	for sp in z.species:
		if not sp.stub:
			(mo if Game.rules.is_m(sp.id) else ru).append(sp.name)
			if Game.rules.is_m(sp.id):
				for k in Game.rules.lit_keys(sp.id):
					lit[k] = true
	var on := PackedStringArray()
	var off := PackedStringArray()
	for t in z.tiles:
		if land.has(t.id):
			on.append(t.name)
		elif lit.has(t.id):
			off.append(t.name)
	for it in z.items:
		if lit.has(it.id):
			off.append(it.name)
	var s := ""
	if mo.size() > 0:
		s = Text.josa(", ".join(mo), "은/는") + " 관찰 기록으로 둘레의 땅(" + ", ".join(on) + ")을 "
		s += ("보고, " + Text.josa(", ".join(off), "은/는") + " 연구에 나온 대로 더해 내다봐요.") if off.size() > 0 else "보고 내다봐요."
	if ru.size() > 0:
		s += (" " if s != "" else "") + Text.josa(", ".join(ru), "은/는") + " 연구에 나온 대로 내다봐요."
	return s + " 돈의 크기와 흔적이 얼마나 자주 생기는지는 게임 규칙이에요."


func _on_busy(zid: String, sp: String) -> void:
	if zid + "|" + sp + "|" == _exp.key.substr(0, (zid + "|" + sp + "|").length()):
		_exp.busy = true


func _on_ready(zid: String, sp: String, text: String) -> void:
	if _exp.sp != sp or not is_inside_tree():
		return
	var n: Dictionary = Game.rules.counts(zid)
	if _exp.key != zid + "|" + sp + "|" + Rules.n_key(n):
		return
	_exp.text = text
	_exp.busy = false
	refresh()
	# 근거 창이 이 이웃을 보이는 중이면 함께 새로 채움(기여표와 설명은 이 답 뒤에야 나옴)
	if is_instance_valid(basis) and basis.visible and basis.sp_id == sp:
		basis.rebuild()


# ---------------------------------------------------------------- 한 겹 뒤의 글(말풍선)

## 단추를 말풍선의 자리로 삼음. 누르면 열고 닫음. long 이면 길게 눌렀을 때만 엶(그 단추의 원래 일은 그대로. 폰용, PC는 풀이 글)
func _tip_anchor(b: BaseButton, key: String, lines: Array, long: bool = false) -> void:
	b.set_meta("tip_key", key)
	b.set_meta("tip_lines", lines)
	if not long:
		b.pressed.connect(func(): toggle_tip(key))
		return
	b.button_down.connect(func():
		b.set_meta("held", false)
		var tm := b.get_tree().create_timer(UiAiNeed.LONG_SEC)
		tm.timeout.connect(func():
			if is_instance_valid(b) and b.button_pressed:
				b.set_meta("held", true)
				open_tip(key)))


func _tip_button(key: String) -> BaseButton:
	if not is_instance_valid(sheet) or not sheet.visible:
		return null
	for c in sheet.find_children("*", "BaseButton", true, false):
		if str(c.get_meta("tip_key", "")) == key:
			return c
	return null


func toggle_tip(key: String) -> void:
	if _tip == key and is_instance_valid(tip_box):
		close_tip()
	else:
		open_tip(key)


func close_tip() -> void:
	_tip = ""
	if is_instance_valid(tip_box):
		remove_child(tip_box)
		tip_box.queue_free()
	tip_box = null


## 말풍선을 엶: 창과 같은 너비로, 그 단추 바로 아래(자리가 없으면 위)
func open_tip(key: String) -> void:
	var b := _tip_button(key)
	close_tip()
	if b == null:
		return
	_tip = key
	var w := sheet.size.x
	var lines: Array = b.get_meta("tip_lines", [])
	tip_box = UiAiNeed.tip_panel(lines, m, w)
	add_child(tip_box)
	# 종이의 안쪽 여백은 테마를 받은 뒤에야 알 수 있음. 창보다 넓게 나왔으면 그만큼 좁혀 다시 지음
	var over := tip_box.get_combined_minimum_size().x - w
	if over > 0.5:
		remove_child(tip_box)
		tip_box.free()
		tip_box = UiAiNeed.tip_panel(lines, m, w - over)
		add_child(tip_box)
	tip_box.gui_input.connect(func(e):
		if e is InputEventMouseButton and e.pressed:
			close_tip())
	tip_box.reset_size()
	var sz := tip_box.get_combined_minimum_size()
	sz.x = maxf(sz.x, w)
	tip_box.size = sz
	var vp := get_viewport_rect().size
	var br := b.get_global_rect()
	var gap := float(m.gap) * 0.4
	var y := br.end.y + gap
	if y + sz.y > vp.y - _mg.size.y - gap:
		y = maxf(_mg.position.y + gap, br.position.y - gap - sz.y)
	var x := clampf(sheet.get_global_rect().position.x, _mg.position.x, maxf(_mg.position.x, vp.x - _mg.size.x - sz.x))
	tip_box.global_position = Vector2(x, y)


## 창을 다시 그린 뒤: 그 단추가 남아 있으면 말풍선을 다시 엶(값이 바뀌었을 수 있어 새로 지음)
func _retip() -> void:
	if _tip == "" or not is_inside_tree():
		return
	open_tip(_tip)


## 말풍선 밖을 누르면 닫음(그 단추를 누른 것은 단추가 열고 닫음)
func _input(e: InputEvent) -> void:
	if _tip == "" or not is_instance_valid(tip_box) or not (e is InputEventMouseButton) or not e.pressed:
		return
	var at: Vector2 = e.global_position
	if tip_box.get_global_rect().has_point(at):
		return
	var b := _tip_button(_tip)
	if b != null and b.get_global_rect().has_point(at):
		return
	close_tip()
