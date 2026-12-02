extends TestCase
## 걷는 화면의 숫자(G4): 웹 판 config.js 의 walk 가 그대로이고, 미터로 바꾼 값이 2.7배임.

const KEYS := ["speed", "run", "eye", "watchTime", "watchRange", "alert", "alertRun", "flee", "fleeRun", "pick", "returnAfter", "pathWary", "hideRange", "hideR", "binocRange", "binocFov", "binocSpeed"]


## 웹 판 game/demo/js/config.js 의 walk: { ... } 에서 숫자를 읽음
func _web_walk() -> Dictionary:
	var path := ProjectSettings.globalize_path("res://").path_join("../game/demo/js/config.js")
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return {}
	var src := f.get_as_text()
	var a := src.find("walk: {")
	var b := src.find("\n  },", a)
	var block := src.substr(a, b - a)
	var out := {}
	var re := RegEx.new()
	re.compile("(\\w+)\\s*:\\s*(-?[0-9.]+)")
	for line in block.split("\n"):
		var code := line.split("//")[0]
		for m in re.search_all(code):
			out[m.get_string(1)] = float(m.get_string(2))
	return out


func test_웹_판_숫자가_그대로() -> bool:
	var web := _web_walk()
	ok(web.size() >= KEYS.size(), "config.js 의 walk 를 읽음 (%d개)" % web.size())
	var g: Dictionary = Game.cfg.get("walk", {})
	for k in KEYS:
		ok(web.has(k), "config.js 에 " + k)
		eq(float(g.get(k, -1)), float(web.get(k, -2)), "Game.cfg.walk." + k + " 가 웹 판과 같음")
		eq(float(WalkCfg.WEB[k]), float(web.get(k, -2)), "WalkCfg.WEB." + k + " 가 웹 판과 같음")
	return true


func test_미터로_바꾼_값() -> bool:
	var c := WalkCfg.current()
	var U := Terrain.U
	near(U, 2.7, 1e-9, "땅 단위 하나는 2.7m")
	near(c.speed, 0.8 * U, 1e-9, "걷기 2.16 m/s")
	near(c.run, 1.7 * U, 1e-9, "뛰기 4.59 m/s")
	near(c.eye, 0.5 * U, 1e-9, "눈높이 1.35m")
	near(c.watch_time, 3.5, 1e-9, "바라보기 3.5초")
	near(c.watch_range, 2.8 * U, 1e-9, "바라보기 거리 7.56m")
	near(c.alert, 1.35 * U, 1e-9, "알아채는 거리(걸을 때)")
	near(c.alert_run, 2.3 * U, 1e-9, "알아채는 거리(뛸 때)")
	near(c.flee, 0.85 * U, 1e-9, "달아나는 거리")
	near(c.flee_run, 1.5 * U, 1e-9, "달아나는 거리(뛸 때)")
	near(c.pick, 0.45 * U, 1e-9, "줍는 거리 1.215m")
	near(c.return_after, 14.0, 1e-9, "다시 내려앉기까지")
	near(c.path_wary, 0.6, 1e-9, "길 위 배율")
	near(c.hide_range, 3.0, 1e-9, "탐조대 바라보기 배율")
	near(c.hide_r, 0.3 * U, 1e-9, "탐조대 안으로 치는 거리")
	near(c.binoc_range, 3.5, 1e-9, "쌍안경 바라보기 배율")
	near(c.binoc_fov, 14.0, 1e-9, "쌍안경 시야")
	near(c.binoc_speed, 0.15, 1e-9, "쌍안경 걷기 배율")
	near(c.deep, 0.165 * U, 1e-9, "못 들어가는 물 깊이 0.45m")
	near(c.body, 0.085 * U, 1e-9, "몸의 반지름 0.23m")
	near(c.sit_speed, float(Game.cfg.get("sitSpeed", 12)), 1e-9, "앉으면 시간이 빨리 감")
	eq(WalkCfg.FOV, 52.0, "걷는 화면 시야 52도")
	return true
