class_name UiOpening
extends Control
## 오프닝(GD-46, 규원 12월 19일 "오프닝도 애니메이션 느낌으로"). 게임 엔진 안에서 도는 38초의 짧은 장면. 넷째 컷만 짧은 영상 셋.
## 컷 다섯(콘티는 ui/opening/README.md)
##   1 새벽의 빈 겨울 들녘(0~7초)        2 지킴이가 걸어와 물꼬를 트고 볏짚을 남김, 칸이 바뀜(7~15초)
##   3 기러기 무리, 이어 두루미가 내려앉음(15~23초)   4 봄 냇가, 여름 숲, 가을 바닷가가 차례로 스침(23~31초. 미리 찍은 영상, 못 틀면 그림)
##   5 해 뜨는 들녘 위로 카메라가 올라 가꾸는 화면의 자리에 닿고, 시작 화면(제목)이 그 위에 떠오름(31~38초)
## 어디서든 한 번 누르거나 아무 키나 누르면 건너뜀. 처음 켤 때 한 번(설정 intro/opening_seen), 설정의 '오프닝 다시 보기'로 다시.
## 저장을 건드리지 않음: 물꼬는 땅(Terrain)이 보는 놓은 것(items)의 사본에만 적고 World.update_cells 에 칸을 직접 줌(Game.state 를 고치지 않음). 끝나면 상태의 칸으로 되돌림.
## 이웃은 ActorsRoot.spawn_one 으로 세우고 끝나면 지움. 원래 서 있던 이웃은 그동안 나무에서 떼어 두었다가 끝에 규칙대로 다시 세움(sync).
## 넷째 컷은 구역을 다시 짓지 않고 미리 찍은 영상(clips/*.ogv. tools/opening_clips)을 틂(World.build 가 맥에서도 0.6~1.8초 멈춤). 그동안은 3D를 그리지 않음.

signal ended

const LEN := 38.0
## 컷의 경계(초)
const C2 := 7.0
const C3 := 15.0
const C3B := 19.0
const C4 := 23.0
const C5 := 31.0
## 제목(시작 화면)을 띄우기 시작하는 때
const TITLE_AT := 34.6
## 칸 넷: 기러기가 내려앉는 논, 물꼬를 터 물이 고이는 논 둘(앞의 것에 두루미가 내려앉음), 볏짚을 남기는 칸
const P_KEY := "1,0"
const Q_KEY := "1,1"
const W_KEY := "0,1"
const S_KEY := "2,0"
const GEESE := 9
## 볏짚 낟가리의 크기(꾸밈 모형은 위에서 보는 크기라 낮은 카메라 앞에서 커 보임)
const STRAW_SCALE := 0.62
## 위아래 검은 띠의 높이(화면 높이에 대한 몫)
const BAR := 0.105
const STILLS := {
	"stream": preload("res://ui/opening/stills/stream.webp"),
	"forest": preload("res://ui/opening/stills/forest.webp"),
	"coast": preload("res://ui/opening/stills/coast.webp"),
}
## 넷째 컷의 영상. 없거나 제때 첫 장이 안 나오면 위의 그림(STILLS)이 그대로 나옴. 자리를 글로 두어 파일이 없어도 오프닝이 열림
static var clip_path := "res://ui/opening/clips/%s.ogv"
## 영상을 컷보다 이만큼 먼저 틀어 첫 장을 풀어 둠(초). 영상 길이 3.6초 안에 마지막 컷이 옅어지는 것까지(3.42초) 들어가야 함
const CLIP_PRE := 0.15
## 컷이 시작되고 이만큼까지 첫 장이 안 나오면 그 컷은 끝까지 그림으로(도중에 바뀌어 튀지 않게)
const CLIP_WAIT := 0.12
const CLIP_ASPECT := 16.0 / 9.0
## 그림 찍기와 시험이 시간을 정해 볼 때 참(장면마다 시간이 흐르지 않음)
static var test_hold := false
## 폰 단계(phone_low, phone_mid)에서 가볍게: 기러기 수, 오프닝 이웃과 지킴이의 그림자, 먼 풀(걷는 화면의 예산 그리기 150, 세모 30만 안)
const GEESE_LITE := 6
const LITE_FOV := 0.84
const LITE_SHADOW := 18.0
const LITE_RING_R := 28.0

var ui: GameUi
var playing := false
var replay := false
var t := 0.0
var skipped := false
var _fired := {}
var _ending := false
var _input_after := 0.3

var world: WorldRoot
var actors: ActorsRoot
var stage: Node3D
var cam: Camera3D
var avatar: WalkAvatar
var walker := Walker.new()
var mine: Array = []
var _stash: Array = []
var _changed := PackedStringArray()
var _items_copied := false
var straw: Node3D
var ripples: Array = []
var _cells := {}
var _k0 := Vector3.ZERO
var _k1 := Vector3.ZERO
var _end_xf := Transform3D.IDENTITY
var _end_fov := 40.0
var _t_end := 0.075
var _built_other := ""
var _prev := {}
var lite := false
var _world_back := false
## 미리 읽어 둔 이웃 모형(끝나면 놓음)
var _models: Array = []

var bar_top: ColorRect
var bar_bot: ColorRect
var sub: Label
var hint: Label
var fade: ColorRect
var still_box: Control
var stills: Array = []   # [TextureRect, 구역 id, 이름표, 영상(VideoStreamPlayer 또는 null)]
var lines: Array = []    # [시작, 끝, 글]


