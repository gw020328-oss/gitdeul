extends "res://ui/dev/ui_shots.gd"
## "이렇게 하면 찾아와요" 카드의 그림 찍기 차림(GD-46). tools/shots/sets.json 의 dexcard 묶음이 "setup"으로 부름.
## 화면 틀의 도감 찍기(ui_shots.gd 의 screen: "dex")를 그대로 쓰고, 하나만 더함:
##   args.dex_met 이 false 면 그 이웃(dex_sp)을 만난 적 없게 지우고 도감을 다시 지음(실루엣과 카드를 봄)


func shot_setup(main: Node, scene: Dictionary) -> void:
	await super.shot_setup(main, scene)                 # 도감을 열고 dex_sp 를 두 단계까지 적은 데까지
	var a: Dictionary = scene.get("args", {})
	if bool(a.get("dex_met", true)):                     # 만난 이웃이면 할 일 없음
		return
	var game: Node = main.get_tree().root.get_node("Game")
	var sp := str(a.get("dex_sp", "wfgoose"))
	game.state.met.erase(sp)                             # 만난 적 없음
	game.state.rec[sp] = 0                               # 도감에 적은 단계도 없음
	game.state.recInfo.erase(sp)                         # 단계마다 적은 글도 없음
	var ui: GameUi = main.get_node("UI")
	ui.dex.rebuild()                                     # 도감을 다시 지음
	await main.get_tree().process_frame
