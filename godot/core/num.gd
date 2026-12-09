class_name Num
extends RefCounted
## 자바스크립트의 숫자 버릇을 흉내 내는 도우미. 웹 판(util.js 등)과 글자까지 같은 답을 내려고 둠(설계 4장).
##
## - 32비트 셈: u32, i32, imul (자바스크립트의 >>> 0, | 0, Math.imul)
## - hash_str: 웹 판 U.hashStr
## - js_round: Math.round (고도 round(-2.5)는 -3, 자바스크립트는 -2)
## - js_str: String(x). 고도 str(3.0)은 "3.0", str(0.1+0.2)는 "0.3"이라 글에 숫자를 넣을 때는 늘 이것을 씀
## - js_json: JSON.stringify. 저장 파일과 금본 비교가 웹 판과 바이트까지 같게
## - stable_sort: Array.prototype.sort(비교 함수). 고도 sort_custom은 같은 값의 차례를 지키지 않음
## - truthy: 자바스크립트의 참 거짓(빈 배열과 빈 객체는 참, 0과 ""는 거짓)
## - bits: 실수의 64비트를 16진수로(금본 비교)


static func u32(x: int) -> int:
	return x & 0xFFFFFFFF


static func i32(x: int) -> int:
	x = x & 0xFFFFFFFF
	return x - 0x100000000 if x >= 0x80000000 else x


## 자바스크립트 ToInt32. 실수는 0 쪽으로 자른 뒤 2^32로 감음
static func to_i32(v: Variant) -> int:
	if typeof(v) == TYPE_INT:
		return i32(v)
	var f: float = v
	if is_nan(f) or is_inf(f):
		return 0
	f = f - fmod(f, 1.0) if f >= 0.0 else -((-f) - fmod(-f, 1.0))
	f = fmod(f, 4294967296.0)
	if f < 0.0:
		f += 4294967296.0
	return i32(int(f))


static func imul(a: int, b: int) -> int:
	return i32((a & 0xFFFFFFFF) * (b & 0xFFFFFFFF))


## 웹 판 U.hashStr. 글자는 UTF-16 단위로 셈(한글은 한 단위라 unicode_at과 같음)
static func hash_str(s: String) -> int:
	var h := 7
	for i in s.length():
		h = i32(h * 31 + s.unicode_at(i))
	return h


## Math.round: x.5는 늘 위로. -0.5 이상 0 미만은 -0
static func js_round(x: float) -> float:
	var r := floorf(x)
	if x - r >= 0.5:
		r += 1.0
	# 고도는 상수 -0.0과 0.0을 한 자리에 모으므로 -0은 셈으로 만듦
	if r == 0.0 and (x < 0.0 or (x == 0.0 and 1.0 / x < 0.0)):
		return -absf(r)
	return r


## Math.max(...arr). 빈 목록이면 -INF
static func js_max(arr: Array) -> float:
	var m := -INF
	for v in arr:
		if v > m:
			m = v
	return m


## 자바스크립트의 참 거짓
static func truthy(v: Variant) -> bool:
	match typeof(v):
		TYPE_NIL:
			return false
		TYPE_BOOL:
			return v
		TYPE_INT:
			return v != 0
		TYPE_FLOAT:
			return v != 0.0 and not is_nan(v)
		TYPE_STRING, TYPE_STRING_NAME:
			return String(v) != ""
	return true


## d[key]가 참이면 그것, 아니면 def (자바스크립트의 d.key || def)
static func or_(d: Dictionary, key: String, def: Variant) -> Variant:
	var v = d.get(key)
	return v if truthy(v) else def


## 실수의 64비트를 16진수 16자로(큰 쪽이 앞). 정수도 실수로 바꿔 적음
static func bits(x: float) -> String:
	var b := PackedByteArray()
	b.resize(8)
	b.encode_double(0, x)
	b.reverse()
	return b.hex_encode()


