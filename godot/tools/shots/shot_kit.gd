class_name ShotKit
extends RefCounted
## 장면을 차려 그림을 찍거나 빠르기를 재는 데 함께 쓰는 부품(G8). shots.gd와 bench.gd가 씀.
## 장면 목록은 tools/shots/sets.json. 쓰는 법과 장면을 더하는 법은 godot/tools/README.md.
##
## 장면을 차리는 차례(build): 기기 설정(품질 단계) -> 창 크기 -> 메인 장면 -> 화면(tend, walk) -> 구역 -> 때
##   -> 장면 차림(setup) -> 화면 창(UI) -> 카메라 자리 -> 몇 장면 기다림
## 다른 세션이 붙이는 자리(붙인 것이 없으면 건너뛰고 notes에 적음):
##   World.set_zone(zone_id: String)      구역 바꾸기(G2, G12, G14)
##   World.set_clock(frac: float)         하루의 때(0~1, 웹 판 config.js의 phases와 같은 뜻)를 해와 하늘에 씀(G2)
##   UI.show_screen(screen_id: String)    창 하나 띄우기(G7, G10, G11)
##   장면 차림 스크립트: sets.json의 "setup": "res://어디/shots.gd"가 가리키는 스크립트의
##        func shot_setup(main: Node, scene: Dictionary) -> void   (await 해도 됨)
##   기본 장면 차림 둘: "empty"(메인 장면 그대로), "props"(G0의 시험 물건 셋을 판 위에 놓음)
## 장면 차림 스크립트는 메인 장면 안만 고치고, 끝난 뒤 지우는 것은 kit이 메인 장면째로 함.

const CATALOG := "res://tools/shots/sets.json"
const TEMP_SETTINGS := "user://shot_settings.cfg"
const MODES := ["tend", "walk"]
const SETUP_BUILTIN := ["empty", "props"]
const SCENE_KEYS := ["set", "setup", "mode", "time", "tier", "size", "zone", "screen", "camera", "frames", "args"]
const DEFAULT_FRAMES := 90
const PROPS_DIR := "res://tests/fixtures/glb/"
const FALLBACK_SUN := {
	"dawn": {"color": Color("ffcfa0"), "energy": 0.9, "pitch": -14.0, "sky": Color("e8c9b8"), "ambient": Color("8a7a96")},
	"dusk": {"color": Color("ff9a5a"), "energy": 1.0, "pitch": -9.0, "sky": Color("e6a07e"), "ambient": Color("7a5f86")},
	"night": {"color": Color("8fa4d8"), "energy": 0.25, "pitch": -50.0, "sky": Color("1e2440"), "ambient": Color("3a4270")},
}


## 명령줄의 `--이름=값`을 사전으로. 값이 없는 `--이름`은 "true"
static func parse_args(args: PackedStringArray) -> Dictionary:
	var out := {}
	for a in args:
		if not a.begins_with("--"):
			continue
		var body := a.substr(2)
		var eq := body.find("=")
		if eq < 0:
			out[body] = "true"
		else:
			out[body.substr(0, eq)] = body.substr(eq + 1)
	return out


## sets.json을 읽음. 돌려주는 값: {"catalog": 사전, "errors": 오류 줄들}. 읽지 못하면 catalog가 빈 사전
static func load_catalog(path: String = CATALOG) -> Dictionary:
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return {"catalog": {}, "errors": PackedStringArray(["못 읽음: " + path])}
	var data: Variant = JSON.parse_string(f.get_as_text())
	if typeof(data) != TYPE_DICTIONARY:
		return {"catalog": {}, "errors": PackedStringArray(["JSON이 아님: " + path])}
	return {"catalog": data, "errors": validate(data)}


