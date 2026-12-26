extends TestCase
## 창을 다시 지을 때 굴림 자리(GD-46, 3차 회의 영현 "도감 아래 클릭할때 잘리는 부분").
## 도감 아래쪽의 "자세히"를 누르면 창을 다시 지으면서 굴림이 맨 위로 돌아가, 누른 칸과 펼친 글이 화면 밖으로 나갔음.
## 열린 채 다시 지으면 굴림 자리를 지키고, 펼친 칸은 아래 끝까지 보이게 굴림. 새로 열면 맨 위부터.

var main: Node
var ui: GameUi
var _size0: Vector2i


func _boot() -> void:
	_size0 = tree.root.size
	UiLayout.override_kind = UiLayout.PHONE
	main = add_node((load("res://main.tscn") as PackedScene).instantiate())
	ui = main.get_node("UI")
	await frames(2)
	ui.intro.start_new("누리", "")
	ui.tutorial.finish(true)
	Game._set_input_kind(Game.INPUT_TOUCH)
	tree.root.size = Vector2i(1200, 540)
	ui.relayout()
	await frames(2)


func _done() -> void:
	UiLayout.override_kind = ""
	tree.root.size = _size0
	main.queue_free()
	await frames(2)


func test_도감_아래의_자세히를_누르면_그_칸이_보임() -> bool:
	await _boot()
	while float(Game.state.rec.get("wfgoose", 0)) < 2:
		Game.sim.record("wfgoose")
	ui.dex.open_dex("wfgoose")
	await frames(3)
	ui.dex.scroll.scroll_vertical = 100000
	await frames(2)
	var before: int = ui.dex.scroll.scroll_vertical
	ok(before > 0, "도감이 넘쳐 아래로 굴림 " + str(before))
	var mo: Button = ui.dex.find_child("More2", true, false)
	ok(mo != null and mo.get_global_rect().intersects(ui.dex.scroll.get_global_rect()), "아래쪽 머묾 칸의 자세히가 보임")
	mo.pressed.emit()
	await frames(6)
	var sc: ScrollContainer = ui.dex.scroll
	ok(sc.scroll_vertical >= before, "다시 지어도 굴림이 맨 위로 돌아가지 않음 " + str(sc.scroll_vertical) + " >= " + str(before))
	var cell: Control = ui.dex.find_child("Stage2", true, false)
	var sr := sc.get_global_rect().grow(1.0)
	ok(cell != null and sr.encloses(cell.get_global_rect()), "펼친 머묾 칸이 굴림 칸 안에 다 보임 " + (str(cell.get_global_rect()) if cell != null else "") + " / " + str(sr))
	var more2: Button = ui.dex.find_child("More2", true, false)
	eq(more2.text, "접기", "펼쳐짐")
	# 닫고 다시 열면 맨 위부터
	ui.dex.close()
	await frames(2)
	ui.dex.open_dex("wfgoose")
	await frames(4)
	eq(ui.dex.scroll.scroll_vertical, 0, "새로 열면 맨 위부터")
	ui.dex.close()
	await _done()
	return true