## String(x): 자바스크립트가 숫자를 글로 쓰는 법(가장 짧게 되돌아오는 자릿수, 그 가운데 가장 가까운 것).
## 고도의 num_scientific은 가장 짧지 않을 때가 있어(3,530개 가운데 35개) 직접 셈함.
## 운영체제의 C 런타임(String.num의 snprintf, log, pow)에 기대지 않고 정수 셈만 씀(12월 9일. 윈도우에서 끝자리가 달랐음):
## x의 유효 숫자 18자리를 큰 정수로 꼭 맞게 구한 뒤(버린 것이 있는지도), 자릿수 k마다 거기서 반올림한 값과 그 이웃을
## 되읽어 같은 실수가 되는 가장 작은 k를 고름
static func js_str(v: Variant) -> String:
	if typeof(v) == TYPE_INT:
		return str(v)
	if typeof(v) != TYPE_FLOAT:
		return str(v)
	var x: float = v
	if is_nan(x):
		return "NaN"
	if is_inf(x):
		return "Infinity" if x > 0 else "-Infinity"
	if x == 0.0:
		return "0"
	var ax := absf(x)
	if ax < 9007199254740992.0 and ax == floorf(ax):
		return str(int(x))
	var dn := _shortest(ax)  # [숫자들, n]: ax = 0.숫자들 * 10^n
	var digits: String = dn[0]
	var n: int = dn[1]
	var k := digits.length()
	var out := ""
	if k <= n and n <= 21:
		out = digits + "0".repeat(n - k)
	elif 0 < n and n <= 21:
		out = digits.substr(0, n) + "." + digits.substr(n)
	elif -6 < n and n <= 0:
		out = "0." + "0".repeat(-n) + digits
	else:
		var ex := n - 1
		out = digits[0] + ("." + digits.substr(1) if k > 1 else "") + "e" + ("+" if ex >= 0 else "-") + str(absi(ex))
	return "-" + out if x < 0.0 else out


static var _p10: PackedFloat64Array = _make_p10()


static func _make_p10() -> PackedFloat64Array:
	var a := PackedFloat64Array()
	var p := 1.0
	for i in 23:
		a.append(p)
		p *= 10.0  # 10^22까지는 실수로 꼭 맞음
	return a


## 정수 D * 10^e를 가장 가까운 실수로. D < 2^53이고 |e| <= 22이면 한 번만 반올림해 꼭 맞음(Clinger의 빠른 길).
## 그 밖에는 고도의 읽기(드물게 끝자리가 다를 수 있음)
static func dec_to_float(d: int, e: int) -> float:
	if d < 9007199254740992 and e >= -22 and e <= 22:
		return float(d) * _p10[e] if e >= 0 else float(d) / _p10[-e]
	return (str(d) + "e" + str(e)).to_float()


## 양수 ax의 가장 짧은 자릿수. [숫자들(앞뒤 0 없음), n]: ax = 0.숫자들 * 10^n
static func _shortest(ax: float) -> Array:
	var mq := _decompose(ax)
	var m: int = mq[0]
	var q: int = mq[1]
	var e10 := _e10(ax, m, q)          # 10^e10 <= ax < 10^(e10+1)
	var tt := _t18(m, q, e10)          # [T, sticky]: T = floor(ax * 10^(17-e10)), 18자리. sticky = 버린 것이 0이 아님
	var T: int = tt[0]
	var sticky: bool = tt[1]
	for k in range(1, 18):
		var p: int = _I10[18 - k]
		var h := T / p
		var tail := T % p
		var half := p / 2
		if tail > half or (tail == half and (sticky or h % 2 == 1)):
			h += 1  # 가장 가까운 쪽, 같으면 짝수 쪽(꼭 맞는 값에서 한 번만 반올림)
		var e := e10 + 1 - k
		if h == _I10[k]:
			h = _I10[k - 1]  # 올림으로 한 자리 늘면 같은 값을 k자리로(이웃이 k번째 자리에서 하나 차이)
			e += 1
		for c in [h, h + 1, h - 1]:
			if c > 0 and round_trips(c, e, ax):
				var ds := str(c)
				var n := e + ds.length()
				var end := ds.length()
				while end > 1 and ds[end - 1] == "0":
					end -= 1
				return [ds.substr(0, end), n]
	# 17자리면 늘 되돌아오므로 여기에 오지 않음
	return [str(T / 10), e10 + 1]


