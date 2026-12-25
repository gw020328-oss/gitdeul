extends RefCounted
## 걷는 화면에서 진짜 화면 틀과 이웃이 함께 보이는 그림의 장면 차림(G6). tools/shots/sets.json 의 actors 묶음이 "setup"으로 부름.
## 서 있는 사람의 눈높이에서 이웃 한 마리를 바라보는 자리에 섬. 걷는 화면(WalkMode)이 내놓은 것(pos, yaw, set_binoc, step)만 씀.
## args: sp(crane, swan, wfgoose, kestrel), dist(이웃까지 m), ang(이웃 둘레에서 사람을 찾기 시작하는 방향, 도. 가리는 것이 있으면 바꿈), layout(pc, phone), input(pc, touch), notch(폰의 안전 영역 흉내), binoc(쌍안경),
##       pitch(위아래로 보는 각, 라디안. 3인칭에서 이웃이 이름 카드에 가리면 올림), turn(이웃에서 옆으로 돌려 보는 각, 도), cell(들녘 밖에서 이웃이 설 칸을 정함. 없으면 규칙이 고름), tiles(들녘에서 못 말고 더 바꿔 둘 칸, 자리 -> 칸 종류)
## 시작 땅에는 못이 없어 큰고니가 설 물을 칸 몇 개에 둠. 이웃은 규칙이 정한 것처럼 칸에 직접 세움(오는 판단은 규칙의 일).
## 사람의 설정 파일은 건드리지 않음(UiLayout.override_*)

const PHONE_INSETS := Rect2(162, 0, 162, 58)
const POND := ["-2,2", "-1,2", "-1,1", "-2,3"]
const CELLS := {"crane": "0,0", "swan": "-2,2", "wfgoose": "0,-1", "kestrel": "0,1", "mallard": "-1,2"}
const STAGE := {"crane": 2, "swan": 2, "wfgoose": 2, "kestrel": 2, "mallard": 2}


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
	var ui: GameUi = main.get_node("UI")
	ui.tutorial.say("")
	# 못과 이웃. 들녘은 못을 칸 몇 개에 두고 이웃을 칸에 직접 세우고, 다른 구역(args.zone)은 규칙(pick_cell)이 앉힌 칸에 세움
	var zid := str(a.get("zone", "field"))
	var Z: Dictionary
	if zid == "field":
		Z = game.state.z.field
		for k in POND:
			Z.tiles[k] = "water"
		var keys := POND.duplicate()
		var tiles: Dictionary = a.get("tiles", {})
		for k: String in tiles:
			Z.tiles[k] = str(tiles[k])
			keys.append(k)
		bus.land.emit("field", PackedStringArray(keys), true)
		game.state.clock = game.sim.phase_start("day") + 5.0
		game.sim.reset_phase()
		Z.here.clear()
		for id in CELLS:
			Z.here[id] = {"cell": CELLS[id]}
			game.state.met[id] = true
			game.state.comfort[id] = [0, 0, float(game.cfg.comfort.stay), float(game.cfg.comfort.settle)][int(STAGE[id])]
	else:
		game.state.z[zid].open = true
		game.sim.set_zone(zid)
		Z = game.state.z[zid]
		var spid := str(a.get("sp", "mandarin"))
		var parts: Array = game.content.sp[spid].dayPart
		game.state.clock = game.sim.phase_start(String(parts[0])) + 5.0
		game.sim.reset_phase()
		Z.here.clear()
		var cell: Variant = game.sim.pick_cell(game.content.zone(zid), Z, game.content.sp[spid], Rng.new(int(a.get("seed", 7))), {})
		Z.here[spid] = {"cell": str(a.get("cell", cell))}
		game.state.met[spid] = true
		game.state.comfort[spid] = float(game.cfg.comfort.stay)
	bus.actors.emit()
	ui.relayout()
	for i in 6:
		await tree.process_frame
	# 사람을 세움: 이웃에서 dist 떨어진 서 있을 수 있는 자리에서 이웃을 바라봄
	var w: WalkMode = main.get_node("Modes/Walk")
	w.switch.finish()
	var root: ActorsRoot = main.get_node("Actors")
	var sp := str(a.get("sp", "crane"))
	var target: Actor = root.of_species(sp)[0]
	var dist := float(a.get("dist", 5.0))
	var best := Vector2.INF
	for i in 48:
		var ang := deg_to_rad(float(a.get("ang", 45.0))) + TAU * i / 48.0
		var p := target.p + Vector2(cos(ang), sin(ang)) * dist
		if w.body.ok_spot(p.x, p.y) and w.world.hide_at(p.x, p.y) == "" and not w.world.on_path(p.x, p.y) and _clear_of_solids(w, p):
			best = p
			break
	if best == Vector2.INF:
		push_warning("서 있을 자리를 못 찾음: " + sp)
		return
	w.pos = best
	var d := (target.p - best).normalized()
	w.yaw = atan2(-d.x, -d.y) + deg_to_rad(float(a.get("turn", 0.0)))
	w.pitch = float(a.get("pitch", -0.05))
	w.eye_y = w.body.ground(best.x, best.y) + w.cfg.eye
	w.step(0.0)
	if bool(a.get("binoc", false)):
		w.set_binoc(true)


## 나무 가지에 카메라가 파묻히지 않게: 막힌 것(나무 줄기, 바위, 집)에서 몸 반지름 + 1.8m 넘게 떨어진 자리
func _clear_of_solids(w: WalkMode, p: Vector2) -> bool:
	for s: Vector3 in w.world.solids_near(p.x, p.y):
		if Vector2(s.x, s.y).distance_to(p) < s.z + 1.8:
			return false
	return true
