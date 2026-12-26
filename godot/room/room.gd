class_name RoomRoot
extends Node3D
## 집 안(G13). 웹 판 room.js 를 고도로 옮김. main.tscn 의 Room 이 이 스크립트를 쥠(숨긴 채 놓여 있음).
##
## 걷는 화면에서 집(농막) 문 앞에 서서 집 쪽을 보면 "집에 들어가기" 단추(PC는 R)가 뜨고, 누르면 어두워졌다가 방이 보임.
## 들어가면 World 와 Actors 를 숨기고 이 방을 켬. 바깥의 시간과 이웃은 규칙에서 그대로 흐름(이웃은 나를 보지 못함).
## 방에서 하는 일 셋(규칙은 RoomRules, 웹 판 그대로):
##   흔들의자(또는 난로)를 누름 -> 관찰 일지(room_journal_sheet.gd). 하루 한 번 쓰고 나면 다음 때까지 12배로 쉼. 건너뛰지 않음. 다시 누르거나 일어나기, Esc 로 일어남
##   침대를 누름 -> 해 질 녘부터 결산 창이 뜨고, 잠들면 침대 머리와 사진 벽 쪽으로 다가가며 등불이 꺼지는 장면(3.2초), 집 안에서 깸
##   사진 벽을 누름 -> 오늘 찍은 사진 가운데 한 장을 무명실에 걺(하루 한 장, 두 줄 열 장)
## 나가기: 나가기 단추, R, Esc. M 은 나와서 가꾸는 화면으로. 구역이나 화면이 바뀌면 바로 나옴.
##
## 밖에서 쓰는 것
##   Room.on, Room.near, Room.resting, Room.view
##   Room.enter() / Room.leave(then_tend)      어두워졌다 밝아지며(막) 들어가고 나옴. 시험은 enter_now()/exit_now()
##   Room.rest() / Room.stop_rest() / Room.hang(photo, slot) / Room.open_wall()
##   Room.sleep_scene(next: Callable) -> bool  잠드는 장면. 화면 틀(ui.gd)의 sleep_to_morning 이 방 안이면 이것을 먼저 부름(총괄에 알림)
## 알림: 보내는 것 Bus.room(on), Bus.rest(on), Bus.toast. 받는 것 Bus.phase, Bus.mode, Bus.zone, Bus.morning.

const TAG_ANCHORS := {"wall": Vector3(1.04, 1.92, -1.3), "rest": Vector3(-0.3, 1.12, -0.36), "bed": Vector3(1.08, 0.86, 0.12)}
const WALL_BACK_SEC := 3.8
const WAKE_BACK_SEC := 2.6

signal entered
## 사진을 벽에 걺(해 보기가 받음, ui/tutorial/lessons.gd)
signal hung
signal left

var on := false
var near := false
var resting := ""
var view := "main"
var busy := false
var wake_in := false
var fade_sec := 0.32
## 시험과 그림 찍기: 0 이상이면 하루의 때를 이 값(0~1)으로 고정함. 음수면 바깥의 때를 따름
var time_override := -1.0

var cam: Camera3D
var hud: RoomHud
var light: RoomLight
var refs: Dictionary = {}
var chair: Node3D
var cards: Node3D
var gestures: Gestures
var wall_sheet: RoomWallSheet
var journal_sheet: RoomJournalSheet
var built := false

var _t := 0.0
var _dim := 0.0
var _dim_at := -1.0
var _cur_pos := Vector3.ZERO
var _cur_at := Vector3.ZERO
var _cur_fov := 50.0
var _cur_set := false
var _mouse := Vector2.ZERO
var _mouse_s := Vector2.ZERO
var _hidden: Array = []
var _prev_cam: Camera3D
var _prev_mode := ""
var _told := {}
var _card_mesh: ArrayMesh
var _card_mat: StandardMaterial3D
var _wall_back_id := 0