## 걷는 몸(WalkAvatar.step)이 읽는 값만 가진 대역
class Walker:
	extends RefCounted
	var move_dir := Vector2.ZERO
	var yaw := 0.0
	var moving := false
	var fast := false
	var sit_k := 0.0
	var bob := 0.0
	var body = null
	var pos := Vector2.ZERO


## 처음 켤 때 볼 차례인가(설정 intro/opening_seen)
static func due() -> bool:
	return Game.settings != null and not bool(Game.settings.get_value("intro/opening_seen"))


func _notification(what: int) -> void:
	# 틀던 중에 앱이 꺼지면 떼어 둔 이웃을 지움(나무 밖이라 저절로 지워지지 않음)
	if what == NOTIFICATION_PREDELETE:
		for a in _stash:
			if is_instance_valid(a):
				a.free()
		_stash.clear()


func setup(u: GameUi) -> void:
	ui = u
	name = "Opening"
	mouse_filter = Control.MOUSE_FILTER_STOP
	visible = false


# ---------------------------------------------------------------- 틀기와 끝내기

## 틂. replay 면 설정에서 다시 보는 것(끝나면 시작 화면이 하던 판의 "이어서 하기"로)
func play(is_replay: bool = false) -> void:
	if playing:
		return
	replay = is_replay
	playing = true
	skipped = false
	_ending = false
	t = 0.0
	_fired = {}
	_input_after = 0.3
	world = get_node_or_null("/root/Main/World") as WorldRoot
	# 땅이 지금 쓰는 품질 단계(그림 찍기와 빠르기 재기는 설정이 아니라 이것을 바꿈)
	lite = (world.tier if world != null else Game.quality_tier()) in [Quality.PHONE_LOW, Quality.PHONE_MID]
	_world_back = false
	actors = get_tree().get_first_node_in_group("actors_root") as ActorsRoot
	_build_overlay()
	visible = true
	_prev = {
		"paused": Game.sim.paused if Game.sim != null else true,
		"root_mod": ui.root.modulate.a,
		"world_mode": world.mode if world != null else "tend",
		"follow": world.follow_clock if world != null else true,
	}
	if Game.sim != null:
		Game.sim.paused = true
	ui.root.modulate.a = 0.0
	ui.root.visible = false
	# 하던 판에서 다시 볼 때 걷는 화면이면 가꾸는 화면으로(끝나는 자리가 가꾸는 카메라)
	if Game.mode != Game.MODE_TEND:
		Game.set_mode(Game.MODE_TEND)
		var w = ui.walk_node()
		if w != null and w.get("switch") != null:
			w.switch.finish()
	var modes := get_node_or_null("/root/Main/Modes")
	if modes != null:
		_prev["modes_pm"] = modes.process_mode
		modes.process_mode = Node.PROCESS_MODE_DISABLED
	if world != null:
		if world.zone_id != "field":
			_built_other = world.zone_id
			world.build("field")
		world.follow_clock = false
		world.set_mode("walk")
		if lite and world.scatter != null:
			if world.scatter.far_root != null:
				world.scatter.far_root.visible = false
			# 해 그림자는 카메라 가까이만(오프닝의 컷은 가까운 자리를 봄. 되돌리는 것은 World.set_mode)
			if world.sun != null:
				world.sun.directional_shadow_max_distance = LITE_SHADOW
			# 둘레의 풀과 작은 것은 그림자를 드리우지 않음(폰의 가꾸는 화면과 같게. 되돌리는 것은 World.set_mode)
			if world.scatter.ring_root != null:
				for g in world.scatter.ring_root.get_children():
					if g is GeometryInstance3D and str(g.get_meta("vis", "")) in ["grass", "small"]:
						var gi := g as GeometryInstance3D
						gi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
						# 판에서 먼 둘레 풀 조각은 숨김(땅에 마른 풀 무늬가 있음. 폰의 가꾸는 화면도 둘레 풀을 숨김)
						var cpos: Vector3 = gi.global_transform * gi.get_aabb().get_center()
						if Vector2(cpos.x, cpos.z).length() > LITE_RING_R:
							gi.visible = false
	_build_stage()
	_advance(0.0)


func _process(dt: float) -> void:
	if playing and test_hold:
		_hold_clips()
	if not playing or test_hold:
		return
	_input_after -= dt
	_advance(dt)


func _gui_input(e: InputEvent) -> void:
	if not playing:
		return
	if (e is InputEventMouseButton and e.pressed) or (e is InputEventScreenTouch and e.pressed):
		accept_event()
		skip()


func _input(e: InputEvent) -> void:
	if not playing:
		return
	if e is InputEventKey and e.pressed and not e.echo:
		get_viewport().set_input_as_handled()
		skip()


## 건너뜀: 짧게 어두워진 뒤 시작 화면
func skip() -> void:
	if not playing or _ending or _input_after > 0.0:
		return
	skipped = true
	_ending = true
	var tw := create_tween()
	tw.tween_property(fade, "color:a", 1.0, 0.25)
	tw.tween_callback(func(): _finish(true))


## 정리하고 시작 화면을 띄움
func _finish(dark: bool) -> void:
	if not playing:
		return
	playing = false
	_restore()
	if Game.settings != null:
		Game.settings.set_value("intro/opening_seen", true)
	ui.root.visible = true
	if not ui.intro.visible:
		ui.intro.show_intro()
	if dark:
		ui.root.modulate.a = 1.0
		var tw := create_tween()
		tw.tween_property(fade, "color:a", 0.0, 0.5)
		tw.tween_callback(_close)
	else:
		ui.root.modulate.a = 1.0
		_close()
	ended.emit()


