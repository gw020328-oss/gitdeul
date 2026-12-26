extends RefCounted
## 흔적 조사(GD-46, 1.1)의 그림 찍기 차림. tools/shots/sets.json 의 survey 묶음이 "setup"으로 부름.
## 사람이 처음 서는 자리에서 앞쪽으로 dist m 떨어진 땅에 흔적(또는 폐비닐)을 놓고 그쪽을 바라봄. 규칙의 흔적은 비우고 찍을 것만 놓음.
## args
##   zone(field, stream, forest, coast), what(흔적 종류 또는 trash), sp(흔적의 이웃), type(passed, hidden), dist(m), ang(앞에서 돌린 도)
##   step: far(멀리서 고리. 흔적 둘을 dist 와 dist x 1.7 에), near(가까이 모형과 돋보기), survey(살피는 중), card(기록 카드),
##         dots(수첩의 점이 참), hide(탐조대 안, 조사함 단추), submit(내는 순간), settle(결산의 줄)
##   notes(수첩에 미리 넣을 기록 수), layout(pc, phone), input(pc, touch), notch
## 사람의 설정 파일은 건드리지 않음(UiLayout.override_*)

const PHONE_INSETS := Rect2(162, 0, 162, 58)
const SP := {"field": "crane", "stream": "otter", "forest": "badger", "coast": "spoonbill"}


func shot_setup(main: Node, scene: Dictionary) -> void:
	var a: Dictionary = scene.get("args", {})
	var tree := main.get_tree()
	var game: Node = tree.root.get_node("Game")
	var bus: Node = tree.root.get_node("Bus")
	UiLayout.override_kind = str(a.get("layout", "pc"))
	UiLayout.use_override_insets = bool(a.get("notch", false))
	UiLayout.override_insets = PHONE_INSETS if UiLayout.use_override_insets else Rect2()
	if not Num.truthy(game.state.get("started")):
		game.new_game("지킴이", "보호구역")
	game._set_input_kind(str(a.get("input", "pc")))
	game.sim.paused = true
	game.sim.speed = 0
	game.state.tut.done = true
	game.state.erase("survey")
	# steps: 가진 발자국(길잡이에 쓰는 것). 없으면 새 판의 값
	game.state.erase("guide")
	if "steps" in a:
		game.state.guide = {"n": int(a.steps)}
	var flags = game.state.get("flags")
	if flags is Dictionary:
		flags.walkGuide = true
	# 처음 한 번 하는 말(튜토리얼의 한 줄, 걷는 화면의 안내)은 찍지 않음
	if game.state.get("seen") is Dictionary:
		for k in ["coast_intro", "news", "trash", "trace", "guest", "intruder", "intruder_spartina", "care", "watergate", "stay", "settled"]:
			game.state.seen[k] = 1
		# tip: 흔적에 처음 가까이 간 때의 튜토리얼 한 줄(ui/tutorial/tutorial.gd 의 TIPS "trace")을 찍음
		if bool(a.get("tip", false)):
			game.state.seen.erase("trace")
	var ui: GameUi = main.get_node("UI")
	ui.tutorial.say("")
	var zid := str(scene.get("zone", a.get("zone", "field")))
	if zid != "field":
		game.state.z[zid].open = true
		if game.state.zone != zid:
			game.sim.set_zone(zid)
	var Z: Dictionary = game.state.z[zid]
	Z.traces = []
	Z.trash = []
	ui.relayout()
	for i in 6:
		await tree.process_frame
	var w: WalkMode = main.get_node("Modes/Walk")
	w.switch.finish()
	for k in ["path", "hide", "pavilion", "water_cam", "mud_cam", "tree_hide", "sit"]:
		w._told[k] = true
	if ui.toasts != null:
		for c in ui.toasts.get_children():
			c.queue_free()
	var step := str(a.get("step", "near"))
	var sp := str(a.get("sp", SP.get(zid, "crane")))
	var what := str(a.get("what", "footprint"))
	var typ := str(a.get("type", "passed"))
	var dist := float(a.get("dist", 2.2))
	if step in ["hide", "submit"]:
		_stand_in_hide(w)
		for j in int(a.get("notes", 3)):
			Survey.add(game.state, {"sp": sp, "what": what, "type": typ}, zid)
		w.step(0.0)
		if step == "submit":
			for i in 3:
				await tree.process_frame
			w.survey.submit()
		return
	# 서는 자리와 흔적 자리
	w.to_spawn()
	var base: Vector2 = w.pos
	var yaw := float(w.yaw) + deg_to_rad(float(a.get("ang", 0.0)))
	var spot := _free_spot(w, base, yaw, dist)
	if spot.is_empty():
		push_warning("흔적을 놓을 자리를 못 찾음")
		return
	var stand: Vector2 = spot[0]
	var at: Vector2 = spot[1]
	if what == "trash":
		Z.trash.append({"cell": w.world.cell_key_at(at.x, at.y), "x": at.x / Terrain.U, "z": at.y / Terrain.U, "got": false})
	else:
		Z.traces.append(_trace(w, sp, typ, what, at))
		if step == "far":
			var d := (at - stand).normalized()
			var side := Vector2(-d.y, d.x)
			var at2 := stand + d * dist * 1.6 - side * dist * 0.45
			if float(w.world.water_at(at2.x, at2.y).get("depth", 0.0)) <= 0.0:
				Z.traces.append(_trace(w, sp, typ, str(a.get("what2", "feather")), at2))
	for j in int(a.get("notes", 0)):
		Survey.add(game.state, {"sp": sp, "what": what, "type": typ}, zid)
	bus.objects.emit()
	w.pos = stand
	# 3인칭 카메라는 사람 뒤라 흔적이 사람에 가리지 않게 옆(side 도, 기본 30)으로 비켜 봄
	var dd := (at - stand).normalized().rotated(deg_to_rad(float(a.get("side", 30.0))))
	w.yaw = atan2(-dd.x, -dd.y)
	w.pitch = -0.12
	w.eye_y = w.body.ground(stand.x, stand.y) + w.cfg.eye
	w.third_rig.reset()
	w.step(0.0)
	for i in 3:
		await tree.process_frame
	match step:
		"survey":
			w.survey.start(0)
		"card":
			w.survey.start(0)
			w.survey.k = 0.995
		"settle":
			w.survey.start(0)
			w.survey.k = 0.995
			w.step(1.0 / 30.0)
			# 탐조대에 들러 냄
			_stand_in_hide(w)
			w.step(0.0)
			w.survey.submit()
			# 기록 카드는 창이 열리면 바로 날아감(0.5초). 그림은 날아간 뒤를 보이므로 치움
			for c in ui.root.get_children():
				if c is UiTraceCard:
					c.queue_free()
			ui.open_settlement(true)
			ui.settlement._more = true
			ui.settlement._build()


