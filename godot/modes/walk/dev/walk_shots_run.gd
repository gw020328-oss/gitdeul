extends Node
## 걷는 화면의 그림 찍기(G4)의 일하는 쪽. walk_shots.gd 가 불러옴. 창을 띄워야 함(--headless 는 그리지 않음).
##   godot --path godot --resolution 1200x540 --disable-vsync --script res://modes/walk/dev/walk_shots.gd -- --shot=phone_tap --out=/어디/그림.png
## shot: phone_tap(누른 곳으로 걷기), phone_sticks(막대), phone_binoc(쌍안경), pc_walk, pc_hide(탐조대 안), pc_switch(화면 오가기 반쯤)

var out := ""
var shot := "pc_walk"
var main: Node
var w: WalkMode


func run() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out = a.substr(6)
		elif a.begins_with("--shot="):
			shot = a.substr(7)
	main = (load("res://main.tscn") as PackedScene).instantiate()
	get_tree().root.add_child(main)
	await get_tree().process_frame
	var game: Node = Game
	game.new_game("", "")
	game.state.clock = game.sim.phase_start("day") + 30.0
	game.sim.paused = true
	var touch := shot.begins_with("phone")
	if touch:
		game.set_touch_emulation(true)
	game.settings.set_value("controls/walk_mode", Settings.WALK_STICKS if shot == "phone_sticks" else Settings.WALK_TAP)
	w = main.get_node("Modes/Walk")
	if shot == "pc_switch":
		await _frames(20)
		game.set_mode(game.MODE_WALK)
		await _frames(2)
		w.to_spawn()
		w.switch.tw = 0.0
		for i in 6:
			await get_tree().process_frame
		w.switch.tw = 0.48
		await _frames(3)
		await _save()
		return
	game.set_mode(game.MODE_WALK)
	await _frames(2)
	w.switch.finish()
	w.nav.build_all()
	WalkStandIns.summon(w, ["crane", "swan", "wfgoose"])
	var cr := _sp_pos("crane")
	match shot:
		"phone_tap":
			_stand(cr + Vector2(9.0, 5.0), cr)
			w.pitch = -0.12
			await _frames(3)
			var g := cr + Vector2(4.5, 3.0)
			w.walk_to(w.body.nearest_ok(g))
			_steps(0.6)
		"phone_sticks":
			_stand(cr + cr.normalized() * 12.0 + cr.normalized().orthogonal() * 4.0, cr)
			await _frames(3)
			var vh := w.touch._vh()
			var o := Vector2(w.touch._vw() * 0.16, vh * 0.7)
			_finger(0, o, true)
			_drag(0, o + Vector2(WalkTouch.STICK_R * vh * 0.15, -WalkTouch.STICK_R * vh * 0.8))
			_steps(0.8)
		"phone_binoc":
			var far := _roomy(_far_spot(cr, 17.0))
			_stand(far, cr)
			w.pitch = -0.02
			w.set_binoc(true)
			_steps(3.0)
		"pc_walk":
			_stand(cr + cr.normalized() * 11.0, cr)
			w.yaw += 0.2
			w.pitch = -0.08
			_steps(0.3)
		"pc_hide":
			var h: Vector2 = w.world.hide_spots()[0]
			_stand(h, Vector2.ZERO)
			w.pitch = -0.03
			_steps(0.5)
	await _frames(8)
	print("입력 ", Game.input_kind, " 방식 ", Game.settings.walk_mode())
	await _save()


func _sp_pos(id: String) -> Vector2:
	for a in get_nodes_in_group_safe("actors"):
		if String(a.get("sp")) == id:
			return Vector2(a.global_position.x, a.global_position.z)
	return Vector2.ZERO


func get_nodes_in_group_safe(g: String) -> Array:
	return get_tree().get_nodes_in_group(g)


## c 에서 r 떨어지고, c 까지 막는 나무나 집이 없는 자리
func _far_spot(c: Vector2, r: float) -> Vector2:
	for i in 48:
		var a := TAU * (i + 14) / 48.0
		var p := c + Vector2(cos(a), sin(a)) * r
		if not w.body.ok_spot(p.x, p.y):
			continue
		var blocked := false
		for k in range(1, 20):
			var q := p.lerp(c, k / 20.0)
			for s: Vector3 in w.world.solids_near(q.x, q.y):
				if Vector2(s.x, s.y).distance_to(q) < s.z + 1.2:
					blocked = true
		if not blocked:
			return p
	return c + Vector2(r, 0)


## 나무와 집에서 3.5m 넘게 떨어진, p 에 가까운 설 자리
func _roomy(p: Vector2) -> Vector2:
	for r in range(0, 30):
		for i in 24:
			var a := TAU * i / 24.0
			var q := p + Vector2(cos(a), sin(a)) * r * 0.5
			if not w.body.ok_spot(q.x, q.y):
				continue
			var close := false
			for s: Vector3 in w.world.solids_near(q.x, q.y):
				if Vector2(s.x, s.y).distance_to(q) < 3.5 + s.z:
					close = true
					break
			if not close:
				return q
	return w.body.nearest_ok(p)


func _stand(p: Vector2, look: Vector2) -> void:
	w.pos = _roomy(p)
	var d := (look - w.pos).normalized()
	w.yaw = atan2(-d.x, -d.y)
	w.eye_y = w.body.ground(w.pos.x, w.pos.y) + w.cfg.eye


func _steps(sec: float) -> void:
	w.set_process(false)
	for i in int(sec * 30):
		w.step(1.0 / 30.0)
	w.set_process(true)


func _finger(i: int, p: Vector2, down: bool) -> void:
	var e := InputEventScreenTouch.new()
	e.index = i
	e.position = p
	e.pressed = down
	w.touch.feed(e)


func _drag(i: int, p: Vector2) -> void:
	var e := InputEventScreenDrag.new()
	e.index = i
	e.position = p
	w.touch.feed(e)


func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


func _save() -> void:
	await RenderingServer.frame_post_draw
	var img := get_tree().root.get_texture().get_image()
	img.save_png(out)
	print("찍음 %s %dx%d" % [out, img.get_width(), img.get_height()])
	main.free()
	get_tree().quit(0)
