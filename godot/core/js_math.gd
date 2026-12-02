class_name JsMath
extends RefCounted
## 웹 판(V8)의 Math.sin, Math.cos와 비트까지 같은 사인과 코사인.
## 규칙에서는 흔적과 폐비닐이 칸 안의 어디에 놓이는지(Sim.spot_in)에만 씀. 고도의 sin, cos는 맥의 libm이라 끝자리가 가끔 다름.
##
## V8은 fdlibm(src/base/ieee754.cc)을 쓰고, 맥의 clang이 a*b+c를 한 번 반올림하는 셈(FMA)으로 묶어 만듦.
## 그래서 fdlibm을 옮기되 같은 자리를 fma로 셈함. fma는 큰 정수로 꼭 맞게 흉내 냄(고도에는 fma가 없음).
## Node 25.6.1과 6만 개(0~6.283, -50~50)에서 하나도 다르지 않았음(12월 2일). 시험은 tests/test_core_num.gd

static var _c: Dictionary = {}


static func _w(hi: int, lo: int) -> float:
	var b := PackedByteArray()
	b.resize(8)
	b.encode_s64(0, ((hi & 0xFFFFFFFF) << 32) | (lo & 0xFFFFFFFF))
	return b.decode_double(0)


static func _hi(x: float) -> int:
	var b := PackedByteArray()
	b.resize(8)
	b.encode_double(0, x)
	return b.decode_s64(0) >> 32


static func _k() -> Dictionary:
	if _c.is_empty():
		_c = {
			"S1": _w(0xBFC55555, 0x55555549), "S2": _w(0x3F811111, 0x1110F8A6), "S3": _w(0xBF2A01A0, 0x19C161D5),
			"S4": _w(0x3EC71DE3, 0x57B1FE7D), "S5": _w(0xBE5AE5E6, 0x8A2B9CEB), "S6": _w(0x3DE5D93A, 0x5ACFD57C),
			"C1": _w(0x3FA55555, 0x5555554C), "C2": _w(0xBF56C16C, 0x16C15177), "C3": _w(0x3EFA01A0, 0x19CB1590),
			"C4": _w(0xBE927E4F, 0x809C52AD), "C5": _w(0x3E21EE9E, 0xBDB4B1C4), "C6": _w(0xBDA8FAE9, 0xBE8838D4),
			"invpio2": _w(0x3FE45F30, 0x6DC9C883), "pio2_1": _w(0x3FF921FB, 0x54400000), "pio2_1t": _w(0x3DD0B461, 0x1A626331),
			"pio2_2": _w(0x3DD0B461, 0x1A600000), "pio2_2t": _w(0x3BA3198A, 0x2E037073), "pio2_3": _w(0x3BA3198A, 0x2E000000),
			"pio2_3t": _w(0x397B839A, 0x252049C1),
			"npio2_hw": [0x3FF921FB, 0x400921FB, 0x4012D97C, 0x401921FB, 0x401F6A7A, 0x4022D97C, 0x4025FDBB, 0x402921FB, 0x402C463A, 0x402F6A7A, 0x4031475C, 0x4032D97C, 0x40346B9C, 0x4035FDBB, 0x40378FDB, 0x403921FB,
				0x403AB41B, 0x403C463A, 0x403DD85A, 0x403F6A7A, 0x40407E4C, 0x4041475C, 0x4042106C, 0x4042D97C, 0x4043A28C, 0x40446B9C, 0x404534AC, 0x4045FDBB, 0x4046C6CB, 0x40478FDB, 0x404858EB, 0x404921FB],
		}
	return _c


# ---------- fma: a*b+c를 한 번만 반올림 ----------

static func fma(a: float, b: float, c: float) -> float:
	if a == 0.0 or b == 0.0:
		return a * b + c
	if c == 0.0:
		return a * b
	var da := _dec(a)
	var db := _dec(b)
	var dc := _dec(c)
	var pm := _mul_big(da[1], db[1])
	var pq: int = da[2] + db[2]
	var cm := Num._big(dc[1])
	var cq: int = dc[2]
	var q := mini(pq, cq)
	pm = Num._bshl(pm, pq - q)
	cm = Num._bshl(cm, cq - q)
	var ps: bool = da[0] != db[0]  # 곱이 음수인가
	var cs: bool = dc[0]
	var mag: Array
	var neg: bool
	if ps == cs:
		mag = _badd(pm, cm)
		neg = ps
	else:
		var k := Num._bcmp(pm, cm)
		if k == 0:
			return 0.0
		if k > 0:
			mag = _bsub(pm, cm)
			neg = ps
		else:
			mag = _bsub(cm, pm)
			neg = cs
	var r := _round_big(mag, q)
	return -r if neg else r


