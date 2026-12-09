extends TestCase
## 숫자 버릇이 웹 판과 같은가(끝 기준 1). 기준 값은 tools/golden/ref_numbers.js가 웹 판 util.js로 낸 것
## (tests/fixtures/core/numbers.json). 실수는 64비트 16진수로 견줌.

const FIX := "res://tests/fixtures/core/numbers.json"


static func from_bits(h: String) -> float:
	var b := h.hex_decode()
	b.reverse()
	return b.decode_double(0)


func _fix() -> Dictionary:
	return JSON.parse_string(FileAccess.get_file_as_string(FIX))


func test_난수_첫_만_개() -> bool:
	var F := _fix()
	for seed_s in F.rng:
		var r := Rng.new(int(seed_s))
		var a := PackedStringArray()
		for i in 10000:
			a.append(Num.bits(r.next()))
		eq(Array(a.slice(0, 5)), F.rng[seed_s].head, "씨앗 %s의 앞 다섯" % seed_s)
		eq("".join(a).sha256_text(), F.rng[seed_s].sha, "씨앗 %s의 만 개" % seed_s)
	return true


func test_글자_해시() -> bool:
	for p in _fix().hash:
		eq(Num.hash_str(p[0]), int(p[1]), "hashStr(%s)" % p[0])
	return true


func test_반올림() -> bool:
	for p in _fix().round:
		eq(Num.bits(Num.js_round(from_bits(p[0]))), p[1], "Math.round(%s)" % from_bits(p[0]))
	eq(round(-2.5), -3.0, "고도 round(-2.5)는 -3이라 Num.js_round를 따로 둠")
	eq(Num.js_round(-2.5), -2.0, "Math.round(-2.5)")
	return true


func test_숫자를_글로() -> bool:
	var bad := 0
	for p in _fix().str:
		var got := Num.js_str(from_bits(p[0]))
		if got != p[1]:
			bad += 1
			if bad <= 5:
				fail("String(%s) 바란 값 %s 나온 값 %s" % [p[0], p[1], got])
	eq(bad, 0, "다른 글의 수")
	eq(Num.js_str(3), "3", "정수")
	# 10의 거듭제곱 바로 위의 17자리 수: 로그로 어림한 지수가 하나 모자라 끝자리를 자르던 것(12월 9일 고침). 바란 값은 Node의 String(x)
	for p in [["43abc16d674ec802", "1000000000000000300"], ["444b1ae4d6e2ef52", "1.0000000000000003e+21"], ["44ea784379d99db6", "1.0000000000000003e+24"], ["42a2309ce5400002", "10000000000000.004"]]:
		eq(Num.js_str(from_bits(p[0])), p[1], "String(%s)" % p[0])
	eq(str(3.0), "3.0", "고도 str(3.0)은 3.0이라 Num.js_str을 따로 둠")
	return true


func test_사인과_코사인() -> bool:
	var bad := 0
	for p in _fix().trig:
		var x := from_bits(p[0])
		if Num.bits(JsMath.sin_(x)) != p[1] or Num.bits(JsMath.cos_(x)) != p[2]:
			bad += 1
	eq(bad, 0, "Math.sin, Math.cos와 다른 수(2,500개 가운데)")
	return true


func test_JSON_글() -> bool:
	for p in _fix().json:
		eq(Num.js_json(p[0]), p[1], "JSON.stringify(%s)" % p[0].c_escape())
	eq(Num.js_json({"a": [1, 2.5, {}], "b": [], "c": null, "d": true}), "{\"a\":[1,2.5,{}],\"b\":[],\"c\":null,\"d\":true}", "객체")
	eq(Num.js_json({"a": [1, {"b": 2}], "c": {}}, 1), "{\n \"a\": [\n  1,\n  {\n   \"b\": 2\n  }\n ],\n \"c\": {}\n}", "들여쓰기 1")
	return true


func _nums(v: Variant, acc: PackedStringArray) -> void:
	match typeof(v):
		TYPE_INT, TYPE_FLOAT:
			acc.append(Num.bits(v))
		TYPE_ARRAY:
			for x in v:
				_nums(x, acc)
		TYPE_DICTIONARY:
			var ks: Array = v.keys()
			ks.sort()
			for k in ks:
				_nums(v[k], acc)


func test_자료의_숫자를_비트까지_같게_읽음() -> bool:
	var F := _fix()
	for f in F.data:
		var acc := PackedStringArray()
		_nums(Num.parse_json(FileAccess.get_file_as_string("res://data/" + f)), acc)
		eq(acc.size(), int(F.data[f].n), f + "의 숫자 수")
		eq("".join(acc).sha256_text(), F.data[f].sha, f + "의 숫자")
	return true


func test_안정_정렬() -> bool:
	# 고도 sort_custom은 같은 값의 차례를 지키지 않음(설계 15장). 같은 열쇠가 많은 2천 개로 봄
	var a := []
	for i in 2000:
		a.append([i % 7, i])
	Num.stable_sort(a, func(x, y): return x[0] - y[0])
	var ok_order := true
	for i in range(1, a.size()):
		if a[i - 1][0] > a[i][0] or (a[i - 1][0] == a[i][0] and a[i - 1][1] > a[i][1]):
			ok_order = false
	ok(ok_order, "같은 값은 넣은 차례 그대로")
	return true


func test_조사() -> bool:
	eq(Text.josa("두루미", "이/가"), "두루미가", "받침 없음")
	eq(Text.josa("황새", "을/를"), "황새를", "받침 없음")
	eq(Text.josa("물", "으로/로"), "물로", "ㄹ 받침")
	eq(Text.josa("논", "이/가"), "논이", "받침")
	eq(Text.join_names(["두루미", "쇠기러기", "황새"]), "두루미, 쇠기러기와 황새", "이름 잇기")
	return true