func _ready() -> void:
	add_to_group("room_root")
	hud = RoomHud.new()
	hud.name = "Hud"
	add_child(hud)
	hud.door_pressed.connect(enter)
	hud.leave_pressed.connect(func(): leave(false))
	hud.stand_pressed.connect(stop_rest)
	hud.tag_pressed.connect(act)
	gestures = Gestures.new()
	gestures.name = "Gestures"
	add_child(gestures)
	gestures.tap.connect(_on_tap)
	# 방이 꺼져 있을 때는 손가락 사건을 읽지도 삼키지도 않음(가꾸는 화면과 걷는 화면의 손가락을 가로채지 않게)
	gestures.enabled = false
	Bus.phase.connect(_on_phase)
	Bus.mode.connect(func(_m): exit_now(false))
	Bus.zone.connect(func(_z): exit_now(false))
	Bus.morning.connect(_on_morning)
	visible = false


# ---------------------------------------------------------------- 짓기

## 방을 짓고 빛과 카메라를 놓음. 처음 들어갈 때 한 번(시험은 바로 부름)
func build_now() -> void:
	if built:
		return
	built = true
	var rb := RoomBuild.new()
	refs = rb.build(self)
	chair = refs.chair
	cam = Camera3D.new()
	cam.name = "RoomCamera"
	cam.near = 0.05
	cam.far = 300.0
	cam.fov = 50.0
	add_child(cam)
	var tier := Game.quality_tier() if Game != null else Quality.PC_MID
	light = RoomLight.new()
	light.setup(self, refs, bool(Quality.values(tier).shadows))
	cam.environment = light.env
	cards = Node3D.new()
	cards.name = "Cards"
	add_child(cards)
	var k := RoomKit.new()
	k.box(Vector3(0.158, 0.12, 0.004), RoomBuild.PAPER, Transform3D.IDENTITY, 0.002, 0.0, 1)
	_card_mesh = k.build()
	_card_mat = RoomKit.mat()
	hud.set_tag_anchors(cam, TAG_ANCHORS)
	refresh_wall()
	_apply_light()


# ---------------------------------------------------------------- 문

## 걷는 화면에서 문 앞에 서서 집 쪽을 보고 있는가(웹 판 nearDoor)
func near_door() -> bool:
	if on or busy or Game.mode != Game.MODE_WALK:
		return false
	var s: Dictionary = Game.state
	if not Num.truthy(s.get("started")) or s.get("today") == null:
		return false
	var w := _walk()
	if w == null or not bool(w.settled):
		return false
	var ui := _ui()
	if ui != null:
		if ui.modal_open():
			return false
		if ui.tutorial != null and ui.tutorial.active():
			return false
	return RoomRules.near_door(s, w.pos, w.yaw)


func _walk() -> WalkMode:
	return get_tree().get_first_node_in_group("walk_mode") as WalkMode


func _ui() -> GameUi:
	return get_tree().get_first_node_in_group("game_ui") as GameUi


## 들어감(막을 거쳐). 문 앞에 서 있어야 함
func enter() -> bool:
	if not near or on or busy:
		return false
	var w := _walk()
	if w != null:
		w.set_sit(false)
		w.set_binoc(false)
		w.set_cam(false)
		w.release_mouse()
	busy = true
	hud.fade_through(fade_sec, func():
		busy = false
		if Game.mode == Game.MODE_WALK:  # 막이 지나는 동안 화면이 바뀌었으면 들어가지 않음
			enter_now())
	return true


## 막 없이 들어감(시험, 그림 찍기)
func enter_now() -> void:
	if on:
		return
	build_now()
	_show(true)


## 나감(막을 거쳐). then_tend 가 참이면 나온 뒤 가꾸는 화면으로(M)
func leave(then_tend: bool = false) -> bool:
	if not on or busy:
		return false
	stop_rest()
	busy = true
	hud.fade_through(fade_sec, func():
		busy = false
		exit_now(true)
		if then_tend:
			Game.set_mode(Game.MODE_TEND))
	return true


