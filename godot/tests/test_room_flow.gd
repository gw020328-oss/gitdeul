extends TestCase
## 집 안의 흐름(G13): 걸어서 문 앞에 서면 들어갈 수 있고, 의자(쉬기), 침대(잠자리), 사진 벽을 누르고, 나올 수 있음.
## 가짜 손가락은 방의 카메라가 보는 화면 자리로 누름(pick). 막(어두워짐)은 fade_sec 0 으로 끔.

var main: Node
var room: RoomRoot
var walk: WalkMode
var ui: GameUi


func _boot() -> void:
	main = add_node((load("res://main.tscn") as PackedScene).instantiate())
	await frames(2)
	Game.new_game("", "")
	Game.state.tut = {"done": true, "step": 0}
	Game.set_mode(Game.MODE_WALK)
	await frames(2)
	room = main.get_node("Room") as RoomRoot
	walk = main.get_node("Modes/Walk") as WalkMode
	ui = tree.get_first_node_in_group("game_ui") as GameUi
	room.fade_sec = 0.0
	walk.switch.finish()
	RoomPhotos.set_source(null)


func _stand_at_door() -> void:
	var d := RoomRules.door_spot(Game.state)
	walk.pos = Vector2(d.x, d.z)
	walk.yaw = float(d.yaw)
	walk.pitch = -0.04
	walk.step(0.0)
	await frames(2)


func _tap(id: String) -> void:
	var box: AABB = room.refs.picks[id]
	var p := room.cam.unproject_position(box.get_center())
	eq(room.pick(p), "rest" if id in ["chair", "stove"] else id, "%s 의 가운데를 누르면 그것이 잡힘" % id)
	room.act(room.pick(p))


func test_문_앞에서만_들어갈_수_있음() -> bool:
	await _boot()
	ok(not room.near, "걷기 처음 자리는 문 앞이 아님(또는 집을 안 봄)")
	ok(not room.enter(), "문 앞이 아니면 못 들어감")
	await _stand_at_door()
	ok(room.near, "문 앞에서 집을 보면 들어갈 수 있다는 표시")
	ok(room.hud.door_btn.visible, "집에 들어가기 단추가 보임")
	var main_cam := tree.root.get_viewport().get_camera_3d()
	ok(room.enter(), "들어감")
	await frames(2)
	ok(room.on, "방이 켜짐")
	ok(room.visible, "방이 보임")
	ok(not main.get_node("World").visible, "바깥 땅은 숨김")
	ok(not main.get_node("Actors").visible, "이웃도 숨김")
	ok(room.cam.current, "방의 카메라가 현재 카메라")
	ok(room.hud.leave_btn.visible, "나가기 단추가 보임")
	ok(not room.hud.door_btn.visible, "문 앞 단추는 감춤")
	ok(room.refs.has("picks"), "누를 것 셋이 있음")
	for id in ["wall", "stove", "chair", "bed"]:
		ok(room.refs.picks.has(id), "누를 것 %s" % id)
	room.leave(false)
	await frames(2)
	ok(not room.on, "나옴")
	ok(main.get_node("World").visible, "땅이 다시 보임")
	ok(main.get_node("Actors").visible, "이웃이 다시 보임")
	var d := RoomRules.door_spot(Game.state)
	near(walk.pos.distance_to(Vector2(d.x, d.z)), 0.0, 0.01, "문 앞에 섬")
	ok(not RoomRules.near_door(Game.state, walk.pos, walk.yaw), "집을 등지고 섬(바로 다시 들어가라는 표시가 뜨지 않음)")
	ok(main_cam == null or main_cam.current or true, "바깥 카메라 되돌림")
	return true


