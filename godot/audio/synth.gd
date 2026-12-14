class_name Synth
extends RefCounted
## 소리를 파일 없이 만드는 부품(G6). 웹 판 audio.js 의 합성(바람 잡음, 짧은 잡음 소리, 두루미 울음, 소쩍새)을 한 번 셈해 샘플로 만듦.
## 웹 판은 브라우저의 필터(BiquadFilter)와 발진기(Oscillator)로 그때그때 만들었고, 여기서는 시작할 때 한 번 만들어 두고 틀기만 함(폰에 가벼움).
## 필터는 웹 오디오와 같은 RBJ 쌍이차 필터. 난수는 씨를 고정해서 늘 같은 소리가 남(시험과 wav 내보내기가 같은 값).

const RATE := 32000  # 짧은 소리와 울음의 표본 수(초당)
const WIND_RATE := 16000  # 바람은 낮은 소리만이라 절반으로 충분함
const FLOOR := 0.0001  # 웹 판의 exponentialRamp 아래 값


## 4초짜리 분홍 잡음 (웹 판 start() 의 b0, b1, b2 필터와 0.16 배). 이음매는 앞 0.2초를 섞어 이어 붙임(돌려 틀 때 딱 소리가 안 나게)
static func pink_noise(rate: int, seconds: float, seed_value: int, loopable: bool) -> PackedFloat32Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var n := int(rate * seconds)
	var out := PackedFloat32Array()
	out.resize(n)
	var b0 := 0.0
	var b1 := 0.0
	var b2 := 0.0
	for i in n:
		var w := rng.randf() * 2.0 - 1.0
		b0 = 0.99765 * b0 + w * 0.099046
		b1 = 0.963 * b1 + w * 0.2965164
		b2 = 0.57 * b2 + w * 1.0526913
		out[i] = (b0 + b1 + b2 + w * 0.1848) * 0.16
	if loopable:
		var fade := int(rate * 0.2)
		for i in fade:
			var u := float(i) / fade
			# 끝(n - fade + i)을 앞(i)으로 부드럽게 넘김: 끝 조각은 줄이고 앞 조각은 키움
			out[i] = out[i] * u + out[n - fade + i] * (1.0 - u)
		out.resize(n - fade)
	return out


## 쌍이차 필터. kind: "bandpass", "lowpass", "highpass" (웹 오디오 BiquadFilter 와 같은 RBJ 식).
## 웹 오디오는 lowpass 와 highpass 의 Q 를 데시벨로 읽음(Q 1.4 는 1.4dB 의 울림, 곱으로는 약 1.17). bandpass 는 그냥 Q
static func biquad(x: PackedFloat32Array, kind: String, freq: float, q: float, rate: int) -> PackedFloat32Array:
	var w0 := TAU * freq / rate
	var cw := cos(w0)
	var q_lin := q if kind == "bandpass" else pow(10.0, q / 20.0)
	var alpha := sin(w0) / (2.0 * q_lin)
	var b0 := 0.0
	var b1 := 0.0
	var b2 := 0.0
	match kind:
		"lowpass":
			b0 = (1.0 - cw) / 2.0
			b1 = 1.0 - cw
			b2 = b0
		"highpass":
			b0 = (1.0 + cw) / 2.0
			b1 = -(1.0 + cw)
			b2 = b0
		_:
			b0 = alpha
			b1 = 0.0
			b2 = -alpha
	var a0 := 1.0 + alpha
	var a1 := -2.0 * cw
	var a2 := 1.0 - alpha
	b0 /= a0
	b1 /= a0
	b2 /= a0
	a1 /= a0
	a2 /= a0
	var y := PackedFloat32Array()
	y.resize(x.size())
	var x1 := 0.0
	var x2 := 0.0
	var y1 := 0.0
	var y2 := 0.0
	for i in x.size():
		var xi := x[i]
		var yi := b0 * xi + b1 * x1 + b2 * x2 - a1 * y1 - a2 * y2
		x2 = x1
		x1 = xi
		y2 = y1
		y1 = yi
		y[i] = yi
	return y


## 잡음 한 토막: 웹 판 burst(freq, q, dur, vol, type). 8ms 에 vol 까지 올랐다가 dur 까지 FLOOR 로 지수로 내림. offset 은 잡음에서 시작하는 자리(초)
static func burst(noise: PackedFloat32Array, offset: float, freq: float, q: float, dur: float, vol: float, kind: String = "bandpass", rate: int = RATE) -> PackedFloat32Array:
	var n := int(dur * rate)
	var start := int(offset * rate) % maxi(1, noise.size() - n - 1)
	var seg := noise.slice(start, start + n)
	var y := biquad(seg, kind, freq, q, rate)
	for i in n:
		var t := float(i) / rate
		var g: float
		if t < 0.008:
			g = lerpf(FLOOR, vol, t / 0.008)
		else:
			g = vol * pow(FLOOR / vol, (t - 0.008) / (dur - 0.008))
		y[i] *= g
	return y


