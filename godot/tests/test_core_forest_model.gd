extends TestCase
## 여름 숲 학생 모델(GD-57 셋째 판, 수축 섞기): 파이썬 값과 같은가, 고르는 자료(config.json modelUse.forest)대로 판단을 맡는가.
## 기준(reports/숲과 바닷가에 알맞은 모델 찾기.md)을 넘은 종은 오소리, 노루, 다람쥐, 멧토끼. 나머지 다섯 종은 문헌 규칙

const RES := "model/forest/results/forest_pick_shrink.json"
const PATH := "res://data/student_forest.json"
const START := {"broadleaf": 27, "valley": 5, "conifer": 1, "rock": 1, "clearing": 3, "cells": 37}
const MODEL := ["badger", "roedeer", "chipmunk", "hare"]


func _rules() -> Rules:
	var c := Content.new()
	var st := Store.new(c, "user://test_forest_model.json")
	var rl := Rules.new(c, st, FieldModel.shared())
	rl.set_model("forest", FieldModel.shared_at(PATH))
	return rl


func _res() -> Variant:
	var repo := ProjectSettings.globalize_path("res://").path_join("..").simplify_path()
	var p := repo.path_join(RES)
	return Num.parse_json(FileAccess.get_file_as_string(p), true) if FileAccess.file_exists(p) else null


func test_파이썬_로짓과_같음() -> bool:
	var R = _res()
	if R == null:
		print("  저장소 밖이라 건너뜀")
		return true
	var fm := FieldModel.shared_at(PATH)
	eq(fm.species_ids, MODEL, "모델은 네 종")
	# 점검 값은 판 모음의 판 40개에서 파이썬 수축 섞기(조사 조건은 표준값, 문헌 규칙은 곧은 줄)의 로짓. 문턱에 1e-12 안으로 붙은 지점은 따로 셈(냇가 시험과 같음)
	var ties := 0
	for id in MODEL:
		var worst := 0.0
		for i in R.check.X.size():
			var x := PackedFloat64Array(R.check.X[i])
			var d := absf(fm.logit(id, x) - float(R.check.logit[id][i]))
			if d > 1e-4 and _tie(fm._trees[id][0], x):
				ties += 1
				continue
			worst = maxf(worst, d)
		ok(worst < 1e-4, "%s 40곳의 로짓 차이 %.7f" % [id, worst])
		var s0: Dictionary = R.species[id].candidates[R.species[id].pick].start
		ok(absf(fm.model_score(id, START) - float(s0.model)) < 1e-3, "%s 처음 판 모델 점수 %.3f (파이썬 %.3f)" % [id, fm.model_score(id, START), float(s0.model)])
		ok(absf(fm.ratio(id, START) - float(s0.r)) < 0.01, "%s 처음 판 r %.2f (파이썬 %.2f)" % [id, fm.ratio(id, START), float(s0.r)])
	ok(ties <= 2, "문턱에 붙은 지점 %d곳" % ties)
	return true


static func _tie(pm: Array, x: PackedFloat64Array) -> bool:
	for tr in pm[1]:
		var k := 0
		while tr[0][k] >= 0:
			var xv: float = x[tr[0][k]]
			var th: float = tr[1][k]
			if absf(xv - th) < 1e-12:
				return true
			k = tr[2][k] if xv <= th else tr[3][k]
	return false


func test_판에서_만든_입력() -> bool:
	var fm := FieldModel.shared_at(PATH)
	var x := fm.features(START)
	eq(x.size(), 12, "땅 여섯 x 1km, 5km 창(조사 조건은 나무 안에 접음)")
	# 바위는 땅 짝이 없어 몫을 셀 때 빠짐: 36칸으로 나눔. 활엽수림, 침엽수림, 계곡은 숲
	ok(absf(x[0] - 33.0 / 36.0) < 1e-12 and absf(x[6] - 33.0 / 36.0) < 1e-12, "숲 몫 33/36")
	ok(absf(x[1] - 3.0 / 36.0) < 1e-12, "풀덤불 몫 3/36")
	ok(fm.no_land({"rock": 37}), "바위만 있는 판은 땅이 없음")
	for id in MODEL:
		ok(not fm.unknown_sp(id, START), id + " 처음 판은 모름이 아님")
	return true


