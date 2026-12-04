extends SceneTree
## 균형 모의(화면 없이 규칙만 돌림). 웹 판 game/demo/tools/balance_sim.js를 옮긴 것이고 출력 표가 글자까지 같음(끝 기준 3).
## 이것은 늘 "모두 열림"으로 돎(data/release.json을 보지 않음). 첫 판 설정으로 구역 완성까지의 표는 끝에 -- 120 --release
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
	if "--release" in ua:
		_release_table(N)
		quit(0)
		return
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


## 첫 판 설정에서 구역 완성(어려운 발길 셋이 모두 깃듦)까지 며칠 걸리는가. 20해(280일)까지 봄
const MAX_DAYS := 280


func _release_table(N: int) -> void:
	var rel := Release.load_file()
	var dr := Driver.new(rel)
	print("첫 판 설정: 구역 %s, 다음 구역 열림 %s" % [",".join(PackedStringArray(rel.zones)), "켬" if rel.unlock_next else "끔"])
	print("구역 | 사람 | 완성까지 간 판 | 첫째 깃듦 | 둘째 깃듦 | 완성(셋째 깃듦) (가운데, 빠른 10%, 느린 10%) | 완성한 해 | 마지막에 깃든 이웃 | 완성까지 놀이 시간(하루 7분) | 칸 바꾼 수")
	for zid in rel.zones:
		var z: Dictionary = dr.content.zone(zid)
		var hard: Array = z.hard.map(func(s): return s.id)
		for p in ["diligent", "light", "idle"]:
			var R := []
			var runs := mini(N, 40) if p == "idle" else N
			for i in runs:
				var got := {"days": [], "last": "", "year": 0}
				var on_day := func(d, _res, _st):
					var S: Dictionary = dr.store.S
					for id in hard:
						if float(S.rec[id]) >= 3 and not id in got.get("seen", []):
							if not got.has("seen"):
								got.seen = []
							got.seen.append(id)
							got.days.append(d)
							got.last = id
					if dr.sim.zone_is_done(zid) and got.year == 0:
						got.year = floori((d - 1) / float(Cfg.num("yearDays"))) + 1  # 완성한 날의 해(다음 아침이 새해여도)
				var until := func(_d): return dr.sim.zone_is_done(zid)
				var out := dr.run(zid, p, i, MAX_DAYS, false, on_day, until)
				got.chg = out.chg
				R.append(got)
			var done := R.filter(func(r): return r.days.size() >= hard.size())
			var nth := func(k): return R.filter(func(r): return r.days.size() > k).map(func(r): return r.days[k])
			var fin: Array = nth.call(hard.size() - 1)
			var last := {}
			for r in done:
				last[r.last] = last.get(r.last, 0) + 1
			var last_s := PackedStringArray()
			for k in last:
				last_s.append(dr.content.sp[k].name + " " + str(last[k]))
			var mins := fin.map(func(d): return d * 7)
			print(" | ".join(PackedStringArray([z.name, NAMES[p], str(done.size()) + "/" + str(R.size()),
				q(nth.call(0), 0.5), q(nth.call(1), 0.5),
				q(fin, 0.5) + " (" + q(fin, 0.1) + "~" + q(fin, 0.9) + ")",
				q(done.map(func(r): return r.year), 0.5) + "해째",
				", ".join(last_s) if last_s.size() > 0 else "-",
				(q(mins.map(func(m): return snappedf(m / 60.0, 0.1)), 0.5) + "시간") if mins.size() > 0 else "-",
				q(R.map(func(r): return r.chg), 0.5)])))
