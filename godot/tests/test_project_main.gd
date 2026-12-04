extends TestCase
## 큰 장면(main.tscn)을 통째로 띄워 봄(G0, 통합 차례). 화면 없이 돎.
## 자리 장면이 다 놓였는지, 새 판을 열면 규칙이 정한 이웃이 진짜 Actors 아래에 서는지,
## 걷는 화면의 바라보기가 쓰는 그룹(WalkWatch.ACTOR_GROUP)으로 그 이웃이 잡히는지 봄.
## 소리(Audio): 하루를 돌려도 오류가 없는지, 설정에서 끄면 조용한지, N 키 한 번에 한 번만 바뀌는지.
## 소리를 실제로 틀지 않음(--headless는 소리 장치가 없음. AudioRoot.played 기록만 봄).

const PARTS := ["World", "Actors", "Audio", "Modes/Tend", "Modes/Walk", "Room", "UI"]


func _main() -> Node:
	var main: Node = add_node((load("res://main.tscn") as PackedScene).instantiate())
	await frames(2)
	return main


## 낮이 될 때까지 시간을 흘림(첫 아침은 새벽이라 낮에만 나오는 종은 아직 없음. 웹 판과 같은 규칙)
func _until_day() -> void:
	for i in 300:
		if String(Game.sim.phase().id) == "day":
			break
		Game.sim.tick(1.0)
	await frames(2)


func test_큰_장면에_자리가_다_있음() -> bool:
	var main := await _main()
	for p in PARTS:
		ok(main.has_node(p), "Main/" + p)
	var actors := main.get_node_or_null("Actors")
	ok(actors is ActorsRoot, "Actors는 ActorsRoot")
	ok(actors != null and actors.is_in_group("actors_root"), "그룹 actors_root")
	eq(tree.get_nodes_in_group("actors_root").size(), 1, "이웃 뿌리는 하나")
	ok(actors != null and actors.land != null, "Actors가 World를 찾아 땅을 물음")
	ok(main.get_node_or_null("Audio") is AudioRoot, "Audio는 AudioRoot")
	eq(tree.get_nodes_in_group("audio_root").size(), 1, "소리 뿌리는 하나")
	ok(main.get_node("UI") is CanvasLayer, "UI는 CanvasLayer")
	ok(not main.get_node("Room").visible, "Room은 숨김")
	return true


func test_새_판에서_이웃이_섬() -> bool:
	var main := await _main()
	var actors: ActorsRoot = main.get_node("Actors")
	Game.new_game("", "")
	await frames(2)
	var zid := String(Game.state.zone)
	ok(Game.state.z[zid].here.size() > 0, "새 판의 첫 아침에 와 있는 종이 있음")
	await _until_day()
	eq(String(Game.sim.phase().id), "day", "낮이 옴")
	var vis := []
	for id in Game.state.z[zid].here:
		if Game.sim.visible(zid, id):
			vis.append(id)
	ok(vis.size() > 0, "낮에 보이는 종이 있음")
	ok(actors.list.size() > 0, "actors_root의 list가 비지 않음(%d)" % actors.list.size())
	for id in vis:
		ok(actors.of_species(id).size() > 0, id + "가 섬")
	for a in actors.list:
		ok(a.get_parent() == actors, "이웃은 Actors 아래에 섬")
		ok(String(a.sp) in vis, "보이는 종만 섬: " + String(a.sp))
	return true


func test_걷는_화면이_진짜_이웃을_봄() -> bool:
	var main := await _main()
	var actors: ActorsRoot = main.get_node("Actors")
	Game.new_game("", "")
	await frames(2)
	await _until_day()
	var group := tree.get_nodes_in_group(WalkWatch.ACTOR_GROUP)
	ok(group.size() > 0, "그룹 %s에 이웃이 있음" % WalkWatch.ACTOR_GROUP)
	eq(group.size(), actors.list.size(), "그룹과 list가 같은 수")
	for a in group:
		ok(a is Actor and actors.list.has(a), "그룹의 것은 Actors의 진짜 이웃(대역이 아님)")
	ok(tree.get_nodes_in_group("walk_stand_ins").is_empty(), "대역 이웃은 없음")
	var walk := main.get_node("Modes/Walk")
	var seen: Array = walk.actor_list()
	eq(seen.size(), actors.list.size(), "걷는 화면의 actor_list가 이웃을 다 봄")
	var sps := {}
	for a in actors.list:
		sps[String(a.sp)] = true
	for info in seen:
		ok(sps.has(String(info.sp)), "걷는 화면이 읽은 종: " + String(info.sp))
	return true


