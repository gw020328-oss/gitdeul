extends TestCase
## ShotKit과 bench.gd의 순수한 부품(명령줄 읽기, 통계). 화면 없이 돎.


func test_명령줄_읽기() -> bool:
	var a := ShotKit.parse_args(PackedStringArray(["--set=blank", "--out=/a/b=c", "--list", "x", "-y"]))
	eq(a["set"], "blank", "값 있는 것")
	eq(a["out"], "/a/b=c", "값 안의 = 는 그대로")
	eq(a["list"], "true", "값 없는 것")
	eq(a.size(), 3, "-- 가 아닌 것은 버림")
	return true


func test_가운데_값과_흔들림() -> bool:
	var s := ShotKit.stats([3.0, 1.0, 2.0])
	near(s["median"], 2.0, 1e-9, "홀수 개의 가운데 값")
	near(s["min"], 1.0, 1e-9, "가장 작은 값")
	near(s["max"], 3.0, 1e-9, "가장 큰 값")
	near(s["spread_pct"], 100.0, 1e-9, "흔들림 (3-1)/2")
	var e := ShotKit.stats([2.0, 4.0, 6.0, 8.0])
	near(e["median"], 5.0, 1e-9, "짝수 개의 가운데 값")
	near(e["mean"], 5.0, 1e-9, "평균")
	near(e["stdev"], sqrt(5.0), 1e-9, "표준편차")
	eq(ShotKit.stats([])["n"], 0, "빈 목록")
	near(ShotKit.stats([4.0, 4.0, 4.0])["spread_pct"], 0.0, 1e-9, "같은 값이면 흔들림 0")
	return true


func test_빠르기_표_줄() -> bool:
	var row := {"scene": "s", "tier": "pc_mid", "size": "1920x1080", "scale_3d": 1.0, "median_ms": 3.456, "spread_pct": 2.04,
		"p95_ms": 5.0, "fps": 289.4, "draws": 16, "prims": 214}
	eq(load("res://tools/bench.gd").format_row(row), "| s | pc_mid | 1920x1080 | 1.00 | 3.46 | 2.0 | 5.00 | 289 | 16 | 214 |", "표 줄")
	return true
