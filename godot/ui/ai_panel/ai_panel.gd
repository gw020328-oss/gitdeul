class_name UiAiPanel
extends Control
## AI 패널(웹 판 #ai). 오른쪽.
## PC: 붙박이 종이, 처음에 펼침(머리의 단추로 접음). 폰: 서랍. 처음에 접혀 높음, 보통, 낮음의 개수만 보임.
## 줄마다 이름, 와 있음, 단계, 어려운 발길, 올 가능성 막대. 고른 이웃만 까닭 한 줄과 귀띔(칸 기호와 한 문장).
## 귀띔 셈은 무거워 Game.request_explain 으로 따로 돌림. 늦으면 "살펴보는 중".
## 부르는 길 찾기(G1의 Game.request_plan): 학생 모델이 있는 구역(들녘)에서 고른 이웃의 귀띔 아래 단추 하나. 누를 때만 셈함.
## 답은 판 위의 점선 칸(TendPlan)이 말하고, 여기는 세 줄만: 막대 둘(지금과 바꾼 뒤), 드는 돈, 다른 이웃. 판을 스스로 고치지 않고 칠하는 것은 사람.
## 글과 막대는 plan_look.gd, 칠한 칸 짝짓기는 plan_steps.gd

var ui: GameUi
var m: Dictionary
var tab: PanelContainer        # 접혔을 때(폰)와 접은 머리(PC)
var sheet: PanelContainer      # 펼친 판
var rows_box: VBoxContainer
var scroll: ScrollContainer
var basis_box: VBoxContainer
var _exp := {"sp": "", "key": "", "text": "", "busy": false}
## 부르는 길 찾기: 청한 때의 열쇠(구역|이웃|칸 수|판|돈), 기다리는 중인가, 답. 답이 오면 steps(PlanSteps), 기다리는 동안 t(초)와 got(먼저 온 답).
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
		_fill_tab(rows)
		_place(tab, 0, false)
		return
	_bar_room = 0.0
	_fill_sheet(zid, z, n, rows)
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
		if on:
			var cap := UiKit.label("편안함 · 눈금은 머묾, 끝은 깃듦", "Small")
			cap.name = "ComfortCap"
			head.add_child(cap)
	if not on:
		return pc
	# 고른 줄: 할 것 한 문장(귀띔이나 까닭), 계획. 올 가능성과 머묾의 낱말, 근거 도장, 까닭, 기여표, 모름의 까닭, 절충은
	# 근거 창으로(3차 회의 민영: 한 줄에 같은 뜻이 여러 번). 이름 줄의 기호(단계, 어려운 발길, 막대)가 한 번씩만 말함
	v.add_child(_explain(r, zid, z, n))
	return pc


## 줄을 누른 자리와 그때의 굴림. 손을 뗄 때 거의 안 움직였으면 고름
var _tap := {"id": "", "at": Vector2.ZERO, "scroll": 0}


