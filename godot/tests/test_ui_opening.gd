extends TestCase
## 오프닝(ui/opening, GD-46): 끝까지 돌고, 건너뛸 수 있고, 저장과 땅과 이웃과 카메라를 처음대로 되돌리는지


func _main() -> Node:
	var main = add_node((load("res://main.tscn") as PackedScene).instantiate())
	await frames(2)
	return main


func _bye(main: Node) -> void:
	UiOpening.test_hold = false
	Game.sim.paused = false
	main.queue_free()
	await frames(2)


func test_끝까지_돌고_시작_화면으로() -> bool:
	var main = await _main()
	var ui: GameUi = tree.get_first_node_in_group("game_ui")
	var tend = ui.tend_node()
	var world: WorldRoot = main.get_node("World")
	var tiles: Dictionary = Game.state.z.field.tiles.duplicate()
	var save_text: String = Game.store.to_text()
	var started := Num.truthy(Game.state.get("started"))
	UiOpening.test_hold = true
	ui.play_opening(false)
	await frames(1)
	var op: UiOpening = ui.opening
	ok(op.playing and op.visible, "틀고 있음")
	ok(get_viewport_cam(ui) == op.cam, "오프닝의 카메라가 화면을 쥠")
	ok(not ui.root.visible, "그동안 화면 글은 숨김")
	eq(op.stills.size(), GameUi.shown_zone_ids().size() - 1, "들녘 밖 구역마다 그림 한 장")
	op.seek(13.9)
	ok(bool(world.terrain.items.get(UiOpening.Q_KEY, {}).get("watergate", false)), "물꼬를 튼 논으로 보임")
	eq(Game.state.z.field.tiles, tiles, "저장의 칸은 그대로")
	ok(not Game.state.z.field.items.has(UiOpening.Q_KEY), "저장의 놓은 것에는 물꼬가 없음")
	op.seek(20.0)
	ok(op.mine.size() >= UiOpening.GEESE_LITE, "기러기 무리가 섬")
	op.seek(25.2)
	var s0: VideoStreamPlayer = op.stills[0][3]
	var vp := ui.get_viewport().get_visible_rect().size
	ok(s0.visible and s0.modulate.a > 0.99, "넷째 컷의 첫 영상이 보임 %s" % s0.modulate.a)
	ok(s0.position.x <= 0.0 and s0.position.y <= 0.0 and s0.position.x + s0.size.x >= vp.x - 0.1 and s0.position.y + s0.size.y >= vp.y - 0.1, "영상이 화면을 덮음 %s %s" % [s0.position, s0.size])
	ok(not op.stills[0][0].visible, "영상이 도는 동안 그림은 숨김")
	ok(get_viewport_cam(ui) == op.cam, "그림 컷 동안에도 카메라는 오프닝 것")
	eq(op.mine.size(), 0, "그림이 덮는 동안 오프닝의 이웃을 거둠")
	ok(not world.terrain.items.has(UiOpening.Q_KEY), "그림이 덮는 동안 땅을 판대로 되돌림")
	op.seek(UiOpening.TITLE_AT + 0.2)
	ok(ui.intro.visible, "제목(시작 화면)이 떠오름")
	op.seek(UiOpening.LEN + 0.1)
	await frames(2)
	ok(not op.playing, "끝남")
	ok(get_viewport_cam(ui) == tend.cam, "가꾸는 카메라로 돌아옴")
	ok(ui.root.visible and is_equal_approx(ui.root.modulate.a, 1.0), "화면 글이 돌아옴")
	ok(ui.intro.visible, "시작 화면이 남음")
	eq(world.terrain.tiles.get(UiOpening.Q_KEY), tiles.get(UiOpening.Q_KEY), "보이는 칸도 저장의 칸으로 되돌림")
	ok(world.terrain.items == Game.state.z.field.items, "땅이 다시 저장의 놓은 것을 봄")
	ok(not world.terrain.items.has(UiOpening.Q_KEY), "보이던 물꼬를 걷음")
	ok(world.follow_clock, "하늘이 다시 판의 시계를 따름")
	ok(not ui.get_viewport().disable_3d, "3D를 다시 그림")
	eq(op.mine.size(), 0, "오프닝의 이웃은 지움")
	ok(bool(Game.settings.get_value("intro/opening_seen")), "본 것으로 적음")
	ok(not UiOpening.due(), "다음에 켤 때는 안 틂")
	eq(Num.truthy(Game.state.get("started")), started, "판을 시작하거나 끝내지 않음")
	await _bye(main)
	return true


