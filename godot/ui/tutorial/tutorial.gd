class_name UiTutorial
extends PanelContainer
## 첫 아침(웹 판 tutorial.js)에 장 다섯의 꼴을 입힌 것(GD-46). 차례 여덟과 "실제로 해 봐야 넘어감"은 그대로 둠.
## 장: 1 걷기와 둘러보기(차례 1, 2), 2 이웃 만나기(3, 4, 5), 3 가꾸기(6의 칸 둘과 볏짚), 4 예보(6의 뒤, tut.fc), 5 하루 마치기(7, 8과 정리 한 장).
## 안내는 왼쪽 위(소식 자리)의 작은 종이 한 장: 장 진행(n/5), 장 제목, 두 줄 이하의 말, 할 일 단추, 건너뛰기(두 번 눌러 확인).
## 가리키기: 눌러야 할 단추에 고리를 두르고 다른 띠는 어둡게(Coach), 쇠기러기 논에는 땅 위의 고리. 헤매면 잠시 뒤 귀띔.
## 어디까지 했는지는 Game.state.tut 에 저장(step, 예보 장의 fc, 도감을 열었는지 dex). 껐다 켜면 그 장부터 이어짐.
## 첫 아침에 다루지 않는 것은 처음 마주칠 때 한 줄로 한 번만(TIPS. 이때는 화면 아래 한 줄).

const SP := "wfgoose"
const CRANE := "crane"
const CHAPTER_STEP := [1, 3, 6, 6, 7]   # 장마다 첫 차례
const U := 2.7   # 땅 단위 하나 = 2.7m (WalkCfg.U)
## 말과 기호의 표는 words.gd(UiTutorialWords) 한곳에 둠. 여기의 이름은 시험과 다른 파일이 읽는 짧은 이름
const CHAPTERS := UiTutorialWords.CHAPTERS
const LINES := UiTutorialWords.LINES
const LAYOUT_LINES := UiTutorialWords.LAYOUT_LINES
const BTN_KEEP := UiTutorialWords.BTN_KEEP
const BTN_NEXT := UiTutorialWords.BTN_NEXT
const BTN_GOT := UiTutorialWords.BTN_GOT
const SKIP := UiTutorialWords.SKIP
const SKIP_AGAIN := UiTutorialWords.SKIP_AGAIN

var ui: GameUi
var m: Dictionary
var _mg: Rect2
var box: VBoxContainer
## 장 머리(장 진행, 장 제목, 다섯 칸)와 건너뛰기. 첫 아침이 아닐 때(처음 마주칠 때 한 줄)는 숨김
var head: HBoxContainer
var line: Label
## 안내 줄 앞의 기호(그 줄이 가리키는 단추의 그림, 배우는 기호)
var glyph_box: HBoxContainer
## 장 진행 표시(n/5, 장 제목, 다섯 칸: 지금 장은 짙게, 한 장은 채운 빛, 남은 장은 옅게)
var steps_box: HBoxContainer
var act_row: HBoxContainer
var act_btn: Button
var skip_btn: Button
## 단추 고리와 어둡게 하는 막(Coach), 장이 바뀔 때 잠깐 뜨는 장 제목 띠(band)
var coach: Coach
var band: PanelContainer
var band_lbl: Label
## 정리 한 장(recap.gd)
var recap: UiTutorialRecap
var t := 0.0
var yaw_acc := 0.0
var last_yaw = null
## 다시 지어도 남게 GameUi.state 에 둠
var watched: bool:
	get:
		return bool(ui.state.get("tut_watched", false))
	set(v):
		ui.state.tut_watched = v
var _btn_fn := Callable()
var _shown := ""
var _bar := false
var _coach_mode := false
## 종이를 해 보기(lessons.gd)가 쓰는 중
var _lesson := false
var _teaching := ""
## 그림 찍기가 사람의 설정 파일을 건드리지 않고 걷는 방식을 정할 때(""이면 설정을 따름)
static var test_walk_mode := ""
var _tip_until := 0.0
var _poll := 0.0
var _skip_arm := 0.0
var _band_t := 0.0
var _clock := 0.0
var _dt := 0.0
## 땅 위의 고리(쇠기러기 논의 앞쪽)
var _mark: MeshInstance3D
## 고리의 가운데를 쇠기러기 칸 가운데에서 이만큼 떨어뜨림(미터). 고리의 어디를 눌러 걸어가도 이웃이 놀라지 않는 데서 멈춤.
## 눌러 걷기는 띄운 고리 너머의 땅에 닿아 고리보다 조금 더 감(tests/test_ui_tutorial_ring.gd 가 잼)
const MARK_AWAY := 9.0
const MARK_R := 1.9
var care_tab: bool:
	get:
		return bool(ui.state.get("tut_care", false))
	set(v):
		ui.state.tut_care = v


func setup(u: GameUi, metrics: Dictionary, mg: Rect2) -> void:
	ui = u
	m = metrics
	_mg = mg
	name = "Tutorial"
	theme_type_variation = "Card"
	mouse_filter = Control.MOUSE_FILTER_STOP
	visible = false
	box = UiKit.vbox(float(m.gap) * 0.5)
	box.name = "Box"
	add_child(box)
	head = UiKit.hbox(float(m.gap) * 0.6)
	head.name = "Head"
	head.visible = false
	box.add_child(head)
	steps_box = UiKit.hbox(float(m.gap) * 0.5)
	steps_box.name = "Steps"
	steps_box.visible = false
	steps_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(steps_box)
	skip_btn = UiKit.button(SKIP, "", m, "Flat")
	skip_btn.name = "Skip"
	skip_btn.pressed.connect(_on_skip)
	head.add_child(skip_btn)
	var body := UiKit.hbox(float(m.gap) * 0.6)
	body.name = "Body"
	box.add_child(body)
	glyph_box = UiKit.hbox(float(m.gap) * 0.3)
	glyph_box.name = "Glyph"
	glyph_box.visible = false
	body.add_child(glyph_box)
	line = UiKit.para("", "")
	line.name = "Line"
	line.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	line.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	body.add_child(line)
	act_row = UiKit.hbox(float(m.gap))
	act_row.name = "ActRow"
	act_row.alignment = BoxContainer.ALIGNMENT_END
	box.add_child(act_row)
	act_btn = UiKit.button("", "", m, "Primary")
	act_btn.name = "Act"
	act_btn.pressed.connect(func():
		if _btn_fn.is_valid():
			_btn_fn.call())
	act_row.add_child(act_btn)
	# 고리와 띠는 이 종이의 자리 맞춤(PanelContainer)을 받지 않게 top_level 로 둠. 종이가 숨으면 함께 숨음
	coach = Coach.new()
	coach.name = "Coach"
	coach.tut = self
	coach.top_level = true
	coach.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(coach)
	band = PanelContainer.new()
	band.name = "Band"
	band.theme_type_variation = "Card"
	band.top_level = true
	band.mouse_filter = Control.MOUSE_FILTER_IGNORE
	band.visible = false
	add_child(band)
	band_lbl = UiKit.label("", "Title", NotebookTheme.C.accent)
	band_lbl.name = "BandText"
	band_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	band.add_child(band_lbl)
	recap = UiTutorialRecap.new()
	recap.name = "TutorialRecap"
	recap.setup(u, metrics, mg)
	recap.closed.connect(_on_recap_closed)
	u.root.add_child(recap)
	Bus.record.connect(_on_record)
	Bus.watched.connect(_on_watched)
	Bus.ai_pick.connect(_on_ai_pick)
	Bus.pal_tab.connect(_on_pal_tab)
	_shown = ""
	if active():
		_enter(int(Game.state.tut.step))
	elif u.lessons != null:
		u.lessons._shown = ""


