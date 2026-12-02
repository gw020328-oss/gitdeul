extends SceneTree
## 구운 모형을 고도 화면에서 찍는 도구(G5). 창을 띄워 돌림(--headless는 그림을 그리지 않음).
##
##   godot --path godot --resolution 1920x1080 --fixed-fps 30 --script res://tools/bake/view.gd -- --mode=lineup --out=/어디/그림.png
##
## --mode=lineup           manifest의 모형을 한 장에 늘어놓음(--group=bird,fish,mammal,crab,plant,person,meshy 로 거름)
## --mode=pair --id=crane  같은 종의 무늬 있는 것과 빛깔 덩이 둘을 나란히. --view=close|game|props|head
## --clip=idle|feed|alert|move|rest|fly  모두 이 몸짓의 --t=초 에 세움

const PEACH := Color("f6dcc6")
const SNOW := Color("eadccb")
const PROPS_DIR := "res://../../game/demo_models/props/field/"

var out := ""
var mode := "lineup"
var id := "crane"
var view := "close"
var clip := "idle"
var tsec := 0.4
var group := ""
var cols := 10
var str_water := "0"
var hidden := false
var left_label := ""
var right_label := ""
var path_a := ""
var path_b := ""

var cam: Camera3D
var scene_root: Node3D


func _initialize() -> void:
	var batch := ""
	var shots: Array = []
	var one := {}
	for a in OS.get_cmdline_user_args():
		if a == "--hidden":
			hidden = true
			continue
		var kv := a.trim_prefix("--").split("=", true, 1)
		if kv.size() < 2:
			continue
		if kv[0] == "batch":
			batch = kv[1]
		else:
			one[kv[0]] = kv[1]
	if batch != "":
		shots = JSON.parse_string(FileAccess.get_file_as_string(batch))
	else:
		shots = [one]
	create_timer(300.0).timeout.connect(func(): printerr("시간 넘음"); print("EXIT_CODE=2"); quit(2))
	var bad := 0
	for cfg in shots:
		if not await _shoot(cfg):
			bad += 1
	print("EXIT_CODE=%d" % (1 if bad > 0 else 0))
	quit(1 if bad > 0 else 0)


func _shoot(cfg: Dictionary) -> bool:
	out = str(cfg.get("out", ""))
	mode = str(cfg.get("mode", "lineup"))
	id = str(cfg.get("id", "crane"))
	view = str(cfg.get("view", "close"))
	clip = str(cfg.get("clip", "idle"))
	tsec = float(cfg.get("t", 0.4))
	group = str(cfg.get("group", ""))
	cols = int(cfg.get("cols", 10))
	str_water = str(cfg.get("water", "0"))
	left_label = str(cfg.get("left", "무늬 그림 있음(지금 모습)"))
	right_label = str(cfg.get("right", "빛깔 덩이"))
	path_a = str(cfg.get("a", ""))
	path_b = str(cfg.get("b", ""))
	if out == "":
		printerr("out 이 필요함")
		return false
	_build()
	await process_frame
	await process_frame
	if hidden:
		for i in 3:
			RenderingServer.force_draw(false)
	else:
		for i in 6:
			await process_frame
		await RenderingServer.frame_post_draw
	var img := root.get_texture().get_image()
	img.save_png(out)
	print("찍음 %s %dx%d" % [out, img.get_width(), img.get_height()])
	scene_root.free()
	var cap := root.get_node_or_null("Cap")
	if cap:
		root.remove_child(cap)
		cap.free()
	return true


func _env(sun_pitch := -38.0, sun_yaw := -50.0) -> void:
	scene_root = Node3D.new()
	root.add_child(scene_root)
	var we := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = PEACH
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color("d9c3d6")      # 그늘의 보랏빛
	e.ambient_light_energy = 0.6
	e.fog_enabled = true
	e.fog_light_color = PEACH
	e.fog_density = 0.0012
	e.fog_sky_affect = 1.0
	e.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	we.environment = e
	scene_root.add_child(we)
	var sun := DirectionalLight3D.new()
	sun.light_color = Color("fff0d8")
	sun.light_energy = 0.95
	sun.rotation_degrees = Vector3(sun_pitch, sun_yaw, 0)
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 60.0
	sun.shadow_blur = 1.5
	scene_root.add_child(sun)
	var floor_mesh := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(400, 400)
	floor_mesh.mesh = pm
	var fm := StandardMaterial3D.new()
	fm.albedo_color = SNOW
	fm.roughness = 1.0
	floor_mesh.material_override = fm
	scene_root.add_child(floor_mesh)
	cam = Camera3D.new()
	cam.current = true
	scene_root.add_child(cam)