func test_하던_판에서_건너뛰기() -> bool:
	var main = await _main()
	var ui: GameUi = tree.get_first_node_in_group("game_ui")
	ui.intro.start_new("지킴이", "깃들 보호구역")
	ui.tutorial.finish(true)
	await frames(2)
	var actors: ActorsRoot = main.get_node("Actors")
	var before: Array = actors.list.map(func(a): return a.sp)
	before.sort()
	var tiles: Dictionary = Game.state.z.field.tiles.duplicate()
	var clock = Game.state.clock
	UiOpening.test_hold = true
	ui.play_opening(true)
	await frames(1)
	var op: UiOpening = ui.opening
	op.seek(17.0)
	ok(actors.list.all(func(a): return a in op.mine), "원래 이웃은 그동안 떼어 둠")
	op._input_after = 0.0
	op.skip()
	for i in 300:
		if not op.playing:
			break
		await frames(1)
	await frames(2)
	ok(not op.playing, "건너뜀")
	ok(ui.intro.visible, "시작 화면(이어서 하기)")
	var after: Array = actors.list.map(func(a): return a.sp)
	after.sort()
	eq(after, before, "이웃이 규칙대로 다시 섬")
	eq(Game.state.z.field.tiles, tiles, "판의 칸 그대로")
	eq(Game.state.clock, clock, "판의 시계 그대로")
	ok(Game.sim.paused, "시작 화면이 열린 동안 시간은 멈춤")
	await _bye(main)
	return true


## 셋째 컷을 사람이 볼 때처럼 흘려보냄(seek 는 화면 밖 이웃을 멈췄다 켜는 일을 건너뜀). 기러기와 두루미가 날갯짓하며 내려오는지
func test_내려앉는_새가_날갯짓함() -> bool:
	for meshy in [true, false]:
		var main = await _main()
		var ui: GameUi = tree.get_first_node_in_group("game_ui")
		var actors: ActorsRoot = main.get_node("Actors")
		actors.meshy_on = meshy  # 거짓은 가장 낮은 폰 단계
		UiOpening.test_hold = true
		ui.play_opening(false)
		await frames(1)
		var op: UiOpening = ui.opening
		op.seek(14.4)
		Engine.time_scale = 3.0
		UiOpening.test_hold = false
		await _until(op, 16.8)
		var phases := {}
		var seen := await _wings_move(op, "wfgoose", "n8", phases)
		ok(seen >= UiOpening.GEESE_LITE - 1, "기러기가 저마다 날갯짓함 (%d)" % seen)
		ok(phases.size() >= 3, "날갯짓의 때가 어긋남 %s" % [phases.keys()])
		await _until(op, 20.6)
		eq(await _wings_move(op, "crane", "armR" if meshy else "n8", {}), 1, "두루미가 날갯짓함")
		for a: Actor in op.mine:
			if a.sp == "crane":
				eq(a.meshy, meshy, "두루미는 받은 몸 그대로(가장 낮은 단계만 간단한 모형)")
				eq(a.wings != null and a.wings.on, meshy, "붙인 날개를 폄")
		await _until(op, 22.8)
		for a: Actor in op.mine:
			ok(a.state != "land" and a.alt == 0.0, a.name + ": 내려앉음")
			ok(a.wings == null or not a.wings.on, a.name + ": 날개를 접음")
		Engine.time_scale = 1.0
		op._input_after = 0.0
		op.skip()
		for i in 600:
			if not op.playing:
				break
			await frames(1)
		await _bye(main)
	return true


func _until(op: UiOpening, to: float) -> void:
	while op.playing and op.t < to:
		await frames(1)


