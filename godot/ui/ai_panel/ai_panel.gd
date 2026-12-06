class_name UiAiPanel
extends Control
## AI 패널(웹 판 #ai). 오른쪽.
## PC: 붙박이 종이, 처음에 펼침(머리의 단추로 접음). 폰: 서랍. 처음에 접혀 높음, 보통, 낮음의 개수만 보임.
## 줄마다 이름, 와 있음, 단계, 어려운 발길, 올 가능성 막대. 고른 이웃만 까닭 한 줄과 귀띔(칸 기호와 한 문장).
## 귀띔 셈은 무거워 Game.request_explain 으로 따로 돌림. 늦으면 "살펴보는 중".

var ui: GameUi
var m: Dictionary
var tab: PanelContainer        # 접혔을 때(폰)와 접은 머리(PC)
var sheet: PanelContainer      # 펼친 판
var rows_box: VBoxContainer
var scroll: ScrollContainer
var basis_box: VBoxContainer
var _exp := {"sp": "", "key": "", "text": "", "busy": false}
var _mg: Rect2


func setup(u: GameUi, metrics: Dictionary, mg: Rect2) -> void:
	ui = u
	m = metrics
	_mg = mg
	name = "AiPanel"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_FULL_RECT)
	Game.explain_ready.connect(_on_ready)
	Game.explain_busy.connect(_on_busy)

	tab = PanelContainer.new()
	tab.name = "Tab"
	tab.theme_type_variation = "Card"
	tab.mouse_filter = Control.MOUSE_FILTER_STOP
	tab.gui_input.connect(_tab_input)
	tab.tooltip_text = "AI 판단 펼치기"
	add_child(tab)

	sheet = PanelContainer.new()
	sheet.name = "Sheet"
	sheet.theme_type_variation = "Card"
	sheet.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(sheet)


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
	var top := _mg.position.y + float(m.top_h) + float(m.gap) * 1.5
	var bottom_res := _mg.size.y + float(m.btn) + float(m.gap) * 3.2
	c.set_anchors_preset(Control.PRESET_TOP_LEFT)
	var sz := c.get_combined_minimum_size()
	var h := (vp.y - top - bottom_res) if full_h else minf(sz.y, vp.y - top - bottom_res)
	c.size = Vector2(w if w > 0 else sz.x, h)
	c.position = Vector2(vp.x - _mg.size.x - c.size.x, top)


func refresh() -> void:
	var zid := ui.zone_id()
	var z: Dictionary = Game.content.zone(zid)
	var n: Dictionary = Game.rules.counts(zid)
	var rows := _rows(zid, z, n)
	var open := _is_open()
	tab.visible = not open
	sheet.visible = open
	if not open:
		_fill_tab(rows)
		_place(tab, 0, false)
		return
	_fill_sheet(zid, z, n, rows)
	if ui.is_phone():
		_place(sheet, float(m.ai_w), true)
	else:
		_place(sheet, float(m.ai_w), false)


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
	box.add_child(UiKit.label("AI", "Title"))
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
	hd.add_child(UiKit.label("AI 판단", "Title"))
	for k in _zone_basis(zid):
		hd.add_child(UiKit.stamp(k, m))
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
		d.add_child(UiKit.label(str(z.dilemma), "Small"))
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
	if sel_row != null:
		_show_row.call_deferred(scroll, sel_row)
	# 근거 보기(접힘)
	var bb := UiKit.button("근거 보기" if not ui.state.basis_open else "근거 접기", "", m, "Flat")
	bb.name = "Basis"
	bb.alignment = HORIZONTAL_ALIGNMENT_LEFT
	bb.pressed.connect(func():
		ui.state.basis_open = not ui.state.basis_open
		refresh())
	v.add_child(bb)
	if ui.state.basis_open:
		v.add_child(_basis(zid, n))
	# 줄들의 높이에 맞추되 화면을 넘지 않게(넘으면 굴림)
	var want := rows_box.get_combined_minimum_size().y
	scroll.custom_minimum_size.y = want if not phone else 0.0


