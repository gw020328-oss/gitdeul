extends SceneTree
## 흔적 조사의 앞뒤 표(GD-46, 1.1): 꾸준히 가꾸는 사람이 14일째, 28일째 잠들기 전 손에 남은 돈. 구역 하나씩, 흔적을 안 낼 때와 그날 다 낼 때
## 모의 속 사람(tools/golden/driver.gd)은 아침에 그날의 흔적을 모두 찾음(sim.find_trace). 내는 쪽은 잠들기 전에 찾은 흔적을 수첩에 적고(Survey.add) 모두 냄(Survey.submit).
## 그래서 받은 돈이 다음 날의 칸 바꾸기에 다시 쓰이는 되먹임까지 들어감. 일지는 쓰지 않음(journal_table.gd 와 따로 봄)
##   godot --headless --no-header --path godot --script res://tools/survey_table.gd [-- 판 수, 기본 60]
## 숫자를 바꿔 보기: GD_CFG='{"survey":{"perDay":3,"grant":3}}' (data/config.json에 덮어씀)

const Driver := preload("res://tools/golden/driver.gd")


func _initialize() -> void:
	var env := OS.get_environment("GD_CFG")
	if env != "":
		Cfg.override(Num.parse_json(env))
	var N := 60
	var ua := OS.get_cmdline_user_args()
	if ua.size() > 0 and ua[0].to_int() > 0:
		N = ua[0].to_int()
	var dr := Driver.new()
	var c := Survey.cfg()
	print("값: 기록 하나 %s, 하루 %s장까지, %s장마다 지원금 %s. 판 %d개의 가운데 값" % [Num.js_str(c.pay), Num.js_str(c.perDay), Num.js_str(c.every), Num.js_str(c.grant), N])
	print("구역 | 14일째 남은 돈(안 냄, 냄) | 28일째(안 냄, 냄) | 28일 동안 조사로 받은 돈 | 하루 흔적(평균) | 흔적 없는 날 | 28일 동안 칸 바꾼 수(안 냄, 냄) | 첫 깃듦 날(안 냄, 냄)")
	for z in dr.content.zones:
		if not z.ready:
			continue
		var R := [[], []]
		var cnt := {"traces": 0.0, "empty": 0.0}  # 람다는 바깥의 수를 값으로 잡으므로 사전에 둠
		for w in 2:
			for i in N:
				var r := {"m14": 0.0, "m28": 0.0, "got": 0.0}
				dr.at_night = func(d):
					var S: Dictionary = dr.store.S
					var Z: Dictionary = S.z[z.id]
					if w == 1:
						for t in Z.traces:
							if Num.truthy(t.found):
								Survey.add(S, t, z.id)
						var res := Survey.submit(S)
						r.got += float(res.m) + float(res.g)
					else:
						cnt.traces += float(Z.traces.size())
						if Z.traces.is_empty():
							cnt.empty += 1.0
					if d == 14:
						r.m14 = S.money
					elif d == 28:
						r.m28 = S.money
				var out := dr.run(z.id, "diligent", i, 28, false)
				r.chg = out.chg
				r.settle = out.settle if Num.truthy(out.settle) else 99
				R[w].append(r)
		var mid := func(w, k):
			var a: Array = R[w].map(func(r): return float(r[k]))
			a.sort()
			return Num.js_str(a[a.size() / 2])
		print(" | ".join(PackedStringArray([z.name] + ["m14", "m28"].map(func(k): return mid.call(0, k) + ", " + mid.call(1, k)) + [mid.call(1, "got"), "%.2f" % (cnt.traces / 28.0 / N), "%d%%" % roundi(cnt.empty / 28.0 / N * 100.0), mid.call(0, "chg") + ", " + mid.call(1, "chg"), mid.call(0, "settle") + ", " + mid.call(1, "settle")])))
	quit(0)
