extends RefCounted
## 방 그림 찍기 차림(G13). tools/shots/sets.json 의 room_* 장면이 setup 으로 부름.
## args: view("main" | "wall" | "rest" | "bed"), wall(벽에 미리 걸 사진 수 0~10), photos(오늘 후보 가짜 사진 수), dim(0~1 잠들 때 어둡기),
## to_tend(집 안에서 가꾸기 단추를 누른 뒤의 화면)
## 가짜 사진은 이 그림 찍기에서만 씀(게임에서는 G10 이 줄 때까지 빈 벽임).


func shot_setup(main: Node, scene: Dictionary) -> void:
	var a: Dictionary = scene.get("args", {})
	var room := main.get_node("Room") as RoomRoot
	var tree := main.get_tree()
	room.fade_sec = 0.0
	# layout: "phone"이면 폰 배치(노치까지)와 손가락 입력. 없으면 기기 값 그대로
	UiLayout.override_kind = String(a.get("layout", ""))
	UiLayout.use_override_insets = a.has("layout")
	if a.has("layout"):
		UiLayout.override_insets = preload("res://ui/dev/ui_shots.gd").PHONE_INSETS
		Game._set_input_kind("touch")
		room.hud.rebuild()
		(tree.get_first_node_in_group("game_ui") as GameUi).relayout()
	if bool(a.get("real", false)):
		# 진짜 사진 길(G10 PhotoAlbum)로: 색을 칠한 432x288 그림 몇 장을 사진첩에 넣어 오늘의 후보로 읽음
		RoomPhotos.set_source(null)
		PhotoAlbum.dir = "user://shot_photos_%d" % OS.get_process_id()
		PhotoAlbum.forget()
		var cols := [Color(0.55, 0.7, 0.88), Color(0.85, 0.6, 0.4), Color(0.5, 0.65, 0.45), Color(0.7, 0.5, 0.7)]
		var sps := ["crane", "swan", "stork", "kestrel"]
		for i in int(a.get("photos", 0)):
			var im := Image.create(432, 288, false, Image.FORMAT_RGB8)
			im.fill(cols[i % 4])
			im.fill_rect(Rect2i(150 + 20 * i, 120, 90, 70), Color(0.95, 0.95, 0.92))
			PhotoAlbum.keep({"sp": sps[i % 4], "scene": PhotoScenes.scene(sps[i % 4], 1 + i % 3), "st": 3 - i % 3, "q": 2.0 - 0.1 * i}, im)
	else:
		RoomPhotos.set_source(RoomPhotos.fake(int(a.get("photos", 0))))
	var st: Dictionary = Game.state
	st["house"] = {"wall": []}
	var n := int(a.get("wall", 0))
	var ph := RoomPhotos.fake(10)
	var keep_day: int = int(st.day)
	var cands: Array = ph.today()
	if bool(a.get("real", false)):
		cands = RoomPhotos.today(tree)
	for i in n:
		st["day"] = keep_day - (n - i)
		RoomRules.hang(st, cands[i % cands.size()])
	st["day"] = keep_day
	if bool(a.get("door", false)):
		# 방에 들어가지 않고 문 앞에 서서 집 쪽을 봄(들어가기 단추가 뜨는 모습과 집의 문 쪽이 맞는지 봄)
		Game.state["tut"] = {"done": true, "step": 0}
		var w := main.get_node("Modes/Walk") as WalkMode
		var d := RoomRules.door_spot(st)
		w.switch.finish()
		w.pos = Vector2(d.x, d.z)
		w.yaw = float(d.yaw)
		w.pitch = float(a.get("pitch", -0.08))
		w.step(0.0)
		await tree.process_frame
		return
	room.enter_now()
	room.set_view(String(a.get("view", "main")), true)
	if bool(a.get("to_tend", false)):
		# 집 안에서 위 띠의 가꾸기 단추를 누르고 카메라가 다 옮겨 갈 때까지 기다린 화면
		st["tut"] = {"done": true, "step": 0}
		(main.get_node("Modes/Walk") as WalkMode).switch.finish()
		await tree.process_frame
		(tree.get_first_node_in_group("game_ui") as GameUi).top.mode_btn.pressed.emit()
		for i in 90:
			await tree.process_frame
		return
	if bool(a.get("sheet", false)):
		room.open_wall()
	if a.has("journal"):
		await _journal(st, String(a.journal), room)
	if a.has("dim"):
		room._dim = float(a.dim)
	await tree.process_frame
	room.set_view(String(a.get("view", "main")), true)


## 일지 창: "page"는 아직 안 쓴 다섯째 날, "grant"는 일곱째 쪽을 막 쓴 때
func _journal(st: Dictionary, what: String, room: RoomRoot) -> void:
	st.erase("journal")
	var last := 5 if what == "page" else 7
	for d in range(1, last):
		st.day = d
		st.today.watched = {"mallard": 1}
		st.today.recs = []
		Journal.write(st)
	st.day = last
	st.today.watched = {"crane": 1, "kestrel": 1, "mallard": 1, "swan": 1}
	st.today.recs = [{"sp": "crane", "k": 1}, {"sp": "kestrel", "k": 2}]
	st["tut"] = {"done": true, "step": 0}
	st.clock = Game.sim.phase_start("dusk") + 5.0
	room.open_journal()
	if what == "grant":
		for i in 4:
			await room.get_tree().process_frame
		room.journal_sheet.write()
