class_name AudioRoot
extends Node
## 소리(웹 판 audio.js). main.tscn 에 Actors 다음에 놓음(바라는 줄은 audio/README.md).
##
## 바탕 바람은 늘 돌고(걸을 때 더 크고 가꿀 때 작음), 걸을 때 발소리가 나고, 두루미가 경계하면 이웃의 자리에서 울고(3D),
## 와 있는 이웃 가운데 하나가 가끔 울고(CallBook), 밤에 소쩍새가 울고, 칸을 바꿀 때 톡 소리, 사진을 찍으면 찰칵. 설정의 소리 끄기를 따름.
## 소리는 시작할 때 한 번 만들어 두고(SoundBank) 틀기만 함. 파일은 배경 음악(MusicPlayer)과 이웃의 울음(CallBook, data/calls.json)만 씀.
## 버스는 실행 중에 만듦(project.godot 은 고치지 않음): Gd(전체, 0.9) <- GdWind(바람, 저역 필터), GdSfx(그 밖).

const U := ActorCfg.U
const MASTER_BUS := &"Gd"
const WIND_BUS := &"GdWind"
const SFX_BUS := &"GdSfx"
const MASTER_VOLUME := 0.9
const SFX_POOL := 6
const CALL_POOL := 2
const LOG_MAX := 64
## 두루미가 5초 안에 또 울지 않음
const CALL_GAP := 5.0
## 가끔 우는 두루미의 크기와 경계할 때의 크기(합성음). 녹음을 쓰면 표의 크기에 같은 비율을 곱함
const CRANE_VOL := 0.28
const CRANE_ALERT_VOL := 0.5
const HOOT_VOL := 0.22
## 한 이웃의 울음이 끝나고 다른 이웃이 울기까지(초). 여럿이 한꺼번에 울지 않게
const CALL_REST := 2.0

var bank: SoundBank
## 이웃의 울음소리 표와 녹음
var calls: CallBook
## 설정 `Game.state.settings.sound`. 꺼져 있으면 아무것도 틀지 않음
var enabled := true
## 틀었다고 적어 둔 것(시험이 봄). 가장 최근 LOG_MAX 개
var played: Array[Dictionary] = []
var wind_gain := 0.0
var wind_cutoff := 300.0

var _wind: AudioStreamPlayer
var _sfx: Array[AudioStreamPlayer] = []
var _calls: Array[AudioStreamPlayer3D] = []
var _sfx_i := 0
var _call_i := 0
var _lowpass: AudioEffectLowPassFilter
var _clock := 0.0
var _step := 0
var _last_call := -99.0
var _busy_until := -99.0  # 지금 울음이 끝나고 조금 쉰 때
var _next_call := 14.0
var _next_hoot := 4.0
var _rng := RandomNumberGenerator.new()
var _walk: Node = null
var _actors: Node = null
var _world: Node = null


func _ready() -> void:
	add_to_group("audio_root")
	_rng.seed = 424242
	bank = SoundBank.new()
	calls = CallBook.new()
	_make_buses()
	add_child(MusicPlayer.new())   # 배경 음악(GD-46, music.gd). 버스 GdMusic 을 Gd 아래에 만듦
	_make_players()
	Bus.land.connect(_on_land)
	Bus.photo.connect(_on_photo)
	_sync_setting()


## 버스를 실행 중에 만듦. 이미 있으면 그대로 씀
func _make_buses() -> void:
	for n in [MASTER_BUS, WIND_BUS, SFX_BUS]:
		if AudioServer.get_bus_index(n) < 0:
			AudioServer.add_bus()
			AudioServer.set_bus_name(AudioServer.bus_count - 1, n)
	AudioServer.set_bus_send(AudioServer.get_bus_index(MASTER_BUS), &"Master")
	AudioServer.set_bus_volume_linear(AudioServer.get_bus_index(MASTER_BUS), MASTER_VOLUME)
	for n in [WIND_BUS, SFX_BUS]:
		AudioServer.set_bus_send(AudioServer.get_bus_index(n), MASTER_BUS)
	var wi := AudioServer.get_bus_index(WIND_BUS)
	if AudioServer.get_bus_effect_count(wi) == 0:
		var lp := AudioEffectLowPassFilter.new()
		lp.cutoff_hz = 400.0  # 웹 판 처음 값
		lp.resonance = 0.2  # 웹 판 Q 0.4 (낮은 울림)
		lp.db = AudioEffectFilter.FILTER_12DB
		AudioServer.add_bus_effect(wi, lp)
	_lowpass = AudioServer.get_bus_effect(wi, 0) as AudioEffectLowPassFilter


func _make_players() -> void:
	_wind = AudioStreamPlayer.new()
	_wind.name = "Wind"
	_wind.bus = WIND_BUS
	_wind.stream = bank.stream("wind")
	_wind.volume_linear = 0.0
	add_child(_wind)
	_wind.play()
	for i in SFX_POOL:
		var p := AudioStreamPlayer.new()
		p.name = "Sfx%d" % i
		p.bus = SFX_BUS
		add_child(p)
		_sfx.append(p)
	for i in CALL_POOL:
		var p3 := AudioStreamPlayer3D.new()
		p3.name = "Call%d" % i
		p3.bus = SFX_BUS
		p3.attenuation_model = AudioStreamPlayer3D.ATTENUATION_INVERSE_DISTANCE
		p3.unit_size = 1.5 * U  # 웹 판 refDistance 1.5 땅 단위
		p3.max_distance = 150.0
		add_child(p3)
		_calls.append(p3)


