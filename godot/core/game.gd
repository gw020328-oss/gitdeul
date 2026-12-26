extends Node
## 지금 판을 쥐는 자리. 자동 로드 이름은 Game.
## 웹 판의 GD(GD.S, GD.sim, GD.state, GD.SP 등)에 해당함.
##
## 규칙 자체는 core/의 RefCounted 클래스라 시험과 균형 모의는 이 자동 로드 없이 직접 만들어 씀.
## 화면 쪽(World, Modes, UI)만 Game을 봄. 부르는 이름과 꼴은 core/README.md.
## 이 파일의 주인은 G1임(godot/core/README.md). 다른 세션은 바라는 줄을 보고에 적음.
##
## 판의 시작(웹 판 main.js의 onStart): 켤 때 Game이 저장을 읽어 둠(state). 첫 화면이
##   새로 하기  Game.new_game("지킴이 이름", "보호구역 이름")
##   이어 하기  Game.continue_game()        (Game.has_save()가 참일 때)
## 를 부르면 그때부터 시간이 흐름(state.started).

const MODE_TEND := "tend"
const MODE_WALK := "walk"
const INPUT_TOUCH := "touch"
const INPUT_PC := "pc"
const LAYOUT_PC := "pc"
const LAYOUT_PHONE := "phone"
## PC 창의 가장 작은 크기(설계 3장). 내보낸 판(release)에서만 걺. 개발 중에는 폰 크기 창(1200x540)을 띄워야 해서 걸지 않음
const MIN_WINDOW := Vector2i(1280, 720)

## AI 패널의 설명 글이 나옴(Game.request_explain의 답). 나중에 Bus로 옮길 자리
signal explain_ready(zone_id: String, species_id: String, text: String)
## 설명 셈이 한 장면보다 길어 따로 돌리기 시작함. 답이 올 때까지 패널에 "살펴보는 중"을 보임
signal explain_busy(zone_id: String, species_id: String)
## 예산 계획의 답(Game.request_plan). 답의 꼴은 core/README.md "예산 계획". 나중에 Bus로 옮길 자리
signal plan_ready(zone_id: String, species_ids: Array, result: Dictionary)
## 계획 셈을 따로 돌리기 시작함. 답이 올 때까지 "살펴보는 중"을 보임
signal plan_busy(zone_id: String, species_ids: Array)
## 구역 완성(그 구역의 어려운 발길이 모두 깃듦). 첫 판에서는 이 판의 맺음(솟대, 맺는 글, 계속 놀기). 나중에 Bus로 옮길 자리
signal zone_completed(zone_id: String)
## 이 판에 든 구역이 모두 완성됨(판 전체의 맺음). zone_completed 바로 뒤에 옴. 나중에 Bus로 옮길 자리
signal all_completed

## 지금 판의 상태(웹 판 GD.S). 저장되는 JSON과 같은 꼴. store.S와 같은 것(새 판을 만들면 바뀌므로 늘 Game.state로 읽음)
var state: Dictionary:
	get:
		return store.S if store != null else {}