## 막 없이 나옴. place 가 참이면 문 앞에 집을 등지고 섬(아침, 구역 옮김, 화면 바꿈에는 바깥에서 시작하므로 거짓)
func exit_now(place: bool = true) -> void:
	if not on:
		return
	wake_in = false
	_show(false)
	if place:
		var d := RoomRules.door_spot(Game.state)
		var w := _walk()
		if not d.is_empty() and w != null:
			w.pos = Vector2(d.x, d.z)
			w.yaw = float(d.yaw) + PI
			w.pitch = -0.04
			if w.body != null:
				w.body.ensure()


func _show(go: bool) -> void:
	if go:
		_prev_cam = get_viewport().get_camera_3d()
		_prev_mode = Game.mode
		_hidden.clear()
		for n in [_world(), _find("actors_root")]:
			if n is Node3D:
				_hidden.append([n, (n as Node3D).visible])
				(n as Node3D).visible = false
		on = true
		visible = true
		gestures.reset()
		gestures.enabled = true
		_t = 0.0
		_dim = 0.0
		_dim_at = -1.0
		_mouse = Vector2.ZERO
		_mouse_s = Vector2.ZERO
		set_view("main", true)
		cam.make_current()
		refresh_wall()
		_apply_light()
	else:
		stop_rest()
		on = false
		visible = false
		# 집을 나오면 집의 창도 닫음(화면 틀이 다시 지어져도 남는 창이라)
		for sh in [journal_sheet, wall_sheet]:
			if is_instance_valid(sh):
				(sh as UiSheet).close()
		gestures.enabled = false
		gestures.reset()
		for p in _hidden:
			if is_instance_valid(p[0]):
				(p[0] as Node3D).visible = p[1]
		_hidden.clear()
		# 화면이 바뀌어 나온 것이면(Bus.mode) 새 화면이 이미 제 카메라를 켰음. 들어올 때의 카메라를 되돌리면 걷는 카메라가 남음
		if Game.mode == _prev_mode and _prev_cam != null and is_instance_valid(_prev_cam) and _prev_cam.is_inside_tree():
			_prev_cam.make_current()
		near = false
	hud.set_inside(on)
	hud.set_near(near)
	hud.set_resting(resting != "")
	Bus.room.emit(on)
	Bus.ui.emit()
	if on:
		entered.emit()
	else:
		left.emit()


func _find(group: String) -> Node:
	return get_tree().get_first_node_in_group(group)


## 바깥 땅(World). 그룹이 없어 형제 가운데서 찾음
func _world() -> WorldRoot:
	var p := get_parent()
	if p == null:
		return null
	for c in p.get_children():
		if c is WorldRoot:
			return c
	return null


# ---------------------------------------------------------------- 한 장면

func _process(dt: float) -> void:
	var n := near_door()
	if n != near:
		near = n
		hud.set_near(near)
		Bus.walk_state.emit()
		var ui := _ui()
		# 해 보기가 문을 짚어 줄 때는 알림을 겹치지 않음(GD-46)
		if near and not (ui != null and ui.lessons != null and ui.lessons.covers("home")):
			_tip_once("door", "집 문 앞이에요", "들어가려면 단추를 눌러요." if UiLayout.touch() else "R 을 누르면 들어가요.")
	if not on:
		return
	_t += dt
	_mouse_s = _mouse_s.lerp(_mouse, minf(1.0, dt * 2.2))
	if _dim_at >= 0.0:
		_dim = minf(1.0, float(Time.get_ticks_msec() - _dim_at) / (RoomRules.sleep_scene_sec() * 800.0))
	_apply_light()
	_move_camera(dt)
	if chair != null:
		chair.rotation.x = 0.045 * sin(_t * 1.6) if resting != "" else chair.rotation.x * 0.9


## 지금 하루의 몫(0~1). 시험이나 그림 찍기가 고정했으면 그 값, 아니면 바깥 땅이 따르는 때
func day_t() -> float:
	if time_override >= 0.0:
		return time_override
	var w := _world()
	if w != null:
		return float(w.time_of_day)
	return fmod(float(Game.state.get("clock", 0.0)) / Cfg.num("dayLen"), 1.0)


func _apply_light() -> void:
	if light != null:
		light.apply(day_t(), _t, _dim)


func _tip_once(id: String, msg: String, sub: String) -> void:
	if _told.has(id):
		return
	_told[id] = true
	Bus.toast.emit(msg, sub, 0)