func _close() -> void:
	visible = false
	for c in get_children():
		c.queue_free()
	stills.clear()


## 땅과 이웃과 빛을 판대로 되돌림(넷째 컷에서 한 번, 건너뛰면 끝에서)
func _restore_world() -> void:
	if _world_back:
		return
	_world_back = true
	for a in mine:
		if is_instance_valid(a):
			actors.list.erase(a)
			a.queue_free()
	mine.clear()
	for a in _stash:
		if is_instance_valid(a):
			a.free()
	_stash.clear()
	if actors != null:
		actors.show_in_tend = bool(_prev.get("show_in_tend", false))
		actors.meshy_on = bool(_prev.get("meshy_on", actors.meshy_on))
		actors.zone_id = str(_prev.get("actors_zone", actors.zone_id))
		actors.sync()
	for n in [avatar, straw]:
		if is_instance_valid(n):
			n.queue_free()
	avatar = null
	straw = null
	for r in ripples:
		if is_instance_valid(r[0]):
			r[0].queue_free()
	ripples.clear()
	if world != null:
		if _built_other != "":
			world.build(_built_other)
			_built_other = ""
		elif not _changed.is_empty():
			world.update_cells(_changed)
		_changed = PackedStringArray()
		_items_copied = false
		# 화면의 빛을 되돌림(먼 풀을 숨긴 것도 set_mode 가 다시 정함)
		world.set_mode(str(_prev.get("world_mode", "tend")))


## 오프닝이 바꾼 것을 모두 되돌림
func _restore() -> void:
	_restore_world()
	_models.clear()
	if is_instance_valid(stage):
		stage.queue_free()
	stage = null
	get_viewport().disable_3d = false
	if world != null:
		world.follow_clock = bool(_prev.get("follow", true))
	var modes := get_node_or_null("/root/Main/Modes")
	if modes != null and _prev.has("modes_pm"):
		modes.process_mode = _prev.modes_pm
	var tend = ui.tend_node()
	if tend != null and Game.mode == Game.MODE_TEND:
		(tend.cam as Camera3D).make_current()
	if actors != null:
		actors._apply_visibility(Game.mode, true)
	if Game.sim != null:
		Game.sim.paused = bool(_prev.get("paused", false))


# ---------------------------------------------------------------- 무대(3D)

func _c(key: String) -> Vector3:
	var v := WorldHex.center_k(key) * Terrain.U
	return Vector3(v.x, _gy(v.x, v.y), v.y)


func _gy(x: float, z: float) -> float:
	return world.height_at(x, z) if world != null and world.terrain != null else 0.0


