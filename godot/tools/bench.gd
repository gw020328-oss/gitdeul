extends SceneTree
## 빠르기 재기(G8). 한 장면 시간, 그리기 횟수, 세모 수를 품질 단계마다 표로 냄. 웹 판의 `--bench=1`에 해당함.
##   godot --path godot --script res://tools/bench.gd -- --set=field
## 쓰는 것은 tools/shots/run.py bench(창이 멈추면 다시 함). 직접 돌릴 때의 고를 것
##   --set=묶음이나 장면 이름(기본 field_tend_day)   --tiers=all 또는 쉼표로 나눈 단계(기본 all = 다섯 단계 모두)
##   --size=pc 또는 phone  장면의 창 크기를 모두 이것으로(기본은 장면마다의 크기)
##   --reps=9 --frames=300  한 번에 frames 장면을 재는 것을 reps번 되풀이함(기본 9번 x 300장면)
##   --out=<폴더>  bench.md와 bench.json을 씀      --timeout=초(기본 180. 실제 시간)
## 숫자
##   한 장면(ms)  되풀이마다 평균을 내고 그 가운데 값. 수직 동기와 초당 장면 한도를 끄고 잼(장면 사이를 기다리지 않고 도는 만큼)
##   흔들림(%)    되풀이 평균들의 (가장 큰 값 - 가장 작은 값) / 가운데 값
##   느린 장면    모든 장면 시간의 95번째 백분위수(ms)
##   --hidden  창에 그리지 않고 장면마다 force_draw로 그림(run_window.py가 숨겨서 띄울 때 붙임). 이때 한 장면 시간은 그리기만 이어서 불러 잰 시간임(게임 코드와 창에 내보내는 몫이 빠짐)
## --fixed-fps를 붙이지 말 것(시간이 고정되면 실제 빠르기가 아님). 창이 있어야 함(--headless는 그리지 않음).
## 이 컴퓨터(Metal)에서는 GPU 시간 재기 값이 0이라 벽시계 시간만 씀. 폰의 빠르기는 폰에서 다시 잼(설계 12장).
## 출력: 표 줄(`| `로 시작)과 단계마다 `BENCH {json}` 한 줄. 끝나는 값: 0 다 쟀음, 1 잘못된 쓰기나 장면 오류, 2 시간 넘김.

var stage := "시작"