func test_하루를_돌려도_오류가_없음() -> bool:
	var main := await _main()
	var audio: AudioRoot = main.get_node("Audio")
	Game.new_game("", "")
	Game.state.settings.sound = true
	await frames(2)
	var day0 := int(Game.state.day)
	var nights := [0]
	var on_night := func(): nights[0] += 1
	Bus.night_end.connect(on_night)
	var day_len := float(Game.cfg.dayLen)
	# 가꾸는 화면으로 반나절, 걷는 화면으로 반나절. 2초씩 흘리며 장면을 돌림
	for i in int(day_len / 2.0) + 10:
		if i == int(day_len / 4.0):
			Game.set_mode(Game.MODE_WALK)
		Game.sim.tick(2.0)
		await frames(1)
	Bus.night_end.disconnect(on_night)
	Game.set_mode(Game.MODE_TEND)
	ok(nights[0] >= 1, "밤이 깊음(night_end)")
	Game.sim.next_morning()
	await frames(3)
	eq(int(Game.state.day), day0 + 1, "다음 날 아침")
	ok(audio.enabled, "소리는 켜진 채")
	ok(audio.wind_gain > 0.0, "바람이 돎")
	return true


func test_설정에서_끄면_소리_노드가_조용함() -> bool:
	var main := await _main()
	var audio: AudioRoot = main.get_node("Audio")
	Game.new_game("", "")
	Game.state.settings.sound = false
	await frames(2)
	ok(not audio.enabled, "소리 노드가 꺼짐")
	ok(AudioServer.is_bus_mute(AudioServer.get_bus_index(AudioRoot.MASTER_BUS)), "전체 버스가 소거")
	var before := audio.played.size()
	audio.tick()
	audio.shutter()
	audio.footstep(false, 0.0)
	Bus.land.emit(String(Game.state.zone), PackedStringArray(["0,0"]), false)
	await frames(2)
	eq(audio.played.size(), before, "끄면 틀려는 소리가 늘지 않음")
	Game.state.settings.sound = true
	await frames(2)
	ok(audio.enabled and not AudioServer.is_bus_mute(AudioServer.get_bus_index(AudioRoot.MASTER_BUS)), "다시 켜면 돌아옴")
	return true


## N 키(toggle_sound)를 받는 곳이 둘이면 한 번 눌러도 두 번 뒤집혀 그대로임. 큰 장면에서 실제로 눌러 봄
func test_N_키_한_번에_한_번만_바뀜() -> bool:
	await _main()
	Game.new_game("", "")
	Game.state.settings.sound = true
	await frames(2)
	var toasts := []
	var on_toast := func(msg, _sub, _ms): toasts.append(msg)
	Bus.toast.connect(on_toast)
	_press_n()
	await frames(2)
	eq(Num.truthy(Game.state.settings.sound), false, "한 번 누르면 꺼짐")
	eq(toasts.filter(func(m): return String(m).begins_with("소리를")), ["소리를 껐어요"], "알림 하나")
	_press_n()
	await frames(2)
	eq(Num.truthy(Game.state.settings.sound), true, "또 누르면 켜짐")
	Bus.toast.disconnect(on_toast)
	eq(toasts.filter(func(m): return String(m).begins_with("소리를")).size(), 2, "두 번 눌러 알림 둘")
	Game.state.settings.sound = true
	return true


func _press_n() -> void:
	for pressed in [true, false]:
		var k := InputEventKey.new()
		k.keycode = KEY_N
		k.physical_keycode = KEY_N
		k.unicode = 110
		k.pressed = pressed
		Input.parse_input_event(k)
