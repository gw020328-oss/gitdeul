extends TestCase
## 집 안에서 화면의 단추를 누르는 길(GD-46). 가꾸기로 가면 집에서 나온 뒤 가꾸는 카메라로 보임.
## 예전에는 위 띠의 단추가 집을 거치지 않고 화면만 바꿔, 가꾸는 화면을 걷는 카메라가 그렸음

var main: Node
var room: RoomRoot
var walk: WalkMode
var ui: GameUi


func _boot(kind: String) -> void:
	UiLayout.override_kind = kind
	Game.set_mode(Game.MODE_TEND)
	main = add_node((load("res://main.tscn") as PackedScene).instantiate())
	await frames(2)
	Game.new_game("", "")
	Game.state.tut = {"done": true, "step": 0}
	Game.set_mode(Game.MODE_WALK)
	await frames(2)
	room = main.get_node("Room") as RoomRoot
	walk = main.get_node("Modes/Walk") as WalkMode
	ui = main.get_node("UI") as GameUi
	room.fade_sec = 0.05
	walk.switch.finish()
	await frames(2)


func _end() -> void:
	UiLayout.override_kind = ""
	Game.sim.paused = false
	main.free()
	await frames(1)


func _wait(cond: Callable) -> void:
	var t0 := Time.get_ticks_msec()
	while not cond.call() and Time.get_ticks_msec() - t0 < 4000:
		await frames(1)


func _cam() -> Camera3D:
	return tree.root.get_viewport().get_camera_3d()


## 가꾸는 화면이 다 되었는가
func _tend_ok(tag: String) -> void:
	await _wait(func(): return Game.mode == Game.MODE_TEND and not room.busy)
	await frames(2)
	walk.switch.finish()
	await frames(2)
	eq(Game.mode, Game.MODE_TEND, tag + ": 가꾸는 화면")
	ok(not room.on and not room.visible and not room.busy, tag + ": 집에서 나옴")
	ok(main.get_node("World").visible, tag + ": 땅이 보임")
	ok(_cam() == main.get_node("Modes/Tend").cam, tag + ": 가꾸는 카메라 " + str(_cam()))
	ok(ui.tools.visible, tag + ": 도구 칸이 보임")
	ok(walk.settled, tag + ": 카메라 옮김이 끝남")


func test_가꾸기로_가는_모든_길() -> bool:
	for kind in [UiLayout.PHONE, UiLayout.PC]:
		for way in ["위 띠 단추", "위 띠 두 번", "걷는 화면 단추", "M", "화면만 바꿈"]:
			await _boot(kind)
			room.enter_now()
			await frames(2)
			match way:
				"위 띠 단추":
					ui.top.mode_btn.pressed.emit()
				"위 띠 두 번":
					ui.top.mode_btn.pressed.emit()
					ui.top.mode_btn.pressed.emit()
					await frames(1)
					ui.top.mode_btn.pressed.emit()
				"걷는 화면 단추":
					walk.switch.button.pressed.emit()
				"M":
					var e := InputEventAction.new()
					e.action = "toggle_mode"
					e.pressed = true
					tree.root.push_input(e)
				"화면만 바꿈":  # 지도로 구역을 옮길 때처럼
					Game.set_mode(Game.MODE_TEND)
			await _tend_ok(kind + " " + way)
			await _end()
	return true


func test_들어가는_막_동안_누른_가꾸기는_무시() -> bool:
	await _boot(UiLayout.PHONE)
	var d := RoomRules.door_spot(Game.state)
	walk.pos = Vector2(d.x, d.z)
	walk.yaw = float(d.yaw)
	walk.step(0.0)
	await frames(2)
	ok(room.enter(), "들어가기 시작")
	ui.top.mode_btn.pressed.emit()
	await _wait(func(): return room.on)
	ok(room.on and Game.mode == Game.MODE_WALK, "집 안으로 들어감")
	ok(_cam() == room.cam, "방의 카메라")
	await _end()
	return true


func test_한_장면에_두_번_바뀌어도_카메라가_돌아옴() -> bool:
	await _boot(UiLayout.PHONE)
	await frames(2)
	Game.set_mode(Game.MODE_TEND)
	Game.set_mode(Game.MODE_WALK)
	await frames(2)
	walk.switch.finish()
	ok(_cam() == walk.cam, "걷는 카메라 " + str(_cam()))
	await _end()
	return true


func test_집_안의_다른_단추() -> bool:
	for kind in [UiLayout.PHONE, UiLayout.PC]:
		await _boot(kind)
		room.enter_now()
		await frames(2)
		for id in ui.top.screen_btns:
			(ui.top.screen_btns[id] as Button).pressed.emit()
			await frames(3)
			ok(ui.modal_open(), "%s %s 창이 열림" % [kind, id])
			for sh in tree.get_nodes_in_group("ui_modal"):
				if sh is CanvasItem and sh.is_visible_in_tree():
					sh.close()
			await frames(3)
			ok(room.on and _cam() == room.cam, "%s %s 닫으면 집 안 그대로" % [kind, id])
		ui.settings.open_look()
		await frames(3)
		ok(ui.look_dlg.visible, kind + " 꾸밈 창")
		ui.look_dlg.close()
		if ui.settings.visible:
			ui.settings.close()
		await frames(3)
		(room.hud.tags.wall as Button).pressed.emit()
		await frames(3)
		ok(room.wall_sheet != null and room.wall_sheet.visible, kind + " 사진 걸기 창")
		room.wall_sheet.close()
		(room.hud.tags.rest as Button).pressed.emit()
		await frames(3)
		ok(room.journal_sheet != null and room.journal_sheet.visible, kind + " 일지 창")
		room.journal_sheet.close()
		Game.state.clock = Game.sim.phase_start(String(Game.sim.CFG.sleepFrom)) + 1.0
		Game.sim.reset_phase()
		ui.refresh()
		ui.top.sleep_btn.pressed.emit()
		await frames(3)
		ok(ui.settlement.visible, kind + " 잠자리 창")
		ui.settlement.close()
		await frames(2)
		ok(room.on and _cam() == room.cam, kind + " 끝까지 집 안")
		await _end()
	return true


## 지도로 구역을 옮기는 길(go_zone)
func test_집_안에서_다른_구역으로() -> bool:
	await _boot(UiLayout.PHONE)
	var zid := ""
	for z in Game.content.zones:
		if z.id != "field" and z.id in GameUi.shown_zone_ids():
			zid = z.id
			break
	ok(zid != "", "옮길 구역")
	Game.state.z[zid].open = true
	Game.state.flags["opened_" + zid] = true
	room.enter_now()
	await frames(2)
	await ui.go_zone(zid)
	eq(str(Game.state.zone), zid, "구역을 옮김")
	await _tend_ok("구역")
	await _end()
	return true