## 0..18의 10의 거듭제곱(정수)
const _I10 := [1, 10, 100, 1000, 10000, 100000, 1000000, 10000000, 100000000, 1000000000, 10000000000, 100000000000,
	1000000000000, 10000000000000, 100000000000000, 1000000000000000, 10000000000000000, 100000000000000000, 1000000000000000000]


## 양수 ax(= m * 2^q)의 10진 지수: 10^e <= ax < 10^(e+1). 로그로 어림한 뒤 꼭 맞는 견주기로 바로잡음(로그는 C 런타임마다 끝자리가 다를 수 있음)
static func _e10(ax: float, m: int, q: int) -> int:
	var e := int(floorf(log(ax) / log(10.0)))
	while _cmp_p10(e, ax, m, q) > 0:
		e -= 1
	while _cmp_p10(e + 1, ax, m, q) <= 0:
		e += 1
	return e


## 10^e와 ax(= m * 2^q)를 견줌: 10^e가 작으면 -1, 같으면 0, 크면 1. 10^0~10^22는 실수로 꼭 맞아 그대로, 그 밖은 큰 정수로
static func _cmp_p10(e: int, ax: float, m: int, q: int) -> int:
	if e >= 0 and e <= 22:
		var p: float = _p10[e]
		return -1 if p < ax else (0 if p == ax else 1)
	return _cmp_dec_bin(1, e, m, q)


## T = floor(m * 2^q * 10^(17-e10))(18자리 정수)와, 버린 것이 0이 아닌가
static func _t18(m: int, q: int, e10: int) -> Array:
	var d := 17 - e10
	if d >= 0:
		var n := _bshl(_bpow5(_big(m), d), d)  # m * 10^d
		if q >= 0:
			return [_bint(_bshl(n, q)), false]
		return [_bint(_bshr(n, -q)), _blow(n, -q)]
	# ax >= 10^18: 정수. m * 2^q를 10^(-d)로 나눔
	var a := _bshl(_big(m), q)
	var sticky := false
	for i in -d:
		var qr := _bdiv(a, 10)
		a = qr[0]
		if qr[1] != 0:
			sticky = true
	return [_bint(a), sticky]


## 정수 d * 10^e가 되읽혀 꼭 x가 되는가(가장 가까운 실수가 x인가. 같으면 짝수 쪽). 빠른 길이 안 되면 큰 정수로 견줌
static func round_trips(d: int, e: int, x: float) -> bool:
	if d < 9007199254740992 and e >= -22 and e <= 22:
		return dec_to_float(d, e) == x
	var mq := _decompose(x)
	var m: int = mq[0]
	var q: int = mq[1]
	var cu := _cmp_dec_bin(d, e, 2 * m + 1, q - 1)
	if cu > 0 or (cu == 0 and m % 2 == 1):
		return false
	var cl := _cmp_dec_bin(d, e, 4 * m - 1, q - 2) if mq[2] else _cmp_dec_bin(d, e, 2 * m - 1, q - 1)
	if cl < 0 or (cl == 0 and m % 2 == 1):
		return false
	return true


## 양수 x = m * 2^q. 셋째 값은 아래쪽 간격이 반인가(가수가 2^52이고 지수가 가장 작지 않음)
static func _decompose(x: float) -> Array:
	var b := PackedByteArray()
	b.resize(8)
	b.encode_double(0, x)
	var u := b.decode_s64(0)
	var ex := (u >> 52) & 0x7FF
	var fr := u & 0xFFFFFFFFFFFFF
	if ex == 0:
		return [fr, -1074, false]
	return [fr | (1 << 52), ex - 1075, fr == 0 and ex > 1]


## 정수 d * 10^e와 B * 2^p를 견줌: 작으면 -1, 같으면 0, 크면 1
static func _cmp_dec_bin(d: int, e: int, b: int, p: int) -> int:
	var l := _big(d)
	var r := _big(b)
	if e >= 0:
		l = _bshl(_bpow5(l, e), e)
	else:
		r = _bshl(_bpow5(r, -e), -e)
	if p >= 0:
		r = _bshl(r, p)
	else:
		l = _bshl(l, -p)
	return _bcmp(l, r)


