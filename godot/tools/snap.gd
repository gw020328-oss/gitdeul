extends SceneTree
## 메인 장면을 띄워 정한 장면 수만큼 돌린 뒤 그림 한 장을 찍음. G8의 찍기 도구(tools/shots/)가 서기 전까지 쓰는 간단한 것(G0).
##   godot --path godot --resolution 1920x1080 --fixed-fps 30 --script res://tools/snap.gd -- --out=/어디/그림.png
## 고를 것: --frames=120(돌릴 장면 수), --mode=tend 또는 walk
## 창을 띄워야 함(--headless는 그림을 그리지 않음). 그림의 크기는 --resolution의 화소 그대로임.
## 화면을 뺏지 않고 찍으려면 godot/tools/run_window.sh로 부름(맨 위의 tools/README.md). 그때는 --hidden이 붙고 force_draw로 그림.
## 마지막 줄에 EXIT_CODE=n을 찍음(open으로 띄우면 종료 코드를 못 받아서).

var out := ""
var frames := 120
var mode := "tend"
var hidden := false


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out = a.substr(6)
		elif a.begins_with("--frames="):
			frames = int(a.substr(9))
		elif a.begins_with("--mode="):
			mode = a.substr(7)
		elif a == "--hidden":
			hidden = true
	if out == "":
		printerr("--out=<그림.png> 이 필요함")
		_finish(1)
		return
	create_timer(30.0).timeout.connect(func(): printerr("시간 넘음"); _finish(2))
	var main: Node = (load("res://main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	await process_frame
	root.get_node("Game").set_mode(mode)
	for i in frames:
		await process_frame
		if hidden:
			RenderingServer.force_draw(false)
	if hidden:
		RenderingServer.force_draw(false)
	else:
		await RenderingServer.frame_post_draw
	var img := root.get_texture().get_image()
	img.save_png(out)
	print("찍음 %s %dx%d, %d장면, 렌더러 %s" % [out, img.get_width(), img.get_height(), frames, RenderingServer.get_current_rendering_method()])
	main.free()
	_finish(0)


func _finish(code: int) -> void:
	print("EXIT_CODE=%d" % code)
	quit(code)
