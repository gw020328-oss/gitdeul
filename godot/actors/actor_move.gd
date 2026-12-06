class_name ActorMove
extends RefCounted
## 움직임 갈래들이 함께 쓰는 것(웹 판 actors.js): 사람이 눈에 드는가, 걷기, 돌기, 놀라기, 날아오르기와 내려앉기.
## 자리와 거리는 미터. 웹 판의 땅 단위 숫자는 U(2.7)를 곱해 씀.

const U := ActorCfg.U


## 사람이 이웃의 눈에 드는가. 걷는 화면이 아니거나(on 거짓) 탐조대 안(hide)이면 알아채지 않음
static func near(P: Dictionary) -> bool:
	return bool(P.get("on", false)) and not bool(P.get("hide", false))


static func person(P: Dictionary) -> Vector2:
	return Vector2(float(P.get("x", 0.0)), float(P.get("z", 0.0)))


## 사람까지의 거리를 (단계 x 길 위 배율)로 나눈 값. 알아채는 거리와 달아나는 거리와 견줌. 눈에 안 들면 99.
## 길 위(k 0.6)에서는 값이 커져서 가까이 가야 알아챔
static func sight(a: Actor, P: Dictionary) -> float:
	if not near(P):
		return 99.0
	var k := float(P.get("k", 1.0))
	if k == 0.0:
		k = 1.0
	return a.p.distance_to(person(P)) / (a.wary * k)


## 사람에게서 멀어지는 쪽. 웹 판은 거리 d 로 나눠서(길이가 d 를 따름) 빠르기가 단계와 길 배율을 탐
static func away(a: Actor, P: Dictionary, d: float) -> Vector2:
	return (a.p - person(P)) / (d if d != 0.0 else 1.0)


## 몸이 앞을 보는 쪽(모형의 앞은 +Z)
static func face_yaw(mx: float, mz: float) -> float:
	return atan2(mx, mz)


static func turn(a: Actor, ty: float, dt: float, rate: float) -> void:
	var dy := ty - a.yaw
	dy = atan2(sin(dy), cos(dy))
	a.yaw += dy * minf(1.0, dt * rate)


## 한 걸음. 막히면 옆으로 비켜 감. look 은 내다보는 거리(m). 움직였으면 참
static func step(a: Actor, mx: float, mz: float, speed: float, dt: float, look: float, rate: float = 3.5) -> bool:
	for ang: float in [0.0, 0.9, -0.9, 1.7, -1.7]:
		var c := cos(ang)
		var s := sin(ang)
		var dx := mx * c - mz * s
		var dz := mx * s + mz * c
		var nx := a.p.x + dx * speed * dt
		var nz := a.p.y + dz * speed * dt
		if a.ok(nx + dx * look, nz + dz * look):
			a.p = Vector2(nx, nz)
			turn(a, face_yaw(dx, dz), dt, rate)
			return true
	return false


## 놀람. 오늘 처음이면 규칙(Sim.spooked)이 편안함을 깎고 알림(Bus.spooked)이 감
static func spook(a: Actor) -> void:
	if Game.sim != null and Game.sim.spooked(a.sp):
		Bus.spooked.emit(a.sp)


# ---------------------------------------------------------------- 날기와 내려앉기
# 간단한 모형의 새는 fly 몸짓으로 날개를 펴고 퍼덕임. 그림에서 만든 모형(두루미, 황새, 큰고니)은 나는 자세가 없어
# 날아오르는 순간 같은 종의 간단한 모형으로 바꿈.


## 웹 판 (dx cos s - dz sin s, dx sin s + dz cos s)
static func rot(v: Vector2, s: float) -> Vector2:
	return Vector2(v.x * cos(s) - v.y * sin(s), v.x * sin(s) + v.y * cos(s))


static func start_fly(a: Actor, dir: Vector2, leaving: bool = false) -> void:
	if a.state == "fly":
		return
	a.leaving = leaving
	a.swap_to_simple()
	var d := dir.normalized() if dir.length() > 1e-9 else Vector2(1.0, 0.0)
	var height: float = ActorModels.info(ActorModels.path_for(a.sp, false)).get("height", 0.5)
	var big := height > 0.9
	a.fly = {"fx": d.x, "fz": d.y, "fv": 0.1 * U, "vmax": (1.5 if big else 1.9) * U, "climb": (0.5 if big else 0.7) * U, "ft": 0.0}
	a.state = "fly"
	a.mode = "fly"
	a.land_info = {}
	a.base_y = a.y0
	a.visible = true