const HEADER := "| 장면 | 단계 | 창 | 3D 배율 | 한 장면(ms) | 흔들림(%) | 느린 장면(ms) | 초당 장면 | 그리기 | 세모 |"
const DIVIDER := "|---|---|---|---|---|---|---|---|---|---|"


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
	var ids := ShotKit.pick(cat, args.get("set", args.get("scene", "field_tend_day")), errs)
	var tiers: Array = Quality.TIERS.keys() if args.get("tiers", "all") == "all" else Array(args["tiers"].split(",", false))
	for t in tiers:
		if not Quality.TIERS.has(t):
			errs.append("모르는 품질 단계: " + t)
	var size_name: String = args.get("size", "")
	if size_name != "" and not cat["sizes"].has(size_name):
		errs.append("모르는 창 크기: " + size_name)
	if not errs.is_empty() or ids.is_empty():
		printerr("쓰기가 잘못됨: " + " / ".join(errs))
		ShotKit.finish(self, 1)
		return
	var reps := maxi(1, int(args.get("reps", "9")))
	var frames := maxi(10, int(args.get("frames", "300")))
	var t0 := Time.get_ticks_msec()
	var timeout := float(args.get("timeout", "180"))
	create_timer(timeout).timeout.connect(func(): printerr("시간 넘음(%d초, %s, 그린 장면 %d). 창이 그리기를 멈춘 듯" % [int(timeout), stage, Engine.get_frames_drawn()]); ShotKit.finish(self, 2))
	await process_frame
	# 재는 동안 수직 동기와 초당 장면 한도를 끔(고도의 개발 판은 한도를 걸지 않지만, 설정이 남긴 것이 있을 수 있음)
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	var old_settings: Variant = ShotKit.use_temp_settings(self)
	var rows: Array = []
	print(HEADER)
	print(DIVIDER)
	for id in ids:
		for tier in tiers:
			var scene: Dictionary = (cat["scenes"][id] as Dictionary).duplicate()
			scene["tier"] = tier
			if size_name != "":
				scene["size"] = size_name
			stage = "%s %s 차리는 중" % [id, tier]
			var built := await ShotKit.build(self, cat, scene)
			stage = "%s %s 재는 중" % [id, tier]
			var per_rep: Array = []
			var all_ms: Array = []
			for r in reps:
				var rep_t0 := Time.get_ticks_usec()
				var last := rep_t0
				if ShotKit.force_draw:
					# 숨긴 창은 장면 사이를 화면 주기(약 8.3ms)에 맞춰 쉬어 버려서, 장면 시간이 모두 그 값으로 나옴. 그래서 장면 돌리기 없이 그리기만 이어서 부르고,
					# 끝에서 그림을 읽어 와(GPU가 끝날 때까지 기다림) 걸린 시간을 나눔. 게임 코드(_process)는 안 돌고 그리기 몫만 잼
					for i in frames:
						RenderingServer.force_draw(false)
						var t_call := Time.get_ticks_usec()
						all_ms.append((t_call - last) / 1000.0)
						last = t_call
					root.get_texture().get_image()
					last = Time.get_ticks_usec()
				else:
					for i in frames:
						await process_frame
						var now := Time.get_ticks_usec()
						all_ms.append((now - last) / 1000.0)
						last = now
				per_rep.append((last - rep_t0) / 1000.0 / frames)
			await RenderingServer.frame_post_draw
			var info := ShotKit.render_info()
			var st := ShotKit.stats(per_rep)
			var p95 := _percentile(all_ms, 95.0)
			var row := {
				"scene": id, "tier": tier, "size": "%dx%d" % [root.size.x, root.size.y], "scale_3d": Quality.TIERS[tier]["scale_3d"],
				"median_ms": st["median"], "min_ms": st["min"], "max_ms": st["max"], "spread_pct": st["spread_pct"],
				"p95_ms": p95, "fps": 1000.0 / st["median"] if st["median"] > 0.0 else 0.0,
				"draws": info["draws"], "prims": info["prims"], "reps": reps, "frames": frames,
				"renderer": info["renderer"], "device": info["device"], "notes": Array(built["notes"]),
			}
			rows.append(row)
			print(format_row(row))
			print("BENCH " + JSON.stringify(row))
			ShotKit.release(self, built)
	ShotKit.restore_settings(self, old_settings)
	var out := str(args.get("out", ""))
	if out != "":
		DirAccess.make_dir_recursive_absolute(out)
		var f := FileAccess.open(out.path_join("bench.json"), FileAccess.WRITE)
		f.store_string(JSON.stringify(rows, "\t") + "\n")
		f.close()
		var m := FileAccess.open(out.path_join("bench.md"), FileAccess.WRITE)
		m.store_string(HEADER + "\n" + DIVIDER + "\n")
		for r in rows:
			m.store_string(format_row(r) + "\n")
		m.close()
	print("잰 시간 %.0f초, 되풀이 %d번 x %d장면" % [(Time.get_ticks_msec() - t0) / 1000.0, reps, frames])
	ShotKit.finish(self, 0)


static func format_row(r: Dictionary) -> String:
	return "| %s | %s | %s | %.2f | %.2f | %.1f | %.2f | %.0f | %d | %d |" % [
		r["scene"], r["tier"], r["size"], r["scale_3d"], r["median_ms"], r["spread_pct"], r["p95_ms"], r["fps"], r["draws"], r["prims"]]


## 작은 순으로 놓은 값에서 p번째 백분위수(가까운 순위)
static func _percentile(values: Array, p: float) -> float:
	if values.is_empty():
		return 0.0
	var v := values.duplicate()
	v.sort()
	return float(v[clampi(int(ceil(p / 100.0 * v.size())) - 1, 0, v.size() - 1)])