## [음수인가, 가수(정수), 지수]. x = ±가수 * 2^지수
static func _dec(x: float) -> Array:
	var b := PackedByteArray()
	b.resize(8)
	b.encode_double(0, x)
	var u := b.decode_s64(0)
	var ex := (u >> 52) & 0x7FF
	var m := u & 0xFFFFFFFFFFFFF
	if ex != 0:
		m |= 1 << 52
	return [u < 0, m, (ex if ex != 0 else 1) - 1075]


static func _mul_big(a: int, b: int) -> Array:
	# 53비트끼리의 곱: b를 24비트씩 나눠 곱해 더함
	var out := []
	var bl := Num._big(b)
	var acc := []
	for i in bl.size():
		var part := Num._bshl(Num._bmul(Num._big(a), bl[i]), 24 * i)
		acc = _badd(acc, part) if not acc.is_empty() else part
	out = acc
	return out


static func _badd(a: Array, b: Array) -> Array:
	var n := maxi(a.size(), b.size())
	var out := []
	var carry := 0
	for i in n:
		var t: int = (a[i] if i < a.size() else 0) + (b[i] if i < b.size() else 0) + carry
		out.append(t & 0xFFFFFF)
		carry = t >> 24
	if carry > 0:
		out.append(carry)
	return out


## a - b (a >= b)
static func _bsub(a: Array, b: Array) -> Array:
	var out := []
	var borrow := 0
	for i in a.size():
		var t: int = a[i] - (b[i] if i < b.size() else 0) - borrow
		if t < 0:
			t += 0x1000000
			borrow = 1
		else:
			borrow = 0
		out.append(t)
	while out.size() > 0 and out[-1] == 0:
		out.pop_back()
	return out


## 양의 큰 정수 mag * 2^q를 가장 가까운 실수로(같으면 짝수)
static func _round_big(mag: Array, q: int) -> float:
	var bl := 0
	var top := mag.size() - 1
	while top >= 0 and mag[top] == 0:
		top -= 1
	if top < 0:
		return 0.0
	var tv: int = mag[top]
	var tb := 0
	while tv > 0:
		tb += 1
		tv >>= 1
	bl = top * 24 + tb
	var sh := bl - 53
	var m: int
	if sh > 0:
		m = Num._bint(Num._bshr(mag, sh))
		var h := Num._bhalf(mag, sh)
		if h > 0 or (h == 0 and m % 2 == 1):
			m += 1
		if m == (1 << 53):
			m >>= 1
			sh += 1
	else:
		m = Num._bint(mag) << (-sh)
	var e := q + sh  # 값 = m * 2^e, m은 2^52 이상 2^53 미만
	var bexp := e + 1075
	if bexp <= 0 or bexp >= 0x7FF:
		return float(m) * pow(2.0, e)  # 아주 작거나 큰 수(규칙에서는 나오지 않음)
	var b := PackedByteArray()
	b.resize(8)
	b.encode_s64(0, (bexp << 52) | (m & 0xFFFFFFFFFFFFF))
	return b.decode_double(0)


# ---------- fdlibm ----------

static func _ksin0(x: float) -> float:
	var K := _k()
	var z := x * x
	var v := z * x
	var r := fma(z, fma(z, fma(z, fma(z, K.S6, K.S5), K.S4), K.S3), K.S2)
	return fma(v, fma(z, r, K.S1), x)


static func _ksin1(x: float, y: float) -> float:
	var K := _k()
	if (_hi(x) & 0x7FFFFFFF) < 0x3E400000 and int(x) == 0:
		return x
	var z := x * x
	var v := z * x
	var r := fma(z, fma(z, fma(z, fma(z, K.S6, K.S5), K.S4), K.S3), K.S2)
	return x - fma(-v, K.S1, fma(z, fma(0.5, y, -(v * r)), -y))


