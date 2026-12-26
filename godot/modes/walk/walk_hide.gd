class_name WalkHide
extends RefCounted
## 숨는 자리(탐조대, 나무 위 관찰대, 물속 카메라, 갯벌 카메라, 정자)에 들어갈 까닭(GD-46, 12월 26일). 자리의 이름은 world.hide_at.
## 규칙(이웃이 오는 확률, 편안함, 돈)과 저장은 건드리지 않음. 도감에 적는 시간은 WalkWatch 가 WalkCfg.HIDE_WATCH 로 줄임.
##
## 1. 눈높이로 보기: 3인칭으로 들어가 WAIT 초 멈춰 서면 창밖을 보는 눈높이로 천천히 옮기고 당겨 봄. 걸으면 OUT_TIME 동안 3인칭으로 돌아옴.
##    카메라는 창에서 BACK 만큼 물러난 자리에 있어 창틀이 화면 가장자리에 남음. 끌면 창을 축으로 돎.
##    1인칭으로 걷는 사람에게는 하지 않음. 물속 카메라와 갯벌 카메라는 제 창(StreamCam, MudCam)이 가까이 보여 주므로 하지 않음
## 2. 누가 어디 있는지: 벽에 가리지 않은 이웃(marks). 그리는 것은 WalkHud. 아무도 안 보이면 까닭 한 줄(empty_line. 그리는 것은 UiWalkBar)
## 3. 기다리면 다가옴: COME_AFTER 초 가만히 있으면 와 있는 이웃 하나가 창 앞으로 옮겨 옴. 제 걸음과 빠르기 그대로, 제가 살던 것과 같은 칸 안에서만.
##    나가면 살던 자리(home)로 돌아감
## 4. 가까이 지나가면 한 번 알려 줌(하루 한 번). 해 보기(UiLessons)가 같은 자리를 말할 참이면 그쪽에 맡김

const WAIT := 0.7  # 멈춰 선 뒤 옮기기 시작할 때까지(초)
const IN_TIME := 1.4  # 옮겨 가는 시간(초). 몸을 돌려야 하면 1라디안마다 IN_TURN 초 더
const IN_TURN := 1.2
const OUT_TIME := 0.5
const FOV := 28.0  # 세로 도. 쌍안경(14도)은 걷는 화면(52도)보다 네 배, 이것은 두 배 가까이 보임
const ENTER_OFF := 1.13  # 창 쪽에서 이만큼(65도) 넘게 돌아서 있으면 옮기지 않음
const IN_OFF := 0.7  # 창 쪽에서 이만큼(40도) 안을 보며 걸어 들면 멈추기를 기다리지 않고 옮김
const LEAVE_OFF := 1.48  # 보다가 이만큼(85도) 넘게 돌아서면 3인칭으로
const AIM_OFF := 0.6  # 창 쪽에서 이 안의 이웃이 있으면 그 이웃을 봄
const PITCH_LO := -0.5
const PITCH_HI := WalkThird.UP_MAX  # 3인칭과 같은 35도
const CLEAR := 2.2  # 옮겨 가는 동안 카메라가 머리에서 이보다 가까우면 모형을 숨김
## 탐조대 모형(bird_hide, 배율 1)의 창: 앞벽까지의 거리와 창의 높이(0.95~1.7m). WalkWalls.CAM_BOXES 와 같은 치수
const WINDOW_Z := 0.945
const LENS_Y := 1.45
const BACK := 1.5
const DECK_BACK := 0.55  # 나무 위 관찰대는 창 대신 난간이 아래에 보이게 이만큼 물러남

const SEE_FAR := 45.0  # 이름을 보여 줄 가장 먼 거리(m)
const SEE_EVERY := 0.25
const EMPTY_AFTER := 1.5

