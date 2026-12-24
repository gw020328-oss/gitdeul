extends TestCase
## 관찰 사진(G10)을 실제 게임에 물린 흐름(폰, 손가락만): 걷기, 걷는 아래 줄의 사진기 단추로 들기, 셔터로 찍기, 결과 카드,
## 렌즈 바꾸기, 내리기, 위 띠의 사진첩 단추로 보기, 집에 들어가 사진기를 못 듦, 벽에 걸기.
## main.tscn 의 Photo 노드(PhotoRig)를 그대로 씀. 사진첩을 두는 판은 시험 안에서만 Release.all_open()

const DT := 1.0 / 30.0
const U := 2.7

var main: Node
var ui: GameUi
var w: WalkMode
var rig: PhotoRig
var room: RoomRoot
var _release0: Release


func _boot() -> void:
	_release0 = Game.release
	var r := Release.all_open()
	Game.release = r
	Game.sim.release = r
	UiLayout.override_kind = UiLayout.PHONE
	main = add_node((load("res://main.tscn") as PackedScene).instantiate())
	await frames(2)
	Game.new_game("", "")
	Game.state.tut = {"done": true, "step": 0}
	PhotoAlbum.dir = "user://test_photos_flow"
	PhotoAlbum.forget()
	Game._set_input_kind(Game.INPUT_TOUCH)
	Game.set_mode(Game.MODE_WALK)
	await frames(2)
	ui = main.get_node("UI")
	w = main.get_node("Modes/Walk")
	rig = main.get_node("Photo") as PhotoRig
	room = main.get_node("Room") as RoomRoot
	room.fade_sec = 0.0
	RoomPhotos.set_source(null)
	w.switch.finish()
	ui.relayout()
	await frames(2)


func _done() -> void:
	if is_instance_valid(w):
		w.set_cam(false)
	UiLayout.override_kind = ""
	Game.release = _release0
	Game.sim.release = _release0
	Game.set_mode(Game.MODE_TEND)
	PhotoAlbum.forget()
	Game.sim.paused = false


func _btn(n: Node, nm: String) -> Button:
	return n.find_child(nm, true, false) as Button


