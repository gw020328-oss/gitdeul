class_name WalkMode
extends Node3D
## 걷는 화면 (3인칭 중간 시점이 기본, 설정으로 1인칭. 3인칭 카메라는 walk_third.gd, 사람 모형은 walk_avatar.gd). 주인은 G4. 웹 판 walk.js 를 옮기고 손가락 두 방식을 더함(설계 5장).
## 약속(G0): Bus.mode 를 받아 자기 차례면 켜지고 아니면 꺼짐. 켜진 화면만 카메라와 입력을 가짐.
##
## 조작
##   PC: W A S D 와 화살표로 걷기, Shift 뛰기, Q E 와 왼오른 화살표로 돌기, 누르면 마우스를 붙잡아 둘러보기(Esc 로 풂),
##       붙잡지 않았으면 누른 채 끌어 둘러보기. C 앉기, F 쌍안경, V 사진기(G10 이 채울 자리), G 흔적 살피기와 탐조대에서 내기(walk_survey.gd)
##   손가락: walk_touch.gd (누른 곳으로 걷기, 또는 왼손 막대와 오른손 끌기. 기기 설정 controls/walk_mode)
## 밖에서 읽는 것(G6, G7, G10): observer(), pos, yaw, pitch, sit, binoc, cam_on, hide, on_path, obs, obs_sp, look_sp, look_mode, look_k, look_node, moving, fast
## 자리는 미터. 숫자는 WalkCfg(웹 판 config.js 의 walk x 2.7)

const MODE_ID := "walk"
## 누른 곳으로 걸을 때 가는 쪽으로 카메라를 돌리는 빠르기(라디안/초). 가는 쪽이 보는 쪽에서 AUTO_TURN_FROM 넘게 어긋났을 때만 돌림.
## 2.2 로 늘 돌렸을 때 땅을 한 번 누르면 손을 안 댔는데 카메라가 50~240도 돌아 멀미가 났음(12월 26일에 잼). 사람 뒤 8m에서 돌아 화면 전체가 휨
const AUTO_TURN := 0.6
const AUTO_TURN_FROM := 0.6  # 이만큼(34도)까지는 어긋나도 그대로 둠(라디안). 가는 쪽이 화면 안에 보이는 동안
const AUTO_TURN_WAIT := 1.2  # 손으로 둘러본 뒤 이만큼은 저절로 돌지 않음(초)
const ROUTE_STUCK := 0.6  # 이만큼 못 나아가면 걷기를 멈춤(초)
const FIRST_KEY := "controls/walk_first"  # 기기 설정 "1인칭으로 걷기"(core/settings.gd)

@onready var cam: Camera3D = $Camera

var cfg: WalkCfg
var body: WalkBody
var nav: WalkNav
var watch: WalkWatch
## 흔적 살피기와 조사함에 내기(GD-46, walk_survey.gd)
var survey: WalkSurvey
var touch: WalkTouch
var hud: WalkHud
## 도감에 적은 이웃이 화면 밖에 있는 쪽 표시(GD-64)
var compass: WalkCompass
var switch: WalkSwitch
var world  # WorldRoot
var zone_id := "field"

var yaw := 0.0
var pitch := -0.04
var eye_y := 1.35
var bob := 0.0
var still_t := 0.0
var moving := false
var fast := false
var sit := false
## 걷는 법 안내(12월 10일 회의: 막대가 있는 줄 몰랐음). 판마다 처음 걷는 화면에 들어오면 한 번(Game.state.flags.walkGuide). 처음 걸으면 꺼짐
var guide := false
var _guide_t := 0.0
var sit_k := 0.0
var binoc := false
var bin_k := 0.0
## 사진기(G10). cam_ready 가 참일 때만 V 와 단추가 사진기를 듦
var cam_on := false
var cam_ready := false
## 방 안(집, G13. Bus.room). 방 안에서는 사진기를 들지 않음
var in_room := false
## 사진기를 든 정도(0~1). 웹 판 camK. 망원 렌즈로 이만큼 들면 쌍안경처럼 멀리 바라봄(watch_binoc)
var cam_k := 0.0
var fov := WalkCfg.FOV
var hide := ""
var on_path := false
var obs := 0.0
var obs_sp := ""
## 바라보는 대상(WalkWatch.pick): 종 id, record/watch/done, watch 의 진행 0~1, 노드. 걷는 띠의 이름 카드와 머리 위 표시가 읽음
var look_sp := ""
var look_mode := ""
var look_k := 0.0
var look_node: Node = null
## 화면 오가기의 카메라 옮김이 끝났는가(walk_switch.gd 가 정함)
var settled := true
## 개발용 단추가 켜져 있는가(set_dev_ui)
var dev_ui := false
## 3인칭 시점(walk_third.gd). "" 이면 1인칭. "mid"(기본), "near", "high" 는 WalkThird.VIEWS 의 후보.
## 기기 설정 controls/walk_first 가 참이면 1인칭(set_first_person). 디버그 판은 `-- --walk-3rd=near|mid|high|off` 로 열어 고를 수 있음
var third := ""
var third_rig := WalkThird.new()
## 숨는 자리 안에서 보기(GD-46, walk_hide.gd): 눈높이로 옮기기, 이웃의 이름, 기다리면 다가옴
var hide_view := WalkHide.new()
## 이번 장면에 걸은 쪽(땅 위 x, z. 걷지 않았으면 앞 값). 3인칭 모형이 몸을 돌릴 때 읽음
var move_dir := Vector2.ZERO

