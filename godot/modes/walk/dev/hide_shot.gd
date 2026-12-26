extends RefCounted
## 숨는 자리(WalkHide)의 그림과 영상의 장면 차림(GD-46, 12월 26일). tools/shots/sets.json 의 hideview 묶음이 "setup"으로 부름. 화면 틀은 ui_shots.gd(G7) 그대로.
## args: ui_shots 의 것(layout, input, notch, zones) + tide + spot(숨는 자리의 이름), here(와 있는 이웃들. 비우면 아무도 없음), stage,
##       step: out(들어가기 전, 뒤에서 back m), in(안에서 t 초 서 있은 뒤), film(걸어 들어가 보고 나오는 영상의 프레임을 --out/film/ 에)
##       turn(창 쪽에서 돌아선 각, 도), side(out 에서 뒤쪽에서 옆으로 돌아간 각, 도), look(위아래로 둘러본 각), first(1인칭으로)

const DT := 1.0 / 30.0
const COAST_SETUP := "res://world/zones/coast/dev/coast_shot_setup.gd"

var main: Node
var w: WalkMode
var root: ActorsRoot
var _dir := ""
var _n := 0


func shot_setup(m: Node, scene: Dictionary) -> void:
	main = m
	var a: Dictionary = scene.get("args", {})
	var tree := main.get_tree()
	var game: Node = tree.root.get_node("Game")
	var sc: Dictionary = scene.duplicate(true)
	sc.args.erase("here")
	await (load("res://ui/dev/ui_shots.gd") as GDScript).new().call("shot_setup", main, sc)
	if a.has("tide"):
		sc.args = {"tide": a.tide, "ui": true}
		await (load(COAST_SETUP) as GDScript).new().call("shot_setup", main, sc)
	var zid := str(scene.get("zone", "field"))
	var Z: Dictionary = game.state.z[zid]
	game.state.clock = game.sim.phase_start("day") + 60.0
	game.sim.reset_phase()
	game.sim.paused = true
	Z.here.clear()
	Z.intruder = null
	Z.traces = []
	for sp in a.get("here", []):
		game.sim.ensure_here(zid, sp)
		game.state.met[sp] = true
		game.state.seen[sp] = true
		game.state.rec[sp] = maxi(int(a.get("rec", 0)), int(game.state.rec.get(sp, 0)))
		game.state.comfort[sp] = float(game.cfg.comfort.stay)
	game.state.tut.done = true
	game.state.flags["walkGuide"] = true
	var ui: GameUi = main.get_node("UI")
	ui.tutorial.say("")
	tree.root.get_node("Bus").actors.emit()
	ui.relayout()
	for i in 6:
		await tree.process_frame
	if ui.toasts != null:
		for c in ui.toasts.get_children():
			c.queue_free()
	w = main.get_node("Modes/Walk")
	root = main.get_node("Actors")
	w.switch.finish()
	w.set_process(false)
	root.set_process(false)
	root.throttle = false
	w.set_first_person(bool(a.get("first", false)))
	w.body.walls.rebuild()
	w.body.leaves.rebuild()
	w.nav.build_all()
	for k in WalkMode.HIDE_TIPS.keys() + ["path", "sit"]:
		w._told[k] = true
	var h := Vector2.ZERO
	for s: Array in WalkHide.spots(w.world):
		if s[0] == str(a.spot):
			h = s[1]
			break
	var win := atan2(h.x, h.y)
	var back := Vector2(sin(win), cos(win))
	var step := str(a.get("step", "in"))
	w.yaw = win + deg_to_rad(float(a.get("turn", 0.0)))
	w.pitch = float(a.get("look", -0.04))
	w.pos = h + (back * float(a.get("back", 5.0))).rotated(deg_to_rad(float(a.get("side", 0.0)))) if step != "in" else h
	if step == "out":
		w.pos = w.body.nearest_ok(w.pos)
		w.yaw = atan2(w.pos.x - h.x, w.pos.y - h.y)
	w.eye_y = w.stand_y() + w.cfg.eye
	w.third_rig.reset()
	w.hide_view._hint_day = -1 if step == "out" else 1 << 30
	match step:
		"out":
			_run(float(a.get("t", 4.0)))
		"in":
			_run(float(a.get("t", 4.0)))
		"film":
			for arg in OS.get_cmdline_user_args():
				if arg.begins_with("--out="):
					_dir = arg.trim_prefix("--out=").path_join("film")
			DirAccess.make_dir_recursive_absolute(_dir)
			_run(1.0)
			await _film(1.0)
			w.touch.stick_on = true
			w.touch.stick = Vector2(0, -0.9)
			for i in 150:
				if w.pos.distance_to(h) < 0.25 or (w.pos - h).dot(back) < 0.05:
					break
				await _film(DT)
			w.touch.stick_on = false
			w.touch.stick = Vector2.ZERO
			await _film(5.0)
			w.touch.stick_on = true
			w.touch.stick = Vector2(0, 0.9)
			await _film(1.6)
			w.touch.stick_on = false
			w.touch.stick = Vector2.ZERO
			await _film(0.6)
	w.hud.names_k = 1.0 if w.hide != "" else 0.0
	var g := w.hide_view.guest
	print("HIDE %s: 자리 %s 정도 %.2f, 시야 %.0f, 보이는 이웃 %s, 바라보는 %s %s %.2f, 한 줄 '%s', 다가오는 %s" % [str(a), w.hide, w.hide_view.k, w.cam.fov,
		w.hide_view.marks.map(func(q): return "%s %.0fm" % [q.sp, q.d]), w.look_sp, w.look_mode, w.obs, w.hide_view.empty_line, g.sp if g != null else "없음"])


func _run(sec: float) -> void:
	for i in int(round(sec / DT)):
		_tick()


func _tick() -> void:
	w.step(DT)
	root.update(DT, w.observer())


func _film(sec: float) -> void:
	for i in maxi(1, int(round(sec / DT))):
		_tick()
		var game: Node = main.get_tree().root.get_node("Game")
		if game.input_kind != "touch":  # 찍는 동안 마우스가 움직이면 PC 로 바뀜
			game._set_input_kind("touch")
		await main.get_tree().process_frame
		RenderingServer.force_draw(false)
		main.get_tree().root.get_texture().get_image().save_png(_dir.path_join("%04d.png" % _n))
		_n += 1
