extends RefCounted
## 오프닝 넷째 컷(계절이 넘어감)에 쓰는 구역 그림을 찍는 차림. tools/shots/sets.json 의 opening_still 묶음이 "setup"으로 부름.
## 걷는 화면의 이웃 찍기(actors/dev/walk_shots.gd)로 그 구역의 이웃 한 마리 앞에 서고, 1인칭 눈높이로 바꾸고, 화면 글을 숨김.
## 찍은 그림은 줄여서 ui/opening/stills/<구역>.webp 로 둠(ui/opening/README.md). 오프닝은 구역을 다시 짓지 않고 이 그림을 씀(땅 짓기가 맥에서도 0.6~1.8초 멈춤)

const WalkShots := preload("res://actors/dev/walk_shots.gd")


func shot_setup(main: Node, scene: Dictionary) -> void:
	# 흔적부터 만나는 이웃(수달, 산양 등)은 도감에 적은 뒤에야 모습이 보임
	var game: Node = main.get_tree().root.get_node("Game")
	if not Num.truthy(game.state.get("started")):
		game.new_game("지킴이", "보호구역")
	var sp := str(scene.get("args", {}).get("sp", ""))
	if sp != "":
		game.state.rec[sp] = maxi(1, int(game.state.rec.get(sp, 0)))
		game.state.seen[sp] = true
	await WalkShots.new().shot_setup(main, scene)
	var w = main.get_node("Modes/Walk")
	w.set_third("")
	w.pitch = float(scene.get("args", {}).get("pitch", 0.02))
	w.step(0.0)
	(main.get_node("UI") as CanvasLayer).visible = false
	# 머리 위 표시(바라보는 이웃의 고리)도 숨김
	if w.hud != null and w.hud.root != null:
		w.hud.root.visible = false
