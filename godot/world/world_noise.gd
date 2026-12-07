class_name WorldNoise
extends RefCounted
## 땅을 짓는 데 쓰는 잡음과 난수. 웹 판 util.js의 vnoise, fbm, sstep, rng(mulberry32), hashStr을 그대로 옮김.
## 같은 자리에서 웹 판과 같은 값이 나오게 해서, 논배미와 둑과 눈 얼룩이 웹 판과 같은 자리에 생김.
## 규칙 쪽(G1)의 Num, Rng가 서면 NoiseRng와 hash_str은 그쪽으로 바꿔도 됨. 땅은 화면이라 64비트까지 같을 필요는 없음.

const MASK := 0xFFFFFFFF


static func _hash(x: float, y: float) -> float:
	var n := sin(x * 127.1 + y * 311.7) * 43758.5453
	return n - floorf(n)


## _hash 를 정수 자리마다 미리 셈한 표(그래픽 올리기 8). 셰이더가 같은 잡음을 화소마다 셈할 때 씀.
## GPU 의 sin 은 큰 값에서 CPU 와 달라 해시가 어긋나므로, 표를 읽어 CPU 와 같은 눈 얼룩이 같은 자리에 생기게 함.
## 자리 (i, j)는 표의 (i + HASH_LUT_O, j + HASH_LUT_O). 만드는 데 맥에서 15ms 안쪽
const HASH_LUT_N := 512
const HASH_LUT_O := 256
static var _hash_lut: ImageTexture


static func hash_lut() -> ImageTexture:
	if _hash_lut != null:
		return _hash_lut
	var data := PackedFloat32Array()
	data.resize(HASH_LUT_N * HASH_LUT_N)
	for j in HASH_LUT_N:
		var y := float(j - HASH_LUT_O)
		for i in HASH_LUT_N:
			data[j * HASH_LUT_N + i] = _hash(float(i - HASH_LUT_O), y)
	var img := Image.create_from_data(HASH_LUT_N, HASH_LUT_N, false, Image.FORMAT_RF, data.to_byte_array())
	_hash_lut = ImageTexture.create_from_image(img)
	return _hash_lut


static func vnoise(x: float, y: float) -> float:
	var xi := floorf(x)
	var yi := floorf(y)
	var xf := x - xi
	var yf := y - yi
	var u := xf * xf * (3.0 - 2.0 * xf)
	var v := yf * yf * (3.0 - 2.0 * yf)
	return (_hash(xi, yi) * (1.0 - u) + _hash(xi + 1.0, yi) * u) * (1.0 - v) + (_hash(xi, yi + 1.0) * (1.0 - u) + _hash(xi + 1.0, yi + 1.0) * u) * v


static func fbm(x: float, y: float) -> float:
	return vnoise(x, y) * 0.5 + vnoise(x * 2.1 + 7.0, y * 2.1 + 3.0) * 0.3 + vnoise(x * 4.3 + 1.0, y * 4.3 + 5.0) * 0.2


static func sstep(a: float, b: float, x: float) -> float:
	var t := clampf((x - a) / (b - a), 0.0, 1.0)
	return t * t * (3.0 - 2.0 * t)


## 둑의 단면: 위는 평평하고 옆은 비탈 (웹 판 dike)
static func dike(d: float, hw: float, sl: float) -> float:
	return 1.0 - sstep(hw, hw + sl, d)


## 웹 판 hash2 (논배미마다의 난수)
static func hash2(a: float, b: float) -> float:
	var v := sin(a * 127.1 + b * 311.7) * 43758.5453
	return v - floorf(v)


## 32비트 곱셈 (Math.imul). 64비트 넘침은 감기므로 아래 32비트는 맞음
static func _imul(a: int, b: int) -> int:
	return (a * b) & MASK


## 웹 판 hashStr: 부호 있는 32비트
static func hash_str(s: String) -> int:
	var h := 7
	for i in s.length():
		h = (h * 31 + s.unicode_at(i)) & MASK
	return h - 0x100000000 if h >= 0x80000000 else h


## mulberry32 난수 하나. 이름이 NoiseRng 인 것은 G1의 전역 class_name Rng 와 겹치지 않게 하려는 것임. 쓰는 법: var r := WorldNoise.NoiseRng.new(seed); r.next()
class NoiseRng:
	var a: int

	func _init(seed: int) -> void:
		a = seed & MASK

	func next() -> float:
		a = (a + 0x6D2B79F5) & MASK
		var t := WorldNoise._imul(a ^ (a >> 15), 1 | a)
		t = ((t + WorldNoise._imul(t ^ (t >> 7), 61 | t)) & MASK) ^ t
		return float((t ^ (t >> 14)) & MASK) / 4294967296.0
