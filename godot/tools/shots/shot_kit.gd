class_name ShotKit
extends RefCounted
## 장면을 차려 그림을 찍거나 빠르기를 재는 데 함께 쓰는 부품(G8). shots.gd와 bench.gd가 씀.
## 장면 목록은 tools/shots/sets.json. 쓰는 법과 장면을 더하는 법은 godot/tools/README.md.
##
## 장면을 차리는 차례(build): 기기 설정(품질 단계) -> 창 크기 -> 메인 장면 -> 화면(tend, walk) -> 구역 -> 때
##   -> 장면 차림(setup) -> 화면 창(UI) -> 카메라 자리 -> 몇 장면 기다림
## 다른 세션이 붙이는 자리(붙인 것이 없으면 건너뛰고 notes에 적음):
##   World.set_time(t: float)             하루의 때(0~1, 웹 판 clock / dayLen)를 해와 하늘에 씀(G2가 이미 둠). 도구가 follow_clock을 꺼서 Game.state의 시계가 덮지 못하게 함
##   World.set_zone(zone_id: String)      구역 바꾸기. 없으면 World.build(zone_id)로 다시 지음(G2의 build). 지금 구역과 같으면 건드리지 않음
##   UI.show_screen(screen_id: String)    창 하나 띄우기(G7, G10, G11)
##   장면 차림 스크립트: sets.json의 "setup": "res://어디/shots.gd"가 가리키는 스크립트의
##        func shot_setup(main: Node, scene: Dictionary) -> void   (await 해도 됨)
##   기본 장면 차림 하나: "empty"(메인 장면 그대로. 지금은 G2의 겨울 들녘)
## 장면 차림 스크립트는 메인 장면 안만 고치고, 끝난 뒤 지우는 것은 kit이 메인 장면째로 함.

## 창이 사용자 눈에 안 뜨는 길(run_window.py가 `open -g -j`로 숨겨서 띄움)에서는 고도가 그리기를 하지 않음(가려진 창은 그리지 않는 것이 고도 macOS 판의 버릇).
## 그래서 --hidden이 오면 장면마다 RenderingServer.force_draw(false)를 직접 불러 그림. 창에 내보내지 않고 뷰포트만 그림. 같은 장면이면 보이는 창으로 찍은 것과 화소까지 같음(G8이 확인)
static var force_draw := false

const CATALOG := "res://tools/shots/sets.json"
## 프로세스마다 따로(user://는 작업 사본끼리 함께 쓰므로)
static var TEMP_SETTINGS := "user://shot_settings_%d.cfg" % OS.get_process_id()
const MODES := ["tend", "walk"]
const SETUP_BUILTIN := ["empty"]
const SCENE_KEYS := ["set", "setup", "mode", "time", "tier", "size", "zone", "screen", "camera", "frames", "args"]
const DEFAULT_FRAMES := 90


## 끝내기. 마지막 줄에 `EXIT_CODE=n`을 찍고 끝냄. `open`으로 띄운 앱은 종료 코드를 돌려주지 못해서 run_window.py가 이 줄을 읽음
static func finish(tree: SceneTree, code: int) -> void:
	remove_own_temp()
	print("EXIT_CODE=%d" % code)
	tree.quit(code)


## 그리는 길을 고름. --hidden이면 force_draw(위)
static func setup_run(args: Dictionary) -> void:
	force_draw = args.has("hidden")
	sweep_stale()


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
	var prev_mode: String = game.mode
	game.set_mode(scene["mode"])
	var world: Node = main.get_node_or_null("World")
	if world != null and "follow_clock" in world:
		world.set("follow_clock", false)
	var prev_release: Variant = game.get("release")
	_go_zone(game, world, str(scene.get("zone", "field")), notes)
	if scene.has("time"):
		if world != null and world.has_method("set_time"):
			world.call("set_time", float(cat["times"][scene["time"]]))
		else:
			notes.append("때 %s: World.set_time이 없어 건너뜀" % scene["time"])
	var su: String = scene["setup"]
	if su.begins_with("res://"):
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
		if force_draw:
			RenderingServer.force_draw(false)
	return {"main": main, "cam": cam, "notes": notes, "frames": frames, "prev_mode": prev_mode, "prev_release": prev_release}


## 차린 것을 치우고 설정을 되돌림
static func release(tree: SceneTree, built: Dictionary) -> void:
	if built.get("cam") != null:
		(built["cam"] as Node).free()
	if built.get("main") != null:
		(built["main"] as Node).free()
	if built.has("prev_mode"):
		tree.root.get_node("Game").set_mode(built["prev_mode"])
	if built.get("prev_release") != null:
		var g: Node = tree.root.get_node("Game")
		g.release = built["prev_release"]
		if g.get("sim") != null:
			g.sim.release = built["prev_release"]


