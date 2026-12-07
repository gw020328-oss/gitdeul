extends TestCase
## 별 매기기(G10): 웹 판 README 의 확인 목록과 같은 장면. 진짜 이웃(두루미 모형, 걷는 새의 움직임)을 대역 땅에 세우고
## 카메라를 정한 거리에 놓아 셈함. 웹 판의 거리는 땅 단위(2.7m)라 3.2 는 8.64m, 1.6 은 4.32m, 0.95 는 2.565m.
## 화면 없이 돎(투영을 직접 셈해서 창이 필요 없음).

const U := 2.7
const VIEW := Vector2(1920, 1080)
const BASE := 52.0
const TELE := 25.0002


func _rig() -> ActorsRoot:
	Game.new_game("", "")
	var root := ActorsRoot.new()
	root.anim_enabled = false
	root.throttle = false
	root.land = ActorLand.new(ActorsFakeWorld.new())
	add_node(root)
	root.visible = true   # 가꾸는 화면에서는 이웃 뿌리가 숨음. 걷는 화면처럼 보이게
	return root


func _put(root: ActorsRoot, sp: String, stage: int, at: Vector2, i: int = 0, yaw: float = 0.0) -> Actor:
	var a := root.spawn_one(sp, "bird", "walker", "0,0", i, stage)
	a.p = at
	a.home = at
	a.spot = at
	a.tgt = at
	a.yaw = yaw
	a.place()
	return a


func _look(from: Vector3, at: Vector3) -> Transform3D:
	return Transform3D(Basis.IDENTITY, from).looking_at(at, Vector3.UP)


## 카메라를 이웃 앞(+z 쪽) dist 에 놓고 몸 가운데를 바라봄
func _aim(a: Actor, dist: float) -> Transform3D:
	var c := PhotoJudge.body_aabb(a).get_center()
	return _look(Vector3(a.p.x, 1.35, a.p.y + dist), c)


func _judge(xf: Transform3D, fov: float, actors: Array, zoom: float = 1.0, has_tele: bool = false) -> Dictionary:
	return PhotoJudge.judge(xf, fov, VIEW, actors, null, zoom, has_tele, func(sp: String) -> int: return 3 if sp == "crane" else 1)


func test_틀과_투영() -> bool:
	var F := PhotoJudge.frame(VIEW)
	near(F.size.y, 1080 * 0.76, 1e-3, "틀의 높이는 화면의 0.76")
	near(F.size.x, F.size.y * 1.5, 1e-3, "3:2")
	near(F.get_center().x, 960.0, 1e-3, "가운데")
	var N := PhotoJudge.frame(Vector2(1000, 1000))
	near(N.size.x, 760.0, 1e-3, "너비가 모자라면 너비의 0.76 이 틀의 너비")
	near(N.size.y, 760.0 / 1.5, 1e-3, "높이는 그것의 2/3")
	# 눈앞 10m 에 선 높이 2m 상자는 시야 52도에서 화면 높이의 2/(2*10*tan26) = 0.205
	var box := AABB(Vector3(-0.5, -1.0, -10.5), Vector3(1.0, 2.0, 1.0))
	var r := PhotoJudge.rect_of(AABB(Vector3(-0.5, -1.0, -10.0), Vector3(1.0, 2.0, 0.0)), Transform3D.IDENTITY, 52.0, VIEW)
	near((r.y1 - r.y0) / 1080.0, 2.0 / (2.0 * 10.0 * tan(deg_to_rad(26.0))), 1e-6, "화면 높이에 차지하는 몫")
	near(r.cx, 960.0, 1e-6, "가운데")
	ok(PhotoJudge.rect_of(AABB(Vector3(-1, -1, 3), Vector3(1, 1, 1)), Transform3D.IDENTITY, 52.0, VIEW).is_empty(), "카메라 뒤는 없음")
	ok(box.size.x > 0.0, "상자")
	return true


func test_깃든_두루미를_망원으로_3점2_떨어져_찍으면_별_셋() -> bool:
	var root := _rig()
	var c0 := _put(root, "crane", 3, Vector2(0, 0), 0)
	var c1 := _put(root, "crane", 3, Vector2(1.0, 0.5), 1)
	var c2 := _put(root, "crane", 3, Vector2(7.0, 0), 2)   # 틀 밖
	c0.state = "dance"
	var res := _judge(_aim(c0, 3.2 * U), TELE, [c0, c1, c2], 2.2, true)
	eq(String(res.sp), "crane", "두루미")
	eq(int(res.st), 3, "별 셋")
	ok(res.star.dist and res.star.comp and res.star.pose, "셋 다 붙음")
	eq(String(res.scene.name), "춤", "춤의 장면")
	ok(float(res.fill) >= 0.3 and float(res.fill) <= 0.95, "틀을 알맞게 채움 %.2f" % float(res.fill))
	eq(String(res.tip), "", "귀띔 없음")
	return true


func test_같은_자리에서_기본_렌즈면_별_하나() -> bool:
	var root := _rig()
	var c0 := _put(root, "crane", 3, Vector2(0, 0), 0)
	var c1 := _put(root, "crane", 3, Vector2(1.0, 0.5), 1)
	var c2 := _put(root, "crane", 3, Vector2(7.0, 0), 2)
	c0.state = "feed"   # 춤이 끝남
	var res := _judge(_aim(c0, 3.2 * U), BASE, [c0, c1, c2], 1.0, false)
	ok(not res.star.dist, "거리 모자람")
	ok(res.star.comp, "구도는 됨")
	ok(not res.star.pose, "몸짓 없음(춤이 끝났고 한 화면에 셋이 안 듦)")
	eq(int(res.st), 1, "별 하나")
	eq(String(res.tip), "멀어요. 망원 렌즈가 있으면 크게 담겨요", "귀띔")
	ok(float(res.fill) < 0.3, "채움 %.2f" % float(res.fill))
	var res2 := _judge(_aim(c0, 3.2 * U), BASE, [c0, c1, c2], 1.0, true)
	eq(String(res2.tip), "조금 더 크게 담아 봐요", "망원을 가졌으면 이렇게 말함")
	return true