func test_걷기에서_벽까지_손가락으로() -> bool:
	await _boot()
	ok(rig != null, "main.tscn 에 사진기 장치(Photo)")
	ok(w.cam_ready, "사진기 장치가 걷는 화면에 붙음")
	# 깃든 두루미를 앞에 세움
	Game.state.comfort["crane"] = float(Cfg.d().comfort.settle)
	Game.state.met["crane"] = true
	var actors: ActorsRoot = main.get_node("Actors")
	var a := actors.spawn_one("crane", "bird", "walker", "0,0", 0, 3)
	var p := w.pos + Vector2(-sin(w.yaw), -cos(w.yaw)) * 3.2 * U
	a.p = p
	a.home = p
	a.spot = p
	a.tgt = p
	a.yaw = w.yaw
	a.state = "dance"
	a.place()
	actors.set_process(false)
	PhotoAlbum.p().lens = ["base", "tele"]
	PhotoLens.use("tele")
	# 1 걷는 아래 줄의 사진기 단추
	var cam_b := _btn(ui.walkbar, "Camera")
	ok(cam_b != null and cam_b.is_visible_in_tree(), "폰: 걷는 아래 줄에 사진기 단추")
	if cam_b == null:
		_done()
		return true
	cam_b.pressed.emit()
	await frames(2)
	ok(w.cam_on, "단추로 사진기를 듦")
	ok(rig.root.visible, "사진기 틀이 보임")
	ok(not ui.walkbar.buttons.visible, "든 동안 걷는 단추는 감춤(셔터와 겹치지 않게)")
	# 이웃을 틀 가운데로
	var c := PhotoJudge.body_aabb(a).get_center()
	w.pitch = atan2(c.y - w.eye_y, 3.2 * U)  # 눈자리에서(3인칭이면 사진기를 막 든 카메라는 아직 사람 뒤에 있음)
	for i in 120:
		await frames(1)
		if rig.can_shoot():
			break
	ok(rig.can_shoot(), "들어 올린 뒤 찍을 수 있음")
	# 2 셔터
	var got: Array = []
	var on_photo := func(info: Dictionary) -> void: got.append(info)
	Bus.photo.connect(on_photo)
	rig.shutter_btn.pressed.emit()
	for i in 30:
		await frames(1)
		if got.size() > 0:
			break
	Bus.photo.disconnect(on_photo)
	eq(got.size(), 1, "셔터로 한 장 찍음")
	if got.size() > 0:
		ok(not (got[0].kept as Dictionary).is_empty(), "사진첩에 들어감 " + str(got[0].get("res", {}).get("st", "")))
	ok(rig.card.visible, "결과 카드가 뜸")
	eq(PhotoAlbum.count(), 1, "찍은 장면 하나")
	# 3 렌즈 바꾸기
	var lb := _btn(rig.root, "Lens_base")
	ok(lb != null and lb.is_visible_in_tree(), "렌즈 칩")
	if lb != null:
		lb.pressed.emit()
		await frames(1)
		eq(PhotoLens.cur_id(), "base", "칩으로 렌즈를 바꿈")
	# 4 내리기
	rig.close_btn.pressed.emit()
	await frames(2)
	ok(not w.cam_on, "내리기 단추로 내림")
	ok(not rig.root.visible, "틀이 사라짐")
	ok(ui.walkbar.buttons.visible, "걷는 단추가 돌아옴")
	# 5 위 띠의 사진첩 단추
	var ab := _btn(ui.top, "Screen_album")
	ok(ab != null and ab.is_visible_in_tree(), "위 띠에 사진첩 단추")
	if ab != null:
		ab.pressed.emit()
		await frames(2)
	ok(ui.album.visible, "사진첩이 열림")
	var txt := ""
	for l in ui.album.find_children("*", "Control", true, false):
		if l is Label:
			txt += UiKit.plain((l as Label).text) + "\n"
		elif l is Button:
			txt += UiKit.plain((l as Button).text) + "\n"
	ok(txt.contains("두루미"), "사진첩에 두루미")
	ui.album.close()
	await frames(1)
	ok(not ui.album.visible, "사진첩을 닫음")
	# 6 집 안: 사진기를 못 듦, 벽에 걺
	w.set_cam(true)
	await frames(1)
	room.enter_now()
	await frames(2)
	ok(ui.in_room(), "집 안")
	ok(not w.cam_on, "든 채 들어가면 사진기를 내림")
	ok(not ui.walkbar.visible, "집 안에서는 걷는 아래 줄(사진기 단추)이 없음")
	var ev := InputEventAction.new()
	ev.action = "camera"
	ev.pressed = true
	Input.parse_input_event(ev)
	await frames(2)
	ok(not w.cam_on, "집 안에서 V(사진기)로도 들지 못함")
	ok(not rig.root.visible, "집 안에서 사진기 틀이 없음")
	var cands: Array = RoomPhotos.today(tree)
	eq(cands.size(), 1, "벽에 걸 오늘의 사진 하나")
	if cands.size() > 0:
		ok(room.hang(cands[0]), "벽에 걺")
		var wall: Array = RoomRules.wall(Game.state)
		ok(wall.any(func(v): return v is Dictionary and str(v.get("id", "")) == str(cands[0].id)), "저장의 벽에 그 사진")
		ok(RoomPhotos.texture(tree, str(cands[0].id)) != null, "벽의 사진 그림이 읽힘")
	room.exit_now()
	await frames(1)
	_done()
	return true


## 사진첩을 두지 않는 판이면 단추도 P 도 없음
func test_사진첩을_두지_않는_판() -> bool:
	await _boot()
	var r := Release.all_open()
	r.album = false
	Game.release = r
	ui.relayout()
	await frames(2)
	var ab := _btn(ui.top, "Screen_album")
	ok(ab == null, "위 띠에 사진첩 단추 없음")
	var ev := InputEventAction.new()
	ev.action = "open_album"
	ev.pressed = true
	Input.parse_input_event(ev)
	await frames(2)
	ok(not ui.album.visible, "P로도 열리지 않음")
	_done()
	return true


