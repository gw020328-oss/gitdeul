class_name RoomJournalSheet
extends UiSheet
## 관찰 일지 창(GD-46). 한 쪽에 그날 본 이웃의 그림, 처음 본 이웃과 단계가 오른 이웃의 표시, 받은 돈.
## 아직 안 쓴 날에는 맨 끝 쪽이 오늘의 쪽. "쓰기"를 누르면 창은 그대로이고 그날의 일이 손글씨로 적힌 뒤(한 번 더 누르면 바로 끝) 도장과 받은 돈이 나옴.
## 쉬기(rest_requested)는 다 쓴 뒤 "쉬기"를 눌렀을 때만. 적히는 글과 돈의 규칙은 Journal(core/journal.gd). 방의 시점과 쉬기는 room.gd가 함.

signal rest_requested

const MAX_PICS := 4
## 손글씨가 다 적히는 시간과 도장이 찍히는 시간(초). 합쳐 1.5 안
const WRITE_SEC := 1.2
const STAMP_SEC := 0.2

## 보고 있는 쪽(0부터. 안 쓴 오늘의 쪽은 pages.size())
var at := 0
## 손글씨가 적히는 중인가
var writing := false
## 직접 남길 한 줄(쓰기 전). 쪽을 넘기거나 창을 닫았다 열어도 그날 동안 남음
var memo := ""
var _memo_day := ""
var _memo_state: Dictionary
var _lines: Array[Label] = []
## 다 적힌 뒤에 나타나는 것(도장, 받은 돈)
var _after: Array[Control] = []
var _tw: Tween
var _skip: Control


func _init() -> void:
	compact = true
	compact_w = 0.5


func title() -> String:
	return "관찰 일지"


func show_journal() -> void:
	_stop_writing()
	var day := "%d-%d" % [int(Game.state.year), int(Game.state.day)]
	if day != _memo_day or not is_same(_memo_state, Game.state):
		_memo_day = day
		_memo_state = Game.state
		memo = ""
	at = _last()
	open()


func close() -> void:
	_stop_writing()
	super.close()


## 다시 채우면(배치가 바뀜, 쪽을 넘김) 적히던 것은 다 적힌 모습으로
func rebuild() -> void:
	_stop_writing()
	super.rebuild()


func _last() -> int:
	var n := Journal.pages(Game.state).size()
	return n - 1 if Journal.written_today(Game.state) else n


func _is_draft() -> bool:
	return at >= Journal.pages(Game.state).size()


func _fill(b: VBoxContainer) -> void:
	_lines.clear()
	_after.clear()
	var pg: Dictionary = Journal.draft(Game.state) if _is_draft() else Journal.pages(Game.state)[at]
	var up := {}
	for id in pg.new:
		up[id] = 1
	for u in pg.up:
		up[u[0]] = int(u[1])
	b.add_child(UiKit.label("%d해째 %d일째" % [int(pg.y), int(pg.d)], "Small", NotebookTheme.C.ink_2))
	# 표시가 있는 이웃을 앞에
	var ids: Array = up.keys() + pg.seen.filter(func(id): return not up.has(id))
	var row := UiKit.hbox(float(m.gap))
	row.name = "Seen"
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.custom_minimum_size.y = float(m.btn) * 2.6
	b.add_child(row)
	if not _is_draft():
		_fill_lines(b, pg)
	# 다 쓴 쪽에서는 손글씨가 말하므로 빈 그림 줄을 걷음
	row.visible = _is_draft() or not ids.is_empty()
	if ids.is_empty():
		row.add_child(UiKit.label("만난 이웃이 없어요", "Small", NotebookTheme.C.ink_2))
	for id in ids.slice(0, MAX_PICS):
		row.add_child(_neighbor(str(id), int(up.get(id, 0)), id in pg.new))
	if ids.size() > MAX_PICS:
		row.add_child(UiKit.label("외 %d" % (ids.size() - MAX_PICS), "Small", NotebookTheme.C.ink_2))
	var foot := UiKit.hbox(float(m.gap) * 1.5)
	b.add_child(foot)
	var pay := _pay(float(pg.m) + float(pg.get("sm", 0)))
	foot.add_child(pay)
	if not _is_draft():
		_after.append(pay)
	# 안 낸 흔적 조사 기록은 일지와 함께 나감(GD-46, core/survey.gd): 조사함 기호와 장 수
	if _is_draft() and Survey.pending(Game.state) > 0:
		var sv := UiKit.hbox(float(m.gap) * 0.3)
		sv.name = "Survey"
		sv.add_child(UiKit.icon("survey_box", float(m.icon), NotebookTheme.C.ink))
		sv.add_child(UiKit.label(str(Survey.pending(Game.state)), "Title"))
		foot.add_child(sv)
	foot.add_child(_spacer())
	var every := int(Journal.cfg().every)
	var n := at if _is_draft() else at + 1
	var pips := Pips.new(every, n % every if n == 0 or n % every != 0 else every, float(m.icon) * 0.55)
	pips.name = "Pips"
	foot.add_child(pips)
	foot.add_child(UiKit.icon("coin", float(m.icon), NotebookTheme.C.coin))
	foot.add_child(UiKit.label("+" + Num.js_str(Journal.cfg().grant), "Small"))
	if _is_draft():
		b.add_child(_memo_edit())


