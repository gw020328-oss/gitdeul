extends RefCounted
## 찍기 도구의 바닷가 처음 안내 장면. zone_view.gd 로 바닷가 화면을 차린 뒤 args.tip 의 안내를 한 번 띄움
## args.tip: "coast_intro"(하는 법 네 줄) 또는 "intruder_spartina"(영국갯끈풀이 처음 뜸)

const ZONE_VIEW := "res://tools/shots/zone_view.gd"


func shot_setup(main: Node, scene: Dictionary) -> void:
	await (load(ZONE_VIEW) as GDScript).new().call("shot_setup", main, scene)
	var tree := main.get_tree()
	var game: Node = tree.root.get_node("Game")
	var ui: GameUi = main.get_node("UI")
	var tip := str(scene.get("args", {}).get("tip", "coast_intro"))
	for k in ["news", "trash", "trace", "guest", "intruder", "care", "watergate", "stay", "settled", "coast_intro", "intruder_spartina"]:
		game.state.seen[k] = 1
	game.state.seen.erase(tip)
	if tip == "intruder_spartina":
		game.state.z["coast"].intruder = {"id": "spartina", "days": 0}
		ui.relayout()
	ui.tutorial.say("")
	ui.tutorial.frame(0.6)
	for i in 6:
		await tree.process_frame
