extends SceneTree
## 점수 기여표를 실험의 전체 기준 답(golden_contrib.json, 7,847줄)과 견주고 걸린 시간을 잼. 확인 명령에 넣지 않음.
##   godot --headless --no-header --path godot --script res://tests/fixtures/core/contrib_full.gd -- <golden_contrib.json>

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



func _initialize() -> void:
	var G: Dictionary = Num.parse_json(FileAccess.get_file_as_string(OS.get_cmdline_user_args()[0]))
	var fm := FieldModel.shared()
	fm.clear_cache()
	var same := 0
	var unk := 0
	var shown := 0
	var bad := 0
	var t0 := Time.get_ticks_usec()
	for r in G.rows:
		var e: String = compare(fm, r)
		if e == "":
			same += 1
		else:
			bad += 1
			if bad <= 5:
				print("다름 ", r.set, " ", r.i, " ", r.sp, ": ", e)
		if r.state == "unknown":
			unk += 1
	var ms := (Time.get_ticks_usec() - t0) / 1000.0
	print("견준 줄 %d, 같음 %d, 다름 %d (모름 %d줄)" % [G.rows.size(), same, bad, unk])
	print("한 줄(종 하나, 판 하나) 평균 %.2fms, 일곱 종 한 판으로 치면 %.1fms" % [ms / G.rows.size(), ms / G.rows.size() * 7.0])
	quit(0 if bad == 0 else 1)
