extends TestCase
## 사진첩의 자료와 그림 저장(G10): 칸마다 가장 좋은 한 장, 표지, 오늘의 후보, 렌즈, 쓰지 않는 그림 치우기.
## 그림은 user://test_photos 에 쓰고 끝에 지움.

const DIR := "user://test_photos"


func _begin() -> void:
	Game.new_game("", "")
	PhotoAlbum.dir = DIR
	PhotoAlbum.forget()
	_clean()


func _end() -> void:
	_clean()
	PhotoAlbum.forget()
	PhotoAlbum.dir = "user://photos"


func _clean() -> void:
	var d := DirAccess.open(DIR)
	if d != null:
		for f in d.get_files():
			d.remove(f)
	DirAccess.remove_absolute(DIR)


func _img(shade: float = 0.5) -> Image:
	var im := Image.create(432, 288, false, Image.FORMAT_RGB8)
	im.fill(Color(shade, 0.4, 0.3))
	return im


func _res(sp: String, slot: int, st: int, q: float) -> Dictionary:
	var scene: Variant = PhotoScenes.scene(sp, slot) if slot > 0 else null
	return {"sp": sp, "scene": scene, "st": st, "q": q}


func test_처음_찍은_사진은_첫_사진이고_그림이_남음() -> bool:
	_begin()
	var out := PhotoAlbum.keep(_res("crane", 1, 2, 1.5), _img())
	ok(not out.is_empty(), "사진첩에 들어감")
	eq(int(out.slot), 1, "들름 칸")
	ok(bool(out.first), "그 종의 첫 사진")
	ok(not bool(out.cover), "첫 사진은 표지가 바뀌었다고 하지 않음")
	var rec: Dictionary = out.rec
	eq(int(rec.st), 2, "별 둘")
	eq(int(rec.sc), 1, "장면 칸")
	eq(String(rec.lens), "base", "기본 렌즈로 찍음")
	eq(int(rec.y), 1, "해")
	ok(PhotoAlbum.has_image(String(rec.id)), "그림이 있음")
	ok(FileAccess.file_exists(DIR + "/" + String(rec.id) + ".webp"), "파일이 user:// 아래에 있음")
	var t := PhotoAlbum.texture(String(rec.id))
	ok(t != null, "그림을 화면에 놓을 꼴로 읽음")
	if t != null:
		eq(t.get_size(), Vector2(432, 288), "432x288")
	eq(PhotoAlbum.at("crane", 1).id, rec.id, "칸에서 읽음")
	eq(PhotoAlbum.count(), 1, "찍은 장면 하나")
	_end()
	return true


func test_같은_칸에는_더_좋은_한_장만_남음() -> bool:
	_begin()
	var a := PhotoAlbum.keep(_res("crane", 1, 2, 1.5), _img())
	var b := PhotoAlbum.keep(_res("crane", 1, 1, 9.0), _img())
	ok(b.is_empty(), "별이 적으면 점수가 높아도 못 남김")
	var c := PhotoAlbum.keep(_res("crane", 1, 2, 1.2), _img())
	ok(c.is_empty(), "별이 같고 점수가 낮으면 못 남김")
	var d := PhotoAlbum.keep(_res("crane", 1, 2, 1.8), _img())
	ok(not d.is_empty(), "별이 같고 점수가 높으면 남김")
	var e := PhotoAlbum.keep(_res("crane", 1, 3, 0.1), _img())
	ok(not e.is_empty(), "별이 많으면 남김")
	ok(bool(e.cover), "첫 사진이 아니고 표지가 바뀜")
	ok(not bool(e.first), "첫 사진이 아님")
	eq(PhotoAlbum.at("crane", 1).id, e.rec.id, "칸에는 가장 좋은 것")
	eq(PhotoAlbum.count(), 1, "장면은 하나")
	ok(String(a.rec.id) != String(e.rec.id), "다른 사진")
	_end()
	return true