## 쓴 쪽의 손글씨. 오른쪽에 그날의 도장(결산 창과 같은 것)
func _fill_lines(b: VBoxContainer, pg: Dictionary) -> void:
	var h := UiKit.hbox(float(m.gap))
	h.name = "Written"
	b.add_child(h)
	var v := UiKit.vbox(float(m.gap) * 0.3)
	v.name = "Lines"
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(v)
	for t in Journal.lines(pg, Game.content.sp, func(z): return str(Game.content.zone(z).name)):
		_line(v, t)
	if str(pg.get("memo", "")) != "":
		_line(v, str(pg.memo), NotebookTheme.C.link).name = "Memo"
	var st := UiSettlement.DayStamp.new("%d해째" % int(pg.y), "%d일" % int(pg.d), float(m.btn) * 1.3)
	st.name = "Stamp"
	st.offset_transform_enabled = true
	st.offset_transform_pivot_ratio = Vector2(0.5, 0.5)
	h.add_child(st)
	_after.append(st)
	if pg.has("g"):
		var g := UiKit.label("일지 %d쪽이 모여 지원금을 받았어요. 돈 +%s" % [at + 1, Num.js_str(pg.g)], "", NotebookTheme.C.accent)
		g.name = "Grant"
		b.add_child(g)
		_after.append(g)


func _line(v: VBoxContainer, t: String, color: Color = NotebookTheme.C.ink) -> Label:
	var l := UiKit.para(t, "Note")
	l.add_theme_color_override("font_color", color)
	# 적히는 동안에도 줄이 바뀌는 자리와 높이가 그대로이게
	l.visible_characters_behavior = TextServer.VC_CHARS_AFTER_SHAPING
	v.add_child(l)
	_lines.append(l)
	return l


## 직접 남기는 한 줄
func _memo_edit() -> LineEdit:
	var e := LineEdit.new()
	e.name = "MemoEdit"
	e.max_length = Journal.MEMO_MAX
	e.text = memo
	e.placeholder_text = "남기고 싶은 한 줄 (안 적어도 돼요)"
	e.custom_minimum_size.y = float(m.btn)
	e.add_theme_font_size_override("font_size", int(m.body))
	e.text_changed.connect(func(t: String): memo = t)
	e.text_submitted.connect(func(_t): e.release_focus())
	return e


func _neighbor(id: String, k: int, fresh: bool) -> Control:
	var v := UiKit.vbox(2)
	v.name = "N_" + id
	var pic := UiPortrait.make(id, float(m.btn) * 1.6)
	pic.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	v.add_child(pic)
	var nm := UiKit.label(str(Game.content.sp[id].name) if Game.content.sp.has(id) else id, "Small")
	nm.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(nm)
	var h := UiKit.hbox(float(m.gap) * 0.3)
	h.alignment = BoxContainer.ALIGNMENT_CENTER
	h.custom_minimum_size.y = float(m.stg)
	v.add_child(h)
	if k > 0:
		h.add_child(UiKit.Stage.new(k, "done", float(m.stg)))
		h.add_child(UiKit.label("처음" if fresh else str(Game.content.words.STG[k]), "Small", NotebookTheme.C.accent))
	return v


## 받는 돈. 0이면 +0 대신 언제 받는지
func _pay(v: float) -> Control:
	if v <= 0.0:
		var l := UiKit.label("이웃을 만난 날에는 돈을 받아요", "Small", NotebookTheme.C.ink_2)
		l.name = "NoPay"
		return l
	var h := UiKit.hbox(float(m.gap) * 0.3)
	h.name = "Pay"
	h.add_child(UiKit.icon("coin", float(m.icon), NotebookTheme.C.coin))
	h.add_child(UiKit.label("+" + Num.js_str(v), "Title"))
	return h


func _spacer() -> Control:
	var c := Control.new()
	c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return c