const COME_AFTER := 15.0
const COME_EVERY := 0.5
const COME_NEAR := 5.0  # 창에서 잘 보이는 자리: 숨는 자리에서 이 거리부터
const COME_GOOD := 9.0  # 여기까지면 잘 보임. 제 땅이 여기까지 안 이어지는 이웃은 COME_FAR 안에서 올 수 있는 데까지
const COME_FAR := 20.0
const COME_GAIN := 2.0  # 적어도 이만큼은 가까워지거나, 창 옆에서 창 앞으로 들어와야 부름
const COME_WIDE := 0.45  # 창 쪽에서 좌우로 이만큼(26도)까지
const COME_STUCK := 6.0  # 이만큼 나아가지 못하면 그만둠(초)
const COME_MOVES := ["walker", "ground", "shore", "floater", "amphibian"]
const SHORE_REACH := 7.0  # 갯벌의 새가 처음 자리에서 옮겨 다니는 둘레(GaitShore.retarget_home 과 같음)
## 이 상태일 때는 부르지 않음(놀랐거나 날거나 춤추는 중)
const BUSY := ["alert", "away", "fly", "land", "flee", "dive", "dart", "hide", "hidden", "dance"]

const HINT_R := 10.0
const HINT_WAIT := 3.0
## 폰에서는 알림의 첫 줄만 보이므로 까닭을 첫 줄에 담음
const HINTS := {
	"hide": ["탐조대에 들어가면 이웃이 더 잘 보여요", "뒤쪽으로 걸어 들어가요."],
	"tree_hide": ["나무 위 관찰대에 오르면 이웃이 더 잘 보여요", "그 자리로 걸어가면 올라서요."],
	"water_cam": ["물속 카메라 앞에 서면 물고기가 잘 보여요", "물가의 작은 카메라 앞으로 가요."],
	"mud_cam": ["갯벌 카메라 앞에 서면 게가 잘 보여요", "펄 위의 작은 카메라 앞으로 가요."],
}
const EMPTY_LATER := "지금은 아무도 없어요. %s에 다시 와 보세요."
const EMPTY_MORNING := "지금은 아무도 없어요. 자고 나서 아침에 다시 와 보세요."
const EMPTY_BACK := "이웃이 잠깐 자리를 비웠어요. 가만히 기다려 봐요."
const EMPTY_HERE := "여기서는 이웃이 안 보여요. 천천히 둘러봐요."

var k := 0.0  # 눈높이로 옮겨 간 정도(0~1, 곧게. 쓸 때는 ease_k)
var on := false
var pitch := -0.05  # 눈높이로 보는 동안의 위아래. 3인칭의 walk.pitch 는 그대로 둠
var xf := Transform3D.IDENTITY
var marks: Array = []  # 보이는 이웃 [{node, sp, d}] 가까운 차례
var empty_line := ""
var card := Rect2()  # 이름 카드(UiWalkBar)가 놓인 자리. 이름이 그 밑에 깔리지 않게 함
var guest: Actor = null  # 다가오는 이웃
var goal := Vector2.ZERO

var _kind := ""  # 마지막으로 든 자리의 이름
var _spot := Vector2.ZERO
var _win := 0.0  # 창 쪽(yaw)
var _turn := 0.0
var _dur := IN_TIME
var _hand_t := 99.0
var _pos := Vector2(INF, INF)
var _see_t := 0.0
var _none_t := 0.0
var _come_t := 0.0
var _come_done := false
var _home := Vector2.ZERO
var _best_d := INF
var _stuck := 0.0
var _hint_t := 0.0
var _inward := false  # 창 쪽으로 걸어 들어왔는가
var _out_t := 0.0
var _hint_day := -1
var _been := {}


## 다음 장면부터 처음처럼(화면에 들어올 때, 자리를 옮길 때)
func reset() -> void:
	k = 0.0
	on = false
	_turn = 0.0
	_out_t = 0.0
	_leave()


func ease_k() -> float:
	return smoothstep(0.0, 1.0, k)


## WalkThird.apply 가 부르는 셋: 3인칭의 카메라, 시야, 모형을 숨길 거리에 눈높이를 섞음(밖에서는 준 값 그대로)
func blend(tp: Transform3D) -> Transform3D:
	return tp.interpolate_with(xf, ease_k()) if ease_k() > 0.001 else tp


func blend_fov(f: float) -> float:
	return lerpf(f, FOV, ease_k())


func head_clear(d: float) -> float:
	return CLEAR if ease_k() > 0.001 else d


