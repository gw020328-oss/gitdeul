class_name UiTutorial
extends PanelContainer
## 첫 아침(웹 판 tutorial.js). 화면 아래에 한 줄만 뜨고, 그 일을 실제로 해야 다음으로 넘어감. 헤매면 잠시 뒤 귀띔.
## 어디까지 했는지는 Game.state.tut 에 저장. 첫 아침에 다루지 않는 것은 처음 마주칠 때 한 줄로 한 번만(TIPS).
## 손가락이면 손가락의 말로, PC면 웹 판의 말 그대로. 지도는 첫 판에 없어 여덟째 차례는 시간만 기다림.

const SP := "wfgoose"
const U := 2.7   # 땅 단위 하나 = 2.7m (WalkCfg.U)
const BAR_TIPS := ["care", "watergate"]   # 아래 도구 칸의 갈래를 가리키는 한 줄
## 첫 화면의 세 걸음(GD-46). 첫 아침의 차례가 어느 걸음인지 줄 앞에 그림으로 보임. [기호, 말, 이 걸음에 드는 차례]
const STEPS := [["sprout", "땅을 가꾸면", [6]], ["bird", "이웃이 찾아와", [1, 2, 3, 4, 5]], ["feather", "깃들어요", [7, 8]]]

var ui: GameUi
var m: Dictionary
var _mg: Rect2
var line: Label
## 줄 앞의 세 걸음 표시(지금 걸음은 짙게와 말, 한 걸음은 채운 빛, 남은 걸음은 옅게)
var steps_box: HBoxContainer
var act_btn: Button
var skip_btn: Button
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
## 그림 찍기가 사람의 설정 파일을 건드리지 않고 걷는 방식을 정할 때(""이면 설정을 따름)
static var test_walk_mode := ""
var _tip_until := 0.0
var _poll := 0.0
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
	var row := UiKit.hbox(m.gap)
	add_child(row)
	steps_box = UiKit.hbox(float(m.gap) * 0.4)
	steps_box.name = "Steps"
	steps_box.visible = false
	row.add_child(steps_box)
	line = UiKit.para("", "")
	line.name = "Line"
	line.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	line.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	row.add_child(line)
	act_btn = UiKit.button("", "", m, "Primary")
	act_btn.name = "Act"
	act_btn.pressed.connect(func():
		if _btn_fn.is_valid():
			_btn_fn.call())
	row.add_child(act_btn)
	skip_btn = UiKit.button("건너뛰기", "", m, "Flat")
	skip_btn.name = "Skip"
	skip_btn.pressed.connect(func():
		if active():
			finish(true))
	row.add_child(skip_btn)
	Bus.record.connect(_on_record)
	Bus.watched.connect(_on_watched)
	Bus.ai_pick.connect(_on_ai_pick)
	Bus.pal_tab.connect(_on_pal_tab)
	_shown = ""
	if active():
		_enter(int(Game.state.tut.step))


func _on_record(o: Dictionary) -> void:
	if str(o.get("sp", "")) == SP:
		watched = true


func _on_watched(sp: String) -> void:
	if sp == SP:
		watched = true


func _on_ai_pick(_sp: String) -> void:
	if active():
		Game.state.tut.ai = true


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


## 첫날에는 아침 소식을 띄우지 않음(웹 판 quietMorning)
func quiet_morning() -> bool:
	var tu := _tut()
	return not Num.truthy(tu.get("done", true)) and int(tu.get("step", 0)) < 7


func _touch() -> bool:
	return UiLayout.touch() or ui.is_phone()


# ---------------------------------------------------------------- 한 줄

