class_name UiGuide
extends PanelContainer
## 길잡이의 할 일 카드(GD-46). 화면 위쪽 가운데의 작은 종이 한 장. 첫 아침 안내 종이와 같은 결(Card, 작은 칸으로 보는 진행).
##   하는 동안: 이웃 얼굴, "논 2칸 만들기" 0/2(두 줄까지), 막대와 드는 돈, 닫기
##   다 하면: "다 됐어요", "이제 두루미를 기다려 봐요", 그대로인 이웃의 작은 기호. DONE_SEC 뒤 저절로 닫힘
## 상태는 ui.state.plan(UiAiPanel 이 셈하고 이 카드는 보이기만 함). 판 위의 밝은 칸과 손가락은 TendPlan.

const DONE_SEC := 2.4
const ROWS := 2

var ui: GameUi
var m: Dictionary
var _mg: Rect2
var face_box: Control
var col: VBoxContainer
var close_btn: Button
var _face := ""


func setup(u: GameUi, metrics: Dictionary, mg: Rect2) -> void:
	ui = u
	m = metrics
	_mg = mg
	name = "Guide"
	theme_type_variation = "Card"
	mouse_filter = Control.MOUSE_FILTER_STOP
	visible = false
	var row := UiKit.hbox(float(m.gap))
	add_child(row)
	face_box = Control.new()
	face_box.name = "Face"
	face_box.custom_minimum_size = Vector2.ONE * float(m.btn) * 1.05
	face_box.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	face_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(face_box)
	col = UiKit.vbox(float(m.gap) * 0.25)
	col.name = "Col"
	col.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(col)
	close_btn = UiKit.button("", "close", m, "Flat")
	close_btn.name = "GuideClose"
	close_btn.tooltip_text = "길잡이 닫기"
	close_btn.custom_minimum_size = Vector2.ONE * float(m.btn)
	close_btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	close_btn.pressed.connect(func(): ui.ai.close_guide())
	row.add_child(close_btn)


func refresh() -> void:
	var p: Dictionary = ui.state.get("plan", {})
	var s: PlanSteps = p.get("steps")
	visible = s != null and Game.mode == Game.MODE_TEND and not ui.in_room()
	if not visible:
		return
	if _face != s.sp:
		_face = s.sp
		for c in face_box.get_children():
			c.queue_free()
		var f := UiPortrait.make(s.sp, face_box.custom_minimum_size.x)
		face_box.add_child(f)
		f.set_anchors_preset(Control.PRESET_FULL_RECT)
	for c in col.get_children():
		col.remove_child(c)
		c.queue_free()
	if bool(p.get("done", false)):
		_fill_done(s, p)
	else:
		_fill_work(s, p)
	_place()


func _fill_work(s: PlanSteps, p: Dictionary) -> void:
	var jobs := s.jobs()
	# 세 가지 땅이면 아직 남은 것을 먼저, 두 줄까지
	var show_jobs := jobs
	if jobs.size() > ROWS:
		show_jobs = jobs.filter(func(j): return j.done < j.n) + jobs.filter(func(j): return j.done >= j.n)
	for j in show_jobs.slice(0, ROWS):
		var h := UiKit.hbox(float(m.gap) * 0.6)
		h.name = "Job_" + str(j.to)
		col.add_child(h)
		var ok: bool = j.done >= j.n
		var mk := UiTileIcons.Mark.new(j.to, TendMode.swatch(j.to), float(m.icon) * 0.95)
		mk.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		h.add_child(mk)
		var l := UiKit.label(UiPlanLook.job_text(s.zone, j.to, j.n), "", NotebookTheme.C.ink_2 if ok else NotebookTheme.C.ink)
		l.name = "JobText"
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		h.add_child(l)
		var sp := Control.new()
		sp.custom_minimum_size.x = float(m.gap) * 0.5
		h.add_child(sp)
		var c := UiKit.label("%d/%d" % [j.done, j.n], "", NotebookTheme.C.accent)
		c.name = "Count"
		h.add_child(c)
	var foot := UiKit.hbox(float(m.gap) * 0.6)
	foot.name = "Foot"
	col.add_child(foot)
	_meter(foot, p)
	var gap := Control.new()
	gap.custom_minimum_size.x = float(m.gap) * 0.4
	foot.add_child(gap)
	foot.add_child(UiKit.icon("coin", float(m.icon) * 0.75, NotebookTheme.C.coin))
	var cost := float(p.get("cost", 0.0))
	var money := UiKit.label(("+" if cost < 0 else "") + Num.js_str(absf(cost)), "")
	money.name = "Cost"
	money.tooltip_text = UiPlanLook.cost_text(cost)
	foot.add_child(money)


