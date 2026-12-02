extends RefCounted
## 화면 틀(G7)의 그림 찍기 차림. tools/shots/sets.json 의 ui 묶음이 "setup"으로 부름.
## args: layout("pc", "phone"), input("pc", "touch"), notch(폰의 안전 영역 흉내), open(["ai", "news", "settlement"]), paint(칸 몇 개를 바꿈)
## 사람의 설정 파일은 건드리지 않음(UiLayout.override_*)

const PHONE_INSETS := Rect2(162, 0, 162, 58)


func shot_setup(main: Node, scene: Dictionary) -> void:
	var a: Dictionary = scene.get("args", {})
	var tree := main.get_tree()
	var game: Node = tree.root.get_node("Game")
	UiLayout.override_kind = str(a.get("layout", "pc"))
	UiLayout.use_override_insets = bool(a.get("notch", false))
	UiLayout.override_insets = PHONE_INSETS if UiLayout.use_override_insets else Rect2()
	if not Num.truthy(game.state.get("started")):
		game.new_game("지킴이", "보호구역")
	game.sim.paused = true
	game.sim.speed = 0
	var ui: GameUi = main.get_node("UI")
	if int(a.get("paint", 0)) > 0:
		game.state.money = 200
		var n := 0
		var keys: Array = game.state.z.field.tiles.keys()
		keys.sort()
		for k in keys:
			if n >= int(a.paint):
				break
			if game.state.z.field.tiles[k] == "paddy":
				if game.sim.apply("field", k, {"t": "tile", "id": "marsh"}).get("ok", false):
					n += 1
	game._set_input_kind(str(a.get("input", "pc")))
	var opens: Array = a.get("open", [])
	ui.state.ai_open = "ai" in opens
	ui.state.news_open = "news" in opens
	if "pick" in a:
		ui.state.sel_sp = str(a.pick)
	ui.relayout()
	await tree.process_frame
	if "pick" in a:
		ui.refresh()
		for i in 120:
			if ui.ai.find_child("Busy", true, false) == null:
				break
			await tree.process_frame
	if "settlement" in opens:
		ui.open_settlement(true)
	Bus.toast.emit("2일째 아침 · 큰고니가 새로 왔어요", "", 60000)
	await tree.process_frame