## 보이며 날고 있는 새 가운데 날개 뼈가 움직인 마리 수. phases 에는 날갯짓의 때(0.02초 눈금)를 모음
func _wings_move(op: UiOpening, sp: String, bone: String, phases: Dictionary) -> int:
	var was := {}
	for a: Actor in op.mine:
		if a.sp == sp and a.visible and a.state == "land" and a.anim.node_now() == "fly":
			var sk := a.model.find_children("*", "Skeleton3D", true, false)[0] as Skeleton3D
			was[a] = [sk, sk.find_bone(bone), sk.get_bone_pose_rotation(sk.find_bone(bone)), 0.0]
			phases[snappedf(a.anim.playback.get_current_play_position(), 0.02)] = true
	var end := op.t + 0.3
	while op.playing and op.t < end:
		await frames(1)
		for a in was:
			var w: Array = was[a]
			w[3] = maxf(w[3], (w[2] as Quaternion).angle_to(w[0].get_bone_pose_rotation(w[1])))
	return was.values().filter(func(w): return w[3] > 0.2).size()


func get_viewport_cam(ui: GameUi) -> Camera3D:
	return ui.get_viewport().get_camera_3d()


## 자막은 컷마다 한 줄(규원 12월 12일 "글자를 줄이자"): 컷 다섯에 하나씩, 겹치지 않고, 폰과 PC의 화면 너비 안 한 줄
func test_자막은_컷마다_한_줄() -> bool:
	var cuts := [0.0, UiOpening.C2, UiOpening.C3, UiOpening.C4, UiOpening.C5, UiOpening.LEN]
	var lines := UiOpening.script_lines()
	eq(lines.size(), 5, "컷 다섯에 자막 다섯")
	for i in lines.size():
		var l: Array = lines[i]
		ok(float(l[0]) >= cuts[i] and float(l[1]) <= cuts[i + 1], "자막 %d이 %d컷 안" % [i + 1, i + 1])
		ok(not str(l[2]).contains("\n"), "줄바꿈 없음")
	for kind in [UiLayout.PHONE, UiLayout.PC]:
		UiLayout.override_kind = kind
		var main = await _main()
		var ui: GameUi = tree.get_first_node_in_group("game_ui")
		UiOpening.test_hold = true
		ui.play_opening(false)
		await frames(1)
		var op: UiOpening = ui.opening
		var vw := ui.get_viewport().get_visible_rect().size.x
		for l in lines:
			op.sub.text = str(l[2])
			ok(op.sub.get_minimum_size().x <= vw * 0.92, kind + ": 화면 너비 안 한 줄 " + str(l[2]))
		op.skip()
		for i in 120:
			if not op.playing:
				break
			await frames(1)
		UiLayout.override_kind = ""
		await _bye(main)
	return true


## 넷째 컷을 사람이 볼 때처럼 흘려보냄. at 의 때마다 look 을 부름
func _flow_cut4(op: UiOpening, marks: Array, look: Callable) -> void:
	op.seek(UiOpening.C4 - 0.5)
	UiOpening.test_hold = false
	for m in marks:
		await _until(op, m)
		look.call(m)
	UiOpening.test_hold = true


func _skip_out(op: UiOpening) -> void:
	UiOpening.test_hold = false
	op._input_after = 0.0
	op.skip()
	for i in 600:
		if not op.playing:
			break
		await frames(1)