## bar: 이 줄이 아래 띠의 단추(칸 칩, 갈래)를 가리킴. 띠가 접혀 있으면 폄
## 띠를 가리키는 동안에는 띠의 '접기' 단추를 숨김(points_at_bar). 접어도 다음 장면에 다시 펴져 눌러도 아무 일 없는 단추로 보였음(12월 8일 폰 시험)
func say(text: String, btn: String = "", fn: Callable = Callable(), tip: bool = false, bar: bool = false) -> void:
	var was := _bar
	_bar = bar and text != ""
	if _bar and ui.bars_folded():
		ui.set_bars_folded(false)
	if _bar != was:
		ui._mark_dirty()
	var key := text + "|" + btn + "|" + str(tip)
	if key == _shown:
		return
	_shown = key
	_btn_fn = fn
	_fill_steps(not tip and active())
	visible = text != ""
	line.text = text
	act_btn.visible = btn != ""
	act_btn.text = btn
	skip_btn.visible = not tip
	if visible:
		_place.call_deferred()


## 세 걸음 표시를 지금 차례에 맞게 채움
func _fill_steps(on: bool) -> void:
	for c in steps_box.get_children():
		steps_box.remove_child(c)
		c.queue_free()
	steps_box.visible = on
	if not on:
		return
	var st := int(_tut().get("step", 0))
	var cur := -1
	for i in STEPS.size():
		if st in STEPS[i][2]:
			cur = i
	for i in STEPS.size():
		var done: bool = cur >= 0 and STEPS[i][2].max() < st and i != cur
		var col: Color = NotebookTheme.C.accent if i == cur else (Color(NotebookTheme.C.accent, 0.45) if done else Color(NotebookTheme.C.line, 0.9))
		var ic := UiKit.icon(str(STEPS[i][0]), float(m.icon) * 0.8, col)
		ic.name = "Step%d" % i + ("_now" if i == cur else ("_done" if done else ""))
		ic.tooltip_text = str(STEPS[i][1])
		ic.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		steps_box.add_child(ic)
		if i == cur:
			var l := UiKit.label(str(STEPS[i][1]), "Small", NotebookTheme.C.accent)
			l.name = "StepWord"
			l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			steps_box.add_child(l)


## 지금 걸음의 말(시험과 찍기가 읽음). 첫 아침이 아니면 ""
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


func _place() -> void:
	if not is_inside_tree():
		return
	var vp := get_viewport_rect().size
	var w := minf(vp.x - _mg.position.x - _mg.size.x, float(m.toast_w) * 1.15)
	_fit_line(w)
	var bottom := vp.y - _mg.size.y
	if Game.mode == Game.MODE_TEND and ui.tools != null and ui.tools.visible:
		bottom = ui.tools.position.y - float(m.gap)
	elif Game.mode == Game.MODE_WALK and ui.walkbar != null:
		if ui.walkbar.hint.visible:
			bottom = ui.walkbar.hint.position.y - float(m.gap)
		elif ui.walkbar.buttons.visible:
			# 오른쪽 아래 큰 단추를 피해 왼쪽으로
			w = minf(w, ui.walkbar.buttons.position.x - _mg.position.x - float(m.gap) * 2.0)
			_fit_line(w)
	position = Vector2((vp.x - size.x) * 0.5, bottom - size.y)
	if Game.mode == Game.MODE_WALK and ui.walkbar != null and ui.walkbar.buttons.visible:
		position.x = _mg.position.x + maxf(0.0, (ui.walkbar.buttons.position.x - _mg.position.x - size.x) * 0.5)


## 줄바꿈하는 글은 너비를 먼저 주어야 높이가 맞게 셈해짐
func _fit_line(w: float) -> void:
	var side := float(m.gap) * 4.0
	if act_btn.visible:
		side += act_btn.get_combined_minimum_size().x + float(m.gap)
	if skip_btn.visible:
		side += skip_btn.get_combined_minimum_size().x + float(m.gap)
	if steps_box.visible:
		side += steps_box.get_combined_minimum_size().x + float(m.gap)
	var lw := maxf(float(m.body) * 6.0, w - side)
	line.custom_minimum_size = Vector2(lw, 0)
	# 줄바꿈 글의 높이는 지금 너비로 셈하므로 너비를 먼저 씌움
	line.size = Vector2(lw, line.size.y)
	line.custom_minimum_size.y = line.get_minimum_size().y
	custom_minimum_size.x = 0
	reset_size()
	size = get_combined_minimum_size()


