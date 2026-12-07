extends TestCase
## 사진첩 창(G10): 폰과 PC 틀에서 열림, 칸 상태, 큰 사진, 렌즈 끼우기와 사기, 도감으로 가기.
## 창은 ui.gd 가 만들어 줄 것이라, 시험은 같은 방법(setup)으로 직접 만들어 붙임.

var game: Node
var main: Node
var ui: GameUi
var album: UiAlbum
var _size0: Vector2i


func _boot(kind: String, size: Vector2i) -> void:
	game = tree.root.get_node("Game")
	_size0 = tree.root.size
	UiLayout.override_kind = kind
	main = add_node((load("res://main.tscn") as PackedScene).instantiate())
	ui = main.get_node("UI")
	await frames(2)
	game.new_game()
	game.set_mode(Game.MODE_TEND)
	tree.root.size = size
	PhotoAlbum.use_scratch_dir("test_photos")
	PhotoAlbum.forget()
	ui.relayout()
	await frames(2)
	album = UiAlbum.new()
	album.name = "Album"
	ui.root.add_child(album)
	album.setup(ui, ui.m, UiLayout.margins(ui.get_viewport()))


func _done() -> void:
	UiLayout.override_kind = ""
	tree.root.size = _size0
	game.sim.paused = false
	PhotoAlbum.reset_dir()


func _res(sp: String, st: int, slot: int, q: float = 1.0) -> Dictionary:
	var scene: Variant = PhotoScenes.scene(sp, slot) if slot > 0 else null
	return {"sp": sp, "scene": scene, "st": st, "q": q}


func _img() -> Image:
	var im := Image.create(432, 288, false, Image.FORMAT_RGB8)
	im.fill(Color(0.4, 0.6, 0.5))
	return im


func _texts(n: Node) -> PackedStringArray:
	var out := PackedStringArray()
	for c in n.find_children("*", "Label", true, false):
		out.append(UiKit.plain((c as Label).text))
	for c in n.find_children("*", "Button", true, false):
		out.append(UiKit.plain((c as Button).text))
	return out


func test_빈_사진첩이_열리고_칸이_보임() -> bool:
	await _boot(UiLayout.PHONE, Vector2i(1200, 540))
	album.open()
	await frames(2)
	ok(album.visible, "열림")
	ok(game.sim.paused, "열려 있는 동안 시간이 멈춤")
	var t := _texts(album)
	ok("사진첩" in t, "제목")
	ok(("찍은 장면 0 / %d" % PhotoAlbum.total()) in t, "찍은 장면 수")
	ok(album.find_children("Slot_crane_*", "Button", true, false).size() == 3, "두루미의 세 칸")
	ok("기본 렌즈 1배" in t, "기본 렌즈")
	ok(album.find_child("Buy_tele", true, false) != null, "망원 렌즈 사기 단추")
	album.close()
	_done()
	return true


func test_찍은_사진이_칸에_들어가고_누르면_큰_사진() -> bool:
	await _boot(UiLayout.PHONE, Vector2i(1200, 540))
	var out := PhotoAlbum.keep(_res("crane", 3, 3, 2.0), _img())
	ok(not out.is_empty(), "사진첩에 넣음")
	album.open()
	await frames(2)
	ok(("찍은 장면 1 / %d" % PhotoAlbum.total()) in _texts(album), "수가 늘음")
	var slot: Button = album.find_child("Slot_crane_3", true, false)
	ok(slot != null and not slot.disabled, "찍은 칸은 누를 수 있음")
	var empty: Button = album.find_child("Slot_crane_1", true, false)
	ok(empty != null and empty.disabled, "안 찍은 칸은 누를 수 없음")
	var tr: Array = slot.find_children("*", "TextureRect", true, false).filter(func(x): return (x as TextureRect).texture != null and (x as TextureRect).texture.get_width() == 432)
	ok(tr.size() == 1, "칸에 사진 그림이 있음")
	slot.pressed.emit()
	await frames(2)
	ok(album.find_child("BigPhoto", true, false) != null, "큰 사진")
	ok(Array(_texts(album)).any(func(t: String) -> bool: return t.contains("도감 표지")), "표지 표시")
	(album.find_child("Back", true, false) as Button).pressed.emit()
	await frames(2)
	ok(album.find_child("Cards", true, false) != null, "목록으로 돌아옴")
	album.close()
	_done()
	return true


func test_렌즈를_사고_끼움() -> bool:
	await _boot(UiLayout.PC, Vector2i(1920, 1080))
	game.state.money = 1000.0
	album.open()
	await frames(2)
	var buy: Button = album.find_child("Buy_tele", true, false)
	ok(buy != null, "사기 단추")
	var cost := float(PhotoCfg.lens("tele").cost)
	buy.pressed.emit()
	await frames(2)
	ok(PhotoLens.has("tele"), "망원을 가짐")
	eq(PhotoLens.cur_id(), "tele", "산 렌즈를 끼움")
	near(float(game.state.money), 1000.0 - cost, 1e-6, "돈이 나감")
	var use: Button = album.find_child("Use_base", true, false)
	ok(use != null, "기본을 끼우는 단추")
	use.pressed.emit()
	await frames(2)
	eq(PhotoLens.cur_id(), "base", "끼움")
	album.close()
	_done()
	return true


func test_돈이_모자라면_못_삼() -> bool:
	await _boot(UiLayout.PC, Vector2i(1920, 1080))
	game.state.money = 0.0
	album.open()
	await frames(2)
	(album.find_child("Buy_tele", true, false) as Button).pressed.emit()
	await frames(2)
	ok(not PhotoLens.has("tele"), "못 삼")
	near(float(game.state.money), 0.0, 1e-6, "돈 그대로")
	album.close()
	_done()
	return true