# ---------------------------------------------------------------- 카메라

## 고정된 시점으로 천천히 옮겨 감. 좁은 화면에서도 가로 시야(hfov)를 지키도록 세로 시야를 넓힘
func set_view(v: String, instant: bool = false) -> void:
	view = v
	if instant:
		_cur_set = false
	if cam != null:
		_move_camera(0.0)


func _view_fov(c: Dictionary) -> float:
	var vp := get_viewport().get_visible_rect().size
	var asp := maxf(vp.x, 1.0) / maxf(vp.y, 1.0)
	var need := rad_to_deg(2.0 * atan(tan(deg_to_rad(float(c.hfov)) * 0.5) / asp))
	return maxf(float(c.fov), need)


func _move_camera(dt: float) -> void:
	var c: Dictionary = RoomCfg.VIEWS[view]
	var p: Vector3 = c.pos
	var a: Vector3 = c.at
	var f := _view_fov(c)
	if not _cur_set:
		_cur_pos = p
		_cur_at = a
		_cur_fov = f
		_cur_set = true
	var k := 1.0 - exp(-dt * 1.6)
	_cur_pos = _cur_pos.lerp(p, k)
	_cur_at = _cur_at.lerp(a, k)
	_cur_fov += (f - _cur_fov) * k
	var b := Basis.looking_at((_cur_at - _cur_pos).normalized(), Vector3.UP)
	b = b * Basis.from_euler(Vector3(-_mouse_s.y * 0.028, -_mouse_s.x * 0.045, 0.0))
	cam.transform = Transform3D(b, _cur_pos)
	cam.fov = _cur_fov


# ---------------------------------------------------------------- 누르기

func _unhandled_input(e: InputEvent) -> void:
	if e.is_action_pressed("door", false, true):
		if on:
			leave(false)
			get_viewport().set_input_as_handled()
		elif near:
			enter()
			get_viewport().set_input_as_handled()
		return
	if not on:
		return
	if e.is_action_pressed("back", false, true):
		if resting != "":
			stop_rest()
		else:
			leave(false)
		get_viewport().set_input_as_handled()
	elif e.is_action_pressed("sit", false, true):
		if resting != "":
			stop_rest()
		else:
			open_journal()
		get_viewport().set_input_as_handled()
	elif e.is_action_pressed("toggle_mode", false, true):
		leave(true)
		get_viewport().set_input_as_handled()
	elif e is InputEventMouseMotion:
		if e.device != InputEvent.DEVICE_ID_EMULATION and not Input.emulate_touch_from_mouse:
			var vp := get_viewport().get_visible_rect().size
			_mouse = Vector2(e.position.x / maxf(vp.x, 1.0) * 2.0 - 1.0, e.position.y / maxf(vp.y, 1.0) * 2.0 - 1.0)
	elif e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
		if e.device != InputEvent.DEVICE_ID_EMULATION and not Input.emulate_touch_from_mouse:
			_on_tap(e.position)
			get_viewport().set_input_as_handled()


func _on_tap(pos: Vector2) -> void:
	if not on or busy:
		return
	var ui := _ui()
	if ui != null and ui.modal_open():
		return
	var id := pick(pos)
	if id == "":
		if resting != "":
			stop_rest()
		return
	act(id)


## 화면의 한 점 아래에 있는 누를 것: "wall", "rest"(의자와 난로), "bed", 없으면 ""
func pick(screen_pos: Vector2) -> String:
	if cam == null:
		return ""
	return pick_ray(cam.project_ray_origin(screen_pos), cam.project_ray_normal(screen_pos))


func pick_ray(origin: Vector3, dir: Vector3) -> String:
	var best := ""
	var best_d := INF
	var picks: Dictionary = refs.get("picks", {})
	for id in picks:
		var box: AABB = (picks[id] as AABB).grow(0.06)
		var hit: Variant = box.intersects_ray(origin, dir)
		if hit == null:
			continue
		var d := origin.distance_to(hit)
		if d < best_d:
			best_d = d
			best = String(id)
	if best == "chair" or best == "stove":
		return "rest"
	return best


