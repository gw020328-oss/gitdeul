class_name MusicPlayer
extends Node
## 배경 음악(GD-46, 12월 19일 규원이 정함. 나영이 맡음). 구역마다 곡 하나를 틀고, 구역이 바뀌면 FADE 초 동안 겹쳐 넘김.
## 자료: res://data/music.json(구역 id 마다 file, volume, title, artist, license, source). 곡 파일은 res://assets/audio/music/
## AudioRoot 가 _ready 에서 자식으로 붙임(audio.gd 의 한 줄). 버스 GdMusic(Gd 아래)으로 냄. 바람, 발소리, 울음은 건드리지 않음.
## 곡 파일이 없거나 경로가 비었으면 조용히 아무것도 안 틀음(오류 줄도 없음). 설정의 소리 끄기(Game.state.settings.sound)를 따름.
## 길잡이: audio/README.md 의 "배경 음악" 절

const BUS := &"GdMusic"
const PARENT_BUS := &"Gd"
## 겹쳐 넘기는 시간(초)
const FADE := 1.5
## 자료에 크기가 없을 때의 크기(0~1)
const DEFAULT_VOLUME := 0.3

## 자료 파일의 자리. 시험이 다른 파일로 바꿔 볼 수 있게 static var 로 둠
static var data_path := "res://data/music.json"

## 지금 곡의 구역(곡이 없는 구역이어도 기억함)
var zone := ""
## 설정의 소리 켜기. 꺼져 있으면 아무것도 틀지 않음
var enabled := true
## 구역 id 마다 자료 한 줄
var data: Dictionary = {}

var _in: AudioStreamPlayer      # 지금 곡(커지는 쪽)
var _out: AudioStreamPlayer     # 앞 곡(작아지는 쪽)
var _target := 0.0              # 지금 곡이 다다를 크기
var _out_from := 0.0            # 앞 곡이 작아지기 시작한 크기


func _init() -> void:
	name = "Music"


func _ready() -> void:
	_make_bus()
	data = load_data()
	_in = _player("MusicA")
	_out = _player("MusicB")


func _process(dt: float) -> void:
	step(dt)


## 한 장면: 설정을 읽고, 구역이 바뀌었으면 곡을 바꾸고, 넘김을 조금 나아감. 시험이 dt 를 넣어 바로 부름
func step(dt: float) -> void:
	_sync_setting()
	var z := str(Game.state.get("zone", ""))
	if z != zone:
		play_zone(z)
	_fade(dt)


## 그 구역의 곡으로 넘김. 지금 곡은 작아지는 쪽이 되고, 새 곡은 0 에서 커짐
func play_zone(z: String) -> void:
	zone = z
	var old := _in
	_in = _out
	_out = old
	_out_from = _out.volume_linear
	var e := entry(z)
	_in.stop()
	_in.stream = load_stream(str(e.get("file", "")))
	_in.volume_linear = 0.0
	_target = clampf(float(e.get("volume", DEFAULT_VOLUME)), 0.0, 1.0)
	if _in.stream != null and enabled:
		_in.play()
	# 나영: 넘김 다듬기. 걷기와 가꾸기, 밤과 낮, 방 안에서 크기를 달리하려면 여기와 _fade 에서


## 지금 틀고 있는 곡(없거나 꺼져 있으면 null). 시험과 디버그가 봄
func current() -> AudioStream:
	return _in.stream if enabled and _in.playing else null


## 그 구역의 자료 한 줄. 없으면 빈 사전
func entry(z: String) -> Dictionary:
	var e = data.get(z, {})
	return e if e is Dictionary else {}


## 넘김: 새 곡은 FADE 초에 걸쳐 커지고, 앞 곡은 FADE 초에 걸쳐 작아진 뒤 멈춤
func _fade(dt: float) -> void:
	if not enabled:
		return
	_in.volume_linear = move_toward(_in.volume_linear, _target, dt * maxf(_target, 0.01) / FADE)
	if _out.playing:
		_out.volume_linear = move_toward(_out.volume_linear, 0.0, dt * maxf(_out_from, 0.01) / FADE)
		if _out.volume_linear <= 0.0:
			_out.stop()


## 설정의 소리 끄기를 따름. 끄면 버스를 소거하고 두 곡을 멈춰 둠. 다시 켜면 이어서 틂
func _sync_setting() -> void:
	var on := Num.truthy(Game.state.get("settings", {}).get("sound", true))
	if on == enabled:
		return
	enabled = on
	AudioServer.set_bus_mute(AudioServer.get_bus_index(BUS), not on)
	for p in [_in, _out]:
		p.stream_paused = not on
	if on and _in.stream != null and not _in.playing:
		_in.play()


## 곡 하나를 틀 플레이어. 곡이 끝나면 처음부터 다시(지금 곡일 때만)
func _player(n: String) -> AudioStreamPlayer:
	var p := AudioStreamPlayer.new()
	p.name = n
	p.bus = BUS
	p.volume_linear = 0.0
	add_child(p)
	p.finished.connect(func():
		if p == _in and enabled and p.stream != null:
			p.play())
	return p


## 버스 GdMusic 을 만듦(이미 있으면 그대로). Gd 아래로 보냄. Gd 가 없으면(이 노드만 따로 돌 때) Master 로
func _make_bus() -> void:
	if AudioServer.get_bus_index(BUS) < 0:
		AudioServer.add_bus()
		AudioServer.set_bus_name(AudioServer.bus_count - 1, BUS)
	var to := PARENT_BUS if AudioServer.get_bus_index(PARENT_BUS) >= 0 else &"Master"
	AudioServer.set_bus_send(AudioServer.get_bus_index(BUS), to)
	AudioServer.set_bus_mute(AudioServer.get_bus_index(BUS), false)


## 곡 파일 하나를 읽음. 경로가 비었거나 파일이 없으면 null(오류 줄을 내지 않음)
static func load_stream(path: String) -> AudioStream:
	if path == "":
		return null
	if ResourceLoader.exists(path):                 # 가져오기(--import)를 한 곡
		var r = load(path)
		return r if r is AudioStream else null
	if not FileAccess.file_exists(path):            # 없는 파일
		return null
	match path.get_extension().to_lower():          # 가져오기 전의 파일(시험이 user:// 에 만든 소리 등)
		"ogg":
			return AudioStreamOggVorbis.load_from_file(path)
		"wav":
			return AudioStreamWAV.load_from_file(path)
	return null


## 자료 파일 전체(구역 id 마다 한 줄). 없거나 비었거나 깨졌으면 빈 사전
static func load_data() -> Dictionary:
	if not FileAccess.file_exists(data_path):
		return {}
	var d = Num.parse_json(FileAccess.get_file_as_string(data_path))
	if not (d is Dictionary):
		return {}
	var z = d.get("zones", {})
	return z if z is Dictionary else {}