func _exit_tree() -> void:
	if is_instance_valid(_mark):
		_mark.queue_free()
	_mark = null


func _on_record(o: Dictionary) -> void:
	if str(o.get("sp", "")) == SP:
		watched = true


func _on_watched(sp: String) -> void:
	if sp == SP:
		watched = true


## 예보에서 이웃을 고름. 예보 장의 첫 걸음은 두루미(모델과 문헌 규칙이 함께 판단하는 들녘 이웃)를 고르는 것
func _on_ai_pick(sp: String) -> void:
	if not active():
		return
	Game.state.tut.ai = true
	if int(Game.state.tut.step) == 6 and int(Game.state.tut.get("fc", -1)) == 0 and sp == CRANE and str(ui.state.get("sel_sp", "")) == sp:
		_set_fc(1)


func _on_pal_tab(tb: String) -> void:
	if tb == "care":
		care_tab = true


func _tut() -> Dictionary:
	return Game.state.get("tut", {})


func active() -> bool:
	var s = Game.state
	if s == null or not Num.truthy(s.get("started")):
		return false
	var tu := _tut()
	return not Num.truthy(tu.get("done")) and int(tu.get("step", 0)) > 0


## 지금 장(1~5). 첫 아침이 아니면 0. 여섯째 차례는 칸 둘과 볏짚을 마치면(tut.fc 가 0 이상) 예보 장
func chapter() -> int:
	if not active():
		return 0
	var tu := _tut()
	var st := int(tu.get("step", 0))
	if st <= 2:
		return 1
	if st <= 5:
		return 2
	if st == 6:
		return 4 if int(tu.get("fc", -1)) >= 0 else 3
	return 5


## 첫날에는 아침 소식을 띄우지 않음(웹 판 quietMorning)
func quiet_morning() -> bool:
	var tu := _tut()
	return not Num.truthy(tu.get("done", true)) and int(tu.get("step", 0)) < 7


func _touch() -> bool:
	return UiLayout.touch() or ui.is_phone()


func _sticks() -> bool:
	var wm := test_walk_mode if test_walk_mode != "" else (Game.settings.walk_mode() if Game.settings != null else Settings.WALK_TAP)
	return _touch() and wm == Settings.WALK_STICKS


## 안내의 말 한 줄(LINES). 배치와 걷는 방식에 맞는 것을 골라 {이름}을 채움
func words(key: String, args: Dictionary = {}) -> String:
	var row: Array = LINES[key]
	var i := 0
	if key in LAYOUT_LINES:
		i = 1 if ui.is_phone() else 0
	elif _touch():
		i = 2 if _sticks() else 1
	while i > 0 and str(row[i]) == "":
		i -= 1
	return str(row[i]).format(args)


func _args() -> Dictionary:
	var nm: String = Game.content.sp[SP].name
	var cr: String = Game.content.sp[CRANE].name if Game.content.sp.has(CRANE) else ""
	return {"name": nm, "name_eul": Text.josa(nm, "을/를"), "crane": cr, "crane_un": Text.josa(cr, "은/는")}


# ---------------------------------------------------------------- 안내 종이

## bar: 이 줄이 아래 띠의 단추(칸 칩, 갈래)를 가리킴. 띠가 접혀 있으면 폄
## 띠를 가리키는 동안에는 띠의 '접기' 단추를 숨김(points_at_bar). 접어도 다음 장면에 다시 펴져 눌러도 아무 일 없는 단추로 보였음(12월 8일 폰 시험)
## tip: 처음 마주칠 때 한 줄(화면 아래). 아니면 첫 아침의 안내 종이(왼쪽 위)
## icons: 줄 앞에 보일 기호(UiTutorialWords.glyph 의 이름)
func say(text: String, btn: String = "", fn: Callable = Callable(), tip: bool = false, bar: bool = false, icons: Array = []) -> void:
	var was := _bar
	_bar = bar and text != ""
	if _bar and ui.bars_folded():
		ui.set_bars_folded(false)
	if _bar != was:
		ui._mark_dirty()
	var key := text + "|" + btn + "|" + str(tip) + "|" + str(chapter()) + "|" + str(icons)
	if key == _shown:
		return
	_shown = key
	_btn_fn = fn
	_lesson = false
	_coach_mode = not tip and active()
	if _coach_mode and _skip_arm <= 0.0:
		skip_btn.text = SKIP
	_fill_steps(_coach_mode)
	_fill_glyphs(icons if _coach_mode else [])
	head.visible = _coach_mode
	visible = text != ""
	line.text = UiKit.keep_words(text)
	act_row.visible = btn != ""
	act_btn.visible = btn != ""
	act_btn.text = btn
	skip_btn.visible = not tip
	if not visible:
		aim(null)
	if visible:
		_place.call_deferred()


## 해 보기의 종이(왼쪽 위, 첫 아침과 같은 종이). 머리에 이름과 걸음 점, "나중에". i 는 지금 걸음(0부터), n 은 걸음 수
func say_lesson(title: String, i: int, n: int, text: String, btn: String, fn: Callable, icon_name: String) -> void:
	var key := "lesson|%s|%d|%d|%s|%s" % [title, i, n, text, btn]
	if key == _shown:
		place_lesson()
		return
	_shown = key
	_btn_fn = fn
	_bar = false
	_lesson = true
	_coach_mode = false
	_fill_glyphs([])
	for c in steps_box.get_children():
		steps_box.remove_child(c)
		c.queue_free()
	steps_box.visible = true
	steps_box.add_child(UiTutorialWords.glyph(icon_name, m))
	var l := UiKit.label(title, "Small", NotebookTheme.C.accent)
	l.name = "StepWord"
	l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	steps_box.add_child(l)
	if n > 1:
		var pips := UiKit.hbox(float(m.gap) * 0.25)
		pips.name = "Pips"
		pips.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		steps_box.add_child(pips)
		for k in n:
			var p := ColorRect.new()
			p.mouse_filter = Control.MOUSE_FILTER_IGNORE
			p.custom_minimum_size = Vector2(float(m.gap) * 1.2, float(m.gap) * 0.6)
			p.color = NotebookTheme.C.accent if k == i else (Color(NotebookTheme.C.accent, 0.45) if k < i else Color(NotebookTheme.C.line, 0.9))
			pips.add_child(p)
	_lesson_paper(text, btn)