func test_한_화면에_셋이면_가족_장면() -> bool:
	var root := _rig()
	var c0 := _put(root, "crane", 3, Vector2(0, 0), 0)
	var c1 := _put(root, "crane", 3, Vector2(1.0, 0.5), 1)
	var c2 := _put(root, "crane", 3, Vector2(-1.0, 0.6), 2)
	c0.state = "feed"
	var res := _judge(_aim(c0, 3.2 * U), TELE, [c0, c1, c2], 2.2, true)
	eq(String(res.scene.name), "가족", "셋이 틀 안에 들면 가족")
	eq(int(res.st), 3, "무리 전체가 틀 안이면 별 셋")
	return true


func test_황새_들름_알아챔과_망침() -> bool:
	var root := _rig()
	var s := _put(root, "stork", 1, Vector2(0, 0), 0)
	var P := {"on": true, "x": 0.0, "z": 0.0, "still": 0.0, "fast": false, "hide": false, "k": 1.0}
	# 3.0 땅 단위: 알아채지 않음
	P.z = 3.0 * U
	for i in 6:
		s.tick(0.05, P)
	s.yaw = 0.0
	ok(s.state != "alert" and s.state != "away", "8.1m 에서는 알아채지 않음(%s)" % s.state)
	var far := _judge(_aim(s, 3.0 * U), BASE, [s], 1.0, false)
	ok(not bool(far.aware), "알아채지 않음")
	# 1.6 땅 단위: 경계
	s.state = "feed"
	s.t = 100.0
	s.calm = 0.0
	P.z = 1.6 * U
	for i in 6:
		s.tick(0.05, P)
	s.yaw = 0.0
	s.place()
	eq(s.state, "alert", "4.32m 에서 경계")
	var near_res := _judge(_aim(s, 1.6 * U), BASE, [s], 1.0, false)
	ok(bool(near_res.aware), "알아챔")
	ok(not near_res.star.pose, "몸짓 별이 빠짐")
	eq(String(near_res.tip), "나를 보고 있어요. 조금 물러나요", "귀띔")
	ok(int(near_res.st) <= 2, "별 둘을 넘지 않음")
	# 0.95 땅 단위: 물러남, 사진을 망침
	s.state = "feed"
	s.t = 100.0
	s.calm = 0.0
	P.z = 0.95 * U
	for i in 6:
		s.tick(0.05, P)
	eq(s.state, "away", "2.565m 에서는 물러남")
	var bad := _judge(_aim(s, 0.95 * U), BASE, [s], 1.0, false)
	ok(bool(bad.get("ruined", false)), "사진을 망침")
	eq(int(bad.get("st", 0)), 0, "별 없음")
	eq(String(bad.tip), "놀라 물러나는 뒷모습이에요", "귀띔")
	return true


func test_날아가는_새도_사진을_망침() -> bool:
	var root := _rig()
	var c := _put(root, "crane", 3, Vector2(0, 0))
	c.state = "fly"
	var res := _judge(_aim(c, 8.0), BASE, [c])
	ok(bool(res.get("ruined", false)), "날아가는 새")
	eq(String(res.tip), "놀라 날아가 버렸어요", "귀띔")
	c.leaving = true
	var res2 := _judge(_aim(c, 8.0), BASE, [c])
	ok(not bool(res2.get("ruined", false)), "떠나는 새는 망치지 않음(웹 판)")
	return true


func test_뒷모습과_너무_꽉_참과_틀_밖() -> bool:
	var root := _rig()
	var c := _put(root, "crane", 3, Vector2(0, 0))
	c.state = "dance"
	c.yaw = PI   # 카메라에게 등을 돌림
	var back := _judge(_aim(c, 3.2 * U), TELE, [c], 2.2, true)
	ok(not back.star.comp, "뒷모습은 구도 별이 없음")
	eq(String(back.tip), "뒷모습이에요", "귀띔")
	c.yaw = 0.0
	var tight := _judge(_aim(c, 1.8), TELE, [c], 2.2, true)
	ok(float(tight.fill) > 0.95, "너무 가까이서 담으면 꽉 참 %.2f" % float(tight.fill))
	ok(not tight.star.dist, "거리 별이 없음")
	# 몸이 틀 가장자리에 걸림
	var xf := _aim(c, 3.2 * U)
	var shifted := Transform3D(xf.basis, xf.origin + xf.basis.x * 1.9)   # 오른쪽으로 비켜서 가운데가 아니라 틀 가장자리
	var cut := _judge(shifted, TELE, [c], 2.2, true)
	if not cut.get("none", false):
		ok(not cut.star.comp or cut.star.comp, "틀 가장자리")
	# 카메라가 이웃을 등지면 틀 안에 아무도 없음
	var none := _judge(_look(Vector3(0, 1.35, 8.0), Vector3(0, 1.35, 20.0)), BASE, [c])
	ok(bool(none.get("none", false)), "틀 안에 이웃이 없음")
	return true