# ---------------------------------------------------------------- 차례

func _set_step(n: int) -> void:
	Game.state.tut.step = n
	t = 0.0
	_enter(n)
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
	s.tut = {"done": false, "step": 1, "day0": s.day, "year0": s.year, "t0": float(tally.get("tiles", 0)), "straw": "", "ai": false, "replay": replay}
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
	var w = ui.walk_node()
	if w != null and w.has_method("to_spawn"):
		w.to_spawn()
	if Game.mode != Game.MODE_WALK:
		Game.set_mode(Game.MODE_WALK)
	_set_step(1)


func resume() -> void:
	if not active():
		return
	var s: Dictionary = Game.state
	watched = Num.truthy(s.today.recToday.get(SP)) or Num.truthy(s.today.watched.get(SP))
	t = 0.0
	_enter(int(s.tut.step))


func finish(skipped: bool) -> void:
	var s: Dictionary = Game.state
	s.tut.done = true
	s.tut.step = 0
	Game.sim.clock_max = -1.0
	say("")
	if not s.has("seen"):
		s.seen = {}
	if not skipped:
		s.seen.news = 1
	Game.store.save_now()
	Bus.ui.emit()
	if skipped:
		Bus.toast.emit("안내를 건너뛰었어요", "설정에서 첫 아침을 다시 볼 수 있어요.", 0)


func _process(dt: float) -> void:
	if ui != null and ui.in_room():
		hide_in_room()
		return
	frame(dt)


## 집 안에서는 안내 한 줄을 감춤(방 위에 겹치지 않게). 나오면 다음 장면에서 다시 말함
func hide_in_room() -> void:
	if visible:
		visible = false
	_shown = ""
	_bar = false


