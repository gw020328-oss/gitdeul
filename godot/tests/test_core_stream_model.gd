extends TestCase
## 냇가 학생 모델(core/stream_model.gd)이 파이썬과 같은 답을 내는가(GD-57).
## 기준 값은 GD-32의 파이썬(model/stream/stream_fish.py)이 뽑은 것:
## - ROWS: model/stream/results/student_check.json의 조사 지점 50곳 가운데 여섯 곳(0, 10, 20, 30, 40, 44번째)의 입력 13개와 scikit-learn 로짓(소수 여섯째 자리. 내보낸 나무와 파이썬의 차이는 가장 커도 0.000013)
## - BOARDS: model/stream/results/scores.json의 boards 가운데 "둔치 안 셈" 판 셋의 점수(셋째 자리)와 기록과의 거리 r(둘째 자리)
## 파이썬 쪽은 반올림해 적었으므로 그 반올림만큼만 너그럽게 봄.

## 입력은 17자리 숫자라 GDScript 글자로 적으면 끝자리(1 ulp)가 달라져 나무의 갈림이 바뀔 수 있음(지점 2의 풀밭_1이 문턱과 1 ulp 차이).
## 그래서 JSON 글로 두고 Num.parse_json(text, true)로 꼭 맞게 읽음. 44번째는 모델 파일을 빠른 길로 읽으면 어름치가 어긋나는 지점(stream_model.gd의 shared 설명)
const ROWS_JSON := """[
{"x": [0.7104315324498811, 0.1440706761807678, 0.1264695888549099, 0.0180088345225959, 0.001019367991845, 0.0, 0.7815968317606219, 0.1680682540458611, 0.0440522172786388, 0.0062093580403852, 7.333887449273945e-05, 0.0, 1.0], "logit": {"eoreumchi": -3.505956, "gamdol": -6.171557, "ssogari": -6.962817, "ayu": -5.095677, "pirami": 1.116954, "galgyeoni": 3.261861, "beodeulchi": 0.501603}},
{"x": [0.9347004856988668, 0.0475580140313005, 0.0159875876956287, 0.0017539125742039, 0.0, 0.0, 0.973324895952491, 0.0211745807676394, 0.0046243337308637, 0.0008761895490057, 0.0, 0.0, 1.0], "logit": {"eoreumchi": -4.846543, "gamdol": -8.410088, "ssogari": -8.150768, "ayu": -7.935606, "pirami": -4.606454, "galgyeoni": 0.909021, "beodeulchi": -2.338289}},
{"x": [0.6706017269293039, 0.09484619535887741, 0.1925256341068537, 0.0408121964382083, 0.0012142471667566, 0.0, 0.8419547254681465, 0.07055199726201519, 0.0745611890676184, 0.0128831956192245, 4.8892582995159634e-05, 0.0, 1.0], "logit": {"eoreumchi": -3.194637, "gamdol": -6.669164, "ssogari": -7.360602, "ayu": -4.572622, "pirami": -0.830281, "galgyeoni": 2.453182, "beodeulchi": -0.986939}},
{"x": [0.7685509983810038, 0.0686049649217485, 0.125809498111171, 0.0368996222342147, 0.0001349163518618, 0.0, 0.9154891702928666, 0.0355204615459834, 0.0373050408253068, 0.0094851611010609, 0.0022001662347821, 0.0, 1.0], "logit": {"eoreumchi": -5.707151, "gamdol": -6.267338, "ssogari": -6.998653, "ayu": -5.132197, "pirami": -0.799576, "galgyeoni": 2.015772, "beodeulchi": -0.781088}},
{"x": [0.7562736103615758, 0.0948461953588774, 0.1177819751753912, 0.0284673502428494, 0.0026308688613059, 0.0, 0.8498065081412612, 0.06598194075985099, 0.0702898727091294, 0.0124613624747487, 0.0014603159150096, 0.0, 1.0], "logit": {"eoreumchi": 0.280368, "gamdol": -6.225567, "ssogari": -6.07494, "ayu": -4.998522, "pirami": 0.500677, "galgyeoni": 2.596784, "beodeulchi": -0.833644}},
{"x": [0.7967485159201295, 0.09106853750674569, 0.0936994063680518, 0.01828116567728, 0.0002023745277927, 0.0, 0.8830773724048969, 0.047776669019397804, 0.0565385645094555, 0.0105872903838197, 0.0020201036824299, 0.0, 1.0], "logit": {"eoreumchi": -0.100034, "gamdol": -7.169209, "ssogari": -6.427063, "ayu": -4.751233, "pirami": -0.575461, "galgyeoni": 3.042156, "beodeulchi": -0.885361}}]"""

