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
## 자릿수 k마다 libc의 정확한 반올림(String.num)으로 k자리 값을 만들고, 되읽어 같은 실수가 되는 가장 작은 k를 고름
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
	var e10 := int(floorf(log(ax) / log(10.0)))
	var best = null
	for k in range(1, 18):
		var cands := _round_k(ax, k, e10)
		if cands.is_empty():
			break
		for c in cands:
			if round_trips(c[0].to_int(), c[1] - c[0].length(), ax):
				best = c
				break
		if best != null:
			break
	if best == null:
		# 자릿수를 구하지 못한 아주 작거나 큰 수: 고도의 글을 꼴만 바꿔 씀
		var s := String.num_scientific(ax)
		var ex := 0
		var ei := s.find("e")
		if ei >= 0:
			ex = s.substr(ei + 1).to_int()
			s = s.substr(0, ei)
		var dot := s.find(".")
		var il := s.length() if dot < 0 else dot
		var ds := s.replace(".", "")
		var lead := 0
		while lead < ds.length() - 1 and ds[lead] == "0":
			lead += 1
		best = [ds.substr(lead), il - lead + ex]
	var dg: String = best[0]
	var end := dg.length()
	while end > 1 and dg[end - 1] == "0":
		end -= 1
	return [dg.substr(0, end), best[1]]


## ax를 유효 숫자 k자리로 반올림한 값(가장 가까운 것 먼저)과 그 이웃. 각각 [숫자들, n]. 만들 수 없으면 []
static func _round_k(ax: float, k: int, e10: int) -> Array:
	var d := k - 1 - e10
	var s: String
	if d > 32:
		s = _round_small(ax, d)
	elif d >= 0 and ax < 9007199254740992.0:
		s = String.num(ax, d)
	else:
		# 큰 정수: 실수 그대로가 정수라 int로 꼭 맞는 글을 얻음(String.num(ax, 0)은 끝자리가 틀림). 자릿수 반올림을 직접 함(같으면 짝수 쪽)
		s = _round_int_str(str(int(ax)) if ax < 9.2e18 else String.num(ax, 0), maxi(0, -d))
	var dot := s.find(".")
	var il := s.length() if dot < 0 else dot
	var ds := s.replace(".", "")
	var lead := 0
	while lead < ds.length() - 1 and ds[lead] == "0":
		lead += 1
	ds = ds.substr(lead)
	var n := il - lead
	# 꼭 k자리로 맞춤(뒤의 0을 채우거나 뗌). 그래야 이웃이 k번째 자리에서 하나 차이
	if ds.length() < k:
		ds += "0".repeat(k - ds.length())
	elif ds.length() > k:
		ds = ds.substr(0, k)
	var near := [ds, n]
	# 이웃: 끝자리를 하나 올리거나 내림(반올림 구간이 한쪽으로 좁은 2의 거듭제곱 언저리를 위해)
	var di := ds.to_int()
	var out := [near]
	var hi := str(di + 1)
	out.append([hi, n + (hi.length() - ds.length())])
	if di > 1:
		var lo := str(di - 1)
		out.append([lo, n - (ds.length() - lo.length())])
	return out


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


## 아주 작은 수(유효 숫자를 내려면 소수 32자리를 넘음): 꼭 맞는 값을 큰 정수로 반올림해 "0.000…숫자" 꼴의 글로
static func _round_small(ax: float, d: int) -> String:
	var mq := _decompose(ax)
	var n := _bshl(_bpow5(_big(mq[0]), d), d)  # m * 10^d
	var sh: int = -mq[1]
	var qv := _bint(_bshr(n, sh))
	var h := _bhalf(n, sh)
	if h > 0 or (h == 0 and qv % 2 == 1):
		qv += 1
	var ds := str(qv)
	return "0." + "0".repeat(d - ds.length()) + ds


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
		a = _bmul(a, int(pow(5, k)))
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


## 정수 글 s의 뒤 r자리를 반올림해 0으로(가장 가까운 쪽, 같으면 짝수)
static func _round_int_str(s: String, r: int) -> String:
	if r <= 0:
		return s
	if r >= s.length():
		return "0"
	var head := s.substr(0, s.length() - r)
	var tail := s.substr(s.length() - r)
	var half := "5" + "0".repeat(r - 1)
	var up := tail > half or (tail == half and int(head[-1]) % 2 == 1)
	var h := head.to_int() + (1 if up else 0)
	return str(h) + "0".repeat(r)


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