## 규칙(웹 판 SIM). core/sim.gd
var sim: Sim = null
## 구역과 종의 내용(웹 판 GD.ZONES, GD.SP 등). core/content.gd
var content: Content = null
## 저장과 불러오기(웹 판 GD.state). core/store.gd
var store: Store = null
## AI 판단(웹 판 GD.rules). core/rules.gd. 들녘 7종은 학생 모델(core/field_model.gd)
var rules: Rules = null
## 웹 판 GD.CFG(data/config.json)
var cfg: Dictionary = {}
## 저장 파일에서 이어 할 판을 읽었는가
var loaded_save := false
## 이번에 내는 판의 설정(data/release.json. 지금은 네 구역 판). core/release.gd
var release: Release = null
## 저장을 읽을 때 이 판의 설정에 맞춰 연 구역(들녘만 있던 1.0.0의 저장에서 냇가가 열리는 때 등)
var opened_on_load: Array = []
## 따로 도는 설명 셈: 열쇠 "구역|종" -> 일 번호
var _explain_jobs := {}
## 예산 계획기(core/planner.gd)
var planner: Planner = null
## 따로 도는 계획 셈: 열쇠 -> {id, zone, ids, args}
var _plan_jobs := {}
## 기기 설정(조작, 그래픽, 배치). 게임 판과 따로 저장됨
var settings := Settings.new()
## 지금 켜진 화면. 바꿀 때는 set_mode를 씀
var mode := MODE_TEND
## 마지막으로 들어온 입력의 갈래. 바뀌면 Bus.input_kind
var input_kind := INPUT_TOUCH if OS.has_feature("mobile") else INPUT_PC
## 개발 스위치: 실행할 때 -- --phone 이면 "phone". 이 실행 동안만 설정 ui/layout보다 앞섬(설정 파일에는 쓰지 않음).
## 디버그 판에서만 켜짐. F4(dev_layout)로 돌리는 중에 폰과 PC를 오감
var launch_layout := ""


func _ready() -> void:
	settings.load_file()
	_boot_rules()
	apply_graphics()
	if not OS.has_feature("mobile") and not OS.is_debug_build() and DisplayServer.get_name() != "headless":
		get_window().min_size = MIN_WINDOW
	if OS.is_debug_build() and "--touch" in OS.get_cmdline_user_args():
		set_touch_emulation(true)
	launch_layout = layout_from_args(OS.get_cmdline_user_args(), OS.is_debug_build())


## 가꾸는 화면과 걷는 화면을 오감. 실제로 카메라와 몸짓을 켜고 끄는 것은 Modes 아래 장면이 Bus.mode를 받아서 함
func set_mode(mode_id: String) -> void:
	if mode_id == mode:
		return
	assert(mode_id in [MODE_TEND, MODE_WALK], "모르는 화면: " + mode_id)
	mode = mode_id
	Bus.mode.emit(mode_id)


## 지금의 품질 단계 이름(Quality의 상수). 그리는 쪽은 Quality.values(Game.quality_tier())로 값을 읽음
func quality_tier() -> String:
	return Quality.resolve(settings.get_value("graphics/quality"))


## 품질 단계를 지금 창에 씀. 설정이 바뀌면 다시 부름(Bus.settings_changed를 받는 쪽이 부르거나 설정 창이 부름).
## 초당 장면 수 제한은 폰과 내보낸 판에서만 걺. 개발 중에 이 컴퓨터에서 빠르기를 재는 일을 막지 않게
func apply_graphics() -> void:
	var cap := OS.has_feature("mobile") or not OS.is_debug_build()
	Quality.apply(quality_tier(), get_tree().root, cap)
	var fps: int = settings.get_value("graphics/fps")
	if cap and fps > 0:
		Engine.max_fps = fps


## 화면 배치: "pc" 또는 "phone". 설정 ui/layout이 auto면 폰에서 phone, 그 밖에는 pc(설계 6장).
## 배치에 따른 글자와 단추의 크기는 ui/layout.gd(G7)가 정함. 사람이 더 곱하는 배율은 ui_scale()
## 개발 스위치(launch_layout)가 켜져 있으면 그것이 먼저임
func ui_layout() -> String:
	if launch_layout == LAYOUT_PC or launch_layout == LAYOUT_PHONE:
		return launch_layout
	var l: String = settings.get_value("ui/layout")
	if l == LAYOUT_PC or l == LAYOUT_PHONE:
		return l
	return LAYOUT_PHONE if OS.has_feature("mobile") else LAYOUT_PC


## 실행 인자에서 개발용 배치를 읽음. -- --phone 이면 "phone", 아니면 "". 출시 판(debug가 false)에서는 늘 ""
static func layout_from_args(args: PackedStringArray, debug: bool) -> String:
	if debug and "--phone" in args:
		return LAYOUT_PHONE
	return ""


