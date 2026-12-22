extends TestCase
## 냇가 학생 모델(GD-57): 파이썬 값과 같은가, 고르는 자료(config.json modelUse.stream)대로 판단을 맡는가

const CHECK := "model/stream/results/student_check.json"


func test_파이썬_로짓과_같음() -> bool:
	var repo := ProjectSettings.globalize_path("res://").path_join("..").simplify_path()
	var p := repo.path_join(CHECK)
	if not FileAccess.file_exists(p):
		print("  저장소 밖이라 건너뜀")
		return true
	var C: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(p))
	var sm := FieldModel.shared_at(FieldModel.STREAM_PATH)
	eq(sm.species_ids, ["eoreumchi", "gamdol", "ssogari", "ayu", "pirami", "galgyeoni", "beodeulchi"], "일곱 종")
	# 고도의 JSON 읽기는 소수를 마지막 자리(1ulp)까지 맞추지 못함(0.09484619535887741 과 0.0948461953588774 를 같은 값으로 읽음).
	# 그래서 입력이 갈림 문턱과 1e-12 안으로 붙은 지점은 갈림이 뒤집힐 수 있음. 그런 지점은 세어 따로 적고, 나머지는 1e-4 안
	var ties := 0
	for id in sm.species_ids:
		var worst := 0.0
		for i in C.X.size():
			var x := PackedFloat64Array(C.X[i])
			var d := absf(sm.logit(id, x) - float(C.logit[id][i]))
			if d > 1e-4 and _tie(sm._trees[id][0], x):
				ties += 1
				continue
			worst = maxf(worst, d)
		ok(worst < 1e-4, "%s 50곳의 로짓 차이 %.7f" % [id, worst])
	ok(ties <= 2, "문턱에 붙은 지점 %d곳(7종 x 50곳 가운데)" % ties)
	return true


## 이 입력이 지나는 길에 문턱과 1e-12 안으로 붙은 갈림이 있는가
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
	var sm := FieldModel.shared_at(FieldModel.STREAM_PATH)
	var x := sm.features({"bankwood": 2, "farm": 2, "village": 3, "riffle": 2, "pool": 1, "bank": 27})
	eq(x.size(), 13, "땅 6 x 2창 + 조사 차례")
	ok(absf(x[0] - 2.0 / 7.0) < 1e-12 and absf(x[6] - 2.0 / 7.0) < 1e-12, "숲 비율은 물가 숲 / 셈한 칸(둔치, 여울, 깊은 물 빼고)")
	eq(x[12], 1.0, "조사 차례 1(상반기)")
	ok(sm.no_land({"riffle": 3, "pool": 2, "bank": 30}), "여울과 깊은 물만 있는 판은 땅이 없음")
	return true


func test_고르는_자료대로() -> bool:
	var c := Content.new()
	var st := Store.new(c, "user://test_stream_model.json")
	var rl := Rules.new(c, st, FieldModel.shared())
	var n := {"bankwood": 2, "farm": 2, "village": 3, "riffle": 2, "pool": 1, "bank": 27, "cells": 37}
	var before := rl.score("pirami", n)
	ok(not rl.is_m("pirami"), "모델을 꽂지 않으면 규칙(웹 판, 금본)")
	rl.set_model("stream", FieldModel.shared_at(FieldModel.STREAM_PATH))
	for id in ["ssogari", "ayu", "pirami", "galgyeoni", "beodeulchi"]:
		ok(rl.is_m(id), id + "는 모델")
		eq(rl.basis_kind(id), "model", id + " 근거는 모델")
		eq(rl.score(id, n), rl.model("stream").model_score(id, n) * rl.lit_part(id, n), id + " 점수는 모델 점수 x 문헌 규칙")
	ok(not rl.is_m("gamdol"), "감돌고기는 규칙")
	ok(not rl.is_m("eoreumchi"), "어름치는 규칙(검증표: 규칙 0.819, 모델 0.780)")
	for id in ["eoreumchi", "gamdol", "otter", "mandarin"]:
		eq(rl.basis_kind(id), "literature", id + " 근거는 문헌 규칙")
		eq(rl.score(id, n), rl._base_score(id, n), id + " 점수는 규칙 그대로")
	eq(rl.basis_kind("ghostcrab"), "temp", "모델이 없는 구역은 임시 규칙")
	ok(rl.uses_model("crane") and rl.is_f("crane") and not rl.is_m("crane"), "들녘 종은 들녘 길")
	ok(not rl.is_m("otter") and not rl.is_m("mandarin"), "수달, 원앙은 모델에 없음")
	var keep: Dictionary = rl.CFG.modelUse.stream.duplicate()
	rl.CFG.modelUse.stream.pirami = "rule"
	eq(rl.score("pirami", n), before, "자료에서 rule 로 바꾸면 규칙 점수")
	rl.CFG.modelUse.stream = keep
	var only := {"riffle": 3, "pool": 2, "bank": 32, "cells": 37}
	rl.set_model("stream", null)
	var rule_only := rl.score("ayu", only)
	rl.set_model("stream", FieldModel.shared_at(FieldModel.STREAM_PATH))
	eq(rl.score("ayu", only), rule_only, "땅으로 셀 칸이 없는 판은 규칙")
	ok(rl.why("ayu", n).begins_with("예보는"), "까닭은 모델의 방향 (%s)" % rl.why("ayu", n))
	return true