func test_장면_없는_사진은_모든_장면_사진보다_나을_때만() -> bool:
	_begin()
	PhotoAlbum.keep(_res("crane", 1, 2, 1.0), _img())
	PhotoAlbum.keep(_res("crane", 2, 3, 2.0), _img())
	var weak := PhotoAlbum.keep(_res("crane", 0, 2, 5.0), _img())
	ok(weak.is_empty(), "별 셋 장면 사진보다 못하면 못 남김")
	var strong := PhotoAlbum.keep(_res("crane", 0, 3, 3.0), _img())
	ok(not strong.is_empty(), "모든 장면 사진보다 나으면 남김")
	eq(int(strong.slot), 0, "그 밖 칸")
	var cov := PhotoAlbum.cover("crane")
	eq(String(cov.id), String(strong.rec.id), "그것이 표지")
	# 장면 사진이 그 밖 사진보다 낫게 되면 그 밖 사진은 사라짐
	var better_scene := PhotoAlbum.keep(_res("crane", 3, 3, 4.0), _img())
	ok(not better_scene.is_empty(), "셋째 칸")
	ok(PhotoAlbum.at("crane", 0).is_empty(), "그 밖 사진은 장면 사진에 밀려 사라짐")
	eq(PhotoAlbum.count(), 3, "장면 셋")
	_end()
	return true


func test_표지와_목록과_세기() -> bool:
	_begin()
	PhotoAlbum.keep(_res("crane", 1, 1, 0.5), _img())
	PhotoAlbum.keep(_res("crane", 3, 3, 1.5), _img())
	PhotoAlbum.keep(_res("stork", 2, 2, 1.0), _img())
	PhotoAlbum.keep(_res("stork", 0, 1, 0.3), _img())
	eq(int(PhotoAlbum.cover("crane").st), 3, "두루미 표지는 별 셋")
	eq(String(PhotoAlbum.cover("stork").id), String(PhotoAlbum.at("stork", 2).id), "황새 표지는 머묾의 장면")
	ok(PhotoAlbum.cover("swan").is_empty(), "찍지 않은 종은 표지가 없음")
	var all := PhotoAlbum.records()
	eq(all.size(), 3, "사진 셋(황새의 그 밖 사진은 머묾 장면보다 못해서 못 듦)")
	for r: Dictionary in all:
		ok(r.has("sp"), "기록마다 종이 붙음")
	eq(PhotoAlbum.records("stork").size(), 1, "황새 하나")
	eq(PhotoAlbum.count(), 3, "그 밖은 세지 않음")
	ok(PhotoAlbum.total() >= 3 * 7, "채울 수 있는 장면은 이웃 x 3")
	_end()
	return true


func test_저장_꼴은_웹_판과_같음() -> bool:
	_begin()
	PhotoAlbum.keep(_res("crane", 3, 3, 1.5), _img())
	var p := PhotoAlbum.p()
	eq(Array(p.lens), ["base"], "렌즈")
	eq(String(p.use), "base", "끼운 렌즈")
	ok(p.alb.has("crane") and (p.alb.crane as Dictionary).has("3"), "칸의 열쇠는 문자열 '3'")
	# JSON 으로 쓰고 읽어도 같은 칸에서 읽힘
	var back: Variant = JSON.parse_string(JSON.stringify(Game.state.photo))
	Game.state["photo"] = back
	eq(int(PhotoAlbum.at("crane", 3).st), 3, "읽은 뒤에도 칸에서 읽힘")
	_end()
	return true


func test_오늘의_후보() -> bool:
	_begin()
	# 사진첩에 못 든 사진도 오늘의 후보에는 듦. 별이 많은 순. 많아야 여섯
	PhotoAlbum.keep(_res("crane", 3, 3, 2.0), _img())
	var weak := PhotoAlbum.keep(_res("crane", 3, 1, 0.5), _img())
	ok(weak.is_empty(), "사진첩에는 못 듦")
	var td := PhotoAlbum.today()
	eq(td.size(), 2, "그래도 오늘의 후보는 둘")
	eq(int(td[0].st), 3, "별이 많은 것이 앞")
	eq(String(td[0].sp), "crane", "후보에는 종이 붙음")
	ok(PhotoAlbum.texture(String(td[1].id)) != null, "못 든 사진도 그림이 있음")
	for i in 8:
		PhotoAlbum.keep(_res("stork", 0, 1 + i % 3, 0.1 * i), _img())
	eq(PhotoAlbum.today().size(), PhotoCfg.today_max(), "많아야 여섯")
	# 날이 바뀌면 후보가 비어 읽힘
	Game.state["day"] = int(Game.state.day) + 1
	eq(PhotoAlbum.today().size(), 0, "어제 것은 오늘의 후보가 아님")
	_end()
	return true