## 누른 곳으로 걷기
var route := PackedVector2Array()
var route_run := false
var route_goal := Vector2.ZERO
var _route_stuck := 0.0
var _look_t := 99.0  # 손으로 둘러본 뒤 지난 시간
var _told := {}
var _on := false
## 처음 자리로 선 구역(구역이 바뀌면 다시 처음 자리로. 웹 판 main.js 의 zone 알림에서 WK.toSpawn)
var _spawned_zone := ""


func _ready() -> void:
	add_to_group("walk_mode")
	cfg = WalkCfg.current()
	cam.fov = WalkCfg.FOV
	cam.near = 0.05
	cam.far = 400.0
	touch = WalkTouch.new()
	touch.name = "Touch"
	touch.walk = self
	add_child(touch)
	touch.set_mode(Game.settings.walk_mode())
	hud = WalkHud.new()
	hud.name = "Hud"
	hud.walk = self
	add_child(hud)
	compass = WalkCompass.new()
	compass.name = "Compass"
	compass.walk = self
	add_child(compass)
	switch = WalkSwitch.new()
	switch.name = "Switch"
	switch.walk = self
	add_child(switch)
	Bus.mode.connect(_apply)
	Bus.settings_changed.connect(_on_settings)
	Bus.built.connect(_on_built)
	Bus.land.connect(func(_z, _k, _a): _nav_dirty())
	Bus.morning.connect(_on_morning)
	Bus.zone.connect(_on_zone)
	Bus.room.connect(_on_room)
	Bus.phase.connect(func(ph: String): if ph == "dusk" and sit: set_sit(false))
	Bus.ui.connect(_on_ui)
	_bind_world()
	set_dev_ui(dev_ui_wanted())
	set_third(third_wanted())
	_apply(Game.mode)


## 개발용 단추(앉기, 쌍안경, 키 안내, 걷는 방식, 대역 이웃, 왼쪽 위 화면 바꾸기)를 켤 것인가.
## 처음에는 끔(G7 의 화면이 같은 일을 함). 디버그 판을 `-- --walk-dev-ui` 로 열면 켬
static func dev_ui_wanted() -> bool:
	return OS.is_debug_build() and "--walk-dev-ui" in OS.get_cmdline_user_args()


## 걸을 때의 시점: 기기 설정이 1인칭(controls/walk_first)이면 "", 아니면 기본 3인칭(WalkThird.DEFAULT).
## 디버그 판을 `-- --walk-3rd=near|mid|high` 로 열면 그 후보, `-- --walk-3rd=off` 면 1인칭(설정보다 앞섬)
static func third_wanted() -> String:
	if OS.is_debug_build():
		for a in OS.get_cmdline_user_args():
			if a.begins_with("--walk-3rd="):
				var id := a.trim_prefix("--walk-3rd=")
				return id if WalkThird.has_view(id) else ""
	return "" if first_person() else WalkThird.DEFAULT


## 기기 설정의 "1인칭으로 걷기"(controls/walk_first)
static func first_person() -> bool:
	return Game.settings != null and bool(Game.settings.get_value(FIRST_KEY))


## "1인칭으로 걷기"를 켜고 끔. 기기 설정에 쓰고(Bus.settings_changed) 곧바로 따름. 화면의 단추(G7)가 부름
func set_first_person(on: bool) -> void:
	if Game.settings != null:
		Game.settings.set_value(FIRST_KEY, on)  # _on_settings 가 받아 set_third
	else:
		set_third("" if on else WalkThird.DEFAULT)


## 3인칭 후보로 바꿈. "" 이면 1인칭
func set_third(id: String) -> void:
	if third != "" and not WalkThird.has_view(id) and not binoc and not cam_on:
		pitch = minf(pitch, WalkThird.PITCH_HI)  # 3인칭에서 하늘을 보던 값이 1인칭의 각으로 그대로 넘어가지 않게
	third = id if WalkThird.has_view(id) else ""
	third_rig.set_view(third, self)
	if third == "":
		cam.fov = fov