# 큰 정수: 2^24 자리의 배열(작은 자리가 앞)

static func _big(v: int) -> Array:
	var a := []
	while v > 0:
		a.append(v & 0xFFFFFF)
		v >>= 24
	return a


static func _bint(a: Array) -> int:
	var v := 0
	for i in range(a.size() - 1, -1, -1):
		v = (v << 24) | a[i]
	return v


static func _bmul(a: Array, m: int) -> Array:
	var out := []
	var carry := 0
	for x in a:
		var t: int = x * m + carry
		out.append(t & 0xFFFFFF)
		carry = t >> 24
	while carry > 0:
		out.append(carry & 0xFFFFFF)
		carry >>= 24
	return out


static func _bpow5(a: Array, k: int) -> Array:
	while k >= 10:
		a = _bmul(a, 9765625)
		k -= 10
	if k > 0:
		var p := 1
		for i in k:
			p *= 5
		a = _bmul(a, p)
	return a


static func _bshl(a: Array, n: int) -> Array:
	if a.is_empty() or n == 0:
		return a
	var limbs := n / 24
	var bits := n % 24
	var out := []
	out.resize(limbs)
	out.fill(0)
	var carry := 0
	for x in a:
		var t: int = (x << bits) | carry
		out.append(t & 0xFFFFFF)
		carry = t >> 24
	if carry > 0:
		out.append(carry)
	return out


static func _bshr(a: Array, n: int) -> Array:
	var limbs := n / 24
	var bits := n % 24
	var out := []
	for i in range(limbs, a.size()):
		var lo: int = a[i] >> bits
		var hi: int = (a[i + 1] << (24 - bits)) & 0xFFFFFF if i + 1 < a.size() and bits > 0 else 0
		out.append(lo | hi)
	while out.size() > 0 and out[-1] == 0:
		out.pop_back()
	return out


## a의 아래 n비트가 2^(n-1)보다 작으면 -1, 같으면 0, 크면 1
static func _bhalf(a: Array, n: int) -> int:
	if n <= 0:
		return -1
	var hb := n - 1
	var top := 0
	if hb / 24 < a.size():
		top = (a[hb / 24] >> (hb % 24)) & 1
	if top == 0:
		return -1
	var low := false
	for i in range(0, mini(hb / 24 + 1, a.size())):
		var v: int = a[i]
		if i == hb / 24:
			v &= (1 << (hb % 24)) - 1
		if v != 0:
			low = true
			break
	return 1 if low else 0


## a의 아래 n비트 가운데 1이 있는가
static func _blow(a: Array, n: int) -> bool:
	for i in a.size():
		if i * 24 >= n:
			break
		var v: int = a[i]
		if (i + 1) * 24 > n:
			v &= (1 << (n - i * 24)) - 1
		if v != 0:
			return true
	return false


## a를 작은 정수 s로 나눔. [몫, 나머지]
static func _bdiv(a: Array, s: int) -> Array:
	var out := []
	out.resize(a.size())
	var rem := 0
	for i in range(a.size() - 1, -1, -1):
		var cur: int = (rem << 24) | a[i]
		out[i] = cur / s
		rem = cur % s
	while out.size() > 0 and out[-1] == 0:
		out.pop_back()
	return [out, rem]


static func _bcmp(a: Array, b: Array) -> int:
	var na := a.size()
	while na > 0 and a[na - 1] == 0:
		na -= 1
	var nb := b.size()
	while nb > 0 and b[nb - 1] == 0:
		nb -= 1
	if na != nb:
		return -1 if na < nb else 1
	for i in range(na - 1, -1, -1):
		if a[i] != b[i]:
			return -1 if a[i] < b[i] else 1
	return 0


## JSON.parse. 고도의 JSON 읽기는 숫자를 18자리에서 자르고 여러 번 반올림해 드물게 끝자리가 다름
## (학생 모델의 11만 5천 개 가운데 0.001081081081081081 하나가 5 ulp 다름). 그래서 고도로 읽은 뒤
## 숫자 글을 차례대로 다시 보고, 꼭 맞게 셀 수 있는 것(유효 숫자 15자리 안팎, 10^±22 안)은 다시 셈해 넣음. 못 읽으면 null
static var _num_re: RegEx = null