func _build_stage() -> void:
	stage = Node3D.new()
	stage.name = "OpeningStage"
	get_node("/root/Main").add_child(stage)
	cam = Camera3D.new()
	cam.name = "Cam"
	cam.near = 0.1
	cam.far = 320.0 if not lite else 140.0
	cam.fov = 50.0
	stage.add_child(cam)
	cam.make_current()
	for k in [P_KEY, Q_KEY, W_KEY, S_KEY]:
		_cells[k] = _c(k)
	_k1 = (_cells[P_KEY] + _cells[Q_KEY] + _cells[S_KEY]) / 3.0
	_k1.y = _gy(_k1.x, _k1.z)
	_k0 = _k1 + Vector3(4.6, 0.0, 6.0)
	_k0.y = _gy(_k0.x, _k0.z)
	avatar = WalkAvatar.new()
	avatar.name = "Keeper"
	stage.add_child(avatar)
	if lite:
		for n in avatar.find_children("*", "GeometryInstance3D", true, false):
			(n as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if Game.store != null:
		avatar.set_look(Game.store.avatar_look())
	walker = Walker.new()
	# 기러기와 두루미 모형을 처음 검은 화면 동안 미리 읽어 둠(내려앉는 순간 멈칫하지 않게)
	for sp in ["wfgoose", "crane"]:
		var big := actors != null and actors.meshy_on and ActorCfg.MESHY_H.has(sp) and ActorModels.has_meshy(sp)
		var info := ActorModels.info(ActorModels.path_for(sp, big))
		if info.is_empty():
			continue
		_models.append(info.scene)
		if big:  # 받은 몸에 붙일 뼈대와 날개도 미리 만들어 둠(종마다 한 번)
			var m := (info.scene as PackedScene).instantiate() as Node3D
			ActorBigWings.fit_big(sp, m)
			m.free()
	# 가꾸는 화면의 카메라 자리(끝 컷이 닿는 곳)
	var tend = ui.tend_node()
	if tend != null:
		_end_xf = (tend.cam as Camera3D).global_transform
		_end_fov = (tend.cam as Camera3D).fov
	# 끝의 하루 때: 아직 시작하지 않은 판이면 해 뜰 무렵으로 맞춤(새 판을 열면 규칙이 다시 정함)
	var day_len := float(Cfg.num("dayLen"))
	if not Num.truthy(Game.state.get("started")):
		Game.state.clock = 0.075 * day_len
	_t_end = clampf(float(Game.state.get("clock", 0.0)) / day_len, 0.0, 1.0)
	# 이웃: 원래 서 있던 것은 떼어 두고, 가꾸는 화면에서도 보이게
	if actors != null:
		_prev["show_in_tend"] = actors.show_in_tend
		_prev["meshy_on"] = actors.meshy_on
		_prev["actors_zone"] = actors.zone_id
		actors.show_in_tend = true
		actors.zone_id = "field"
		actors._apply_visibility(Game.mode, true)
		_stash_actors()


## 원래 서 있던 이웃을 이웃 뿌리에서 떼어 둠(그리지도 움직이지도 않음). 끝에 지우고 규칙대로 다시 세움
func _stash_actors() -> void:
	for a in actors.list.duplicate():
		if a in mine:
			continue
		actors.list.erase(a)
		if a.get_parent() != null:
			a.get_parent().remove_child(a)
		_stash.append(a)


# ---------------------------------------------------------------- 화면(2D)

func _build_overlay() -> void:
	for c in get_children():
		c.queue_free()
	stills.clear()
	theme = ui.root.theme
	var m: Dictionary = ui.m
	still_box = Control.new()
	still_box.name = "Stills"
	still_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	still_box.clip_contents = true
	add_child(still_box)
	for z in GameUi.shown_zone_ids():
		if not STILLS.has(z):
			continue
		var tr := TextureRect.new()
		tr.name = "Still_" + str(z)
		tr.texture = STILLS[z]
		tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
		tr.modulate.a = 0.0
		still_box.add_child(tr)
		var clip := _make_clip(str(z))
		var tag := Label.new()
		tag.text = str(Game.content.zone(z).name)
		tag.add_theme_font_override("font", NotebookTheme.font("title"))
		tag.add_theme_font_size_override("font_size", int(m.title))
		tag.add_theme_color_override("font_color", NotebookTheme.C.paper_hi)
		_shade(tag, m)
		tag.mouse_filter = Control.MOUSE_FILTER_IGNORE
		tag.modulate.a = 0.0
		still_box.add_child(tag)
		stills.append([tr, str(z), tag, clip])
	bar_top = _bar("BarTop")
	bar_bot = _bar("BarBottom")
	sub = Label.new()
	sub.name = "Subtitle"
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	sub.add_theme_font_override("font", NotebookTheme.font("title"))
	sub.add_theme_font_size_override("font_size", int(m.big))
	sub.add_theme_color_override("font_color", NotebookTheme.C.paper_hi)
	sub.mouse_filter = Control.MOUSE_FILTER_IGNORE
	sub.modulate.a = 0.0
	add_child(sub)
	hint = Label.new()
	hint.name = "SkipHint"
	hint.text = skip_text()
	hint.add_theme_font_size_override("font_size", int(m.small))
	hint.add_theme_color_override("font_color", Color(NotebookTheme.C.paper_hi, 0.7))
	hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hint.modulate.a = 0.0
	add_child(hint)
	fade = ColorRect.new()
	fade.name = "Fade"
	fade.color = Color(0.02, 0.02, 0.02, 1.0)
	fade.size = get_viewport_rect().size
	fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(fade)
	lines = script_lines()


## 구역의 영상을 읽어 화면에 얹어 둠(아직 틀지 않음). 파일이 없거나 못 읽으면 null
func _make_clip(z: String) -> VideoStreamPlayer:
	var path := clip_path % z
	if not ResourceLoader.exists(path):
		return null
	var stream := load(path) as VideoStream
	if stream == null:
		return null
	var v := VideoStreamPlayer.new()
	v.name = "Clip_" + z
	v.stream = stream
	v.expand = true
	v.volume = 0.0
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.visible = false
	still_box.add_child(v)
	return v


func _bar(nm: String) -> ColorRect:
	var r := ColorRect.new()
	r.name = nm
	r.color = Color(0.02, 0.02, 0.02, 1.0)
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(r)
	return r


func _shade(l: Label, m: Dictionary) -> void:
	l.add_theme_color_override("font_shadow_color", Color(0.05, 0.04, 0.03, 0.6))
	l.add_theme_constant_override("shadow_offset_x", 0)
	l.add_theme_constant_override("shadow_offset_y", maxi(1, int(m.border) * 2))
	l.add_theme_constant_override("shadow_outline_size", maxi(2, int(m.gap) / 2))


## 건너뛰는 법(손가락이면 누르기, PC면 아무 키나 누르기)
static func skip_text() -> String:
	return "화면을 누르면 건너뛰어요" if UiLayout.touch() else "누르거나 아무 키나 치면 건너뛰어요"


## 자막. [시작, 끝, 글]. 이웃의 이름과 천연기념물인지, 구역의 이름은 게임 자료에서 읽음
static func script_lines() -> Array:
	var crane: Dictionary = Game.content.sp.get("crane", {})
	var crane_line := "가꾼 땅을 알아보고 이웃이 찾아와요."
	if "천연기념물" in crane.get("badges", []):
		crane_line = "가꾼 땅을 알아보고 천연기념물 " + str(crane.get("name", "두루미")) + "도 찾아와요."
	var seasons := PackedStringArray()
	for z in GameUi.shown_zone_ids():
		if z != "field":
			seasons.append(str(Game.content.zone(z).get("season", "")))
	var far_line := "깃들 곳을 찾는 이웃은 들녘 밖에도 있어요."
	if seasons.size() > 0:
		far_line = ", ".join(seasons) + "에도 깃들 곳을 찾는 이웃이 있어요."
	# 컷마다 한 줄(규원 12월 12일 "글자를 줄이자"). [시작, 끝, 말]
	return [
		[1.3, 6.3, "쉴 곳을 잃고 사라져 가는 생명들이 있어요."],
		[8.2, 14.7, "지킴이가 물꼬를 트고, 낟알 남은 볏짚을 남겨 둬요."],
		[16.2, 22.7, crane_line],
		[23.6, 30.6, far_line],
		[31.6, 34.2, "이제, 지킴이의 차례예요."],
	]


# ---------------------------------------------------------------- 시간

## 시간을 정해 그 장면으로(그림 찍기와 시험). 일은 차례대로 일으키고 이웃은 그만큼 움직임
func seek(to: float) -> void:
	var step := 1.0 / 30.0
	var thr := actors.throttle if actors != null else true
	if actors != null:
		actors.throttle = false
	while playing and t + step <= to:
		_advance(step)
		if actors != null:
			for a in mine:
				if is_instance_valid(a):
					a.tick(step, actors._observer())
	if actors != null:
		actors.throttle = thr
	_seek_clips()


func _once(key: String, at: float) -> bool:
	if t >= at and not _fired.has(key):
		_fired[key] = true
		return true
	return false


func _advance(dt: float) -> void:
	if not playing:
		return
	t += dt
	_events()
	_apply(dt)
	if t >= LEN and not _ending:
		_ending = true
		_finish(false)


func _events() -> void:
	if _once("gate_q", 11.9):
		_water(Q_KEY)
	if _once("straw", 12.7):
		_straw()
	if _once("gate_w", 13.3):
		_water(W_KEY)
	if _once("geese", C3 - 0.4):
		_geese()
	if _once("crane", C3B + 0.1):
		_crane()
	# 두루미 울음(게임에 든 합성 소리). 시험과 그림 찍기에서는 틀지 않음(장면을 지울 때 소리가 남음)
	if _once("call", C3B + 3.2) and world != null and not test_hold:
		var au := get_node_or_null("/root/Main/Audio")
		if au != null and au.has_method("crane_call"):
			au.crane_call(_cells[Q_KEY], 0.8)
	if _once("still_on", C4 + 0.7):
		get_viewport().disable_3d = true
		# 그림이 덮는 동안 땅과 이웃을 판대로 되돌리고 가꾸는 화면의 빛으로(끝 컷의 들녘이 곧 시작 화면의 들녘)
		_restore_world()
	if _once("still_off", C5 - 0.15):
		get_viewport().disable_3d = false
	if _once("title", TITLE_AT):
		_title()


## 물꼬를 터서 논에 얕은 물이 듦(게임의 물꼬와 같은 모습: 젖은 흙빛, 눈이 녹음, 물꼬 모형). 번지는 물결 고리 가운데에 칸이 바뀜
func _water(key: String) -> void:
	var mi := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = Terrain.U * 0.5
	tm.outer_radius = Terrain.U * 0.54
	tm.rings = 24
	tm.ring_segments = 6
	mi.mesh = tm
	var mat := StandardMaterial3D.new()
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color(0.86, 0.94, 0.98, 0.0)
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.position = _cells[key] + Vector3(0, 0.06, 0)
	mi.scale = Vector3(0.1, 0.15, 0.1)
	stage.add_child(mi)
	ripples.append([mi, t, key, false])


func _straw() -> void:
	if world == null or world.decor_props == null:
		return
	straw = world.decor_props.make("ricestack")
	if straw == null:
		return
	var c: Vector3 = _cells[S_KEY]
	stage.add_child(straw)
	straw.position = c + Vector3(0.7, 0.0, -0.5)
	straw.position.y = _gy(straw.position.x, straw.position.z)
	straw.set_meta("t0", t)
	straw.scale = Vector3.ONE * 0.01


func _spawn(sp: String, cell: String, i: int, stage_k: int) -> Actor:
	var d: Dictionary = Game.content.sp[sp]
	var mv := ActorCfg.move_of(sp, str(d.kind))
	var a := actors.spawn_one(sp, str(d.kind), mv, cell, i, stage_k)
	mine.append(a)
	if lite:
		for n in a.find_children("*", "GeometryInstance3D", true, false):
			(n as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return a


## 기러기 무리: 서북쪽 하늘에서 줄지어 내려앉음
func _geese() -> void:
	if actors == null:
		return
	var from := Vector2(-0.82, -0.42).normalized()
	for i in (GEESE_LITE if lite else GEESE):
		var a := _spawn("wfgoose", P_KEY, i, 3)
		ActorMove.start_land(a)
		var r := a.rand()
		var side := Vector2(-from.y, from.x) * ((i % 3) - 1) * 1.4
		var dist := 15.0 + i * 0.9 + r * 1.5
		var to := a.land_info
		a.land_info = {"x0": float(to.x1) + from.x * dist + side.x, "z0": float(to.z1) + from.y * dist + side.y, "x1": to.x1, "z1": to.z1,
			"h": 6.5 + i * 0.25 + r * 0.6, "t": -(i * 0.22 + r * 0.25), "dur": 4.2 + r * 0.5}
		a.p = Vector2(a.land_info.x0, a.land_info.z0)
		a.alt = float(a.land_info.h)
		if a.anim != null:
			a.anim.jump("fly", r * 2.0)  # 무리가 한꺼번에 퍼덕이지 않게 날갯짓의 때를 어긋나게


## 두루미 한 마리: 동쪽에서 물이 든 칸으로. 받은 몸 그대로 날개를 펴고 내려앉음(ActorBigWings. 가장 낮은 단계는 간단한 모형)
func _crane() -> void:
	if actors == null:
		return
	var a := _spawn("crane", Q_KEY, 0, 2)
	ActorMove.start_land(a)
	var to := a.land_info
	var from := Vector2(0.9, -0.44).normalized()
	a.land_info = {"x0": float(to.x1) + from.x * 13.0, "z0": float(to.z1) + from.y * 13.0, "x1": to.x1, "z1": to.z1,
		"h": 5.5, "t": 0.0, "dur": 3.3}
	a.p = Vector2(a.land_info.x0, a.land_info.z0)
	a.alt = 5.5


## 제목: 화면 글(시작 화면)을 들녘 위에 서서히 띄움
func _title() -> void:
	ui.root.visible = true
	ui.root.modulate.a = 0.0
	if not ui.intro.visible:
		ui.intro.show_intro()
	var tw := create_tween()
	tw.tween_property(ui.root, "modulate:a", 1.0, 1.8).set_trans(Tween.TRANS_SINE)


# ---------------------------------------------------------------- 한 장면 그리기

static func _ease(u: float) -> float:
	u = clampf(u, 0.0, 1.0)
	return u * u * (3.0 - 2.0 * u)


static func _win(x: float, a: float, b: float, fin: float, fout: float) -> float:
	if x < a or x > b:
		return 0.0
	return minf(1.0, minf((x - a) / maxf(0.001, fin), (b - x) / maxf(0.001, fout)))


func _apply(dt: float) -> void:
	var vp := get_viewport_rect().size
	var m: Dictionary = ui.m
	# 앵커는 한 장면 늦게 잡히므로 크기를 바로 줌(그림 찍기와 시험은 같은 장면에 봄)
	position = Vector2.ZERO
	size = vp
	still_box.position = Vector2.ZERO
	still_box.size = vp
	fade.position = Vector2.ZERO
	fade.size = vp
	# 어두움: 처음 떠오름, 컷 사이의 짧은 어두워짐
	var dark := 0.0
	if t < 1.4:
		dark = 1.0 - _ease(t / 1.4)
	for cut in [C2, C3B]:
		var d := absf(t - cut)
		if d < 0.35:
			dark = maxf(dark, 1.0 - d / 0.35)
	if not _ending or not skipped:
		fade.color.a = dark
	# 위아래 띠: 끝 컷에서 걷힘
	var bk := 1.0 - _ease((t - 34.0) / 3.0)
	var bh := vp.y * BAR * bk
	bar_top.position = Vector2.ZERO
	bar_top.size = Vector2(vp.x, bh)
	bar_bot.position = Vector2(0, vp.y - bh)
	bar_bot.size = Vector2(vp.x, bh)
	# 자막: 아래 띠 안 가운데(띠가 걷히면 그 자리)
	var txt := ""
	var a := 0.0
	for l in lines:
		var w := _win(t, float(l[0]), float(l[1]), 0.45, 0.45)
		if w > 0.0:
			txt = str(l[2])
			a = w
	sub.text = txt
	sub.modulate.a = a
	var sh := maxf(vp.y * BAR, float(m.big) * 1.8)
	sub.size = Vector2(vp.x, sh)
	sub.position = Vector2(0, vp.y - sh + (1.0 - a) * float(m.gap) * 0.6)
	# 건너뛰는 법: 위 띠 오른쪽. 저장이 있으면 처음부터, 없으면 조금 뒤에
	var h0 := 0.4 if (Game.has_save() or replay) else 2.2
	hint.modulate.a = _win(t, h0, TITLE_AT - 0.5, 0.6, 0.8)
	hint.size = hint.get_combined_minimum_size()
	var mg := UiLayout.margins(get_viewport())
	hint.position = Vector2(vp.x - mg.size.x - hint.size.x - float(m.gap) * 2.0, maxf(mg.position.y, (vp.y * BAR - hint.size.y) * 0.5))
	_apply_stills(vp)
	if world != null:
		world.set_time(_time_of_day())
	_apply_keeper(dt)
	_apply_props()
	_apply_cam()


## 하루의 때(0~1): 새벽에서 아침으로, 끝 컷은 판의 때로
func _time_of_day() -> float:
	if t < C2:
		return lerpf(0.018, 0.042, t / C2)
	if t < C3:
		return lerpf(0.046, 0.07, (t - C2) / (C3 - C2))
	if t < C5:
		return lerpf(0.074, 0.105, clampf((t - C3) / (C4 - C3), 0.0, 1.0))
	return lerpf(0.05, _t_end, _ease((t - C5) / (LEN - C5)))


func _apply_stills(vp: Vector2) -> void:
	var n := stills.size()
	if n == 0:
		return
	var span := (C5 - C4) / float(n)
	for i in n:
		var s: Array = stills[i]
		var tr: TextureRect = s[0]
		var tag: Label = s[2]
		var a0 := C4 + span * i
		var a1 := a0 + span
		var fin := 0.7 if i == 0 else 0.55
		var al := 0.0
		if t >= a0:
			al = minf(1.0, (t - a0) / fin)
		# 다음 그림이 다 덮으면 감춤. 마지막 그림은 끝 컷의 들녘으로 옅어짐
		if i < n - 1 and t > a1 + 0.6:
			al = 0.0
		if i == n - 1 and t > C5 - 0.15:
			al = maxf(0.0, 1.0 - (t - (C5 - 0.15)) / 0.9)
		var on_clip := _run_clip(i, a0, al, vp)
		tr.modulate.a = al
		tr.visible = al > 0.0 and not on_clip
		# 천천히 밀기(가운데로 조금씩 다가감, 그림마다 흐르는 쪽을 바꿈)
		var u := clampf((t - a0) / (span + 0.6), 0.0, 1.0)
		var sc := 1.04 + 0.07 * u
		tr.size = vp
		tr.pivot_offset = vp * 0.5
		tr.scale = Vector2(sc, sc)
		tr.position = Vector2((-1.0 if i % 2 == 0 else 1.0) * vp.x * 0.018 * (u - 0.5), 0.0)
		tag.modulate.a = _win(t, a0 + 0.4, a1 + 0.2, 0.5, 0.4) * al
		tag.size = tag.get_combined_minimum_size()
		var mg := UiLayout.margins(get_viewport())
		tag.position = Vector2(mg.position.x + float(ui.m.gap) * 3.0, vp.y * BAR + float(ui.m.gap) * 2.0)


## 컷 i 가 시작하는 때(초)
func _cut_at(i: int) -> float:
	return C4 + (C5 - C4) / float(stills.size()) * i


## 영상을 틀고 보임. 돌려주는 값: 이 컷을 영상으로 보이는가(거짓이면 그림)
func _run_clip(i: int, a0: float, al: float, vp: Vector2) -> bool:
	var v: VideoStreamPlayer = stills[i][3]
	if v == null:
		return false
	if al <= 0.0 and t > a0 + CLIP_WAIT:
		if v.is_playing():
			v.stop()
		v.visible = false
		return false
	if t >= a0 - CLIP_PRE and not v.has_meta("on"):
		v.set_meta("on", true)
		# 첫 장면만 1.5배로 흘려 영상의 때를 화면의 때와 반 장 어긋나게 둠. 딱 맞물리면 셈의 끝자리에 따라 한 장이 가끔 늦어 움직임이 떪
		v.speed_scale = 1.5
		v.play()
	elif v.stream_position > 0.0:
		v.speed_scale = 1.0
	# 첫 장이 풀렸는가. 시간을 정해 보는 중(test_hold)에는 장면이 흐르지 않으므로 튼 것으로 침
	if not v.has_meta("live") and v.is_playing() and (test_hold or v.stream_position > 0.0) and (test_hold or t < a0 + CLIP_WAIT):
		v.set_meta("live", true)
	var live := v.has_meta("live")
	v.visible = live and al > 0.0
	v.modulate.a = al
	# 화면을 덮게 키워 가운데를 보임(폰은 16대 9보다 넓어 위아래가 잘림)
	v.size = Vector2(maxf(vp.x, vp.y * CLIP_ASPECT), maxf(vp.y, vp.x / CLIP_ASPECT))
	v.position = (vp - v.size) * 0.5
	return live


## 시간을 정해 볼 때(seek): 지금 컷의 영상을 그때로 감음. 몇 장면 앞에서부터 풀며 가고 _hold_clips 가 그때에 세움
func _seek_clips() -> void:
	for i in stills.size():
		var v: VideoStreamPlayer = stills[i][3]
		if v != null and v.is_playing():
			v.paused = false
			v.stream_position = maxf(0.0, t - _cut_at(i) + CLIP_PRE - 0.1)


func _hold_clips() -> void:
	for i in stills.size():
		var v: VideoStreamPlayer = stills[i][3]
		if v != null and v.is_playing() and v.stream_position >= t - _cut_at(i) + CLIP_PRE:
			v.paused = true


## 지킴이: 7.4초에 남동쪽에서 걸어 들어와 11.2초에 세 칸 사이에 서고, 몸을 숙여 물꼬를 틈
func _apply_keeper(dt: float) -> void:
	if avatar == null:
		return
	var a0 := 6.2
	var a1 := 11.2
	var u := clampf((t - a0) / (a1 - a0), 0.0, 1.0)
	var p := _k0.lerp(_k1, u)
	p.y = _gy(p.x, p.z)
	var d := Vector2(_k1.x - _k0.x, _k1.z - _k0.z).normalized()
	walker.moving = t > a0 and t < a1
	walker.move_dir = d if walker.moving else Vector2.ZERO
	walker.pos = Vector2(p.x, p.z)
	if walker.moving:
		walker.bob += dt * 7.0
	# 서서 칸 쪽을 봄
	if t >= a1:
		var f: Vector3 = _cells[P_KEY] - _k1
		walker.yaw = atan2(-f.x, -f.z)
	else:
		walker.yaw = atan2(-d.x, -d.y)
	# 물꼬를 트는 몸짓: 허리를 숙이는 동작이 있는 모형은 그것을, 임시 모형은 반쯤 앉음
	if avatar.can_work():
		avatar.work = t > 11.3 and t < 12.45
	else:
		walker.sit_k = 0.55 * _win(t, 11.35, 12.6, 0.35, 0.45)
	avatar.visible = t > a0 - 0.2 and t < C5
	avatar.step(walker, p, dt, 0.0)


func _apply_props() -> void:
	for r in ripples:
		var mi: MeshInstance3D = r[0]
		var u := (t - float(r[1])) / 1.4
		var s := lerpf(0.1, 1.05, _ease(u * 1.2))
		mi.scale = Vector3(s, 0.15, s)
		(mi.material_override as StandardMaterial3D).albedo_color.a = 0.7 * _win(u, 0.0, 1.0, 0.15, 0.6)
		if u > 0.3 and not bool(r[3]) and world != null and world.terrain != null:
			r[3] = true
			var key: String = r[2]
			_changed.append(key)
			# 땅이 보는 놓은 것을 사본으로 바꿔 거기에만 물꼬를 적음(저장의 items 는 그대로)
			if not _items_copied:
				_items_copied = true
				world.terrain.items = world.terrain.items.duplicate(true)
			world.terrain.items[key] = {"watergate": true}
			world.update_cells(PackedStringArray([key]), {key: "paddy"})
	if straw != null:
		var u := clampf((t - float(straw.get_meta("t0"))) / 0.6, 0.0, 1.0)
		var s := 1.0 + 0.18 * sin(u * PI) if u < 1.0 else 1.0
		straw.scale = Vector3.ONE * maxf(0.01, _ease(u * 1.6) * s * STRAW_SCALE)


## 카메라: 컷마다 자리와 보는 곳. 컷 안에서는 천천히 밀고 따라감
func _apply_cam() -> void:
	if cam == null:
		return
	var from: Vector3
	var at: Vector3
	var fov := 50.0
	var c := _k1
	var P: Vector3 = _cells[P_KEY]
	var Q: Vector3 = _cells[Q_KEY]
	if t < C2:
		# 1 마른 풀 높이에서 빈 논 쪽으로 천천히 밀며 오름
		var u := _ease(t / C2)
		from = c + Vector3(-3.4, 0.0, 10.5).lerp(Vector3(-2.4, 0.0, 7.4), u)
		from.y = _gy(from.x, from.z) + lerpf(0.75, 1.6, u)
		at = c + Vector3(0.6, 1.25, -5.0)
		fov = 47.0
	elif t < 11.6:
		# 2 걸어 들어오는 지킴이를 옆에서 따라감
		var kp := avatar.position
		var d := Vector3(_k1.x - _k0.x, 0, _k1.z - _k0.z).normalized()
		var side := Vector3(-d.z, 0, d.x)
		if side.dot(Vector3(-1, 0, 1)) < 0.0:
			side = -side
		from = kp + side * 3.6 + d * 1.0
		from.y = kp.y + 1.25
		at = kp + Vector3(0, 0.8, 0) + d * 0.7
		fov = 44.0
	elif t < C3:
		# 2 뒤: 조금 높이 올라 세 칸이 바뀌는 것을 봄
		var u := _ease((t - 11.6) / 1.6)
		var kp := _k1
		var d := Vector3(_k1.x - _k0.x, 0, _k1.z - _k0.z).normalized()
		var side := Vector3(-d.z, 0, d.x)
		if side.dot(Vector3(-1, 0, 1)) < 0.0:
			side = -side
		var f0 := kp + side * 3.6 + d * 1.0 + Vector3(0, 1.25, 0)
		var mid: Vector3 = (Q + _cells[W_KEY]) * 0.5
		var f1 := mid + Vector3(0.6, 4.0, 5.6)
		from = f0.lerp(f1, u)
		at = (kp + Vector3(0, 0.8, 0)).lerp(mid + Vector3(0.6, 0.0, -1.2), u)
		fov = lerpf(44.0, 48.0, u)
	elif t < C3B:
		# 3 지킴이 뒤 낮은 자리에서 하늘을 보다가, 내려앉는 기러기를 따라 논으로 내려봄
		var u := _ease((t - C3) / (C3B - C3 - 0.3))
		from = _k1 + Vector3(1.7, 0.0, 3.0)
		from.y = _gy(from.x, from.z) + 0.95
		var sky := P + Vector3(-10.0, 6.5, -5.0)
		at = sky.lerp(P + Vector3(0, 0.25, 0), u)
		fov = lerpf(50.0, 44.0, u)
	elif t < C4 + 0.8:
		# 3 뒤: 물이 든 칸에 내려앉는 두루미를 낮게(앞에 기러기)
		var u := _ease((t - C3B) / (C4 - C3B))
		from = Q + Vector3(-2.7, 0.0, 2.6).lerp(Vector3(-2.2, 0.0, 2.1), u)
		from.y = _gy(from.x, from.z) + lerpf(0.8, 0.62, u)
		at = Q + Vector3(0.4, lerpf(1.9, 0.55, u), -0.4)
		fov = 41.0
	elif t < C5:
		return
	else:
		# 5 기러기 곁 낮은 자리에서 올라 가꾸는 화면의 자리에 닿음
		var u := _ease((t - C5) / (LEN - C5 - 0.2))
		var f0 := P + Vector3(-1.8, 0.0, 2.9)
		f0.y = _gy(f0.x, f0.z) + 0.6
		var a0 := P + Vector3(1.6, 0.35, -1.6)
		var start := Transform3D(Basis.looking_at(a0 - f0, Vector3.UP), f0)
		var q := start.basis.get_rotation_quaternion().slerp(_end_xf.basis.get_rotation_quaternion(), u)
		cam.global_transform = Transform3D(Basis(q), f0.lerp(_end_xf.origin, u))
		cam.fov = lerpf(48.0, _end_fov, u)
		return
	cam.global_transform = Transform3D(Basis.looking_at(at - from, Vector3.UP), from)
	# 폰 단계는 화각을 조금 좁혀 보이는 풀 조각을 줄임(들녘의 걷는 화면은 이미 폰 예산을 넘음. world/README.md "남은 예산")
	cam.fov = fov * (LITE_FOV if lite else 1.0)