## 개발용 단추를 켜고 끔(스위치 하나로 둘 다: 걷는 화면의 단추들과 왼쪽 위 화면 바꾸기 단추)
func set_dev_ui(on: bool) -> void:
	dev_ui = on
	if hud:
		hud.set_dev_ui(on)
	if switch and switch.button:
		switch.button.visible = on


func _bind_world() -> void:
	world = get_node_or_null("/root/Main/World")
	if world == null:
		for n in get_tree().get_nodes_in_group("world_root"):
			world = n
	if world == null:
		var p := get_parent()
		while p != null and world == null:
			world = p.get_node_or_null("World")
			p = p.get_parent()
	if world != null:
		zone_id = String(world.zone_id)
		body = WalkBody.new(world, cfg)
		body.leaves = WalkLeaves.new(world)
		body.walls = WalkWalls.new(world)
		nav = WalkNav.new(body)
		watch = WalkWatch.new(cfg)
		survey = WalkSurvey.new(self)


func _apply(mode_id: String) -> void:
	var on := mode_id == MODE_ID
	visible = on
	process_mode = Node.PROCESS_MODE_INHERIT if on else Node.PROCESS_MODE_DISABLED
	cam.current = on
	if on and not _on:
		_place()
		_nav_dirty()
		touch.reset()
		third_rig.reset()
		hide_view.reset()
		_apply_look()
	elif not on and _on:
		release_mouse()
		set_sit(false)
		set_binoc(false)
		set_cam(false)
		stop_route()
		touch.reset()
		hide_view.reset()
		if watch and (watch.obs > 0.0 or watch.obs_sp != "" or watch.look_sp != ""):
			watch.reset()
			_sync_obs()
	_on = on
	third_rig.set_ears(on and third != "")
	hud.set_on(on)
	compass.set_on(on)


func _on_settings(key: String, _v: Variant) -> void:
	if key == "controls/walk_mode":
		touch.set_mode(Game.settings.walk_mode())
		stop_route()
	elif key == FIRST_KEY:
		set_third(third_wanted())


## 새 판, 이어 하기(Bus.ui): 판에 둔 꾸미기를 다시 입힘
func _on_ui() -> void:
	_apply_look()


# ---------------------------------------------------------------- 주인공 꾸미기

## 꾸미기를 판에 저장하고 곧바로 모형에 입힘. 값의 꼴은 {"hat": "#DBCCA8", "coat": "#6B8566", "bag": "#8C5C3D"}(Store.LOOK_FIRST).
## 빈 값과 빠진 열쇠는 첫 값. 꾸미기 창(ui/dialogs/look/look.gd, UiLook)의 신호 picked(look) 를 여기에 이음(README "주인공 꾸미기")
func set_look(look: Dictionary) -> void:
	if Game.store != null and not Game.state.is_empty():
		Game.store.set_avatar_look(look)
	if third_rig.avatar != null:
		third_rig.avatar.set_look(look)


## 지금 판의 꾸미기(늘 세 조각이 다 있는 같은 꼴). 꾸미기 창을 열 때 UiLook.open_with 에 줌
func get_look() -> Dictionary:
	return Game.store.avatar_look() if Game.store != null else Store.fill_look(null)


## 고른 것을 지우고 첫 값으로(판에서 열쇠를 뺌)
func reset_look() -> void:
	if Game.state.has(Store.LOOK_KEY):
		Game.state.erase(Store.LOOK_KEY)
		Game.store.save()
	_apply_look()


func _apply_look() -> void:
	if third_rig.avatar != null:
		third_rig.avatar.set_look(get_look())


func _on_built(zid: String) -> void:
	if world == null:
		_bind_world()
	zone_id = zid
	_nav_dirty()
	if _on:
		_place()


## 방에 들어가면 사진기를 내리고, 방 안에서는 V 와 단추로 들지 않음(set_cam)
func _on_room(on: bool) -> void:
	in_room = on
	if on:
		set_cam(false)


func _on_morning() -> void:
	if survey:
		survey.reset()
	if watch:
		watch.reset()
		_sync_obs()
	set_sit(false)
	set_binoc(false)
	set_cam(false)


func _on_zone(zid: String) -> void:
	zone_id = zid
	if survey:
		survey.reset()
	if watch:
		watch.reset()
		_sync_obs()
	set_binoc(false)
	set_cam(false)