## 해 보기가 끝났다는 한 줄(머리 없이)
func say_note(text: String) -> void:
	_shown = "note|" + text
	_btn_fn = Callable()
	_bar = false
	_lesson = true
	_coach_mode = false
	_fill_glyphs([])
	_lesson_paper(text, "")
	head.visible = false


func _lesson_paper(text: String, btn: String) -> void:
	head.visible = true
	visible = true
	line.text = UiKit.keep_words(text)
	act_row.visible = btn != ""
	act_btn.visible = btn != ""
	act_btn.text = btn
	skip_btn.visible = true
	skip_btn.text = UiTutorialWords.LESSON_LATER
	_place.call_deferred()


## 해 보기의 종이가 앉을 자리: 소식 단추(펼쳤으면 소식 종이)와 방금 찍은 사진의 카드 오른쪽, 펼친 예보의 왼쪽
## 도감에서 하는 걸음이면 도감 창의 위쪽 빈 자리(닫기 단추의 왼쪽)
func lesson_room() -> Rect2:
	var vp := get_viewport_rect().size
	var g := float(m.gap)
	if _over != null:
		var sr := _over.sheet.get_global_rect()
		var x_btn := _over.sheet.find_child("Close", true, false) as Control
		var right := (x_btn.get_global_rect().position.x if x_btn != null else sr.end.x) - g
		var ow := clampf(sr.size.x * 0.56, float(m.body) * 12.0, vp.x * 0.5)
		return Rect2(right - ow, sr.position.y + g * 0.6, ow, 0.0)
	var x := _mg.position.x
	var end := vp.x - _mg.size.x
	var lefts: Array = [ui.news.head_btn, ui.news.card, ui.news.guest] if ui.news != null and ui.news.visible else []
	var rig := get_node_or_null("/root/Main/Photo")
	if rig != null and rig.get("card") != null:
		lefts.append(rig.get("card"))
	for c: Control in lefts:
		if c != null and is_instance_valid(c) and c.is_visible_in_tree():
			x = maxf(x, c.get_global_rect().end.x + g)
	for c: Control in [ui.ai.sheet, ui.survey_hud.book]:
		if c != null and c.is_visible_in_tree() and c.size.x > 1.0:
			end = minf(end, c.get_global_rect().position.x - g)
	var w := clampf(end - x, float(m.body) * 12.0, minf(float(m.toast_w), vp.x * 0.46))
	var y := _mg.position.y + float(m.top_h) + g * 1.5
	# PC의 알림은 위 띠 아래 가운데에 떠서 종이와 겹칠 수 있음. 떠 있는 동안은 그 아래로 비킴
	if not ui.is_phone() and ui.toasts != null:
		for c: Control in ui.toasts.get_children():
			var tr := c.get_global_rect()
			if c.visible and not c.is_queued_for_deletion() and tr.position.x < x + maxf(size.x, 1.0) and tr.end.x > x:
				y = maxf(y, tr.end.y + g)
	return Rect2(x, y, w, 0.0)


## 종이의 너비: 글이 한 줄에 드는 만큼만(땅 위의 고리와 이웃을 덜 가리게). 자리(room_w)를 넘으면 두 줄
func _lesson_w(room_w: float) -> float:
	var sb := get_theme_stylebox("panel")
	var side := sb.get_minimum_size().x if sb != null else float(m.gap) * 4.0
	var tw := line.get_theme_font("font").get_string_size(said(), HORIZONTAL_ALIGNMENT_LEFT, -1, line.get_theme_font_size("font_size")).x
	var hw := head.get_combined_minimum_size().x + float(m.gap) * 3.0 if head.visible else 0.0
	return minf(room_w, maxf(tw + float(m.gap), hw) + side)


var _lesson_at := Rect2()
## 해 보기의 종이가 이 창(도감) 위에 떠 있음. 창은 이 종이보다 뒤에 붙어 종이를 덮으므로, 그동안만 창 바로 다음으로 옮김
var _over: UiSheet = null


func put_over(sh: UiSheet) -> void:
	if sh == _over or get_parent() == null:
		return
	_over = sh
	# 도감의 종이와 빛이 같아 묻히지 않게 조금 짙게
	self_modulate = Color.WHITE if sh == null else Color(0.93, 0.89, 0.8)
	get_parent().move_child(self, ui.toasts.get_index() if sh == null else sh.get_index())
	place_lesson()


## 곁의 것(소식 종이, 사진 카드, 예보)이 펴지거나 접혀 자리가 바뀌었으면 다시 놓음
func place_lesson() -> void:
	if _lesson and visible and lesson_room() != _lesson_at:
		_place()


## 장 진행 표시를 지금 장에 맞게 채움
func _fill_steps(on: bool) -> void:
	for c in steps_box.get_children():
		steps_box.remove_child(c)
		c.queue_free()
	steps_box.visible = on
	if not on:
		return
	var cur := chapter()
	var n := UiKit.label("%d/%d" % [cur, CHAPTERS.size()], "Small", NotebookTheme.C.ink_2)
	n.name = "Count"
	n.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	steps_box.add_child(n)
	var l := UiKit.label(str(CHAPTERS[cur - 1]), "Small", NotebookTheme.C.accent)
	l.name = "StepWord"
	l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	# 장 제목 띠가 떠 있는 동안은 종이의 제목을 숨김(같은 말을 두 번 보이지 않게)
	l.visible = not band.visible
	steps_box.add_child(l)
	var pips := UiKit.hbox(float(m.gap) * 0.25)
	pips.name = "Pips"
	pips.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	steps_box.add_child(pips)
	for i in CHAPTERS.size():
		var k := i + 1
		var p := ColorRect.new()
		p.mouse_filter = Control.MOUSE_FILTER_IGNORE
		p.custom_minimum_size = Vector2(float(m.gap) * 1.8, float(m.gap) * 0.6)
		p.color = NotebookTheme.C.accent if k == cur else (Color(NotebookTheme.C.accent, 0.45) if k < cur else Color(NotebookTheme.C.line, 0.9))
		p.name = "Ch%d" % k + ("_now" if k == cur else ("_done" if k < cur else ""))
		p.tooltip_text = str(CHAPTERS[i])
		pips.add_child(p)


func _fill_glyphs(icons: Array) -> void:
	for c in glyph_box.get_children():
		glyph_box.remove_child(c)
		c.queue_free()
	glyph_box.visible = not icons.is_empty()
	for nm in icons:
		glyph_box.add_child(UiTutorialWords.glyph(str(nm), m))


## 지금 안내의 말(낱말 안에서 줄이 바뀌지 않게 넣은 잇는 글자를 뺀 것. 시험과 찍기가 읽음)
func said() -> String:
	return UiKit.plain(line.text)


## 지금 장의 제목(시험과 찍기가 읽음). 첫 아침이 아니면 ""
func step_word() -> String:
	var l: Label = steps_box.get_node_or_null("StepWord") if steps_box.visible else null
	return l.text if l != null else ""