## exact가 참이면 빠른 길이 안 되는 숫자(17자리 등)도 큰 정수로 확인해 가장 가까운 실수로 고침(느림. 저장 파일처럼 숫자가 적을 때)
static func parse_json(text: String, exact: bool = false) -> Variant:
	var j := JSON.new()
	if j.parse(text) != OK:
		return null
	var data = j.data
	if _num_re == null:
		_num_re = RegEx.create_from_string("\"(?:[^\"\\\\]|\\\\.)*\"|(-?)(\\d+)(?:\\.(\\d+))?(?:[eE]([+-]?\\d+))?")
	var fixes := []
	for m in _num_re.search_all(text):
		if m.get_start(2) < 0:
			continue  # 글
		fixes.append(_token_exact(m.get_string(1), m.get_string(2), m.get_string(3), m.get_string(4), exact))
	var at := [0]
	_fix_nums(data, fixes, at)
	if at[0] != fixes.size():
		push_error("parse_json: 숫자 수가 맞지 않음 %d %d" % [at[0], fixes.size()])
	return data


static func _token_exact(sign: String, ip: String, fp: String, ep: String, slow: bool) -> Variant:
	var ds := ip + fp
	var lead := 0
	while lead < ds.length() - 1 and ds[lead] == "0":
		lead += 1
	ds = ds.substr(lead)
	var e := (ep.to_int() if ep != "" else 0) - fp.length()
	# 뒤의 0은 지수로 옮김(19자리를 넘는 글도 정수로 다루게)
	var tz := 0
	while ds.length() - tz > 1 and ds[ds.length() - 1 - tz] == "0":
		tz += 1
	if tz > 0:
		ds = ds.substr(0, ds.length() - tz)
		e += tz
	if ds.length() > 18:
		return null
	var d := ds.to_int()
	var x: float
	if d < 9007199254740992 and e >= -22 and e <= 22:
		x = dec_to_float(d, e)
	elif slow:
		x = _nearest(d, e)
	else:
		return null
	return -x if sign == "-" else x


## d * 10^e에 가장 가까운 실수: 고도의 읽기에서 시작해 이웃을 큰 정수로 확인함
static func _nearest(d: int, e: int) -> float:
	var x0 := (str(d) + "e" + str(e)).to_float()
	if x0 == 0.0 or is_inf(x0) or round_trips(d, e, x0):
		return x0
	var lo := x0
	var hi := x0
	for i in 8:
		lo = _next_down(lo)
		if round_trips(d, e, lo):
			return lo
		hi = _next_up(hi)
		if round_trips(d, e, hi):
			return hi
	return x0


static func _next_up(x: float) -> float:
	var b := PackedByteArray()
	b.resize(8)
	b.encode_double(0, x)
	b.encode_s64(0, b.decode_s64(0) + 1)
	return b.decode_double(0)


static func _next_down(x: float) -> float:
	var b := PackedByteArray()
	b.resize(8)
	b.encode_double(0, x)
	b.encode_s64(0, b.decode_s64(0) - 1)
	return b.decode_double(0)


static func _fix_nums(v: Variant, exact: Array, at: Array) -> void:
	if typeof(v) == TYPE_ARRAY:
		for i in v.size():
			var t := typeof(v[i])
			if t == TYPE_FLOAT or t == TYPE_INT:
				var x = exact[at[0]]
				at[0] += 1
				if x != null:
					v[i] = x
			elif t == TYPE_ARRAY or t == TYPE_DICTIONARY:
				_fix_nums(v[i], exact, at)
	elif typeof(v) == TYPE_DICTIONARY:
		for k in v:
			var t := typeof(v[k])
			if t == TYPE_FLOAT or t == TYPE_INT:
				var x = exact[at[0]]
				at[0] += 1
				if x != null:
					v[k] = x
			elif t == TYPE_ARRAY or t == TYPE_DICTIONARY:
				_fix_nums(v[k], exact, at)


