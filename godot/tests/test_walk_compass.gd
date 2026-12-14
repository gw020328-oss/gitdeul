extends TestCase
## GD-64: 걷는 화면에서 도감에 적은 이웃이 화면 밖에 있는 쪽을 가장자리에 작게 알려 줌(3차 회의 영현 6번, 준형 바닷가 7번).
## 안 적은 이웃은 표시 안 함. 화면 안에 들어오면 사라짐. 많으면 묶고 가까운 몇만.

const HALF := 0.9  # 가로 시야의 반(라디안, 약 52도)


## 바라보는 쪽(yaw 0, 앞은 -z)에서 deg 도 왼쪽으로 돌고 dist 떨어진 가짜 이웃. 음수면 오른쪽
func _fake(sp: String, deg: float, dist: float) -> Dictionary:
	var a := deg_to_rad(deg)
	var f := Vector2(-sin(a), -cos(a)) * dist
	return {"x": f.x, "z": f.y, "sp": sp, "move": "walker", "state": "idle", "gone": false, "intruder": false, "guest": false}


func test_적은_이웃이_화면_밖이면_그_쪽에_표시() -> bool:
	var rec := {"crane": 1, "swan": 0}
	var got := WalkCompass.pick([_fake("crane", -90.0, 10.0)], Vector2.ZERO, 0.0, HALF, rec)
	eq(got.size(), 1, "오른쪽 90도의 두루미")
	eq(int(got[0].side), 1, "오른쪽 가장자리")
	got = WalkCompass.pick([_fake("crane", 120.0, 10.0)], Vector2.ZERO, 0.0, HALF, rec)
	eq(int(got[0].side), -1, "왼쪽 뒤면 왼쪽 가장자리")
	got = WalkCompass.pick([_fake("swan", -90.0, 10.0)], Vector2.ZERO, 0.0, HALF, rec)
	eq(got.size(), 0, "아직 안 적은 이웃은 표시 안 함")
	got = WalkCompass.pick([_fake("crane", 10.0, 10.0)], Vector2.ZERO, 0.0, HALF, rec)
	eq(got.size(), 0, "화면 안에 들어오면 표시 안 함")
	var gone := _fake("crane", -90.0, 10.0)
	gone.gone = true
	got = WalkCompass.pick([gone, _fake("crane", -90.0, WalkCompass.RANGE + 5.0)], Vector2.ZERO, 0.0, HALF, rec)
	eq(got.size(), 0, "떠난 이웃과 너무 먼 이웃은 표시 안 함")
	return true


func test_몸을_돌리면_사라짐() -> bool:
	var rec := {"crane": 1}
	var list := [_fake("crane", -90.0, 10.0)]
	eq(WalkCompass.pick(list, Vector2.ZERO, 0.0, HALF, rec).size(), 1, "처음에는 오른쪽에 표시")
	# 오른쪽으로 90도 돎(yaw 를 줄임)
	eq(WalkCompass.pick(list, Vector2.ZERO, deg_to_rad(-90.0), HALF, rec).size(), 0, "그 쪽을 보면 사라짐")
	return true


func test_많으면_묶고_가까운_몇만() -> bool:
	var rec := {"a": 1, "b": 1, "c": 1, "d": 1, "e": 1, "f": 1}
	var list := [
		_fake("a", -90.0, 8.0), _fake("b", -95.0, 12.0),  # 오른쪽에 모임: 하나로
		_fake("c", 90.0, 9.0), _fake("d", 150.0, 20.0), _fake("e", -150.0, 30.0), _fake("f", 180.0, 40.0),
	]
	var got := WalkCompass.pick(list, Vector2.ZERO, 0.0, HALF, rec)
	eq(got.size(), WalkCompass.MAX_MARKS, "가까운 묶음 %d 개만" % WalkCompass.MAX_MARKS)
	eq(str(got[0].sp), "a", "가장 가까운 묶음이 먼저")
	eq(int(got[0].n), 2, "모인 둘은 하나로 묶고 수를 셈")
	eq(str(got[1].sp), "c", "다음으로 가까운 쪽")
	return true


func test_화면_자리는_옆_가장자리에서_뒤일수록_아래() -> bool:
	var sz := Vector2(1200, 540)
	var side := WalkCompass.spot({"a": 1.2, "side": 1}, HALF, sz, 30.0)
	var back := WalkCompass.spot({"a": 3.0, "side": 1}, HALF, sz, 30.0)
	eq(side.x, sz.x - 30.0, "오른쪽 가장자리")
	ok(back.y > side.y, "뒤에 있을수록 아래 (%.0f > %.0f)" % [back.y, side.y])
	ok(back.y <= sz.y * 0.45 and side.y >= sz.y * 0.23, "왼쪽 위 기호 칸과 오른쪽 단추 줄을 덮지 않음")
	eq(WalkCompass.spot({"a": -1.2, "side": -1}, HALF, sz, 30.0).x, 30.0, "왼쪽 가장자리")
	return true


func test_걷는_화면에_붙어_있음() -> bool:
	var main: Node = add_node((load("res://main.tscn") as PackedScene).instantiate())
	main.name = "Main"
	Game.new_game("", "")
	var w: WalkMode = main.get_node("Modes/Walk")
	Game.set_mode(Game.MODE_WALK)
	await frames(2)
	ok(w.compass != null and w.compass.layer.visible, "걷는 화면이면 표시 층이 켜짐")
	Game.set_mode(Game.MODE_TEND)
	await frames(1)
	ok(not w.compass.layer.visible, "가꾸는 화면이면 꺼짐")
	Game.new_game("", "")
	return true