## 이 줄이 아래 띠의 단추를 가리키는 중인가(그동안 띠는 펴 두고 접기 단추를 숨김)
func points_at_bar() -> bool:
	return _bar and visible


## 띠를 접거나 펴서 아래 자리가 바뀌었을 때
func place_again() -> void:
	if visible:
		_place.call_deferred()


## 첫 아침: 왼쪽 위(위 띠 아래, 소식 자리). 엄지가 닿는 아래 양쪽과 오른쪽의 예보를 비킴.
## 처음 마주칠 때 한 줄: 화면 아래 가운데(도구 칸, 걷기 단추 위)
func _place() -> void:
	if not is_inside_tree():
		return
	var vp := get_viewport_rect().size
	if _lesson:
		_lesson_at = lesson_room()
		_fit_line(_lesson_w(_lesson_at.size.x), true)
		position = _lesson_at.position
		if _over != null:
			position.x = _lesson_at.end.x - size.x
		return
	if _coach_mode:
		var room := vp.x - _mg.position.x - _mg.size.x
		var w := minf(float(m.toast_w), room * 0.5)
		_fit_line(w, true)
		position = Vector2(_mg.position.x, _mg.position.y + float(m.top_h) + float(m.gap) * 1.5)
		return
	var w := minf(vp.x - _mg.position.x - _mg.size.x, float(m.toast_w) * 1.15)
	_fit_line(w, false)
	var bottom := vp.y - _mg.size.y
	if Game.mode == Game.MODE_TEND and ui.tools != null and ui.tools.visible:
		bottom = ui.tools.position.y - float(m.gap)
	elif Game.mode == Game.MODE_WALK and ui.walkbar != null:
		if ui.walkbar.hint.visible:
			bottom = ui.walkbar.hint.position.y - float(m.gap)
		elif ui.walkbar.buttons.visible:
			# 오른쪽 아래 큰 단추를 피해 왼쪽으로
			w = minf(w, ui.walkbar.buttons.position.x - _mg.position.x - float(m.gap) * 2.0)
			_fit_line(w, false)
	position = Vector2((vp.x - size.x) * 0.5, bottom - size.y)
	if Game.mode == Game.MODE_WALK and ui.walkbar != null and ui.walkbar.buttons.visible:
		position.x = _mg.position.x + maxf(0.0, (ui.walkbar.buttons.position.x - _mg.position.x - size.x) * 0.5)


## 줄바꿈하는 글은 너비를 먼저 주어야 높이가 맞게 셈해짐. fixed 면 종이 너비를 w 로 맞춤
func _fit_line(w: float, fixed: bool) -> void:
	var sb := get_theme_stylebox("panel")
	var side := sb.get_minimum_size().x if sb != null else float(m.gap) * 4.0
	if glyph_box.visible:
		side += glyph_box.get_combined_minimum_size().x + float(m.gap) * 0.6
	var lw := maxf(float(m.body) * 6.0, w - side)
	line.custom_minimum_size = Vector2(lw, 0)
	# 줄바꿈 글의 높이는 지금 너비로 셈하므로 너비를 먼저 씌움
	line.size = Vector2(lw, line.size.y)
	line.custom_minimum_size.y = line.get_minimum_size().y
	custom_minimum_size.x = w if fixed else 0.0
	reset_size()
	size = get_combined_minimum_size()


## 건너뛰기는 두 번 눌러 확인(첫 번에는 말이 바뀌고 3초 기다림)
func _on_skip() -> void:
	if _lesson:
		if ui.lessons != null:
			ui.lessons.put_off()
		return
	if not active():
		return
	if _skip_arm > 0.0:
		finish(true)
		return
	_skip_arm = 3.0
	skip_btn.text = SKIP_AGAIN


## 가리킬 단추(null 이면 가리키지 않음)
func aim(target: Control) -> void:
	if coach != null:
		coach.target = target


## 장 제목 띠를 잠깐 띄움(장이 바뀔 때, 이어서 할 때)
func _show_band(ch: int) -> void:
	if ch <= 0:
		band.visible = false
		return
	band_lbl.text = str(CHAPTERS[ch - 1])
	_band_t = 2.6
	band.visible = true
	band.reset_size()
	band.size = band.get_combined_minimum_size()
	_place_band()
	band.modulate.a = 1.0
	_step_word_shown(false)


## 화면 가운데, 안내 종이 아래(겹치지 않게)
func _place_band() -> void:
	var vp := get_viewport_rect().size
	var y := vp.y * 0.3
	if visible:
		y = maxf(y, get_global_rect().end.y + float(m.gap) * 2.0)
	band.global_position = Vector2((vp.x - band.size.x) * 0.5, y)


func _tick_band(dt: float) -> void:
	if not band.visible:
		return
	_place_band()
	_band_t -= dt
	band.modulate.a = clampf(_band_t / 0.5, 0.0, 1.0)
	if _band_t <= 0.0:
		band.visible = false
		_step_word_shown(true)


func _step_word_shown(on: bool) -> void:
	var l: Label = steps_box.get_node_or_null("StepWord")
	if l != null:
		l.visible = on


# ---------------------------------------------------------------- 차례

func _set_step(n: int) -> void:
	var was := chapter()
	Game.state.tut.step = n
	if _chapter_over(was):
		return
	t = 0.0
	_enter(n)
	Game.store.save()
	Bus.ui.emit()


## 장이 바뀌었으면 앞 장을 해 본 것으로 적음. 장 하나만 다시 하는 중(tut.only)이고 그 장을 마쳤으면 끝내고 참
func _chapter_over(was: int) -> bool:
	var ch := chapter()
	if was <= 0 or ch <= was:
		return false
	if ui.lessons != null:
		ui.lessons.note_chapter(was)
	if int(_tut().get("only", 0)) == was:
		finish(false)
		return true
	return false


## 예보 장의 걸음(0 두루미 고르기, 1 근거 보기, 2 근거 읽기, 3 귀띔 읽기)
func _set_fc(k: int) -> void:
	var was := chapter()
	Game.state.tut.fc = k
	if _chapter_over(was):
		return
	t = 0.0
	Game.store.save()
	Bus.ui.emit()


func _enter(n: int) -> void:
	var s: Dictionary = Game.state
	var sim = Game.sim
	sim.clock_max = sim.phase_start("dusk") - 4.0 if n < 7 else -1.0   # 차례를 다 밟기 전에는 해가 지지 않음
	var w = ui.walk_node()
	if n == 2 and w != null:
		s.tut.px = w.pos.x
		s.tut.pz = w.pos.y
	if n == 2 and sim.phase().id == "dawn":
		s.clock = sim.phase_start("day") + 0.1        # 날이 밝으면서 쇠기러기가 내려앉음
	if n == 7 and not sim.can_sleep():
		s.clock = sim.phase_start("dusk") + 0.1       # 해 질 녘부터만 잠들 수 있음


