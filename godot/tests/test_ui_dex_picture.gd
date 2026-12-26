extends TestCase
## 도감의 그림 칸(3차 회의 나영 "실루엣이 채워지는 도감", 규원: 내 사진을 거는 것을 뜻 있는 일로).
## 못 본 이웃은 실루엣, 들르면 흐린 윤곽, 머물면 빛깔. 내가 찍은 사진이 있으면 그 사진.

var game: Node
var main: Node
var ui: GameUi
var _size0: Vector2i


func _pic() -> Control:
	return ui.dex.find_child("Picture", true, false)


func test_실루엣에서_빛깔로_그리고_내_사진() -> bool:
	_size0 = tree.root.size
	game = tree.root.get_node("Game")
	UiLayout.override_kind = UiLayout.PHONE
	main = add_node((load("res://main.tscn") as PackedScene).instantiate())
	ui = main.get_node("UI")
	await frames(2)
	ui.intro.start_new("누리", "")
	ui.tutorial.finish(true)
	PhotoAlbum.use_scratch_dir("test_dex_picture")
	PhotoAlbum.forget()
	tree.root.size = Vector2i(1200, 540)
	ui.relayout()
	await frames(2)
	# 아직 못 본 이웃
	game.state.met.erase("swan")
	game.state.rec["swan"] = 0
	ui.dex.open_dex("swan")
	await frames(3)
	ok(_pic() != null and _pic().get_meta("look") == "silhouette", "못 본 이웃은 실루엣")
	ok(_pic().find_child("Portrait", true, false) is UiPortrait, "모형으로 그린 실루엣")
	ui.dex.close()
	# 한 번 적음(들름) 뒤 두 번(머묾)
	game.sim.ensure_here("field", "wfgoose")
	game.state.comfort["wfgoose"] = 999.0
	game.sim.record("wfgoose")
	ui.dex.open_dex("wfgoose")
	await frames(3)
	eq(_pic().get_meta("look"), "faint", "들르면 흐린 윤곽")
	ui.dex.close()
	game.state.today.recToday = {}
	game.sim.record("wfgoose")
	ui.dex.open_dex("wfgoose")
	await frames(3)
	eq(_pic().get_meta("look"), "color", "머물면 빛깔")
	ui.dex.close()
	# 내 사진
	var img := Image.create(432, 288, false, Image.FORMAT_RGB8)
	img.fill(Color(0.4, 0.6, 0.5))
	PhotoAlbum.keep({"sp": "wfgoose", "scene": PhotoScenes.scene("wfgoose", 1), "st": 2, "q": 1.0}, img)
	ui.dex.open_dex("wfgoose")
	await frames(3)
	eq(_pic().get_meta("look"), "photo", "내 사진이 있으면 그 사진")
	var tr: TextureRect = _pic().find_child("MyPhoto", true, false)
	ok(tr != null and tr.texture != null and tr.texture.get_width() == 432, "사진 그림")
	ok(_pic().get_global_rect().size.y < float(tree.root.size.y) * 0.6, "그림 칸이 창을 다 차지하지 않음 " + str(_pic().get_global_rect()))
	ui.dex.close()
	PhotoAlbum.reset_dir()
	UiLayout.override_kind = ""
	tree.root.size = _size0
	main.queue_free()
	await frames(2)
	return true
