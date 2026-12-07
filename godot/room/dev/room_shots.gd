extends RefCounted
## 방 그림 찍기 차림(G13). tools/shots/sets.json 의 room_* 장면이 setup 으로 부름.
## args: view("main" | "wall" | "rest" | "bed"), wall(벽에 미리 걸 사진 수 0~10), photos(오늘 후보 가짜 사진 수), dim(0~1 잠들 때 어둡기)
## 가짜 사진은 이 그림 찍기에서만 씀(게임에서는 G10 이 줄 때까지 빈 벽임).


func shot_setup(main: Node, scene: Dictionary) -> void:
	var a: Dictionary = scene.get("args", {})
	var room := main.get_node("Room") as RoomRoot
	var tree := main.get_tree()
	room.fade_sec = 0.0
	RoomPhotos.set_source(RoomPhotos.fake(int(a.get("photos", 0))))
	var st: Dictionary = Game.state
	st["house"] = {"wall": []}
	var n := int(a.get("wall", 0))
	var ph := RoomPhotos.fake(10)
	var keep_day: int = int(st.day)
	var cands: Array = ph.today()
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
	if a.has("dim"):
		room._dim = float(a.dim)
	await tree.process_frame
	room.set_view(String(a.get("view", "main")), true)