## 개발 스위치: 돌리는 중에 배치를 폰과 PC로 오감(F4). 설정 파일에는 쓰지 않고, 화면은 ui/layout이 바뀐 것처럼 다시 지음
func toggle_launch_layout() -> void:
	launch_layout = LAYOUT_PC if ui_layout() == LAYOUT_PHONE else LAYOUT_PHONE
	Bus.settings_changed.emit("ui/layout", launch_layout)


## 글자와 단추에 더 곱하는 배율(기준 1.0)
func ui_scale() -> float:
	return float(settings.get_value("ui/scale"))


## 개발 스위치: 마우스 왼쪽 단추를 손가락 하나로 바꿈(폰 크기 창에서 손가락 조작을 해 볼 때).
## 켜는 법: F2(dev_touch), 또는 실행할 때 -- --touch. 디버그 판에서만 됨
func set_touch_emulation(on: bool) -> void:
	Input.emulate_touch_from_mouse = on
	_set_input_kind(INPUT_TOUCH if on else INPUT_PC)


func _input(event: InputEvent) -> void:
	if OS.is_debug_build() and event.is_action_pressed("dev_touch"):
		set_touch_emulation(not Input.emulate_touch_from_mouse)
		return
	if OS.is_debug_build() and event.is_action_pressed("dev_layout"):
		toggle_launch_layout()
		return
	var kind := input_kind_of(event)
	if kind != "":
		_set_input_kind(kind)


## 사건 하나가 손가락인지 PC인지. 어느 쪽도 아니면 ""
## 손가락이 낸 흉내 마우스(device -1)와, 손가락 흉내 스위치가 켜진 동안의 마우스는 PC로 치지 않음
static func input_kind_of(event: InputEvent) -> String:
	if event is InputEventScreenTouch or event is InputEventScreenDrag:
		return INPUT_TOUCH
	if event is InputEventMouse:
		if event.device == InputEvent.DEVICE_ID_EMULATION or Input.emulate_touch_from_mouse:
			return ""
		return INPUT_PC
	if event is InputEventKey:
		# 화면 자판(아이폰 GDTKeyboardInputView)이 낸 글쇠는 PC로 치지 않음. 자판이 떠 있거나,
		# 자판이 글자마다 내는 꼴(물리 글쇠 없음)이면 손가락 판 그대로 둠(이름을 쓴 뒤 폰이 PC 꼴로 바뀌지 않게)
		var k := event as InputEventKey
		if screen_keyboard_up() or (k.physical_keycode == KEY_NONE and k.keycode == KEY_NONE):
			return ""
		return INPUT_PC
	return ""


## 시험용: 0 이상이면 화면 자판의 높이로 씀
static var test_screen_keyboard_h := -1


static func screen_keyboard_up() -> bool:
	if test_screen_keyboard_h >= 0:
		return test_screen_keyboard_h > 0
	return DisplayServer.has_feature(DisplayServer.FEATURE_VIRTUAL_KEYBOARD) and DisplayServer.virtual_keyboard_get_height() > 0


func _set_input_kind(kind: String) -> void:
	if kind == input_kind:
		return
	input_kind = kind
	Bus.input_kind.emit(kind)


# ---------- 규칙과 판 (G1) ----------

