extends TestCase
## 이웃의 움직임 숫자(G6): 웹 판 config.js 의 walk, wary 와 actors.js 의 MOVE, COUNT 가 그대로이고, 미터로 바꾼 값이 2.7배임.

const KEYS := ["alert", "alertRun", "flee", "fleeRun", "returnAfter", "pathWary", "heavyFly"]
const WEB_DIR := "../game/demo/js/"


func _read(file: String) -> String:
	var f := FileAccess.open(ProjectSettings.globalize_path("res://").path_join(WEB_DIR + file), FileAccess.READ)
	return f.get_as_text() if f != null else ""


## config.js 의 walk: { ... } 에서 숫자와 참거짓을 읽음
func _web_walk() -> Dictionary:
	var src := _read("config.js")
	var a := src.find("walk: {")
	var b := src.find("\n  },", a)
	var out := {}
	var re := RegEx.new()
	re.compile("(\\w+)\\s*:\\s*(-?[0-9.]+|true|false)")
	for line in src.substr(a, b - a).split("\n"):
		for m in re.search_all(line.split("//")[0]):
			var v := m.get_string(2)
			out[m.get_string(1)] = (v == "true") if v in ["true", "false"] else float(v)
	return out


## 표 하나를 읽음: "이름 = { 키: [수, 수, 수] 또는 '값', ... }" 의 키와 값
func _web_table(name: String, numbers: bool) -> Dictionary:
	var src := _read("actors.js")
	var a := src.find("const %s = {" % name)
	var b := src.find("};", a)
	var out := {}
	var re := RegEx.new()
	re.compile("(\\w+):\\s*(\\[[^\\]]*\\]|'[^']*')")
	for m in re.search_all(src.substr(a, b - a)):
		var v := m.get_string(2)
		if numbers:
			var arr := []
			for n in v.trim_prefix("[").trim_suffix("]").split(","):
				arr.append(float(n.strip_edges()))
			out[m.get_string(1)] = arr
		else:
			out[m.get_string(1)] = v.trim_prefix("'").trim_suffix("'")
	return out


func test_웹_판_숫자가_그대로() -> bool:
	var web := _web_walk()
	var g: Dictionary = Game.cfg.get("walk", {})
	for k in KEYS:
		ok(web.has(k), "config.js 의 walk 에 " + k)
		if typeof(web.get(k)) == TYPE_BOOL:
			eq(Num.truthy(g.get(k)), web[k], "Game.cfg.walk." + k)
		else:
			eq(float(g.get(k, -1)), float(web.get(k, -2)), "Game.cfg.walk." + k + " 가 웹 판과 같음")
	for k in ActorCfg.WEB:
		if typeof(ActorCfg.WEB[k]) == TYPE_BOOL:
			eq(ActorCfg.WEB[k], web.get(k), "ActorCfg.WEB." + k)
		else:
			eq(float(ActorCfg.WEB[k]), float(web.get(k, -2)), "ActorCfg.WEB." + k + " 가 웹 판과 같음")
	var wary: Array = Game.cfg.get("wary", [])
	var src := _read("config.js")
	var i := src.find("wary: [")
	var line := src.substr(i + 6, src.find("]", i) - i - 5)
	var web_wary := []
	for n in line.trim_prefix("[").trim_suffix("]").split(","):
		web_wary.append(float(n.strip_edges()))
	eq(wary, web_wary, "Game.cfg.wary 가 웹 판과 같음")
	eq(ActorCfg.WEB_WARY, web_wary, "ActorCfg.WEB_WARY 가 웹 판과 같음")
	return true


