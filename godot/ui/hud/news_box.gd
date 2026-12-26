class_name UiNewsBox
extends VBoxContainer
## 오늘의 소식(웹 판 #news)과 손님(#guest). 왼쪽, 위 띠 아래. 오늘 온 이웃을 줄로 보이고 오늘 적었거나 지켜본 이웃에 눈 기호(GD-46).
## PC: 펼친 종이 한 장(머리를 누르면 접힘). 폰: 접힌 단추(새 기호와 온 이웃 수)만, 누르면 펼침.
## 손님이 기다리면 손님 종이는 접지 않음(정할 일이라서).
## 글 줄인 화면(UiToolBar.compact_on, GD-67): PC도 접힌 단추(새 기호와 온 이웃 수)로 시작함. 펼친 종이에는 눈 기호와 이름, "1 / 3"만 두고
##   "누가 왔어요" 문장과 이웃마다의 귀띔은 한 겹 뒤로(줄을 누르면 그 줄의 귀띔이 열리고 닫힘, PC는 올려놓아도 나옴). 남는 문장은 소식 한 줄뿐

var ui: GameUi
var m: Dictionary
var head_btn: Button
var card: PanelContainer
var who: Label
## 오늘 온 이웃의 줄(GD-46, 3차 회의 준형 "퀘스트 느낌으로. 내가 얘를 봤는지 안 봤는지 모른다")
var came_box: VBoxContainer
var line_box: HBoxContainer
var line: Label
var pager: HBoxContainer
var page_lbl: Label
var guest: PanelContainer


func setup(u: GameUi, metrics: Dictionary, mg: Rect2) -> void:
	ui = u
	m = metrics
	name = "News"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_theme_constant_override("separation", int(m.gap))
	set_anchors_preset(Control.PRESET_TOP_LEFT)
	position = Vector2(mg.position.x, mg.position.y + float(m.top_h) + float(m.gap) * 1.5)
	var phone := ui.is_phone()

	# GD-46: 둥근 종이 한 점에 새 기호, 온 수는 바탕 없이 곁에
	head_btn = UiKit.button("오늘의 소식", "bird", m)
	head_btn.name = "NewsButton"
	UiShape.style_round(head_btn, m, float(m.btn) * 0.88, -1, false, 41)
	head_btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
	head_btn.pressed.connect(_toggle)
	head_btn.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	add_child(head_btn)

	card = PanelContainer.new()
	card.name = "NewsCard"
	card.theme_type_variation = "Card"
	card.mouse_filter = Control.MOUSE_FILTER_STOP
	# GD-46: 글 줄인 화면은 이름과 한 줄뿐이라 종이를 좁힘(장면을 덜 가림)
	card.custom_minimum_size.x = float(m.news_w) * (0.72 if UiToolBar.compact_on() else 1.0)
	card.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	add_child(card)
	var v := UiKit.vbox(float(m.gap) * 0.6)
	card.add_child(v)
	who = UiKit.para("", "")
	who.name = "Who"
	v.add_child(who)
	came_box = UiKit.vbox(float(m.gap) * 0.3)
	came_box.name = "Came"
	v.add_child(came_box)
	line_box = UiKit.hbox(float(m.gap) * 0.6)
	v.add_child(line_box)
	line = UiKit.para("", "Small")
	line.name = "Line"
	line.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	line_box.add_child(line)
	pager = UiKit.hbox(2)
	line_box.add_child(pager)
	var prev := UiKit.button("", "prev", m, "Flat")
	prev.custom_minimum_size = Vector2(float(m.btn) * 0.8, float(m.btn))
	prev.pressed.connect(func(): _page(-1))
	pager.add_child(prev)
	page_lbl = UiKit.label("", "Small")
	page_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	pager.add_child(page_lbl)
	var nxt := UiKit.button("", "next", m, "Flat")
	nxt.custom_minimum_size = Vector2(float(m.btn) * 0.8, float(m.btn))
	nxt.pressed.connect(func(): _page(1))
	pager.add_child(nxt)

	guest = PanelContainer.new()
	guest.name = "Guest"
	guest.theme_type_variation = "Card"
	guest.mouse_filter = Control.MOUSE_FILTER_STOP
	guest.custom_minimum_size.x = float(m.news_w)
	guest.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	add_child(guest)
	if phone:
		head_btn.text = ""


