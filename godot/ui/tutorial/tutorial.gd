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
const U := 2.7   # 땅 단위 하나 = 2.7m (WalkCfg.U)
const BAR_TIPS := ["care", "watergate"]   # 아래 도구 칸의 갈래를 가리키는 한 줄
## 장 다섯의 제목
const CHAPTERS := ["걷기와 둘러보기", "이웃 만나기", "가꾸기", "예보", "하루 마치기"]
## 안내의 말. [PC, 손가락(누른 곳으로 걷기), 막대로 걷기]. 비면 앞의 것을 씀.
## LAYOUT_LINES 의 줄은 손가락 여부가 아니라 화면 배치(폰, PC)로 고름(단추의 자리와 모양이 배치마다 다름)
const LINES := {
	"go_walk": ["M을 눌러 들녘으로 내려가요.", "왼쪽 위 '걷기'를 눌러 들녘으로 내려가요.", ""],
	"look": ["마우스로 들녘을 둘러보세요.", "화면을 끌어 들녘을 둘러보세요.", "오른쪽 반을 끌어 들녘을 둘러보세요."],
	"look_hint": ["화면을 한 번 누르면 둘러볼 수 있어요.", "한 손가락으로 끌면 둘러볼 수 있어요.", "화면 오른쪽을 한 손가락으로 끌면 둘러볼 수 있어요."],
	"walk": ["W A S D로 볏짚 놓인 논까지 걸어가요.", "볏짚 놓인 논을 눌러 걸어가요.", "왼쪽 막대로 볏짚 놓인 논까지 걸어가요."],
	"walk_hint": ["논은 {way}에 있어요. 땅 위 고리를 보고 W로 걸어요.", "논은 {way}에 있어요. 땅 위 고리 쪽을 눌러요.", "논은 {way}에 있어요. 왼쪽 반에 엄지를 대고 그쪽으로 밀어요."],
	"approach": ["{name} 무리예요. 자주 오는 '잦은 발길'이에요. 천천히 다가가요.", "", ""],
	"approach_hint": ["Shift 없이 {way}으로 천천히 걸어가요.", "두 번 누르지 말고 {way}으로 천천히 걸어가요.", "막대를 끝까지 밀지 말고 {way}으로 천천히 걸어가요."],
	"flew": ["놀라서 날았어요. 가만히 있으면 다시 내려앉아요.", "", ""],
	"watch": ["F로 쌍안경을 들고, {name_eul} 화면 가운데에 두고 바라보세요.", "'쌍안경'을 누르고, {name_eul} 화면 가운데에 두고 바라보세요.", ""],
	"watch_on": ["{name_eul} 화면 가운데에 두고 가만히 바라보세요.", "", ""],
	"watch_hint": ["멈춰서 3초쯤 가만히 바라보면 도감에 적혀요.", "", ""],
	"dex": ["도감에 '들름'이 적히고 돈이 늘었어요. B를 눌러 도감을 열어 봐요.", "도감에 '들름'이 적히고 돈이 늘었어요. 위의 책 그림을 눌러 봐요.", ""],
	"dex_hint": ["위 띠 오른쪽의 책 그림이 도감이에요.", "", ""],
	"go_tend": ["M을 눌러 땅을 가꾸러 가요.", "왼쪽 위 '가꾸기'를 눌러 땅을 가꾸러 가요.", ""],
	"paint": ["아래에서 칸을 골라 땅의 칸 둘을 바꿔요. ({n} / 2)", "", ""],
	"paint_hint": ["습지나 물을 골라 풀밭 칸을 눌러요. ({n} / 2)", "", ""],
	"straw": ["아래 '벌이'에서 볏짚을 팔면 돈이 늘어요. 먹이로 남겨도 돼요.", "아래 동전 그림 '벌이'에서 볏짚을 팔면 돈이 늘어요. 먹이로 남겨도 돼요.", ""],
	"ai_open": ["오른쪽 '예보'를 펼쳐요. 어떤 이웃이 올지 알려 줘요.", "오른쪽 '예보'를 눌러 열어요. 어떤 이웃이 올지 알려 줘요.", ""],
	"ai_pick": ["예보에서 {crane} 이름을 눌러 봐요.", "", ""],
	"ai_basis": ["{crane_un} '모델'과 '문헌 규칙'이 함께 판단해요. '근거 보기'를 눌러요.", "", ""],
	"ai_read": ["들녘 이웃은 모델이 판단해요. {crane_un} 잠잘 물가를 문헌 규칙으로 더해요.", "", ""],
	"ai_hint": ["고른 이웃 아래 한 줄이 귀띔이에요. 무엇을 하면 좋을지 알려 줘요.", "", ""],
	"sleep": ["해가 져요. '잠자리에 들기'로 하루를 마쳐요.", "해가 져요. 위의 '잠자리'로 하루를 마쳐요.", ""],
	"morning": ["둘째 아침이에요. 이웃이 편히 지내면 '들름'에서 '머묾', '깃듦'으로 바뀌어요.", "", ""],
}
const LAYOUT_LINES := ["straw", "ai_open", "sleep", "dex_hint"]
## 할 일 단추의 말
const BTN_KEEP := "남겨 둘게요"
const BTN_NEXT := "다음"
const BTN_GOT := "알겠어요"
const SKIP := "건너뛰기"
const SKIP_AGAIN := "한 번 더 눌러요"

