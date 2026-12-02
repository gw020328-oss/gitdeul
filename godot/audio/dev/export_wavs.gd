extends SceneTree
## 만든 소리를 wav 로 내놓음(G6). 사람이 귀로 들어 보려는 것. 화면도 소리도 없이 돎(파일만 씀).
##   godot --headless --path godot --script res://audio/dev/export_wavs.gd -- --out=/절대/자리/폴더
## 게임이 트는 크기를 그대로 따름(전체 0.9, 바람은 걸을 때 약 0.15, 가꿀 때 약 0.06). 바람 파일이 조용한 것이 정상임.

const RATE := Synth.RATE


func _initialize() -> void:
	var out := ""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out = a.substr(6)
	if out == "":
		printerr("--out=<폴더> 가 필요함")
		quit(1)
		return
	DirAccess.make_dir_recursive_absolute(out)
	var bank := SoundBank.new()
	var master := 0.9
	# 바람: 반복 소리(3.8초)를 저역 필터(웹 판 처음 값 400Hz 근처)에 넣고 걸을 때와 가꿀 때의 크기로
	var wind_raw := _scaled(bank.samples["wind"].data, 1.0 / bank.wind_scale)
	var wind32 := _upsample(wind_raw, Synth.WIND_RATE, RATE)
	var wind_walk := _scaled(Synth.biquad(_repeat(wind32, 3), "lowpass", 450.0, 0.4, RATE), 0.15 * master)
	var wind_tend := _scaled(Synth.biquad(_repeat(wind32, 3), "lowpass", 450.0, 0.4, RATE), 0.06 * master)
	_save(out, "바람_걸을때", wind_walk)
	_save(out, "바람_가꿀때", wind_tend)
	# 발소리: 걷는 빠르기(0.45초마다) 여섯 걸음
	for pair in [["마른땅", "dry"], ["눈", "snow"], ["물", "wet"]]:
		var seq := PackedFloat32Array()
		for i in 6:
			seq = Synth.mix_into(seq, _scaled(bank.samples["foot_%s_%d" % [pair[1], i % 3]].data, master), i * 0.45)
		_save(out, "발소리_" + pair[0], seq)
	_save(out, "두루미_울음", _scaled(bank.samples["crane"].data, 0.5 * master))
	_save(out, "두루미_울음_가끔", _scaled(bank.samples["crane"].data, 0.28 * master))
	_save(out, "소쩍새", _scaled(bank.samples["hoot"].data, 0.22 * master))
	_save(out, "칸_바꿀때_톡", _scaled(bank.samples["tick"].data, master))
	_save(out, "사진_찰칵", _scaled(bank.samples["shutter"].data, master))
	# 장면 한 토막(20초): 바람이 깔리고, 걷다가(마른땅 10걸음, 눈 10걸음), 6초에 두루미가 경계하며 울고, 15초에 소쩍새
	var scene := _scaled(Synth.biquad(_repeat(wind32, 6), "lowpass", 450.0, 0.4, RATE), 0.15 * master)
	for i in 20:
		var kind := "dry" if i < 10 else "snow"
		scene = Synth.mix_into(scene, _scaled(bank.samples["foot_%s_%d" % [kind, i % 3]].data, master), 1.0 + i * 0.45)
	scene = Synth.mix_into(scene, _scaled(bank.samples["crane"].data, 0.5 * master), 6.0)
	scene = Synth.mix_into(scene, _scaled(bank.samples["hoot"].data, 0.22 * master), 15.0)
	scene.resize(RATE * 20)
	_save(out, "장면_걸으며_두루미_울음", scene)
	print("소리 %d개를 %s 에 썼음 (만드는 데 %.0f ms)" % [13, out, bank.build_ms])
	quit(0)


func _scaled(x: PackedFloat32Array, k: float) -> PackedFloat32Array:
	var y := PackedFloat32Array()
	y.resize(x.size())
	for i in x.size():
		y[i] = x[i] * k
	return y


func _repeat(x: PackedFloat32Array, n: int) -> PackedFloat32Array:
	var y := PackedFloat32Array()
	for i in n:
		y.append_array(x)
	return y


## 선으로 이은 표본 속도 올리기
func _upsample(x: PackedFloat32Array, from_rate: int, to_rate: int) -> PackedFloat32Array:
	var n := int(float(x.size()) * to_rate / from_rate)
	var y := PackedFloat32Array()
	y.resize(n)
	for i in n:
		var p := float(i) * from_rate / to_rate
		var j := int(p)
		var u := p - j
		y[i] = lerpf(x[j % x.size()], x[(j + 1) % x.size()], u)
	return y


func _save(dir: String, file: String, x: PackedFloat32Array) -> void:
	# 큰 사본: 가장 큰 값이 0.8 이 되게 키움(게임이 트는 크기가 작아 그대로는 잘 안 들릴 때)
	var loud_dir := dir.path_join("크게")
	DirAccess.make_dir_recursive_absolute(loud_dir)
	var q := Synth.peak(x)
	Synth.to_wav(_scaled(x, 0.8 / q if q > 0.0 else 1.0), RATE).save_to_wav(loud_dir.path_join(file + ".wav"))
	var p := Synth.peak(x)
	if p > 1.0:
		printerr("깨짐: %s (가장 큰 값 %.2f)" % [file, p])
	var err := Synth.to_wav(x, RATE).save_to_wav(dir.path_join(file + ".wav"))
	print("%s.wav  %.2f초  가장 큰 값 %.3f  %s" % [file, float(x.size()) / RATE, p, "" if err == OK else error_string(err)])
