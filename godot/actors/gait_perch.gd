class_name GaitPerch
extends RefCounted
## 나무에 앉는 이웃: 올빼미(소쩍새, 솔부엉이: perch)와 하늘다람쥐(glider). 웹 판 updStill 은 가만히 앉아 idle 과 rest 만 했음.
## 게임 쪽으로 더한 것: 사람이 오면 고개를 돌려 바라보고(alert), 더 가까이 가면 올빼미는 날아가고(조용하면 돌아옴) 하늘다람쥐는
## 사람에게서 가장 먼 나무로 미끄러짐. 깃듦에서는 가끔 다른 나무로 옮겨 앉음(올빼미는 날갯짓, 하늘다람쥐는 활공).
## 상태: idle(앉음), look(고개를 돌림), rest(머묾부터), hop(옮기는 중), alert(사람을 바라봄).

const U := ActorCfg.U
const OWL_SPEED := 5.0
const GLIDE_SPEED := 4.0


static func update(a: Actor, dt: float, P: Dictionary) -> void:
	if not a.hop.is_empty():
		_hop(a, dt)
		return
	var c := a.cfg
	var quiet := float(P.get("still", 0.0)) > 4.0
	var d := ActorMove.sight(a, P)
	var r_a := 0.3 * U if quiet else c.alert * 0.7
	var r_b := 0.2 * U if quiet else c.flee * 0.8
	if d < r_b:
		ActorMove.spook(a)
		if a.move == "perch" and a.flies():
			ActorMove.start_fly(a, a.p - ActorMove.person(P))
			a.perch_y = NAN
			return
		var far := _farthest(a, ActorMove.person(P))
		if far != Vector3.INF:
			_start_hop(a, far)
			return
	if d < r_a:
		ActorMove.warn(a, P)
		a.state = "alert"
		var to := ActorMove.person(P) - a.p
		if a.cling < 0:  # 매달린 몸은 돌지 않고 고개만 듦
			ActorMove.turn(a, ActorMove.face_yaw(to.x, to.y), dt, 3.0)
	else:
		if a.state == "alert":
			a.state = "idle"
			a.t = 2.0
		if a.t <= 0.0:
			a.t = 5.0 + a.rand() * 7.0
			var r := a.rand()
			if a.stage == 3 and r < 0.3 and a.perches.size() > 1:
				var tgt := _random_other(a)
				if tgt != Vector3.INF:
					_start_hop(a, tgt)
					return
			if a.state == "rest" or (a.stage < 2 and r < 0.6):
				a.state = "idle"
			elif r < 0.5:
				a.state = "look"
				a.t = 1.5 + a.rand() * 1.5
				var by := (a.rand() - 0.5) * 2.0
				if a.cling < 0:
					a.yaw += by
			else:
				a.state = "rest" if a.stage >= 2 else "idle"
	a.mode = "alert" if a.state == "alert" or a.state == "look" else ("rest" if a.state == "rest" else "idle")
	if a.cling >= 0:
		a.mode = "cling_alert" if a.mode == "alert" else "cling"
	a.mode_speed = 1.0


static func _others(a: Actor) -> Array:
	var out: Array = []
	for t: Vector3 in a.perches:
		if Vector2(t.x, t.z).distance_to(a.p) > 1.0:
			out.append(t)
	return out


static func _random_other(a: Actor) -> Vector3:
	var o := _others(a)
	return o[int(a.rand() * o.size())] if not o.is_empty() else Vector3.INF


## 사람에게서 가장 먼 앉을 자리
static func _farthest(a: Actor, person: Vector2) -> Vector3:
	var best := Vector3.INF
	var bd := -1.0
	for t: Vector3 in _others(a):
		var d := Vector2(t.x, t.z).distance_to(person)
		if d > bd:
			bd = d
			best = t
	return best


static func _start_hop(a: Actor, t: Vector3) -> void:
	var from := a.p
	var dist := from.distance_to(Vector2(t.x, t.z))
	var speed := OWL_SPEED if a.move == "perch" else GLIDE_SPEED
	a.hop = {"x0": from.x, "z0": from.y, "y0": a.perch_y if not is_nan(a.perch_y) else a.y0, "x1": t.x, "z1": t.z, "y1": t.y, "t": 0.0, "dur": maxf(0.8, dist / speed), "k": a.perches.find(t)}
	a.state = "hop"
	a.mode = "fly" if a.move == "perch" else "glide"
	a.mode_speed = 1.0


static func _hop(a: Actor, dt: float) -> void:
	var h := a.hop
	h.t = float(h.t) + dt
	var u := minf(1.0, float(h.t) / float(h.dur))
	var from := Vector2(h.x0, h.z0)
	var to := Vector2(h.x1, h.z1)
	a.p = from.lerp(to, u)
	var y := lerpf(float(h.y0), float(h.y1), u)
	if a.move == "perch":
		y += sin(u * PI) * 0.6  # 올빼미는 날아오르며 옮김
		a.pitch = -0.2 * sin(u * PI)
		a.mode = "fly"
	else:
		a.pitch = -0.3 * sin(u * PI)  # 하늘다람쥐는 활공
		a.mode = "cling" if a.cling >= 0 and u > 0.78 else "glide"  # 닿기 조금 전에 막을 접고 줄기를 쥠
	a.perch_y = y
	a.yaw = ActorMove.face_yaw(to.x - from.x, to.y - from.y)
	a.mode_speed = 1.0
	if u >= 1.0:
		a.hop = {}
		a.state = "idle"
		a.t = 4.0 + a.rand() * 4.0
		a.pitch = 0.0
		if a.cling >= 0:
			a.hold(int(h.k))