func _open() -> bool:
	# 집 안에서는 처음에 서랍을 접어 둠(방의 왼쪽 벽과 난로를 가리지 않게). 누르면 펼침. 밖의 펼친 상태는 그대로 둠
	if ui.in_room():
		return bool(ui.state.get("news_room_open", false))
	# 사진기를 든 동안은 접음(찍은 결과가 이 자리에 뜸). 누르면 펼침. 내리면 들기 전 그대로
	if _cam_up():
		return bool(ui.state.get("news_cam_open", false))
	if ui.is_phone():
		return bool(ui.state.news_open)
	# 글 줄인 화면의 PC는 따로 셈(처음은 접힘). 글 꼴로 돌리면 1.0처럼 펼친 종이
	if UiToolBar.compact_on():
		return bool(ui.state.get("news_pc_c_open", false))
	return bool(ui.state.news_pc_open)


func _cam_up() -> bool:
	var w = ui.walk_node()
	return w != null and bool(w.get("cam_on"))


## 접힌 단추 꼴(새 기호와 수)인가: 폰, 또는 글 줄인 화면
func _small_head() -> bool:
	return ui.is_phone() or UiToolBar.compact_on()


func _toggle() -> void:
	if ui.in_room():
		ui.state.news_room_open = not bool(ui.state.get("news_room_open", false))
		ui.refresh()
		return
	if _cam_up():
		ui.state.news_cam_open = not bool(ui.state.get("news_cam_open", false))
		ui.refresh()
		return
	if not ui.is_phone() and UiToolBar.compact_on():
		ui.state.news_pc_c_open = not bool(ui.state.get("news_pc_c_open", false))
		ui.refresh()
		return
	if ui.is_phone():
		# 폰은 좁아 서랍을 하나만 펼침(AI를 접음)
		ui.state.news_open = not ui.state.news_open
		if ui.state.news_open:
			ui.state.ai_open = false
	else:
		ui.state.news_pc_open = not ui.state.news_pc_open
	ui.refresh()


func _page(d: int) -> void:
	var N: int = maxi(1, (Game.state.today.get("news", []) as Array).size())
	ui.state.news_idx = (int(ui.state.news_idx) + d + N) % N
	refresh()