## 장면 목록의 틀을 봄. 오류 줄을 돌려줌(없으면 빈 것)
static func validate(cat: Dictionary) -> PackedStringArray:
	var errs := PackedStringArray()
	for k in ["sizes", "times", "scenes"]:
		if typeof(cat.get(k)) != TYPE_DICTIONARY:
			errs.append("%s가 없거나 사전이 아님" % k)
	if not errs.is_empty():
		return errs
	for sname in cat["sizes"]:
		var sz: Variant = cat["sizes"][sname]
		if typeof(sz) != TYPE_ARRAY or sz.size() != 2 or float(sz[0]) < 100 or float(sz[1]) < 100:
			errs.append("sizes.%s는 [너비, 높이]여야 함" % sname)
	for tname in cat["times"]:
		var t: Variant = cat["times"][tname]
		if not (typeof(t) in [TYPE_INT, TYPE_FLOAT]) or float(t) < 0.0 or float(t) > 1.0:
			errs.append("times.%s는 0~1의 수여야 함" % tname)
	var id_re := RegEx.create_from_string("^[a-z][a-z0-9_]*$")
	for id in cat["scenes"]:
		var s: Variant = cat["scenes"][id]
		var tag := "scenes.%s: " % id
		if id_re.search(str(id)) == null:
			errs.append(tag + "이름은 영어 소문자, 숫자, 밑줄(소문자로 시작)")
		if typeof(s) != TYPE_DICTIONARY:
			errs.append(tag + "사전이 아님")
			continue
		for k in s:
			if not SCENE_KEYS.has(k):
				errs.append(tag + "모르는 열쇠 " + str(k))
		for k in ["set", "setup", "mode", "tier", "size"]:
			if not s.has(k):
				errs.append(tag + "%s가 빠짐" % k)
		if s.has("mode") and not MODES.has(s["mode"]):
			errs.append(tag + "모르는 화면 " + str(s["mode"]))
		if s.has("tier") and not Quality.TIERS.has(s["tier"]):
			errs.append(tag + "모르는 품질 단계 " + str(s["tier"]))
		if s.has("size") and not cat["sizes"].has(s["size"]):
			errs.append(tag + "모르는 창 크기 " + str(s["size"]))
		if s.has("time") and not cat["times"].has(s["time"]):
			errs.append(tag + "모르는 때 " + str(s["time"]))
		if s.has("setup"):
			var su: String = str(s["setup"])
			if su.begins_with("res://"):
				if not ResourceLoader.exists(su):
					errs.append(tag + "장면 차림 스크립트가 없음 " + su)
			elif not SETUP_BUILTIN.has(su):
				errs.append(tag + "모르는 장면 차림 " + su)
		if s.has("camera"):
			var c: Variant = s["camera"]
			if typeof(c) != TYPE_DICTIONARY or not _vec_ok(c.get("from")) or not _vec_ok(c.get("at")):
				errs.append(tag + "camera는 {from:[x,y,z], at:[x,y,z], fov:수}")
		if s.has("args") and typeof(s["args"]) != TYPE_DICTIONARY:
			errs.append(tag + "args는 사전")
		if s.has("frames") and int(s["frames"]) < 1:
			errs.append(tag + "frames는 1 이상")
	return errs


static func _vec_ok(v: Variant) -> bool:
	return typeof(v) == TYPE_ARRAY and v.size() == 3


## 장면 이름 목록. which는 "all", 묶음 이름, 또는 쉼표로 나눈 장면 이름(섞어도 됨). 목록의 차례를 지킴. 모르는 이름은 errs에 적음
static func pick(cat: Dictionary, which: String, errs: PackedStringArray) -> PackedStringArray:
	var wanted := PackedStringArray()
	for w in which.split(",", false):
		wanted.append(w.strip_edges())
	var out := PackedStringArray()
	var scenes: Dictionary = cat["scenes"]
	for w in wanted:
		var hit := false
		if w == "all":
			hit = true
		else:
			hit = scenes.has(w)
			for id in scenes:
				if scenes[id].get("set", "") == w:
					hit = true
		if not hit:
			errs.append("모르는 묶음이나 장면: " + w)
	for id in scenes:
		if "all" in wanted or id in wanted or scenes[id].get("set", "") in wanted:
			out.append(id)
	return out