func _row_input(e: InputEvent, id: String, pc: Control) -> void:
	if not (e is InputEventMouseButton) or e.button_index != MOUSE_BUTTON_LEFT:
		return
	if e.pressed:
		# 줄 안의 단추(부르는 길 찾기 등)를 누른 것은 그 단추의 일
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
	_budget = Planner.K_DEFAULT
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
	elif L == 2 and known:
		row.add_child(_hint_text("머물게 하려면 돌봄을 놓아 보세요."))
	elif known and L < 2 and plan_available(zid, id):
		# 한 종류 칸 몇 개로는 안 될 때(규칙의 글은 "칸 몇 개로는 부족해요"). 잘라 말하지 않고 계획으로 이끎
		var t := _hint_text(UiPlanLook.WHY)
		t.name = "HintToPlan"
		row.add_child(t)
	else:
		# 모름이거나, 칸 수를 말하지 않는 구역(냇가, 숲, 바닷가): 까닭 한 줄. 그 뒤의 설명(절충 등)은 근거 창에
		var t := _hint_text(_why_of(r, id, n))
		t.name = "Say"
		row.add_child(t)
	row.name = "Hint"
	box.add_child(row)
	# 부르는 길 찾기(학생 모델이 있는 구역의 일곱 종만). 냇가, 숲, 바닷가는 자리도 없음(지금의 귀띔만)
	# "모름"(본 적 없는 땅, 기록 없음)일 때는 길도 말할 수 없고, 이미 높음이면 찾을 것이 없으니 두지 않음(찾은 답을 보는 동안은 둠)
	if plan_available(zid, id) and (known and L < 2 or _plan.res != null):
		var pb := _plan_box(r, zid, z, n, hh != null)
		box.add_child(pb)
		# 귀띔 칩과 단추는 위아래로 놓이니 폭을 긴 쪽에 맞춤(12월 9일 폰: 각자 글 길이만큼이라 어긋나 보였음)
		var go: Control = pb.find_child("PlanGo", true, false)
		if chip != null and go != null:
			_same_width.call_deferred(chip, go)
		# 길을 찾았으면 그 답이, 찾는 동안에는 기다리는 글이 귀띔을 대신함(서로 다른 말을 하지 않게)
		if _plan.busy or (_plan.res != null and (chip == null or Num.truthy(_plan.res.get("ok")))):
			row.visible = false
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


# ---------------------------------------------------------------- 부르는 길 찾기

## 이 구역, 이 이웃에 길을 물을 수 있는가(Game.request_plan 이 no_model 을 곧바로 돌려주는 경우는 단추를 두지 않음)
static func plan_available(zid: String, id: String) -> bool:
	return Game.has_method("request_plan") and Game.rules != null and Game.rules.fm != null and zid == "field" and Game.rules.is_f(id) \
		and not Num.truthy(Game.content.sp[id].get("stub"))


static func plan_budget() -> int:
	return clampi(int(_budget), 1, 5)


## 한 번에 바꿀 칸 수. 이웃을 고를 때마다 기본(3)으로 돌아감. 답 아래의 "칸을 더 적게", "더 많이"가 바꿈
static var _budget := 3
## 찾는 동안을 적어도 이만큼은 보임(초). 셈이 먼저 끝나도 판의 칸들이 반짝이는 것을 볼 수 있게. 움직임을 줄이면 0
const FIND_SEC := 0.75


func _plan_key(zid: String, id: String, n: Dictionary) -> String:
	return zid + "|" + id + "|" + str(plan_budget()) + "|" + Rules.n_key(n) + "|" + Num.js_str(Game.state.money)


## 판 위의 점선(가꾸는 화면). 없으면 null
func _board() -> TendPlan:
	var t = ui.tend_node()
	return t.plan if t != null and t.get("plan") is TendPlan else null


## 답과 점선을 걷음(다른 이웃을 고르거나 새 판이 되면. 안내가 처음부터 다시 보일 때도 부름)
func drop_plan() -> void:
	_plan = {"key": "", "busy": false, "res": null}
	_sync_board()


## 창을 다시 그리기 전에: 칠한 칸을 답에 맞추고, 낡은 답을 걷고, 점선을 지금 것으로 맞춤
func _sync_plan(zid: String, n: Dictionary) -> void:
	var p := _plan
	var id := str(ui.state.sel_sp)
	var steps: PlanSteps = p.get("steps")
	if steps != null:
		if steps.zone != zid or steps.sp != id:
			drop_plan()
		else:
			steps.update(Game.state.z[zid].tiles)
			_sync_board()
		return
	if p.key != "" and p.key != _plan_key(zid, id, n):
		drop_plan()
	elif p.res != null and Num.truthy(p.res.get("ok")):
		p.steps = PlanSteps.new(zid, id, p.res, Game.state.z[zid].tiles, _cell_rate)
		_sync_board()


