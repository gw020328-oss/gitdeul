extends TestCase
## 가을 바닷가 학생 모델(GD-57, 터 꼬리표를 더한 수축 섞기, 바탕 장소 유부도): 파이썬 값과 같은가, 고르는 자료(config.json modelUse.coast)대로 판단을 맡는가.
## 기준 다섯을 칸 개수 짝과 걸음 두 판 모음에서 모두 넘은 종은 저어새와 칠면초(reports/선생을 학생으로 옮기기 (계획).md). 나머지 아홉 종은 문헌 규칙

const RES := "model/coast/results/coast_pick_tag.json"
const PATH := "res://data/student_coast.json"
const START := {"mud": 2, "mixed": 24, "sand": 1, "channel": 4, "dune": 1, "farmflat": 5, "cells": 37}
const MODEL := ["spoonbill", "suaeda"]
const RULE := ["ghostcrab", "spoonbillsandpiper", "seal", "rugosa", "fiddler", "sandbubbler", "reed", "mudcrab", "heron"]


func _rules() -> Rules:
	var c := Content.new()
	var st := Store.new(c, "user://test_coast_model.json")
	var rl := Rules.new(c, st, FieldModel.shared())
	rl.set_model("coast", FieldModel.shared_at(PATH))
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
	eq(fm.species_ids, MODEL, "모델은 두 종")
	eq(str(R.check.site), "유부도", "점검 값의 바탕 장소")
	# 점검 값은 판 모음의 판 40개에서 파이썬 수축 섞기(유부도의 터 꼬리표, 새의 조사 조건은 표준값)의 로짓
	for id in MODEL:
		var worst := 0.0
		for i in R.check.X.size():
			worst = maxf(worst, absf(fm.logit(id, PackedFloat64Array(R.check.X[i])) - float(R.check.logit[id][i])))
		ok(worst < 1e-5, "%s 40곳의 로짓 차이 %.8f" % [id, worst])
		var s0: Dictionary = R.species[id].candidates[R.species[id].pick].start
		ok(absf(fm.model_score(id, START) - float(s0.model)) < 1e-3, "%s 처음 판 모델 점수 %.4f (파이썬 %.3f)" % [id, fm.model_score(id, START), float(s0.model)])
		ok(absf(fm.ratio(id, START) - float(s0.r)) < 0.01, "%s 처음 판 r %.3f (파이썬 %.2f)" % [id, fm.ratio(id, START), float(s0.r)])
		eq(fm.basis_of(id).come, "모델", id + " 올 가능성의 근거")
	return true


func test_판에서_만든_입력() -> bool:
	var fm := FieldModel.shared_at(PATH)
	var x := fm.features(START)
	eq(x.size(), 4, "땅 넷 x 1km 창 하나(터 꼬리표와 조사 조건은 base 에 접음)")
	# 갯골은 땅 짝이 없어 몫을 셀 때 빠짐: 33칸으로 나눔. 모래 언덕과 양식장·염전은 갯벌 밖
	ok(absf(x[0] - 2.0 / 33.0) < 1e-12 and absf(x[1] - 24.0 / 33.0) < 1e-12, "펄 2/33, 섞인 바닥 24/33")
	ok(absf(x[3] - 6.0 / 33.0) < 1e-12, "갯벌 밖 6/33")
	ok(fm.no_land({"channel": 37}), "갯골만 있는 판은 땅이 없음")
	for id in MODEL:
		ok(not fm.unknown_sp(id, START), id + " 처음 판은 모름이 아님")
	return true