func test_고르는_자료대로() -> bool:
	var rl := _rules()
	var n := START.duplicate()
	for id in MODEL:
		ok(rl.is_m(id), id + "는 모델")
		eq(rl.basis_kind(id), "model", id + " 근거는 모델")
		eq(rl.score(id, n), rl.model("forest").model_score(id, n) * rl.lit_part(id, n), id + " 점수는 모델 점수 x 문헌 규칙")
	for id in ["scopsowl", "hawkowl", "redsquirrel", "goral", "flyingsquirrel"]:
		ok(not rl.is_m(id), id + "는 규칙")
		eq(rl.basis_kind(id), "literature", id + " 근거는 문헌 규칙")
		eq(rl.score(id, n), rl._base_score(id, n), id + " 점수는 규칙 그대로")
	var keep: Dictionary = rl.CFG.modelUse.forest.duplicate()
	rl.CFG.modelUse.forest.hare = "rule"
	eq(rl.score("hare", n), rl._base_score("hare", n), "자료에서 rule 로 바꾸면 규칙 점수")
	rl.CFG.modelUse.forest = keep
	var only := {"rock": 37, "cells": 37}
	eq(rl.score("badger", only), rl._base_score("badger", only), "땅으로 셀 칸이 없는 판은 규칙")
	return true


func test_숲의_문헌_몫() -> bool:
	var rl := _rules()
	# 오소리와 다람쥐는 바위를 좋아함(문헌, 땅 짝 없음): 문헌 몫은 바위만. 땅에 걸린 줄은 모델 몫(냇가와 같은 꼴)
	eq(rl.lit_keys("badger"), ["rock"], "오소리의 문헌 몫은 바위")
	eq(rl.lit_keys("chipmunk"), ["rock"], "다람쥐의 문헌 몫은 바위")
	eq(rl.lit_keys("hare"), [], "멧토끼는 문헌 몫이 없음")
	eq(rl.lit_keys("roedeer"), [], "노루는 문헌 몫이 없음(좋아하는 칸이 모두 땅에 걸림)")
	ok(absf(rl.lit_part("badger", START) - 1.0 / 3.0) < 1e-9, "바위 1칸이면 1/3(필요 3)")
	eq(rl.lit_part("hare", START), 1.0, "멧토끼의 문헌 몫은 1")
	var r3 := START.duplicate()
	r3.rock = 3
	r3.broadleaf = 25
	eq(rl.lit_part("chipmunk", r3), 1.0, "바위 3칸이면 넉넉함")
	ok(rl.score("chipmunk", r3) > rl.score("chipmunk", START), "다람쥐: 바위를 늘리면 오름")
	# 묶은 방향은 입력 하나만 바꿀 때 지켜짐(판 위의 평균은 파이썬의 기준 5로 잼)
	var fm: FieldModel = rl.model("forest")
	var x := fm.features(START)
	for k in 4:
		var d := 0.02 * (k + 1)
		var up := x.duplicate()
		up[0] += d
		up[6] += d
		ok(fm.logit("badger", up) >= fm.logit("badger", x), "오소리: 숲 몫 +%.2f 이면 내려가지 않음" % d)
		ok(fm.logit("chipmunk", up) >= fm.logit("chipmunk", x), "다람쥐: 숲 몫 +%.2f 이면 내려가지 않음" % d)
		var gr := x.duplicate()
		gr[1] += d
		gr[7] += d
		ok(fm.logit("badger", gr) <= fm.logit("badger", x), "오소리: 풀덤불 몫 +%.2f 이면 오르지 않음" % d)
	return true


func test_근거_글() -> bool:
	if Game.rules == null or Game.rules.model("forest") == null:
		print("  게임의 숲 모델이 없어 건너뜀")
		return true
	var s := UiAiPanel.model_basis_text("forest")
	print("  ", s)
	ok(s.contains("오소리, 노루, 다람쥐, 멧토끼는 관찰 기록으로 둘레의 땅(활엽수림, 침엽수림, 계곡, 풀밭·벤 자리)을 보고, 바위는 연구에 나온 대로 더해 내다봐요."), "모델 종과 문헌 몫 (%s)" % s)
	ok(s.contains("산양, 하늘다람쥐, 소쩍새, 솔부엉이, 청설모는 연구에 나온 대로 내다봐요."), "규칙 다섯 종")
	ok(Game.rules.why("badger", START).begins_with("예보는 둘레에 활엽수림, 침엽수림, 계곡이 많을수록 잘 온다고 봐요. 예보는 풀밭·벤 자리가 많으면 덜 온다고 봐요."), "오소리의 까닭은 묶은 방향")
	eq(Game.rules.why("hare", START), "예보는 둘레의 땅을 보고 내다봐요.", "멧토끼는 묶은 방향이 없음(규칙 줄이 모두 짐작)")
	eq(Game.rules.why("roedeer", START), "예보는 둘레의 땅을 보고 내다봐요.", "노루도 묶은 방향이 없음(규칙 줄이 모두 짐작)")
	return true