## 가운데 값, 가장 작은 값, 가장 큰 값, 흔들림(최대와 최소의 차이가 가운데 값의 몇 %인지), 표준편차
static func stats(values: Array) -> Dictionary:
	if values.is_empty():
		return {"n": 0, "median": 0.0, "min": 0.0, "max": 0.0, "spread_pct": 0.0, "stdev": 0.0, "mean": 0.0}
	var v := values.duplicate()
	v.sort()
	var n := v.size()
	var med: float = v[n / 2] if n % 2 == 1 else (float(v[n / 2 - 1]) + float(v[n / 2])) / 2.0
	var sum := 0.0
	for x in v:
		sum += float(x)
	var mean := sum / n
	var sq := 0.0
	for x in v:
		sq += (float(x) - mean) * (float(x) - mean)
	var lo := float(v[0])
	var hi := float(v[n - 1])
	return {"n": n, "median": med, "min": lo, "max": hi, "mean": mean,
		"spread_pct": (hi - lo) / med * 100.0 if med > 0.0 else 0.0,
		"stdev": sqrt(sq / n)}


static func size_of(cat: Dictionary, size_name: String) -> Vector2i:
	var a: Array = cat["sizes"][size_name]
	return Vector2i(int(a[0]), int(a[1]))


## 창 크기를 바꾸고 맞을 때까지 기다림. 화면 없는 실행(headless)에서는 건너뜀
static func set_window_size(tree: SceneTree, size: Vector2i) -> bool:
	if DisplayServer.get_name() == "headless":
		return true
	if tree.root.size == size:
		return true
	DisplayServer.window_set_size(size)
	for i in 30:
		await tree.process_frame
		if tree.root.size == size:
			return true
	return false


## 설정 값을 이 실행 안에서만 바꾸려고, 기기 설정 파일을 임시 것으로 바꿔 끼움. 돌려주는 것은 원래 설정(끝나면 되돌림)
static func use_temp_settings(tree: SceneTree) -> Variant:
	var game: Node = tree.root.get_node("Game")
	var old: Variant = game.settings
	game.settings = Settings.new(TEMP_SETTINGS)
	return old


static func restore_settings(tree: SceneTree, old: Variant) -> void:
	var game: Node = tree.root.get_node("Game")
	game.settings = old
	if FileAccess.file_exists(TEMP_SETTINGS):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(TEMP_SETTINGS))


## 품질 단계를 씀(설정과 창에). 메인 장면을 만들기 전에 불러야 그리는 쪽(G2)이 단계를 읽음
static func apply_tier(tree: SceneTree, tier: String) -> void:
	var game: Node = tree.root.get_node("Game")
	game.settings.set_value("graphics/quality", tier)
	game.apply_graphics()


## 장면을 차림. 돌려주는 값: {"main": 메인 장면, "cam": 덮어쓴 카메라 또는 null, "notes": 건너뛴 것들, "frames": 기다린 장면 수}
## 끝난 뒤에는 release로 치움. 창 크기와 품질 단계는 scene의 것으로 맞춤
static func build(tree: SceneTree, cat: Dictionary, scene: Dictionary) -> Dictionary:
	var notes := PackedStringArray()
	apply_tier(tree, scene["tier"])
	var size := size_of(cat, scene["size"])
	if not await set_window_size(tree, size):
		notes.append("창 크기를 %s로 못 바꿈(지금 %s)" % [size, tree.root.size])
	var main: Node = (load("res://main.tscn") as PackedScene).instantiate()
	tree.root.add_child(main)
	await tree.process_frame
	var game: Node = tree.root.get_node("Game")
	game.set_mode(scene["mode"])
	var world: Node = main.get_node_or_null("World")
	if scene.has("zone"):
		if world != null and world.has_method("set_zone"):
			world.call("set_zone", scene["zone"])
		else:
			notes.append("구역 %s: World.set_zone이 없어 건너뜀" % scene["zone"])
	if scene.has("time"):
		var frac: float = float(cat["times"][scene["time"]])
		if world != null and world.has_method("set_clock"):
			world.call("set_clock", frac)
		else:
			if scene["time"] != "day":
				notes.append("때 %s: World.set_clock이 없어 기본 해 빛으로 흉내 냄" % scene["time"])
			_fallback_clock(world, str(scene["time"]))
	var su: String = scene["setup"]
	if su == "props":
		_setup_props(main)
	elif su.begins_with("res://"):
		var scr := load(su) as GDScript
		var inst: Object = scr.new() if scr != null and scr.can_instantiate() else null
		if inst == null or not inst.has_method("shot_setup"):
			notes.append("장면 차림 %s: 스크립트를 못 읽거나 shot_setup이 없음" % su)
		else:
			await inst.call("shot_setup", main, scene)
	if scene.has("screen"):
		var ui: Node = main.get_node_or_null("UI")
		if ui != null and ui.has_method("show_screen"):
			ui.call("show_screen", scene["screen"])
		else:
			notes.append("화면 %s: UI.show_screen이 없어 건너뜀" % scene["screen"])
	var cam: Camera3D = null
	if scene.has("camera"):
		cam = Camera3D.new()
		cam.name = "ShotCamera"
		tree.root.add_child(cam)
		var c: Dictionary = scene["camera"]
		cam.fov = float(c.get("fov", 40.0))
		var f: Array = c["from"]
		var a: Array = c["at"]
		cam.look_at_from_position(Vector3(f[0], f[1], f[2]), Vector3(a[0], a[1], a[2]))
		cam.current = true
	var frames: int = int(scene.get("frames", DEFAULT_FRAMES))
	for i in frames:
		await tree.process_frame
	return {"main": main, "cam": cam, "notes": notes, "frames": frames}