## 손으로 둘러봄. 눈높이로 보는 중이면 위아래는 여기서 받고 참을 돌려줌
func look(dy: float) -> bool:
	_hand_t = 0.0
	_turn = 0.0
	_dur = IN_TIME  # 몸을 돌리느라 길게 잡은 시간도 줄여, 끄는 만큼 화면이 바로 따라오게
	if not on:
		return false
	pitch = clampf(pitch + dy, PITCH_LO, PITCH_HI)
	return true


## 한 장면(WalkMode.step 이 길과 숨는 자리를 정한 뒤, 카메라를 놓기 전에 부름)
func step(walk, dt: float, act: bool) -> void:
	_hand_t += dt
	if walk.pos.distance_to(_pos) > WalkThird.JUMP:
		reset()
	var go: Vector2 = walk.pos - _pos
	_pos = walk.pos
	if not act:
		return  # 창이 열린 동안은 보던 그대로
	if walk.hide != "":
		_arrive(walk)
		_look_around(walk, dt)
		_come(walk, dt)
	else:
		if _kind != "":
			_leave()
		_hint(walk, dt)
	if _kind == "":
		_inward = false
	elif walk.moving and go != Vector2.ZERO:
		# 제 이름을 둔 구역(냇가의 물속 카메라)은 벽이 있는 탐조대가 아님. 가장자리에서 잠깐 hide 로 불려도 옮기지 않음
		_inward = _kind == "hide" and walk.world.zone != null and walk.world.zone.get("hide_name") == null and go.normalized().dot(Vector2(-sin(_win), -cos(_win))) > 0.5
	_view(walk, dt)


func _arrive(walk) -> void:
	if walk.hide == _kind:
		return
	_leave()
	_kind = walk.hide
	_been[_kind] = true
	_spot = _spot_of(walk, _kind)
	_win = atan2(_spot.x, _spot.y) if _kind != "pavilion" else float(walk.yaw)  # 정자는 사방이 트여 보던 쪽 그대로
	_see_t = 0.0


func _leave() -> void:
	_kind = ""
	marks = []
	empty_line = ""
	_none_t = 0.0
	_come_t = 0.0
	_come_done = false
	_send_home()


## 숨는 자리의 가운데(미터)
static func _spot_of(walk, kind: String) -> Vector2:
	var best: Vector2 = walk.pos
	var d := INF
	for s: Array in spots(walk.world):
		if s[0] == kind and walk.pos.distance_to(s[1]) < d:
			d = walk.pos.distance_to(s[1])
			best = s[1]
	return best


## 이 구역의 숨는 자리들 [[이름, 자리(미터)]]. 정자는 사람이 놓는 것이라 뺌
static func spots(world) -> Array:
	var out := []
	var zone = world.get("zone")
	var nm = zone.get("hide_name") if zone != null else null
	for h: Vector2 in world.hide_spots():
		out.append([str(nm) if nm != null else "hide", h])
	if zone != null and zone.has_method("tree_hide_m"):
		out.append(["tree_hide", zone.tree_hide_m()])
	if zone != null and zone.has_method("mud_cam_m") and zone.mud_cam_m() != Vector2.INF:
		out.append(["mud_cam", zone.mud_cam_m()])
	return out


# ---------------------------------------------------------------- 1. 눈높이로 보기

func _has_view() -> bool:
	return _kind in ["hide", "tree_hide", "pavilion"]


## 탐조대에 창을 보고 들어섰는가(곧 눈높이로 옮길 참). 창 쪽으로 걷는 동안과 멈춘 뒤 모두
func settling(walk) -> bool:
	return walk.third != "" and (on or _inward) and absf(angle_difference(_win, float(walk.yaw))) < IN_OFF


func _view(walk, dt: float) -> void:
	var lens: bool = walk.binoc or walk.cam_on
	var off := absf(angle_difference(_win, float(walk.yaw))) if _kind != "pavilion" else 0.0
	if on:
		on = walk.third != "" and _has_view() and (not walk.moving or _inward) and (off < LEAVE_OFF or lens)
		if not on:
			_turn = 0.0
	elif walk.third != "" and _has_view() and not lens and (walk.still_t > WAIT or settling(walk)) and _hand_t > WAIT and off < ENTER_OFF \
			and not (walk.survey != null and walk.survey.surveying()):
		on = true
		_start(walk)
	if walk.third == "":
		k = 0.0
		return
	var was := ease_k()
	k = move_toward(k, 1.0 if on else 0.0, dt / (_dur if on else OUT_TIME))
	if on and _turn != 0.0 and was < 1.0:
		var d := _turn * (ease_k() - was) / (1.0 - was)
		walk.yaw += d
		_turn -= d
	if k > 0.0 and _has_view():
		xf = _lens(walk, float(walk.yaw))