var ui: GameUi
var m: Dictionary
var _mg: Rect2
var box: VBoxContainer
## 장 머리(장 진행, 장 제목, 다섯 칸)와 건너뛰기. 첫 아침이 아닐 때(처음 마주칠 때 한 줄)는 숨김
var head: HBoxContainer
var line: Label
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
## 그림 찍기가 사람의 설정 파일을 건드리지 않고 걷는 방식을 정할 때(""이면 설정을 따름)
static var test_walk_mode := ""
var _tip_until := 0.0
var _poll := 0.0
var _skip_arm := 0.0
var _band_t := 0.0
var _clock := 0.0
## 땅 위의 고리(쇠기러기 논)
var _mark: MeshInstance3D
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
	line = UiKit.para("", "")
	line.name = "Line"
	line.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	line.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	box.add_child(line)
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
func say(text: String, btn: String = "", fn: Callable = Callable(), tip: bool = false, bar: bool = false) -> void:
	var was := _bar
	_bar = bar and text != ""
	if _bar and ui.bars_folded():
		ui.set_bars_folded(false)
	if _bar != was:
		ui._mark_dirty()
	var key := text + "|" + btn + "|" + str(tip) + "|" + str(chapter())
	if key == _shown:
		return
	_shown = key
	_btn_fn = fn
	_coach_mode = not tip and active()
	_fill_steps(_coach_mode)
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
	var vp := get_viewport_rect().size
	band.global_position = Vector2((vp.x - band.size.x) * 0.5, vp.y * 0.3)
	band.modulate.a = 1.0
	_step_word_shown(false)


func _tick_band(dt: float) -> void:
	if not band.visible:
		return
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
	Game.state.tut.step = n
	t = 0.0
	_enter(n)
	Game.store.save()
	Bus.ui.emit()


## 예보 장의 걸음(0 두루미 고르기, 1 근거 보기, 2 근거 읽기, 3 귀띔 읽기)
func _set_fc(k: int) -> void:
	Game.state.tut.fc = k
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


