extends SceneTree
## 이웃 한 종의 움직임을 여러 장 이어 붙인 띠로 찍음(G6). 진짜 땅(World) 위에 이웃을 세우고, 줄거리대로 사람이 다가오게 하며
## 정한 때마다 한 장씩 잘라 가로로 붙임. 같은 줄거리는 같은 그림이 나옴(이웃마다 난수 씨가 고정이고 --fixed-fps 30).
##
## 창이 뜨니 직접 돌리지 않고 run_window.sh 를 거침(tools/README.md 맨 위. 사람이 5분 넘게 손을 안 댔을 때만 뜸. 아니면 종료 코드 75):
##   godot/tools/run_window.sh -- --path godot --resolution 1920x1080 --fixed-fps 30 --script res://actors/dev/actor_strip.gd -- --sp=crane --out=/절대/자리
## 그림 없이 줄거리만 보려면(창 없음, 0.5초마다 상태를 적음. 정할 때 맞출 때를 고르는 데 씀):
##   godot --headless --path godot --script res://actors/dev/actor_strip.gd -- --sp=crane --dry
## 고를 것: --sp=crane|swan|kestrel(쉼표로 여럿이면 한 번에 창 하나로 차례로 찍음. crane@2 처럼 @번호를 붙이면 카메라 후보 CAMS[2]로 찍고 파일 이름에 _2 를 붙임)  --out=그림 폴더(그림을 찍을 때만)  --times=1,2,3 줄거리의 때를 덮어씀  --crop=560 한 장의 크기(화소)
## 남기는 것: <폴더>/<종>_띠.png 와 <종>_띠.json(장마다 때, 상태, 몸짓, 사람까지의 거리)

const DT := 1.0 / 30.0

## 카메라가 서는 자리 후보: 이웃의 처음 자리에서 [동쪽 x, 높이, 남쪽 z](m). 소나무나 볏짚 더미가 가리면 다른 후보로 찍어 눈으로 고름
const CAMS := [[4.6, 0.9, 4.6], [-4.6, 0.9, 4.6], [4.6, 0.9, -4.6], [-4.6, 0.9, -4.6], [0.0, 0.9, 6.0], [0.0, 0.9, -6.0], [6.0, 0.9, 0.0], [-6.0, 0.9, 0.0]]

## 종마다의 줄거리. person: [때, 이웃의 처음 자리에서 사람까지 거리(m)] 를 곧게 잇는 길(사람은 +x 쪽에서 옴). shots: 찍을 때(초)
const STORIES := {
	"crane": {
		"stage": 2, "cell": "0,0", "idx": 0, "cam": 3, "who": "두루미(걷는 새, 머묾). 먹다가, 사람이 다가오면 경계하고 물러나다가, 사람이 서 있으면 다시 먹음",
		"person": [[0.0, 14.0], [1.0, 14.0], [5.5, 3.6], [8.5, 0.6], [60.0, 0.6]],
		"shots": [1.5, 4.4, 6.0, 6.8, 7.4, 8.0, 11.0, 19.0],
	},
	"swan": {
		"stage": 2, "cell": "-2,2", "idx": 0, "cam": 0, "who": "큰고니(떠 있는 새, 머묾). 떠서 쉬다가 고개를 묻고 먹고, 사람이 다가오면 경계하고 비켜 감",
		"person": [[0.0, 16.0], [14.0, 16.0], [21.0, 3.4], [25.0, 1.4], [60.0, 1.4]],
		"shots": [1.0, 4.0, 7.5, 9.0, 15.5, 21.6, 24.0, 28.0],
	},
	"kestrel": {
		"stage": 3, "cell": "0,1", "idx": 0, "cam": 2, "who": "황조롱이(떠서 사냥하는 새, 깃듦). 들판 위에 떠서 날갯짓하다가 14초마다 내리꽂음",
		"person": [[0.0, 20.0], [60.0, 20.0]],
		"shots": [3.0, 6.0, 9.0, 11.6, 12.1, 12.5, 13.0, 13.8],
	},
}

