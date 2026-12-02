extends SceneTree
## 이웃 모형 한 마리가 쓰는 그리기 횟수를 잼(G5). 창이 필요함: godot/tools/run_window.sh 로 부름(화면을 뺏지 않음).
##   godot/tools/run_window.sh --timeout=240 -- --path godot --resolution 1280x720 --fixed-fps 30 --script res://tools/bake/draws.gd -- --dir=<glb 폴더의 절대 자리> --out=<표.md>
## 빈 장면(바닥, 해, 그림자)의 그리기 횟수를 먼저 재고, 모형 한 마리를 세운 장면과의 차이를 적음.
## 해의 그림자는 2048, 갈래 둘(설계 7장 폰 보통). 모형은 한 갈래 안에 들게 가까이 세움.
## 이 컴퓨터(맥, Metal)의 값이지 아이폰의 값이 아님. 같은 모형 파일을 GLTFDocument 로 직접 읽어 가져오기 스크립트와 상관이 없음.

var dir := ""
var out := ""
var hidden := false
var cam: Camera3D
var sun: DirectionalLight3D
var holder: Node3D


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--dir="):
			dir = a.substr(6)
		elif a.begins_with("--out="):
			out = a.substr(6)
		elif a == "--hidden":
			hidden = true
	create_timer(200.0).timeout.connect(func(): printerr("시간 넘음"); print("EXIT_CODE=2"); quit(2))
	_run()


func _draw() -> void:
	await process_frame
	await process_frame
	if hidden:
		RenderingServer.force_draw(false)
	else:
		await RenderingServer.frame_post_draw


func _count() -> Array:
	await _draw()
	return [int(RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)),
		int(RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME))]


func _run() -> void:
	var rootn := Node3D.new()
	root.add_child(rootn)
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.8, 0.75, 0.8)
	var we := WorldEnvironment.new()
	we.environment = env
	rootn.add_child(we)
	sun = DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-40, -50, 0)
	sun.shadow_enabled = true
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	sun.directional_shadow_max_distance = 30.0
	rootn.add_child(sun)
	var floor_mesh := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(60, 60)
	floor_mesh.mesh = pm
	rootn.add_child(floor_mesh)
	cam = Camera3D.new()
	cam.current = true
	rootn.add_child(cam)
	cam.look_at_from_position(Vector3(0, 1.6, 3.4), Vector3(0, 0.6, 0))
	holder = Node3D.new()
	rootn.add_child(holder)

	var base_w: Array = await _count()
	sun.shadow_enabled = false
	var base_n: Array = await _count()
	sun.shadow_enabled = true

	var files := DirAccess.get_files_at(dir)
	files.sort()
	var lines := ["| 파일 | 그리기(그림자 있음) | 그리기(그림자 없음) | 세모 |", "|---|---:|---:|---:|"]
	var tot_w := 0
	var tot_n := 0
	for f in files:
		if not f.ends_with(".glb"):
			continue
		var doc := GLTFDocument.new()
		var st := GLTFState.new()
		if doc.append_from_file(dir.path_join(f), st) != OK:
			printerr("못 읽음 ", f)
			continue
		var n := doc.generate_scene(st) as Node3D
		holder.add_child(n)
		# 키를 1 m 안팎으로(모형 크기에 상관없이 화면 안에 듦)
		var lo := Vector3(INF, INF, INF)
		var hi := Vector3(-INF, -INF, -INF)
		for mi in n.find_children("*", "MeshInstance3D", true, false):
			var bb := (mi as MeshInstance3D).global_transform * (mi as MeshInstance3D).get_aabb()
			lo = lo.min(bb.position)
			hi = hi.max(bb.end)
		var big := maxf(maxf(hi.x - lo.x, hi.y - lo.y), hi.z - lo.z)
		n.scale = Vector3.ONE * (1.0 / maxf(big, 0.001))
		var ap := n.find_child("AnimationPlayer", true, false) as AnimationPlayer
		if ap and ap.has_animation("idle"):
			ap.play("idle")
		var w: Array = await _count()
		sun.shadow_enabled = false
		var nn: Array = await _count()
		sun.shadow_enabled = true
		var dw: int = w[0] - base_w[0]
		var dn: int = nn[0] - base_n[0]
		var tris: int = (w[1] - base_w[1])
		lines.append("| %s | %d | %d | %d |" % [f, dw, dn, tris])
		tot_w += dw
		tot_n += dn
		holder.remove_child(n)
		n.free()
	lines.append("")
	lines.append("빈 장면: 그림자 있음 %d, 없음 %d. 합계(모형 한 마리씩): 그림자 있음 %d, 없음 %d" % [base_w[0], base_n[0], tot_w, tot_n])
	lines.append("렌더러 %s, 맥에서 잰 값(아이폰 값이 아님)" % RenderingServer.get_current_rendering_method())
	var text := "\n".join(lines)
	print(text)
	if out != "":
		var wf := FileAccess.open(out, FileAccess.WRITE)
		wf.store_string(text + "\n")
	rootn.free()
	print("EXIT_CODE=0")
	quit(0)