static func _kcos(x: float, y: float) -> float:
	var K := _k()
	var ix := _hi(x) & 0x7FFFFFFF
	if ix < 0x3E400000 and int(x) == 0:
		return 1.0
	var z := x * x
	var r := z * fma(z, fma(z, fma(z, fma(z, fma(z, K.C6, K.C5), K.C4), K.C3), K.C2), K.C1)
	if ix < 0x3FD33333:
		return 1.0 - fma(0.5, z, -fma(z, r, -(x * y)))
	var qx := 0.28125 if ix > 0x3FE90000 else _w(ix - 0x00200000, 0)
	var iz := fma(0.5, z, -qx)
	var a := 1.0 - qx
	return a - (iz - fma(z, r, -(x * y)))


## [n, y0, y1]: x = n * pi/2 + (y0 + y1)
static func _rem_pio2(x: float) -> Array:
	var K := _k()
	var hx := _hi(x)
	var ix := hx & 0x7FFFFFFF
	var z: float
	var y0: float
	var y1: float
	if ix < 0x4002D97C:
		if hx > 0:
			z = x - K.pio2_1
			if ix != 0x3FF921FB:
				y0 = z - K.pio2_1t
				y1 = (z - y0) - K.pio2_1t
			else:
				z -= K.pio2_2
				y0 = z - K.pio2_2t
				y1 = (z - y0) - K.pio2_2t
			return [1, y0, y1]
		z = x + K.pio2_1
		if ix != 0x3FF921FB:
			y0 = z + K.pio2_1t
			y1 = (z - y0) + K.pio2_1t
		else:
			z += K.pio2_2
			y0 = z + K.pio2_2t
			y1 = (z - y0) + K.pio2_2t
		return [-1, y0, y1]
	var t := absf(x)
	var n := int(fma(t, K.invpio2, 0.5))
	var fn := float(n)
	var r := fma(-fn, K.pio2_1, t)
	var w: float = fn * K.pio2_1t
	if n < 32 and ix != K.npio2_hw[n - 1]:
		y0 = r - w
	else:
		var j := ix >> 20
		y0 = r - w
		var i := j - ((_hi(y0) >> 20) & 0x7FF)
		if i > 16:
			t = r
			w = fn * K.pio2_2
			r = t - w
			w = fma(fn, K.pio2_2t, -((t - r) - w))
			y0 = r - w
			i = j - ((_hi(y0) >> 20) & 0x7FF)
			if i > 49:
				t = r
				w = fn * K.pio2_3
				r = t - w
				w = fma(fn, K.pio2_3t, -((t - r) - w))
				y0 = r - w
	y1 = (r - y0) - w
	if hx < 0:
		return [-n, -y0, -y1]
	return [n, y0, y1]


## Math.sin. 2^19 * pi/2보다 큰 수는 고도의 sin을 씀(규칙에서는 나오지 않음)
static func sin_(x: float) -> float:
	var ix := _hi(x) & 0x7FFFFFFF
	if ix <= 0x3FE921FB:
		if ix < 0x3E400000 and int(x) == 0:
			return x
		return _ksin0(x)
	if ix >= 0x7FF00000:
		return NAN
	if ix > 0x413921FB:
		return sin(x)
	var ry := _rem_pio2(x)
	match int(ry[0]) & 3:
		0:
			return _ksin1(ry[1], ry[2])
		1:
			return _kcos(ry[1], ry[2])
		2:
			return -_ksin1(ry[1], ry[2])
		_:
			return -_kcos(ry[1], ry[2])


## Math.cos
static func cos_(x: float) -> float:
	var ix := _hi(x) & 0x7FFFFFFF
	if ix <= 0x3FE921FB:
		return _kcos(x, 0.0)
	if ix >= 0x7FF00000:
		return NAN
	if ix > 0x413921FB:
		return cos(x)
	var ry := _rem_pio2(x)
	match int(ry[0]) & 3:
		0:
			return _kcos(ry[1], ry[2])
		1:
			return -_ksin1(ry[1], ry[2])
		2:
			return -_kcos(ry[1], ry[2])
		_:
			return _ksin1(ry[1], ry[2])