## 세 구역이 차례로 뜨고, 저마다 영상이 돌아 두 때의 화면이 다른지
func test_넷째_컷의_세_장면이_차례로_움직임() -> bool:
	var main = await _main()
	var ui: GameUi = tree.get_first_node_in_group("game_ui")
	UiOpening.test_hold = true
	ui.play_opening(false)
	await frames(1)
	var op: UiOpening = ui.opening
	eq(op.stills.map(func(s): return s[1]), ["stream", "forest", "coast"], "구역의 차례")
	var span := (UiOpening.C5 - UiOpening.C4) / 3.0
	for i in 3:
		var v: VideoStreamPlayer = op.stills[i][3]
		ok(v != null, "%s: 영상을 읽음" % op.stills[i][1])
		# 마지막 장면이 다 옅어질 때까지 영상이 끊기지 않을 길이
		ok(v.get_stream_length() >= UiOpening.CLIP_PRE + span + (0.6 if i < 2 else 0.75), "%s: 영상의 길이 %.2f" % [op.stills[i][1], v.get_stream_length()])
	var pics := {}
	var marks := []
	for i in 3:
		marks.append_array([UiOpening.C4 + span * i + 0.8, UiOpening.C4 + span * i + 2.0])
	await _flow_cut4(op, marks, func(m):
		var i := int((m - UiOpening.C4) / span)
		for j in 3:
			var v: VideoStreamPlayer = op.stills[j][3]
			eq(v.visible, j == i, "%.1f초: %s" % [m, op.stills[j][1]])
			ok(not op.stills[j][0].visible, "%.1f초: 그림은 안 보임" % m)
		var now: VideoStreamPlayer = op.stills[i][3]
		pics[m] = [now.stream_position, now.get_video_texture().get_image()])
	for i in 3:
		var a: Array = pics[marks[i * 2]]
		var b: Array = pics[marks[i * 2 + 1]]
		ok(float(b[0]) > float(a[0]) + 0.8, "%s: 영상이 흐름 %.2f %.2f" % [op.stills[i][1], a[0], b[0]])
		# 창 없는 실행(headless)의 그리기는 풀린 그림을 돌려주지 않아 흐른 자리만 봄. 화소는 그림 묶음 opening_clip 으로 봄
		if DisplayServer.get_name() != "headless":
			ok(_differ(a[1], b[1]) > 0.02, "%s: 두 때의 화면이 다름 %.3f" % [op.stills[i][1], _differ(a[1], b[1])])
	await _skip_out(op)
	ok(not op.playing and ui.intro.visible, "영상이 도는 중에 건너뛰어도 시작 화면으로")
	for i in 600:
		if not op.visible:
			break
		await frames(1)
	await frames(2)
	eq(op.find_children("*", "VideoStreamPlayer", true, false).size(), 0, "영상을 치움")
	await _bye(main)
	return true


## 두 그림의 점마다 다른 만큼의 평균(0~1)
func _differ(a: Image, b: Image) -> float:
	if a == null or b == null or a.is_empty() or b.is_empty():
		return 0.0
	var sum := 0.0
	var n := 0
	for y in range(8, a.get_height(), 24):
		for x in range(8, a.get_width(), 24):
			sum += absf(a.get_pixel(x, y).get_luminance() - b.get_pixel(x, y).get_luminance())
			n += 1
	return sum / maxi(1, n)


## 영상 파일이 없거나(missing) 첫 장이 안 나오면(stuck) 지금의 그림이 끝까지 나옴
func test_영상을_못_틀면_그림으로() -> bool:
	var was := UiOpening.clip_path
	for how in ["missing", "stuck"]:
		if how == "missing":
			UiOpening.clip_path = "res://ui/opening/clips/no_such_%s.ogv"
		var main = await _main()
		var ui: GameUi = tree.get_first_node_in_group("game_ui")
		UiOpening.test_hold = true
		ui.play_opening(false)
		await frames(1)
		UiOpening.clip_path = was
		var op: UiOpening = ui.opening
		for s in op.stills:
			if how == "missing":
				eq(s[3], null, "없는 영상은 얹지 않음")
			else:
				(s[3] as VideoStreamPlayer).process_mode = Node.PROCESS_MODE_DISABLED
		await _flow_cut4(op, [UiOpening.C4 + 1.2, UiOpening.C4 + 4.0, UiOpening.C4 + 6.6], func(m):
			var i := int((m - UiOpening.C4) / ((UiOpening.C5 - UiOpening.C4) / 3.0))
			var tr: TextureRect = op.stills[i][0]
			ok(tr.visible and tr.modulate.a > 0.99 and tr.size.x > 100.0, "%s %.1f초: 그림이 화면을 덮음" % [how, m])
			ok(op.stills[i][3] == null or not op.stills[i][3].visible, "%s: 빈 영상은 안 보임" % how))
		await _skip_out(op)
		ok(not op.playing and ui.intro.visible, how + ": 끝까지 감")
		await _bye(main)
	return true
