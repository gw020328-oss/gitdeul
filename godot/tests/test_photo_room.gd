extends TestCase
## 집의 사진 벽(G13)이 관찰 사진(G10)을 진짜로 읽는지: 사진을 찍어 오늘의 후보로 보이고, 그림이 읽히고, 벽에 걸어 저장되고,
## 사진첩에서 밀려나도 벽의 그림이 남음. 가짜 사진 길은 쓰지 않음(RoomPhotos 가 photo/ 를 이름으로 불러 씀).

var main: Node
var room: RoomRoot


func _boot() -> void:
	main = add_node((load("res://main.tscn") as PackedScene).instantiate())
	await frames(2)
	Game.new_game("", "")
	Game.state.tut = {"done": true, "step": 0}
	Game.set_mode(Game.MODE_WALK)
	await frames(2)
	room = main.get_node("Room") as RoomRoot
	room.fade_sec = 0.0
	RoomPhotos.set_source(null)
	PhotoAlbum.use_scratch_dir("test_photos")
	PhotoAlbum.forget()


func _done() -> void:
	PhotoAlbum.reset_dir()
	Game.set_mode(Game.MODE_TEND)


func _res(sp: String, st: int, slot: int, q: float) -> Dictionary:
	return {"sp": sp, "scene": PhotoScenes.scene(sp, slot) if slot > 0 else null, "st": st, "q": q}


func _img(c: Color) -> Image:
	var im := Image.create(432, 288, false, Image.FORMAT_RGB8)
	im.fill(c)
	return im


func test_벽이_오늘의_사진과_그림을_읽음() -> bool:
	await _boot()
	eq(RoomPhotos.today(tree).size(), 0, "찍기 전에는 후보가 없음")
	PhotoAlbum.keep(_res("crane", 3, 3, 2.0), _img(Color(0.8, 0.3, 0.2)))
	var c := RoomPhotos.today(tree)
	eq(c.size(), 1, "찍으면 후보가 하나")
	eq(String(c[0].sp), "crane", "종")
	eq(int(c[0].st), 3, "별")
	var tex := RoomPhotos.texture(tree, String(c[0].id))
	ok(tex != null and tex.get_width() == 432, "그림이 읽힘")
	eq(RoomPhotos.scene_name("crane", "3"), "춤", "장면 이름(벽은 칸을 글로 넘김)")
	eq(String(c[0].sc), "3", "벽이 받는 칸은 글")
	eq(RoomPhotos.scene_name("crane", String(c[0].sc)), "춤", "기록의 칸으로")
	eq(RoomPhotos.scene_name("crane", ""), "", "칸이 없으면 빈 이름")
	eq(PhotoScenes.name_of("crane", 0), "그 밖", "정수 0")
	_done()
	return true


func test_벽에_걸면_저장되고_그림이_남음() -> bool:
	await _boot()
	PhotoAlbum.keep(_res("crane", 3, 3, 2.0), _img(Color(0.8, 0.3, 0.2)))
	var cand: Dictionary = RoomPhotos.today(tree)[0]
	ok(room.hang(cand), "걸림")
	var w := RoomRules.wall(Game.state)
	eq(String(w[0].id), String(cand.id), "벽에 id 가 저장됨")
	eq(int(w[0].st), 3, "별")
	# 사진첩의 같은 칸을 더 좋은 사진이 밀어내고 날이 바뀌어도 벽의 그림은 남음
	PhotoAlbum.keep(_res("crane", 3, 3, 9.0), _img(Color(0.2, 0.5, 0.8)))
	Game.state.day = int(Game.state.day) + 1
	PhotoAlbum.purge()
	PhotoAlbum.forget()
	ok(PhotoAlbum.has_image(String(cand.id)), "벽의 사진 파일이 지워지지 않음")
	var tex := RoomPhotos.texture(tree, String(cand.id))
	ok(tex != null, "벽의 카드가 그림을 읽음")
	# 벽에서 내리고 purge 하면 그림이 지워짐
	w[0] = null
	PhotoAlbum.purge()
	PhotoAlbum.forget()
	ok(not PhotoAlbum.has_image(String(cand.id)), "내린 사진의 그림은 치워짐")
	_done()
	return true