func buttons() -> Array:
	var out := []
	if _last() > 0:
		for d in [-1, 1]:
			var b := UiKit.button("", "prev" if d < 0 else "next", m, "Flat")
			b.name = "Prev" if d < 0 else "Next"
			b.disabled = at + d < 0 or at + d > _last()
			b.pressed.connect(func():
				at = clampi(at + d, 0, _last())
				rebuild())
			out.append(b)
			if d < 0:
				out.append(UiKit.label("%d / %d" % [at + 1, _last() + 1], "Small"))
	out.append(_spacer())
	if _is_draft():
		var w := make_button("쓰기", write, true, "pen")
		w.name = "Write"
		out.append(w)
	elif at == _last() and Journal.written_today(Game.state):
		# 밤에는 넘어갈 때가 없어 닫기만
		if not RoomRules.next_phase(Game.sim).is_empty():
			var why := UiKit.label("다음 때까지 시간이 빨리 가요", "Small")
			why.name = "RestWhy"
			out.append(why)
			var r := make_button("쉬기", _rest)
			r.name = "Rest"
			out.append(r)
		var c := make_button("닫기", close, true)
		c.name = "Done"
		out.append(c)
	return out


## 오늘의 쪽을 씀. 창은 그대로 두고 그 쪽에 손글씨가 적힘
func write() -> void:
	var f := ui.typing_field()
	if f != null:
		f.release_focus()  # 화면 자판을 내림
	var pg := Journal.write(Game.state, memo)
	if pg.is_empty():
		return
	var sv := Survey.submit(Game.state)
	Journal.note_survey(Game.state, pg, sv)  # 들녘의 집에서는 흔적 조사 기록도 함께 냄
	memo = ""
	Game.store.save_now()
	at = _last()
	rebuild()
	_start_writing()
	Bus.ui.emit()
	if sv.has("step"):
		Bus.footprint.emit(sv.step)


# ---------------------------------------------------------------- 손글씨가 적히는 모습

func _start_writing() -> void:
	writing = true
	for c in _after:
		c.modulate.a = 0.0
	btn_row.modulate.a = 0.0
	# 적히는 동안의 누름은 어디를 눌러도 "바로 끝". 안 보이는 단추가 눌리지 않게 창 위를 덮음
	if _skip == null:
		_skip = Control.new()
		_skip.name = "Skip"
		_skip.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		_skip.mouse_filter = Control.MOUSE_FILTER_STOP
		_skip.gui_input.connect(func(e: InputEvent):
			# 손가락도 흉내 마우스로 옴. 손가락 사건까지 받으면 같은 누름이 두 번 셈
			if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
				_stop_writing())
		add_child(_skip)
	_skip.visible = true
	ink(0.0)
	_tw = create_tween()
	_tw.tween_method(ink, 0.0, 1.0, WRITE_SEC)
	_tw.tween_callback(_show_after)
	var st := sheet.find_child("Stamp", true, false) as Control
	_tw.tween_property(st, "offset_transform_scale", Vector2.ONE, STAMP_SEC).from(Vector2.ONE * 1.6).set_ease(Tween.EASE_IN)
	_tw.tween_callback(_stop_writing)


## 손글씨를 몫(0~1)만큼 보임. 윗줄부터 차례로
func ink(k: float) -> void:
	var total := 0
	for l in _lines:
		total += l.text.length()
	var n := int(total * k)
	for l in _lines:
		l.visible_characters = clampi(n, 0, l.text.length())
		n -= l.text.length()


func _show_after() -> void:
	for c in _after:
		c.modulate.a = 1.0


## 다 적힌 모습으로 둠
func _stop_writing() -> void:
	if not writing:
		return
	writing = false
	if _tw != null:
		_tw.kill()
		_tw = null
	_skip.visible = false
	for l in _lines:
		l.visible_characters = -1
	_show_after()
	(sheet.find_child("Stamp", true, false) as Control).offset_transform_scale = Vector2.ONE
	btn_row.modulate.a = 1.0


func _rest() -> void:
	close()
	rest_requested.emit()


## 쌓인 쪽: 작은 종이 몇 장 가운데 몇 장이 찼는지
class Pips:
	extends Control
	var n := 7
	var full := 0
	var s := 12.0

	func _init(count: int, filled: int, side: float) -> void:
		n = count
		full = filled
		s = side
		custom_minimum_size = Vector2(n * s * 1.25, s * 1.35)
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		size_flags_vertical = Control.SIZE_SHRINK_CENTER

	func _draw() -> void:
		for i in n:
			var r := Rect2(i * s * 1.25 + 1.0, (size.y - s * 1.3) * 0.5, s, s * 1.3)
			if i < full:
				draw_rect(r, NotebookTheme.C.accent)
			else:
				draw_rect(r, NotebookTheme.C.line, false, 2.0)
