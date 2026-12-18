extends SceneTree
## 빠르기 손잡이 시험(GD-0 폰 단계 되돌리기). 장면을 차린 뒤 손잡이(그림자 갈래, 거리, 땅 셰이더 등)를 하나씩 바꿔 보고
## 한 장면 시간, 그리기, 세모를 잼. 바꾼 것은 잰 뒤 되돌림. perf_diag.gd 와 같은 숫자.
##   python3 godot/tools/run_window.py -- --path godot --resolution 1200x540 --script res://world/dev/perf_try.gd -- --scene=r_walk_field_phone_day --try=all
## --try=이름(쉼표로 여럿, all). 이름은 _tries() 의 열쇠
## --shots=폴더  바꾸기 전(<장면>__base.png)과 바꾼 뒤(<장면>__<이름>.png)를 찍어 둠(그림으로 견줄 때)
## --tier, --reps, --frames 는 perf_diag.gd 와 같음

var stage := "시작"
var main: Node
var world: Node


func _initialize() -> void:
	var args := ShotKit.parse_args(OS.get_cmdline_user_args())
	ShotKit.setup_run(args)
	var cat: Dictionary = ShotKit.load_catalog()["catalog"]
	var errs := PackedStringArray()
	var ids := ShotKit.pick(cat, args.get("scene", "r_walk_field_phone_day"), errs)
	var reps := int(args.get("reps", "3"))
	var frames := int(args.get("frames", "200"))
	var want: String = str(args.get("try", "all"))
	var shots: String = str(args.get("shots", ""))
	create_timer(float(args.get("timeout", "900"))).timeout.connect(func(): printerr("시간 넘음 " + stage); ShotKit.finish(self, 2))
	await process_frame
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	var old: Variant = ShotKit.use_temp_settings(self)
	for id in ids:
		var scene: Dictionary = (cat["scenes"][id] as Dictionary).duplicate()
		if args.has("tier"):
			scene["tier"] = args["tier"]
		stage = id + " 차리는 중"
		var built := await ShotKit.build(self, cat, scene)
		main = built["main"]
		world = main.get_node("World")
		print("## %s %s" % [id, scene["tier"]])
		print("| 바꾼 것 | 한 장면 ms | 차 | 보이는 그리기 | 보이는 세모 | 그림자 그리기 | 그림자 세모 |")
		print("|---|---|---|---|---|---|---|")
		await _time(2, frames)
		var base: Dictionary = await _time(reps, frames)
		print(_row("(그대로)", base, base))
		if shots != "":
			DirAccess.make_dir_recursive_absolute(shots)
			root.get_texture().get_image().save_png(shots.path_join("%s__base.png" % id))
		var tries := _tries()
		for nm in tries:
			if want != "all" and not (nm in want.split(",")):
				continue
			stage = "시험 " + nm
			var undo: Callable = tries[nm].call()
			print(_row(nm, await _time(reps, frames), base))
			if shots != "":
				DirAccess.make_dir_recursive_absolute(shots)
				root.get_texture().get_image().save_png(shots.path_join("%s__%s.png" % [id, nm.replace(" ", "_").replace("/", "_")]))
			undo.call()
		print(_row("(그대로, 끝)", await _time(reps, frames), base))
		ShotKit.release(self, built)
	ShotKit.restore_settings(self, old)
	ShotKit.finish(self, 0)


func _geoms(filter: Callable) -> Array:
	var out: Array = []
	for n in main.find_children("*", "GeometryInstance3D", true, false):
		if filter.call(n):
			out.append(n)
	return out


func _set_prop(objs: Array, prop: String, v: Variant) -> Callable:
	var olds: Array = []
	for o in objs:
		olds.append(o.get(prop))
		o.set(prop, v)
	return func():
		for i in objs.size():
			objs[i].set(prop, olds[i])


