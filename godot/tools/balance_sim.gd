extends SceneTree
## 균형 모의(화면 없이 규칙만 돌림). 웹 판 game/demo/tools/balance_sim.js를 옮긴 것이고 출력 표가 글자까지 같음(끝 기준 3).
##   godot --headless --no-header --path godot --script res://tools/balance_sim.gd [-- 판 수, 기본 120]
##   숫자를 바꿔 돌려 보기: GD_CFG='{"income":{"record":[2,3,5]}}' godot --headless --no-header --path godot --script res://tools/balance_sim.gd
##     (data/config.json에 덮어씀. 파일은 바뀌지 않음)
## 하는 일: 네 구역을 따로따로 열어 놓고, 꾸준한 사람과 이틀에 한 번 하는 사람이
## 첫 어려운 발길의 이웃을 깃들게 하기까지 며칠이 걸리는지 셈. 모의 속 사람은 tools/golden/driver.gd.
## --no-header를 빼면 고도가 첫 줄에 판 번호를 찍음(표는 같음).

const Driver := preload("res://tools/golden/driver.gd")
const NAMES := {"diligent": "꾸준히", "light": "이틀에 한 번", "idle": "아무것도 안 함"}


func _initialize() -> void:
	var env := OS.get_environment("GD_CFG")
	if env != "":
		Cfg.override(Num.parse_json(env))
	var N := 120
	var ua := OS.get_cmdline_user_args()
	if ua.size() > 0 and ua[0].to_int() > 0:
		N = ua[0].to_int()
	var dr := Driver.new()
	print("구역 | 사람 | 깃듦까지 간 판 | 첫 방문 | 첫 머묾 | 첫 깃듦 (가운데, 빠른 10%, 느린 10%) | 누가 | 칸 바꾼 수 | 돈: 가장 적을 때, 7일째, 14일째")
	for z in dr.content.zones:
		if not z.ready:
			continue
		for p in ["diligent", "light", "idle"]:
			var R := []
			var runs := mini(N, 40) if p == "idle" else N
			for i in runs:
				R.append(dr.run(z.id, p, i, 84, true))
			var ok := R.filter(func(r): return Num.truthy(r.settle))
			var who := {}
			for r in ok:
				who[r.who] = who.get(r.who, 0) + 1
			var med := func(k): return q(R.filter(func(r): return Num.truthy(r[k])).map(func(r): return r[k]), 0.5)
			var settle := ok.map(func(r): return r.settle)
			var who_s := PackedStringArray()
			for k in who:
				who_s.append(dr.content.sp[k].name + " " + Num.js_str(who[k]))
			var cols := [z.name, NAMES[p], str(ok.size()) + "/" + str(R.size()), med.call("arr"), med.call("stay"),
				q(settle, 0.5) + " (" + q(settle, 0.1) + "~" + q(settle, 0.9) + ")",
				", ".join(who_s) if who_s.size() > 0 else "-",
				q(R.map(func(r): return r.chg), 0.5),
				q(R.map(func(r): return r.low), 0.5) + ", " + q(R.map(func(r): return r.m7), 0.5) + ", " + q(R.map(func(r): return r.m14), 0.5)]
			print(" | ".join(PackedStringArray(cols)))
	quit(0)


## 웹 판 q(a, p): 오름차순으로 늘어놓은 a의 p 자리 값. 비었으면 "-"
static func q(a: Array, p: float) -> String:
	if a.is_empty():
		return "-"
	var s := a.duplicate()
	s.sort_custom(func(x, y): return float(x) < float(y))
	return Num.js_str(s[mini(a.size() - 1, int(floorf(a.size() * p)))])
