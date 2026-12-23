extends RefCounted
## 구역 하나의 화면(HUD, AI 판단 표 등)과 걷는 화면의 이웃 한 마리를 한 장면에 차림(G8, 12월 7일). tools/shots/sets.json 의 r1207 묶음이 "setup"으로 부름.
## 차례: (1) 화면 틀(G7 ui_shots.gd)이 구역을 열고 그 구역에 가서 화면 틀을 맞춤 (2) 바닷가면 물때를 붙박음(바닷가 세션의 coast_shot_setup.gd, 화면 틀은 둠)
##       (3) sp가 있으면 그 이웃을 cell에 세우고, 걷는 사람을 dist 떨어진 자리에 세워 그 이웃을 바라보게 함(actors/dev/walk_shots.gd와 같은 길)
## args: ui_shots의 것(layout, input, notch, zones, here, open) 그대로 + tide(low, high, mid) + sp(이웃 id), cell(이웃이 설 칸 열쇠. "auto"면 판의 도착 규칙이 고르고, pool처럼 칸 종류 이름이면 그 종류의 첫 칸), stage(0 들름, 1 머묾, 2 깃듦), dist(m), ang(도), binoc, view(3인칭 near, mid, high), phase(참이면 이웃이 나오는 때로), off(시선을 옆으로 트는 각), up(이웃의 발에서 이만큼 m 위를 봄), tight(나무에 붙어 서도 됨), cling(줄기에 매달리는 이웃을 이 번째 자리에. 그러면 ang 은 그 등 쪽에서 잰 각)
## 사람의 설정 파일과 저장은 건드리지 않음(도구 실행은 저장을 쓰지 않고 UiLayout.override_*를 씀).

const COAST_SETUP := "res://world/zones/coast/dev/coast_shot_setup.gd"


func shot_setup(main: Node, scene: Dictionary) -> void:
	var a: Dictionary = scene.get("args", {})
	var ui_scr := load("res://ui/dev/ui_shots.gd") as GDScript
	await ui_scr.new().call("shot_setup", main, scene)
	if a.has("tide"):
		var s2: Dictionary = scene.duplicate(true)
		s2["args"] = {"tide": a["tide"], "ui": true}
		await (load(COAST_SETUP) as GDScript).new().call("shot_setup", main, s2)
	if str(a.get("sp", "")) != "":
		await _neighbor(main, scene)
	await _same_news(main, str(scene.get("zone", "field")))


## 위 띠의 알림과 오늘의 소식 카드가 같은 상태에서 나오게 함(12월 7일 어긋남의 원인).
## 판에서는 둘 다 state.today.came[구역]에서 나옴(UI._on_morning이 알림을, news_box가 카드를 만듦).
## ui_shots.gd(G7)는 보기 좋게 "새로 왔어요" 알림을 따로 띄워서(Bus.toast) 카드("아무도 오지 않았어요")와 어긋났음.
## 여기서는 그 알림을 치우고, 구역에 선 이웃을 came에 적은 뒤 판의 아침 알림을 그대로 부름.
func _same_news(main: Node, zid: String) -> void:
	var tree := main.get_tree()
	var game: Node = tree.root.get_node("Game")
	var ui: GameUi = main.get_node("UI")
	if ui.toasts != null:
		for c in ui.toasts.get_children():
			c.queue_free()
	var came: Array = []
	for id in game.state.z[zid].here.keys():
		came.append(str(id))
	came.sort()
	game.state.today.came[zid] = came
	ui._last_came.erase(zid)
	ui._on_morning()
	for i in 4:
		await tree.process_frame