func _tries() -> Dictionary:
	var sun: DirectionalLight3D = world.sun
	var env: Environment = world.env
	var t := {}
	t["그림자 갈래 하나"] = func(): return _set_prop([sun], "directional_shadow_mode", DirectionalLight3D.SHADOW_ORTHOGONAL)
	t["그림자 거리 40m"] = func(): return _set_prop([sun], "directional_shadow_max_distance", 40.0)
	t["그림자 거리 30m"] = func(): return _set_prop([sun], "directional_shadow_max_distance", 30.0)
	t["그림자 갈래 섞기 끔"] = func(): return _set_prop([sun], "directional_shadow_blend_splits", false)
	t["부드러운 그림자 0(딱딱)"] = func():
		RenderingServer.directional_soft_shadow_filter_set_quality(RenderingServer.SHADOW_QUALITY_HARD)
		return func(): RenderingServer.directional_soft_shadow_filter_set_quality(RenderingServer.SHADOW_QUALITY_SOFT_LOW)
	t["부드러운 그림자 1"] = func():
		RenderingServer.directional_soft_shadow_filter_set_quality(RenderingServer.SHADOW_QUALITY_SOFT_VERY_LOW)
		return func(): RenderingServer.directional_soft_shadow_filter_set_quality(RenderingServer.SHADOW_QUALITY_SOFT_LOW)
	t["그림자 지도 1024"] = func():
		RenderingServer.directional_shadow_atlas_set_size(1024, true)
		return func(): RenderingServer.directional_shadow_atlas_set_size(2048, true)
	t["큰 것 그림자 끔"] = func(): return _set_prop(_geoms(func(g): return g.cast_shadow != 0 and str(g.get_meta("vis", "")) == "big"), "cast_shadow", 0)
	t["물건 그림자 모두 끔"] = func(): return _set_prop(_geoms(func(g): return g.cast_shadow != 0 and not str(main.get_path_to(g)).begins_with("Modes")), "cast_shadow", 0)
	t["해 반사 끔(light_specular 0)"] = func(): return _set_prop([sun], "light_specular", 0.0)
	t["하늘 반사 끔"] = func(): return _set_prop([env], "reflected_light_source", Environment.REFLECTION_SOURCE_DISABLED)
	t["번짐 끔"] = func(): return _set_prop([env], "glow_enabled", false)
	t["번짐 켬"] = func(): return _set_prop([env], "glow_enabled", true)
	t["공기 원근 0"] = func(): return _set_prop([env], "fog_aerial_perspective", 0.0)
	t["안개 끔"] = func(): return _set_prop([env], "fog_enabled", false)
	t["빛깔 다듬기 끔"] = func(): return _set_prop([env], "adjustment_enabled", false)
	t["톤 필믹"] = func(): return _set_prop([env], "tonemap_mode", Environment.TONE_MAPPER_FILMIC)
	t["땅 가벼운 셰이더(TEND_LITE)"] = func():
		var lite := ShaderMaterial.new()
		lite.shader = preload("res://world/tend_ring.gdshader")
		var tm: ShaderMaterial = world.terrain.material
		for u in lite.shader.get_shader_uniform_list():
			lite.set_shader_parameter(u["name"], tm.get_shader_parameter(u["name"]))
		return _set_prop(_geoms(func(g): return g is MeshInstance3D and g.material_override == tm), "material_override", lite)
	for flags in ["PH_VERT_TINT"]:
		t["땅 " + flags] = func(): return _terrain_variant(flags.split(" "))
	for lod in [0, 1, 2]:
		t["그림자 대역 LOD%d" % lod] = func(): return _shadow_proxies(lod)
	for th in [2.0, 4.0, 8.0]:
		t["LOD 문턱 %d" % th] = func(): return _set_prop([root], "mesh_lod_threshold", th)
	for e in [30.0, 24.0]:
		t["풀 끄는 거리 %dm" % e] = func(): return _grass_range(e)
	t["풀 모두 숨김"] = func(): return _set_prop(_geoms(func(g): return str(g.get_meta("vis", "")) == "grass" or (g is MultiMeshInstance3D and str(g.name).trim_prefix("Board_") in ["grass_mat", "winter_grass", "paddy_stub", "grass_tuft"])), "visible", false)
	for c in [6.0, 10.0, 16.0]:
		t["판 물건 %dm 칸으로 나눔" % c] = func(): return _split(c, func(g): return str(g.name).begins_with("Board_") and g.cast_shadow != 0)
	for c in [8.0, 12.0]:
		t["판과 둘레 큰 것 %dm 칸으로 나눔" % c] = func(): return _split(c, func(g): return (str(g.name).begins_with("Board_") and g.cast_shadow != 0) or str(g.get_meta("vis", "")) == "big")
	t["물건 셰이더 법선 끔"] = func():
		var mats: Array = []
		for g in _geoms(func(g): return g is MultiMeshInstance3D and g.multimesh != null and g.multimesh.mesh != null):
			var m: Mesh = g.multimesh.mesh
			for s in m.get_surface_count():
				var mt := m.surface_get_material(s)
				if mt is ShaderMaterial and not mats.has(mt):
					mats.append(mt)
		var olds: Array = []
		for mt in mats:
			olds.append(mt.get_shader_parameter("norm_amt"))
			mt.set_shader_parameter("norm_amt", 0.0)
		return func():
			for i in mats.size():
				mats[i].set_shader_parameter("norm_amt", olds[i])
	t["3D 모두 숨김"] = func(): return _set_prop(_geoms(func(g): return g.visible), "visible", false)
	t["UI 숨김"] = func():
		var ui := main.get_node_or_null("UI")
		return _set_prop([ui] if ui else [], "visible", false)
	t["작은·중간 물건 그림자 끔"] = func(): return _set_prop(_geoms(func(g): return g.cast_shadow != 0 and str(g.get_meta("vis", "")) in ["small", "mid"]), "cast_shadow", 0)
	t["판 물건 그림자 끔"] = func(): return _set_prop(_geoms(func(g): return g.cast_shadow != 0 and str(main.get_path_to(g)).contains("Scatter/Board")), "cast_shadow", 0)
	t["3D 배율 0.67"] = func(): return _set_prop([root], "scaling_3d_scale", 0.67)
	t["FXAA 끔"] = func(): return _set_prop([root], "screen_space_aa", Viewport.SCREEN_SPACE_AA_DISABLED)
	return t