func refresh() -> void:
	var s: Dictionary = Game.state
	var T: Dictionary = s.today
	var zid := ui.zone_id()
	var came: Array = T.get("came", {}).get(zid, [])
	var news: Array = T.get("news", [])
	var N := news.size()
	if int(ui.state.news_idx) >= N:
		ui.state.news_idx = 0
	var open := _open()
	# 소식 단추의 숫자(오늘 이 구역에 온 이웃 수)는 소식을 펼쳐 보면 그날은 지움(GD-46, 3차 회의 민영 "읽었으면 지워져야함").
	# 숫자는 날마다 그날 온 이웃으로 새로 셈(sim.start_day가 today를 비움)
	var seen_key := Num.js_str(s.year) + "-" + Num.js_str(s.day) + "-" + zid
	if open:
		ui.state.news_seen = seen_key
	if _small_head():
		head_btn.text = Num.js_str(came.size()) if came.size() > 0 and str(ui.state.get("news_seen", "")) != seen_key else ""
		head_btn.tooltip_text = "오늘의 소식"
	else:
		head_btn.text = "오늘의 소식"
	# 글이 바뀌면 글 뒤의 번짐도 그 폭으로
	UiShape.style_round(head_btn, m, float(m.btn) * 0.88, -1, false, 41)
	card.visible = open
	who.text = (Text.josa(ui.name_list(came, 3), "이/가") + " 왔어요") if came.size() > 0 else "아무도 오지 않았어요"
	who.tooltip_text = ", ".join(PackedStringArray(came.map(func(id): return Game.content.sp[id].name)))
	# 글 줄인 화면: 온 이웃은 아래 줄에 이름으로 다 있으니 문장을 숨김. 아무도 안 왔을 때만 그 한 줄
	who.visible = not UiToolBar.compact_on() or came.is_empty()
	_came_rows(came, zid)
	# 소식 줄 앞의 단계 기호(머무는 이웃, 깃든 이웃)
	for c in line_box.get_children():
		if c is UiKit.Stage:
			c.queue_free()
	if N > 0:
		var cur: Dictionary = news[int(ui.state.news_idx)]
		line.text = str(cur.text)
		var k := 2 if cur.id == "stay" else (3 if cur.id == "settled" else 0)
		if k > 0:
			var z: Dictionary = Game.content.zone(zid)
			var Z: Dictionary = s.z[zid]
			var due := false
			for sp in GameUi.shown_species(zid):
				if Z.here.has(sp.id) and Game.sim.stage(sp.id) == k and float(s.rec.get(sp.id, 0)) < k:
					due = true
			var st := UiKit.Stage.new(k, "due" if due else "done", float(m.stg))
			line_box.add_child(st)
			line_box.move_child(st, 0)
		line_box.visible = true
		pager.visible = N > 1
		page_lbl.text = str(int(ui.state.news_idx) + 1) + "/" + str(N)
	else:
		line_box.visible = false
	_guest()


## 오늘 온 이웃마다 한 줄: 오늘 바라봐 적었거나 지켜봤으면 눈 기호와 "오늘 적었어요"/"오늘 지켜봤어요", 아니면 어느 때 어디쯤 나오는지 귀띔.
## today 는 날마다 새로 차므로 지난 날의 줄은 남지 않음
func _came_rows(came: Array, zid: String) -> void:
	for c in came_box.get_children():
		came_box.remove_child(c)
		c.queue_free()
	came_box.visible = came.size() > 0
	var small := UiToolBar.compact_on()
	var s: Dictionary = Game.state
	var seen := 0
	for id in came:
		var sp: Dictionary = Game.content.sp[id]
		var done := seen_today(str(id))
		if done:
			seen += 1
		var r := UiKit.hbox(float(m.gap) * 0.9)
		r.name = "Came_" + str(id)
		var ic := UiKit.icon("eye", float(m.icon) * 0.8, NotebookTheme.C.accent if done else Color(NotebookTheme.C.line, 0.9))
		ic.name = "Seen" if done else "NotYet"
		ic.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		r.add_child(ic)
		var nm := UiKit.label(str(sp.name), "Small", NotebookTheme.C.ink if done else NotebookTheme.C.ink_2)
		nm.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		r.add_child(nm)
		var told := "오늘 적었어요" if recorded_today(str(id)) else "오늘 지켜봤어요"
		var hint := UiKit.label(told if done else hint_of(str(id), zid), "Small", NotebookTheme.C.accent if done else NotebookTheme.C.ink_2)
		hint.name = "Hint"
		hint.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		hint.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		r.add_child(hint)
		if small:
			# 귀띔은 한 겹 뒤로: 올려놓으면 풀이, 누르면 그 줄만 열고 닫음(폰은 올려놓기가 없음)
			var key := "news_hint_" + str(id)
			hint.visible = bool(ui.state.get(key, false))
			r.tooltip_text = str(sp.name) + " · " + hint.text
			r.mouse_filter = Control.MOUSE_FILTER_STOP
			r.gui_input.connect(func(ev: InputEvent):
				if (ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT) or (ev is InputEventScreenTouch and ev.pressed):
					ui.state[key] = not bool(ui.state.get(key, false))
					hint.visible = bool(ui.state[key])
					r.accept_event())
		came_box.add_child(r)
	if came.size() > 0:
		var sum: Control
		if small:
			# 눈 기호와 "1 / 3"
			sum = UiKit.hbox(float(m.gap) * 0.5)
			var ic := UiKit.icon("eye", float(m.icon) * 0.7, NotebookTheme.C.ink_2)
			ic.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			sum.add_child(ic)
			sum.add_child(UiKit.label(str(seen) + " / " + str(came.size()), "Small", NotebookTheme.C.ink_2))
			sum.tooltip_text = "오늘 본 이웃 " + str(seen) + " / " + str(came.size())
			sum.mouse_filter = Control.MOUSE_FILTER_PASS
		else:
			sum = UiKit.label("오늘 본 이웃 " + str(seen) + " / " + str(came.size()), "Small", NotebookTheme.C.ink_2)
			sum.tooltip_text = sum.text
		sum.name = "SeenCount"
		came_box.add_child(sum)