## 옮기기 시작: 창으로 보이는 이웃이 있으면 그 이웃을, 없으면 창 앞의 먼 데를 봄
func _start(walk) -> void:
	if _kind == "pavilion":
		_win = float(walk.yaw)
	# 손으로 지평선 위를 올려다보던 참이면 그 눈길 그대로
	var up := -WalkThird.view_down(WalkThird.VIEWS[walk.third], float(walk.pitch))
	if up > 0.0:
		pitch = up
		_turn = 0.0
		_dur = IN_TIME
		return
	var n: Node3D = null  # 바라보던 이웃, 없으면 가장 가까운 이웃(marks 는 가까운 차례)
	for m: Dictionary in marks:
		if is_instance_valid(m.node) and absf(angle_difference(_win, _yaw_to(walk.pos, m.node))) < AIM_OFF and (n == null or m.node == walk.look_node):
			n = m.node
	var yaw := _win if n == null else _yaw_to(walk.pos, n)
	pitch = -0.14 if _kind == "tree_hide" else -0.05
	if n != null:
		var to := WalkWatch.body_mid(n) - _lens(walk, yaw).origin
		pitch = clampf(atan2(to.y, maxf(0.1, Vector2(to.x, to.z).length())), -0.3, 0.3)
	_turn = angle_difference(float(walk.yaw), yaw)
	_dur = IN_TIME + absf(_turn) * IN_TURN


static func _yaw_to(from: Vector2, n: Node3D) -> float:
	return atan2(from.x - n.global_position.x, from.y - n.global_position.z)


## yaw 쪽을 볼 때의 눈높이 카메라
func _lens(walk, yaw: float) -> Transform3D:
	var dir := Vector2(-sin(yaw), -cos(yaw))
	var at: Vector2 = walk.pos
	var y: float = walk.stand_y() + walk.cfg.eye
	if _kind == "hide":
		# 창 가운데를 축으로 BACK 만큼 물러남. 벽 안에 머묾
		var f := Vector2(-sin(_win), -cos(_win))
		var r := Vector2(-f.y, f.x)
		var d := f * WINDOW_Z - dir * BACK
		at = _spot + f * clampf(d.dot(f), -0.9, 0.6) + r * clampf(d.dot(r), -0.8, 0.8)
		y = walk.body.ground(_spot.x, _spot.y) + LENS_Y
	elif _kind == "tree_hide":
		at = _spot - dir * DECK_BACK
	return Transform3D(Basis.from_euler(Vector3(pitch, yaw, 0.0)), Vector3(at.x, y, at.y))


# ---------------------------------------------------------------- 2. 누가 어디 있는지

func _look_around(walk, dt: float) -> void:
	_see_t -= dt
	if _see_t <= 0.0:
		_see_t = SEE_EVERY
		var sight := {"body": walk.body, "x": walk.pos.x, "z": walk.pos.y, "eye_y": walk.stand_y() + walk.cfg.eye}
		marks = []
		for a: Dictionary in walk.actor_list():
			if a.gone or a.intruder or a.guest or a.sp == "" or a.state == "fly" or not (a.node as Node3D).visible:
				continue
			var d: float = Vector2(a.x, a.z).distance_to(walk.pos)
			if d < SEE_FAR and walk.watch.sees(a, sight):
				marks.append({"node": a.node, "sp": a.sp, "d": d})
		marks.sort_custom(func(p, q): return p.d < q.d)
	_none_t = 0.0 if not marks.is_empty() else _none_t + dt
	var line := ""
	if _none_t > EMPTY_AFTER:
		line = _why_empty(walk) if empty_line == "" or _see_t == SEE_EVERY else empty_line
	if line != empty_line:
		empty_line = line
		Bus.walk_state.emit()