## 내용, 학생 모델, 규칙, 저장을 만들고 저장을 읽음. 시간은 아직 흐르지 않음(state.started가 거짓)
func _boot_rules() -> void:
	cfg = Cfg.d()
	content = Content.new()
	store = Store.new(content)
	rules = Rules.new(content, store, FieldModel.shared())
	# 다른 구역의 학생 모델: data/student_<구역>.json 이 있으면 꽂음(GD-57). 웹 판과 금본의 규칙 셈(tools/golden/driver.gd)에는 없음
	for z in content.zones:
		if z.id != "field":
			rules.set_model(z.id, Rules.load_model(z.id))
	sim = Sim.new(content, store, rules)
	# 불청객이 땅을 보고 옴(GD-46). 끄면 전의 규칙 그대로
	if IntruderLand.is_on():
		sim.intruder_land = IntruderLand.new(content)
	if IntruderStay.is_on():
		sim.intruder_stay = IntruderStay.new(sim.intruder_land)
	planner = Planner.new(FieldModel.shared())
	release = Release.load_file()
	sim.release = release
	sim.zone_done.connect(func(z):
		zone_completed.emit(z)
		if sim.all_zones_done():
			all_completed.emit())
	sim.land.connect(func(z, keys, all): Bus.land.emit(z, keys, all))
	sim.objects.connect(func(): Bus.objects.emit())
	sim.actors.connect(func(): Bus.actors.emit())
	sim.phase_changed.connect(func(p): Bus.phase.emit(p))
	sim.night_end.connect(func(): Bus.night_end.emit())
	sim.morning.connect(func(): Bus.morning.emit())
	sim.year_end.connect(func(sum): Bus.year_end.emit(sum))
	sim.zone_changed.connect(func(z): Bus.zone.emit(z))
	sim.watched_sp.connect(func(id): Bus.watched.emit(id))
	sim.recorded.connect(func(info): Bus.record.emit(info))
	sim.traced.connect(func(info): Bus.trace.emit(info))
	# 시험과 도구(--script)는 사람의 저장을 읽거나 쓰지 않음
	if _is_tool_run():
		store.disabled = true
	loaded_save = store.load()
	# 구역이 이 판의 규칙으로 열리기 전에 남김(아직 안 열린 구역의 판이 곧 처음 모습)
	_keep_first()
	_keep_land()
	_fit_release()


func _is_tool_run() -> bool:
	var a := OS.get_cmdline_args()
	return "--script" in a or "-s" in a


## 이어 할 저장이 있는가(첫 화면의 "이어 하기")
func has_save() -> bool:
	return loaded_save and Num.truthy(state.get("started"))


## 새 판(웹 판 onStart(fresh)). 이름은 비워도 됨
func new_game(keeper: String = "", park: String = "") -> void:
	store.reset()
	_keep_first(true)
	_keep_land()
	state.started = true
	state.keeper = keeper
	state.park = park
	sim.start_day()
	Bus.land.emit(state.zone, PackedStringArray(), true)
	Bus.actors.emit()
	Bus.ui.emit()


## 이 판에 땅의 성격이 없으면 만듦(core/land_learn.gd. 새 판, 그리고 1.0과 1.1.0의 저장을 열 때). 만난 이웃과 깃든 이웃은 손대지 않음.
## 시험과 도구에서는 만들지 않음(누가 오는지가 돌 때마다 달라짐). 이것을 보는 시험은 LandLearn.test_on을 1로 둠
func _keep_land() -> void:
	if not _is_tool_run() or LandLearn.test_on == 1:
		LandLearn.ensure(state, content)


## 구역마다 처음 연 날의 판 모습(칸, 놓은 것, 꾸밈, 넓이)을 한 번 남김(GD-46 한 해의 변화). state.first[구역] = {rings, tiles, items, decor}.
## 안 열린 구역은 손대지 못하니 지금 판이 곧 처음 모습임. 이미 열린 구역은 새 판(fresh_game)일 때만 남기고, 옛 저장이면 비워 둠(다시는 알 수 없음).
## 규칙과 저장 틀(store.gd, sim.gd)은 이 열쇠를 모름. 웹 판과의 금본은 그대로임
func _keep_first(fresh_game: bool = false) -> void:
	if typeof(state.get("first")) != TYPE_DICTIONARY:
		state.first = {}
	for zid in state.z:
		var Z: Dictionary = state.z[zid]
		if state.first.has(zid) or (Num.truthy(Z.get("open")) and not fresh_game):
			continue
		state.first[zid] = {"rings": Z.rings, "tiles": Z.tiles.duplicate(), "items": Z.items.duplicate(true), "decor": Z.decor.duplicate()}