## 누르는 것 하나를 함
func act(id: String) -> void:
	if not on or busy:
		return
	match id:
		"wall":
			open_wall()
		"rest":
			if resting != "":
				stop_rest()
			else:
				open_journal()
		"bed":
			sleep()


# ---------------------------------------------------------------- 관찰 일지와 흔들의자로 쉬기

## 일지 창을 엶. 오늘 것을 쓰거나(쓴 뒤 "쉬기"를 누르면 다음 때까지 쉼) 지난 쪽을 넘겨 봄
func open_journal() -> void:
	if not on:
		return
	stop_rest()
	var ui := _ui()
	if ui == null:
		return
	if journal_sheet == null or not is_instance_valid(journal_sheet) or not journal_sheet.is_inside_tree():
		journal_sheet = RoomJournalSheet.new()
		journal_sheet.name = "JournalSheet"
		ui.root.add_child(journal_sheet)
		journal_sheet.add_to_group(UiSheet.KEEP)
		journal_sheet.setup(ui, ui.m, UiLayout.margins(get_viewport()))
		journal_sheet.rest_requested.connect(_rest_after_journal)
		journal_sheet.closed.connect(func(): hud.refresh_tags())
	journal_sheet.show_journal()


## 밤이 깊으면 넘어갈 때가 없으니 그대로 둠(알림 없이)
func _rest_after_journal() -> void:
	if on and not RoomRules.next_phase(Game.sim).is_empty():
		rest()


## 다음 때까지 시간이 12배로 흐름. 건너뛰지 않으므로 그 사이의 일(때가 바뀜, 이웃이 오고 감)은 평소와 같음
func rest() -> bool:
	if not on or resting != "":
		return false
	var n := RoomRules.next_phase(Game.sim)
	if n.is_empty():
		Bus.toast.emit("밤이 깊었어요", "침대에서 하루를 마무리해요.", 0)
		return false
	resting = String(n.id)
	Game.sim.speed = RoomRules.rest_speed()
	set_view("rest")
	hud.set_resting(true)
	Bus.rest.emit(true)
	Bus.ui.emit()
	return true


func stop_rest() -> void:
	if resting == "":
		return
	resting = ""
	Game.sim.speed = 1.0
	if view == "rest":
		set_view("main")
	hud.set_resting(false)
	Bus.rest.emit(false)
	Bus.ui.emit()


func _on_phase(ph: String) -> void:
	if resting != "" and ph == resting:
		stop_rest()


# ---------------------------------------------------------------- 잠자리

## 침대를 누름: 해 질 녘부터 결산 창을 엶(잠들기는 결산 창의 단추). 아니면 알림
func sleep() -> bool:
	if not on:
		return false
	if not Game.sim.can_sleep():
		Bus.toast.emit("해가 지면 잘 수 있어요", "일지를 쓰고 쉬면 시간이 빨리 가요.", 0)
		return false
	stop_rest()
	var ui := _ui()
	if ui == null:
		return false
	ui.open_settlement(false)
	return true


## 잠드는 장면: 침대 머리와 사진 벽 쪽으로 다가가며 등불이 꺼지고 난로가 사그라듦(3.2초). 끝나면 next 를 부름.
## 화면 틀의 sleep_to_morning 이 방 안이면 이것으로 먼저 부르게 해야 함(없어도 아침에는 집 안에서 깸). 방 안이 아니면 false
func sleep_scene(next: Callable) -> bool:
	if not on:
		return false
	stop_rest()
	Game.sim.paused = true
	set_view("bed")
	_dim_at = Time.get_ticks_msec()
	wake_in = true
	get_tree().create_timer(RoomRules.sleep_scene_sec()).timeout.connect(next)
	return true


func _on_morning() -> void:
	if not on:
		return
	# 방 안에서 잠들었으니 집 안에서 깸: 새벽빛을 보며
	wake_in = false
	_dim = 0.0
	_dim_at = -1.0
	stop_rest()
	hud.refresh_tags()
	set_view("bed", true)
	_apply_light()
	var id := _wall_back_id + 1
	_wall_back_id = id
	get_tree().create_timer(WAKE_BACK_SEC).timeout.connect(func():
		if on and view == "bed" and _wall_back_id == id:
			set_view("main"))


