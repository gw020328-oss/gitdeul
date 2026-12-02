extends SceneTree
## 땅만 띄워 정한 자리와 때에 그림을 찍고 빠르기를 잼 (G2). G8의 찍기 도구(tools/shots/)가 서기 전까지 쓰는 것.
## 카메라 자리는 웹 판 shots.js 와 같음: 가꾸기(TD.az 0.677, 높이각 0.54, 시야 29도), 둘레에서 판(fieldIn), 가장자리에서 바깥(edgeOut).
##   godot --path godot --resolution 1920x1080 --disable-vsync --script res://world/dev/world_shots.gd -- --out=<폴더>
## 고를 것
##   --tier=pc_mid          품질 단계(core/quality.gd)
##   --times=dawn,day,dusk,night   때
##   --views=tend,walk,edge 자리
##   --bench=1              자리마다 300장면을 돌려 한 장면 시간, 그리기 횟수, 세모 수를 잼(그림은 찍지 않음, 시간 고정 없이 돌림)
##   --cells=1              칸 바꾸기 시간을 잼
## 창을 띄워야 함(--headless는 그림을 그리지 않음).

const TIMES := {"dawn": 0.06, "day": 0.36, "dusk": 0.71, "night": 0.9}
const NAMES := {"dawn": "1새벽", "day": "2낮", "dusk": "3해질녘", "night": "4밤"}
const VNAMES := {"tend": "가꾸기", "walk": "둘레에서_판", "edge": "가장자리에서_바깥"}

var out := ""
var tier := "pc_mid"
var times: PackedStringArray = ["dawn", "day", "dusk", "night"]
var views: PackedStringArray = ["tend", "walk"]
var bench := false
var cells := false
var world  # WorldRoot. 타입을 적으면 자동 로드(Game)가 서기 전에 world.gd를 읽어 컴파일이 깨짐
var cam: Camera3D


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out = a.substr(6)
		elif a.begins_with("--tier="):
			tier = a.substr(7)
		elif a.begins_with("--times="):
			times = a.substr(8).split(",")
		elif a.begins_with("--views="):
			views = a.substr(8).split(",")
		elif a == "--bench=1":
			bench = true
		elif a == "--cells=1":
			cells = true
	if out == "" and not bench and not cells:
		printerr("--out=<폴더> 가 필요함")
		quit(1)
		return
	if out != "":
		DirAccess.make_dir_recursive_absolute(out)
	create_timer(600.0).timeout.connect(func(): printerr("시간 넘음"); quit(2))
	await process_frame
	var game: Node = root.get_node("Game")
	game.settings.set_value("graphics/quality", tier)
	game.apply_graphics()
	var t0 := Time.get_ticks_usec()
	world = (load("res://world/world.tscn") as PackedScene).instantiate()
	world.follow_clock = false
	root.add_child(world)
	print("지음 %.0fms (그 가운데 땅: %s), 단계 %s, 흩뿌림 %s" % [(Time.get_ticks_usec() - t0) / 1000.0, world.terrain.stats, tier, world.scatter.counts])
	cam = Camera3D.new()
	cam.near = 0.1
	cam.far = 320.0
	root.add_child(cam)
	cam.make_current()
	if cells:
		await _cells()
	for v in views:
		for tn in times:
			_place(v)
			world.set_time(TIMES[tn])
			if bench:
				await _bench(v, tn)
				continue
			for i in 40:
				await process_frame
			await RenderingServer.frame_post_draw
			var img := root.get_texture().get_image()
			var path := "%s/%s_%s.png" % [out, NAMES[tn], VNAMES[v]]
			img.save_png(path)
			print("찍음 ", path)
	world.free()
	cam.free()
	quit(0)


func _place(v: String) -> void:
	var U := Terrain.U
	var terr: Terrain = world.terrain
	var zr := terr.zone_r
	if v == "tend":
		world.set_mode("tend")
		var vp := root.get_visible_rect().size
		var asp := maxf(1.0, 1.35 / maxf(0.5, vp.x / vp.y))
		var d := 4.15 * zr * asp * U
		var az := 0.677
		var el := 0.54
		cam.fov = 29.0
		cam.position = Vector3(sin(az) * cos(el) * d, sin(el) * d, cos(az) * cos(el) * d)
		cam.look_at(Vector3(0, -0.75 * U, 0))
		return
	world.set_mode("walk")
	cam.fov = 52.0
	var a := terr.view_a
	var r: float
	var pitch: float
	var dir: Vector2
	if v == "walk":
		r = zr * 2.3
		pitch = -0.1
		dir = Vector2(-cos(a), -sin(a))
	else:
		r = zr - 0.55
		pitch = -0.03
		dir = Vector2(cos(a), sin(a))
	var x := cos(a) * r * U
	var z := sin(a) * r * U
	var y := maxf(terr.height_at(x, z), Terrain.WL * U) + 0.5 * U
	cam.position = Vector3(x, y, z)
	var fwd := Vector3(dir.x * cos(pitch), sin(pitch), dir.y * cos(pitch))
	cam.look_at(cam.position + fwd)


func _bench(v: String, tn: String) -> void:
	for i in 30:
		await process_frame
	var n := 300
	var t0 := Time.get_ticks_usec()
	var worst := 0.0
	var last := t0
	for i in n:
		await process_frame
		var now := Time.get_ticks_usec()
		worst = maxf(worst, (now - last) / 1000.0)
		last = now
	var ms := (Time.get_ticks_usec() - t0) / 1000.0 / n
	var calls := Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)
	var prims := Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)
	var objs := Performance.get_monitor(Performance.RENDER_TOTAL_OBJECTS_IN_FRAME)
	print("빠르기\t%s\t%s\t%s\t%.2fms\t가장 긴 %.1fms\t그리기 %d\t세모 %d\t물체 %d" % [tier, v, tn, ms, worst, calls, prims, objs])


## 칸 바꾸기: 판의 여러 칸을 차례로 다른 칸으로 바꾸고 걸린 시간을 잼
func _cells() -> void:
	var keys := ["0,0", "1,-1", "-2,2", "3,0", "-1,-2", "2,1"]
	var kinds := ["water", "reedbed", "marsh", "paddy", "grass", "wood"]
	var worst := 0.0
	var sum := 0.0
	for i in keys.size():
		var ch := {keys[i]: kinds[i]}
		var ms: float = world.update_cells(PackedStringArray([keys[i]]), ch)
		worst = maxf(worst, ms)
		sum += ms
		await process_frame
	print("칸 바꾸기\t%s\t평균 %.2fms\t가장 긴 %.2fms" % [tier, sum / keys.size(), worst])
