class_name GaitBurrower
extends RefCounted
## 갯벌의 게(달랑게, 농게, 엽낭게, 칠게). 웹 판은 땅의 이웃(ground)으로 걸었고, 게임 쪽으로 구멍을 더함.
## 구멍(Actor.spot)에서 나와 가까이에서 먹이를 훑고(feed) 옆으로 걸어(scuttle) 자리를 옮기다가, 사람이 다가오면 구멍으로 달려가
## 숨음(hide, 안 보임). 사람이 조용하면 구멍에서 다시 나옴(Actor.returns). 농게 수컷은 가끔 집게를 흔듦(claw: alert 몸짓).
## 게는 옆으로 걸음: 몸이 가는 쪽의 직각을 봄.
## 단계(Actor.stage)마다 몸짓이 다름(species.json stages): 들름은 구멍 곁에서 자주 멈춰 살피고(peek) 멀리 안 감,
## 머묾은 구멍에서 나와 둘레를 훑고 옮겨 다님, 깃듦은 더 넓게 퍼져 다님. 농게의 집게 흔들기는 머묾부터(짝 부르기, 도감 실제 이야기).

const U := ActorCfg.U
const RUN_SPEED := 1.3
## 달랑게끼리 두는 틈(m). 받은 모형은 둘이 겹치면 눈 넷 달린 한 마리로 보임. 구멍으로 숨으러 달릴 때는 안 봄
const APART := 0.42


static func update(a: Actor, dt: float, P: Dictionary) -> void:
	var c := a.cfg
	var quiet := float(P.get("still", 0.0)) > 4.0
	var d := ActorMove.sight(a, P)
	var r_a := 0.25 * U if quiet else c.alert * 0.8
	var r_b := 0.2 * U if quiet else c.flee * 0.7
	var go := Vector2.ZERO
	var speed := 0.0
	# 밀물에 구멍이 잠기면 구멍으로 들어가 물이 빠질 때까지 숨음
	var flooded := a.land.covered(a.spot)
	if d < r_b or a.state == "hide" or flooded:
		if a.state != "hide":
			if d < r_b:  # 사람이 가까이 왔을 때만 놀람. 물이 차서 스스로 숨는 것은 세지 않음
				ActorMove.spook(a)
			a.state = "hide"
		var e := a.spot - a.p
		if e.length() < 0.12:
			a.state = "hidden"
			a.gone = true
			a.visible = false
			a.returns = true
			a.back = c.return_after * 0.6
			return
		go = e.normalized()
		speed = RUN_SPEED
	elif d < r_a:
		ActorMove.warn(a, P)
		a.state = "alert"
		var to := ActorMove.person(P) - a.p
		ActorMove.turn(a, ActorMove.face_yaw(to.x, to.y), dt, 4.0)
	else:
		if a.state == "alert":
			a.state = "feed"
			a.t = 1.5
		if a.t <= 0.0:
			var r := a.rand()
			var reach: Vector2 = [Vector2(0.03, 0.07), Vector2(0.08, 0.25), Vector2(0.1, 0.4)][clampi(a.stage, 1, 3) - 1]
			if a.stage == 1 and r < 0.45:
				a.state = "peek"  # 구멍 곁에서 멈춰 둘레를 살핌
				a.t = 2.0 + a.rand() * 2.0
			elif a.sp == "fiddler" and a.stage >= 2 and r < 0.2:
				a.state = "claw"
				a.t = 1.5
			elif r < 0.55 or (a.stage >= 3 and r < 0.7):
				a.state = "scuttle"
				a.t = 3.0
				var ang := a.rand() * TAU
				a.tgt = a.spot + Vector2.from_angle(ang) * (reach.x + a.rand() * (reach.y - reach.x)) * U
				for k in 8:
					if mates(a, a.tgt, APART).is_empty():
						break
					a.tgt = a.spot + Vector2.from_angle(a.rand() * TAU) * (reach.x + a.rand() * (reach.y - reach.x)) * U
			else:
				a.state = "feed"
				a.t = 3.0 + a.rand() * 3.0
		if a.state == "scuttle":
			var e2 := a.tgt - a.p
			if e2.length() < 0.05:
				a.state = "feed"
				a.t = 3.0
			else:
				go = e2.normalized()
				speed = 0.1 * U
	if a.state == "scuttle" and go != Vector2.ZERO and mates(a, a.p, APART).any(func(o: Actor) -> bool: return go.dot(o.p - a.p) > 0.0):
		go = Vector2.ZERO  # 앞에 다른 달랑게가 있으면 멈춰 먹음
		a.state = "feed"
		a.t = 1.0 + a.rand() * 2.0
	var moving := false
	if go != Vector2.ZERO:
		moving = ActorMove.step(a, go.x, go.y, speed, dt, 0.04 * U, 10.0)
		if moving:
			a.yaw = ActorMove.face_yaw(go.x, go.y) + PI / 2.0  # 옆으로 걸음
		elif a.state == "scuttle":
			a.state = "feed"
			a.t = 2.0
	if moving:
		a.mode = "move"
	elif a.state == "alert" or a.state == "claw" or a.state == "peek":
		a.mode = "alert"
	elif a.state == "feed":
		a.mode = "feed"
	else:
		a.mode = "idle"
	a.mode_speed = clampf(speed / (0.1 * U), 1.0, 4.0) if moving else 1.0


## q 에서 gap 안에 나와 있는 다른 달랑게들. 다른 게는 늘 빈 목록(예전대로 움직임)
static func mates(a: Actor, q: Vector2, gap: float) -> Array[Actor]:
	var out: Array[Actor] = []
	if a.sp != "ghostcrab" or a.get_parent() == null:
		return out
	for n in a.get_parent().get_children():
		var o := n as Actor
		if o != null and o != a and o.sp == a.sp and not o.gone and o.p.distance_to(q) < gap:
			out.append(o)
	return out