func _fill_done(s: PlanSteps, p: Dictionary) -> void:
	var h := UiKit.hbox(float(m.gap) * 0.8)
	col.add_child(h)
	_meter(h, p)
	var t := UiKit.label(UiPlanLook.DONE, "", NotebookTheme.C.accent)
	t.name = "Done"
	t.add_theme_font_override("font", NotebookTheme.font("title"))
	h.add_child(t)
	var w := UiKit.label(UiPlanLook.wait_text(s.sp, bool(p.get("rose", false))), "")
	w.name = "Wait"
	col.add_child(w)
	var kept := UiPlanLook.kept(s.res, s.sp)
	if kept.is_empty():
		return
	var k := UiKit.hbox(float(m.gap) * 0.25)
	k.name = "Kept"
	k.tooltip_text = Text.join_names(kept.map(func(id): return str(Game.content.sp[id].name)))
	col.add_child(k)
	for id in kept:
		k.add_child(UiKit.icon(UiTileIcons.KIND_ICON.get(str(Game.content.sp[id].get("kind", "bird")), "bird"), float(m.icon) * 0.55, NotebookTheme.C.ink_2))
	k.add_child(UiKit.label(UiPlanLook.KEPT, "Small", NotebookTheme.C.ink_2))


func _meter(box: Control, p: Dictionary) -> void:
	var b := UiPlanLook.Bar.new(float(p.get("fill", 0.0)), float(m.meter) * 1.3, p)
	b.name = "Bar"
	box.add_child(b)


## 위 띠의 빈자리(정보 종이와 오른쪽 단추 사이) 가운데. 좁으면 그 아래 가운데
func _place() -> void:
	if not is_inside_tree():
		return
	reset_size()
	size = get_combined_minimum_size()
	position = slot(size).position


## 이 크기의 카드가 놓일 자리
func slot(sz: Vector2) -> Rect2:
	var vp := get_viewport_rect().size
	var gap := float(m.gap)
	var left := _mg.position.x
	var right := vp.x - _mg.size.x
	if ui.top != null and ui.top.info != null and ui.top.right != null:
		left = ui.top.info.get_global_rect().end.x + gap
		right = ui.top.right.get_global_rect().position.x - gap
	if right - left >= sz.x:
		return Rect2(Vector2(clampf((vp.x - sz.x) * 0.5, left, right - sz.x), maxf(gap * 0.5, _mg.position.y - gap)), sz)
	return Rect2(Vector2(clampf((vp.x - sz.x) * 0.5, _mg.position.x, maxf(_mg.position.x, vp.x - _mg.size.x - sz.x)), _mg.position.y + float(m.top_h) + gap), sz)


## 칸을 고를 때 비킬 자리. 카드가 아직 없으면 어림
func rect() -> Rect2:
	return get_global_rect() if visible else slot(Vector2(float(m.btn) * 6.2, float(m.btn) * 1.7))


func _process(dt: float) -> void:
	if not visible:
		return
	if not ui.modal_open():
		_place()
	var p: Dictionary = ui.state.get("plan", {})
	if bool(p.get("done", false)) and not ui.modal_open():
		p.done_t = float(p.get("done_t", 0.0)) + dt
		if p.done_t >= DONE_SEC:
			ui.ai.close_guide()