func start(replay: bool) -> void:
	var s: Dictionary = Game.state
	var tally: Dictionary = s.get("tally", {})
	s.tut = {"done": false, "step": 1, "day0": s.day, "year0": s.year, "t0": float(tally.get("tiles", 0)), "straw": "", "ai": false, "fc": -1, "dex": 0, "replay": replay}
	if replay:
		# 설정의 '첫 아침 다시 보기': 하던 판에서 들녘의 새벽으로 돌아가 다시 밟음
		Game.sim.ensure_here("field", SP)
		s.today.watched.erase(SP)
		s.clock = 1
		Game.sim.reset_phase()
		Bus.phase.emit(Game.sim.phase().id)
		Bus.actors.emit()
	watched = false
	yaw_acc = 0.0
	last_yaw = null
	ui.state.tut_band = 0
	var w = ui.walk_node()
	if w != null and w.has_method("to_spawn"):
		w.to_spawn()
	if Game.mode != Game.MODE_WALK:
		Game.set_mode(Game.MODE_WALK)
	_set_step(1)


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
		Bus.toast.emit("안내를 건너뛰었어요", "설정에서 첫 아침을 다시 볼 수 있어요.", 0)


func _open_recap() -> void:
	if recap != null and not recap.visible:
		recap.open()


func _on_recap_closed() -> void:
	if active() and int(_tut().get("step", 0)) == 8:
		finish(false)


func _process(dt: float) -> void:
	if ui != null and ui.in_room():
		hide_in_room()
		return
	frame(dt)


## 집 안에서는 안내를 감춤(방 위에 겹치지 않게). 나오면 다음 장면에서 다시 말함
func hide_in_room() -> void:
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
	if not active():
		aim(null)
		_show_mark(false)
		_tips(dt)
		return
	_watch_modal(s)
	if ui.modal_open():
		# 창 위에 고리가 겹치지 않게
		_show_mark(false)
		aim(null)
		if coach != null:
			coach.queue_redraw()
		return
	t += dt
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
	var go_walk := words("go_walk")
	if st == 1:
		if w != null:
			if last_yaw != null:
				yaw_acc += absf(float(w.yaw) - float(last_yaw))
			last_yaw = w.yaw
		if not walk:
			say(go_walk)
			aim(ui.top.mode_btn)
		else:
			say(words("look") if t < 14 else words("look_hint"))
			aim(null)
			if yaw_acc > 1.1 or (w != null and bool(w.moving) and t > 1.5):
				_set_step(2)
	elif st == 2:
		var c := _goose_spot()
		a.way = _which_way(c)
		if not walk:
			say(go_walk)
			aim(ui.top.mode_btn)
		else:
			say(words("walk") if t < 16 else words("walk_hint", a))
			aim(null)
		if w != null and walk:
			var walked := Vector2(float(w.pos.x) - float(s.tut.get("px", 0)), float(w.pos.y) - float(s.tut.get("pz", 0))).length()
			var d: float = (c - w.pos).length()
			if walked > 0.9 * U and d < 3.2 * U:
				_set_step(3)
	elif st == 3 or st == 4:
		# 이미 바라봐 적었으면 다가가기와 바라보기를 다시 말하지 않음
		if watched:
			_set_step(5)
			return
		if not walk:
			say(go_walk)
			aim(ui.top.mode_btn)
			return
		var gs := _geese()
		var up := gs.size() > 0 and gs.all(func(g): return bool(g.get("gone")) or str(g.get("state")) == "fly")
		var near := false
		if gs.is_empty():
			near = w != null and (_goose_spot() - w.pos).length() < 2.5 * U
		else:
			for g in gs:
				if not bool(g.get("gone")) and not (str(g.get("state")) in ["fly", "land"]):
					var p: Vector3 = (g as Node3D).global_position
					if w != null and Vector2(p.x - w.pos.x, p.z - w.pos.y).length() < 2.5 * U:
						near = true
		if up:
			say(words("flew"))
			aim(null)
		elif st == 3:
			a.way = _which_way(_goose_spot())
			say(words("approach", a) if t < 18 else words("approach_hint", a))
			aim(null)
			if near and t > 4:
				_set_step(4)
		else:
			var binoc := w != null and bool(w.get("binoc"))
			if t >= 18:
				say(words("watch_hint"))
			else:
				say(words("watch_on", a) if binoc else words("watch", a))
			# 쌍안경을 권함(없이도 가까이서 바라보면 적힘)
			if binoc:
				aim(null)
			else:
				aim(_find(ui.walkbar, "Binoc") if _touch() else (ui.walkbar.hint as Control))
	elif st == 5:
		if Num.truthy(s.tut.get("dex")):
			_set_step(6)
			return
		say(words("dex") if t < 20 else words("dex_hint"))
		aim(_find(ui.top, "Screen_dex"))
	elif st == 6:
		_step_tend(s, walk, a)
	elif st == 7:
		if s.day != s.tut.day0 or s.year != s.tut.year0:
			_set_step(8)
			return
		say(words("sleep"))
		aim(ui.top.sleep_btn)
	elif st == 8:
		say(words("morning"), BTN_NEXT, _open_recap)
		aim(act_btn)