func test_고르는_자료대로() -> bool:
	var rl := _rules()
	var n := START.duplicate()
	for id in MODEL:
		ok(rl.is_m(id), id + "는 모델")
		eq(rl.basis_kind(id), "model", id + " 근거는 모델")
		eq(rl.score(id, n), rl.model("coast").model_score(id, n) * rl.lit_part(id, n), id + " 점수는 모델 점수 x 문헌 규칙")
	for id in RULE:
		ok(not rl.is_m(id), id + "는 규칙")
		eq(rl.basis_kind(id), "literature", id + " 근거는 문헌 규칙")
		eq(rl.score(id, n), rl._base_score(id, n), id + " 점수는 규칙 그대로")
	var keep: Dictionary = rl.CFG.modelUse.coast.duplicate()
	rl.CFG.modelUse.coast.suaeda = "rule"
	eq(rl.score("suaeda", n), rl._base_score("suaeda", n), "자료에서 rule 로 바꾸면 규칙 점수")
	rl.CFG.modelUse.coast = keep
	var only := {"channel": 37, "cells": 37}
	eq(rl.score("spoonbill", only), rl._base_score("spoonbill", only), "땅으로 셀 칸이 없는 판은 규칙")
	return true


func test_처음_판의_단계() -> bool:
	var rl := _rules()
	# 모델: 저어새 0.736(높음), 칠면초 0.6998(보통, 높음 금 0.7 바로 밑). 1.0 규칙은 저어새 0.625(보통), 칠면초 0.3(낮음)
	eq(rl.level(rl.score("spoonbill", START)), 2, "저어새는 처음 판에서 높음")
	eq(rl.level(rl.score("suaeda", START)), 1, "칠면초는 처음 판에서 보통")
	ok(absf(rl.score("suaeda", START) - 0.6998334) < 1e-6, "칠면초 처음 점수 %.7f" % rl.score("suaeda", START))
	rl.set_model("coast", null)
	eq(rl.level(rl.score("spoonbill", START)), 1, "모델이 없으면(1.0) 저어새는 보통")
	eq(rl.level(rl.score("suaeda", START)), 0, "모델이 없으면(1.0) 칠면초는 낮음")
	return true


func test_바닷가의_문헌_몫() -> bool:
	var rl := _rules()
	# 저어새는 갯골을 좋아함(문헌, 땅 짝 없음): 문헌 몫은 갯골만. 칠면초는 문헌 몫이 없음
	eq(rl.lit_keys("spoonbill"), ["channel"], "저어새의 문헌 몫은 갯골")
	eq(rl.lit_keys("suaeda"), [], "칠면초는 문헌 몫이 없음")
	eq(rl.lit_part("spoonbill", START), 1.0, "처음 판의 갯골 4칸이면 넉넉함")
	var nc := START.duplicate()
	nc.channel = 0
	nc.mixed = 28
	ok(rl.lit_part("spoonbill", nc) < 1.0, "갯골이 없으면 저어새의 문헌 몫이 줄어듦")
	# 묶은 방향(펄 +, 갯벌 밖 -)은 입력 하나만 바꿀 때 지켜짐
	var fm: FieldModel = rl.model("coast")
	var x := fm.features(START)
	for id in MODEL:
		for k in 4:
			var d := 0.02 * (k + 1)
			var up := x.duplicate()
			up[0] += d
			ok(fm.logit(id, up) >= fm.logit(id, x), "%s: 펄 몫 +%.2f 이면 내려가지 않음" % [id, d])
			var dn := x.duplicate()
			dn[3] += d
			ok(fm.logit(id, dn) <= fm.logit(id, x), "%s: 갯벌 밖 몫 +%.2f 이면 오르지 않음" % [id, d])
	return true


func test_근거_글() -> bool:
	if Game.rules == null or Game.rules.model("coast") == null:
		print("  게임의 바닷가 모델이 없어 건너뜀")
		return true
	var s := UiAiPanel.model_basis_text("coast")
	print("  ", s)
	ok(s.contains("저어새, 칠면초"), "모델 두 종 (%s)" % s)
	for id in MODEL:
		var w: String = Game.rules.why(id, START)
		print("  ", id, ": ", w)
		ok(w.begins_with("모델은 둘레에 펄이 많을수록 오기 쉽다고 봐요."), id + "의 까닭은 묶은 방향")
	return true