func _nav_dirty() -> void:
	if body and body.leaves:
		body.leaves.dirty = true  # 다음에 물을 때 다시 읽음(땅이 칸을 다 고친 뒤)
	if body and body.walls:
		body.walls.dirty = true
	if nav:
		nav.reset()


# ---------------------------------------------------------------- 서는 자리

## 걷는 화면에 들어올 때와 땅을 다시 지은 뒤: 이 구역에 처음이면 처음 자리로, 아니면 지금 자리를 지킴(웹 판 ensure)
func _place() -> void:
	if body == null:
		return
	body.sync_water()  # 구역마다 물 높이가 다름(앞 구역의 물 높이로 판정하지 않게)
	if zone_id != _spawned_zone:
		to_spawn()
	else:
		ensure()


## 처음 서는 자리로 (웹 판 toSpawn). 구역의 처음 칸(cfg.spawn)에 가장 가까운 마른 칸을 고른 뒤,
## 그 둘레 4.5m 안에서 눈앞이 트인 자리와 보는 쪽을 고름(WalkView. 판 가운데를 보는 쪽에서 ±60도 안)
func to_spawn() -> void:
	if body == null:
		return
	body.sync_water()
	var tiles: Dictionary = {}
	var want := "0,0"
	if Game.content != null:
		var z: Dictionary = Game.content.zone(zone_id)
		want = String(z.get("cfg", {}).get("spawn", "0,0"))
	var zs = Game.state.get("z", {}) if Game.state is Dictionary else {}
	if zs is Dictionary and zs.has(zone_id):
		tiles = zs[zone_id].get("tiles", {})
	if tiles.is_empty() and world.terrain != null:
		tiles = world.terrain.tiles
	var base := body.spawn_spot(tiles.keys(), want)
	var pick: Array = WalkView.best_start(body, base)
	body.pos = pick[0]
	yaw = float(pick[1])
	_spawned_zone = zone_id
	pitch = -0.04
	eye_y = body.ground(body.pos.x, body.pos.y) + cfg.eye
	stop_route()
	third_rig.held = pitch
	third_rig.turn = 0.0
	third_rig.reset()
	hide_view.reset()


## 지금 자리에 설 수 없으면 처음 자리로 (웹 판 ensure)
func ensure() -> void:
	if body == null:
		return
	if not body.ensure():
		to_spawn()


var pos: Vector2:
	get:
		return body.pos if body != null else Vector2.ZERO
	set(v):
		if body != null:
			body.pos = v


# ---------------------------------------------------------------- 걸을 수 있는 때

## 지금 걷는 조작을 받는가: 걷는 화면이고, 카메라 옮김이 끝났고, 창이 열려 있지 않고, 방 안이 아님
func active() -> bool:
	if not _on or not settled or body == null:
		return false
	for n in get_tree().get_nodes_in_group("ui_modal"):
		if n is CanvasItem and (n as CanvasItem).is_visible_in_tree():
			return false
	var room := get_node_or_null("/root/Main/Room")
	if room is Node3D and (room as Node3D).visible:
		return false
	return true


# ---------------------------------------------------------------- 시점

## 둘러보기. rel 은 라디안(가로, 세로). 쌍안경이나 사진기로 당겨 볼 때는 천천히 돎
func look(rel: Vector2, by_hand: bool = false) -> void:
	if not active():
		return
	var k := maxf(0.27, minf(fov, lerpf(WalkCfg.FOV, WalkHide.FOV, hide_view.ease_k())) / WalkCfg.FOV) * _look_mul()
	yaw -= rel.x * k
	if by_hand:
		_look_t = 0.0
	if not binoc and not cam_on and hide_view.look(-rel.y * k):
		return
	var lim := pitch_range()
	pitch = clampf(pitch - rel.y * k, minf(lim.x, pitch), maxf(lim.y, pitch))


## 위아래로 볼 수 있는 범위(walk.pitch). 3인칭은 아래로 조금, 위로는 지평선 위까지(WalkThird.view_down). 쌍안경, 사진기를 들면 1인칭의 범위
func pitch_range() -> Vector2:
	if third != "" and not binoc and not cam_on:
		return Vector2(WalkThird.PITCH_LO, WalkThird.pitch_hi(WalkThird.VIEWS[third]))
	return Vector2(-WalkCfg.PITCH_MAX, WalkCfg.PITCH_MAX)


func _look_mul() -> float:
	var s = Game.state.get("settings", {}) if Game.state is Dictionary else {}
	var v = s.get("look", 1) if s is Dictionary else 1
	return float(v) if v != null and float(v) > 0.0 else 1.0


func release_mouse() -> void:
	if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		Bus.look.emit()