## 여섯째 차례: 가꾸기 장(칸 둘, 볏짚과 돈)과 예보 장(두루미 고르기, 근거 보기, 근거 읽기, 귀띔 읽기)
func _step_tend(s: Dictionary, walk: bool, a: Dictionary) -> void:
	var paints := float(s.get("tally", {}).get("tiles", 0)) - float(s.tut.get("t0", 0))
	if float(s.today.get("sold", 0)) > 0 and str(s.tut.get("straw", "")) == "":
		s.tut.straw = "sold"
	var fc := int(s.tut.get("fc", -1))
	if walk:
		say(words("go_tend"))
		aim(ui.top.mode_btn)
		return
	if fc < 0:
		if paints < 2 and float(s.money) >= 3:
			a.n = str(maxi(0, int(paints)))
			say(words("paint", a) if t < 25 else words("paint_hint", a), "", Callable(), false, true)
			aim(_find(ui.tools, "Chips"))
			return
		if str(s.tut.get("straw", "")) == "":
			say(words("straw"), BTN_KEEP, _leave_straw, false, true)
			aim(_find(ui.tools, "Tab_earn"))
			return
		_set_fc(0)
		fc = 0
	if fc == 0:
		if not ui.ai._is_open():
			say(words("ai_open"))
			aim(ui.ai.tab)
		else:
			say(words("ai_pick", a))
			aim(_find(ui.ai.sheet, "Row_" + CRANE))
	elif fc == 1:
		say(words("ai_basis", a))
		aim(_find(ui.ai.sheet, "Basis"))
	elif fc == 2:
		say(words("ai_read", a), BTN_NEXT, func(): _set_fc(3))
		aim(act_btn)
	else:
		say(words("ai_hint", a), BTN_GOT, func(): _set_step(7))
		var row := _find(ui.ai.sheet, "Row_" + CRANE)
		aim(_find(row, "Hint") if row != null else null)


func _find(root: Node, nm: String) -> Control:
	if root == null or not is_instance_valid(root):
		return null
	return root.find_child(nm, true, false) as Control


## 땅 위의 고리(쇠기러기 논). 걷는 화면에서 논까지 가고 다가가는 동안만
func _show_mark(on: bool) -> void:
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
		tm.inner_radius = 2.5
		tm.outer_radius = 2.8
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
	var c := _goose_spot()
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
		# 가리키는 단추가 들지 않은 띠와 단추는 어둡게(위 띠와 걷기 단추는 하나씩)
		var veils: Array = [ui.tools, ui.ai.sheet if ui.ai != null else null, ui.ai.tab if ui.ai != null else null]
		if ui.top != null:
			veils.append(ui.top.mode_btn)
			veils.append(ui.top.info)
			if ui.top.right != null:
				veils.append_array(ui.top.right.get_children())
		if ui.walkbar != null:
			veils.append_array(ui.walkbar.buttons.get_children())
			veils.append(ui.walkbar.hint)
		for v in veils:
			var c := v as Control
			if c == null or not is_instance_valid(c) or not c.is_visible_in_tree() or c == target or c.is_ancestor_of(target):
				continue
			draw_rect(inv * c.get_global_rect(), Color(NotebookTheme.C.ink, 0.36))
		var k := 0.5 + 0.5 * sin(pulse * 4.0)
		var r: Rect2 = (inv * target.get_global_rect()).grow(float(m.gap) * (0.35 + 0.25 * k))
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

