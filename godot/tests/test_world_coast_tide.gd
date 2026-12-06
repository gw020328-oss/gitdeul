extends TestCase
## 바닷가 물때의 셈(바닷가 세션). 화면 없이.

const DL := 420.0


func test_가운데와_오르내림() -> bool:
	var lo := 9.0
	var hi := -9.0
	for i in 2000:
		var l := Tide.level_at(i / 2000.0 * 4.0)
		lo = minf(lo, l)
		hi = maxf(hi, l)
	near(lo, -0.115, 1e-3, "가장 낮은 물")
	near(hi, 0.015, 1e-3, "가장 높은 물")
	near(Tide.MEAN, -0.05, 1e-9, "가운데는 웹 판의 물높이")
	return true


func test_홀수_날_한낮은_썰물() -> bool:
	for day in [1, 3, 5, 7, 9, 31]:
		var l := Tide.level(day, 0.4 * DL, DL)
		near(l, -0.115, 1e-6, "날 %d 한낮의 물" % day)
		ok(Tide.is_low(day, 0.4 * DL, DL), "날 %d 한낮은 썰물" % day)
	return true


func test_짝수_날_한낮은_밀물_썰물은_새벽과_해질녘() -> bool:
	for day in [2, 4, 6]:
		near(Tide.level(day, 0.4 * DL, DL), 0.015, 1e-6, "날 %d 한낮은 가장 높은 물" % day)
		near(Tide.level(day, 0.0667 * DL, DL), -0.115, 2e-3, "날 %d 새벽 썰물" % day)
		near(Tide.level(day, 0.7333 * DL, DL), -0.115, 2e-3, "날 %d 해 질 녘 썰물" % day)
	return true


func test_날이_바뀔_때_이어짐() -> bool:
	for day in [1, 2, 3, 10]:
		near(Tide.level(day, DL, DL), Tide.level(day + 1, 0.0, DL), 1e-9, "날 %d 끝과 다음 날 처음" % day)
	return true


func test_잠김() -> bool:
	# 칸 높이(데이터 base.json의 vis.h): 갯골 -0.2, 양식장 -0.08, 펄 -0.03, 섞인 바닥 -0.015, 모래 0, 언덕 0.12
	var low := Tide.level(1, 0.4 * DL, DL)
	var high := Tide.level(2, 0.4 * DL, DL)
	ok(Tide.covers(-0.2, low), "갯골은 썰물에도 물")
	ok(not Tide.covers(-0.08, low), "양식장은 썰물 끝에 드러남")
	ok(not Tide.covers(-0.03, low), "펄은 썰물에 드러남")
	ok(Tide.covers(-0.03, high), "펄은 밀물에 잠김")
	ok(Tide.covers(-0.015, high), "섞인 바닥은 밀물에 잠김")
	ok(Tide.covers(0.0, high), "모래는 가장 높은 물에 얇게 잠김")
	ok(not Tide.covers(0.12, high), "모래 언덕은 늘 마름")
	return true


func test_오르내림_방향과_비율() -> bool:
	ok(Tide.rising(1, 0.55 * DL, DL), "썰물 뒤는 오름")
	ok(not Tide.rising(1, 0.2 * DL, DL), "밀물 뒤는 내림")
	near(Tide.fraction(Tide.level(1, 0.4 * DL, DL)), 0.0, 1e-6, "썰물 끝은 0")
	near(Tide.fraction(Tide.level(2, 0.4 * DL, DL)), 1.0, 1e-6, "밀물 끝은 1")
	return true
