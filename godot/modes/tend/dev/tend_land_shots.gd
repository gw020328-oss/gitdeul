extends "res://modes/tend/dev/tend_shot_setup.gd"
## 찍기 도구(tools/shots/)의 가꾸는 화면 땅 장면(GD-0 넓은 땅 위의 가꿀 구역). sets.json 의 tl_* 줄이 부름.
## 가꾸는 화면의 카메라를 사람이 갈 수 있는 끝(가장 멀리, 가장 가까이, 돌린 쪽)에 두고 찍음.
## args
##   zoom: 줌(TendMode.ZOOM_MIN 0.45 ~ ZOOM_MAX 1.5). 없으면 처음 값(폰은 손가락 맞춤)
##   az: 처음 방위에 더하는 각(도). el: 높이각(라디안). 없으면 입력 갈래의 값(마우스 0.54, 손가락 0.8)
##   edge: 참이면 당긴 만큼 판 가장자리 쪽(카메라 반대쪽)으로 옮김(TendMode._clamp_pan 의 끝)
##   step: 2 물을 들고 칸 하나에 닿음, 3 끌어 칠하는 중(tend_shot_setup.gd 와 같은 칸)
## 들녘이면 새 판을 열고, 다른 구역이면 찍기 도구가 연 그 구역의 판을 그대로 씀


func shot_setup(main: Node, scene: Dictionary) -> void:
	tree = main.get_tree()
	var game: Node = tree.root.get_node("Game")
	var phone: bool = scene.get("size", "pc") == "phone"
	var a: Dictionary = scene.get("args", {})
	tend = main.get_node("Modes/Tend")
	tend.only_mouse_device = DEV
	if str(scene.get("zone", "field")) == "field":
		game.new_game()
	if phone:
		game.settings.set_value("ui/layout", "phone")  # 찍기 도구가 바꿔 끼운 임시 설정
		game._set_input_kind("touch")
		tend._make_bar()
		tend.fit_touch_zoom()
	else:
		game.settings.set_value("ui/layout", "auto")  # 앞 장면이 폰으로 바꿔 둔 것을 되돌림(한 번에 모아 찍을 때)
		game._set_input_kind("pc")
		tend._make_bar()
	await _wait(2)
	if a.has("el"):
		tend.el = float(a["el"])
	if a.has("az"):
		tend.az = TendMode.CAM_AZ + deg_to_rad(float(a["az"]))
	if a.has("zoom"):
		tend.zoom = clampf(float(a["zoom"]), TendMode.ZOOM_MIN, TendMode.ZOOM_MAX)
	if bool(a.get("edge", false)):
		# 카메라가 보는 쪽(판 가운데 너머)으로 당긴 만큼 끝까지 옮김
		var fwd := -Vector2(sin(tend.az), cos(tend.az))
		tend.pan = fwd * 1e4
	tend.set_zoom(tend.zoom)
	await _wait(2)
	var step := int(a.get("step", 1))
	if step < 2:
		return
	tend.set_tool("water")
	if step == 2:
		var p: Vector2 = tend.cell_screen_pos("0,1")
		if phone:
			await _touch(p, true)
		else:
			await _move(p)
		return
	var p0: Vector2 = tend.cell_screen_pos("-1,1")
	var p1: Vector2 = tend.cell_screen_pos("2,-1")
	if phone:
		await _touch(p0, true)
		for i in range(1, 13):
			await _drag(p0.lerp(p1, i / 12.0))
	else:
		await _move(p0)
		await _button(p0, true)
		for i in range(1, 13):
			await _move(p0.lerp(p1, i / 12.0), MOUSE_BUTTON_MASK_LEFT)