## 첫 아침을 시작함. replay 는 다시 보기, ch(1~5)를 주면 그 장 하나만 하고 끝남(수첩의 "해 본 것").
## 다시 보기는 늘 들녘의 땅에서 시작함: 집 안이면 나오고, 다른 구역이면 들녘으로 옮긴 뒤에(GD-46. 전에는 그 자리에서 시작해
## 갯벌에서 "볏짚 놓인 논"을 찾게 되고 방 안에서는 안내가 보이지 않았음)
func start(replay: bool, ch: int = 0) -> void:
	if replay:
		if ui.going():
			return
		_leave_room()
		if ui.zone_id() != "field":
			# 구역을 옮기는 동안 화면 바꾸기 알림이 이 조각을 다시 지음. 돌아와서는 새로 지은 것에서 이어 감
			var u := ui
			await u.go_zone("field")
			if is_instance_valid(u) and u.is_inside_tree() and u.zone_id() == "field":
				u.tutorial._begin(true, ch)
			return
	_begin(replay, ch)


func _leave_room() -> void:
	var r := get_tree().get_first_node_in_group("room_root")
	if r != null and bool(r.get("on")):
		r.call("exit_now", true)


func _begin(replay: bool, ch: int) -> void:
	var s: Dictionary = Game.state
	var tally: Dictionary = s.get("tally", {})
	if ui.lessons != null:
		ui.lessons.drop()
		# 다시 보기 전에 마친 장을 먼저 적어 둠(tut.done 이 거짓으로 돌아가므로)
		if replay:
			ui.lessons.seed_chapters()
	s.tut = {"done": false, "step": 1, "day0": s.day, "year0": s.year, "t0": float(tally.get("tiles", 0)), "straw": "", "ai": false, "fc": -1, "dex": 0, "g": {}, "replay": replay}
	if replay:
		# 설정의 '첫 아침 다시 보기': 하던 판에서 들녘의 새벽으로 돌아가 다시 밟음
		Game.sim.ensure_here("field", SP)
		s.today.watched.erase(SP)
		s.clock = 1
		Game.sim.reset_phase()
		Bus.phase.emit(Game.sim.phase().id)
		Bus.actors.emit()
	if ch > 0:
		s.tut.only = ch
	watched = false
	yaw_acc = 0.0
	last_yaw = null
	ui.state.tut_band = 0
	var w = ui.walk_node()
	if w != null and w.has_method("to_spawn"):
		w.to_spawn()
	if Game.mode != Game.MODE_WALK:
		Game.set_mode(Game.MODE_WALK)
	# 화면이 바뀌면 이 조각은 새로 지어졌음(relayout). 살아 있는 것에서 이어 감
	ui.tutorial._first_step(ch)


## 장의 첫 차례로. 가운데 장부터면 그 장이 바라는 때(낮, 해 질 녘)로 맞춤
func _first_step(ch: int) -> void:
	if ch > 1 and Game.sim.phase().id == "dawn":
		Game.state.clock = Game.sim.phase_start("day") + 0.1
	if ch == 4:
		Game.state.tut.straw = "left"
		Game.state.tut.fc = 0
	var n := int(CHAPTER_STEP[clampi(ch, 1, CHAPTERS.size()) - 1])
	var w = ui.walk_node()
	if n == 3 and w != null:
		# 땅 위의 고리는 걷기 시작한 자리 쪽에 놓임(_mark_spot). 둘째 차례를 건너뛰므로 여기서 적음
		Game.state.tut.px = w.pos.x
		Game.state.tut.pz = w.pos.y
	Game.state.tut.step = n
	_set_step(n)


## 껐다 켠 뒤 이어서 하기: 저장된 차례(장)부터. 장 제목 띠를 다시 띄움
func resume() -> void:
	if not active():
		return
	var s: Dictionary = Game.state
	watched = Num.truthy(s.today.recToday.get(SP)) or Num.truthy(s.today.watched.get(SP))
	t = 0.0
	ui.state.tut_band = 0
	_enter(int(s.tut.step))


func finish(skipped: bool) -> void:
	var s: Dictionary = Game.state
	if ui.lessons != null:
		# 건너뛰면 남은 장은 안 해 본 것으로. 끝까지 했으면 마지막 장까지 적음
		ui.lessons.seed_chapters()
		if not skipped and int(s.tut.get("step", 0)) == 8:
			ui.lessons.note_chapter(5)
		ui.lessons.take_rest()
	s.tut.done = true
	s.tut.step = 0
	Game.sim.clock_max = -1.0
	_skip_arm = 0.0
	skip_btn.text = SKIP
	say("")
	aim(null)
	band.visible = false
	_step_word_shown(true)
	_show_mark(false)
	if recap != null and recap.visible:
		recap.close()
	if not s.has("seen"):
		s.seen = {}
	if not skipped:
		s.seen.news = 1
	Game.store.save_now()
	Bus.ui.emit()
	if skipped:
		Bus.toast.emit(UiTutorialWords.SKIP_TOAST[0], UiTutorialWords.SKIP_TOAST[1], 0)


func _open_recap() -> void:
	if recap != null and not recap.visible:
		recap.open()


func _on_recap_closed() -> void:
	if active() and int(_tut().get("step", 0)) == 8:
		finish(false)


func _process(dt: float) -> void:
	if ui != null and ui.in_room() and active():
		hide_in_room()
		return
	frame(dt)


## 집 안에서는 안내를 감춤(방 위에 겹치지 않게). 나오면 다음 장면에서 다시 말함
## 해 보기는 방 안에서도 함께 있음(일지, 사진 벽)
func hide_in_room() -> void:
	if _lesson and visible:
		return
	if visible:
		visible = false
	_shown = ""
	_bar = false
	_show_mark(false)


## 창(도감, 근거 창)이 열려 있는 동안: 그 창을 연 것을 차례에 적음(창이 닫힌 뒤 다음으로)
func _watch_modal(s: Dictionary) -> void:
	var st := int(s.tut.step)
	if st == 5 and ui.dex != null and ui.dex.visible:
		s.tut.dex = 1
	if st == 6 and int(s.tut.get("fc", -1)) == 1 and ui.ai != null and is_instance_valid(ui.ai.basis) and ui.ai.basis.visible:
		s.tut.fc = 2
		t = 0.0


## 한 장면(웹 판 TU.frame). 시험이 직접 부를 수 있게 dt 를 받음
func frame(dt: float) -> void:
	var s = Game.state
	if s == null or not Num.truthy(s.get("started")) or Game.sim == null:
		return
	_compact(active())
	if not active():
		_clock += dt
		if ui.lessons != null and ui.lessons.frame(dt):
			_tick_coach()
			return
		aim(null)
		_show_mark(false)
		if ui.in_room():
			hide_in_room()
			return
		_tips(dt)
		return
	if ui.lessons != null:
		ui.lessons.watch(dt)
	_watch_modal(s)
	if ui.modal_open():
		# 창 위에 고리가 겹치지 않게
		_show_mark(false)
		aim(null)
		if coach != null:
			coach.queue_redraw()
		return
	t += dt
	_dt = dt
	_clock += dt
	if _skip_arm > 0.0:
		_skip_arm -= dt
		if _skip_arm <= 0.0:
			skip_btn.text = SKIP
	var ch := chapter()
	if int(ui.state.get("tut_band", 0)) != ch:
		ui.state.tut_band = ch
		_show_band(ch)
	_tick_band(dt)
	_step_frame(s)
	_show_mark(visible and Game.mode == Game.MODE_WALK and int(s.tut.get("step", 0)) in [2, 3] and not (ui.opening != null and ui.opening.playing))
	_tick_coach()


