extends TestCase
## 봄 냇가의 냇물 셈(G12): StreamBrook 이 웹 판 world3d.js(615df0a)의 brookZ, brookAt 과 같은 값을 내는지.
## 기준 값은 world/zones/stream/dev/brook_golden.js 로 웹 판 원문을 node 로 돌려 뽑은 것(12월 6일).

const GOLDEN := "res://world/zones/stream/dev/brook_golden.json"
const KEYS := ["d", "hw", "dc", "bed", "out", "rif", "pol", "fx", "fz", "sp", "curv"]


func test_웹_판과_같은_값() -> bool:
	var g: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(GOLDEN))
	var b := StreamBrook.new(g.zoneR, g.WL)
	var worst := {}
	for k in KEYS + ["zc"]:
		worst[k] = 0.0
	for row: Dictionary in g.rows:
		var o := b.at(row.x, row.z)
		worst["zc"] = maxf(worst["zc"], absf(b.z_at(row.x) - row.zc))
		for k in KEYS:
			worst[k] = maxf(worst[k], absf(float(o[k]) - float(row[k])))
	ok(g.rows.size() > 500, "금본 줄이 넉넉함")
	for k in worst:
		near(worst[k], 0.0, 2e-4 if k == "curv" else 2e-6, "가장 큰 차이 %s" % k)
	return true


func test_물줄기의_모양() -> bool:
	var c := Content.new()
	var b := StreamBrook.new(WorldHex.SQ3 * WorldHex.R * 3.5, c.vis_wl())
	var mid := b.at(0.0, b.z_at(0.0))
	ok(mid.bed < c.vis_wl(), "가운데 바닥은 물 높이 아래")
	near(b.carve(mid), mid.bed, 1e-9, "물줄기 안은 바닥 높이")
	ok(b.carve(b.at(0.0, b.z_at(0.0) + 1.0)) > c.vis_wl(), "물줄기 밖은 물 높이 위")
	ok(b.at(12.0, b.z_at(12.0)).hw > mid.hw * 1.5, "판 밖에서 넓어짐")
	ok(mid.fx > 0.0, "x 가 커지는 쪽으로 흐름")
	return true