## 구역을 게임 상태까지 옮김(12월 6일 고침). 예전에는 땅(World)만 다시 지어 위 띠, AI 판단 표, 칸 고르기가 들녘 것으로 찍혔음.
## 지도 창이 쓰는 길과 같음: Game.sim.set_zone(구역)이 게임 상태의 구역을 바꾸고 Bus.zone을 보내면 World가 땅을 다시 지음.
## 판의 설정 때문에 구역이 닫혀 있어도 찍을 수 있게, 이 실행 안에서만 모두 열림 설정으로 바꾸고 그 구역을 엶(사람의 저장은 도구 실행이라 읽지도 쓰지도 않음. release()가 설정을 되돌림).
## 장면에 zone이 없으면 들녘으로 맞춤(한 과정 안에서 장면이 이어 찍혀도 앞 장면의 구역이 남지 않게)
static func _go_zone(game: Node, world: Node, zid: String, notes: PackedStringArray) -> void:
	var sim: Variant = game.get("sim")
	var state: Variant = game.get("state")
	if sim == null or typeof(state) != TYPE_DICTIONARY or not state.has("z") or not state["z"].has(zid):
		# 규칙(Game.sim)이 없는 예전 틀: 땅만 옮김
		if world != null and world.has_method("set_zone"):
			world.call("set_zone", zid)
		elif world != null and "zone_id" in world and world.get("zone_id") != zid and world.has_method("build"):
			world.set("zone_id", zid)
			world.call("build", zid)
		elif zid != "field":
			notes.append("구역 %s: 게임 상태에 없고 World도 못 옮겨 건너뜀" % zid)
		return
	var rel: Variant = game.get("release")
	if rel != null and not rel.has_zone(zid):
		var all := Release.all_open()
		all.on = true
		game.release = all
		sim.release = all
	if not Num.truthy(state["z"][zid].get("open")):
		state["z"][zid]["open"] = true
		if state.has("flags"):
			state["flags"]["opened_" + zid] = true
	if str(state.get("zone", "field")) != zid:
		sim.set_zone(zid)
	# Bus.zone을 받은 World가 이미 지었으면 건너뜀
	if world != null and "zone_id" in world and world.get("zone_id") != zid and world.has_method("build"):
		world.call("build", zid)


## 지금 창의 그림을 그리고 한 장 가져옴(창 그림 그대로의 화소)
static func capture(tree: SceneTree) -> Image:
	if force_draw:
		for i in 2:
			RenderingServer.force_draw(false)
	else:
		await RenderingServer.frame_post_draw
	return tree.root.get_texture().get_image()


static func render_info() -> Dictionary:
	return {
		"draws": RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME),
		"prims": RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME),
		"renderer": RenderingServer.get_current_rendering_method(),
		"device": RenderingServer.get_video_adapter_name(),
	}


## 끝난 프로세스가 user://에 남긴 임시 자리(shot_settings_<pid>.cfg, shot_photos_<pid>, test_*_<pid>, test_run_settings_<pid>.cfg)를 치움.
## 여러 작업 사본이 user://를 함께 쓰므로 프로세스 번호가 붙은 것만 다루고, 아직 도는 프로세스의 것은 건드리지 않음
static func sweep_stale() -> void:
	var root := ProjectSettings.globalize_path("user://")
	var me := OS.get_process_id()
	var rx := RegEx.create_from_string("^(shot_settings|shot_photos|test_run_settings|test_tools_window|test_tools_compare)_(\\d+)(\\.cfg)?$")
	var dir := DirAccess.open(root)
	if dir == null:
		return
	for entry in dir.get_directories() + dir.get_files():
		var m := rx.search(entry)
		if m == null:
			continue
		var pid := int(m.get_string(2))
		if pid == me or _pid_alive(pid):
			continue
		var path := root.path_join(entry)
		if DirAccess.dir_exists_absolute(path):
			_remove_tree(path)
		else:
			DirAccess.remove_absolute(path)


## 그 번호의 프로세스가 도는가(OS.is_process_running은 자식이 아니면 늘 거짓이라 kill -0을 씀. 같은 사용자의 프로세스라 권한 때문에 틀리지 않음)
static func _pid_alive(pid: int) -> bool:
	if pid <= 0:
		return false
	# 윈도우에는 /bin/kill이 없음(늘 "죽었다"로 읽어 남의 임시 자리를 지울 수 있음). 모르면 살아 있다고 보고 치우지 않음
	if OS.get_name() == "Windows":
		return true
	return OS.execute("/bin/kill", ["-0", str(pid)], [], true) == 0


static func _remove_tree(path: String) -> void:
	var d := DirAccess.open(path)
	if d == null:
		return
	for sub in d.get_directories():
		_remove_tree(path.path_join(sub))
	for f in d.get_files():
		DirAccess.remove_absolute(path.path_join(f))
	DirAccess.remove_absolute(path)


## 이 프로세스가 user://에 만든 사진 폴더를 치움(찍기 도구가 끝날 때)
static func remove_own_temp() -> void:
	var p := ProjectSettings.globalize_path("user://shot_photos_%d" % OS.get_process_id())
	if DirAccess.dir_exists_absolute(p):
		_remove_tree(p)
