extends SceneTree
## 메인 장면을 띄워 정한 장면 수만큼 돌린 뒤 그림 한 장을 찍음. G8의 찍기 도구(tools/shots/)가 서기 전까지 쓰는 간단한 것(G0).
##   godot --path godot --resolution 1920x1080 --fixed-fps 30 --script res://tools/snap.gd -- --out=/어디/그림.png
## 고를 것: --frames=120(돌릴 장면 수), --mode=tend 또는 walk
## 창을 띄워야 함(--headless는 그림을 그리지 않음). 그림의 크기는 --resolution의 화소 그대로임.

var out := ""
var frames := 120
var mode := "tend"


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out = a.substr(6)
		elif a.begins_with("--frames="):
			frames = int(a.substr(9))
		elif a.begins_with("--mode="):
			mode = a.substr(7)
	if out == "":
		printerr("--out=<그림.png> 이 필요함")
		quit(1)
		return
	create_timer(30.0).timeout.connect(func(): printerr("시간 넘음"); quit(2))
	var main: Node = (load("res://main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	await process_frame
	root.get_node("Game").set_mode(mode)
	for i in frames:
		await process_frame
	await RenderingServer.frame_post_draw
	var img := root.get_texture().get_image()
	img.save_png(out)
	print("찍음 %s %dx%d, %d장면, 렌더러 %s" % [out, img.get_width(), img.get_height(), frames, RenderingServer.get_current_rendering_method()])
	main.free()
	quit(0)