## 흩뿌린 물건의 그림자를 대역(같은 버퍼, LOD 그물, 단순 재질, 그림자만)이 드리우게 함
func _shadow_proxies(lod: int) -> Callable:
	var holder := Node3D.new()
	world.scatter.add_child(holder)
	var srcs: Array = _geoms(func(g): return g is MultiMeshInstance3D and g.cast_shadow != 0 and str(main.get_path_to(g)).contains("Scatter"))
	var plain := StandardMaterial3D.new()
	var cache := {}
	for g: MultiMeshInstance3D in srcs:
		var mm := g.multimesh
		if not cache.has(mm.mesh):
			cache[mm.mesh] = _lod_mesh(mm.mesh, lod)
		var pm := MultiMesh.new()
		pm.transform_format = MultiMesh.TRANSFORM_3D
		pm.use_colors = mm.use_colors
		pm.mesh = cache[mm.mesh]
		pm.instance_count = mm.instance_count
		if mm.instance_count > 0:
			pm.buffer = mm.buffer
		var p := MultiMeshInstance3D.new()
		p.multimesh = pm
		p.material_override = plain
		p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
		p.visibility_range_end = g.visibility_range_end
		p.visibility_range_begin = g.visibility_range_begin
		p.visible = g.is_visible_in_tree()
		holder.add_child(p)
	var undo := _set_prop(srcs, "cast_shadow", 0)
	return func():
		undo.call()
		holder.free()


static func _lod_mesh(m: Mesh, lod: int) -> Mesh:
	var out := ArrayMesh.new()
	for s in m.get_surface_count():
		var a := m.surface_get_arrays(s)
		var idx: PackedInt32Array = a[Mesh.ARRAY_INDEX] if a[Mesh.ARRAY_INDEX] != null else PackedInt32Array()
		if lod > 0:
			var d: Dictionary = RenderingServer.mesh_get_surface(m.get_rid(), s)
			var lods: Array = d.get("lods", [])
			if lods.size() > 0:
				var l: Dictionary = lods[mini(lod, lods.size()) - 1]
				var raw: PackedByteArray = l["index_data"]
				var wide := (a[Mesh.ARRAY_VERTEX] as PackedVector3Array).size() > 65535
				idx = PackedInt32Array()
				var n := raw.size() / (4 if wide else 2)
				idx.resize(n)
				for i in n:
					idx[i] = raw.decode_u32(i * 4) if wide else raw.decode_u16(i * 2)
		var b := []
		b.resize(Mesh.ARRAY_MAX)
		b[Mesh.ARRAY_VERTEX] = a[Mesh.ARRAY_VERTEX]
		if idx.size() > 0:
			b[Mesh.ARRAY_INDEX] = idx
		out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, b)
	return out


