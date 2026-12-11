extends TestCase
## 구역 전경 사진(GD-46): 화면 없는 실행에서는 찍지 않고, 그림 파일이 없어도 지도 카드는 납작한 판 그림으로 뜸


func test_화면_없으면_건너뛰고_없어도_돎() -> bool:
	ZoneShot.cache.clear()
	if FileAccess.file_exists(ZoneShot.path("field")):
		DirAccess.remove_absolute(ZoneShot.path("field"))
	var main = add_node((load("res://main.tscn") as PackedScene).instantiate())
	await frames(2)
	Game.new_game("", "")
	Game.state.tut = {"done": true, "step": 0}
	var ui: GameUi = tree.get_first_node_in_group("game_ui")
	ok(not ZoneShot.can_shoot(ui), "화면 없는 실행에서는 찍지 않음")
	eq(ZoneShot.texture("field"), null, "그림 파일이 없으면 없음")
	ui.open_map()
	await frames(3)
	ok(ui.map.visible, "그림 없이도 지도가 뜸")
	ok(not ZoneShot.busy, "찍는 중이 아님")
	ok(not FileAccess.file_exists(ZoneShot.path("field")), "파일을 만들지 않음")
	ui.map.close()
	Game.sim.paused = false
	main.queue_free()
	await frames(2)
	return true