## 아무도 안 보이는 까닭. 이웃은 아침에 새로 오고, 와 있는 이웃도 저마다 나오는 때(dayPart)에만 보임
func _why_empty(walk) -> String:
	for a: Dictionary in walk.actor_list():
		if not a.intruder and not a.guest and a.sp != "":
			if not a.gone:
				return EMPTY_HERE
			if bool(a.node.get("returns")):
				return EMPTY_BACK
	if Game.sim == null or Game.content == null:
		return EMPTY_MORNING
	var here: Dictionary = Game.state.get("z", {}).get(walk.zone_id, {}).get("here", {})
	var past := true
	for p: Dictionary in Game.cfg.phases:
		if past:
			past = p.id != Game.sim.phase().id
			continue
		for id in here:
			var sp = Game.content.sp.get(id)
			if sp == null or Num.truthy(here[id].get("away")) or (Num.truthy(sp.hidden) and not Num.truthy(Game.state.rec.get(id))):
				continue
			if p.id in sp.dayPart:
				return EMPTY_LATER % str(p.name)
	return EMPTY_MORNING


# ---------------------------------------------------------------- 3. 기다리면 다가옴

func _come(walk, dt: float) -> void:
	_come_t -= dt
	if _come_t > 0.0:
		return
	_come_t = COME_EVERY
	if guest != null:
		_lead()
	elif not _come_done and walk.still_t >= COME_AFTER:
		_come_done = true
		_invite(walk)


## 창 앞으로 올 이웃과 자리를 고름. 가까운 이웃부터, 올 수 있는 자리가 있는 첫 이웃
func _invite(walk) -> void:
	var goals := _goals(walk)
	var list := []
	for n in walk.get_tree().get_nodes_in_group(WalkWatch.ACTOR_GROUP):
		var a := n as Actor
		if a == null or a.is_queued_for_deletion() or not _free(a) or not (a.move == "swim" if _kind == "water_cam" else a.move in COME_MOVES):
			continue
		if a.move == "walker" and not a.may("stroll"):
			continue  # 머묾부터 거니는 이웃은 들름 때 걷지 않음(사진의 장면표와 같게)
		if a.leader != null and a.leader != a:
			continue  # 무리는 첫째를 따라옴
		list.append(a)
	list.sort_custom(func(p: Actor, q: Actor): return p.p.distance_to(_spot) < q.p.distance_to(_spot))
	for a: Actor in list:
		var d := a.p.distance_to(_spot)
		var aside := _kind != "water_cam" and absf(angle_difference(_win, atan2(_spot.x - a.p.x, _spot.y - a.p.y))) > COME_WIDE
		if (d < COME_GOOD and not aside) if _kind != "water_cam" else goals.any(func(g: Vector2): return a.p.distance_to(g) < 0.8):
			continue  # 이미 창 앞에 있음
		for g: Vector2 in goals:
			var worth := _kind == "water_cam" or g.distance_to(_spot) < d - COME_GAIN or (aside and g.distance_to(_spot) < d)
			if worth and _can_go(a, g):
				guest = a
				goal = g
				_home = a.home
				_best_d = INF
				_stuck = 0.0
				_lead()
				return


static func _free(a: Actor) -> bool:
	return not a.gone and not a.intruder and not a.guest and not a.state in BUSY and a.calm <= 0.0


## 창에서 잘 보이는 자리들(좋은 차례)
func _goals(walk) -> Array:
	var out := []
	if _kind == "water_cam":
		# 렌즈 앞 1~2m의 물
		for c: Dictionary in walk.world.zone.land.cams:
			if (c.stand * Terrain.U as Vector2).distance_to(_spot) < 1.0:
				for d in [1.2, 1.6, 0.9, 2.0]:
					for off in [0.0, 0.3, -0.3]:
						out.append((c.water as Vector2) * Terrain.U + (c.look as Vector2).normalized().rotated(off) * d)
		return out
	var yaw := _win
	var eye := Vector3(walk.pos.x, walk.stand_y() + walk.cfg.eye, walk.pos.y)
	var d := COME_NEAR
	while d <= COME_FAR:
		for i in range(-4, 5):
			var a := COME_WIDE * i / 4.0
			var g := _spot + Vector2(-sin(yaw + a), -cos(yaw + a)) * d
			if _open(walk, eye, g):
				out.append([absf(d - 6.5) + absf(a) * 4.0, g])
		d += 0.75
	out.sort_custom(func(p, q): return p[0] < q[0])
	return out.map(func(p): return p[1])