# ---------------------------------------------------------------- 설정

## 설정의 소리 켜기와 끄기를 읽음. 설정 창이 값을 바로 바꾸고 알림이 없어서 장면마다 봄
func _sync_setting() -> void:
	var on := Num.truthy(Game.state.get("settings", {}).get("sound", true))
	if on == enabled and AudioServer.is_bus_mute(AudioServer.get_bus_index(MASTER_BUS)) == (not on):
		return
	enabled = on
	AudioServer.set_bus_mute(AudioServer.get_bus_index(MASTER_BUS), not on)
	if _wind != null:
		_wind.stream_paused = not on


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("toggle_sound"):
		var s: Dictionary = Game.state.settings
		s.sound = not Num.truthy(s.get("sound", true))
		Game.store.save()
		_sync_setting()
		Bus.toast.emit("소리를 켰어요" if enabled else "소리를 껐어요", "", 0)
		get_viewport().set_input_as_handled()


# ---------------------------------------------------------------- 틀기

func _log(entry: Dictionary) -> void:
	played.append(entry)
	if played.size() > LOG_MAX:
		played.pop_front()


func _play(sound_name: String, vol: float = 1.0, pitch: float = 1.0) -> void:
	if not enabled:
		return
	_log({"name": sound_name, "vol": vol})
	var p := _sfx[_sfx_i]
	_sfx_i = (_sfx_i + 1) % _sfx.size()
	p.stream = bank.stream(sound_name)
	p.volume_linear = vol
	p.pitch_scale = pitch
	p.play()


func footstep(wet: bool, snow: float, splash: bool = false) -> void:
	_play(SoundBank.foot_name(wet, snow, _rng.randi() % SoundBank.FOOT_VARIANTS, splash), 1.0, _rng.randf_range(0.95, 1.05))


## 칸을 바꿀 때 톡
func tick() -> void:
	_play("tick")


## 사진을 찍을 때 찰칵
func shutter() -> void:
	_play("shutter")


## 이웃 sp 의 울음을 그 자리에서 틂. 녹음을 쓰는 종이면 녹음, 아니면 합성음(synth). 둘 다 없으면 아무것도 안 함
func _play_call(sp: String, pos: Vector3, vol: float) -> void:
	var synth := str(CallBook.SYNTH.get(sp, ""))
	var st: AudioStream = calls.streams[sp] if calls.has(sp) else bank.stream(synth)
	if st == null:
		return
	_log({"name": synth if synth != "" else sp, "vol": vol, "pos": pos, "rec": calls.has(sp)})
	calls.mark(sp, _clock)
	_busy_until = _clock + st.get_length() + CALL_REST
	var p := _calls[_call_i]
	_call_i = (_call_i + 1) % _calls.size()
	p.stream = st
	p.volume_linear = vol
	p.global_position = pos
	p.play()


## 두루미 울음. 이웃의 자리에서 남. 5초 안에 또 부르면 하지 않음. 울었으면 참
func crane_call(pos: Vector3, vol: float) -> bool:
	if not enabled or _clock - _last_call < CALL_GAP:
		return false
	_last_call = _clock
	_play_call("crane", pos, vol * (calls.volume("crane") / CRANE_VOL if calls.has("crane") else 1.0))
	return true


func hoot(pos: Vector3, vol: float) -> void:
	if enabled:
		_play_call("scopsowl", pos, vol * (calls.volume("scopsowl") / HOOT_VOL if calls.has("scopsowl") else 1.0))


# ---------------------------------------------------------------- 알림

func _on_land(_zone_id: String, keys: PackedStringArray, all: bool) -> void:
	# 가꾸는 화면에서 칸을 바꿨을 때만(새 판을 열 때 all 이 참이고 keys 가 빔)
	if not all and keys.size() > 0 and Game.mode == Game.MODE_TEND:
		tick()


func _on_photo(_info: Dictionary) -> void:
	shutter()


func _on_alerted(sp_id: String, pos: Vector3) -> void:
	if sp_id == "crane":
		crane_call(pos + Vector3(0.0, 0.8 * U, 0.0), CRANE_ALERT_VOL)


# ---------------------------------------------------------------- 장면마다

func _process(dt: float) -> void:
	_sync_setting()
	if _actors == null or not is_instance_valid(_actors):
		_actors = get_tree().get_first_node_in_group("actors_root")
		if _actors != null and not _actors.alerted.is_connected(_on_alerted):
			_actors.alerted.connect(_on_alerted)
	var ctx := {"walking": false}
	var w := _walk_node()
	if w != null and Game.mode == Game.MODE_WALK and w.settled and not _in_room():
		ctx = {"walking": true, "moving": w.moving, "bob": w.bob, "pos": w.pos,
			"quiet": Game.sim != null and Game.sim.paused,  # 창이 떠 있음(ui.modal_open)
			"look": w.look_sp if w.binoc else ""}
	update(dt, ctx)