## 기록 수첩(위 띠 오른쪽 밑)이 내리기 단추의 왼쪽 위를 덮었음(밤 점검)
func test_사진기를_들면_내리기와_수첩이_안_겹침() -> bool:
	await _boot()
	var size0 := tree.root.size
	for c: Array in [[UiLayout.PHONE, Vector2i(1200, 540), Rect2(162, 0, 162, 58)], [UiLayout.PHONE, Vector2i(1136, 640), Rect2()], [UiLayout.PHONE, Vector2i(1280, 720), Rect2()], [UiLayout.PC, Vector2i(1280, 720), Rect2()], [UiLayout.PC, Vector2i(1920, 1080), Rect2()]]:
		UiLayout.override_kind = c[0]
		UiLayout.use_override_insets = true
		UiLayout.override_insets = c[2]
		tree.root.size = c[1]
		ui.relayout()
		await frames(2)
		w.set_cam(true)
		await frames(3)
		var tag := "%s %s" % [c[0], c[1]]
		var book: Control = ui.root.find_child("Notebook", true, false)
		var low := rig.close_btn.get_global_rect()
		ok(book.is_visible_in_tree() and rig.close_btn.is_visible_in_tree(), tag + ": 수첩과 내리기가 보임")
		ok(not low.intersects(book.get_global_rect()), tag + ": 안 겹침 %s %s" % [low, book.get_global_rect()])
		ok(not low.intersects(rig.shutter_btn.get_global_rect()), tag + ": 셔터와도 안 겹침")
		for b: Control in ui.top.find_children("*", "Button", true, false):
			if b.is_visible_in_tree():
				ok(not low.intersects(b.get_global_rect()), tag + ": 위 띠와도 안 겹침")
		w.set_cam(false)
		await frames(1)
	UiLayout.use_override_insets = false
	UiLayout.override_insets = Rect2()
	tree.root.size = size0
	_done()
	return true


## 노치나 카메라 구멍이 있는 폰에서 사진기의 단추와 결과 카드가 양옆 안전 여백 안에 듦. 여백이 0이면 원래 자리(마지막 점검)
func test_사진기가_양옆_여백을_지킴() -> bool:
	await _boot()
	var size0 := tree.root.size
	tree.root.size = Vector2i(1200, 540)
	UiLayout.use_override_insets = true
	for side: float in [0.0, 162.0]:
		UiLayout.override_insets = Rect2(side, 0, side, 58 if side > 0.0 else 0)
		ui.relayout()
		await frames(2)
		w.set_cam(true)
		await frames(3)
		rig._show_card({"none": true}, null)
		await frames(2)
		var vw := rig._view().x
		var s: float = rig._sizes().s
		var gap := {"셔터": vw - rig.shutter_btn.get_global_rect().end.x, "내리기": vw - rig.close_btn.get_global_rect().end.x,
			"렌즈": rig.chips.get_global_rect().position.x, "결과 카드": rig.card.get_global_rect().position.x}
		var was := {"셔터": 40.0 * s, "내리기": 36.0 * s, "렌즈": 36.0 * s, "결과 카드": 24.0 * s}
		for k: String in gap:
			if side > 0.0:
				ok(float(gap[k]) >= side, "%s: 안전 여백 %d 안 %.0f" % [k, side, gap[k]])
			else:
				near(float(gap[k]), float(was[k]), 1.0, k + ": 여백 0이면 원래 자리")
		w.set_cam(false)
		await frames(1)
	UiLayout.use_override_insets = false
	UiLayout.override_insets = Rect2()
	tree.root.size = size0
	_done()
	return true


## 소식을 펼친 채 사진기를 들면 소식이 접혀 결과 카드를 가리지 않고, 내리면 펼친 그대로 돌아옴(마지막 점검)
func test_사진기를_들면_소식이_접힘() -> bool:
	await _boot()
	for opened: bool in [true, false]:
		ui.state.news_open = opened
		ui.refresh()
		await frames(1)
		eq(ui.news.card.visible, opened, "들기 전")
		w.set_cam(true)
		await frames(3)
		ok(not ui.news.card.visible, "든 동안 소식이 접힘")
		rig._show_card({"none": true}, null)
		await frames(2)
		ok(not rig.card.get_global_rect().intersects(ui.news.head_btn.get_global_rect()), "결과 카드와 소식 단추가 안 겹침")
		ui.news._toggle()
		await frames(1)
		ok(ui.news.card.visible, "든 채 누르면 펼침")
		w.set_cam(false)
		await frames(2)
		eq(ui.news.card.visible, opened, "내리면 들기 전 그대로")
	ui.state.news_open = false
	_done()
	return true
