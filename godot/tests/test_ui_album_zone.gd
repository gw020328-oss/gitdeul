extends TestCase
## 사진첩은 열 때 지금 구역을 보임(3차 회의 나영 "사진을 찍어도 사진첩에 안 뜸").
## 앞서 다른 구역 갈래를 골라 두면 다시 열어도 그 갈래에 머물러, 지금 구역에서 방금 찍은 사진이 안 보였음.

var game: Node
var main: Node
var ui: GameUi
var _release0
var _size0: Vector2i


func test_사진첩은_열_때_지금_구역() -> bool:
	_size0 = tree.root.size
	game = tree.root.get_node("Game")
	_release0 = game.release
	var r := Release.all_open()
	game.release = r
	game.sim.release = r
	UiLayout.override_kind = UiLayout.PHONE
	main = add_node((load("res://main.tscn") as PackedScene).instantiate())
	ui = main.get_node("UI")
	await frames(2)
	ui.intro.start_new("누리", "")
	ui.tutorial.finish(true)
	for zid in Release.ALL_ZONES:
		game.state.z[zid].open = true
		game.state.flags["opened_" + zid] = true
	PhotoAlbum.use_scratch_dir("test_album_zone")
	PhotoAlbum.forget()
	tree.root.size = Vector2i(1200, 540)
	ui.relayout()
	await frames(2)
	# 들녘에서 사진첩을 열고 들녘 갈래를 누름
	ui.open_album()
	await frames(2)
	(ui.album.find_child("ZoneTab_field", true, false) as Button).pressed.emit()
	await frames(2)
	ui.album.close()
	# 냇가로 가서 원앙을 찍음
	game.sim.set_zone("stream")
	var img := Image.create(432, 288, false, Image.FORMAT_RGB8)
	img.fill(Color(0.4, 0.6, 0.5))
	ok(not PhotoAlbum.keep({"sp": "mandarin", "scene": PhotoScenes.scene("mandarin", 1), "st": 2, "q": 1.0}, img).is_empty(), "사진첩에 넣음")
	ui.open_album()
	await frames(2)
	eq(ui.album._zid(), "stream", "다시 열면 지금 구역")
	var slot: Button = ui.album.find_child("Slot_mandarin_1", true, false)
	ok(slot != null and not slot.disabled, "방금 찍은 원앙 사진의 칸이 보임")
	# 창을 연 채 화면 틀을 다시 지으면 고른 갈래를 지킴
	(ui.album.find_child("ZoneTab_field", true, false) as Button).pressed.emit()
	await frames(2)
	ui.relayout()
	await frames(2)
	eq(ui.album._zid(), "field", "다시 지어도 고른 갈래")
	ui.album.close()
	PhotoAlbum.reset_dir()
	UiLayout.override_kind = ""
	tree.root.size = _size0
	game.release = _release0
	game.sim.release = _release0
	game.sim.set_zone("field")
	main.queue_free()
	await frames(2)
	return true