## 오늘 그 이웃을 보았는가: 도감에 적었거나 조용히 지켜봄(12월 14일 준형: 어제 적은 이웃을 지켜봐도 1.0.6에서는 안 셌음)
static func seen_today(sp_id: String) -> bool:
	return recorded_today(sp_id) or Num.truthy(Game.state.get("today", {}).get("watched", {}).get(sp_id))


## 오늘 그 이웃을 바라봐 도감에 적었는가(기록의 해와 날이 오늘)
static func recorded_today(sp_id: String) -> bool:
	var s: Dictionary = Game.state
	for info in s.get("recInfo", {}).get(sp_id, []):
		if info is Dictionary and float(info.get("year", -1)) == float(s.year) and float(info.get("day", -1)) == float(s.day):
			return true
	return false


## 못 본 이웃의 귀띔 한 줄: 나오는 때와 지금 머무는 칸의 땅(예: "아침, 저녁 · 논 근처", "밤 · 모래 근처")
static func hint_of(sp_id: String, zid: String) -> String:
	var sp: Dictionary = Game.content.sp[sp_id]
	var when := PackedStringArray()
	for p in sp.get("dayPart", []):
		var w: String = {"dawn": "아침", "day": "낮", "dusk": "저녁", "night": "밤"}.get(str(p), "")
		if w != "":
			when.append(w)
	# 아침부터 저녁까지 나오면 "하루 내내". 낮, 저녁, 밤처럼 셋이어도 아침이 빠지면 때를 하나씩 말함
	var all_day: bool = ["dawn", "day", "dusk"].all(func(p): return p in sp.get("dayPart", []))
	var out := "하루 내내" if all_day else ", ".join(when)
	var Z: Dictionary = Game.state.z.get(zid, {})
	var h = Z.get("here", {}).get(sp_id)
	if h is Dictionary and h.has("cell"):
		var tid := str(Z.get("tiles", {}).get(str(h.cell), ""))
		var t: Dictionary = Game.content.zone(zid).get("tile", {}).get(tid, {})
		if t.has("name"):
			out += " · " + str(t.name) + " 근처"
	return out