## 처음에는 낮게 달리듯 뜨고, 날갯짓이 붙으면 빠르게 올라감
static func upd_fly(a: Actor, dt: float) -> void:
	var f := a.fly
	f.ft = float(f.ft) + dt
	f.fv = minf(float(f.vmax), float(f.fv) + dt * 1.25 * U)
	a.alt += dt * minf(float(f.climb), 0.06 * U + float(f.ft) * float(f.climb) * 0.55)
	a.p += Vector2(float(f.fx), float(f.fz)) * float(f.fv) * dt
	turn(a, face_yaw(float(f.fx), float(f.fz)), dt, 7.0)
	a.pitch += (-0.26 - a.pitch) * minf(1.0, dt * 2.5)
	a.mode = "fly"
	a.mode_speed = 1.0
	if float(f.ft) > a.cfg.fly_time or a.p.length() > a.land.zone_r() + 9.0 * U:
		a.gone = true
		a.visible = false
		if not a.leaving and not a.swapped:
			a.returns = true
			a.back = a.cfg.return_after  # 놀라서 날아간 새는 조용해지면 돌아옴


## 멀리서 날아와 제자리에 내려앉음
static func start_land(a: Actor) -> void:
	var ang := a.rand() * TAU
	var dist := (3.0 + a.rand() * 1.5) * U
	a.land_info = {
		"x0": a.p.x + cos(ang) * dist, "z0": a.p.y + sin(ang) * dist, "x1": a.p.x, "z1": a.p.y,
		"h": (1.3 + a.rand() * 0.6) * U, "t": -(a.i * 0.4 + a.rand() * 0.5), "dur": 3.2 + a.rand() * 0.6,
	}
	a.base_y = a.y0
	a.state = "land"
	a.mode = "fly"
	a.p = Vector2(a.land_info.x0, a.land_info.z0)
	a.alt = float(a.land_info.h)
	a.visible = false


static func upd_land(a: Actor, dt: float) -> void:
	var L := a.land_info
	L.t = float(L.t) + dt
	if float(L.t) < 0.0:
		return
	var u := minf(1.0, float(L.t) / float(L.dur))
	var e := 1.0 - (1.0 - u) * (1.0 - u)
	a.visible = true
	var from := Vector2(L.x0, L.z0)
	var to := Vector2(L.x1, L.z1)
	a.p = from + (to - from) * e
	a.alt = float(L.h) * pow(1.0 - u, 1.6)
	a.yaw = face_yaw(to.x - from.x, to.y - from.y)
	a.pitch = -0.3 * smoothstep(0.55, 1.0, u) * (1.0 - smoothstep(0.93, 1.0, u))
	a.mode = "fly" if u < 0.94 else "idle"
	a.mode_speed = 1.0
	if u >= 1.0:
		a.state = "idle"
		a.t = 1.0 + a.rand() * 2.0
		a.alt = 0.0
		a.pitch = 0.0
		a.land_info = {}


## 날아가 버린 이웃: 가만히 서 있거나 멀리 떨어져 있으면 제자리로 돌아와 내려앉음
static func update_gone(a: Actor, dt: float, P: Dictionary) -> void:
	if not a.returns:
		return
	if not bool(P.get("on", false)) or float(P.get("still", 0.0)) > 1.0 or person(P).distance_to(a.spot) > 3.2 * U:
		a.back -= dt
	# 구멍이나 바위가 아직 물에 잠겼으면(바닷가 밀물) 나오지 않고 기다림
	if a.back <= 0.0 and (a.move == "burrower" and a.land.covered(a.spot) or a.move == "lounger" and a.hole != Vector2.ZERO and a.land.covered(a.hole, 0.05)):
		a.back = 0.5
	if a.back <= 0.0:
		a.returns = false
		a.gone = false
		a.p = a.spot
		a.alt = 0.0
		a.pitch = 0.0
		a.state = "idle"
		a.base_y = NAN
		a.place()
		if a.flies():
			start_land(a)
		else:
			a.visible = true  # 날지 못하는 이웃(잠수한 수달, 숨은 게, 물로 들어간 물범)은 그 자리에서 다시 나옴
			a.t = 1.0 + a.rand() * 2.0
