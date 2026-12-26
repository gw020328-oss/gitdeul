extends SceneTree
## 관찰 일지의 앞뒤 표(GD-46): 꾸준히 가꾸는 사람이 14일째, 28일째 잠들기 전 손에 남은 돈. 구역 하나씩, 일지를 날마다 쓸 때와 안 쓸 때
##   godot --headless --no-header --path godot --script res://tools/journal_table.gd [-- 판 수, 기본 60]
## 숫자를 바꿔 보기: GD_CFG='{"journal":{"grant":10}}' (data/config.json에 덮어씀)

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
	print("구역 | 14일째 남은 돈(일지 없이, 쓰고) | 28일째(일지 없이, 쓰고) | 28일 동안 일지로 받은 돈 | 하루 일지 돈(지원금 빼고 평균) | 28일 동안 칸 바꾼 수(없이, 쓰고) | 첫 깃듦 날(없이, 쓰고)")
	for z in dr.content.zones:
		if not z.ready:
			continue
		var R := [[], []]
		for w in 2:
			for i in N:
				var r := {"m14": 0.0, "m28": 0.0, "got": 0.0, "day": 0.0}
				dr.at_night = func(d):
					var S: Dictionary = dr.store.S
					if w == 1:
						var pg := Journal.write(S)
						r.day += pg.m
						r.got += pg.m + pg.get("g", 0.0)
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
		var avg := 0.0
		for r in R[1]:
			avg += r.day / 28.0 / N
		print(" | ".join(PackedStringArray([z.name] + ["m14", "m28"].map(func(k): return mid.call(0, k) + ", " + mid.call(1, k)) + [mid.call(1, "got"), "%.1f" % avg, mid.call(0, "chg") + ", " + mid.call(1, "chg"), mid.call(0, "settle") + ", " + mid.call(1, "settle")])))
	quit(0)