func test_여울과_깊은_물이_듣는다() -> bool:
	var c := Content.new()
	var st := Store.new(c, "user://test_stream_model.json")
	var rl := Rules.new(c, st, FieldModel.shared())
	rl.set_model("stream", FieldModel.shared_at(FieldModel.STREAM_PATH))
	var n := {"bankwood": 2, "farm": 2, "village": 3, "riffle": 2, "pool": 1, "bank": 27, "cells": 37}
	var more := n.duplicate()
	more.riffle = 5
	more.pool = 5
	more.bank = 20
	for id in ["ssogari", "ayu", "pirami", "galgyeoni"]:
		ok(rl.score(id, more) > rl.score(id, n), id + ": 여울과 깊은 물을 늘리면 오름")
	# 어름치는 처음 판에서 모델 점수가 0(마을 3, 논밭 2). 땅이 맞는 판에서 여울과 깊은 물이 들음
	var wood := {"bankwood": 8, "riffle": 2, "pool": 1, "bank": 26, "cells": 37}
	var wood2 := wood.duplicate()
	wood2.riffle = 5
	wood2.pool = 5
	wood2.bank = 19
	ok(rl.score("beodeulchi", wood2) > rl.score("beodeulchi", wood), "버들치: 깊은 물을 늘리면 오름")
	var none := n.duplicate()
	none.riffle = 0
	none.pool = 0
	none.bank = 30
	eq(rl.score("pirami", none), 0.0, "피라미: 여울이 없으면 0(규칙의 여울 몫이 0)")
	# 크기는 규칙 그대로: 땅 칸을 빼고 셈한 규칙과 같음
	eq(rl.lit_part("ayu", n), rl.generic_score(rl._lit_sp("ayu"), n), "은어의 문헌 몫은 여울 likes 만의 규칙")
	ok(absf(rl.lit_part("pirami", n) - 2.0 / 3.0) < 1e-9, "피라미: 여울 2 / 필요 3")
	# 물고기 길은 보가 있을 때만 셈(규칙 그대로)
	var w := n.duplicate()
	w.weir = 1
	w.bank = 26
	var wf := w.duplicate()
	wf["@fishway"] = 1
	ok(rl.lit_part("ayu", wf) > rl.lit_part("ayu", w), "은어: 보에 물고기 길을 놓으면 문헌 몫이 오름")
	return true


func test_근거_글은_셈에_드는_칸만() -> bool:
	var c := Content.new()
	var st := Store.new(c, "user://test_stream_model.json")
	var rl := Rules.new(c, st, FieldModel.shared())
	rl.set_model("stream", FieldModel.shared_at(FieldModel.STREAM_PATH))
	eq(rl.lit_keys("ayu"), ["riffle", "fishway"], "은어의 문헌 몫: 여울과 물고기 길(보 꺼림은 땅이라 모델 몫)")
	eq(rl.lit_keys("beodeulchi"), ["pool"], "버들치의 문헌 몫: 깊은 물")
	if Game.rules == null or Game.rules.model("stream") == null:
		print("  게임의 냇가 모델이 없어 글은 건너뜀")
		return true
	var s := UiAiPanel.model_basis_text("stream")
	ok(s.contains("관찰 기록으로 둘레의 땅(물가 숲, 논밭, 마을, 보)을 보고, 여울, 깊은 물, 물고기 길은 연구에 나온 대로 더해 내다봐요."), "모델 땅과 문헌 몫 (%s)" % s)
	for w in ["둔치", "정자", "쉴 자리", "물가 풀숲"]:
		ok(not s.contains(w), w + "는 셈에 없어 적지 않음")
	ok(s.contains("어름치, 감돌고기, 수달, 원앙은 연구에 나온 대로 내다봐요."), "규칙 종")
	return true