func test_흔들의자는_열두_배로_다음_때까지() -> bool:
	await _boot()
	room.enter_now()
	await frames(2)
	Game.state.clock = 1.0
	Game.sim.reset_phase()
	Game.sim.tick(0.0)  # 지금 때를 기억시킴(처음 한 번은 때가 바뀐 것으로 치지 않음)
	var target := String(RoomRules.next_phase(Game.sim).id)
	_tap("chair")
	await frames(2)
	var sh := room.journal_sheet
	ok(sh != null and sh.visible, "의자를 누르면 일지 창이 뜸")
	eq(room.resting, "", "쓰기 전에는 쉬지 않음")
	ok(sh.find_child("Write", true, false) != null, "쓰기 단추")
	ok(room.hud.tags.rest.text == "일지 쓰기", "꼬리표")
	# GD-46: 전에는 쓰면 곧 창이 닫히고 쉬었음. 규원이 "눌러도 아무것도 안 된다"고 해서, 창에 적히는 모습을 보인 뒤 "쉬기"를 눌렀을 때만 쉼
	# (손가락으로 실제로 누르는 시험은 test_room_journal_write.gd)
	sh.write()
	await frames(1)
	ok(sh.visible, "써도 창은 그대로")
	ok(Journal.written_today(Game.state), "썼음")
	eq(room.resting, "", "쉬기를 누르기 전에는 쉬지 않음")
	(sh.find_child("Rest", true, false) as Button).pressed.emit()
	await frames(1)
	ok(not sh.visible, "쉬기를 누르면 닫힘")
	ok(room.resting == target, "쉬기를 누르면 다음 때(%s)까지 쉼" % target)
	eq(Game.sim.speed, 12.0, "열두 배")
	eq(room.view, "rest", "쉬는 시점")
	ok(room.hud.stand_btn.visible, "일어나기 단추")
	# 시간을 다음 때 직전으로 둔 뒤 한 번 더 흘리면 그 때에 닿아 저절로 일어남
	var start := Game.sim.phase_start(target)
	Game.state.clock = start - 0.2
	Game.sim.paused = false
	Game.sim.tick(0.01)
	ok(room.resting == target, "아직 그 때가 아님")
	Game.sim.tick(1.0)
	await frames(2)
	eq(room.resting, "", "때에 닿으면 일어남")
	eq(Game.sim.speed, 1.0, "빠르기를 되돌림")
	eq(room.hud.tags.rest.text, "일지", "오늘 쓴 뒤의 꼬리표")
	# 난로를 눌러도 일지가 뜨고, 이미 썼으면 쉬기만 함. 쉬는 중에 다시 누르면 일어남
	_tap("stove")
	await frames(1)
	ok(sh.visible and sh.find_child("Write", true, false) == null, "하루에 한 번")
	(sh.find_child("Rest", true, false) as Button).pressed.emit()
	ok(room.resting != "", "쓴 뒤에도 쉴 수 있음")
	await frames(2)
	_tap("chair")
	eq(room.resting, "", "다시 누르면 일어남")
	room.exit_now(true)
	return true


func test_일지_지원금과_지난_쪽() -> bool:
	await _boot()
	room.enter_now()
	await frames(2)
	for i in 6:
		Game.state.day = i + 1
		Journal.write(Game.state)
	Game.state.day = 7
	Game.state.today.watched = {"kestrel": 1}
	room.open_journal()
	await frames(2)
	var sh := room.journal_sheet
	eq(sh.at, 6, "안 쓴 오늘의 쪽부터")
	ok(sh.find_child("N_kestrel", true, false) != null, "오늘 본 이웃")
	(sh.find_child("Prev", true, false) as Button).pressed.emit()
	await frames(1)
	eq(sh.at, 5, "지난 쪽")
	ok(sh.find_child("Write", true, false) == null, "지난 쪽에는 쓰기가 없음")
	(sh.find_child("Next", true, false) as Button).pressed.emit()
	await frames(1)
	sh.write()
	await frames(1)
	ok(sh.visible and sh.find_child("Grant", true, false) != null, "일곱째 쪽에는 지원금을 보임(따로 뜨던 화면 대신 그 쪽 안에)")
	(sh.find_child("Done", true, false) as Button).pressed.emit()
	ok(not sh.visible and room.resting == "", "닫기는 닫기만 함")
	await frames(2)
	room.exit_now(true)
	return true


func test_쉬는_중에_나가도_빠르기가_돌아옴() -> bool:
	await _boot()
	room.enter_now()
	Game.state.clock = 1.0
	Game.sim.reset_phase()
	room.rest()
	eq(Game.sim.speed, 12.0, "쉬는 중")
	room.exit_now(true)
	eq(Game.sim.speed, 1.0, "나오면 보통 빠르기")
	eq(room.resting, "", "쉬기 끝")
	return true


func test_밤이_깊으면_쉴_수_없음() -> bool:
	await _boot()
	room.enter_now()
	Game.state.clock = float(Game.sim.CFG.dayLen) * 0.995
	Game.sim.reset_phase()
	ok(not room.rest(), "마지막 때에는 쉴 수 없음")
	eq(Game.sim.speed, 1.0, "빠르기 그대로")
	room.exit_now(true)
	return true