## [열쇠, 조건, 글]. 첫 판에 없는 것(다른 구역, 사진)은 뺌. 자리 말은 고도 판의 배치에 맞춤(소식은 왼쪽 위)
func _tip_list() -> Array:
	return [
		# 바닷가에 처음 들어왔을 때 하는 법(3차 회의 준형 1번). 관찰 자리 안내(걷는 화면의 알림)와 겹치지 않게 그 자리 밖에서만
		["coast_intro", func(s, _Z): return str(s.zone) == "coast" and _zone_intro("coast") != "" and not _at_watch_spot(), _zone_intro("coast")],
		["news", func(s, _Z): return (s.today.get("news", []) as Array).size() > 0 and (s.day > 1 or s.year > 1), "왼쪽 위 소식은 할 거리예요. 안 해도 돼요."],
		["trash", func(_s, Z): return _near(Z.get("trash", []), "got", 2.6), "검은 것은 폐비닐이에요. 가까이 가면 주워요."],
		["trace", func(_s, Z): return _near(Z.get("traces", []), "found", 3.0), "반짝이는 것은 흔적이에요. 가까이 가면 찾아요."],
		["guest", func(_s, Z): return Z.get("guest") is Dictionary and Z.guest.get("state") == "waiting", "손님이 왔어요. 왼쪽 위에서 받을지 골라요."],
		# 영국갯끈풀은 무엇인지 한 줄 더(3차 회의 준형 3번). 규칙에서는 번지지 않고, 두는 동안 날마다 편안함이 깎임(Sim 의 intruderLeft)
		["intruder_spartina", func(_s, Z): return Z.get("intruder") is Dictionary and str(Z.intruder.get("id")) == "spartina", "불청객 영국갯끈풀이 왔어요. 밖에서 들어온 풀이에요. 두면 날마다 이웃의 편안함이 깎여요. 왼쪽 위에서 걷어 내요."],
		["intruder", func(_s, Z): return Z.get("intruder") is Dictionary and str(Z.intruder.get("id")) != "spartina", "불청객이 왔어요. 왼쪽 위에서 걷어 내요."],
		["care", func(s, _Z): return Num.truthy(s.flags.get("careOpen")), "이제 아래 '돌봄'에서 푯말과 가림막을 살 수 있어요. 하나만 놓아도 들녘 이웃 모두가 날마다 더 편안해져요."],
		["watergate", func(s, _Z): return care_tab and s.zone == "field", "물꼬를 논에 놓으면 얕은 물이 고여요. 두루미와 황새가 좋아해요."],
		["stay", func(s, Z): return _stage_due(s, Z, 2), "머무는 이웃이 있어요. 바라보면 '머묾'이 적혀요."],
		["settled", func(s, Z): return _stage_due(s, Z, 3), "깃든 이웃이 있어요. 바라보면 자리에 이름을 지어요."],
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


func _near(list: Array, flag: String, r: float) -> bool:
	var w = ui.walk_node()
	if Game.mode != Game.MODE_WALK or w == null:
		return false
	for o in list:
		if not Num.truthy(o.get(flag)) and Vector2(float(o.x) * U - w.pos.x, float(o.z) * U - w.pos.y).length() < r * U:
			return true
	return false


func _stage_due(s: Dictionary, Z: Dictionary, k: int) -> bool:
	for sp in Game.content.zone(str(s.zone)).species:
		if Z.here.has(sp.id) and Game.sim.stage(sp.id) == k and float(s.rec.get(sp.id, 0)) < k:
			return true
	return false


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
			say(tp[2], "", Callable(), true, tp[0] in BAR_TIPS and Game.mode == Game.MODE_TEND)
			_tip_until = 16.0 if tp[0] == "coast_intro" else 10.0  # 네 줄은 읽는 데 더 걸림
			return