## 두 소리를 더함. b 는 at 초 뒤에 시작
static func mix_into(a: PackedFloat32Array, b: PackedFloat32Array, at: float, rate: int = RATE) -> PackedFloat32Array:
	var start := int(at * rate)
	var n := maxi(a.size(), start + b.size())
	var out := PackedFloat32Array()
	out.resize(n)
	for i in a.size():
		out[i] = a[i]
	for i in b.size():
		out[start + i] += b[i]
	return out


## 두루미 울음(웹 판 craneCall): 톱니와 네모 발진기를 대역 통과(1500Hz, Q 1.6)에 넣고, 0.46초마다 세 번 울림.
## 한 번은 790에서 1060으로 0.11초 올랐다가 930까지 내림. 소리 크기는 1 로 만들고 틀 때 곱함
static func crane_call() -> PackedFloat32Array:
	var n := int(RATE * 1.5)
	var raw := PackedFloat32Array()
	raw.resize(n)
	var ph1 := 0.0
	var ph2 := 0.0
	for i in n:
		var t := float(i) / RATE
		var k := mini(int(t / 0.46), 2)
		var u := t - k * 0.46
		var f: float
		if u < 0.11:
			f = lerpf(790.0, 1060.0, u / 0.11)
		elif u < 0.38:
			f = lerpf(1060.0, 930.0, (u - 0.11) / 0.27)
		else:
			f = 930.0
		ph1 = fmod(ph1 + f / RATE, 1.0)
		ph2 = fmod(ph2 + f * 2.01 / RATE, 1.0)
		var saw := 2.0 * ph1 - 1.0
		var sq := 1.0 if ph2 < 0.5 else -1.0
		raw[i] = saw * 0.6 + sq * 0.2
	var y := biquad(raw, "bandpass", 1500.0, 1.6, RATE)
	for i in n:
		var t := float(i) / RATE
		var k := int(t / 0.46)
		var g := FLOOR
		if k <= 2:
			var u := t - k * 0.46
			if u < 0.05:
				g = lerpf(FLOOR, 1.0, u / 0.05)
			elif u < 0.26:
				g = 1.0
			elif u < 0.42:
				g = pow(FLOOR, (u - 0.26) / 0.16)
		y[i] *= g
	return y


## 소쩍새(웹 판 hoot): 사인 하나가 두 마디. 1180Hz 와 0.34초 뒤 960Hz, 마디마다 0.03초에 올라 0.24초까지 내림
static func hoot() -> PackedFloat32Array:
	var n := int(RATE * 0.7)
	var y := PackedFloat32Array()
	y.resize(n)
	var ph := 0.0
	for i in n:
		var t := float(i) / RATE
		var f := 1180.0 if t < 0.34 else 960.0
		ph = fmod(ph + f / RATE, 1.0)
		var u := t if t < 0.34 else t - 0.34
		var g := FLOOR
		if u < 0.03:
			g = lerpf(FLOOR, 1.0, u / 0.03)
		elif u < 0.24:
			g = pow(FLOOR, (u - 0.03) / 0.21)
		y[i] = sin(ph * TAU) * g
	return y


## 가장 큰 값(절댓값)
## 물방울 하나: 짧게 올라가는 사인(freq0 에서 freq1 로)이 빠르게 사그라짐. 물을 밟을 때 튀는 소리
static func drop(freq0: float, freq1: float, dur: float, vol: float, rate: int = RATE) -> PackedFloat32Array:
	var n := int(dur * rate)
	var x := PackedFloat32Array()
	x.resize(n)
	var ph := 0.0
	for i in n:
		var t := float(i) / float(n)
		ph += TAU * lerpf(freq0, freq1, sqrt(t)) / float(rate)
		x[i] = sin(ph) * vol * exp(-5.5 * t) * minf(1.0, float(i) / 40.0)
	return x


static func peak(x: PackedFloat32Array) -> float:
	var m := 0.0
	for v in x:
		m = maxf(m, absf(v))
	return m


## 16비트 소리 파일 한 개로. loop 면 처음부터 끝까지 돌려 틀게 함
static func to_wav(x: PackedFloat32Array, rate: int, loop: bool = false) -> AudioStreamWAV:
	var bytes := PackedByteArray()
	bytes.resize(x.size() * 2)
	for i in x.size():
		bytes.encode_s16(i * 2, clampi(int(round(x[i] * 32767.0)), -32768, 32767))
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = rate
	w.stereo = false
	w.data = bytes
	if loop:
		w.loop_mode = AudioStreamWAV.LOOP_FORWARD
		w.loop_begin = 0
		w.loop_end = x.size()
	return w
