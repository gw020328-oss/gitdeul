extends TestCase
## 집 안의 규칙(G13): 웹 판 room.js 와 같은지. 벽은 하루 한 장, 두 줄 열 장, 쉬기는 12배로 다음 때까지.


func _state(year: int, day: int) -> Dictionary:
	return {"year": year, "day": day, "house": {"wall": []}}


func _photo(n: int) -> Dictionary:
	return {"id": "p%d" % n, "sp": "crane", "sc": "walk", "st": 2}


func test_벽의_크기() -> bool:
	eq(RoomRules.per_row(), 5, "줄마다 다섯 장")
	eq(RoomRules.cap(), 10, "두 줄 열 장")
	return true


func test_하루_한_장은_바꿈() -> bool:
	var s := _state(1, 3)
	eq(RoomRules.hang(s, _photo(1)), 0, "첫 사진은 첫 칸")
	eq(RoomRules.count(s), 1, "한 장")
	eq(RoomRules.hang(s, _photo(2)), 0, "같은 날 다시 걸면 그 자리를 바꿈")
	eq(RoomRules.count(s), 1, "여전히 한 장")
	eq(String(RoomRules.wall(s)[0].id), "p2", "나중 사진으로 바뀜")
	eq(RoomRules.today_slot(s), 0, "오늘 건 칸")
	s["day"] = 4
	eq(RoomRules.today_slot(s), -1, "다음 날에는 오늘 건 것이 없음")
	eq(RoomRules.hang(s, _photo(3)), 1, "다음 날은 다음 칸")
	eq(RoomRules.count(s), 2, "두 장")
	return true


func test_열_장이_차면_내릴_것을_고름() -> bool:
	var s := _state(1, 1)
	for d in 10:
		s["day"] = d + 1
		eq(RoomRules.hang(s, _photo(d)), d, "칸 %d" % d)
	eq(RoomRules.count(s), 10, "열 장")
	s["day"] = 11
	eq(RoomRules.free_slot(s), -1, "가득 차서 칸을 못 정함")
	eq(RoomRules.hang(s, _photo(99)), -1, "칸을 정해 주지 않으면 걸지 않음")
	eq(RoomRules.count(s), 10, "그대로 열 장")
	eq(RoomRules.oldest(s), 0, "가장 오래된 것은 첫 칸")
	eq(RoomRules.hang(s, _photo(99), 0), 0, "내릴 칸을 정하면 바꿔 걸음")
	eq(String(RoomRules.wall(s)[0].id), "p99", "새 사진")
	eq(RoomRules.count(s), 10, "열 장을 넘지 않음")
	eq(RoomRules.oldest(s), 1, "이제 가장 오래된 것은 둘째 칸")
	eq(RoomRules.hang(s, _photo(5), 10), -1, "열 칸 밖은 걸지 않음")
	return true


func test_해가_바뀌면_옛날이_됨() -> bool:
	var s := _state(1, 20)
	RoomRules.hang(s, _photo(1))
	s["year"] = 2
	s["day"] = 1
	eq(RoomRules.today_slot(s), -1, "해가 바뀌면 같은 날 숫자여도 오늘이 아님")
	return true


func test_두_줄의_자리() -> bool:
	eq(RoomRules.row_of(0), 0, "0번은 위 줄")
	eq(RoomRules.row_of(4), 0, "4번은 위 줄")
	eq(RoomRules.row_of(5), 1, "5번은 아래 줄")
	eq(RoomRules.col_of(7), 2, "7번은 아래 줄 셋째")
	var a := RoomRules.slot_pos(0)
	var b := RoomRules.slot_pos(5)
	ok(a.y > b.y, "위 줄이 높음")
	near(a.x, b.x, 0.001, "같은 열은 같은 x")
	var xs := []
	for i in 5:
		xs.append(RoomRules.slot_pos(i).x)
	for i in 4:
		ok(xs[i + 1] - xs[i] > 0.15, "칸 사이가 사진 너비보다 넓음 %d" % i)
	ok(RoomRules.slot_pos(4).x + 0.08 < RoomCfg.x1() - float(RoomCfg.WT) * 0.5, "마지막 사진이 모서리 기둥에 가리지 않음")
	return true


func test_쉬기는_열두_배로_다음_때까지() -> bool:
	eq(RoomRules.rest_speed(), 12.0, "열두 배")
	Game.new_game("", "")
	Game.state.clock = 0.0
	var ph0: String = Game.sim.phase().id
	var n := RoomRules.next_phase(Game.sim)
	ok(not n.is_empty(), "첫 때 다음에는 때가 있음")
	ok(String(n.id) != ph0, "다음 때는 지금 때가 아님")
	Game.state.clock = float(Game.sim.CFG.dayLen) * 0.99
	var last := RoomRules.next_phase(Game.sim)
	ok(last.is_empty(), "마지막 때에는 다음 때가 없음(밤이 깊음)")
	return true


func test_잠드는_장면_길이() -> bool:
	near(RoomRules.sleep_scene_sec(), 3.2, 0.001, "3.2초")
	return true