func _neighbor(main: Node, scene: Dictionary) -> void:
	var a: Dictionary = scene.get("args", {})
	var tree := main.get_tree()
	var game: Node = tree.root.get_node("Game")
	var bus: Node = tree.root.get_node("Bus")
	var zid := str(scene.get("zone", "field"))
	var sp := str(a["sp"])
	var Z: Dictionary = game.state.z[zid]
	Z.here.clear()
	var cell := str(a["cell"])
	if cell == "auto":
		# 판의 도착 규칙(Sim.pick_cell)이 고르는 칸. 이웃마다 서는 땅이 다름(원앙은 물가 숲 칸. 12월 7일 냇가 그림에서 땅 밑에 묻혔던 일을 막음)
		var picked: Variant = game.sim.pick_cell(game.content.zone(zid), Z, game.content.sp[sp], Rng.new(float(game.state.day) * 31 + float(game.state.year)), {})
		cell = str(picked) if picked != null else "0,0"
	elif not cell.contains(","):
		# 칸 종류 이름(예: pool)이면 그 종류의 첫 칸(열쇠 순). 물에 뜨는 이웃은 물이 있는 칸에 세워야 땅 밑에 묻히지 않음
		var keys: Array = Z.tiles.keys()
		keys.sort()
		var found := ""
		for k in keys:
			if str(Z.tiles[k]) == cell:
				found = str(k)
				break
		if found == "":
			push_warning("그 종류의 칸이 없음: " + cell)
		cell = found if found != "" else "0,0"
	Z.here[sp] = {"cell": cell}
	if bool(a.get("phase", false)):  # 이웃이 나오는 때로 맞춤(밤에만 나오는 하늘다람쥐 등은 아침이면 서지 않음)
		game.state.clock = game.sim.phase_start(str(game.content.sp[sp].dayPart[0])) + 5.0
		game.sim.reset_phase()
		game.state.rec[sp] = maxi(1, int(game.state.rec.get(sp, 0)))  # 흔적부터 만나는 종(수달, 산양 등)은 적은 뒤에야 모습이 보임
		game.state.seen[sp] = true
	game.state.met[sp] = true
	game.state.comfort[sp] = [0, 0, float(game.cfg.comfort.stay), float(game.cfg.comfort.settle)][int(a.get("stage", 2))]
	game.state.tut.done = true
	var ui: GameUi = main.get_node("UI")
	ui.tutorial.say("")
	bus.actors.emit()
	ui.relayout()
	for i in 6:
		await tree.process_frame
	var w: WalkMode = main.get_node("Modes/Walk")
	w.switch.finish()
	var root: ActorsRoot = main.get_node("Actors")
	var list: Array = root.of_species(sp)
	if list.is_empty():
		push_warning("이웃이 서지 않음: " + sp)
		return
	var target: Actor = list[0]
	var from := 0.0
	if a.has("cling") and not target.clings.is_empty():
		target.hold(int(a["cling"]) % target.clings.size())
		target.place()
		var out: Vector3 = target.clings[target.cling].basis.y
		from = atan2(out.z, out.x)
	var dist := float(a.get("dist", 5.0))
	var best := Vector2.INF
	for i in 48:
		var ang := from + deg_to_rad(float(a.get("ang", 45.0))) + TAU * i / 48.0
		var p := target.p + Vector2(cos(ang), sin(ang)) * dist
		if w.body.ok_spot(p.x, p.y) and w.world.hide_at(p.x, p.y) == "" and (bool(a.get("tight", false)) or _clear_of_solids(w, p) and _sees(w, p, target.p)):
			best = p
			break
	if best == Vector2.INF:
		push_warning("서 있을 자리를 못 찾음: " + sp)
		return
	w.pos = best
	var d := (target.p - best).normalized()
	w.yaw = atan2(-d.x, -d.y)
	w.pitch = -0.05
	w.eye_y = w.body.ground(best.x, best.y) + w.cfg.eye
	if a.has("off"):  # 이웃의 높이를 보고 옆으로 off 도 틂(3인칭에서 사람 몸에 가리지 않게)
		w.yaw += deg_to_rad(float(a["off"]))
		w.pitch = atan2(target.global_position.y + float(a.get("up", 0.25)) - w.eye_y, dist)
	w.step(0.0)
	if str(a.get("view", "")) != "":
		w.set_third(str(a["view"]))
	if bool(a.get("binoc", false)):
		w.set_binoc(true)


func _clear_of_solids(w: WalkMode, p: Vector2) -> bool:
	for s: Vector3 in w.world.solids_near(p.x, p.y):
		if Vector2(s.x, s.y).distance_to(p) < s.z + 1.8:
			return false
	return true


## 사람 자리에서 이웃까지 줄기나 바위가 가로막지 않는가(12월 7일: 냇가 원앙이 버드나무 줄기 뒤에 숨어 그림에 안 보였음).
## 두 자리 사이를 0.4m마다 찍어 막힌 것(solids_near)의 반지름 + 0.6m 안에 드는지 봄
func _sees(w: WalkMode, from: Vector2, to: Vector2) -> bool:
	var n := int(from.distance_to(to) / 0.4)
	for i in range(1, n):
		var q := from.lerp(to, float(i) / float(n))
		for s: Vector3 in w.world.solids_near(q.x, q.y):
			if s.z > 0.0 and Vector2(s.x, s.y).distance_to(q) < s.z + 0.6 and Vector2(s.x, s.y).distance_to(to) > s.z + 0.3:
				return false
	return true
