extends TestCase
## 바닷가 둘레 셈(바닷가 세션). 웹 판 fieldAt의 coast 몫을 옮긴 것이 말이 되는지: 서쪽 바다, 갯벌, 갯골, 둑, 뭍.

const ZR := 3.7585  # 세 겹 판의 반지름(땅 단위)


func _p() -> Dictionary:
	var fr := maxf(11.5, ZR + 7.7)
	return {
		"zr": ZR, "field_r": fr, "r_in": fr + 1.6, "base_h": -0.015, "base_c": Color("8b7768"), "wl": -0.05,
		"und": func(x: float, z: float, r: float) -> float:
			return (WorldNoise.fbm(x * 0.16 + 4.0, z * 0.16 + 9.0) - 0.5) * 0.26 * WorldNoise.sstep(ZR + 1.2, fr, r),
	}


func test_서쪽은_바다_동쪽은_뭍() -> bool:
	var p := _p()
	var fr: float = p["field_r"]
	var w := CoastField.at(p, -(fr - 0.8), 0.0)
	eq(w["kind"], "sea", "서쪽 끝은 바다")
	ok(w["h"] < -0.2, "바다는 깊음 %f" % w["h"])
	var e := CoastField.at(p, ZR + 5.0, 0.0)
	ok(e["h"] > -0.05, "동쪽은 물보다 높은 뭍")
	ok(["reclaim", "dike", "sand"].has(e["kind"]), "동쪽은 간척지나 둑 %s" % e["kind"])
	return true


func test_갯벌과_갯골이_있음() -> bool:
	var p := _p()
	var kinds := {}
	for xi in range(-115, 0, 2):
		for zi in range(-40, 41, 4):
			var k: String = CoastField.at(p, xi / 10.0, zi / 10.0)["kind"]
			kinds[k] = kinds.get(k, 0) + 1
	ok(kinds.has("flat"), "갯벌 있음")
	ok(kinds.has("creek"), "갯골 있음")
	ok(kinds.has("sea"), "바다 있음")
	return true


func test_갯벌은_물높이_가까이_갯골은_낮음() -> bool:
	var p := _p()
	var flat := CoastField.at(p, -(ZR + 1.0), 0.0)
	near(flat["h"], -0.044, 0.03, "갯벌 높이는 물 가까이")
	var lo := 9.0
	for zi in range(-20, 21):
		lo = minf(lo, CoastField.at(p, CoastField.creek_x1(zi / 4.0, ZR), zi / 4.0)["h"])
	ok(lo < -0.1, "갯골은 물보다 낮음 %f" % lo)
	return true


func test_둑은_솟음() -> bool:
	var p := _p()
	var xd := CoastField.sea_x(0.0, ZR + 1.6)
	var top := CoastField.at(p, xd, 0.0)
	var side := CoastField.at(p, xd + 1.5, 0.0)
	ok(top["h"] > side["h"] + 0.04, "둑 위가 옆보다 높음")
	eq(top["kind"], "dike", "둑")
	return true


func test_들_끝은_먼_들과_이어짐() -> bool:
	var p := _p()
	var fr: float = p["field_r"]
	# 동쪽 들 끝: 높이가 far_y와 가까움
	var x := fr + 0.2
	var f := CoastField.at(p, x, 0.0)
	near(f["h"], CoastField.far_y(p, x, 0.0, maxf(x, p["r_in"])) + 0.006, 0.02, "끝은 먼 들의 높이")
	return true


func test_자리와_마을() -> bool:
	var h := CoastField.hides(ZR)
	eq(h.size(), 2, "탐조대 둘")
	near(h[0].y, 2.0, 1e-9, "첫 탐조대는 z=2")
	eq(CoastField.village(11.5)["n"], 5, "마을 다섯 채")
	return true
