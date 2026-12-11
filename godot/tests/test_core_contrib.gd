extends TestCase
## 점수 기여표(core/contrib.gd, FieldModel.contrib)가 기준 구현(저장소 밖 model/experiments/score_contrib/contrib_ref.py)과 같은 답을 내는가.
## 기준 답 tests/fixtures/core/contrib.json: 실험의 golden_contrib_small.json(판 40곳 x 7종 = 280줄)에 쓰는 열쇠만 남기고,
## 작은 판에 없는 모름 줄을 전체 기준 답(golden_contrib.json, 7,847줄)의 모름 63줄 가운데 5줄마다 하나씩 12줄 더함.
## 전체 견주기는 tests/fixtures/core/contrib_full.gd(확인 명령에 넣지 않음).
## 기준 답의 phi는 소수 여섯째 자리에서 반올림한 값이라 차이 1e-6 안으로 견줌. 동의, 말, 막대는 똑같아야 함.

const FIX := "res://tests/fixtures/core/contrib.json"


static func compare(fm: FieldModel, r: Dictionary) -> String:
	var got := fm.contrib(str(r.sp), r.counts)
	if r.state == "unknown":
		return "" if not got.shown and got.lines.is_empty() and got.bars.is_empty() else "모름인데 보임"
	if not got.shown:
		return "보여야 하는데 숨김"
	for g in 7:
		if absf(float(got.phi[g]) - float(r.phi[g])) > 1e-6:
			return "phi[%d] %s / %s" % [g, got.phi[g], r.phi[g]]
		if int(got.agree[g]) != int(r.agree[g]):
			return "agree[%d] %s / %s" % [g, got.agree[g], r.agree[g]]
	if got.lines != r.lines:
		return "말 %s / %s" % [got.lines, r.lines]
	if got.bars.size() != r.bars.size():
		return "막대 수 %d / %d" % [got.bars.size(), r.bars.size()]
	for k in got.bars.size():
		var p: Dictionary = got.bars[k]
		var q: Dictionary = r.bars[k]
		if int(p.land) != int(q.land) or p.dir != q.dir or p.change != q.change or absf(float(p.len) - float(q.len)) > 1e-9:
			return "막대 %d %s / %s" % [k, p, q]
	return ""


func test_기준_구현과_같은_답() -> bool:
	var F: Dictionary = Num.parse_json(FileAccess.get_file_as_string(FIX))
	var fm := FieldModel.shared()
	eq(FileAccess.get_md5("res://data/student_field.json"), F.model_md5, "기준 답을 만든 학생 모델과 같은 파일")
	fm.clear_cache()
	var bad := []
	var same := 0
	var unk := 0
	for r in F.rows:
		var e := compare(fm, r)
		if e == "":
			same += 1
		elif bad.size() < 5:
			bad.append("%s %d %s: %s" % [r.set, int(r.i), r.sp, e])
		if r.state == "unknown":
			unk += 1
	print("  기여표 금본: %d/%d줄 같음(모름 %d줄)" % [same, F.rows.size(), unk])
	eq(bad, [], "다른 줄")
	ok(unk > 0, "모름 줄이 들어 있음")
	return true


func test_답의_꼴과_잠자리_줄() -> bool:
	var fm := FieldModel.shared()
	# 처음 땅 그대로: 기여가 모두 0이라 바꾼 땅이 없다는 줄. 두루미는 잠자리 줄이 붙음
	var n0 := {"paddy": 14, "grass": 15, "wood": 7, "house": 1}
	for id in fm.species_ids:
		var r := fm.contrib(id, n0)
		if not r.shown:
			continue
		eq(r.lines[0], Contrib.NONE_LINE, id + ": 처음 땅 그대로면 바꾼 땅이 없다는 줄")
		eq(r.bars, [], id + ": 막대 없음")
		for k in ["shown", "phi", "agree", "lines", "bars", "note"]:
			ok(r.has(k), id + ": 열쇠 " + k)
	var crane := fm.contrib("crane", n0)
	eq(crane.lines[-1], "잠잘 물가(습지나 물)가 모자라 낮춰 봤어요.", "두루미, 물가 없음")
	eq(fm.contrib("crane", {"paddy": 14, "grass": 14, "wood": 7, "house": 1, "marsh": 1}).lines[-1], "잠잘 물가(습지나 물)가 조금 있어 덜 낮췄어요.", "두루미, 습지 하나")
	eq(fm.contrib("crane", {"paddy": 14, "grass": 13, "wood": 7, "house": 1, "marsh": 1, "@watergate": 1}).lines[-1], "잠잘 물가(습지나 물)가 있어 올렸어요.", "두루미, 습지와 물꼬(물꼬도 잠자리로 셈)")
	ok(not fm.contrib("swan", n0).lines.any(func(l): return l.begins_with("잠잘")), "두루미가 아니면 잠자리 줄 없음")
	# 모름과 모델 밖
	eq(Game.rules.contrib("stream", "eoreumchi", {}).shown, false, "냇가 이웃은 빈 답")
	# 막대의 문헌 표시
	var r2 := fm.contrib("swan", {"paddy": 6, "grass": 10, "wood": 2, "house": 1, "water": 12, "marsh": 6})
	for b in r2.bars:
		ok(b.has("lit"), "막대에 문헌 표시")
	return true


func test_판이_바뀔_때만_셈함() -> bool:
	var fm := FieldModel.shared()
	fm.clear_cache()
	var n := {"paddy": 10, "grass": 12, "wood": 5, "house": 1, "water": 5, "marsh": 4}
	var t0 := Time.get_ticks_usec()
	for id in fm.species_ids:
		fm.contrib(id, n)
	var cold := (Time.get_ticks_usec() - t0) / 1000.0
	t0 = Time.get_ticks_usec()
	for id in fm.species_ids:
		fm.contrib(id, n)
	var warm := (Time.get_ticks_usec() - t0) / 1000.0
	print("  기여표 일곱 종 한 판: 처음 %.1fms, 기억한 뒤 %.2fms" % [cold, warm])
	ok(warm < cold, "기억한 답이 빠름")
	# warm(따로 도는 일)에서 함께 셈하고 explain_ready가 기다림
	fm.clear_cache()
	ok(not fm.explain_ready("swan", n), "셈 전에는 준비 안 됨")
	fm.warm("swan", n)
	ok(fm.explain_ready("swan", n), "warm 뒤에는 기여표까지 준비됨")
	return true
