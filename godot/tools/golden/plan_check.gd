extends SceneTree
## 예산 계획기를 파이썬 기준 구현의 1,264건 전부와 견주고, 걸리는 시간을 잼(화면 없이).
##   godot --headless --no-header --path godot --script res://tools/golden/plan_check.gd -- <py_plans.json> <site_boards.json>
## py_plans.json은 model/experiments/plan_budget/out/, site_boards.json은 model/results/(저장소 안).
## 같은지는 상한 없이 봄. 시간은 게임과 같은 상한 100에서, 학생 모델의 기억을 매번 비우고(가장 나쁜 쪽) 잼.


static func board_n(b: Dictionary) -> Dictionary:
	return {"paddy": b.paddy, "grass": b.grass, "wood": b.wood, "water": b.water, "marsh": b.marsh, "greenhouse": b.greenhouse,
		"house": b.house, "reedbed": 0, "@watergate": 0}


static func state_list(c: Dictionary) -> Array:
	var out := []
	for land in Planner.LANDS:
		out.append(int(c[land]))
	return out


func _initialize() -> void:
	var ua := OS.get_cmdline_user_args()
	var py: Array = Num.parse_json(FileAccess.get_file_as_string(ua[0]))
	var B: Array = Num.parse_json(FileAccess.get_file_as_string(ua[1]))
	var fm := FieldModel.shared()
	var same := 0
	var t := {3: [], 5: []}
	for p in py:
		var n := board_n(B[int(p.b)])
		var r := Planner.new(fm).plan(n, [p.id], int(p.k), 0)
		var got = state_list(r.to) if r.ok else null
		var want = p.s.map(func(x): return int(x)) if p.s != null else null
		if got == want:
			same += 1
		fm.clear_cache()
		var t0 := Time.get_ticks_usec()
		Planner.new(fm).plan(n, [p.id], int(p.k), Planner.MAX_TRY)
		t[int(p.k)].append((Time.get_ticks_usec() - t0) / 1000.0)
	print("파이썬 기준과 같은 상태: %d / %d" % [same, py.size()])
	for k in [3, 5]:
		var a: Array = t[k]
		a.sort()
		var sum := 0.0
		for x in a:
			sum += x
		print("예산 %d (상한 100, 기억 없이) %d건: 가운데 %.1fms, 평균 %.1fms, 90%% %.1fms, 가장 긺 %.1fms" % [k, a.size(), a[a.size() / 2], sum / a.size(), a[int(a.size() * 0.9)], a[-1]])
	quit(0)