func _sync_board() -> void:
	var b := _board()
	if b == null:
		return
	b.show_steps(_plan.get("steps"))
	if _plan.busy and not b.searching():
		b.search(true)


## 점선을 두를 칸의 점수: 화면 안이고 창에 가리지 않는 칸, 이웃이 앉지 않았고 놓인 것이 없는 칸을 먼저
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
	for c in [sheet, ui.tools, ui.top, ui.news]:
		if c != null and is_instance_valid(c) and c.is_visible_in_tree():
			var box: Rect2 = c.get_global_rect()
			if box.size.y < get_viewport_rect().size.y * 0.9 and box.grow(half).has_point(at):
				return v - 8.0
	# 나무에 가리지 않게 숲 곁은 덜, 화면 앞쪽을 조금 더
	for nk in Hex.neighbors(k):
		if Z.tiles.get(nk, "") == "wood":
			v -= 0.25
	return v + at.y / get_viewport_rect().size.y * 0.8


func _plan_morning() -> void:
	# 다 칠한 답은 하룻밤이 지나면 걷음(다음 날부터는 예보와 귀띔이 말함). 덜 칠한 답은 이어 감
	var s: PlanSteps = _plan.get("steps")
	if s != null and s.finished():
		drop_plan()


## 판 전체가 바뀌면(새로 하기, 땅 넓히기, 해 넘김) 앞의 답은 맞지 않음
func _plan_land(_z: String, _k: PackedStringArray, all: bool) -> void:
	if all and _plan.key != "":
		drop_plan()


## 길 찾기 칸: 단추 하나, 찾는 동안의 글, 또는 답
func _plan_box(r: Dictionary, zid: String, _z: Dictionary, n: Dictionary, has_hint: bool) -> Control:
	var id: String = r.id
	var box := UiKit.vbox(float(m.gap) * 0.4)
	box.name = "Plan"
	if _plan.busy:
		var b := UiKit.label(UiPlanLook.FINDING, "Note", NotebookTheme.C.ink_2)
		b.name = "PlanBusy"
		b.custom_minimum_size.y = float(m.btn)
		b.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		box.add_child(b)
		return box
	if _plan.res == null:
		box.add_child(_plan_go(r, zid))
		return box
	var out := UiKit.vbox(float(m.gap) * 0.3)
	out.name = "PlanAnswer"
	box.add_child(out)
	if Num.truthy(_plan.res.get("ok")):
		_fill_answer(out, r, zid, n)
	else:
		var lines := UiPlanLook.fail_lines(_plan.res, id, plan_budget(), has_hint, float(Game.state.money), _cheapest(zid))
		for i in lines.size():
			_plan_line(out, i, str(lines[i]))
		if str(_plan.res.get("reason", "")) in ["no_gain", "no_valid"]:
			# 더 적은 칸으로는 길이 생기지 않으니 "더 많이"만
			var bar := _plan_bar(zid, id)
			bar.get_node("PlanLess").visible = false
			(bar.get_node("PlanMore") as Button).text = UiPlanLook.MORE_ALONE
			out.add_child(bar)
	return box


func _plan_go(r: Dictionary, zid: String) -> Button:
	var id: String = r.id
	var go := UiKit.button(UiPlanLook.GO, "", m, "Primary")
	go.name = "PlanGo"
	go.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	go.tooltip_text = "가진 돈으로 어느 칸을 바꾸면 " + Text.josa(str(r.name), "이/가") + " 오기 좋은지 찾아서 땅 위에 보여 줘요"
	go.pressed.connect(func(): _ask_plan(zid, id))
	return go


func _plan_line(out: Control, i: int, text: String) -> Label:
	var l := UiKit.para(text, "")
	l.name = "PlanLine" + str(i)
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	out.add_child(l)
	return l


