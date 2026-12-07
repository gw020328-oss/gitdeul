class_name RoomPhotos
extends RefCounted
## 사진 벽이 쓰는 사진을 읽는 길(G13). 관찰 사진(G10)이 사진을 읽는 길을 정하면 그쪽을 물림.
##
## 사진 길(source)이 줄 것 둘:
##   today() -> Array      오늘 찍은 사진 가운데 벽에 걸 후보(별 많은 차례, 많아야 house.today 장). 한 장은 {id, sp, sc, st}
##                         id 는 사진 그림의 이름(user://photos/<id>.webp), sp 종 id, sc 장면 id, st 별 0~3
##   texture(id) -> Texture2D   그 사진의 그림. 없으면 null(벽에는 회색 카드로 보임)
## 길은 노드(그룹 "photo_source"에 넣음)이거나 RefCounted 이거나 같은 두 함수를 가진 것이면 됨.
##
## 길을 찾는 차례: 시험이 set_source 로 넣은 것 > 그룹 "photo_source"의 첫 노드 > 없음(빈 벽, "오늘 찍은 사진이 없어요").
## 가짜 사진(FakePhotos)은 시험과 그림 찍기에서만 씀. 게임에서는 절대 저절로 나오지 않음(사진이 없으면 없는 대로 보임).

const GROUP := "photo_source"

static var _override: Object = null
static var _album: Album = null


## 시험과 그림 찍기가 길을 바꿔 끼움. null 이면 되돌림
static func set_source(src: Object) -> void:
	_override = src


static func source(tree: SceneTree) -> Object:
	if _override != null and is_instance_valid(_override):
		return _override
	if tree != null:
		for n in tree.get_nodes_in_group(GROUP):
			if n.has_method("today") and n.has_method("texture"):
				return n
	# G10 의 사진첩(photo/photo_album.gd)이 들어와 있으면 그것을 씀. 없으면 빈 벽
	if _album == null:
		_album = Album.make()
	return _album if _album.ready else null


## 오늘 찍은 후보. 길이 없으면 빈 배열
static func today(tree: SceneTree) -> Array:
	var s := source(tree)
	if s == null:
		return []
	var r: Variant = s.call("today")
	return r if r is Array else []


## 사진 그림. 길이 없거나 그림이 없으면 null
static func texture(tree: SceneTree, id: String) -> Texture2D:
	var s := source(tree)
	if s == null:
		return null
	var t: Variant = s.call("texture", id)
	return t if t is Texture2D else null


## 사진 한 장이 장면 이름을 가졌는가에 쓰는 이름 풀이(걸었다는 알림 글에 씀). 모르면 ""
static func scene_name(sp: String, sc: String) -> String:
	if sc == "":
		return ""
	# 장면 이름은 관찰 사진(G10)이 정함. 길이 scene_name(sp, sc)을 주면 그것을 씀
	var s := source(Engine.get_main_loop() as SceneTree)
	if s != null and s.has_method("scene_name"):
		return String(s.call("scene_name", sp, sc))
	return ""


## 종 이름. 모르면 id 그대로
static func species_name(sp: String) -> String:
	if Game.content != null and Game.content.sp.has(sp):
		return String(Game.content.sp[sp].name)
	return sp


# ---------------------------------------------------------------- G10 사진첩

## 관찰 사진(G10)의 static 함수 PhotoAlbum.today(), PhotoAlbum.texture(id), PhotoScenes.name_of(sp, sc)를 이름으로만 부름
## (그 파일이 없는 가지에서도 이 방이 구문 오류 없이 돌도록). 약속은 godot/photo/README.md "사진을 읽는 길"
class Album:
	extends RefCounted
	const ALBUM := "res://photo/photo_album.gd"
	const SCENES := "res://photo/photo_scenes.gd"
	var ready := false
	var album: Script
	var scenes: Script

	static func make() -> Album:
		var a := Album.new()
		if ResourceLoader.exists(ALBUM):
			a.album = load(ALBUM) as Script
			a.ready = a.album != null
		if ResourceLoader.exists(SCENES):
			a.scenes = load(SCENES) as Script
		return a

	func today() -> Array:
		var r: Variant = album.call("today")
		return r if r is Array else []

	func texture(id: String) -> Texture2D:
		var t: Variant = album.call("texture", id)
		return t if t is Texture2D else null

	func scene_name(sp: String, sc: String) -> String:
		if scenes == null:
			return ""
		return String(scenes.call("name_of", sp, sc))


# ---------------------------------------------------------------- 가짜 사진

## 시험과 그림 찍기에서 쓰는 가짜 사진 길. 무늬가 아니라 하늘, 땅, 새 덩이로 그린 작은 그림을 줌
class FakePhotos:
	extends RefCounted
	var list: Array = []
	var _tex := {}

	## n 장의 가짜 오늘 사진(모양은 PhotoAlbum.today()와 같음: sc 는 "1"~"3" 글, 장면이 없으면 ""). 종은 들녘의 일곱 종 가운데서 돌려 씀
	func _init(n: int = 6) -> void:
		var sps := ["crane", "swan", "stork", "kestrel", "beangoose", "wfgoose", "mallard"]
		for i in n:
			list.append({"id": "fake_%d" % i, "sp": sps[i % sps.size()], "sc": ["1", "2", "3", ""][i % 4], "st": 1 + (i % 3)})

	func today() -> Array:
		return list.duplicate(true)

	func texture(id: String) -> Texture2D:
		if _tex.has(id):
			return _tex[id]
		var i := int(id.trim_prefix("fake_"))
		var w := 216
		var h := 144
		var img := Image.create(w, h, false, Image.FORMAT_RGB8)
		var sky_a := Color.from_hsv(fmod(0.56 + 0.04 * i, 1.0), 0.28, 0.95)
		var sky_b := Color.from_hsv(fmod(0.08 + 0.03 * i, 1.0), 0.22, 0.98)
		var snow := Color(0.9, 0.92, 0.96).darkened(0.03 * (i % 3))
		var horizon := int(h * (0.55 + 0.03 * (i % 4)))
		for y in h:
			for x in w:
				var c := sky_a.lerp(sky_b, float(y) / float(horizon)) if y < horizon else snow.darkened(0.12 * float(y - horizon) / float(h - horizon))
				img.set_pixel(x, y, c)
		# 새 한 마리: 몸 덩이, 목, 머리
		var bx := int(w * (0.3 + 0.1 * (i % 5)))
		var by := horizon - 10
		var body := Color(0.96, 0.96, 0.94) if i % 2 == 0 else Color(0.35, 0.3, 0.28)
		for y in range(by - 14, by + 14):
			for x in range(bx - 22, bx + 22):
				var d := Vector2(float(x - bx) / 22.0, float(y - by) / 14.0).length()
				if d <= 1.0 and x >= 0 and x < w and y >= 0 and y < h:
					img.set_pixel(x, y, body)
		for y in range(by - 34, by - 8):
			for x in range(bx + 10, bx + 16):
				if x < w and y >= 0:
					img.set_pixel(x, y, body)
		for y in range(by - 40, by - 32):
			for x in range(bx + 9, bx + 21):
				if x < w and y >= 0:
					img.set_pixel(x, y, Color(0.8, 0.25, 0.2) if i % 2 == 0 else body)
		var t := ImageTexture.create_from_image(img)
		_tex[id] = t
		return t


static func fake(n: int = 6) -> FakePhotos:
	return FakePhotos.new(n)