func test_미터로_바꾼_값() -> bool:
	var c := ActorCfg.current()
	var U := Terrain.U
	near(U, 2.7, 1e-9, "땅 단위 하나는 2.7m")
	near(c.alert, 1.35 * U, 1e-9, "알아채는 거리(걸을 때)")
	near(c.alert_run, 2.3 * U, 1e-9, "알아채는 거리(뛸 때)")
	near(c.flee, 0.85 * U, 1e-9, "달아나는 거리")
	near(c.flee_run, 1.5 * U, 1e-9, "달아나는 거리(뛸 때)")
	near(c.return_after, 14.0, 1e-9, "날아간 새가 돌아오기까지")
	ok(c.heavy_fly, "무거운 모형도 날아오름")
	eq(c.wary.size(), 4, "단계마다의 값")
	near(float(c.wary[1]), 1.45, 1e-9, "들름은 1.45배 멀리서 알아챔")
	near(float(c.wary[3]), 0.7, 1e-9, "깃듦은 0.7배 가까이까지")
	var new_cfg := ActorCfg.new({}, [])
	near(new_cfg.alert, c.alert, 1e-9, "Game.cfg 가 없어도 같은 값")
	return true


func test_움직임_표가_웹_판과_같음() -> bool:
	var mv := _web_table("MOVE", false)
	ok(mv.size() >= 10, "actors.js 의 MOVE 를 읽음 (%d개)" % mv.size())
	for k in mv:
		eq(ActorCfg.MOVE.get(k), mv[k], "MOVE." + k)
	eq(ActorCfg.MOVE.size(), mv.size(), "MOVE 항목 수")
	var km := _web_table("KIND_MOVE", false)
	for k in km:
		eq(ActorCfg.KIND_MOVE.get(k), km[k], "KIND_MOVE." + k)
	eq(ActorCfg.KIND_MOVE.size(), km.size(), "KIND_MOVE 항목 수")
	var cn := _web_table("COUNT", true)
	ok(cn.size() >= 10, "actors.js 의 COUNT 를 읽음 (%d개)" % cn.size())
	for k in cn:
		var want: Array = cn[k]
		var got: Array = ActorCfg.COUNT.get(k, [])
		eq(got.size(), 3, "COUNT." + k + " 는 단계 셋")
		for j in 3:
			eq(float(got[j]), float(want[j]), "COUNT.%s[%d]" % [k, j])
	eq(ActorCfg.COUNT.size(), cn.size(), "COUNT 항목 수")
	return true


func test_겨울_들녘_일곱_종의_움직임과_수() -> bool:
	var want := {
		"crane": ["walker", [2, 3, 3]], "stork": ["walker", [1, 1, 3]], "swan": ["floater", [2, 2, 3]], "kestrel": ["hover", [1, 1, 1]],
		"beangoose": ["ground", [2, 3, 4]], "wfgoose": ["ground", [3, 4, 6]], "mallard": ["floater", [2, 3, 4]],
	}
	for id in want:
		ok(Game.content.sp.has(id), id + " 가 종 자료에 있음")
		var kind := String(Game.content.sp[id].kind)
		eq(ActorCfg.move_of(id, kind), want[id][0], id + " 의 움직임")
		for s in 3:
			eq(ActorCfg.count_of(id, kind, s + 1), want[id][1][s], "%s 단계 %d 의 수" % [id, s + 1])
	eq(ActorCfg.move_of("visitors", "person"), "stand", "구경꾼은 서 있음")
	return true


func test_몸짓이_열리는_단계() -> bool:
	# 황새는 머묾부터 걸으며 사냥하고, 큰고니는 머묾부터 고개를 물에 묻고, 청둥오리는 깃듦부터 물에서 쉼(config.js 의 photo.scenes)
	eq(ActorCfg.gate_of("stork", "bird", "walker", "stroll"), 2, "황새 걷기")
	eq(ActorCfg.gate_of("crane", "bird", "walker", "stroll"), 0, "두루미는 장면표에 걷기가 없어 모든 단계")
	eq(ActorCfg.gate_of("swan", "bird", "floater", "feed"), 2, "큰고니 먹기")
	eq(ActorCfg.gate_of("mallard", "bird", "floater", "rest"), 3, "청둥오리 쉬기")
	eq(ActorCfg.gate_of("swan", "bird", "floater", "rest"), 0, "큰고니는 장면표에 쉬기가 없음")
	eq(ActorCfg.gate_of("wfgoose", "bird", "ground", "rest"), 2, "쇠기러기 쉬기")
	return true