## 기호 하나와 글 한 줄
func _icon_line(out: Control, i: int, icon: String, col: Color, text: String) -> void:
	var h := UiKit.hbox(float(m.gap) * 0.6)
	out.add_child(h)
	var ic := UiKit.icon(icon, float(m.icon) * 0.85, col)
	ic.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	h.add_child(ic)
	_plan_line(h, i, text)


## 찾은 답: 막대 둘, 드는 돈, 다른 이웃. 다 칠하면 막대와 "이제 기다려 봐요"
func _fill_answer(out: Control, r: Dictionary, zid: String, n: Dictionary) -> void:
	var id: String = r.id
	var res: Dictionary = _plan.res
	var steps: PlanSteps = _plan.steps
	var now := int(r.L)
	# 바꾼 뒤는 남은 점선까지 칠한 판의 예보(답을 보는 동안 다른 칸을 칠해도 맞는 말을 하게 다시 봄)
	var then: int = Game.rules.level(Game.rules.score(id, steps.counts_after(n)))
	var all := steps.slots.size()
	var done := steps.done_count()
	var fill := float(now)
	if then > now and done > 0:
		fill += minf(0.9, float(done) / all * (then - now))
	var bars := UiKit.hbox(float(m.gap) * 0.7)
	bars.name = "PlanBars"
	out.add_child(bars)
	var size := float(m.meter) * 1.35
	var fin := steps.finished()
	# 점선이 남았는데 벌써 바라던 만큼 오른 때(모델이 칸 하나로도 넘어가는 판)
	var early := not fin and done > 0 and now > int(res.species.get(id, {}).get("before", now)) and then <= now
	if not fin and not early:
		bars.add_child(_mid(UiKit.label("지금", "Small")))
	var bar := UiPlanLook.Bar.new(fill, size, _plan)
	bar.name = "PlanNow"
	bars.add_child(bar)
	if not fin and not early:
		bars.add_child(UiPlanLook.Arrow.new(size))
		bars.add_child(_mid(UiKit.label("바꾸면", "Small")))
		var m2 := UiKit.Meter.new(then, false, size)
		m2.name = "PlanThen"
		bars.add_child(m2)
	var w := _mid(UiKit.label(" " + UiPlanLook.lv_word(now if fin or early else then), ""))
	w.name = "PlanWord"
	bars.add_child(w)
	if early:
		_plan_line(out, 0, UiPlanLook.EARLY).name = "PlanEarly"
		return
	if fin or steps.lost() or then < int(res.species.get(id, {}).get("after", then)):
		# 다 칠했거나, 그사이 땅이 달라져 이 길로는 안 되는 때
		var rose := fin and now > int(res.species.get(id, {}).get("before", now))
		var l := _plan_line(out, 0, UiPlanLook.WAIT if rose else ("조금 나아졌어요. 이어서 찾아볼까요?" if fin and not Num.truthy(res.get("up")) else UiPlanLook.LOST))
		if rose:
			l.name = "PlanWait"
		else:
			out.add_child(_plan_go(r, zid))
		return
	if then == now:
		_plan_line(out, 2, "조금 나아지지만 아직 '" + UiPlanLook.lv_word(now) + "'이에요.")
	_icon_line(out, 0, "coin", NotebookTheme.C.coin, UiPlanLook.cost_text(float(res.get("cost", 0)) if done == 0 else _cost_left(zid, steps)))
	_icon_line(out, 1, "bird", NotebookTheme.C.ink_2, str(UiPlanLook.others(res, id).text))
	var how := UiKit.para(UiPlanLook.left_text(done, all), "Small")
	how.name = "PlanHow"
	out.add_child(how)
	if done == 0:
		if bool(_plan.get("same", false)):
			var sm := UiKit.para(UiPlanLook.SAME, "Small")
			sm.name = "PlanSame"
			out.add_child(sm)
		out.add_child(_plan_bar(zid, id))


func _mid(l: Label) -> Label:
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return l