func _unhandled_input(event: InputEvent) -> void:
	if not _on:
		return
	if event is InputEventMouse:
		if event.device == InputEvent.DEVICE_ID_EMULATION or Input.emulate_touch_from_mouse:
			return  # 손가락이 낸 흉내 마우스, 또는 손가락 흉내 스위치가 켜진 동안
		_mouse(event)
		return
	if event.is_action_pressed("back") and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		release_mouse()
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("sit"):
		set_sit(not sit)
	elif event.is_action_pressed("binoculars"):
		set_binoc(not binoc)
	elif event.is_action_pressed("camera"):
		set_cam(not cam_on)
	elif event.is_action_pressed("survey") and survey != null and active():
		survey.key()


func _mouse(event: InputEventMouse) -> void:
	if event is InputEventMouseButton:
		var b := event as InputEventMouseButton
		if b.pressed and b.button_index == MOUSE_BUTTON_LEFT and active() and not cam_on and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
			Bus.look.emit()
	elif event is InputEventMouseMotion:
		var m := event as InputEventMouseMotion
		var held := m.button_mask & (MOUSE_BUTTON_MASK_LEFT | MOUSE_BUTTON_MASK_RIGHT | MOUSE_BUTTON_MASK_MIDDLE)
		if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED or held:
			look(m.screen_relative * WalkCfg.MOUSE_LOOK)


# ---------------------------------------------------------------- 앉기, 쌍안경, 사진기

func set_sit(on: bool) -> void:
	if sit == on:
		return
	if on:
		set_binoc(false)
		set_cam(false)
		stop_route()
	sit = on
	if Game.sim != null:
		Game.sim.speed = cfg.sit_speed if on else 1.0
	Bus.sit.emit(on)
	if on:
		_tip_once("sit", "숨죽이고 기다려요", "시간이 빨리 가고, 이웃이 더 가까이 와야 알아채요. 탐조대만큼 숨지는 못해요.")


func set_binoc(on: bool) -> void:
	if binoc == on:
		return
	if on:
		set_sit(false)
		set_cam(false)
	binoc = on
	_lens_view(on)
	Bus.binoc.emit(on)


## 쌍안경이나 사진기를 들고 내릴 때 눈길을 이음(3인칭만. 1인칭은 보던 각 그대로)
func _lens_view(on: bool) -> void:
	if third == "" or body == null:
		return
	if on:
		third_rig.raise(self)
	else:
		third_rig.lower(self)


## 사진기를 들 자리(G10). cam_ready 가 거짓이거나 방 안이면 들지 않음
func set_cam(on: bool) -> void:
	if on and (not cam_ready or in_room):
		return
	if cam_on == on:
		return
	if on:
		set_sit(false)
		set_binoc(false)
	cam_on = on
	_lens_view(on)
	Bus.cam.emit(on)


# ---------------------------------------------------------------- 누른 곳으로 걷기

## 화면의 한 점에서 땅(물이면 물낯)에 닿는 자리. 하늘이면 Vector2(INF, INF)
func ground_hit(screen: Vector2) -> Vector2:
	var o := cam.project_ray_origin(screen)
	var d := cam.project_ray_normal(screen)
	var t := 0.0
	var step := 0.25
	var prev := 0.0
	while t < 160.0:
		var p := o + d * t
		if p.y <= body.ground(p.x, p.z):
			var lo := prev
			var hi := t
			for _i in 12:
				var mid := (lo + hi) * 0.5
				var q := o + d * mid
				if q.y <= body.ground(q.x, q.z):
					hi = mid
				else:
					lo = mid
			var h := o + d * hi
			return Vector2(h.x, h.z)
		prev = t
		t += step
		step = minf(step * 1.04, 1.5)
	return Vector2(INF, INF)


## 손가락으로 땅을 누름. run 이면 뜀(두 번 누름). 사진기를 든 동안은 걷지 않음(셔터와 렌즈 칩을 누르다 몸이 걸어가지 않게)
func tap_at(screen: Vector2, run: bool) -> void:
	if not active() or cam_on:
		return
	if survey.tap(screen):
		return
	var hit := ground_hit(screen)
	if hit.x == INF:
		return
	if watch.pick_at(hit, pos, zone_id, cfg.pick * 2.5):
		return
	walk_to(hit, run)


## 막대 방식에서 오른쪽을 짧게 누름: 그 자리의 흔적이나 폐비닐만 주움
func pick_tap(screen: Vector2) -> void:
	if not active() or cam_on or survey.tap(screen):
		return
	var hit := ground_hit(screen)
	if hit.x != INF:
		watch.pick_at(hit, pos, zone_id, cfg.pick * 2.5)