func _row(r: Dictionary, on: bool, zid: String, z: Dictionary, n: Dictionary) -> Control:
	var pc := PanelContainer.new()
	pc.name = "Row_" + str(r.id)
	pc.theme_type_variation = "RowOn" if on else "Row"
	pc.mouse_filter = Control.MOUSE_FILTER_STOP
	pc.custom_minimum_size.y = float(m.btn) if not on else 0.0
	var id: String = r.id
	pc.gui_input.connect(func(e):
		if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
			_pick(id)
			pc.accept_event())
	var v := UiKit.vbox(float(m.gap) * 0.4)
	pc.add_child(v)
	var l1 := UiKit.hbox(float(m.gap) * 0.5)
	l1.custom_minimum_size.y = float(m.btn) * 0.8
	v.add_child(l1)
	if r.here:
		var here: bool = r.hw == "지금 와 있어요"
		var eye := UiKit.icon("eye", float(m.icon) * 0.8, NotebookTheme.C.ink if here else NotebookTheme.C.stg_off)
		eye.tooltip_text = r.hw
		l1.add_child(eye)
	var nm := UiKit.label(str(r.name), "")
	nm.add_theme_font_override("font", NotebookTheme.font("title"))
	nm.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l1.add_child(nm)
	if int(r.st) > 0:
		l1.add_child(UiKit.Stage.new(int(r.st), UiKit.stage_state(id, int(r.st)), float(m.stg)))
	if r.tier == "hard":
		var pk := UiKit.icon("peak", float(m.icon) * 0.7, NotebookTheme.C.ink_2)
		pk.tooltip_text = str(Game.content.words.TIER.hard) + ": " + str(Game.content.words.TIER_LINE.hard)
		l1.add_child(pk)
	var sp := Control.new()
	sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sp.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l1.add_child(sp)
	var mt := UiKit.Meter.new(int(r.L), bool(r.silent), float(m.meter))
	mt.tooltip_text = "올 가능성: " + ("아직 모름" if r.silent else str(Game.content.words.LV[int(r.L)]))
	l1.add_child(mt)
	if not on:
		return pc
	# 고른 줄: 올 가능성과 머묾의 낱말, 근거 도장, 까닭과 귀띔
	var LV: Array = Game.content.words.LV
	var l2 := UiKit.hbox(float(m.gap) * 0.6)
	v.add_child(l2)
	l2.add_child(UiKit.label("올 가능성 " + ("모름" if r.silent else str(LV[int(r.L)])) + " · 머묾 " + ("모름" if r.silent else str(LV[int(r.SL)])), "Small"))
	for k in _sp_basis(id, zid):
		l2.add_child(UiKit.stamp(k, m))
	v.add_child(_explain(r, zid, z, n))
	return pc


func _show_row(sc: ScrollContainer, row: Control) -> void:
	if not is_instance_valid(sc) or not is_instance_valid(row) or not sc.is_inside_tree():
		return
	await get_tree().process_frame
	if is_instance_valid(sc) and is_instance_valid(row):
		sc.ensure_control_visible(row)


func _pick(id: String) -> void:
	ui.state.sel_sp = "" if ui.state.sel_sp == id else id
	Bus.ai_pick.emit(id)
	refresh()


## 근거의 갈래: 구역(웹 판 zoneBasis)
func _zone_basis(zid: String) -> Array:
	return ["model"] if zid == "field" and Game.rules.fm != null else ["temp"]


## 근거의 갈래: 종(웹 판 comeBasis). 두루미는 모델과 문헌 규칙
func _sp_basis(id: String, zid: String) -> Array:
	if zid == "field" and Game.rules.fm != null and Game.rules.is_f(id):
		var b: Dictionary = Game.rules.fm.basis_of(id)
		return ["model", "literature"] if str(b.come).contains("문헌") else ["model"]
	return ["temp"]


