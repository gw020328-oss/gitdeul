extends TestCase
## 판단 창구 다섯 판의 답이 웹 판과 글자까지 같은가(끝 기준 4).
## 기준 값은 tools/golden/ref_judge.js가 model/connect/judge_check.js의 판을 웹 판 FM.judge로 셈한 것
## (tests/fixtures/core/judge.json). 웹 판과 서버(model/serve/judge.py)가 같은 답인지는 judge_check.js가 봄.


func test_판단_창구_다섯_판() -> bool:
	var fm := FieldModel.shared()
	var cases: Array = Num.parse_json(FileAccess.get_file_as_string("res://tests/fixtures/core/judge.json"))
	eq(cases.size(), 5, "판의 수")
	for c in cases:
		var got := Num.js_json(fm.judge(c.input))
		eq(got, c.answer, "판 " + Num.js_json(c.input))
	return true


func test_학생_모델의_꼴() -> bool:
	var fm := FieldModel.shared()
	eq(fm.mode, "landscape", "판을 둘레 5km까지 줄여 그린 것으로 봄(규원, 11월 30일)")
	eq(fm.species_ids, ["crane", "stork", "swan", "kestrel", "beangoose", "wfgoose", "mallard"], "일곱 종")
	return true