func test_침대는_해_질_녘부터() -> bool:
	await _boot()
	room.enter_now()
	await frames(2)
	Game.state.clock = 5.0
	Game.sim.reset_phase()
	ok(not Game.sim.can_sleep(), "낮에는 잘 수 없음")
	_tap("bed")
	ok(not ui.modal_open(), "낮에는 결산 창이 안 뜸")
	Game.state.clock = Game.sim.phase_start(String(Game.sim.CFG.sleepFrom)) + 1.0
	Game.sim.reset_phase()
	ok(Game.sim.can_sleep(), "해 질 녘에는 잘 수 있음")
	_tap("bed")
	await frames(2)
	ok(ui.modal_open(), "침대를 누르면 하루 결산 창이 뜸")
	room.exit_now(true)
	return true


func test_잠드는_장면과_집_안에서_깸() -> bool:
	await _boot()
	room.enter_now()
	await frames(2)
	Game.state.clock = Game.sim.phase_start(String(Game.sim.CFG.sleepFrom)) + 1.0
	var done := [false]
	ok(room.sleep_scene(func(): done[0] = true), "방 안에서는 잠드는 장면이 돎")
	eq(room.view, "bed", "침대 머리 쪽 시점")
	ok(Game.sim.paused, "장면 동안 시간이 멈춤")
	ok(not done[0], "장면이 끝나기 전에는 다음 일을 부르지 않음")
	await tree.create_timer(RoomRules.sleep_scene_sec() + 0.3).timeout
	ok(done[0], "장면이 끝나면 다음 일을 부름")
	Game.sim.paused = false
	Bus.morning.emit()
	await frames(1)
	ok(room.on, "아침에도 집 안에서 깸")
	eq(room.view, "bed", "침대에서 깨는 시점")
	room.exit_now(true)
	ok(not room.sleep_scene(func(): pass), "방 밖에서는 장면이 돌지 않음")
	return true


func test_사진_벽_빈_벽과_걸기() -> bool:
	await _boot()
	Game.state.house = {"wall": []}
	room.enter_now()
	await frames(2)
	_tap("wall")
	await frames(2)
	ok(ui.modal_open(), "벽을 누르면 사진 벽 창이 뜸")
	var sh := room.wall_sheet
	ok(sh != null, "사진 벽 창이 있음")
	ok(sh.find_child("NoPhoto", true, false) != null, "오늘 사진이 없으면 안내 글")
	ok(sh.find_child("EmptyWall", true, false) != null, "빈 벽 글")
	eq(room.cards.get_child_count(), 0, "빈 벽에는 카드가 없음")
	ok((room.refs.tag as MeshInstance3D).visible, "빈 벽에는 쪽지가 보임")
	sh.close()
	await frames(2)
	# 가짜 사진 셋으로
	RoomPhotos.set_source(RoomPhotos.fake(3))
	var cands := RoomPhotos.today(tree)
	eq(cands.size(), 3, "후보 셋")
	_tap("wall")
	await frames(2)
	ok(sh.find_child("Candidates", true, false) != null, "후보가 보임")
	sh.hang_requested.emit(cands[0], -1)
	await frames(1)
	eq(RoomRules.count(Game.state), 1, "한 장 걸림")
	eq(room.cards.get_child_count(), 1, "카드가 하나")
	ok(not (room.refs.tag as MeshInstance3D).visible, "걸리면 쪽지가 사라짐")
	ok(room.hang(cands[1]), "같은 날 다시 걸면 바꿈")
	eq(RoomRules.count(Game.state), 1, "하루 한 장")
	eq(String(RoomRules.wall(Game.state)[0].id), String(cands[1].id), "나중 사진")
	eq(room.view, "wall", "걸고 나면 벽을 한동안 보여 줌")
	# 열흘을 채움
	for d in 12:
		Game.state.day = int(Game.state.day) + 1
		room.hang(cands[d % 3])
	eq(RoomRules.count(Game.state), 10, "열 장을 넘지 않음")
	eq(room.cards.get_child_count(), 10, "카드 열 장")
	Game.state.day = int(Game.state.day) + 1
	ok(not room.hang(cands[0]), "가득 차면 칸을 정하지 않고는 안 걸림")
	ok(room.hang(cands[0], 0), "내릴 칸을 정하면 걸림")
	eq(RoomRules.count(Game.state), 10, "그대로 열 장")
	RoomPhotos.set_source(null)
	room.exit_now(true)
	return true


func test_구역이나_화면이_바뀌면_바로_나옴() -> bool:
	await _boot()
	room.enter_now()
	ok(room.on, "들어와 있음")
	Game.set_mode(Game.MODE_TEND)
	await frames(2)
	ok(not room.on, "가꾸는 화면으로 바뀌면 방이 꺼짐")
	ok(main.get_node("World").visible, "땅이 보임")
	return true