## JSON.stringify(v) 또는 JSON.stringify(v, null, indent)
static func js_json(v: Variant, indent: int = 0) -> String:
	var parts := PackedStringArray()
	_json(v, indent, "", parts)
	return "".join(parts)


static func _json(v: Variant, indent: int, pad: String, out: PackedStringArray) -> void:
	match typeof(v):
		TYPE_NIL:
			out.append("null")
		TYPE_BOOL:
			out.append("true" if v else "false")
		TYPE_INT:
			out.append(str(v))
		TYPE_FLOAT:
			out.append("null" if is_nan(v) or is_inf(v) else js_str(v))
		TYPE_STRING, TYPE_STRING_NAME:
			out.append(quote(String(v)))
		TYPE_ARRAY, TYPE_PACKED_STRING_ARRAY, TYPE_PACKED_FLOAT64_ARRAY, TYPE_PACKED_INT64_ARRAY, TYPE_PACKED_INT32_ARRAY, TYPE_PACKED_FLOAT32_ARRAY:
			if v.size() == 0:
				out.append("[]")
				return
			var inner := pad + " ".repeat(indent)
			out.append("[")
			for i in v.size():
				if i > 0:
					out.append(",")
				if indent > 0:
					out.append("\n" + inner)
				_json(v[i], indent, inner, out)
			if indent > 0:
				out.append("\n" + pad)
			out.append("]")
		TYPE_DICTIONARY:
			if v.is_empty():
				out.append("{}")
				return
			var inner := pad + " ".repeat(indent)
			out.append("{")
			var first := true
			for k in v:
				if not first:
					out.append(",")
				first = false
				if indent > 0:
					out.append("\n" + inner)
				out.append(quote(str(k)) + (": " if indent > 0 else ":"))
				_json(v[k], indent, inner, out)
			if indent > 0:
				out.append("\n" + pad)
			out.append("}")
		_:
			out.append(quote(str(v)))


## JSON.stringify의 글 따옴표
static func quote(s: String) -> String:
	var b := PackedStringArray(["\""])
	var start := 0
	for i in s.length():
		var c := s.unicode_at(i)
		if c >= 0x20 and c != 0x22 and c != 0x5C:
			continue
		b.append(s.substr(start, i - start))
		start = i + 1
		match c:
			0x22: b.append("\\\"")
			0x5C: b.append("\\\\")
			0x08: b.append("\\b")
			0x0C: b.append("\\f")
			0x0A: b.append("\\n")
			0x0D: b.append("\\r")
			0x09: b.append("\\t")
			_: b.append("\\u%04x" % c)
	b.append(s.substr(start))
	b.append("\"")
	return "".join(b)


## Array.prototype.sort(cmp)와 같은 안정 정렬. cmp(a, b)는 수를 돌려줌(음수면 a가 앞). 제자리에서 바꾸고 돌려줌
static func stable_sort(arr: Array, cmp: Callable) -> Array:
	var n := arr.size()
	if n < 2:
		return arr
	var src := arr.duplicate()
	var dst := arr.duplicate()
	var width := 1
	while width < n:
		var i := 0
		while i < n:
			var mid := mini(i + width, n)
			var hi := mini(i + 2 * width, n)
			var a := i
			var b := mid
			var k := i
			while a < mid and b < hi:
				if float(cmp.call(src[b], src[a])) < 0.0:
					dst[k] = src[b]
					b += 1
				else:
					dst[k] = src[a]
					a += 1
				k += 1
			while a < mid:
				dst[k] = src[a]
				a += 1
				k += 1
			while b < hi:
				dst[k] = src[b]
				b += 1
				k += 1
			i += 2 * width
		var t := src
		src = dst
		dst = t
		width *= 2
	for i in n:
		arr[i] = src[i]
	return arr


## 숫자 열쇠의 낱말(자바스크립트 객체의 숫자 열쇠는 글). 3.0이면 "3"
static func key_of(v: Variant) -> String:
	return js_str(v) if typeof(v) in [TYPE_INT, TYPE_FLOAT] else str(v)