## 한 장면(웹 판 TU.frame). 시험이 직접 부를 수 있게 dt 를 받음
func frame(dt: float) -> void:
	var s = Game.state
	if s == null or not Num.truthy(s.get("started")) or Game.sim == null:
		return
	if not active():
		_tips(dt)
		return
	if ui.modal_open():
		return
	t += dt
	var st := int(s.tut.step)
	var w = ui.walk_node()
	var walk := Game.mode == Game.MODE_WALK
	var name: String = Game.content.sp[SP].name
	var touch := _touch()
	# 손가락이면 걷는 방식(누른 곳으로 걷기, 막대)에 맞는 말로. 걷는 화면(G4)의 설정만 읽음
	var wm := test_walk_mode if test_walk_mode != "" else (Game.settings.walk_mode() if Game.settings != null else Settings.WALK_TAP)
	var sticks := touch and wm == Settings.WALK_STICKS
	var go_walk := "왼쪽 위 '걷기'를 눌러 들녘으로 내려가요." if touch else "M을 눌러 들녘으로 내려가요."
	if st == 1:
		if w != null:
			if last_yaw != null:
				yaw_acc += absf(float(w.yaw) - float(last_yaw))
			last_yaw = w.yaw
		if not walk:
			say(go_walk)
		else:
			if sticks:
				say("오른쪽 반을 끌어 들녘을 둘러보세요." if t < 14 else "화면 오른쪽을 한 손가락으로 끌면 둘러볼 수 있어요.")
			elif touch:
				say("화면을 끌어 들녘을 둘러보세요." if t < 14 else "한 손가락으로 끌면 둘러볼 수 있어요.")
			else:
				say("마우스로 들녘을 둘러보세요." if t < 14 else "화면을 한 번 누르면 둘러볼 수 있어요.")
			if yaw_acc > 1.1 or (w != null and bool(w.moving) and t > 1.5):
				_set_step(2)
	elif st == 2:
		var c := _goose_spot()
		if not walk:
			say(go_walk)
		else:
			if sticks:
				say("왼쪽 막대로 볏짚 놓인 논까지 걸어가요." if t < 16 else "논은 " + _which_way(c) + "에 있어요. 왼쪽 반에 엄지를 대고 그쪽으로 밀어요.")
			elif touch:
				say("볏짚 놓인 논을 눌러 걸어가요." if t < 16 else "논은 " + _which_way(c) + "에 있어요. 그쪽 땅을 눌러요.")
			else:
				say("W A S D로 볏짚 놓인 논까지 걸어가요." if t < 16 else "논은 " + _which_way(c) + "에 있어요. W로 걸어요.")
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
			return
		var gs := _geese()
		var up := gs.size() > 0 and gs.all(func(a): return bool(a.get("gone")) or str(a.get("state")) == "fly")
		var near := false
		if gs.is_empty():
			near = w != null and (_goose_spot() - w.pos).length() < 2.5 * U
		else:
			for a in gs:
				if not bool(a.get("gone")) and not (str(a.get("state")) in ["fly", "land"]):
					var p: Vector3 = (a as Node3D).global_position
					if w != null and Vector2(p.x - w.pos.x, p.z - w.pos.y).length() < 2.5 * U:
						near = true
		if up:
			say("가만히 있으면 다시 내려앉아요.")
		elif st == 3:
			if t < 18:
				say(name + " 무리예요. 자주 오는 '잦은 발길'이에요. 천천히 다가가요.")
			else:
				say(("막대를 끝까지 밀지 말고 " if sticks else "두 번 누르지 말고 " if touch else "Shift 없이 ") + _which_way(_goose_spot()) + "으로 천천히 걸어가요.")
			if near and t > 4:
				_set_step(4)
		else:
			if touch:
				say("멈춰서 화면 가운데를 " + name + "에 맞추고 바라보세요." if t < 18 else "3초쯤 가만히 바라보면 적혀요.")
			else:
				say("멈춰서 가운데 점을 " + name + "에 맞추고 바라보세요." if t < 18 else "3초쯤 가만히 바라보면 적혀요.")
	elif st == 5:
		say("도감에 '들름'이 적히고 돈이 늘었어요.")
		if t > 7:
			_set_step(6)
	elif st == 6:
		var paints := float(s.get("tally", {}).get("tiles", 0)) - float(s.tut.get("t0", 0))
		if float(s.today.get("sold", 0)) > 0 and str(s.tut.get("straw", "")) == "":
			s.tut.straw = "sold"
		if walk:
			say("왼쪽 위 '가꾸기'를 눌러 땅을 가꾸러 가요." if touch else "M을 눌러 땅을 가꾸러 가요.")
		elif paints < 2 and float(s.money) >= 3:
			var n := str(maxi(0, int(paints)))
			say(("아래에서 칸을 골라 땅의 칸 둘을 바꿔요. (" + n + " / 2)") if t < 25 else ("습지나 물을 골라 풀밭 칸을 눌러요. (" + n + " / 2)"), "", Callable(), false, true)
		elif str(s.tut.get("straw", "")) == "":
			say("'벌이'에서 볏짚을 팔거나, 먹이로 남겨요.", "남겨 둘게요", _leave_straw, false, true)
		elif not Num.truthy(s.tut.get("ai")):
			say("오른쪽 '예보'를 열고 이웃 이름을 눌러 봐요." if ui.is_phone() else "오른쪽 예보에서 이웃 이름을 눌러 봐요.")
		else:
			_set_step(7)
	elif st == 7:
		if s.day != s.tut.day0 or s.year != s.tut.year0:
			_set_step(8)
			return
		say("해가 져요. '잠자리에 들기'로 하루를 마쳐요." if not ui.is_phone() else "해가 져요. 위의 '잠자리'로 하루를 마쳐요.")
	elif st == 8:
		say("둘째 아침이에요. 이제 마음껏 가꿔요.")
		if t > 18:
			finish(false)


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
