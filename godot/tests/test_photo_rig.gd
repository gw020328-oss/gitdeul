extends TestCase
## 걷는 화면의 사진기(G10): 켜짐, 시야와 걷는 빠르기, 찍기(별, 사진첩, 알림, 카드). main.tscn 에 사진 장치를 붙여서 시험함.
## 화면이 없는 시험이라 사진 그림은 회색 그림으로 대신함(오려 내기는 사진 찍는 화면 확인에서 눈으로 봄).

const DT := 1.0 / 30.0
const U := 2.7


class Rig:
	var main: Node
	var w: WalkMode
	var rig: PhotoRig
	var actors: ActorsRoot


func _rig() -> Rig:
	var r := Rig.new()
	r.main = add_node((load("res://main.tscn") as PackedScene).instantiate())
	Game.new_game("", "")
	PhotoAlbum.use_scratch_dir("test_photos")
	PhotoAlbum.forget()
	Game.set_mode(Game.MODE_WALK)
	await frames(2)
	r.w = r.main.get_node("Modes/Walk")
	r.w.switch.finish()
	r.w.set_process(false)
	r.actors = r.main.get_node("Actors")
	# main.tscn 의 사진기 장치(Photo)를 씀. 없으면 새로 만듦(사진기가 둘이 되지 않게)
	r.rig = r.main.get_node_or_null("Photo") as PhotoRig
	if r.rig == null:
		r.rig = PhotoRig.new()
		r.main.add_child(r.rig)
	r.rig.view_override = Vector2(1920, 1080)
	await frames(1)
	r.rig.set_process(false)
	return r


func _done(r: Rig) -> void:
	r.w.set_cam(false)
	Game.set_mode(Game.MODE_TEND)
	r.w.release_mouse()
	PhotoAlbum.reset_dir()


func _crane(r: Rig, p: Vector2, i: int = 0) -> Actor:
	var a := r.actors.spawn_one("crane", "bird", "walker", "0,0", i, 3)
	a.p = p
	a.home = p
	a.spot = p
	a.tgt = p
	a.yaw = 0.0
	a.place()
	return a


## 이웃 앞(+z 쪽) dist 미터에 서서 이웃을 바라봄
func _stand(r: Rig, a: Actor, dist: float) -> void:
	r.w.pos = Vector2(a.p.x, a.p.y + dist)
	r.w.yaw = 0.0
	r.w.pitch = -0.04
	r.w.step(DT)
	var c := PhotoJudge.body_aabb(a).get_center()
	r.w.pitch = atan2(c.y - r.w.eye_y, dist)  # 눈자리에서(3인칭이면 사진기를 막 든 카메라는 아직 사람 뒤에 있음)
	r.w.step(DT)


func test_켜지면_시야와_빠르기가_바뀜() -> bool:
	var r := await _rig()
	ok(r.w.cam_ready, "사진 장치가 사진기를 켬")
	var speed0 := float(r.w.cfg.speed)
	PhotoAlbum.p().lens = ["base", "tele"]
	PhotoLens.use("tele")
	r.w.set_cam(true)
	ok(r.w.cam_on, "사진기를 듦")
	near(float(r.w.cfg.speed), speed0 * PhotoCfg.walk_speed(), 1e-6, "든 동안 느리게 걸음")
	for i in 40:
		r.w.step(DT)
		r.rig._process(DT)
	near(r.w.cam.fov, PhotoCfg.fov_of(PhotoCfg.lens("tele")), 0.1, "망원 시야(약 25도)")
	ok(r.rig.root.visible, "틀과 단추가 보임")
	ok(r.rig.shutter_btn != null and r.rig.shutter_btn.is_visible_in_tree(), "셔터 단추")
	r.w.set_cam(false)
	near(float(r.w.cfg.speed), speed0, 1e-6, "내리면 빠르기가 돌아옴")
	for i in 40:
		r.w.step(DT)
		r.rig._process(DT)
	var walk_fov := WalkCfg.FOV if r.w.third == "" else float(WalkThird.VIEWS[r.w.third].fov)  # 3인칭(기본)은 그 시점의 시야
	near(r.w.cam.fov, walk_fov, 0.5, "내리면 걷는 시야가 돌아옴")
	ok(not r.rig.root.visible, "내리면 틀이 사라짐")
	_done(r)
	return true