func _trace(w: WalkMode, sp: String, typ: String, what: String, at: Vector2) -> Dictionary:
	return {"sp": sp, "type": typ, "what": what, "cell": w.world.cell_key_at(at.x, at.y), "x": at.x / Terrain.U, "z": at.y / Terrain.U, "found": false}


## 사람이 설 자리와 흔적 자리: 처음 자리에 가까운 판의 칸(물, 집 아님)에 흔적을 두고, 처음 자리 쪽으로 dist 물러나 섬. [사람, 흔적] 또는 []
func _free_spot(w: WalkMode, base: Vector2, yaw: float, dist: float) -> Array:
	var tiles: Dictionary = Game.state.z[w.zone_id].tiles
	var cand := []
	for k in tiles:
		if str(tiles[k]) in ["water", "house", "pavilion", "greenhouse"]:
			continue
		var c := WorldHex.center_k(k) * Terrain.U
		for off in [Vector2.ZERO, Vector2(0.6, 0.3), Vector2(-0.5, 0.4), Vector2(0.2, -0.6)]:
			cand.append(c + off)
	cand.sort_custom(func(a, b): return a.distance_to(base) < b.distance_to(base))
	var f := Vector2(-sin(yaw), -cos(yaw))
	for at: Vector2 in cand:
		var dir: Vector2 = (at - base).normalized() if at.distance_to(base) > 0.5 else f
		for turn in [0.0, 0.5, -0.5, 1.0, -1.0, PI]:
			var stand: Vector2 = at - dir.rotated(turn) * dist
			if not tiles.has(WorldHex.at_k(at.x / Terrain.U, at.y / Terrain.U)):
				continue
			if w.body.ok_spot(stand.x, stand.y) and w.body.ok_spot(at.x, at.y) and _clear(w, stand) and _clear(w, at) \
					and w.world.hide_at(at.x, at.y) == "" and float(w.world.water_at(at.x, at.y).get("depth", 0.0)) <= 0.0:
				return [stand, at]
	return []


func _clear(w: WalkMode, p: Vector2) -> bool:
	for s: Vector3 in w.world.solids_near(p.x, p.y):
		if Vector2(s.x, s.y).distance_to(p) < s.z + 0.6:
			return false
	return true


## 첫 탐조대 안에 판 가운데를 보며 섬(숨는 자리가 구역만의 자리면 그 자리)
func _stand_in_hide(w: WalkMode) -> void:
	var hs: Array[Vector2] = w.world.hide_spots()
	if hs.is_empty():
		return
	var h: Vector2 = hs[0]
	var p := h + (-h.normalized()) * 0.15
	w.pos = p
	var d := (-h).normalized()
	w.yaw = atan2(-d.x, -d.y)
	w.pitch = -0.08
	w.eye_y = w.body.ground(p.x, p.y) + w.cfg.eye
	w.third_rig.reset()