## 땅의 한 자리(미터)까지 걸어감. 설 수 없는 자리면 가장 가까운 설 수 있는 자리까지. 갈 수 있으면 참
func walk_to(target: Vector2, run: bool = false) -> bool:
	var goal := body.nearest_ok(target)
	if goal.x == INF:
		return false
	if sit:
		set_sit(false)
	route_goal = goal
	route_run = run and not binoc and not cam_on
	_route_stuck = 0.0
	if nav.ready:
		route = nav.route(pos, goal)
	else:
		route = PackedVector2Array()
	if route.is_empty():
		route = PackedVector2Array([goal])  # 길을 못 찾았거나 격자를 짓는 중이면 곧장 가 보고 막히면 멈춤
	hud.show_goal(goal, route_run)
	return true


func stop_route() -> void:
	route = PackedVector2Array()
	route_run = false
	if hud:
		hud.hide_goal()


func routing() -> bool:
	return not route.is_empty()


# ---------------------------------------------------------------- 한 장면

func _process(dt: float) -> void:
	if nav and not nav.ready:
		nav.build_some()
	step(dt)


## 한 장면을 돌림(시험은 이것을 직접 부름)
func step(dt: float) -> void:
	if body == null:
		return
	var act := active()
	var mv := false
	_look_t += dt
	body.blockers = _blockers()
	body.sync_water()
	if nav != null and nav.stale():
		nav.reset()
	if act:
		if Input.is_action_pressed("turn_left"):
			yaw += dt * WalkCfg.TURN
		if Input.is_action_pressed("turn_right"):
			yaw -= dt * WalkCfg.TURN
		var f := Input.get_action_strength("move_forward") - Input.get_action_strength("move_back")
		var sd := Input.get_action_strength("move_right") - Input.get_action_strength("move_left")
		var run := Input.is_action_pressed("run")
		var mag := 1.0
		if is_zero_approx(f) and is_zero_approx(sd) and touch.stick_on and touch.stick != Vector2.ZERO:
			f = -touch.stick.y
			sd = touch.stick.x
			run = touch.stick_run
			mag = clampf(touch.stick.length(), 0.35, 1.0)
		var dir := Vector2.ZERO
		if not is_zero_approx(f) or not is_zero_approx(sd):
			stop_route()
			dir = Vector2(-sin(yaw) * f + cos(yaw) * sd, -cos(yaw) * f - sin(yaw) * sd)
		elif routing():
			run = route_run
			dir = _route_dir(dt)
		fast = run and not binoc and not cam_on
		if dir != Vector2.ZERO:
			if sit:
				set_sit(false)
			var sp := (cfg.run if fast else cfg.speed) * dt * body.pace(pos.x, pos.y) * mag
			if binoc:
				sp *= cfg.binoc_speed
			if routing():
				var left := pos.distance_to(route_goal)
				sp = minf(sp, left) * (clampf(left / 0.8, 0.4, 1.0) if route.size() == 1 else 1.0)
				sp = maxf(sp, minf(left, 0.02))
			var before := pos
			if body.move(dir, sp):
				mv = true
				move_dir = dir
				bob += dt * (11.0 if fast else 7.0)
			if routing():
				_route_after(before, dt, dir)
			elif mv and third != "" and _look_t > AUTO_TURN_WAIT and not binoc and not cam_on:
				yaw += WalkThird.recenter(yaw, dir, dt)  # 3인칭: 걸으면 카메라가 천천히 사람 뒤로(누른 곳으로 걷기는 _route_dir 이 돌림)
	else:
		fast = false
	moving = mv
	if third != "":
		var lim := pitch_range()
		pitch += (clampf(pitch, lim.x, lim.y) - pitch) * minf(1.0, dt * 6.0)
		if mv and _look_t > AUTO_TURN_WAIT and not binoc and not cam_on:
			pitch = WalkThird.level(pitch, dt)  # 올려다보다 걸으면 앞의 땅과 사람이 보이는 데까지 천천히
		yaw += third_rig.turn_step(dt)
	still_t = 0.0 if mv else still_t + dt
	_guide_step(dt, act, mv)
	bin_k += ((1.0 if binoc and act else 0.0) - bin_k) * minf(1.0, dt * 7.0)
	cam_k += ((1.0 if cam_on and act else 0.0) - cam_k) * minf(1.0, dt * 7.0)
	fov = WalkCfg.FOV + (cfg.binoc_fov - WalkCfg.FOV) * bin_k
	if third == "":
		cam.fov = fov
	_walk_state(act)
	hide_view.step(self, dt, act)
	sit_k += ((1.0 if sit or (survey != null and survey.surveying()) else 0.0) - sit_k) * minf(1.0, dt * 4.0)
	var target := stand_y() + cfg.eye - sit_k * cfg.sit_drop + sin(bob) * cfg.bob
	eye_y += (target - eye_y) * minf(1.0, dt * 8.0)
	var eye_p := pitch if third == "" or binoc or cam_on else third_rig.eye_pitch
	var eye := Transform3D(Basis.from_euler(Vector3(eye_p, yaw, 0.0)), Vector3(pos.x, eye_y, pos.y))
	if third == "":
		cam.transform = eye
	else:
		third_rig.apply(self, eye, dt, act)
	_interact(dt, act)