## 그 구역을 처음 연 날의 판 모습. 없으면(이 판이 생기기 전의 저장) 빈 것
func first_board(zone_id: String) -> Dictionary:
	var f = state.get("first")
	var b = f.get(zone_id) if f is Dictionary else null
	return b if b is Dictionary and b.get("tiles") is Dictionary and not b.tiles.is_empty() else {}


## 저장에서 이어 함(웹 판 onStart의 이어 하기)
func continue_game() -> void:
	state.started = true
	sim.reset_phase()
	Bus.land.emit(state.zone, PackedStringArray(), true)
	Bus.actors.emit()
	Bus.ui.emit()


func _process(delta: float) -> void:
	if sim == null:
		return
	sim.tick(delta)
	store.flush()
	_poll_explain()
	_poll_plan()


func _notification(what: int) -> void:
	# 창을 닫거나 폰에서 앱을 뒤로 보낼 때 곧바로 저장(웹 판 beforeunload, visibilitychange)
	if what in [NOTIFICATION_WM_CLOSE_REQUEST, NOTIFICATION_APPLICATION_PAUSED, NOTIFICATION_APPLICATION_FOCUS_OUT]:
		if store != null and Num.truthy(state.get("started")):
			store.save_now()


## AI 패널의 설명 한 줄을 청함(웹 판 GD.rules.explain). 답은 explain_ready로 옴.
## 기억해 둔 답이 있으면 곧바로 보냄. 없으면 따로 도는 일(WorkerThreadPool)에서 셈하고 explain_busy를 먼저 보냄.
## 따로 셈해도 값은 같음(같은 셈을 미리 돌려 기억에 넣고, 글은 이 자리에서 다시 만듦)
func request_explain(zone_id: String, species_id: String) -> void:
	var n := rules.counts(zone_id)
	if rules.explain_ready(zone_id, species_id, n):
		explain_ready.emit(zone_id, species_id, rules.explain(zone_id, species_id, n))
		return
	var key := zone_id + "|" + species_id
	explain_busy.emit(zone_id, species_id)
	if _explain_jobs.has(key):
		return
	var nn := n.duplicate()
	_explain_jobs[key] = WorkerThreadPool.add_task(rules.warm.bind(zone_id, species_id, nn), false, "깃들 설명")


## 따로 도는 설명 셈이 끝났는지 장면마다 봄. 끝난 것은 지금 판으로 글을 만들어 보냄
func _poll_explain() -> void:
	if _explain_jobs.is_empty():
		return
	for key in _explain_jobs.keys():
		var id: int = _explain_jobs[key]
		if not WorkerThreadPool.is_task_completed(id):
			continue
		WorkerThreadPool.wait_for_task_completion(id)
		_explain_jobs.erase(key)
		var p: PackedStringArray = key.split("|")
		request_explain(p[0], p[1])


## 점수 기여표: 처음 땅과 견주어 어느 땅이 그 종의 판단을 올리고 내렸는가(core/contrib.gd, 꼴은 core/README.md).
## 지금 판으로 셈함. request_explain의 explain_ready가 온 뒤에 부르면 기억한 답이라 곧바로 옴(따로 도는 일에서 함께 셈함).
## 기억이 없을 때 바로 부르면 이 자리에서 셈함(이 맥에서 한 종 2ms 안팎). 모름이거나 들녘 7종이 아니면 shown이 거짓인 빈 답
func contrib(zone_id: String, species_id: String) -> Dictionary:
	return rules.contrib(zone_id, species_id, rules.counts(zone_id))


## 따로 도는 설명 셈이 남아 있는가
func explain_pending() -> bool:
	return not _explain_jobs.is_empty()