const BOARDS := [
	{"name": "데모 처음 땅 (둔치 27)", "counts": {"riffle": 2, "pool": 1, "bankwood": 2, "farm": 2, "village": 3, "bank": 27}, "score": {"eoreumchi": 0.0, "gamdol": 0.234, "ssogari": 0.162, "ayu": 0.312, "pirami": 0.601, "galgyeoni": 0.242, "beodeulchi": 0.86}, "r": {"eoreumchi": 1.99, "gamdol": 2.29, "ssogari": 1.95, "ayu": 2.59, "pirami": 1.4, "galgyeoni": 1.35, "beodeulchi": 1.23}},
	{"name": "물가 숲 10, 마을 1", "counts": {"riffle": 4, "pool": 2, "bankwood": 10, "farm": 2, "village": 1, "bank": 18}, "score": {"eoreumchi": 0.291, "gamdol": 0.322, "ssogari": 0.06, "ayu": 0.28, "pirami": 0.272, "galgyeoni": 0.5, "beodeulchi": 0.838}, "r": {"eoreumchi": 1.44, "gamdol": 1.29, "ssogari": 1.14, "ayu": 1.46, "pirami": 0.88, "galgyeoni": 0.84, "beodeulchi": 0.81}},
	{"name": "논밭 10, 마을 6, 보 2", "counts": {"riffle": 1, "pool": 1, "bankwood": 1, "farm": 10, "village": 6, "weir": 2, "bank": 16}, "score": {"eoreumchi": 0.0, "gamdol": 0.059, "ssogari": 0.145, "ayu": 0.052, "pirami": 0.218, "galgyeoni": 0.104, "beodeulchi": 0.185}, "r": {"eoreumchi": 2.88, "gamdol": 2.76, "ssogari": 2.97, "ayu": 2.7, "pirami": 2.67, "galgyeoni": 2.5, "beodeulchi": 2.26}},
]


func test_학생_모델의_꼴() -> bool:
	var sm := StreamModel.shared()
	eq(sm.M.zone, "stream", "냇가 파일")
	eq(sm.species_ids, ["eoreumchi", "gamdol", "ssogari", "ayu", "pirami", "galgyeoni", "beodeulchi"], "일곱 종, id는 species.json과 같음")
	eq(sm.features({"bankwood": 1}).size(), 13, "입력은 땅 6 x 2창 + 조사 차례 1")
	ok(not sm.has("otter"), "수달은 모델이 없음(임시 규칙)")
	return true


func test_복사본이_원본과_같음() -> bool:
	var src := ProjectSettings.globalize_path("res://").path_join("../model/export/student_stream.json").simplify_path()
	if not FileAccess.file_exists(src):
		return true   # 내보낸 판처럼 저장소가 없는 곳
	eq(FileAccess.get_file_as_string("res://data/student_stream.json"), FileAccess.get_file_as_string(src), "godot/data/student_stream.json은 model/export의 복사본")
	return true


func test_같은_입력에서_파이썬과_같은_로짓() -> bool:
	var sm := StreamModel.shared()
	var rows: Array = Num.parse_json(ROWS_JSON, true)
	eq(rows.size(), 6, "지점 수")
	for i in rows.size():
		var x := PackedFloat64Array(rows[i].x)
		for id in sm.species_ids:
			near(sm.logit(id, x), float(rows[i].logit[id]), 2e-5, "지점 %d %s" % [i, id])
	return true


func test_판에서_파이썬과_같은_점수() -> bool:
	var sm := StreamModel.shared()
	for b in BOARDS:
		for id in sm.species_ids:
			near(sm.score(id, b.counts), float(b.score[id]), 0.0006, "%s %s 점수" % [b.name, id])
			near(sm.ratio(id, b.counts), float(b.r[id]), 0.006, "%s %s 기록과의 거리" % [b.name, id])
	return true


func test_둔치_여울_깊은_물은_세지_않음() -> bool:
	var sm := StreamModel.shared()
	var a := {"bankwood": 2, "farm": 2, "village": 3}
	var b := {"bankwood": 2, "farm": 2, "village": 3, "riffle": 5, "pool": 4, "bank": 30}
	eq(sm.features(a), sm.features(b), "땅 지도에 짝이 없는 칸은 입력을 바꾸지 않음")
	return true


func test_땅_칸이_없으면_모름() -> bool:
	var sm := StreamModel.shared()
	var n := {"riffle": 3, "pool": 2, "bank": 20}
	ok(sm.unknown(n), "여울과 깊은 물만 있는 판은 모델이 볼 땅이 없음")
	var s := sm.score("eoreumchi", n)
	ok(s >= 0.0 and s <= 1.0, "그래도 점수는 0~1")
	return true


func test_모자란_것은_문헌_방향만() -> bool:
	var sm := StreamModel.shared()
	var n := {"riffle": 2, "pool": 1, "bankwood": 2, "farm": 2, "village": 3, "bank": 27}
	for id in sm.species_ids:
		var le := sm.lack_and_excess(id, n)
		if le.lack != null:
			ok(sm.dir_of(id, le.lack.T) > 0, "%s 늘리라는 칸은 늘수록 좋은 땅" % id)
		if le.excess != null:
			ok(sm.dir_of(id, le.excess.T) < 0, "%s 줄이라는 칸은 늘수록 나쁜 땅" % id)
	return true