func _route_dir(dt: float) -> Vector2:
	while route.size() > 1 and pos.distance_to(route[0]) < 0.35:
		route.remove_at(0)
	var to := route[0] - pos
	if to.length() < 0.05 and route.size() == 1:
		stop_route()
		return Vector2.ZERO
	var dir := to.normalized()
	# 가는 쪽으로 몸을 천천히 돌림(손으로 둘러본 지 얼마 안 됐으면 두지 않음)
	if _look_t > AUTO_TURN_WAIT and not binoc and not cam_on and to.length() > 0.6:
		var want := atan2(-dir.x, -dir.y)
		var da := angle_difference(yaw, want)
		if absf(da) > AUTO_TURN_FROM:
			yaw += clampf(da - signf(da) * AUTO_TURN_FROM, -AUTO_TURN * dt, AUTO_TURN * dt)
	return dir


func _route_after(before: Vector2, dt: float, _dir: Vector2) -> void:
	if not routing():
		return
	if pos.distance_to(route_goal) < 0.05:
		stop_route()
		return
	if pos.distance_to(before) < cfg.speed * dt * 0.15:
		_route_stuck += dt
		if _route_stuck > ROUTE_STUCK:
			stop_route()  # 막혔음. 가까운 데서 멈춤
	else:
		_route_stuck = 0.0


## 숨는 자리(world.hide_at 이 돌려주는 이름)마다 처음 들어올 때의 안내(폰에서는 첫 줄만 보임). 없는 이름은 hide 의 글
const HIDE_TIPS := {
	"hide": ["탐조대 안에서는 도감에 빨리 적혀요", "이웃의 이름이 보이고, 이웃은 나를 알아채지 못해요."],
	"pavilion": ["정자에서는 도감에 빨리 적혀요", "이웃의 이름이 보이고, 이웃은 나를 알아채지 못해요."],
	"water_cam": ["물속 카메라 앞에서는 도감에 빨리 적혀요", "물고기가 놀라지 않아요. 가만히 서서 창을 봐요."],
	"mud_cam": ["갯벌 카메라 앞에서는 도감에 빨리 적혀요", "게가 놀라지 않아요. 가만히 서서 창을 봐요."],
	"tree_hide": ["나무 위 관찰대에서는 도감에 빨리 적혀요", "이웃의 이름이 보이고, 이웃은 나를 알아채지 못해요."],
}


## 길 위인가, 탐조대 안인가. 바뀌면 Bus.walk_state 와 처음 한 번 안내
func _walk_state(act: bool) -> void:
	var h: String = world.hide_at(pos.x, pos.y) if act else ""
	var p: bool = act and h == "" and world.on_path(pos.x, pos.y)
	if h != hide or p != on_path:
		hide = h
		on_path = p
		Bus.walk_state.emit()
		if h != "":
			var tip: Array = HIDE_TIPS.get(h, HIDE_TIPS.hide)
			_tip_once(h if HIDE_TIPS.has(h) else "hide", tip[0], tip[1])
		elif p:
			_tip_once("path", "길 위를 걷고 있어요", "늘 다니는 길 위에서는 이웃이 덜 놀라요.")


## 걷는 법 안내: 처음 한 번 알림을 띄우고, 걷거나 GUIDE_TIME 초가 지나면 막대 자리 강조(WalkHud)를 끔
const GUIDE_TIME := 15.0


func _guide_step(dt: float, act: bool, mv: bool) -> void:
	if guide:
		_guide_t += dt
		if mv or _guide_t > GUIDE_TIME or not act:
			guide = false
		return
	if not act or Game.state.is_empty():
		return
	var flags = Game.state.get("flags")
	if not (flags is Dictionary) or Num.truthy(flags.get("walkGuide")):
		return
	flags.walkGuide = true
	guide = true
	_guide_t = 0.0
	Bus.toast.emit("걷는 법", guide_text(), 0)


