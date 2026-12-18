extends SceneTree
## 빠르기 가르기(GD-0 폰 단계 되돌리기). 장면을 차린 뒤 그리는 것을 무리마다 하나씩 끄고(또는 그림자만 끄고) 한 장면 시간,
## 그리기 횟수, 세모 수가 얼마나 주는지 잼. 무엇이 얼마를 차지하는지 가르는 데 씀.
##   python3 godot/tools/run_window.py -- --path godot --resolution 1200x540 --script res://world/dev/perf_diag.gd -- --scene=r_walk_field_phone_day
## 고를 것
##   --scene=장면(쉼표로 여럿)   --tier=단계(기본 장면의 것)   --reps=3 --frames=200
##   --min=0.02  이보다 덜 줄면(ms) 표에서 뺌(그리기나 세모가 줄면 남김)
##   --dump=1    무리마다 노드 수, 인스턴스 수, 그물 세모, 그림자 여부만 적고 재지 않음
## 숫자: 그리기와 세모는 보이는 몫(v)과 그림자 몫(s)을 나눠 적음(viewport_get_render_info)

var stage := "시작"


func _initialize() -> void:
	var args := ShotKit.parse_args(OS.get_cmdline_user_args())
	ShotKit.setup_run(args)
	var cat: Dictionary = ShotKit.load_catalog()["catalog"]
	var errs := PackedStringArray()
	var ids := ShotKit.pick(cat, args.get("scene", "r_walk_field_phone_day"), errs)
	var reps := int(args.get("reps", "3"))
	var frames := int(args.get("frames", "200"))
	var min_ms: float = float(args.get("min", "0.0"))
	var dump: bool = str(args.get("dump", "0")) == "1"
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
		var main: Node = built["main"]
		var groups := _groups(main)
		print("## %s %s" % [id, scene["tier"]])
		if dump:
			_dump(groups)
		else:
			await _measure_all(main, groups, reps, frames, min_ms)
		ShotKit.release(self, built)
	ShotKit.restore_settings(self, old)
	ShotKit.finish(self, 0)


## 무리 이름 -> [GeometryInstance3D]
func _groups(main: Node) -> Dictionary:
	var out := {}
	var list: Array = []
	_collect(main, list)
	var re := RegEx.create_from_string("(_-?\\d+)+$")
	var re2 := RegEx.create_from_string("\\d+$")
	for g in list:
		var gi := g as GeometryInstance3D
		if not gi.is_visible_in_tree():
			continue
		var p := str(main.get_path_to(gi))
		var parts := p.split("/")
		var key := ""
		var sidx := parts.find("Scatter")
		if sidx >= 0 and parts.size() > sidx + 2:
			var nm := re.sub(parts[parts.size() - 1].trim_prefix("Board_"), "")
			key = "scatter/%s/%s" % [parts[sidx + 1], nm]
		else:
			var keep: Array = []
			for i in mini(parts.size(), 3):
				keep.append(re2.sub(re.sub(parts[i], ""), ""))
			key = "/".join(keep)
		if not out.has(key):
			out[key] = []
		out[key].append(gi)
	return out


func _collect(n: Node, list: Array) -> void:
	if n is GeometryInstance3D:
		list.append(n)
	for c in n.get_children():
		_collect(c, list)


func _tris(gi: GeometryInstance3D) -> Array:
	var mesh: Mesh = null
	var inst := 1
	if gi is MultiMeshInstance3D and (gi as MultiMeshInstance3D).multimesh:
		var mm := (gi as MultiMeshInstance3D).multimesh
		mesh = mm.mesh
		inst = mm.instance_count if mm.visible_instance_count < 0 else mm.visible_instance_count
	elif gi is MeshInstance3D:
		mesh = (gi as MeshInstance3D).mesh
	var t := 0
	if mesh:
		for s in mesh.get_surface_count():
			var a := mesh.surface_get_arrays(s)
			var idx: Variant = a[Mesh.ARRAY_INDEX]
			t += (idx.size() / 3) if idx != null and idx.size() > 0 else (a[Mesh.ARRAY_VERTEX].size() / 3)
	return [inst, t]


func _dump(groups: Dictionary) -> void:
	print("| 무리 | 노드 | 인스턴스 | 그물 세모 | 합 세모 | 그림자 | 끄는 거리 |")
	print("|---|---|---|---|---|---|---|")
	for k in groups:
		var n := 0
		var inst := 0
		var tri := 0
		var total := 0
		var sh := 0
		var vr := 0.0
		for gi in groups[k]:
			n += 1
			var r := _tris(gi)
			inst += r[0]
			tri = r[1]
			total += r[0] * r[1]
			if gi.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF:
				sh += 1
			vr = maxf(vr, gi.visibility_range_end)
		print("| %s | %d | %d | %d | %d | %d | %.0f |" % [k, n, inst, tri, total, sh, vr])


func _info() -> Array:
	var vp := root.get_viewport_rid()
	var r: Array = []
	for t in [RenderingServer.VIEWPORT_RENDER_INFO_TYPE_VISIBLE, RenderingServer.VIEWPORT_RENDER_INFO_TYPE_SHADOW]:
		r.append(RenderingServer.viewport_get_render_info(vp, t, RenderingServer.VIEWPORT_RENDER_INFO_DRAW_CALLS_IN_FRAME))
		r.append(RenderingServer.viewport_get_render_info(vp, t, RenderingServer.VIEWPORT_RENDER_INFO_PRIMITIVES_IN_FRAME))
	return r  # [v그리기, v세모, s그리기, s세모]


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


func _measure_all(main: Node, groups: Dictionary, reps: int, frames: int, min_ms: float) -> void:
	print("| 끈 것 | 한 장면 ms | 차 | 보이는 그리기 | 보이는 세모 | 그림자 그리기 | 그림자 세모 |")
	print("|---|---|---|---|---|---|---|")
	await _time(2, frames)  # 데우기(첫 몇 백 장면은 느림)
	var base: Dictionary = await _time(reps, frames)
	print(_row("(그대로)", base, base))
	# 해 그림자 모두
	var suns: Array = []
	for n in main.find_children("*", "DirectionalLight3D", true, false):
		if (n as DirectionalLight3D).shadow_enabled and n.is_visible_in_tree():
			suns.append(n)
	for s in suns:
		s.shadow_enabled = false
	print(_row("해 그림자 모두", await _time(reps, frames), base))
	for s in suns:
		s.shadow_enabled = true
	# 무리마다: 숨기기, 그림자만 끄기
	var keys := groups.keys()
	keys.sort()
	for k in keys:
		stage = "끄기 " + k
		for gi in groups[k]:
			gi.visible = false
		var m: Dictionary = await _time(reps, frames)
		for gi in groups[k]:
			gi.visible = true
		var dm: float = base["ms"] - m["ms"]
		var di: Array = m["info"]
		var bi: Array = base["info"]
		if dm >= min_ms or di[0] != bi[0] or di[2] != bi[2]:
			print(_row(k, m, base))
		var had: Array = []
		for gi in groups[k]:
			if gi.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF:
				had.append([gi, gi.cast_shadow])
				gi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if not had.is_empty():
			var ms: Dictionary = await _time(reps, frames)
			for h in had:
				h[0].cast_shadow = h[1]
			var si: Array = ms["info"]
			if si[2] != bi[2]:
				print(_row(k + " (그림자만)", ms, base))
	print(_row("(그대로, 끝)", await _time(reps, frames), base))