# ---------- 이번 판에 보이는 것 (G15, data/release.json) ----------

## 불러온 판을 이 판의 설정에 맞춤(Sim.fit_release). 이 판에 없는 구역은 닫고, 들녘만 있던 판(TestFlight 1.0.0)의 저장에서
## 깃든 어려운 발길이 있으면 다음 구역을 엶. 이때 연 구역은 opened_on_load에 남음(화면이 "열렸어요"를 알릴 수 있게)
func _fit_release() -> void:
	if not release.on:
		return
	opened_on_load = sim.fit_release()
	if not opened_on_load.is_empty():
		store.save_now()

# 화면은 구역과 이웃의 목록을 Game.content.zones나 allsp에서 바로 읽지 않고 아래를 씀.
# 첫 판에서는 들녘 하나와 그 일곱 종만 나옴(다른 구역의 이름, 잠긴 칸, "준비 중"이 어디에도 보이지 않게)

## 이 판에 든 구역(자료가 있는 것만). 첫 판은 [들녘]
func visible_zones() -> Array:
	return content.zones.filter(func(z): return z.ready and release.has_zone(z.id))


## 이 판에 든 이웃(구역 차례, 구역 안은 어려운 발길부터). 첫 판은 들녘 일곱 종
func visible_species() -> Array:
	var out := []
	for z in visible_zones():
		for sp in z.species:
			if not sp.stub:
				out.append(sp)
	return out


## 지도 창을 두는가(첫 판은 없음)
func has_map() -> bool:
	return release.map and visible_zones().size() > 1


## 팀 열쇠(팀 기기에서만). 이 판이 teamTools를 두고(Release.team_tools) 이 기기 설정(dev/team_key)이 켜졌을 때만 참.
## teamTools가 거짓이면 설정이 켜져 있어도 꺼진 것으로 침
func team_key() -> bool:
	if release == null or not release.team_tools:
		return false
	if test_team_key >= 0:
		return test_team_key == 1
	return settings != null and bool(settings.get_value("dev/team_key"))


## 그림 찍기가 사람의 설정 파일을 건드리지 않고 팀 열쇠를 켤 때(1 켬, 0 끔, -1 설정을 따름). teamTools가 거짓이면 그래도 꺼짐
static var test_team_key := -1


## 팀 열쇠를 켜거나 끔. teamTools가 거짓이면 아무것도 하지 않고 거짓을 돌려줌. 끄면 시간 빠르기를 되돌림
func set_team_key(on: bool) -> bool:
	if release == null or not release.team_tools:
		return false
	settings.set_value("dev/team_key", on)
	if not on and sim != null:
		sim.dev_speed = 1.0
	return true


## 팀 열쇠를 쓴 판에 표시를 남김(flags.team_key). 규칙 셈은 건드리지 않음
func mark_team_key() -> void:
	var s: Dictionary = state
	if s.is_empty():
		return
	if not s.has("flags"):
		s.flags = {}
	s.flags["team_key"] = true
	if store != null:
		store.save()


## 그 구역이 완성됐는가
func is_zone_done(zone_id: String) -> bool:
	return sim.zone_is_done(zone_id)


## 이 판에 든 구역이 모두 완성됐는가(판 전체의 맺음. 이때만 Game.release.ending_title이 글을 돌려줌)
func all_zones_done() -> bool:
	return sim.all_zones_done()


## 맺는 창을 이미 보였는가. 화면이 맺는 창을 닫을 때 ending_seen()을 부름(저장에 남음)
func ending_shown(zone_id: String) -> bool:
	return Num.truthy(state.get("flags", {}).get("ending_" + zone_id))


func ending_seen(zone_id: String) -> void:
	state.flags["ending_" + zone_id] = true
	store.save_now()


# ---------- 예산 계획 (core/planner.gd) ----------

