extends SceneTree
## 정한 장면(tools/shots/sets.json)을 차려 그림으로 찍음(G8). 웹 판의 `shots.js shoot`에 해당함.
##   godot --path godot --resolution 1920x1080 --fixed-fps 30 --script res://tools/shots/shots.gd -- --set=field --out=/어디/폴더
## 고를 것
##   --set=묶음이나 장면 이름(쉼표로 여럿, all이면 전부)   --out=그림을 둘 폴더(필수)
##   --tier=pc_low처럼 장면의 품질 단계를 모두 바꿔 찍음   --list  장면 목록만 보임
##   --timeout=초(기본 60)  이 시간이 넘으면 2로 끝남. --fixed-fps에서는 게임 시간이라, 창이 멈추면 실제로는 금방 넘음
## 그림 이름은 <장면 이름>.png. 장면마다 `SHOT {json}` 한 줄을 출력함(크기, 단계, 렌더러, 그리기 횟수 등).
## 창을 띄워야 함(--headless는 그림을 그리지 않음). 같은 그림이 나오게 --fixed-fps 30을 꼭 붙임.
## 창이 그리기를 멈추는 일이 이 컴퓨터에서 가끔 있어, 시간 넘김과 다시 하기는 tools/shots/run.py가 함(그쪽으로 돌리는 것이 기본).
##   --hidden            창에 그리지 않고 force_draw로 그림(run_window.py가 숨겨서 띄울 때 붙임)
## 끝나는 값: 0 다 찍음, 1 잘못된 쓰기나 장면 오류, 2 시간 넘김. 마지막 줄에 `EXIT_CODE=n`도 찍음.

var out_dir := ""
var timeout := 60.0


func _initialize() -> void:
	var args := ShotKit.parse_args(OS.get_cmdline_user_args())
	ShotKit.setup_run(args)
	var loaded := ShotKit.load_catalog()
	var cat: Dictionary = loaded["catalog"]
	if not (loaded["errors"] as PackedStringArray).is_empty():
		printerr("장면 목록 오류:\n  " + "\n  ".join(loaded["errors"]))
		ShotKit.finish(self, 1)
		return
	var errs := PackedStringArray()
	var ids := ShotKit.pick(cat, args.get("set", args.get("scene", "all")), errs)
	if args.has("list"):
		for id in ids:
			var s: Dictionary = cat["scenes"][id]
			print("%s\t%s\t%s\t%s\t%s\t%s" % [id, s["set"], s["mode"], s.get("time", "-"), s["tier"], s["size"]])
		ShotKit.finish(self, 0)
		return
	if not errs.is_empty() or ids.is_empty():
		printerr("고른 장면이 없거나 모름: " + " / ".join(errs))
		ShotKit.finish(self, 1)
		return
	out_dir = args.get("out", "")
	if out_dir == "":
		printerr("--out=<폴더>가 필요함")
		ShotKit.finish(self, 1)
		return
	timeout = float(args.get("timeout", "60"))
	# 시간을 고정한 길(--fixed-fps)에서는 이 시간이 게임 시간임. 창이 그리기를 멈추면 장면이 막힘 없이 돌아 실제로는 1~2초 만에 넘음
	var t0 := Time.get_ticks_msec()
	create_timer(timeout).timeout.connect(func(): printerr("시간 넘음(게임 시간 %d초, 실제 %.1f초). 창이 그리기를 멈춘 듯" % [int(timeout), (Time.get_ticks_msec() - t0) / 1000.0]); ShotKit.finish(self, 2))
	DirAccess.make_dir_recursive_absolute(out_dir)
	# 자동 로드 Game이 _ready에서 품질 단계를 창에 쓰므로, 한 장면 기다린 뒤에 시작함
	await process_frame
	var old_settings: Variant = ShotKit.use_temp_settings(self)
	var failed := 0
	for id in ids:
		var scene: Dictionary = (cat["scenes"][id] as Dictionary).duplicate()
		if args.has("tier"):
			scene["tier"] = args["tier"]
			if not Quality.TIERS.has(args["tier"]):
				printerr("모르는 품질 단계: " + args["tier"])
				ShotKit.finish(self, 1)
				return
		var built := await ShotKit.build(self, cat, scene)
		var img := await ShotKit.capture(self)
		var path := out_dir.path_join(id + ".png")
		var err := img.save_png(path)
		if err != OK:
			printerr("저장 못 함 %s (%s)" % [path, error_string(err)])
			failed += 1
		else:
			var info := ShotKit.render_info()
			info.merge({"scene": id, "file": id + ".png", "width": img.get_width(), "height": img.get_height(),
				"tier": scene["tier"], "mode": scene["mode"], "time": scene.get("time", ""),
				"frames": built["frames"], "notes": Array(built["notes"])})
			print("SHOT " + JSON.stringify(info))
		ShotKit.release(self, built)
	ShotKit.restore_settings(self, old_settings)
	ShotKit.finish(self, 1 if failed > 0 else 0)
