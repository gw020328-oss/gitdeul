extends RefCounted
## 사진기와 사진첩의 그림 찍기 차림(G10). tools/shots/sets.json 의 photo 묶음이 "setup"으로 부름.
## args: step("cam" 사진기를 든 틀, "wall" 집의 벽 창, "card" 찍은 바로 뒤 결과 카드, "far" 멀리서 찍은 카드, "album" 사진첩, "album_big" 큰 사진, "album_empty" 빈 사진첩),
##       layout("pc", "phone")
## 사진은 진짜로 찍음: 이웃을 앞에 세우고 PhotoRig.shoot 으로(별 매기기와 오려 내기를 그대로 지남). 사람의 설정과 저장은 건드리지 않음

const PHONE_INSETS := Rect2(162, 0, 162, 58)
const DT := 1.0 / 30.0
const U := 2.7


func shot_setup(main: Node, scene: Dictionary) -> void:
	var a: Dictionary = scene.get("args", {})
	var tree := main.get_tree()
	var game: Node = tree.root.get_node("Game")
	var layout := str(a.get("layout", "phone"))
	UiLayout.override_kind = layout
	UiLayout.use_override_insets = layout == "phone"
	UiLayout.override_insets = PHONE_INSETS if layout == "phone" else Rect2()
	if not Num.truthy(game.state.get("started")):
		game.new_game("지킴이", "보호구역")
	game.state.tut.done = true
	game.sim.paused = true
	game.sim.speed = 0
	game._set_input_kind("touch" if layout == "phone" else "pc")
	PhotoAlbum.use_scratch_dir("shot_photos")
	PhotoAlbum.forget()
	if not main.tree_exiting.is_connected(PhotoAlbum.reset_dir):
		main.tree_exiting.connect(PhotoAlbum.reset_dir)   # 장면이 끝나면 그림을 치움
	var ui: GameUi = main.get_node("UI")
	ui.tutorial.say("")
	ui.relayout()
	var w: WalkMode = main.get_node("Modes/Walk")
	var actors: ActorsRoot = main.get_node("Actors")
	# main.tscn 의 사진기 장치(Photo)를 씀. 없으면 새로 만듦(사진기가 둘이 되지 않게)
	var rig := main.get_node_or_null("Photo") as PhotoRig
	if rig == null:
		rig = PhotoRig.new()
		main.add_child(rig)
	rig.sync_draw = true
	await tree.process_frame
	var step := str(a.get("step", "cam"))
	game.state.erase("photo")   # 한 번에 모아 찍어도 앞 장면의 사진이 남지 않게
	PhotoAlbum.p().lens = ["base", "tele"]
	PhotoLens.use("tele")
	game.state.money = 300.0
	if step == "album_empty":
		PhotoAlbum.p().lens = ["base"]
		PhotoLens.use("base")
		await _open_album(main, ui, tree)
		return
	w.pos = w.pos
	var made: Array[Actor] = []
	match step:
		"cam", "card":
			made.append(_neighbor(game, actors, w, "crane", 3, "dance", 3.2 * U, 0.0))
			made.append(_neighbor(game, actors, w, "crane", 3, "feed", 3.2 * U, 1.3, 1))
		"far":
			PhotoLens.use("base")
			made.append(_neighbor(game, actors, w, "crane", 3, "feed", 3.2 * U, 0.0))
		_:
			pass
	actors.set_process(false)
	if step == "cam" or step == "card" or step == "far":
		await _raise(w, rig, made[0], 3.2 * U, tree)
		if step != "cam":
			await rig.shoot()
			for i in 22:
				await tree.process_frame
		return
	# 사진첩: 사진을 몇 장 진짜로 찍어 둠
	await _album_photos(game, actors, w, rig, tree)
	w.set_cam(false)
	rig.set_process(false)
	rig.root.visible = false
	if step == "wall":
		# 집 안의 사진 벽(G13)이 진짜 사진을 읽는 모습: 한 장 걸고 벽 창을 엶
		RoomPhotos.set_source(null)
		var room := main.get_node("Room") as RoomRoot
		room.fade_sec = 0.0
		room.enter_now()
		var cands := PhotoAlbum.today()
		room.hang(cands[0])
		await tree.process_frame
		room.open_wall()
		for i in 8:
			await tree.process_frame
		return
	await _open_album(main, ui, tree)
	if step == "album_big":
		var al: UiAlbum = main.find_child("Album", true, false)
		al.big = {"sp": "crane", "slot": 3}
		al.rebuild()
		await tree.process_frame


