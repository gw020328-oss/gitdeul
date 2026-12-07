extends TestCase
## 집 문(G13): 문 앞에 서서 집 쪽을 볼 때만 들어갈 수 있음. 집 방향 숫자가 땅을 짓는 쪽과 같은지도 지킴.


func _spot() -> Dictionary:
	Game.new_game("", "")
	return RoomRules.door_spot(Game.state)


func test_들녘에는_집이_있고_자리가_나옴() -> bool:
	var d := _spot()
	ok(not d.is_empty(), "겨울 들녘에는 집 자리가 있음")
	ok(RoomRules.has_house("field"), "들녘은 집이 있는 구역")
	ok(not RoomRules.has_house("coast"), "바닷가에는 집이 없음")
	ok(RoomRules.house_key(Game.state) != "", "집 칸 열쇠")
	var dist := Vector2(d.x - d.hx, d.z - d.hz).length()
	near(dist, float(RoomCfg.house().door) * Terrain.U, 0.01, "문 앞은 집에서 door 만큼")
	return true


func test_문_앞에서_집을_보면_들어갈_수_있음() -> bool:
	var d := _spot()
	var p := Vector2(d.x, d.z)
	ok(RoomRules.near_door(Game.state, p, float(d.yaw)), "문 앞에서 집을 봄")
	ok(not RoomRules.near_door(Game.state, p, float(d.yaw) + PI), "집을 등지면 안 됨")
	ok(not RoomRules.near_door(Game.state, p + Vector2(10, 0), float(d.yaw)), "멀면 안 됨")
	var r := float(RoomCfg.house().doorR) * Terrain.U
	var side := Vector2(-cos(float(d.yaw)), sin(float(d.yaw))) * (r * 0.6)
	ok(RoomRules.near_door(Game.state, p + side, float(d.yaw)), "문 반경 안에서 조금 옆이어도 됨")
	return true


func test_집_방향이_땅을_짓는_쪽과_같음() -> bool:
	var src := FileAccess.get_file_as_string("res://world/zones/field/zone.gd")
	var rx := RegEx.new()
	rx.compile("var face := ([0-9.]+)")
	var m := rx.search(src)
	ok(m != null, "zone.gd 에서 face 를 찾음")
	if m != null:
		near(float(m.get_string(1)), RoomCfg.HOUSE_FACE, 0.0005, "RoomCfg.HOUSE_FACE 가 zone.gd 의 face 와 같음(어긋나면 문 앞이 엉뚱한 쪽이 됨)")
	return true


func test_집이_없는_구역에서는_안_됨() -> bool:
	Game.new_game("", "")
	var s: Dictionary = Game.state.duplicate()
	s["zone"] = "coast"
	ok(RoomRules.door_spot(s).is_empty(), "바닷가에는 문이 없음")
	ok(not RoomRules.near_door(s, Vector2.ZERO, 0.0), "들어갈 수 없음")
	return true