## 한 장면. 웹 판 AU.frame(dt, walking, moving, bob, pos, ...). ctx: walking, moving, bob, pos(Vector2, m), wet, snow(없으면 땅에서 읽음),
## quiet(창이 떠 있어 이웃이 울지 않음), look(쌍안경으로 보는 종)
func update(dt: float, ctx: Dictionary) -> void:
	_clock += dt
	var walking := bool(ctx.get("walking", false))
	var gust := 0.5 + 0.5 * sin(_clock * 0.23) * sin(_clock * 0.071 + 1.0)
	var k := 1.0 - exp(-dt / 0.6)  # 웹 판 setTargetAtTime(…, 시간 상수 0.6초)
	wind_gain += ((0.1 if walking else 0.04) + 0.11 * gust * (1.0 if walking else 0.4) - wind_gain) * k
	wind_cutoff += (300.0 + 420.0 * gust - wind_cutoff) * k
	if _wind != null:
		_wind.volume_linear = wind_gain / bank.wind_scale
	if _lowpass != null:
		_lowpass.cutoff_hz = wind_cutoff
	if not walking:
		return
	# 발소리: 걸음 하나(bob 가 π 를 넘을 때)마다
	var st := floori(float(ctx.get("bob", 0.0)) / PI)
	var pos: Vector2 = ctx.get("pos", Vector2.ZERO)
	if bool(ctx.get("moving", false)) and st != _step:
		_step = st
		var wet: bool = ctx.get("wet", _ground_wet(pos))
		var snow: float = ctx.get("snow", _ground_snow(pos))
		footstep(wet, snow, wet and bool(ctx.get("stream", _in_stream())))
	if bool(ctx.get("quiet", false)):
		return
	_next_hoot -= dt
	if _next_hoot <= 0.0:
		_next_hoot = 6.0 + _rng.randf() * 7.0
		_maybe_hoot()
	_next_call -= dt
	if _next_call <= 0.0:
		if _clock < _busy_until:
			_next_call = 1.0  # 다른 울음이 아직 안 끝남. 조금 뒤에
		else:
			_next_call = 28.0 + _rng.randf() * 30.0
			_maybe_call(str(ctx.get("look", "")))


## 밤에 소쩍새가 있는 칸에서 울음
func _maybe_hoot() -> void:
	if Game.sim == null or Game.sim.phase().id != "night" or _clock < _busy_until:
		return
	var zs: Dictionary = Game.state.get("z", {})
	var Z: Dictionary = zs.get(String(Game.state.get("zone", "")), {})
	var h: Variant = Z.get("here", {}).get("scopsowl")
	if h is Dictionary:
		var c := WorldHex.center_k(String(h.cell)) * U
		hoot(Vector3(c.x, 1.0 * U, c.y), HOOT_VOL)


## 와 있는 이웃 가운데 가만한(놀라지 않은) 하나가 가끔 욺
func _maybe_call(look_sp: String) -> void:
	if not enabled or Game.sim == null or _actors == null or not is_instance_valid(_actors):
		return
	var a: Node3D = calls.pick(_actors.list, Game.sim.phase().id, _clock, look_sp, _rng)
	if a == null:
		return
	if a.sp == "crane":
		crane_call(a.global_position + Vector3(0.0, 0.8 * U, 0.0), CRANE_VOL)
	else:
		_play_call(a.sp, a.global_position + Vector3(0.0, maxf(0.2, a.size * 0.6), 0.0), calls.volume(a.sp))


func _walk_node() -> Node:
	if _walk == null or not is_instance_valid(_walk):
		_walk = get_tree().get_first_node_in_group("walk_mode")
	return _walk


func _in_room() -> bool:
	var room := get_node_or_null("/root/Main/Room")
	return room is Node3D and (room as Node3D).visible


func _world_node() -> Node:
	if _world == null or not is_instance_valid(_world):
		_world = get_node_or_null("/root/Main/World")
		var p := get_parent()
		while _world == null and p != null:
			_world = p.get_node_or_null("World")
			p = p.get_parent()
	return _world


## 서 있는 자리가 물인가(얕은 물을 걸을 때). 웹 판 sample < WL
func _ground_wet(pos: Vector2) -> bool:
	var w := _world_node()
	if w == null or Game.content == null:
		return false
	# 냇가는 물가의 젖은 돌과 여울 가장자리까지 물로 셈(3cm)
	var edge := 0.03 if _in_stream() else 0.0
	return w.height_at(pos.x, pos.y) < Game.content.vis_wl() * U + edge


## 봄 냇가인가(냇가의 물은 물을 가르는 발소리)
func _in_stream() -> bool:
	var w := _world_node()
	return w != null and str(w.get("zone_id")) == "stream"


func _ground_snow(pos: Vector2) -> float:
	var w := _world_node()
	return float(w.snow_at(pos.x, pos.y)) if w != null else 0.0
