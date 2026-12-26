extends RefCounted
## 불청객이 땅을 보고 오는 화면의 그림 찍기 차림(GD-46). sets.json 의 intruder_land 묶음이 "setup"으로 부름.
## args: ui_shots 의 것(layout, input, notch, zones, here) + board({땅: 칸 수}, 나머지는 첫 땅) + who(불청객 id. 없으면 오기 전의 소식)
##       + fixed(참이면 걷어 낸 뒤의 알림)

const UI_SHOTS := "res://ui/dev/ui_shots.gd"


func shot_setup(main: Node, scene: Dictionary) -> void:
	await (load(UI_SHOTS) as GDScript).new().call("shot_setup", main, scene)
	var a: Dictionary = scene.get("args", {})
	var tree := main.get_tree()
	var game: Node = tree.root.get_node("Game")
	var ui: GameUi = main.get_node("UI")
	var zid := str(game.state.zone)
	var Z: Dictionary = game.state.z[zid]
	var list := []
	for t in a.board:
		for i in int(a.board[t]):
			list.append(t)
	# 같은 땅이 한데 모이게 줄마다 채움
	var keys: Array = Z.tiles.keys()
	keys.sort_custom(func(x, y): return Hex.parse(x).x * 100 + Hex.parse(x).y < Hex.parse(y).x * 100 + Hex.parse(y).y)
	for i in keys.size():
		Z.tiles[keys[i]] = list[mini(i, list.size() - 1)]
	Z.items = {}
	Z.guest = null
	Z.hardCame = true
	Z.intruder = {"id": str(a.who), "days": 1} if a.has("who") else null
	game.state.day = 6
	game.state.money = 40
	game.state.today.news = game.sim.make_news()
	ui.state.news_idx = 0
	ui.state.news_open = not a.has("who")
	ui.state.ai_open = false
	ui.toasts.drop_kind("morning")
	Bus.land.emit(zid, PackedStringArray(), true)
	Bus.actors.emit()
	ui.refresh()
	if bool(a.get("fixed", false)):
		ui.news._fix()
	for i in 6:
		await tree.process_frame
