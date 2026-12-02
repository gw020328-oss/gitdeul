extends SceneTree
## G0의 렌더러 시험. 육각 판 한 장(37칸), 둘레의 땅, 해 그림자 하나, 풀 2천 포기(MultiMesh), 물건 몇을 띄워
## 한 장면의 시간(수직 동기 끔), 그리기 횟수, 세모 수를 재고 가꾸는 높이와 걷는 높이에서 그림을 찍음.
## 창을 띄워야 함(--headless는 그림을 그리지 않음).
##   godot --path godot --resolution 1920x1080 --rendering-method mobile --script res://tools/renderer_check/renderer_check.gd -- --out=/어디/폴더 --scale=1.0
## --rendering-method는 forward_plus, mobile, gl_compatibility. 결과 한 줄(RESULT ...)을 출력하고, 그림 둘을 --out에 남김.
## --tier=pc_high처럼 품질 단계(core/quality.gd)를 주면 그 단계의 3D 배율, 그림자, 안티에일리어싱으로 잼(--scale은 무시).
## 판과 풀의 모양은 맛보기임(G2가 진짜 땅을 만듦). 판의 꼭짓점 빛깔은 sRGB로 넣고 vertex_color_is_srgb를 켬(README의 빛깔 약속).

const CELL_W := 2.9          # 칸의 폭(마주 보는 변 사이), 웹 판과 같음
const RINGS := 3             # 37칸
const GRASS := 2000
const FRAMES := 300
const WARM := 60
const PALETTE := ["cda769", "b59a62", "a8875a", "8fa9b8", "eee6dc", "c9b28a"]

var out_dir := "user://renderer_check"
var scale := 1.0
var tier := ""
var board_tris := 0


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out_dir = a.substr(6)
		elif a.begins_with("--scale="):
			scale = float(a.substr(8))
		elif a.begins_with("--tier="):
			tier = a.substr(7)
	DirAccess.make_dir_recursive_absolute(out_dir)
	# 창이 가려져 그리기가 멈추는 때를 대비해 90초가 넘으면 2로 끝냄
	create_timer(90.0).timeout.connect(func(): printerr("시간 넘음"); quit(2))
	# 자동 로드 Game이 _ready에서 설정의 품질 단계를 창에 쓰므로, 한 장면 기다린 뒤에 정함
	await process_frame
	RenderingServer.directional_shadow_atlas_set_size(2048, true)
	root.scaling_3d_scale = scale
	root.msaa_3d = Viewport.MSAA_DISABLED
	if tier != "":
		Quality.apply(tier, root, false)
		scale = Quality.values(tier)["scale_3d"]
	var w := Node3D.new()
	root.add_child(w)
	_env(w)
	w.add_child(_board())
	w.add_child(_ring())
	_props(w)
	w.add_child(_grass())
	var cam := Camera3D.new()
	w.add_child(cam)
	cam.current = true
	var rm := RenderingServer.get_current_rendering_method()
	var views := {
		"tend": [Vector3(0, 16, 17), Vector3(0, 0, 0), 40.0],
		"walk": [Vector3(2.5, 1.6, 12.5), Vector3(-1, 0.9, -2), 60.0],
	}
	for v in views:
		cam.fov = views[v][2]
		cam.look_at_from_position(views[v][0], views[v][1])
		for i in WARM:
			await process_frame
		var t0 := Time.get_ticks_usec()
		for i in FRAMES:
			await process_frame
		var wall := (Time.get_ticks_usec() - t0) / 1000.0 / FRAMES
		await RenderingServer.frame_post_draw
		var img := root.get_texture().get_image()
		var name := "%s_%s_%s.png" % [v, rm, tier if tier != "" else "x" + str(scale)]
		img.save_png(out_dir.path_join(name))
		var draws := RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)
		var prims := RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)
		# 수직 동기를 끄고 300장면의 벽시계 시간을 나눔. 이 컴퓨터(Metal)에서는 GPU 시간 재기 값이 0으로 나와 쓰지 않음
		print("RESULT tier=%s renderer=%s view=%s scale=%s size=%dx%d frame_ms=%.2f fps=%.0f draws=%d prims=%d device=%s" % [
			tier if tier != "" else "-", rm, v, str(scale), img.get_width(), img.get_height(), wall, 1000.0 / wall, draws, prims,
			RenderingServer.get_video_adapter_name()])
	w.free()
	quit(0)


func _env(w: Node3D) -> void:
	var env := Environment.new()
	var sky := Sky.new()
	var sm := ProceduralSkyMaterial.new()
	sm.sky_top_color = Color("a9bdd8")
	sm.sky_horizon_color = Color("f1d8c0")
	sm.ground_horizon_color = Color("f1d8c0")
	sm.ground_bottom_color = Color("7d72a0")
	sky.sky_material = sm
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("7d72a0")
	env.ambient_light_energy = 0.9
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.fog_enabled = true
	env.fog_light_color = Color("e5d5c6")
	env.fog_density = 0.008
	var we := WorldEnvironment.new()
	we.environment = env
	w.add_child(we)
	var sun := DirectionalLight3D.new()
	sun.light_color = Color("ffe3c1")
	sun.light_energy = 1.3
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 30.0
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	if tier != "":
		sun.shadow_enabled = Quality.values(tier)["shadows"]
		sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL if Quality.values(tier)["shadow_splits"] == 1 else DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	w.add_child(sun)
	sun.basis = Basis.looking_at(Vector3(0.55, -0.45, -0.7).normalized(), Vector3.UP)


