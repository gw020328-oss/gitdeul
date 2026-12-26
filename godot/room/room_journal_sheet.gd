class_name RoomJournalSheet
extends UiSheet
## 관찰 일지 창(GD-46). 한 쪽에 그날 본 이웃의 그림, 처음 본 이웃과 단계가 오른 이웃의 표시, 받은 돈.
## 아직 안 쓴 날에는 맨 끝 쪽이 오늘의 쪽이고 "쓰기" 한 번이면 끝남. 쓰면 창을 닫고 쉼(rest_requested). 지원금이 나온 날은 그것을 한 번 보인 뒤에.
## 규칙은 Journal(core/journal.gd). 방의 시점과 쉬기는 room.gd가 함.

signal rest_requested

const MAX_PICS := 4

## 보고 있는 쪽(0부터. 안 쓴 오늘의 쪽은 pages.size())
var at := 0
## 지원금을 막 받은 쪽이면 그 쪽
var grant: Dictionary = {}


func _init() -> void:
	compact = true
	compact_w = 0.5


func title() -> String:
	return "관찰 일지"


func show_journal() -> void:
	grant = {}
	at = _last()
	open()


func _last() -> int:
	var n := Journal.pages(Game.state).size()
	return n - 1 if Journal.written_today(Game.state) else n


func _is_draft() -> bool:
	return at >= Journal.pages(Game.state).size()


func _fill(b: VBoxContainer) -> void:
	if not grant.is_empty():
		_fill_grant(b)
		return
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
	if ids.is_empty():
		row.add_child(UiKit.label("만난 이웃이 없어요", "Small", NotebookTheme.C.ink_2))
	for id in ids.slice(0, MAX_PICS):
		row.add_child(_neighbor(str(id), int(up.get(id, 0)), id in pg.new))
	if ids.size() > MAX_PICS:
		row.add_child(UiKit.label("외 %d" % (ids.size() - MAX_PICS), "Small", NotebookTheme.C.ink_2))
	var foot := UiKit.hbox(float(m.gap) * 1.5)
	b.add_child(foot)
	foot.add_child(_coin(float(pg.m)))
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


func _fill_grant(b: VBoxContainer) -> void:
	var v := UiKit.vbox(float(m.gap))
	v.name = "Grant"
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.custom_minimum_size.y = float(m.btn) * 2.6
	b.add_child(v)
	var pips := Pips.new(int(Journal.cfg().every), int(Journal.cfg().every), float(m.icon))
	pips.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	v.add_child(pips)
	var h := UiKit.hbox(float(m.gap) * 0.5)
	h.alignment = BoxContainer.ALIGNMENT_CENTER
	h.add_child(UiKit.icon("coin", float(m.icon) * 2.0, NotebookTheme.C.coin))
	var big := UiKit.label("+" + Num.js_str(grant.g), "Title")
	big.add_theme_font_size_override("font_size", int(float(m.title) * 1.8))
	h.add_child(big)
	v.add_child(h)
	var t := UiKit.label("일지 %d쪽이 모여 지원금을 받았어요" % Journal.pages(Game.state).size(), "")
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(t)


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


func _coin(v: float) -> Control:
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
	if not grant.is_empty():
		var g := make_button("좋아요", _finish, true)
		g.name = "GrantOk"
		return [g]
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
	elif at == _last() and Journal.written_today(Game.state) and not RoomRules.next_phase(Game.sim).is_empty():
		var r := make_button("쉬기", _finish)
		r.name = "Rest"
		out.append(r)
	return out


## 오늘의 쪽을 씀
func write() -> void:
	var pg := Journal.write(Game.state)
	if pg.is_empty():
		return
	var sv := Survey.submit(Game.state)  # 들녘의 집에서는 흔적 조사 기록도 함께 냄
	Game.store.save_now()
	Bus.ui.emit()
	if sv.has("step"):
		Bus.footprint.emit(sv.step)
	if pg.has("g"):
		grant = pg
		rebuild()
		return
	Bus.toast.emit("일지를 썼어요", "돈 +" + Num.js_str(float(pg.m) + float(sv.get("m", 0)) + float(sv.get("g", 0))), 0)
	_finish()


func _finish() -> void:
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