## "칸을 더 적게", "더 많이": 바꿀 칸 수를 바꿔 다시 찾음. 바탕 없는 작은 글이지만 누르는 자리는 btn 높이
func _plan_bar(zid: String, id: String) -> Control:
	var bar := UiKit.hbox(float(m.gap))
	bar.name = "PlanBar"
	var used := int(_plan.res.get("used", 0)) if Num.truthy(_plan.res.get("ok")) else plan_budget()
	for it in [["PlanLess", UiPlanLook.LESS, mini(plan_budget(), used) - 1], ["PlanMore", UiPlanLook.MORE, plan_budget() + 1]]:
		var k: int = it[2]
		var b := UiKit.button(it[1], "", m, "Flat")
		b.name = it[0]
		b.add_theme_font_size_override("font_size", int(m.small))
		b.add_theme_color_override("font_color", NotebookTheme.C.link)
		b.tooltip_text = "바꿀 칸을 " + str(clampi(k, 1, 5)) + "칸까지로 다시 찾아요"
		b.disabled = k < 1 or k > 5
		b.pressed.connect(func():
			_budget = clampi(k, 1, 5)
			_ask_plan(zid, id))
		bar.add_child(b)
	return bar


## 남은 점선을 칠하는 데 드는 돈
func _cost_left(zid: String, steps: PlanSteps) -> float:
	var c := 0.0
	for s in steps.open_slots():
		c += Game.sim.tile_cost(zid, s.to) - TendText.refund_at(zid, s.cell)
	return c


func _cheapest(zid: String) -> float:
	var c := INF
	for v in Game.plan_spend(zid).cost.values():
		c = minf(c, float(v))
	return c


## 두 단추의 폭을 긴 쪽에 맞춤. 글의 넓이는 테마를 받은 뒤(창에 붙은 뒤)에야 알 수 있어 미뤄 부름
func _same_width(a: Control, b: Control) -> void:
	if not is_instance_valid(a) or not is_instance_valid(b) or not a.is_inside_tree() or not b.is_inside_tree():
		return
	a.custom_minimum_size.x = 0.0
	b.custom_minimum_size.x = 0.0
	var w := maxf(maxf(a.get_combined_minimum_size().x, b.get_combined_minimum_size().x), float(m.btn))
	a.custom_minimum_size.x = w
	b.custom_minimum_size.x = w


func _ask_plan(zid: String, id: String) -> void:
	var n: Dictionary = Game.rules.counts(zid)
	var was = _plan.res.get("moves") if _plan.res != null and Num.truthy(_plan.res.get("ok")) else null
	_plan = {"key": _plan_key(zid, id, n), "busy": true, "res": null, "t": 0.0, "got": null, "was": was}
	refresh()
	_sync_board()
	Game.request_plan.call_deferred(zid, [id], plan_budget())


func _on_plan_ready(zid: String, ids: Array, result: Dictionary) -> void:
	if _plan.key == "" or not _plan.busy or ids.size() != 1 or not is_inside_tree():
		return
	var id := str(ids[0])
	var n: Dictionary = Game.rules.counts(zid)
	# 답은 청한 때의 판에 대한 것. 그사이 판이나 돈, 칸 수가 바뀌었으면 버림(단추가 다시 보임)
	if _plan.key != _plan_key(zid, id, n) or int(result.get("budget", plan_budget())) != plan_budget():
		return
	_plan.got = result
	if TendPlan.still() or float(_plan.get("t", FIND_SEC)) >= FIND_SEC:
		_show_plan()


func _show_plan() -> void:
	var p := _plan
	p.res = p.got
	p.got = null
	p.busy = false
	p.same = p.get("was") != null and str(p.was) == str(p.res.get("moves"))
	refresh()
	_sync_board()


func _process(dt: float) -> void:
	if ui == null or not _plan.busy:
		return
	_plan.t = float(_plan.get("t", 0.0)) + dt
	if _plan.get("got") != null and _plan.t >= FIND_SEC:
		_show_plan()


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
	b.pressed.connect(func():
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