# ---------------------------------------------------------------- 벽에 사진 걸기

func open_wall() -> void:
	if not on:
		return
	stop_rest()
	var ui := _ui()
	if ui == null:
		return
	if wall_sheet == null or not is_instance_valid(wall_sheet) or not wall_sheet.is_inside_tree():
		wall_sheet = RoomWallSheet.new()
		wall_sheet.name = "WallSheet"
		wall_sheet.room = self
		ui.root.add_child(wall_sheet)
		wall_sheet.add_to_group(UiSheet.KEEP)
		wall_sheet.setup(ui, ui.m, UiLayout.margins(get_viewport()))
		wall_sheet.hang_requested.connect(hang)
		wall_sheet.closed.connect(func():
			get_tree().create_timer(0.3).timeout.connect(func():
				if on and view == "wall":
					set_view("main")))
	set_view("wall")
	wall_sheet.show_wall()


## 사진 하나를 벽에 건다. slot -1 이면 규칙이 칸을 정함. 가득 차서 칸을 못 정하면 false(걸지 않음)
func hang(photo: Dictionary, slot: int = -1) -> bool:
	var s := RoomRules.hang(Game.state, photo, slot)
	if s < 0:
		return false
	Game.store.save_now()
	hung.emit()
	refresh_wall()
	if on:
		set_view("wall")
		_wall_back_id += 1
		var id := _wall_back_id
		get_tree().create_timer(WALL_BACK_SEC).timeout.connect(func():
			var ui := _ui()
			if on and view == "wall" and _wall_back_id == id and (ui == null or not ui.modal_open()):
				set_view("main"))
	var name := RoomPhotos.species_name(String(photo.sp))
	var scn := RoomPhotos.scene_name(String(photo.sp), String(photo.get("sc", "")))
	Bus.toast.emit("벽에 사진을 걸었어요", name + ((" · " + scn) if scn != "" else "") + " · %d해째 %d일째" % [int(Game.state.year), int(Game.state.day)], 0)
	return true


## 저장의 벽에 맞춰 사진 카드를 다시 검
func refresh_wall() -> void:
	if not built:
		return
	for c in cards.get_children():
		cards.remove_child(c)
		c.queue_free()
	var w := RoomRules.wall(Game.state)
	for i in w.size():
		if w[i] == null:
			continue
		var r: Dictionary = w[i]
		var p := RoomRules.slot_pos(i)
		var g := Node3D.new()
		g.name = "Card%d" % i
		g.position = p
		g.rotation.z = RoomRules.slot_tilt(i)
		cards.add_child(g)
		var paper := MeshInstance3D.new()
		paper.name = "Paper"
		paper.mesh = _card_mesh
		paper.material_override = _card_mat
		paper.position = Vector3(0, -0.06, 0)
		paper.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		g.add_child(paper)
		var q := MeshInstance3D.new()
		q.name = "Photo"
		var qm := QuadMesh.new()
		qm.size = Vector2(0.14, 0.093)
		q.mesh = qm
		var tex := RoomPhotos.texture(get_tree(), String(r.id))
		var m := StandardMaterial3D.new()
		m.roughness = 0.6
		m.metallic_specular = 0.1
		if tex != null:
			m.albedo_texture = tex
		else:
			m.albedo_color = Color(0.62, 0.66, 0.7)
		q.material_override = m
		q.position = Vector3(0, -0.053, 0.0028)
		q.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		g.add_child(q)
	# 빈 벽: 사진이 걸린 칸의 쪽지와 마른 풀은 감춤
	var tag := refs.get("tag") as MeshInstance3D
	if tag != null:
		tag.visible = w.size() == 0 or w[0] == null
	var decor := refs.get("decor") as MeshInstance3D
	if decor != null:
		decor.visible = w.size() < RoomRules.cap() or w[RoomRules.cap() - 1] == null
