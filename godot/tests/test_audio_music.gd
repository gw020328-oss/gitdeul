extends TestCase
## 배경 음악 뼈대(GD-46, audio/music.gd). 자료가 비어도 게임이 뜨고, 없는 파일을 가리켜도 오류가 없고,
## 소리 끄기를 따르고, 구역이 바뀌면 곡이 바뀜(1.5초 겹쳐 넘김). 곡 파일 대신 짧은 소리를 코드로 만들어 씀.

const DT := 1.0 / 30.0
const DATA := "user://test_music.json"
const WAV_A := "user://test_music_a.wav"
const WAV_B := "user://test_music_b.wav"

var _path0 := ""
var _zone0 := ""
var _sound0: Variant = true


## 0.5초짜리 소리 하나(주파수 hz)를 user:// 에 wav 로 씀
func _wav(path: String, hz: float) -> void:
	var rate := 22050
	var data := PackedByteArray()
	data.resize(rate)                         # 0.5초 x 16비트 = 표본 하나에 2바이트
	for i in rate / 2:
		data.encode_s16(i * 2, int(sin(TAU * hz * i / rate) * 8000.0))
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = rate
	w.data = data
	w.save_to_wav(path)


func _data(zones: Dictionary) -> void:
	var f := FileAccess.open(DATA, FileAccess.WRITE)
	f.store_string(JSON.stringify({"zones": zones}))
	f.close()
	MusicPlayer.data_path = DATA


func _begin() -> void:
	Game.new_game("", "")
	_path0 = MusicPlayer.data_path
	_zone0 = str(Game.state.get("zone", "field"))
	_sound0 = Game.state.get("settings", {}).get("sound", true)
	Game.state.zone = "field"
	Game.state.settings.sound = true


func _end() -> void:
	MusicPlayer.data_path = _path0
	Game.state.zone = _zone0
	Game.state.settings.sound = _sound0
	for p in [DATA, WAV_A, WAV_B]:
		if FileAccess.file_exists(p):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(p))


func _music() -> MusicPlayer:
	var m := MusicPlayer.new()
	add_node(m)
	return m


func _steps(m: MusicPlayer, seconds: float) -> void:
	for i in int(seconds / DT):
		m.step(DT)


func test_자료가_비어도_게임이_뜸() -> bool:
	_begin()
	var f := FileAccess.open(DATA, FileAccess.WRITE)
	f.store_string("")
	f.close()
	MusicPlayer.data_path = DATA
	eq(MusicPlayer.load_data().size(), 0, "빈 파일은 빈 자료")
	var main := add_node((load("res://main.tscn") as PackedScene).instantiate())
	await frames(3)
	var mu: MusicPlayer = main.find_child("Music", true, false)
	ok(mu != null and mu.get_parent() is AudioRoot, "소리 노드 아래에 배경 음악")
	ok(mu != null and mu.current() == null, "곡이 없으면 아무것도 안 틂")
	ok(AudioServer.get_bus_index(MusicPlayer.BUS) >= 0, "GdMusic 버스")
	eq(AudioServer.get_bus_send(AudioServer.get_bus_index(MusicPlayer.BUS)), AudioRoot.MASTER_BUS, "Gd 아래로 보냄")
	var au: AudioRoot = main.find_child("Audio", true, false)
	ok(au != null and au.get_node_or_null("Wind") != null, "바람은 그대로")
	main.queue_free()
	await frames(2)
	_end()
	return true


func test_지금_자료는_네_구역마다_곡이_있음() -> bool:
	var d := MusicPlayer.load_data()
	for z in ["field", "stream", "forest", "coast"]:
		ok(d.has(z), "구역 줄 " + z)
		var e: Dictionary = d.get(z, {})
		var file := str(e.get("file", ""))
		ok(file.begins_with("res://assets/audio/music/" + z + "_") and file.ends_with(".ogg"), z + ": 곡 자리와 이름 규칙")
		ok(MusicPlayer.load_stream(file) is AudioStreamOggVorbis, z + ": 곡이 ogg 로 읽힘")
		for k in ["title", "artist", "license", "source"]:
			ok(str(e.get(k, "")) != "", z + ": " + k + " 칸이 참")
		ok(str(e.get("license", "")) in ["CC0", "CC BY 3.0", "CC BY 4.0"], z + ": 이용 허락은 CC0 나 CC BY")
	return true


func test_없는_파일을_가리켜도_오류가_없음() -> bool:
	_begin()
	_data({"field": {"file": "res://assets/audio/music/없는_곡.ogg", "volume": 0.5}, "stream": {"file": "user://없는_곡.wav"}})
	eq(MusicPlayer.load_stream("res://assets/audio/music/없는_곡.ogg"), null, "없는 곡은 null")
	var m := _music()
	_steps(m, 0.5)
	eq(m.zone, "field", "구역은 기억")
	eq(m.current(), null, "틀지 않음")
	Game.state.zone = "stream"
	_steps(m, 0.5)
	eq(m.current(), null, "냇가도 틀지 않음")
	_end()
	return true


func test_구역이_바뀌면_곡이_바뀜() -> bool:
	_begin()
	_wav(WAV_A, 440.0)
	_wav(WAV_B, 660.0)
	_data({"field": {"file": WAV_A, "volume": 0.5}, "stream": {"file": WAV_B, "volume": 0.4}})
	var m := _music()
	m.step(DT)
	var a: AudioStream = m.current()
	ok(a is AudioStreamWAV, "들녘의 곡을 틂")
	_steps(m, MusicPlayer.FADE + 0.2)
	near(m._in.volume_linear, 0.5, 1e-3, "1.5초 뒤 자료의 크기")
	Game.state.zone = "stream"
	m.step(DT)
	var b: AudioStream = m.current()
	ok(b != null and b != a, "냇가의 곡으로 바뀜")
	ok(m._out.playing and m._out.stream == a, "앞 곡은 잠시 겹쳐 남")
	_steps(m, MusicPlayer.FADE * 0.5)
	ok(m._out.playing and m._out.volume_linear > 0.0 and m._out.volume_linear < 0.5, "겹치는 동안 앞 곡은 작아짐")
	ok(m._in.volume_linear > 0.0 and m._in.volume_linear < 0.4, "새 곡은 커짐")
	_steps(m, MusicPlayer.FADE)
	ok(not m._out.playing, "넘김이 끝나면 앞 곡은 멈춤")
	near(m._in.volume_linear, 0.4, 1e-3, "새 곡의 크기")
	Game.state.zone = "forest"
	_steps(m, MusicPlayer.FADE + 0.2)
	eq(m.current(), null, "자료에 없는 구역은 조용함")
	_end()
	return true


func test_소리_끄기를_따름() -> bool:
	_begin()
	_wav(WAV_A, 440.0)
	_data({"field": {"file": WAV_A, "volume": 0.5}})
	Game.state.settings.sound = false
	var m := _music()
	_steps(m, 0.5)
	eq(m.current(), null, "끈 채로 시작하면 틀지 않음")
	ok(AudioServer.is_bus_mute(AudioServer.get_bus_index(MusicPlayer.BUS)), "버스 소거")
	Game.state.settings.sound = true
	m.step(DT)
	ok(m.current() != null, "켜면 틂")
	ok(not AudioServer.is_bus_mute(AudioServer.get_bus_index(MusicPlayer.BUS)), "버스 소거를 풂")
	Game.state.settings.sound = false
	m.step(DT)
	eq(m.current(), null, "끄면 멈춤")
	_end()
	return true
