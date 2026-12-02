extends SceneTree
## 가꾸는 화면의 그림 넉 장을 찍는 도구(G3). 가짜 손가락이나 가짜 마우스를 넣어 장면을 만듦.
##   PC 창:   godot --path godot --resolution 1920x1080 --script res://modes/tend/dev/tend_shots.gd -- --out=/어디/폴더 --kind=pc
##   폰 크기: godot --path godot --resolution 1200x540 --script res://modes/tend/dev/tend_shots.gd -- --out=/어디/폴더 --kind=phone
## 찍는 것: 1 처음, 2 물을 고름(같은 땅 무리 테두리와 손끝 칸), 3 끌어 칠하는 중, 4 바꿀 수 없는 칸과 칸의 풀이

const DEV := 7
var out := ""
var kind := "pc"
var tend: Node
var game: Node


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out = a.substr(6)
		elif a.begins_with("--kind="):
			kind = a.substr(7)
	create_timer(60.0).timeout.connect(func(): printerr("시간 넘음"); quit(2))
	game = root.get_node("Game")
	if kind == "phone":
		game.settings._cfg.set_value("ui", "layout", "phone")  # 파일에 쓰지 않음
		game._set_input_kind("touch")
	var main: Node = (load("res://main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	var world: Node = main.get_node("World")
	world.follow_clock = false
	tend = main.get_node("Modes/Tend")
	tend.only_mouse_device = DEV
	await _wait(2)
	world.set_time(0.42)
	await _wait(10)
	print("뷰포트 %s, 줌 %.2f, 높이각 %.2f, 칸 크기 가장 작은 %.0f 가운데값 %.0f 판 가운데 %.0f" % [root.get_visible_rect().size, tend.zoom, tend.el, tend.smallest_cell(), tend.median_cell(), tend.cell_screen_size("0,0")])
	await _shot("1_처음")
	tend.set_tool("water")
	var p: Vector2 = tend.cell_screen_pos("0,1")
	if kind == "phone":
		await _touch(0, p, true)
		await _shot("2_물을_고름_손가락이_닿음")
		await _touch(0, p, false)
	else:
		await _move(p)
		await _shot("2_물을_고름_마우스를_올림")
	# 끌어 칠하기: 0,0 에서 2,0 쪽으로
	var a: Vector2 = tend.cell_screen_pos("-1,1")
	var b: Vector2 = tend.cell_screen_pos("2,-1")
	if kind == "phone":
		await _touch(0, a, true)
		for i in range(1, 13):
			await _drag(0, a.lerp(b, i / 12.0))
		await _shot("3_끌어_칠하는_중")
		await _touch(0, b, false)
	else:
		await _move(a)
		await _button(MOUSE_BUTTON_LEFT, a, true)
		for i in range(1, 13):
			await _move(a.lerp(b, i / 12.0), MOUSE_BUTTON_MASK_LEFT)
		await _shot("3_끌어_칠하는_중")
		await _button(MOUSE_BUTTON_LEFT, b, false)
	# 집 칸(바꿀 수 없음)에 손끝, 풀이
	var h: Vector2 = tend.cell_screen_pos("3,-3")
	if kind == "phone":
		await _touch(0, h, true)
		await _wait(20)
		tend.gestures.advance(0.5)
		await _wait(2)
		await _shot("4_바꿀_수_없는_칸_길게_누름")
		await _touch(0, h, false)
	else:
		await _move(h)
		await create_timer(0.6).timeout
		await _wait(2)
		await _shot("4_바꿀_수_없는_칸_풀이")
	print("돈 %s, 바뀐 칸 %s" % [game.state.money, tend.stroke_info()])
	main.free()
	quit(0)


func _wait(n: int) -> void:
	for i in n:
		await process_frame


func _shot(name: String) -> void:
	await _wait(3)
	await RenderingServer.frame_post_draw
	var img := root.get_texture().get_image()
	var path := "%s/%s_%s.png" % [out, kind, name]
	img.save_png(path)
	print("찍음 ", path)


## parse_input_event는 창의 화소 자리를 받으므로 뷰포트 자리를 창 자리로 바꿔 넣음
func _to_win(p: Vector2) -> Vector2:
	return p * (Vector2(root.size) / root.get_visible_rect().size)


func _touch(i: int, p: Vector2, down: bool) -> void:
	var e := InputEventScreenTouch.new()
	e.index = i
	e.position = _to_win(p)
	e.pressed = down
	Input.parse_input_event(e)
	await _wait(2)


func _drag(i: int, p: Vector2) -> void:
	var e := InputEventScreenDrag.new()
	e.index = i
	e.position = _to_win(p)
	Input.parse_input_event(e)
	await _wait(1)


func _move(p: Vector2, mask: int = 0) -> void:
	var e := InputEventMouseMotion.new()
	e.position = _to_win(p)
	e.button_mask = mask
	e.device = DEV
	Input.parse_input_event(e)
	await _wait(1)


func _button(b: int, p: Vector2, down: bool) -> void:
	var e := InputEventMouseButton.new()
	e.button_index = b
	e.device = DEV
	e.position = _to_win(p)
	e.pressed = down
	Input.parse_input_event(e)
	await _wait(2)