func _hex_center(q: int, r: int) -> Vector3:
	# 꼭짓점이 위로 선 육각. 폭(마주 보는 변 사이) = CELL_W
	var size := CELL_W / sqrt(3.0)
	return Vector3(size * sqrt(3.0) * (q + r / 2.0), 0, size * 1.5 * r)


func _board() -> MeshInstance3D:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rng := RandomNumberGenerator.new()
	rng.seed = 46
	var size := CELL_W / sqrt(3.0)
	for q in range(-RINGS, RINGS + 1):
		for r in range(maxi(-RINGS, -q - RINGS), mini(RINGS, -q + RINGS) + 1):
			var c := _hex_center(q, r)
			var col := Color(PALETTE[rng.randi() % PALETTE.size()])   # sRGB 값 그대로
			var h := rng.randf_range(0.0, 0.25)
			var outer := []
			var inner := []
			for k in 6:
				var a := deg_to_rad(60.0 * k - 30.0)
				outer.append(c + Vector3(cos(a), 0, sin(a)) * size * 0.98 + Vector3(0, h * 0.6, 0))
				inner.append(c + Vector3(cos(a), 0, sin(a)) * size * 0.5 + Vector3(0, h, 0))
			var top := c + Vector3(0, h, 0)
			for k in 6:
				var k2 := (k + 1) % 6
				_tri(st, col, top, inner[k2], inner[k])
				_tri(st, col.darkened(0.04), inner[k], inner[k2], outer[k2])
				_tri(st, col.darkened(0.04), inner[k], outer[k2], outer[k])
				board_tris += 3
	st.generate_normals()
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = _vc_mat()
	return mi


func _tri(st: SurfaceTool, col: Color, a: Vector3, b: Vector3, c: Vector3) -> void:
	for p in [a, b, c]:
		st.set_color(col)
		st.add_vertex(p)


## 둘레의 땅: 120m 네모를 120x120으로 나눈 그물(세모 2만 8천), 꼭짓점 빛깔에 큰 얼룩
func _ring() -> MeshInstance3D:
	var n := 120
	var span := 120.0
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var noise := FastNoiseLite.new()
	noise.seed = 46
	noise.frequency = 0.03
	var base := Color("b8955e")
	for i in n:
		for j in n:
			var p := []
			for d in [[0, 0], [1, 0], [1, 1], [0, 1]]:
				var x: float = -span / 2 + (i + d[0]) * span / n
				var z: float = -span / 2 + (j + d[1]) * span / n
				var y := -0.05 - (0.0 if Vector2(x, z).length() < 12.0 else noise.get_noise_2d(x, z) * 0.6 + 0.3)
				p.append(Vector3(x, y, z))
			var col := base.lerp(Color("eee6dc"), clampf(noise.get_noise_2d(p[0].x * 2.0, p[0].z * 2.0) + 0.2, 0.0, 1.0))
			_tri(st, col, p[0], p[1], p[2])
			_tri(st, col, p[0], p[2], p[3])
	st.generate_normals()
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = _vc_mat()
	return mi


func _vc_mat() -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.vertex_color_is_srgb = true
	m.roughness = 1.0
	return m


func _props(w: Node3D) -> void:
	var place := {
		"farm_hut": [Vector3(-5.5, 0.1, -4.5)],
		"bush": [Vector3(3, 0.1, -3), Vector3(4.2, 0.1, -2.2), Vector3(-2, 0.1, 3), Vector3(6, 0.1, 2), Vector3(-6.5, 0.1, 1.5), Vector3(1, 0.1, -6.5)],
	}
	for id in place:
		var ps: PackedScene = load("res://tests/fixtures/glb/%s.glb" % id)
		for p in place[id]:
			var n: Node3D = ps.instantiate()
			n.position = p
			w.add_child(n)


func _grass() -> MultiMeshInstance3D:
	var tmp: Node = (load("res://tests/fixtures/glb/grass_tuft.glb") as PackedScene).instantiate()
	var mesh: Mesh = tmp.find_children("*", "MeshInstance3D", true, false)[0].mesh
	tmp.free()
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh
	mm.instance_count = GRASS
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	for i in GRASS:
		var a := rng.randf() * TAU
		var d := sqrt(rng.randf()) * 10.5
		var s := rng.randf_range(0.7, 1.3)
		mm.set_instance_transform(i, Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * s), Vector3(cos(a) * d, 0.1, sin(a) * d)))
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mmi