## 모형 하나를 세움. 몸짓은 clip 의 tsec 에 맞춤
func _model(path: String, pos: Vector3, yaw_deg := 0.0, scale := 1.0, clip_name := "", t := 0.0) -> Node3D:
	var ps := load(path) as PackedScene
	if ps == null:
		printerr("못 읽음 ", path)
		return null
	var n := ps.instantiate() as Node3D
	scene_root.add_child(n)
	n.position = pos
	n.rotation_degrees.y = yaw_deg
	n.scale = Vector3.ONE * scale
	var ap := n.find_child("AnimationPlayer", true, false) as AnimationPlayer
	if ap and clip_name != "" and ap.has_animation(clip_name):
		ap.play(clip_name)
		ap.seek(t, true)
		ap.pause()
	return n


func _gltf_runtime(path: String, pos: Vector3, yaw_deg := 0.0) -> Node3D:
	var doc := GLTFDocument.new()
	var st := GLTFState.new()
	if doc.append_from_file(path, st) != OK:
		return null
	var n := doc.generate_scene(st) as Node3D
	if n == null:
		return null
	scene_root.add_child(n)
	n.position = pos
	n.rotation_degrees.y = yaw_deg
	_vertex_colors(n)
	return n


func _vertex_colors(n: Node) -> void:
	if String(n.name).ends_with("-colonly"):       # 충돌 모양은 그리지 않음
		(n as Node3D).visible = false
		return
	if n is MeshInstance3D and (n as MeshInstance3D).mesh:
		var m := (n as MeshInstance3D).mesh
		for s in m.get_surface_count():
			var mat := m.surface_get_material(s) as BaseMaterial3D
			if mat:
				mat.vertex_color_use_as_albedo = true
	for c in n.get_children():
		_vertex_colors(c)


func _manifest() -> Dictionary:
	var f := FileAccess.open("res://assets/animals/manifest.json", FileAccess.READ)
	return JSON.parse_string(f.get_as_text())["models"]


func _build() -> void:
	_env()
	match mode:
		"lineup": _lineup()
		"pair": _pair()
		"strip": _strip()
		_: printerr("모르는 mode ", mode)


func _lineup() -> void:
	var M := _manifest()
	var names: Array = []
	for k in M.keys():
		var e: Dictionary = M[k]
		var kind: String = e["kind"]
		if group != "":
			var g := group.split(",")
			var role: String = e["role"]
			if not (kind in g or ("meshy" in g and role.begins_with("meshy"))):
				continue
		# 풀은 단계 3만, 냇가 물고기의 혼인색은 빼고
		if e.get("stage") != null and int(e["stage"]) != 3:
			continue
		if k.contains("nuptial"):
			continue
		names.append(k)
	# 종류별로 묶어 정렬
	var order := {"bird": 0, "mammal": 1, "fish": 2, "crab": 3, "plant": 4, "person": 5}
	names.sort_custom(func(a, b):
		var ka: int = order.get(M[a]["kind"], 9)
		var kb: int = order.get(M[b]["kind"], 9)
		return ka < kb or (ka == kb and a < b))
	var rows := ceili(float(names.size()) / cols)
	var cell := 1.6 if cols >= 8 else 1.9
	var w := cols * cell
	for i in names.size():
		var k: String = names[i]
		var e: Dictionary = M[k]
		var big: float = maxf(maxf(e["height"], e["length"]), e["width"])
		var s := 1.0 / maxf(big, 0.001)         # 한 칸에 맞춤(실제 크기는 이름표에)
		var r := i / cols
		var c := i % cols
		var p := Vector3(-w / 2.0 + cell * (c + 0.5), 0, -cell * 1.55 * r)
		var node := _model("res://assets/animals/" + k, p, 30.0, s, "idle", 0.5)
		var lab := Label3D.new()
		lab.text = "%s\n%d  %.2fm" % [k.trim_suffix(".glb"), e["tris"], big]
		lab.font_size = 28
		lab.pixel_size = 0.0045
		lab.modulate = Color("5b4636")
		lab.outline_size = 0
		lab.no_depth_test = true
		lab.shaded = false
		lab.position = p + Vector3(0, 0.0, 0.7)
		lab.rotation_degrees.x = -50.0
		scene_root.add_child(lab)
	var span := cell * 1.55 * rows
	# 직교 카메라: 멀고 가까움에 따라 크기가 달라지지 않게
	var cz := -span / 2.0 + cell * 0.6
	var el := deg_to_rad(38.0)
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	var vp := Vector2(DisplayServer.window_get_size())
	cam.size = maxf(w * vp.y / vp.x, span * sin(el) + 2.6) * 1.05
	cam.look_at_from_position(Vector3(0, 30.0 * sin(el), cz + 30.0 * cos(el)), Vector3(0, 0, cz))

