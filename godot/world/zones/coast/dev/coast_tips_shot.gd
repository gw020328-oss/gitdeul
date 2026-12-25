extends RefCounted
## 찍기 도구의 바닷가 해 보기 장면. zone_view.gd 로 바닷가 화면을 차린 뒤 args.tip 의 안내를 한 번 띄움
## args.tip: 해 보기의 열쇠. "tide"(물때 보기) 또는 "intruder"(영국갯끈풀이 들어온 날의 불청객)

const ZONE_VIEW := "res://tools/shots/zone_view.gd"


func shot_setup(main: Node, scene: Dictionary) -> void:
	await (load(ZONE_VIEW) as GDScript).new().call("shot_setup", main, scene)
	var tree := main.get_tree()
	var game: Node = tree.root.get_node("Game")
	var ui: GameUi = main.get_node("UI")
	var tip := str(scene.get("args", {}).get("tip", "tide"))
	if tip == "intruder":
		game.state.z["coast"].intruder = {"id": "spartina", "days": 0}
		ui.relayout()
	ui.lessons.begin(tip, true)
	ui.tutorial.frame(0.6)
	for i in 6:
		await tree.process_frame