## 계획을 청함. 답은 plan_ready로 옴(같은 판, 같은 종과 예산이면 곧바로, 아니면 plan_busy 뒤에 따로 도는 일에서).
## species_ids: 부르고 싶은 종 1~3. budget: 바꿀 칸 수 1~5(기본 3). 그날 가진 돈으로 할 수 없는 바꾸기는 내지 않음.
## 학생 모델이 없는 구역(냇가, 숲, 바닷가)은 곧바로 {ok: false, reason: "no_model"}. 그때 화면은 지금의 귀띔(request_explain)을 씀
func request_plan(zone_id: String, species_ids: Array, budget: int = Planner.K_DEFAULT) -> void:
	var ids := species_ids.duplicate()
	if zone_id != "field" or ids.is_empty() or ids.size() > 3 or not ids.all(func(id): return rules.is_f(str(id))):
		plan_ready.emit(zone_id, ids, planner.empty(ids, Planner.NO_MODEL))
		return
	var n := rules.counts(zone_id)
	var spend := plan_spend(zone_id)
	if planner.ready(n, ids, budget, Planner.MAX_TRY, spend, plan_lit()):
		plan_ready.emit(zone_id, ids, planner.plan(n, ids, budget, Planner.MAX_TRY, spend, plan_lit()))
		return
	plan_busy.emit(zone_id, ids)
	var key := zone_id + "|" + ",".join(PackedStringArray(ids)) + "|" + str(budget) + "|" + Rules.n_key(n) + "|" + Num.js_json(spend)
	if _plan_jobs.has(key):
		return
	var job := WorkerThreadPool.add_task(planner.plan.bind(n, ids, budget, Planner.MAX_TRY, spend, plan_lit()), false, "깃들 계획")
	_plan_jobs[key] = {"id": job, "zone": zone_id, "ids": ids, "n": n, "budget": budget, "spend": spend}


## 길잡이가 부르는 이웃의 문헌 방향대로만 권하는가(규원 12월 26일). 끄면 문헌에 방향이 없는 땅도 권함
func plan_lit() -> bool:
	return bool(GuideSteps.cfg().get("literature", true))


## 계획이 그날 할 수 있는 바꾸기만 내도록 넘기는 값: 가진 돈, 칸마다 바꾸는 값(Sim.tile_cost), 비닐하우스를 헐면 돌아오는 돈
func plan_spend(zone_id: String) -> Dictionary:
	var cost := {}
	for land in ["paddy", "grass", "wood", "water", "marsh"]:
		cost[land] = sim.tile_cost(zone_id, land)
	# 비닐하우스 칸마다 헐면 돌아오는 돈(Sim.refund_of. 처음 놓인 칸은 0). 계획기는 작은 것부터 셈함(어느 칸을 헐지는 화면이 정하므로)
	var refunds := []
	var Z: Dictionary = state.z[zone_id]
	for k in Z.tiles:
		if Z.tiles[k] == "greenhouse":
			refunds.append(sim.refund_of(zone_id, k))
	refunds.sort()
	return {"money": float(state.money), "cost": cost, "refund": refunds}


func _poll_plan() -> void:
	if _plan_jobs.is_empty():
		return
	for key in _plan_jobs.keys():
		var j: Dictionary = _plan_jobs[key]
		if not WorkerThreadPool.is_task_completed(j.id):
			continue
		WorkerThreadPool.wait_for_task_completion(j.id)
		_plan_jobs.erase(key)
		# 셈은 기억에 있음. 판이 그사이 바뀌었으면 청한 때의 판에 대한 답이니 다시 청할지는 화면이 정함
		plan_ready.emit(j.zone, j.ids, planner.plan(j.n, j.ids, j.budget, Planner.MAX_TRY, j.spend, plan_lit()))


## 따로 도는 계획 셈이 남아 있는가
func plan_pending() -> bool:
	return not _plan_jobs.is_empty()