## 눈에서 그 자리까지 벽이나 굵은 나무가 가리지 않는가
func _open(walk, eye: Vector3, g: Vector2) -> bool:
	if WalkWatch.blocked(walk.body, eye, Vector3(g.x, walk.body.ground(g.x, g.y) + 0.4, g.y)):
		return false
	var from := Vector2(eye.x, eye.z)
	for i in range(1, 13):
		var q := from.lerp(g, i / 12.0)
		for s: Vector3 in walk.world.solids_near(q.x, q.y):
			if q.distance_to(Vector2(s.x, s.y)) < s.z:
				return false
	return true


## 이웃 a 가 제 땅(살던 칸과 같은 갈래. 갯벌의 새는 물때를 따라 칸을 넘나드는 둘레)만 밟고 곧장 갈 수 있는 자리인가
static func _can_go(a: Actor, g: Vector2) -> bool:
	if a.move == "shore":
		if g.distance_to(a.spot) > SHORE_REACH:
			return false
	elif a.move != "swim" and a.land.tile_at(g.x, g.y) != a.land.tile_at(a.home.x, a.home.y):
		return false
	var n := maxi(1, ceili(a.p.distance_to(g) / 0.4))
	for i in range(1, n + 1):
		var q := a.p.lerp(g, float(i) / n)
		if not a.ok(q.x, q.y):
			return false
	return true


## 옮겨 오는 동안: 사는 자리를 창 앞으로 두고, 쉬거나 먹던 참이면 그쪽으로 걷게 함. 걸음과 빠르기는 저마다의 것(gait_*.gd)
func _lead() -> void:
	if not is_instance_valid(guest) or guest.gone:
		guest = null
		return
	var a := guest
	if not _free(a):
		return
	a.home = goal
	if a.move == "shore":
		a.phase = GaitShore.TIDE_EVERY  # 물때에 맞춰 자리를 옮기는 것을 잠깐 미룸
	var d := a.p.distance_to(goal)
	if d < 0.5 or _stuck > COME_STUCK:
		return  # 다 왔거나 막힘. 그 둘레에서 지내게 둠
	_stuck = _stuck + COME_EVERY if d > _best_d - 0.02 else 0.0
	_best_d = minf(_best_d, d)
	if _stuck > COME_STUCK:
		a.home = a.p
		return
	a.tgt = goal
	a.t = 3.0
	match a.move:
		"floater":
			a.state = "float"
		"swim":
			a.state = "swim"
		"amphibian":
			a.state = "swim" if a.land.is_water(a.p.x, a.p.y, 0.03 * ActorCfg.U) else "stroll"
		_:
			a.state = "stroll"


func _send_home() -> void:
	if is_instance_valid(guest):
		guest.home = _home
	guest = null


# ---------------------------------------------------------------- 4. 밖에서

func _hint(walk, dt: float) -> void:
	_out_t += dt
	_hint_t -= dt
	if _hint_t > 0.0 or _out_t < HINT_WAIT or Game.state.is_empty():
		return
	_hint_t = 0.5
	var today := int(Game.state.get("year", 1)) * 1000 + int(Game.state.get("day", 0))
	if today == _hint_day:
		return
	for s: Array in spots(walk.world):
		var kind: String = s[0]
		if walk.pos.distance_to(s[1]) > HINT_R or _been.has(kind) or not HINTS.has(kind) or _taught(walk, kind):
			continue
		_hint_day = today
		Bus.toast.emit(HINTS[kind][0], HINTS[kind][1], 0)
		return


## 첫 아침이나 해 보기가 말하는 중이거나, 이 자리의 해 보기가 곧 뜰 참인가
static func _taught(walk, kind: String) -> bool:
	var ui = walk.get_node_or_null("../../UI")
	if ui == null or ui.get("lessons") == null:
		return false
	if ui.tutorial != null and ui.tutorial.active():
		return true
	var l: UiLessons = ui.lessons
	return l.enabled() and (l.now() != "" or not (l.tried(kind) or l.later(kind)))
