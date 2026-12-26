extends TestCase
## 한 해의 변화(GD-46): 처음 연 날의 판을 한 번 남기고, 한 해 결산에 처음과 지금을 나란히 보임. 옛 저장에는 처음 모습이 없음


func test_처음_모습을_한_번_남김() -> bool:
	Game.new_game("", "")
	var start: Dictionary = Game.state.z.field.tiles.duplicate()
	eq(Game.first_board("field").tiles, start, "새 판의 처음 모습")
	var k: String = start.keys().filter(func(x): return start[x] == "paddy")[0]
	Game.state.money = 500.0
	ok(Game.sim.apply("field", k, {"t": "tile", "id": "marsh"}).get("ok", false), "칸을 바꿈")
	eq(Game.first_board("field").tiles[k], "paddy", "칸을 바꿔도 처음 모습은 그대로")
	Game._keep_first()
	eq(Game.first_board("field").tiles[k], "paddy", "다시 불러도 덮어쓰지 않음")
	# 저장했다 읽어도 그대로
	var text: String = Game.store.export_text()
	ok(Game.store.import_text(text), "읽힘")
	eq(Game.first_board("field").tiles, start, "저장을 거쳐도 그대로")
	return true


func test_옛_저장은_열린_구역만_비움() -> bool:
	Game.new_game("", "")
	Game.state.erase("first")
	ok(Game.store.import_text(Game.store.export_text()), "처음 모습이 없는 저장도 읽힘")
	ok(Game.first_board("field").is_empty(), "없으면 빈 것")
	Game._keep_first()
	ok(Game.first_board("field").is_empty(), "이미 열린 들녘은 지어내지 않음")
	eq(Game.first_board("stream").tiles, Game.state.z.stream.tiles, "안 열린 구역은 지금 판이 처음 모습")
	return true


func test_결산에_나란히() -> bool:
	var main = add_node((load("res://main.tscn") as PackedScene).instantiate())
	await frames(2)
	Game.new_game("", "")
	Game.state.tut = {"done": true, "step": 0}
	var ui: GameUi = tree.get_first_node_in_group("game_ui")
	ui.year_end.show_summary(Game.sim.year_summary())
	await frames(3)
	ok(ui.year_end.find_child("Art_first", true, false) != null, "처음")
	ok(ui.year_end.find_child("Art_now", true, false) != null, "지금")
	ok(not ZoneShot.busy, "화면 없는 실행에서는 찍지 않음")
	ui.year_end.close()
	Game.state.first.erase("field")
	ui.year_end.show_summary(Game.sim.year_summary())
	await frames(3)
	ok(ui.year_end.find_child("Art_first", true, false) == null, "처음 그림 없음")
	ok(ui.year_end.find_child("NoFirst", true, false) != null, "처음 모습이 없어요")
	ok(ui.year_end.find_child("Art_now", true, false) != null, "지금은 보임")
	ui.year_end.close()
	Game.sim.paused = false
	main.queue_free()
	await frames(2)
	return true
