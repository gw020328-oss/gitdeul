extends TestCase
## 금본 비교의 작은 판(끝 기준 2를 확인 명령에서도 지키게): 네 구역 x 세 사람, 씨앗 5, 30일.
## 날마다의 한 줄(tools/golden/dump.gd의 line: 저녁 결산, 다음 아침의 상태 전체, 점수, 설명)의 sha256이
## 웹 판(tools/golden/dump_web.js --sha)과 같은가. 전체 비교(씨앗 열 개, 84일)는 tools/golden/README.md.

const Driver := preload("res://tools/golden/driver.gd")
const Dump := preload("res://tools/golden/dump.gd")


func test_날마다의_상태가_웹_판과_같음() -> bool:
	var F: Dictionary = Num.parse_json(FileAccess.get_file_as_string("res://tests/fixtures/core/golden_days.json"))
	var dr := Driver.new()
	var days := int(F.days)
	for name in F.sha:
		var zp: PackedStringArray = name.split("_")
		var got := []
		for seed in F.seeds:
			dr.run(zp[0], zp[1], int(seed), days, false, func(d, res, st): got.append(Dump.line(dr, zp[0], zp[1], int(seed), d, res, st).sha256_text()))
		var want: Array = F.sha[name]
		var first := -1
		for i in want.size():
			if i >= got.size() or got[i] != want[i]:
				first = i
				break
		eq(first, -1, name + ": 처음 다른 날(-1이면 모두 같음)")
	return true