func _tick_coach() -> void:
	if coach != null:
		coach.pulse = _clock
		coach.global_position = Vector2.ZERO
		coach.size = get_viewport_rect().size
		coach.queue_redraw()


func _step_frame(s: Dictionary) -> void:
	var st := int(s.tut.step)
	var w = ui.walk_node()
	var walk := Game.mode == Game.MODE_WALK
	var a := _args()
	if st == 1:
		if not walk:
			_line("go_walk")
			aim(ui.top.mode_btn)
			return
		# 걷기와 가꾸기 단추의 기호를 먼저 배움(그동안은 둘러본 것을 세지 않음)
		if _teach(1):
			last_yaw = null
			return
		if w != null:
			if last_yaw != null:
				yaw_acc += absf(float(w.yaw) - float(last_yaw))
			last_yaw = w.yaw
		_line("look" if t < 14 else "look_hint")
		aim(null)
		if yaw_acc > 1.1 or (w != null and bool(w.moving) and t > 1.5):
			_set_step(2)
	elif st == 2:
		# 논에 다 가기 전에 멀리서 바라봐 적었으면 다가가기를 더 시키지 않음
		if watched:
			_set_step(5)
			return
		var c := _goose_spot()
		a.way = _which_way(_mark_spot())
		if not walk:
			_line("go_walk")
			aim(ui.top.mode_btn)
		else:
			# 고리가 보는 쪽에 없으면 어느 쪽인지 처음부터 말함
			_line("walk" if t < 16 and a.way == "앞쪽" else "walk_hint", a)
			aim(null)
		if w != null and walk:
			var walked := Vector2(float(w.pos.x) - float(s.tut.get("px", 0)), float(w.pos.y) - float(s.tut.get("pz", 0))).length()
			var d: float = (c - w.pos).length()
			if walked > 0.9 * U and (d < 3.2 * U or _at_mark(w)):
				_set_step(3)
	elif st == 3 or st == 4:
		# 이미 바라봐 적었으면 다가가기와 바라보기를 다시 말하지 않음
		if watched or _calm_look(w):
			_set_step(5)
			return
		if not walk:
			_line("go_walk")
			aim(ui.top.mode_btn)
			return
		var gs := _geese()
		var up := gs.size() > 0 and gs.all(func(g): return bool(g.get("gone")) or str(g.get("state")) == "fly")
		var near := _at_mark(w)
		if near:
			pass
		elif gs.is_empty():
			near = w != null and (_goose_spot() - w.pos).length() < 2.5 * U
		else:
			for g in gs:
				if not bool(g.get("gone")) and not (str(g.get("state")) in ["fly", "land"]):
					var p: Vector3 = (g as Node3D).global_position
					if w != null and Vector2(p.x - w.pos.x, p.z - w.pos.y).length() < 2.5 * U:
						near = true
		if up:
			_line("flew")
			aim(null)
		elif st == 3:
			a.way = _which_way(_goose_spot())
			_line("approach" if t < 18 else "approach_hint", a)
			aim(null)
			if near and t > 4:
				_set_step(4)
		else:
			if _teach(4):
				return
			var binoc := w != null and bool(w.get("binoc"))
			if t >= 18:
				_line("watch_hint")
			else:
				_line("watch_on" if binoc else "watch", a)
			# 쌍안경을 권함(없이도 가까이서 바라보면 적힘)
			if binoc:
				aim(null)
			else:
				aim(_find(ui.walkbar, "Binoc") if _touch() else (ui.walkbar.hint as Control))
	elif st == 5:
		if Num.truthy(s.tut.get("dex")):
			_set_step(6)
			return
		_line("dex" if t < 20 else "dex_hint")
		aim(_find(ui.top, "Screen_dex"))
	elif st == 6:
		_step_tend(s, walk, a)
	elif st == 7:
		if s.day != s.tut.day0 or s.year != s.tut.year0:
			_set_step(8)
			return
		_line("sleep")
		aim(ui.top.sleep_btn)
	elif st == 8:
		if _teach(8):
			return
		_line("morning", {}, BTN_NEXT, _open_recap)
		aim(act_btn)


## 이미 깃들고 편안함이 가득한 쇠기러기는 바라봐도 고리가 차지 않아(WalkWatch 의 calm) 바라봤다는 알림이 오지 않음.
## 그때는 가만히 CALM_LOOK 초 바라본 것으로 침(다시 보기에서 이웃 만나기가 끝나지 않던 것, GD-46). 규칙은 그대로임
const CALM_LOOK := 3.0
var _calm_t := 0.0


func _calm_look(w) -> bool:
	if w == null or str(w.get("look_sp")) != SP or str(w.get("look_mode")) != "calm":
		_calm_t = 0.0
		return false
	_calm_t += _dt
	return _calm_t >= CALM_LOOK


## 여섯째 차례: 가꾸기 장(칸 둘, 볏짚과 돈)과 예보 장(두루미 고르기, 근거 보기, 근거 읽기, 귀띔 읽기)
func _step_tend(s: Dictionary, walk: bool, a: Dictionary) -> void:
	var paints := float(s.get("tally", {}).get("tiles", 0)) - float(s.tut.get("t0", 0))
	if float(s.today.get("sold", 0)) > 0 and str(s.tut.get("straw", "")) == "":
		s.tut.straw = "sold"
	var fc := int(s.tut.get("fc", -1))
	if walk:
		_line("go_tend")
		aim(ui.top.mode_btn)
		return
	if fc < 0:
		if paints < 2 and float(s.money) >= 3:
			# 칸 칩의 기호(땅의 종류와 돈, 칩 아래 이웃 기호, 풀이 보는 법)를 먼저 배움
			if _teach(6, -1, false, true):
				return
			a.n = str(maxi(0, int(paints)))
			_line("paint" if t < 25 else "paint_hint", a, "", Callable(), true)
			aim(_find(ui.tools, "Chips"))
			return
		if str(s.tut.get("straw", "")) == "":
			if _teach(6, -1, true):
				return
			_line("straw", {}, BTN_KEEP, _leave_straw, true)
			aim(_find(ui.tools, "Tab_earn"))
			return
		_set_fc(0)
		fc = 0
	if fc == 0:
		if not ui.ai._is_open():
			_line("ai_open")
			aim(ui.ai.tab)
		else:
			# 예보 줄의 기호(와 있음, 어려운 발길, 올 가능성 막대)를 먼저 배움
			if _teach(6, 0):
				return
			_line("ai_pick", a)
			aim(_find(ui.ai.sheet, "Row_" + CRANE))
	elif fc == 1:
		if _teach(6, 1):
			return
		_line("ai_basis", a)
		aim(_find(ui.ai.sheet, "Basis"))
	elif fc == 2:
		_line("ai_read", a, BTN_NEXT, func(): _set_fc(3))
		aim(act_btn)
	else:
		_line("ai_hint", a, BTN_GOT, func(): _set_step(7))
		var row := _find(ui.ai.sheet, "Row_" + CRANE)
		aim(_find(row, "Hint") if row != null else null)