func _album_photos(game: Node, actors: ActorsRoot, w: WalkMode, rig: PhotoRig, tree: SceneTree) -> void:
	# 깃든 두루미를 망원으로(별 셋), 같은 자리에서 기본 렌즈로(별 하나, 더 낮아 남지 않음), 황새 들름
	var c0 := _neighbor(game, actors, w, "crane", 3, "dance", 3.2 * U, 0.0)
	var c1 := _neighbor(game, actors, w, "crane", 3, "feed", 3.2 * U, 1.3, 1)
	actors.set_process(false)
	PhotoLens.use("tele")
	await _raise(w, rig, c0, 3.2 * U, tree)
	await rig.shoot()
	c0.state = "feed"
	rig._cool = 0.0
	PhotoLens.use("base")
	for i in 12:
		await tree.process_frame
	await rig.shoot()
	PhotoLens.use("tele")
	_free(c0, actors)
	_free(c1, actors)
	var s := _neighbor(game, actors, w, "stork", 1, "feed", 2.6 * U, 0.0)
	actors.set_process(false)
	rig._cool = 0.0
	await _raise(w, rig, s, 2.6 * U, tree)
	await rig.shoot()
	_free(s, actors)


func _free(a: Actor, actors: ActorsRoot) -> void:
	actors.list.erase(a)
	if is_instance_valid(a):
		a.get_parent().remove_child(a)
		a.queue_free()


func _open_album(main: Node, ui: GameUi, tree: SceneTree) -> void:
	var al := UiAlbum.new()
	al.name = "Album"
	ui.root.add_child(al)
	al.setup(ui, ui.m, UiLayout.margins(ui.get_viewport()))
	al.open()
	for i in 6:
		await tree.process_frame


## 걷는 이는 정한 자리에 서서 이웃을 마주 봄. 이웃은 걷는 이의 앞(바라보는 쪽) dist 미터에 서고 틀 가운데에 옴
func _neighbor(game: Node, actors: ActorsRoot, w: WalkMode, sp: String, stage: int, state: String, dist: float, side: float, i: int = 0) -> Actor:
	game.state.comfort[sp] = float(Cfg.d().comfort.settle) if stage >= 3 else float(Cfg.d().comfort.stay) if stage == 2 else 0.0
	game.state.met[sp] = true
	var kind := String(Game.content.sp[sp].kind)
	var mv := String(ActorCfg.MOVE.get(sp, ActorCfg.KIND_MOVE.get(kind, "ground")))
	var f := Vector2(-sin(w.yaw), -cos(w.yaw))
	var r := Vector2(cos(w.yaw), -sin(w.yaw))
	var p := w.pos + f * dist + r * side
	var a := actors.spawn_one(sp, kind, mv, "0,0", i, stage)
	a.p = p
	a.home = p
	a.spot = p
	a.tgt = p
	a.yaw = w.yaw
	a.state = state
	a.place()
	return a


## 사진기를 들고 이웃을 틀 가운데에 둠
func _raise(w: WalkMode, rig: PhotoRig, a: Actor, dist: float, tree: SceneTree) -> void:
	w.set_cam(true)
	for i in 30:
		await tree.process_frame
	var c := PhotoJudge.body_aabb(a).get_center()
	w.pitch = atan2(c.y - w.cam.global_position.y, dist)
	for i in 20:
		await tree.process_frame