func test_깃든_두루미를_찍으면_별_셋이_사진첩에_들어감() -> bool:
	var r := await _rig()
	PhotoAlbum.p().lens = ["base", "tele"]
	PhotoLens.use("tele")
	Game.state.comfort["crane"] = float(Cfg.d().comfort.settle)   # 깃든 두루미
	var c0 := _crane(r, Vector2(0, 0), 0)
	c0.state = "dance"
	r.w.set_cam(true)
	_stand(r, c0, 3.2 * U)
	ok(not r.rig.can_shoot(), "들어 올리는 동안은 못 찍음")
	for i in 40:
		r.rig._process(DT)
	r.rig._fov = PhotoLens.fov()
	r.w.cam.fov = PhotoLens.fov()
	var got: Array = []
	Bus.photo.connect(func(info: Dictionary) -> void: got.append(info))
	ok(r.rig.can_shoot(), "올린 뒤에는 찍을 수 있음")
	var res := r.rig.judge_now()
	eq(String(res.sp), "crane", "두루미가 틀에 듦")
	eq(int(res.st), 3, "별 셋")
	var info := r.rig.finish(res, r.rig._blank(PhotoCfg.thumb()))
	eq(got.size(), 1, "Bus.photo 알림")
	ok(not (info.kept as Dictionary).is_empty(), "사진첩에 들어감")
	eq(PhotoAlbum.count(), 1, "찍은 장면 하나")
	eq(PhotoAlbum.today().size(), 1, "오늘의 후보")
	ok(PhotoAlbum.has_image(String(info.kept.rec.id)), "그림 파일")
	ok(r.rig.card.visible, "결과 카드가 뜸")
	_done(r)
	return true


func test_기본_렌즈로_같은_자리면_별_하나() -> bool:
	var r := await _rig()
	var c0 := _crane(r, Vector2(0, 0), 0)
	c0.state = "feed"
	r.w.set_cam(true)
	_stand(r, c0, 3.2 * U)
	var res := r.rig.judge_now()
	eq(int(res.st), 1, "별 하나")
	eq(String(res.tip), "멀어요. 망원 렌즈가 있으면 크게 담겨요", "귀띔")
	_done(r)
	return true


func test_틀_안에_이웃이_없으면_사진도_안_남음() -> bool:
	var r := await _rig()
	r.w.set_cam(true)
	r.w.pos = Vector2(40, 40)
	r.w.step(DT)
	var res := r.rig.judge_now()
	ok(res.has("none"), "틀 안에 없음")
	var got: Array = []
	Bus.photo.connect(func(info: Dictionary) -> void: got.append(info))
	r.rig.finish(res, null)
	eq(got.size(), 1, "셔터 소리를 위해 알림은 나감")
	eq(PhotoAlbum.count(), 0, "사진첩은 그대로")
	eq(int(PhotoAlbum.p().n), 0, "번호도 그대로")
	_done(r)
	return true


func test_가까이_가면_경계하고_더_가까우면_망침() -> bool:
	var r := await _rig()
	PhotoAlbum.p().lens = ["base", "tele"]
	PhotoLens.use("tele")
	var s := r.actors.spawn_one("stork", "bird", "walker", "0,0", 0, 1)
	s.p = Vector2(0, 0)
	s.home = s.p
	s.spot = s.p
	s.tgt = s.p
	s.place()
	r.w.set_cam(true)
	s.state = "alert"
	_stand(r, s, 1.6 * U)
	var res := r.rig.judge_now()
	ok(bool(res.get("aware", false)), "알아챔: 경계")
	eq(String(res.tip), "나를 보고 있어요. 조금 물러나요", "귀띔")
	s.state = "fly"
	var res2 := r.rig.judge_now()
	ok(res2.has("ruined"), "날아가면 망침")
	var info := r.rig.finish(res2, null)
	ok((info.kept as Dictionary).is_empty(), "망친 사진은 남지 않음")
	eq(PhotoAlbum.count(), 0, "사진첩은 그대로")
	_done(r)
	return true