## 안내 줄 하나(LINES 의 열쇠). 그 줄의 기호(LINE_ICONS)를 줄 앞에 함께 보임
func _line(key: String, args: Dictionary = {}, btn: String = "", fn: Callable = Callable(), bar: bool = false) -> void:
	_teaching = ""
	say(words(key, args), btn, fn, false, bar, UiTutorialWords.LINE_ICONS.get(key, []))


## 이 차례에서 배울 기호(UiTutorialWords.GLYPHS) 가운데 아직 안 배웠고 화면에 보이는 것 하나를 짚고 뜻을 말함. 짚었으면 true.
## fc: 예보 장의 걸음(여섯째 차례만). after_paint: 칸 둘을 바꾼 뒤(볏짚과 돈). bar: 아래 띠를 가리킴
func _teach(st: int, fc: int = -99, after_paint: bool = false, bar: bool = false) -> bool:
	var s: Dictionary = Game.state
	if not (s.tut.get("g") is Dictionary):
		s.tut.g = {}
	var pick := 1 if _touch() else 0
	for g in UiTutorialWords.GLYPHS:
		if int(g.step) != st or (g.has("fc") and int(g.fc) != fc):
			continue
		if bool(g.get("after_paint", false)) != after_paint or Num.truthy(s.tut.g.get(str(g.key))):
			continue
		var target: Control = null
		var ats: Array = g.at
		if not ats.is_empty():
			target = _at(str(ats[mini(pick, ats.size() - 1)]))
			if target == null or not target.is_visible_in_tree():
				continue
		var says: Array = g.say
		var key := str(g.key)
		_teaching = key
		say(str(says[mini(pick, says.size() - 1)]), BTN_NEXT, func(): _learn(key), false, bar and str(ats[0]).begins_with("tools"), g.show)
		aim(target)
		return true
	return false


## 지금 짚고 있는 기호의 열쇠(없으면 ""). 시험과 찍기가 읽음
func teaching() -> String:
	return _teaching if visible and active() else ""


func _learn(key: String) -> void:
	Game.state.tut.g[key] = 1
	t = 0.0
	Game.store.save()


## 기호를 짚을 곳: "띠/노드/노드". 띠는 top, tools, walkbar, ai(예보 판), survey(흔적 조사의 수첩과 단추)
func _at(spec: String) -> Control:
	var parts := spec.split("/")
	var roots := {"top": ui.top, "tools": ui.tools, "walkbar": ui.walkbar, "ai": ui.ai.sheet if ui.ai != null else null, "survey": ui.survey_hud}
	var n: Node = roots.get(parts[0])
	for i in range(1, parts.size()):
		n = _find(n, parts[i])
		if n == null:
			return null
	return n as Control


func _find(root: Node, nm: String) -> Control:
	if root == null or not is_instance_valid(root):
		return null
	return root.find_child(nm, true, false) as Control


## 첫 아침 동안은 글 줄인 화면(칸 칩 아래 이웃 기호, UiTileIcons)을 켠 꼴로 보임. 스위치(UiToolBar.compact)의 기본값은 그대로
func _compact(on: bool) -> void:
	if UiToolBar.tut_compact == on:
		return
	UiToolBar.tut_compact = on
	ui._mark_dirty()


## 땅 위의 고리(쇠기러기 논). 걷는 화면에서 논까지 가고 다가가는 동안만
## 해 보기가 가리키는 땅 위의 자리(미터). Vector2.INF 면 거둠
func show_mark_at(p: Vector2) -> void:
	_show_mark(p != Vector2.INF and Game.mode == Game.MODE_WALK and not ui.in_room(), p)


func _show_mark(on: bool, at: Vector2 = Vector2.INF) -> void:
	if not on:
		if is_instance_valid(_mark):
			_mark.visible = false
		return
	var world := get_node_or_null("/root/Main/World") as Node3D
	if world == null:
		return
	if not is_instance_valid(_mark):
		_mark = MeshInstance3D.new()
		_mark.name = "TutorialMark"
		var tm := TorusMesh.new()
		tm.inner_radius = MARK_R - 0.3
		tm.outer_radius = MARK_R
		tm.rings = 48
		tm.ring_segments = 6
		_mark.mesh = tm
		var mat := StandardMaterial3D.new()
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.albedo_color = Color(NotebookTheme.C.accent, 0.9)
		mat.no_depth_test = false
		_mark.material_override = mat
		_mark.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		world.add_child(_mark)
	var c := at if at != Vector2.INF else _mark_spot()
	var y := float(world.call("height_at", c.x, c.y)) if world.has_method("height_at") else 0.0
	# 마른 풀(무릎 높이)에 묻히지 않게 조금 띄움
	_mark.position = Vector3(c.x, y + 0.55, c.y)
	var k := 1.0 + 0.05 * sin(_clock * 3.0)
	_mark.scale = Vector3(k, 1.0, k)
	_mark.visible = true


func _leave_straw() -> void:
	Game.state.tut.straw = "left"
	t = 0.0
	Bus.toast.emit("볏짚을 남겨 뒀어요", "기러기와 두루미가 낟알을 주워 먹어요.", 0)


## 쇠기러기가 있는 칸의 가운데(미터, x와 z)
func _goose_spot() -> Vector2:
	var h = Game.state.z.field.here.get(SP)
	if h == null:
		return Vector2.ZERO
	return WorldHex.center_k(str(h.cell)) * U


## 고리의 가운데: 쇠기러기 칸에서 걷기를 시작한 자리 쪽으로 MARK_AWAY 만큼
func _mark_spot() -> Vector2:
	var g := _goose_spot()
	var tu := _tut()
	var w = ui.walk_node()
	var from := Vector2(float(tu.get("px", 0.0)), float(tu.get("pz", 0.0)))
	if not tu.has("px") and w != null:
		from = w.pos
	var dir := (from - g).normalized()
	return g + (dir if dir != Vector2.ZERO else Vector2.DOWN) * MARK_AWAY


## 고리에 왔는가(가장자리를 눌러 바로 옆에 멈춘 것까지)
func _at_mark(w) -> bool:
	return w != null and _mark_spot().distance_to(w.pos) < MARK_R + 1.0