var dry := false
var out_dir := ""
var sp := "crane"
var sps: PackedStringArray = ["crane"]
var cam_k := 0  # 종@번호 로 고른 카메라 후보. 번호를 안 적으면 0 이고 파일 이름에 번호를 붙이지 않음
var tagged := false
var crop := 560
var story: Dictionary
var t := 0.0
var _last_d := -1.0
var _still := 0.0


func _initialize() -> void:
	var args := ShotKit.parse_args(OS.get_cmdline_user_args())
	ShotKit.setup_run(args)
	dry = args.has("dry")
	sps = String(args.get("sp", "crane")).split(",", false)
	out_dir = args.get("out", "")
	crop = int(args.get("crop", "560"))
	for one in sps:
		if not STORIES.has(String(one).split("@")[0]):
			printerr("모르는 종 " + one)
			ShotKit.finish(self, 1)
			return
	if out_dir == "" and not dry:
		printerr("--out=<폴더>(또는 --dry)가 필요함")
		ShotKit.finish(self, 1)
		return
	create_timer(300.0).timeout.connect(func() -> void:
		printerr("시간 넘음")
		ShotKit.finish(self, 2))
	await process_frame
	var old_settings: Variant = ShotKit.use_temp_settings(self)
	for one in sps:
		var parts := String(one).split("@")
		sp = parts[0]
		tagged = parts.size() > 1
		story = (STORIES[sp] as Dictionary).duplicate(true)
		cam_k = int(parts[1]) if tagged else int(story.get("cam", 0))
		if args.has("times"):
			story.shots = []
			for v in String(args["times"]).split(","):
				story.shots.append(float(v))
		t = 0.0
		_last_d = -1.0
		_still = 0.0
		await _run()
	ShotKit.restore_settings(self, old_settings)
	ShotKit.finish(self, 0)


func _run() -> void:
	var loaded := ShotKit.load_catalog()
	var scene := {"set": "actors", "setup": "empty", "mode": "walk", "time": "day", "tier": "pc_mid", "size": "pc", "frames": 3}
	var built := await ShotKit.build(self, loaded["catalog"], scene)
	var main: Node = built["main"]
	var root = await _stage(main)  # ActorsRoot. 이 스크립트는 자동 로드(Game, Bus)가 서기 전에 읽혀서 Actor 꼴을 이름으로 쓰지 않음
	var a = root.of_species(sp)[int(story.idx)]
	var spot: Vector2 = a.p
	root.observer_fn = _person.bind(spot)
	root.set_process(false)  # 한 장면씩 직접 돌림
	var cam := Camera3D.new()
	cam.fov = 32.0
	main.add_child(cam)
	var h: float = maxf(a.h, 1.0 if sp != "kestrel" else 3.0)
	var base_h: float = a.y0
	var co: Array = CAMS[cam_k]
	cam.look_at_from_position(Vector3(spot.x + float(co[0]), base_h + float(co[1]) + (1.2 if sp == "kestrel" else 0.0), spot.y + float(co[2])), Vector3(spot.x, base_h + (1.6 if sp == "kestrel" else 0.55 * h), spot.y))
	cam.current = true
	var shots: Array = story.shots
	var strips: Array[Image] = []
	var log := []
	var si := 0
	var steps := int((float(shots.back()) + 0.2) / DT)
	var next_print := 0.0
	for n in steps + 1:
		t = n * DT
		root.update(DT, _person(spot))
		await process_frame
		if dry and t >= next_print:
			next_print += 0.4
			print("t=%5.1f  사람 %.1fm  상태 %-7s 몸짓 %-5s 높이 %.2f 자리 (%.1f, %.1f)" % [t, _dist(t), a.state, a.mode, a.alt, a.p.x, a.p.y])
		if si < shots.size() and t + 1e-6 >= float(shots[si]):
			log.append({"t": snappedf(t, 0.01), "state": a.state, "mode": a.mode, "person_m": snappedf(_dist(t), 0.01), "alt_m": snappedf(a.alt, 0.01), "model": "그림에서 만든 모형" if a.meshy else "간단한 모형"})
			si += 1
			if not dry:
				var img := await ShotKit.capture(self)
				var p := cam.unproject_position(a.global_position + Vector3(0.0, maxf(0.6, h * 0.45), 0.0))
				var cx := clampi(int(p.x) - crop / 2, 0, img.get_width() - crop)
				var cy := clampi(int(p.y) - crop / 2, 0, img.get_height() - crop)
				strips.append(img.get_region(Rect2i(cx, cy, crop, crop)))
	if not dry:
		var sheet := Image.create(crop * strips.size(), crop, false, strips[0].get_format())
		for i in strips.size():
			sheet.blit_rect(strips[i], Rect2i(0, 0, crop, crop), Vector2i(i * crop, 0))
		DirAccess.make_dir_recursive_absolute(out_dir)
		sheet.save_png(out_dir.path_join("%s_띠%s.png" % [sp, ("_%d" % cam_k) if tagged else ""]))
		var jf := FileAccess.open(out_dir.path_join("%s_띠%s.json" % [sp, ("_%d" % cam_k) if tagged else ""]), FileAccess.WRITE)
		jf.store_string(JSON.stringify({"종": sp, "줄거리": story.who, "한 장의 크기": crop, "장": log, "렌더러": RenderingServer.get_current_rendering_method()}, "\t", false))
		jf.close()
		print("찍음 %s (%d장, %dx%d)" % [out_dir.path_join("%s_띠%s.png" % [sp, ("_%d" % cam_k) if tagged else ""]), strips.size(), sheet.get_width(), sheet.get_height()])
	else:
		print("줄거리 확인 끝. 장 ", log)
	ShotKit.release(self, built)