func _pair() -> void:
	var a := path_a if path_a != "" else "res://assets/animals/%s_meshy_tex.glb" % id
	var b := path_b if path_b != "" else "res://assets/animals/%s_meshy_color.glb" % id
	var M := _manifest()
	var ea: Dictionary = M.get(path_a.get_file() if path_a != "" else "%s_meshy_tex.glb" % id, {"height": 1.0})
	var dist := 3.5
	var eye_h := 1.0
	var fov := 50.0
	var spread := 3.0
	var with_props := false
	match view:
		"close": dist = 3.5
		"head":
			dist = 2.1; eye_h = float(ea["height"]) * 0.78; fov = 34.0; spread = 1.0
		"game":
			dist = 12.0; eye_h = 1.6; fov = 40.0; spread = 5.5
		"props":
			dist = 5.6; eye_h = 1.3; fov = 46.0; spread = 7.0; with_props = true
	var ys := [-1.0, 1.0]
	for si in 2:
		var cx: float = ys[si] * spread * 0.5 * 1.0
		var path: String = a if si == 0 else b
		# 두 마리: 하나는 선 자세, 하나는 다른 몸짓
		if view == "head":
			_model(path, Vector3(cx, 0, 0), 40.0, 1.0, clip, tsec)
			continue
		_model(path, Vector3(cx - 0.45, 0, 0), 25.0, 1.0, clip, tsec)
		_model(path, Vector3(cx + 0.55, 0, -0.35), 150.0, 1.0, "feed" if clip == "idle" else "idle", tsec)
		if with_props:
			_props(cx)
	var tgt := Vector3(0, minf(eye_h * 0.7, 0.9), 0)
	if view == "head":
		tgt = Vector3(0, eye_h, 0)
		cam.near = 0.1
	cam.fov = fov
	var cpos := Vector3(0, eye_h, dist)
	cam.look_at_from_position(cpos, tgt)
	_caption(left_label, 0.25)
	_caption(right_label, 0.75)


func _props(cx: float) -> void:
	var items := [["snow_pine.glb", -2.6, -3.6], ["snow_pine.glb", 3.0, -5.0], ["farm_hut.glb", 0.3, -8.0], ["straw_stack.glb", 1.7, -2.6],
		["bale_wrap.glb", -2.0, -1.6], ["bare_tree.glb", -3.6, -7.0], ["reed_clump.glb", -1.5, 1.4], ["reed_clump.glb", 1.9, 1.2],
		["grass_tuft.glb", 0.2, 1.0], ["bush.glb", 2.9, -0.6], ["stone_small.glb", -0.8, 0.9], ["stone_big.glb", 3.1, 0.7]]
	for it in items:
		var p := ProjectSettings.globalize_path("res://") + "../game/demo_models/props/field/" + String(it[0])
		_gltf_runtime(p, Vector3(cx + float(it[1]), 0, float(it[2])), 0.0)


func _caption(text: String, x: float) -> void:
	var cl := root.get_child(root.get_child_count() - 1) as CanvasLayer
	if cl == null or cl.name != "Cap":
		cl = CanvasLayer.new()
		cl.name = "Cap"
		root.add_child(cl)
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", 34)
	l.add_theme_color_override("font_color", Color("5b4636"))
	l.anchor_left = x - 0.2
	l.anchor_right = x + 0.2
	l.anchor_top = 0.92
	l.anchor_bottom = 0.99
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	cl.add_child(l)


## 한 모형의 한 몸짓을 시간 순서로 여럿 세워 한 장에(--id=crane.glb --clip=move --n=6). 시험과 눈 확인용
func _strip() -> void:
	var M := _manifest()
	var e: Dictionary = M[id]
	var big: float = maxf(maxf(e["height"], e["length"]), e["width"])
	var n := 6
	var dur := 1.0
	var probe := _model("res://assets/animals/" + id, Vector3(1000, 0, 0), 0, 1.0)
	var ap := probe.find_child("AnimationPlayer", true, false) as AnimationPlayer
	if ap and ap.has_animation(clip):
		dur = ap.get_animation(clip).length
	probe.free()
	var gap := big * 1.15
	var water := float(str_water)
	for i in n:
		_model("res://assets/animals/" + id, Vector3((i - (n - 1) / 2.0) * gap, -water, 0), 90.0, 1.0, clip, dur * i / n)
	if water > 0.0:        # 물 높이(m). 모형을 그만큼 내리고 물 높이에 가는 파란 줄을 그어, 물에 뜬 모습을 봄
		var wp := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(gap * (n + 1), 0.006, 0.01)
		wp.mesh = bm
		var wm := StandardMaterial3D.new()
		wm.albedo_color = Color(0.25, 0.5, 0.75)
		wm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		wp.material_override = wm
		wp.position = Vector3(0, 0, 1.0)
		scene_root.add_child(wp)
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	var vp := Vector2(DisplayServer.window_get_size())
	cam.size = maxf(gap * n * vp.y / vp.x, big * 1.4)
	if view == "top":
		cam.look_at_from_position(Vector3(0, 12.0 + big, 0.01), Vector3(0, 0, 0))
	else:
		cam.look_at_from_position(Vector3(0, big * 0.5 + 1.0, 12.0 + big), Vector3(0, big * 0.5, 0))
	_caption("%s  %s  %.2f초, %d장" % [id.trim_suffix(".glb"), clip, dur, n], 0.5)
