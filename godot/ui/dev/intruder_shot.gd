extends RefCounted
## 불청객이 땅을 보고 오는 화면의 그림 찍기 차림(GD-46). sets.json 의 intruder_land 묶음이 "setup"으로 부름.
## args: ui_shots 의 것(layout, input, notch, zones, here) + board({땅: 칸 수}, 나머지는 첫 땅) + who(불청객 id. 없으면 오기 전의 소식)
##       + fixed(참이면 걷어 낸 뒤의 알림) + days(들어온 지 며칠) + was(들어온 날의 땅. board 는 지금의 땅)
##       + try(참이면 불청객 해 보기를 띄움)
##       + morning("left" 땅이 바뀌어 떠난 아침, "back" 걷어 낸 뒤 다시 온 아침)

const UI_SHOTS := "res://ui/dev/ui_shots.gd"


func shot_setup(main: Node, scene: Dictionary) -> void:
	await (load(UI_SHOTS) as GDScript).new().call("shot_setup", main, scene)
	var a: Dictionary = scene.get("args", {})
	var tree := main.get_tree()
	var game: Node = tree.root.get_node("Game")
	var ui: GameUi = main.get_node("UI")
	var zid := str(game.state.zone)
	var Z: Dictionary = game.state.z[zid]
	Z.items = {}
	Z.guest = null
	Z.hardCame = true
	Z.intruder = {"id": str(a.who), "days": int(a.get("days", 1))} if a.has("who") else null
	game.state.day = 6
	game.state.money = 40
	Z.erase("intr")   # 앞 장면이 남긴 것
	_fill(Z, a.get("was", a.board))
	var stay: IntruderStay = game.sim.intruder_stay
	if stay != null and Z.intruder != null:
		stay.arrived(zid, Z, game.sim.rules.counts(zid))
		if str(a.get("morning", "")) == "back":
			stay.fixed(zid, Z, game.sim.rules.counts(zid), game.sim._day_no() - int(stay.D.back), [])
			Z.intruder = null
	_fill(Z, a.board)
	if stay != null and a.has("morning"):
		stay.morning(zid, Z, game.sim.rules.counts(zid), game.sim._day_no())
	game.state.today.news = game.sim.make_news()
	ui.state.news_idx = 0
	ui.state.news_open = not a.has("who") or a.has("morning")
	ui.state.ai_open = false
	ui.toasts.drop_kind("morning")
	Bus.land.emit(zid, PackedStringArray(), true)
	Bus.actors.emit()
	ui.refresh()
	if bool(a.get("try", false)):
		ui.lessons.begin("intruder", true)
	if bool(a.get("fixed", false)):
		ui.news._fix()
	for i in 6:
		await tree.process_frame


## 같은 땅이 한데 모이게 줄마다 채움
func _fill(Z: Dictionary, board: Dictionary) -> void:
	var list := []
	for t in board:
		for i in int(board[t]):
			list.append(t)
	var keys: Array = Z.tiles.keys()
	keys.sort_custom(func(x, y): return Hex.parse(x).x * 100 + Hex.parse(x).y < Hex.parse(y).x * 100 + Hex.parse(y).y)
	for i in keys.size():
		Z.tiles[keys[i]] = list[mini(i, list.size() - 1)]