## 고른 이웃의 까닭과 귀띔. 무거운 셈은 따로 돌리고 그동안 "살펴보는 중"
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
	# 까닭 한 줄(웹 판 row p)
	var why := ""
	if r.unk or r.usp:
		why = "이런 땅은 본 적이 없어요."
	elif r.silent:
		why = "아직 내용 자료가 없어요." if r.stub else "관찰 기록이 없어서 AI가 아직 몰라요."
	else:
		why = R.why(id, n)
	var wl := UiKit.para(why, "Small")
	wl.name = "Why"
	box.add_child(wl)
	# "모름" 뒤의 문장 자리(닮은 실제 땅, 낯선 까닭, 판단의 출처)와 절충 한 줄 자리. 내용은 뒤에 채움(_unknown_lines, _tradeoff)
	var unk_box := UiKit.vbox(float(m.gap) * 0.2)
	unk_box.name = "Unknown"
	for line in (_unknown_lines(zid, id, n) if (r.unk or r.usp or r.silent) else []):
		unk_box.add_child(UiKit.para(str(line), "Small"))
	unk_box.visible = unk_box.get_child_count() > 0
	box.add_child(unk_box)
	var trade := UiKit.para(_tradeoff(zid, id, n), "Small")
	trade.name = "Tradeoff"
	trade.visible = trade.text != ""
	box.add_child(trade)
	# 귀띔(웹 판 exp): 칸 기호와 한 문장
	var traced := Num.truthy(Game.state.traceRec.get(id))
	var detail: String = str(z.aiDetail)
	if traced:
		detail = "lack" if detail == "unknown" else "count"
	var hh = null
	if not R.silent(id) and not r.usp and not r.unk and L < 2 and detail == "count":
		hh = R.hint(id, n, zid)
	var row := UiKit.hbox(float(m.gap) * 0.6)
	row.name = "Hint"
	box.add_child(row)
	if hh != null:
		row.add_child(_chip(zid, z, hh))
		row.add_child(UiKit.para(Text.josa(str(sp.name), "이/가") + " '" + str(LV[mini(2, int(hh.L) + 1)]) + "'으로 올라요", ""))
	elif L == 2 and not R.silent(id) and not r.usp and not r.unk:
		row.add_child(UiKit.para("머물게 하려면 돌봄을 놓아 보세요.", ""))
	elif not (r.unk or r.usp or r.silent):
		var t := UiKit.para(str(_exp.text), "")
		t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(t)
	return box


## "모름" 뒤에 붙일 문장(차례대로: 닮은 실제 땅, 낯선 까닭 한 줄, 판단의 출처). 규칙 쪽에 unknown_detail(구역, 이웃, 칸 수)이 서면
## {similar, why, source}를 읽어 비지 않은 것만 보임. 아직 없으면 빈 목록(자리만 있음)
func _unknown_lines(zid: String, id: String, n: Dictionary) -> Array:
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
	var R = Game.rules
	if R == null or not R.has_method("tradeoff"):
		return ""
	return str(R.tradeoff(zid, id, n))


## 권하는 칸(웹 판 hintChip): 육각 견본과 +개수. 누르면 그 칸(아이템)을 듦
func _chip(zid: String, z: Dictionary, h: Dictionary) -> Button:
	var T: String = h.T
	var item := T.begins_with("@")
	var id := T.substr(1) if item else T
	var def: Dictionary = (z.item if item else z.tile).get(id, {})
	var b := UiKit.button(str(def.get("name", id)) + " " + ("-" if Num.truthy(h.get("less")) else "+") + Num.js_str(h.k), "", m, "ChipOn")
	b.name = "HintChip"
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


## 근거 보기(웹 판 #ainote)
func _basis(zid: String, n: Dictionary) -> Control:
	var v := UiKit.vbox(float(m.gap) * 0.4)
	v.name = "BasisNote"
	var care: Dictionary = Game.rules.care(zid, n)
	var lst: Array = care.list
	v.add_child(UiKit.para("돌봄: " + (", ".join(PackedStringArray(lst)) if lst.size() > 0 else "아직 없음") + ". 돌봄이 있으면 온 이웃이 더 편히 머물러요.", "Small"))
	if zid == "field" and Game.rules.fm != null:
		v.add_child(UiKit.para("올 가능성은 모델이 판단해요. 두루미는 잠잘 물가가 있는지를 문헌 규칙으로 더해요. 돌봄과 물꼬는 문헌 규칙, 돈과 불청객은 게임 규칙이에요.", "Small"))
	else:
		v.add_child(UiKit.para("오고 머무는 판단은 진짜 모델 대신 임시 규칙이 하고 있어요. 돈의 숫자와 흔적이 생기는 빈도는 게임 규칙이에요.", "Small"))
	var keys := UiKit.hbox(float(m.gap) * 0.4)
	for i in 3:
		keys.add_child(UiKit.Meter.new(i, false, float(m.meter)))
	keys.add_child(UiKit.label("올 가능성 낮음, 보통, 높음", "Small"))
	v.add_child(keys)
	return v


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