## 풀(vis grass)의 조각을 끄는 거리와 눌러 사라지는 거리를 e 에 맞춤(scatter._set_fade 와 같은 셈)
func _grass_range(e: float) -> Callable:
	var gs := _geoms(func(g): return str(g.get_meta("vis", "")) == "grass")
	var undo := _set_prop(gs, "visibility_range_end", e)
	var mats := {}
	for g in gs:
		var m := (g as MultiMeshInstance3D).multimesh.mesh.surface_get_material(0) as ShaderMaterial
		if m != null and not mats.has(m):
			mats[m] = [m.get_shader_parameter("fade_far"), m.get_shader_parameter("fade_near")]
			var f1 := maxf(e - 16.0 * 0.7072, 8.0)
			m.set_shader_parameter("fade_far", f1)
			m.set_shader_parameter("fade_near", f1 * 0.6)
	return func():
		undo.call()
		for m in mats:
			m.set_shader_parameter("fade_far", mats[m][0])
			m.set_shader_parameter("fade_near", mats[m][1])


## 고른 MultiMesh 를 c 미터 칸으로 나눈 것들로 바꿈(같은 그물, 재질, 그림자, 보이는 거리)
func _split(c: float, pick: Callable) -> Callable:
	var srcs := _geoms(func(g): return g is MultiMeshInstance3D and g.visible and g.multimesh.instance_count > 0 and str(main.get_path_to(g)).contains("Scatter") and pick.call(g))
	var made: Array = []
	for g: MultiMeshInstance3D in srcs:
		var mm := g.multimesh
		var buf := mm.buffer
		var stride := buf.size() / mm.instance_count
		var cells := {}
		for i in mm.instance_count:
			var o := i * stride
			var k := Vector2i(floori(buf[o + 3] / c), floori(buf[o + 11] / c))
			if not cells.has(k):
				cells[k] = PackedFloat32Array()
			cells[k].append_array(buf.slice(o, o + stride))
		for k in cells:
			var nm := MultiMesh.new()
			nm.transform_format = MultiMesh.TRANSFORM_3D
			nm.use_colors = mm.use_colors
			nm.use_custom_data = mm.use_custom_data
			nm.mesh = mm.mesh
			nm.instance_count = (cells[k] as PackedFloat32Array).size() / stride
			nm.buffer = cells[k]
			var n := MultiMeshInstance3D.new()
			n.multimesh = nm
			n.cast_shadow = g.cast_shadow
			n.visibility_range_end = g.visibility_range_end
			n.material_override = g.material_override
			g.get_parent().add_child(n)
			made.append(n)
	var undo := _set_prop(srcs, "visible", false)
	return func():
		undo.call()
		for n in made:
			n.free()


## 땅 셰이더를 flags 를 정한 것으로 갈아 끼움(같은 재질, 셰이더만)
func _terrain_variant(flags: PackedStringArray) -> Callable:
	var tm: ShaderMaterial = world.terrain.material
	var old: Shader = tm.shader
	var sh := Shader.new()
	var code := "shader_type spatial;\nrender_mode diffuse_burley, specular_schlick_ggx;\n"
	for f in flags:
		code += "#define %s\n" % f
	code += "#include \"res://world/terrain_body.gdshaderinc\"\n"
	sh.code = code
	tm.shader = sh
	return func(): tm.shader = old


func _info() -> Array:
	var vp := root.get_viewport_rid()
	var r: Array = []
	for ty in [RenderingServer.VIEWPORT_RENDER_INFO_TYPE_VISIBLE, RenderingServer.VIEWPORT_RENDER_INFO_TYPE_SHADOW]:
		r.append(RenderingServer.viewport_get_render_info(vp, ty, RenderingServer.VIEWPORT_RENDER_INFO_DRAW_CALLS_IN_FRAME))
		r.append(RenderingServer.viewport_get_render_info(vp, ty, RenderingServer.VIEWPORT_RENDER_INFO_PRIMITIVES_IN_FRAME))
	return r


func _time(reps: int, frames: int) -> Dictionary:
	for i in 8:
		RenderingServer.force_draw(false)
	var info := _info()
	var per: Array = []
	for r in reps:
		var t0 := Time.get_ticks_usec()
		for i in frames:
			RenderingServer.force_draw(false)
		root.get_texture().get_image()
		per.append((Time.get_ticks_usec() - t0) / 1000.0 / frames)
	per.sort()
	return {"ms": per[per.size() / 2], "info": info}


func _row(name: String, m: Dictionary, base: Dictionary) -> String:
	var i: Array = m["info"]
	var b: Array = base["info"]
	return "| %s | %.3f | %+.3f | %d (%+d) | %d (%+d) | %d (%+d) | %d (%+d) |" % [name, m["ms"], m["ms"] - base["ms"],
		i[0], i[0] - b[0], i[1], i[1] - b[1], i[2], i[2] - b[2], i[3], i[3] - b[3]]