## 차린 것을 치우고 설정을 되돌림
static func release(tree: SceneTree, built: Dictionary) -> void:
	if built.get("cam") != null:
		(built["cam"] as Node).free()
	if built.get("main") != null:
		(built["main"] as Node).free()


## 지금 창의 그림을 그리고 한 장 가져옴(창 그림 그대로의 화소)
static func capture(tree: SceneTree) -> Image:
	await RenderingServer.frame_post_draw
	return tree.root.get_texture().get_image()


static func render_info() -> Dictionary:
	return {
		"draws": RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME),
		"prims": RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME),
		"renderer": RenderingServer.get_current_rendering_method(),
		"device": RenderingServer.get_video_adapter_name(),
	}


## 때에 맞는 기본 해 빛(World에 set_clock이 없을 때만). day는 건드리지 않음
static func _fallback_clock(world: Node, time_name: String) -> void:
	if world == null or not FALLBACK_SUN.has(time_name):
		return
	var p: Dictionary = FALLBACK_SUN[time_name]
	for n in world.find_children("*", "DirectionalLight3D", true, false):
		var sun := n as DirectionalLight3D
		sun.light_color = p["color"]
		sun.light_energy = p["energy"]
		sun.basis = Basis.looking_at(Vector3(0.55, sin(deg_to_rad(p["pitch"])), -0.7).normalized(), Vector3.UP)
		break
	for n in world.find_children("*", "WorldEnvironment", true, false):
		var we := n as WorldEnvironment
		if we.environment != null:
			# 장면 자원은 한 프로세스 안에서 나뉘어 쓰이므로 복사해서 고침
			var env := we.environment.duplicate() as Environment
			env.background_color = p["sky"]
			env.ambient_light_color = p["ambient"]
			we.environment = env
		break


## G0의 시험 물건 셋(관목, 농가 집, 풀)을 판 위에 놓음. 땅과 물건이 들어오기 전의 임시 장면
static func _setup_props(main: Node) -> void:
	var holder := Node3D.new()
	holder.name = "ShotProps"
	var spots := {"bush": Vector3(-3.0, 0.4, 2.0), "farm_hut": Vector3(2.5, 0.4, -2.0), "grass_tuft": Vector3(-0.5, 0.4, 3.5)}
	for name in spots:
		var scn := load(PROPS_DIR + name + ".glb") as PackedScene
		if scn == null:
			continue
		var n: Node3D = scn.instantiate()
		n.position = spots[name]
		holder.add_child(n)
	var w: Node = main.get_node_or_null("World")
	(w if w != null else main).add_child(holder)