func _geese() -> Array:
	return get_tree().get_nodes_in_group("actors").filter(func(a): return str(a.get("sp")) == SP)


## 가야 할 곳이 보는 쪽에서 어디인가(웹 판 whichWay)
func _which_way(target: Vector2) -> String:
	var w = ui.walk_node()
	if w == null:
		return "앞쪽"
	var v: Vector2 = target - w.pos
	var l := maxf(0.0001, v.length())
	var yaw := float(w.yaw)
	var f := (-sin(yaw) * v.x - cos(yaw) * v.y) / l
	var r := (cos(yaw) * v.x - sin(yaw) * v.y) / l
	if f > 0.8:
		return "앞쪽"
	if f < -0.5:
		return "뒤쪽"
	return "오른쪽" if r > 0 else "왼쪽"


## 가리키는 단추에 두르는 고리와 다른 띠를 어둡게 하는 막(화살표와 손가락 그림은 쓰지 않음)
class Coach:
	extends Control
	var tut: UiTutorial
	var target: Control
	var pulse := 0.0

	func _draw() -> void:
		if tut == null or target == null or not is_instance_valid(target) or not target.is_visible_in_tree():
			return
		var inv := get_global_transform().affine_inverse()
		var m: Dictionary = tut.m
		var ui: GameUi = tut.ui
		# 가리키는 단추가 들지 않은 띠와 단추는 어둡게(위 띠와 걷기 단추는 하나씩). 해 보기는 아무것도 막지 않으므로 어둡게 하지 않음
		var veils: Array = [] if tut._lesson else [ui.tools, ui.ai.sheet if ui.ai != null else null, ui.ai.tab if ui.ai != null else null]
		if ui.top != null and not tut._lesson:
			veils.append(ui.top.mode_btn)
			veils.append(ui.top.info)
			if ui.top.right != null:
				veils.append_array(ui.top.right.get_children())
		if ui.walkbar != null and not tut._lesson:
			veils.append_array(ui.walkbar.buttons.get_children())
			veils.append(ui.walkbar.hint)
		for v in veils:
			var c := v as Control
			if c == null or not is_instance_valid(c) or not c.is_visible_in_tree() or c == target or c.is_ancestor_of(target):
				continue
			draw_rect(inv * c.get_global_rect(), Color(NotebookTheme.C.ink, 0.36))
		var k := 0.5 + 0.5 * sin(pulse * 4.0)
		# 굴림 칸 안의 것은 보이는 데까지만 두름(긴 계획의 답이 예보 밖으로 나가지 않게)
		var seen := target.get_global_rect()
		var up := target.get_parent()
		while up != null and up != ui.root:
			if up is ScrollContainer:
				seen = seen.intersection((up as Control).get_global_rect())
			up = up.get_parent()
		if seen.size.x < 4.0 or seen.size.y < 4.0:
			return
		var r: Rect2 = (inv * seen).grow(float(m.gap) * (0.35 + 0.25 * k))
		var sb := StyleBoxFlat.new()
		sb.draw_center = false
		sb.set_corner_radius_all(int(float(m.radius) * 1.6))
		sb.set_border_width_all(maxi(2, int(float(m.border) * 3.0)))
		sb.border_color = Color(NotebookTheme.C.accent, 0.55 + 0.45 * k)
		draw_style_box(sb, r)
		var sb2 := sb.duplicate() as StyleBoxFlat
		sb2.set_border_width_all(maxi(1, int(float(m.border) * 1.5)))
		sb2.border_color = Color(NotebookTheme.C.paper_hi, 0.8)
		draw_style_box(sb2, r.grow(float(sb.border_width_left)))


# ---------------------------------------------------------------- 처음 마주칠 때 한 줄(한 번만)

## 소식, 폐비닐, 물꼬, 흔적, 손님, 푯말과 가림막, 머묾, 깃듦의 한 줄은 해 보기(lessons.gd)로 올라가 뺌. [열쇠, 조건, 글]. 첫 판에 없는 것(다른 구역, 사진)은 뺌. 자리 말은 고도 판의 배치에 맞춤(소식은 왼쪽 위)
func _tip_list() -> Array:
	return [
		# 바닷가에 처음 들어왔을 때 하는 법(3차 회의 준형 1번). 관찰 자리 안내(걷는 화면의 알림)와 겹치지 않게 그 자리 밖에서만
		["coast_intro", func(s, _Z): return str(s.zone) == "coast" and _zone_intro("coast") != "" and not _at_watch_spot(), _zone_intro("coast")],
		# 영국갯끈풀은 무엇인지 한 줄 더(3차 회의 준형 3번). 규칙에서는 번지지 않고, 두는 동안 날마다 편안함이 깎임(Sim 의 intruderLeft)
		["intruder_spartina", func(_s, Z): return Z.get("intruder") is Dictionary and str(Z.intruder.get("id")) == "spartina", "불청객 영국갯끈풀이 왔어요. 밖에서 들어온 풀이에요. 두면 날마다 이웃의 편안함이 깎여요. 왼쪽 위에서 걷어 내요."],
		["intruder", func(_s, Z): return Z.get("intruder") is Dictionary and str(Z.intruder.get("id")) != "spartina", "불청객이 왔어요. 왼쪽 위에서 걷어 내요."],
	]


## 구역의 처음 안내(zones.json 의 intro 줄들. 바닷가는 들녘과 다른 하는 법). 없으면 빈 글
## 글은 내용 자료에 둠: 들녘만 여는 판의 스크립트에 다른 구역 이름이 들지 않게(test_ui_release_text)
static func _zone_intro(zid: String) -> String:
	var z: Dictionary = Game.content.zone(zid) if Game.content != null else {}
	var lines: Variant = z.get("intro")
	return "\n".join(PackedStringArray(lines)) if lines is Array else ""


## 걷는 화면에서 탐조대나 관찰 자리(갯벌 카메라 등)에 서 있나. 그 자리의 안내 알림이 뜨는 동안 다른 안내를 겹쳐 띄우지 않으려고
func _at_watch_spot() -> bool:
	var w = ui.walk_node()
	return Game.mode == Game.MODE_WALK and w != null and str(w.get("hide")) != ""


func _tips(dt: float) -> void:
	var s: Dictionary = Game.state
	if s.get("today") == null or ui.modal_open():
		return
	if _tip_until > 0.0:
		_tip_until -= dt
		if _tip_until <= 0.0:
			say("")
		return
	_poll += dt
	if _poll < 0.5:
		return
	_poll = 0.0
	if not s.has("seen"):
		s.seen = {}
	var Z: Dictionary = s.z[s.zone]
	for tp in _tip_list():
		if Num.truthy(s.seen.get(tp[0])):
			continue
		var hit := false
		hit = bool((tp[1] as Callable).call(s, Z))
		if hit:
			s.seen[tp[0]] = 1
			Game.store.save()
			say(tp[2], "", Callable(), true)
			_tip_until = 16.0 if tp[0] == "coast_intro" else 10.0  # 네 줄은 읽는 데 더 걸림
			return
