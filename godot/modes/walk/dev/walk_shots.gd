extends SceneTree
## 걷는 화면의 그림 찍기(G4). 창을 띄워야 함(--headless 는 그리지 않음).
##   godot --path godot --resolution 1200x540 --disable-vsync --script res://modes/walk/dev/walk_shots.gd -- --shot=phone_tap --out=/어디/그림.png
## shot: phone_tap(누른 곳으로 걷기), phone_sticks(막대), phone_binoc(쌍안경), pc_walk, pc_hide(탐조대 안), pc_switch(화면 오가기 반쯤)
## --script 로 도는 스크립트는 자동 로드(Game, Bus)보다 먼저 읽혀서, 일은 walk_shots_run.gd 가 나중에 불려 와서 함


func _initialize() -> void:
	create_timer(60.0).timeout.connect(func(): printerr("시간 넘음"); quit(2))
	await process_frame
	var n: Node = (load("res://modes/walk/dev/walk_shots_run.gd") as GDScript).new()
	root.add_child(n)
	n.call("run")