## 지금 조작 방식의 걷는 법 한 줄
func guide_text() -> String:
	if Game.input_kind != Game.INPUT_TOUCH:
		return "W A S D 로 걷고, Shift 를 누르면 뛰어요. 마우스로 둘러봐요."
	if touch.mode == Settings.WALK_STICKS:
		return "왼쪽 아래 동그라미를 손가락으로 누른 채 밀면 걸어요. 끝까지 밀면 뛰어요. 오른쪽을 끌면 둘러봐요."
	return "가고 싶은 땅을 누르면 걸어가요. 두 번 누르면 뛰어요. 끌면 둘러봐요."


func _tip_once(id: String, msg: String, sub: String) -> void:
	if _told.has(id):
		return
	_told[id] = true
	Bus.toast.emit(msg, sub, 0)


func _interact(dt: float, act: bool) -> void:
	if watch == null:
		return
	survey.step(dt, act)
	if not act:
		if watch.obs > 0.0 or watch.obs_sp != "" or watch.look_sp != "":
			watch.reset()
			_sync_obs()
		return
	watch.pick_near(pos, zone_id)
	# 화면 가운데가 보는 쪽인 때(1인칭, 쌍안경과 사진기를 든 3인칭)는 위아래도 봄: 하늘을 보는데 그쪽 땅의 이웃이 잡히지 않게
	var look := {}
	if third == "" or third_rig.fp_k() > 0.5:
		# 쌍안경을 내리고 3인칭으로 돌아가는 동안의 눈길은 third_rig.eye_pitch(step 의 eye_p 와 같은 식)
		look = {"pitch": pitch if third == "" or binoc or cam_on else third_rig.eye_pitch, "eye_y": eye_y, "half": deg_to_rad(fov * 0.5)}
	elif hide_view.ease_k() > 0.5:
		look = {"pitch": hide_view.pitch, "eye_y": hide_view.xf.origin.y, "half": deg_to_rad(WalkHide.FOV * 0.5)}
	# 눈길은 선 눈높이에서 봄: 탐조대 안에 앉으면 눈(0.76m)이 창턱(0.95m)보다 낮아져, 앉은 눈으로 재면 창밖이 모두 가려짐
	var sight := {"body": body, "x": pos.x, "z": pos.y, "eye_y": stand_y() + cfg.eye}
	if watch.step(dt, actor_list(), pos, yaw, still_t, watch_binoc(), hide != "", zone_id, look, sight):
		_sync_obs()


## 바라보기가 쓰는 쌍안경 정도: 쌍안경, 또는 망원 렌즈(배율 2 이상)로 든 사진기(웹 판 walk.js: binK > .8 || camK > .8 && zoom >= 2)
func watch_binoc() -> float:
	if cam_k > 0.8 and PhotoLens.is_tele():
		return 1.0
	return bin_k


## 발 딛는 높이: 땅(물이면 물낯), 정자 마루 위면 마루 윗면
func stand_y() -> float:
	var g := body.ground(pos.x, pos.y)
	if body.walls != null:
		g = maxf(g, body.walls.floor_y(pos.x, pos.y))
	return g


func _sync_obs() -> void:
	obs = watch.obs
	obs_sp = watch.obs_sp
	look_sp = watch.look_sp
	look_mode = watch.look_mode
	look_k = watch.look_k
	look_node = watch.look_node
	Bus.obs.emit()


## 와 있는 이웃(그룹 "actors")의 정보
func actor_list() -> Array:
	var out := []
	for a in get_tree().get_nodes_in_group(WalkWatch.ACTOR_GROUP):
		out.append(WalkWatch.info(a))
	return out


func _blockers() -> Array[Vector2]:
	var out: Array[Vector2] = []
	if not is_inside_tree():
		return out
	for a: Dictionary in actor_list():
		if a.gone or a.move in ["hover", "swim", "plant"] or a.state in ["fly", "land"]:
			continue
		out.append(Vector2(a.x, a.z))
	return out


## 이웃의 움직임(G6)이 읽는 사람의 상태. 웹 판 WK.update 가 돌려주던 것(자리는 미터)
##   on 걷는 화면인가, still 가만히 선 시간, fast 뛰는 중, hide 탐조대 안(알아채지 않음), k 알아채는 거리의 배율(길 위 0.6)
func observer() -> Dictionary:
	var act := active()
	return {"x": pos.x, "z": pos.y, "on": act, "still": still_t, "fast": fast and moving, "hide": hide != "", "k": wary_k()}


## 알아채는 거리와 달아나는 거리에 곱하는 값: 길 위(path_wary 0.6) x 숨죽이고 기다리기(앉기, sit_wary 0.7). 탐조대는 hide 로 따로(아예 알아채지 않음)
func wary_k() -> float:
	return (cfg.path_wary if on_path else 1.0) * (cfg.sit_wary if sit else 1.0)
