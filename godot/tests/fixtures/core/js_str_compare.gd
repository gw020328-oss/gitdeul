extends SceneTree
## 12월 9일까지의 js_str(libc의 String.num에 기댐)과 지금의 js_str(정수 셈만)이 맥에서 한 글자도 다르지 않은지 견줌.
## 옛 것은 맥(libc가 정확하게 반올림함)에서만 바른 답을 내므로 이 견주기는 맥에서만 돌림. 확인 명령에는 넣지 않음.
##   godot --headless --no-header --path godot --script res://tests/fixtures/core/js_str_compare.gd -- [개수, 기본 1000000] [--out=<파일>]
## --out을 주면 다른 수를 "비트 옛 새" 줄로 적음. 어느 쪽이 웹 판과 같은지는 Node로 봄:
##   node -e "const fs=require('fs');let a=0,b=0;for(const l of fs.readFileSync(process.argv[1],'utf8').trim().split('\n')){const[h,o,n]=l.split(' ');const s=String(Buffer.from(h,'hex').readDoubleBE(0));if(s===n)a++;else if(s===o)b++;}console.log('새 것이 웹 판과 같음',a,'옛 것이 같음',b)" <파일>
## 다른 수가 있으면 1로 끝남. 12월 9일에 백만 개를 견줬을 때 3,356개(값으로는 다섯 개, 모두 10의 거듭제곱 바로 위의 17자리 수)가 달랐고,
## 다섯 모두 새 것이 웹 판(Node의 String)과 같았음. 옛 것은 로그로 어림한 지수가 하나 모자라 끝자리를 잘랐음. 빠르기는 다섯 갈래 모두 새 것이 빠름.
## 견주는 수: 여러 크기의 무작위 실수(10^-30 ~ 10^30, 부호 섞음), 무작위 비트(지수 전체), 소수 한두 자리, 2의 거듭제곱 언저리, 10의 거듭제곱 언저리

## String(x): 자바스크립트가 숫자를 글로 쓰는 법(가장 짧게 되돌아오는 자릿수, 그 가운데 가장 가까운 것).
## 고도의 num_scientific은 가장 짧지 않을 때가 있어(3,530개 가운데 35개) 직접 셈함.
## 자릿수 k마다 libc의 정확한 반올림(String.num)으로 k자리 값을 만들고, 되읽어 같은 실수가 되는 가장 작은 k를 고름
static func js_str_old(v: Variant) -> String:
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
	var dn := _shortest_old(ax)  # [숫자들, n]: ax = 0.숫자들 * 10^n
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




## 양수 ax의 가장 짧은 자릿수. [숫자들(앞뒤 0 없음), n]: ax = 0.숫자들 * 10^n
static func _shortest_old(ax: float) -> Array:
	var e10 := int(floorf(log(ax) / log(10.0)))
	var best = null
	for k in range(1, 18):
		var cands := _round_k_old(ax, k, e10)
		if cands.is_empty():
			break
		for c in cands:
			if Num.round_trips(c[0].to_int(), c[1] - c[0].length(), ax):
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
static func _round_k_old(ax: float, k: int, e10: int) -> Array:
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


## 아주 작은 수(유효 숫자를 내려면 소수 32자리를 넘음): 꼭 맞는 값을 큰 정수로 반올림해 "0.000…숫자" 꼴의 글로
static func _round_small(ax: float, d: int) -> String:
	var mq := Num._decompose(ax)
	var n := Num._bshl(Num._bpow5(Num._big(mq[0]), d), d)  # m * 10^d
	var sh: int = -mq[1]
	var qv := Num._bint(Num._bshr(n, sh))
	var h := Num._bhalf(n, sh)
	if h > 0 or (h == 0 and qv % 2 == 1):
		qv += 1
	var ds := str(qv)
	return "0." + "0".repeat(d - ds.length()) + ds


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


func _initialize() -> void:
	var n := 1000000
	var ua := OS.get_cmdline_user_args()
	if ua.size() > 0 and ua[0].to_int() > 0:
		n = ua[0].to_int()
	var out_path := ""
	for a in ua:
		if a.begins_with("--out="):
			out_path = a.substr(6)
	var lines := PackedStringArray()
	var r := Rng.new(20261209)
	var xs := PackedFloat64Array()
	for i in n:
		var kind := i % 5
		var x := 0.0
		if kind == 0:
			x = (r.next() - 0.5) * pow(10.0, floorf(r.next() * 61.0) - 30.0)
		elif kind == 1:
			var b := PackedByteArray()
			b.resize(8)
			b.encode_s64(0, (int(r.next() * 4294967296.0) << 32) | int(r.next() * 4294967296.0))
			x = b.decode_double(0)
			if is_nan(x) or is_inf(x):
				x = r.next()
		elif kind == 2:
			x = floorf(r.next() * 200000.0) / [10.0, 100.0, 1000.0][i % 3] - 100.0
		elif kind == 3:
			x = pow(2.0, floorf(r.next() * 200.0) - 100.0) * (1.0 + (floorf(r.next() * 5.0) - 2.0) * 2.220446049250313e-16)
		else:
			x = pow(10.0, floorf(r.next() * 60.0) - 30.0) * (1.0 + (floorf(r.next() * 5.0) - 2.0) * 2.220446049250313e-16)
		xs.append(x)
	var bad := 0
	var shown := 0
	for x in xs:
		var a := js_str_old(x)
		var b := Num.js_str(x)
		if a != b:
			bad += 1
			lines.append(Num.bits(x) + " " + a + " " + b)
			if shown < 10:
				shown += 1
				print("다름 ", Num.bits(x), " 옛 ", a, " 새 ", b)
	if out_path != "":
		var f := FileAccess.open(out_path, FileAccess.WRITE)
		f.store_string("\n".join(lines) + "\n")
		f.close()
	print("견준 수 %d, 다른 수 %d" % [xs.size(), bad])
	# 갈래마다 한 번에 걸린 시간(앞의 만 개씩)
	var names := ["여러 크기", "무작위 비트", "소수 한두 자리", "2의 거듭제곱 언저리", "10의 거듭제곱 언저리"]
	for kind in 5:
		var sub := PackedFloat64Array()
		for i in range(kind, mini(xs.size(), 50000), 5):
			sub.append(xs[i])
		var t0 := Time.get_ticks_usec()
		for x in sub:
			js_str_old(x)
		var t1 := Time.get_ticks_usec()
		for x in sub:
			Num.js_str(x)
		var t2 := Time.get_ticks_usec()
		print("%s %d개: 한 번에 옛 %.1f마이크로초, 새 %.1f마이크로초" % [names[kind], sub.size(), float(t1 - t0) / sub.size(), float(t2 - t1) / sub.size()])
	quit(1 if bad > 0 else 0)