func _guest() -> void:
	for c in guest.get_children():
		c.queue_free()
	var s: Dictionary = Game.state
	var zid := ui.zone_id()
	var z: Dictionary = Game.content.zone(zid)
	var Z: Dictionary = s.z[zid]
	var v := UiKit.vbox(float(m.gap) * 0.6)
	var any := false
	var g = Z.get("guest")
	if g is Dictionary and g.get("state") == "waiting":
		any = true
		var gd: Dictionary = z.get("earn", {}).get("guest", {"name": "손님"})
		var hit = Game.sim.guest_hit_preview(zid)
		var n: Dictionary = Game.rules.counts(zid)
		# 아이템 id 는 내용을 읽을 때 sign(푯말), blind(가림막)로 바뀜(core/content.gd). 규칙(sim.gd)도 이 이름으로 봄
		var has_sign := Rules.g(n, "@sign") > 0
		var has_blind := Rules.g(n, "@blind") > 0
		v.add_child(UiKit.label(Text.josa(str(gd.name), "이/가") + " 왔어요", "Title"))
		if zid == "field":
			var said := "푯말이나 가림막이 있으면 덜 깎여요."
			if has_sign and has_blind:
				said = "푯말과 가림막 덕에 덜 깎여요."
			elif has_sign:
				said = "푯말 덕에 덜 깎여요."
			elif has_blind:
				said = "가림막 덕에 덜 깎여요."
			v.add_child(UiKit.para(said, "Small"))
		else:
			v.add_child(UiKit.para("내버려 둬도 편안함이 깎여요.", "Small"))
		var row := UiKit.hbox(m.gap)
		var send := UiKit.button("돌려보낸다", "", m, "Primary")
		send.name = "GuestSend"
		send.pressed.connect(func(): _answer(false))
		row.add_child(send)
		var take := UiKit.button("받는다 · 돈 +" + Num.js_str(Game.cfg.income.guest) + ", 편안함 -" + Num.js_str(hit), "", m)
		take.name = "GuestTake"
		take.pressed.connect(func(): _answer(true))
		row.add_child(take)
		v.add_child(row)
	var it = Z.get("intruder")
	if it is Dictionary and it.has("id"):
		any = true
		var idef: Dictionary = Game.content.intruder.get(it.id, {})
		var zi: Dictionary = z.get("intruder", {}) if z.get("intruder") is Dictionary else {}
		v.add_child(UiKit.label("불청객: " + str(idef.get("name", it.id)), "Title"))
		# 작은 글이 붙는 날과 내일 떠나는 날은 해로움 줄을 빼서 세 줄을 넘지 않게 함
		var note: String = Game.sim.intruder_note(zid)
		if note == "" and Game.sim.intruder_status(zid) != "leaving":
			v.add_child(UiKit.para(str(idef.get("harm", zi.get("harm", "이웃의 편안함이 깎인다"))) + ".", "Small"))
		# 땅을 보고 들어온 까닭 한 줄(GD-46)
		var why: String = Game.sim.intruder_why(zid)
		if why != "":
			var wl := UiKit.para(why, "Small")
			wl.name = "IntruderWhy"
			v.add_child(wl)
		var fix := UiKit.button("걷어 낸다 · 돈 " + Num.js_str(Game.sim.intruder_cost(zid)), "", m, "Primary")
		fix.name = "IntruderFix"
		fix.pressed.connect(_fix)
		v.add_child(fix)
		if note != "":
			var nl := UiKit.para(note, "Small")
			nl.name = "IntruderNote"
			v.add_child(nl)
	# 손님, 불청객의 종이도 사진기를 든 동안은 같은 까닭으로 감춤
	guest.visible = any and not _cam_up()
	if any:
		guest.add_child(v)
	else:
		v.free()


func _answer(take: bool) -> void:
	var r = Game.sim.answer_guest(ui.zone_id(), take)
	if r != null and r is Dictionary:
		if Num.truthy(r.get("take")):
			Bus.toast.emit("손님을 받았어요 · 돈 +" + Num.js_str(Game.cfg.income.guest), "오늘 이웃들은 조금 불편해해요.", 0)
		else:
			Bus.toast.emit("손님을 돌려보냈어요", "이웃이 조용히 지내요.", 0)
		Bus.actors.emit()
	Bus.ui.emit()


func _fix() -> void:
	var r: Dictionary = Game.sim.fix_intruder(ui.zone_id())
	var msg := str(r.get("msg", ""))
	var sub := str(r.get("sub", ""))
	if bool(r.get("ok", false)) and Game.sim.intruder_land != null and ui.is_phone():
		# 폰의 알림은 첫 줄만 보이므로, 무엇을 줄이면 덜 오는지(GD-46)까지 두 줄로 한 번에 보임
		ui.toasts.push(msg + ". " + sub, "", 8000, "two")
	else:
		Bus.toast.emit(msg, sub, 0)
	Bus.ui.emit()