## 이웃을 세움: 칸을 지정하고 단계를 맞춰 규칙대로 서게 함
func _stage(main: Node) -> Node:
	var game: Node = get_root().get_node("Game")
	game.new_game("", "")
	await process_frame
	var world: Node = main.get_node("World")
	world.set("follow_clock", false)
	world.call("set_time", 0.36)
	var keys := PackedStringArray(["-2,2", "-1,2", "-1,1", "-2,3"])
	if sp == "swan":
		for k in keys:
			game.state.z.field.tiles[k] = "water"
		get_root().get_node("Bus").land.emit("field", keys, true)
	game.state.clock = game.sim.phase_start("day") + 5.0
	game.sim.reset_phase()
	game.state.z.field.here.clear()
	game.state.z.field.here[sp] = {"cell": story.cell}
	game.state.met[sp] = true
	game.state.comfort[sp] = [0, 0, float(game.cfg.comfort.stay), float(game.cfg.comfort.settle)][int(story.stage)]
	var ui := main.get_node_or_null("UI")
	if ui != null:
		ui.set("visible", false)  # 화면 틀이 띠에 찍히지 않게
	var root = main.get_node_or_null("Actors")  # main.tscn 에 있으면 그것을, 없으면 더함
	if root == null:
		root = (load("res://actors/actors.tscn") as PackedScene).instantiate()
		main.add_child(root)
	root.throttle = false
	root.sync()
	for i in 6:
		await process_frame
	return root


func _dist(at: float) -> float:
	var pts: Array = story.person
	if at <= float(pts[0][0]):
		return float(pts[0][1])
	for i in range(1, pts.size()):
		if at <= float(pts[i][0]):
			var a0: Array = pts[i - 1]
			var a1: Array = pts[i]
			var u := (at - float(a0[0])) / (float(a1[0]) - float(a0[0]))
			return lerpf(float(a0[1]), float(a1[1]), u)
	return float(pts.back()[1])


## 걷는 화면의 observer() 꼴. 사람은 이웃의 처음 자리에서 +x 쪽 dist 만큼에 섬. 거리가 바뀌지 않는 동안 still 이 쌓임
func _person(spot: Vector2) -> Dictionary:
	var d := _dist(t)
	if absf(d - _last_d) < 1e-3:
		_still += DT
	else:
		_still = 0.0
	_last_d = d
	return {"on": true, "x": spot.x + d, "z": spot.y, "still": _still, "fast": false, "hide": false, "k": 1.0}