func test_쓰지_않는_그림은_치우고_벽에_건_것은_남김() -> bool:
	_begin()
	var a := PhotoAlbum.keep(_res("crane", 1, 1, 1.0), _img())
	var b := PhotoAlbum.keep(_res("crane", 1, 3, 2.0), _img())
	var old_id := String(a.rec.id)
	# 오늘의 후보가 둘 다 붙들고 있어 그림이 남음
	ok(PhotoAlbum.has_image(old_id), "오늘 안에는 밀린 사진의 그림도 남음(후보)")
	# 날이 바뀌면 후보가 풀려 사진첩에서 밀린 사진은 지워짐. 벽에 건 것은 남음
	Game.state["day"] = int(Game.state.day) + 1
	Game.state["house"] = {"wall": [{"id": String(b.rec.id), "sp": "crane", "sc": 1, "st": 3, "y": 1, "d": 1}]}
	PhotoAlbum.keep(_res("crane", 1, 3, 9.0), _img())   # 이 사진이 칸을 차지하고 b 는 밀림
	eq(PhotoAlbum.at("crane", 1).id != b.rec.id, true, "b 는 사진첩에서 밀림")
	ok(PhotoAlbum.has_image(String(b.rec.id)), "벽에 건 사진은 밀려도 그림이 남음")
	ok(not PhotoAlbum.has_image(old_id), "쓰지 않는 그림은 치움")
	Game.state["house"] = {"wall": []}
	PhotoAlbum.purge()
	ok(not PhotoAlbum.has_image(String(b.rec.id)), "벽에서 내리면 다음에 치움")
	_end()
	return true


func test_렌즈_사기와_끼우기() -> bool:
	_begin()
	ok(PhotoLens.has("base"), "기본 렌즈는 처음부터")
	ok(not PhotoLens.has("tele"), "망원은 없음")
	eq(PhotoLens.cur_id(), "base", "끼운 렌즈")
	near(PhotoLens.fov(), 52.0, 1e-6, "기본 시야 52도")
	ok(not PhotoLens.is_tele(), "기본은 망원이 아님")
	Game.state["money"] = 30.0
	var no := PhotoLens.buy("tele")
	ok(not bool(no.ok), "돈이 모자라면 못 삼")
	eq(String(no.msg), "돈이 모자라요", "알림")
	near(float(Game.state.money), 30.0, 1e-9, "돈은 그대로")
	Game.state["money"] = 100.0
	var yes := PhotoLens.buy("tele")
	ok(bool(yes.ok), "삼")
	near(float(Game.state.money), 60.0, 1e-9, "돈 -40")
	eq(String(yes.msg), "망원 렌즈를 샀어요 · 돈 -40", "글")
	eq(PhotoLens.cur_id(), "tele", "산 렌즈를 바로 끼움")
	ok(PhotoLens.is_tele(), "망원")
	near(PhotoLens.fov(), 25.0, 0.1, "망원 시야")
	ok(not bool(PhotoLens.buy("tele").ok), "두 번 사지 않음")
	ok(PhotoLens.use("base"), "기본으로 되돌림")
	eq(PhotoLens.cur_id(), "base", "끼운 렌즈")
	ok(not PhotoLens.use("super"), "안 가진 렌즈는 못 끼움")
	PhotoLens.cycle(1)
	eq(PhotoLens.cur_id(), "tele", "가진 렌즈를 차례로")
	PhotoLens.cycle(1)
	eq(PhotoLens.cur_id(), "base", "한 바퀴")
	PhotoLens.cycle(-1)
	eq(PhotoLens.cur_id(), "tele", "거꾸로")
	_end()
	return true
