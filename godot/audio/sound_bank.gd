class_name SoundBank
extends RefCounted
## 게임이 트는 소리 모음(G6). 웹 판 audio.js 의 소리를 시작할 때 한 번 만들어 둠(Synth).
## 소리 파일을 내려받거나 쓰지 않음. 이름과 뜻은 audio/README.md 의 표.

const FOOT_KINDS := ["dry", "snow", "wet", "splash"]
const FOOT_VARIANTS := 3

## 이름 -> AudioStreamWAV
var streams: Dictionary = {}
## 이름 -> 샘플(내보내기와 시험이 길이와 가장 큰 값을 봄)
var samples: Dictionary = {}
## 바람 표본에 곱한 값(1 을 넘지 않게 줄임). 틀 때 소리 크기를 이 값으로 나눠 웹 판과 같은 크기로 맞춤
var wind_scale := 1.0
## 만드는 데 걸린 ms
var build_ms := 0.0


func _init() -> void:
	var t0 := Time.get_ticks_usec()
	var rng := RandomNumberGenerator.new()
	rng.seed = 20261203
	# 짧은 소리가 가져다 쓰는 잡음(웹 판 AU.noise). 바람은 낮은 소리만이라 표본 수를 절반으로 따로 만듦
	var noise := Synth.pink_noise(Synth.RATE, 4.0, 11, false)
	var wind := Synth.pink_noise(Synth.WIND_RATE, 4.0, 7, true)
	var wp := Synth.peak(wind)
	if wp > 0.9:
		wind_scale = 0.9 / wp
		for i in wind.size():
			wind[i] *= wind_scale
	_add("wind", wind, Synth.WIND_RATE, true)
	for kind in FOOT_KINDS:
		for v in FOOT_VARIANTS:
			_add("foot_%s_%d" % [kind, v], _footstep(noise, kind, rng), Synth.RATE)
	_add("tick", Synth.burst(noise, rng.randf() * 3.0, 900.0, 1.2, 0.08, 0.18), Synth.RATE)
	var shut := Synth.burst(noise, rng.randf() * 3.0, 3200.0, 1.4, 0.035, 0.22, "highpass")
	_add("shutter", Synth.mix_into(shut, Synth.burst(noise, rng.randf() * 3.0, 1700.0, 1.2, 0.06, 0.2), 0.075), Synth.RATE)
	_add("crane", Synth.crane_call(), Synth.RATE)
	_add("hoot", Synth.hoot(), Synth.RATE)
	build_ms = float(Time.get_ticks_usec() - t0) / 1000.0


func _add(sound_name: String, x: PackedFloat32Array, rate: int, loop: bool = false) -> void:
	samples[sound_name] = {"data": x, "rate": rate}
	streams[sound_name] = Synth.to_wav(x, rate, loop)


## 발소리: 웹 판 footstep(wet, snow). 물 위(wet)는 낮고 길게, 눈(snow)은 바삭하게, 마른땅은 짧게
func _footstep(noise: PackedFloat32Array, kind: String, rng: RandomNumberGenerator) -> PackedFloat32Array:
	var a: PackedFloat32Array
	var b: PackedFloat32Array
	match kind:
		"wet":
			a = Synth.burst(noise, rng.randf() * 3.0, 520.0, 0.8, 0.34, 0.5)
			b = Synth.burst(noise, rng.randf() * 3.0, 2600.0, 0.9, 0.2, 0.14, "highpass")
		"snow":
			a = Synth.burst(noise, rng.randf() * 3.0, 1500.0, 1.1, 0.15, 0.42)
			b = Synth.burst(noise, rng.randf() * 3.0, 4200.0, 1.4, 0.07, 0.13)
		"splash":
			# 냇가의 여울과 얕은 물(4차 회의, 나영: 딱딱한 소리 말고 물소리로). 물을 가르는 쉬익 + 낮은 출렁임 + 튀는 물방울
			a = Synth.mix_into(Synth.burst(noise, rng.randf() * 3.0, 1300.0, 0.7, 0.24, 0.3), Synth.burst(noise, rng.randf() * 3.0, 340.0, 0.9, 0.3, 0.26), 0.02)
			b = PackedFloat32Array()
			for k in 3:
				var f0 := rng.randf_range(700.0, 1100.0)
				b = Synth.mix_into(b, Synth.drop(f0, f0 * rng.randf_range(1.5, 2.1), rng.randf_range(0.04, 0.07), 0.07), 0.05 + 0.045 * k + rng.randf() * 0.02)
		_:
			a = Synth.burst(noise, rng.randf() * 3.0, 700.0, 0.9, 0.1, 0.3)
			b = Synth.burst(noise, rng.randf() * 3.0, 2600.0, 1.5, 0.05, 0.07)
	return Synth.mix_into(a, b, 0.0)


func stream(sound_name: String) -> AudioStreamWAV:
	return streams.get(sound_name)


## 이름 목록
func names() -> PackedStringArray:
	return PackedStringArray(streams.keys())


## 길이(초)
func seconds(sound_name: String) -> float:
	var s: Dictionary = samples[sound_name]
	return float((s.data as PackedFloat32Array).size()) / float(s.rate)


## 가장 큰 값(절댓값. 1 을 넘으면 깨짐)
func peak(sound_name: String) -> float:
	return Synth.peak(samples[sound_name].data)


## 발소리 하나의 이름. 마른땅, 눈, 물을 가르고 변형 하나를 고름
##   splash 냇가의 물(여울, 얕은 물)이면 물을 가르는 소리
static func foot_name(wet: bool, snow: float, variant: int, splash: bool = false) -> String:
	var kind := ("splash" if splash else "wet") if wet else ("snow" if snow > 0.5 else "dry")
	return "foot_%s_%d" % [kind, variant % FOOT_VARIANTS]
