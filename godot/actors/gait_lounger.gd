class_name GaitLounger
extends RefCounted
## 누워 쉬는 이웃(점박이물범). 웹 판은 가만히 idle 과 rest 만 했음. 게임 쪽으로 더한 것: 사람이 오면 고개를 들어 바라보고(alert),
## 달아나는 거리 안으로 오면 가까운 물로 기어가 들어가 사라짐(Actor.returns), 조용하면 물에서 나와 누웠던 자리(Actor.hole)로 돌아가 다시 누움.
## 물에서는 바닥을 따라 내려가 몸이 다 잠기는 깊이(DEEP)에서 사라지고 그 자리에서 다시 나옴. 물낯에서 툭 사라지지 않게.
## 상태: rest(누움), idle, scan(고개를 듦), alert, flee(물로), haul(자리로 돌아감).

const U := ActorCfg.U
const FLEE_SPEED := 1.0
const DEEP := 0.5
const REACH := 12.0


static func update(a: Actor, dt: float, P: Dictionary) -> void:
	if a.hole == Vector2.ZERO:
		a.hole = a.p  # 누운 자리
	var c := a.cfg
	var quiet := float(P.get("still", 0.0)) > 4.0
	var d := ActorMove.sight(a, P)
	var r_a := 0.4 * U if quiet else c.alert * 1.3
	var r_b := 0.3 * U if quiet else c.flee
	var go := Vector2.ZERO
	var speed := 0.0
	# 밀물에 누운 바위가 잠기면 물로 들어가 물이 빠질 때까지 나오지 않음
	var rock_flooded := a.hole != Vector2.ZERO and a.land.covered(a.hole, 0.05)
	if d < r_b or a.state == "flee" or rock_flooded:
		if a.state != "flee":
			if d < r_b:  # 사람이 가까이 왔을 때만 놀람. 바위가 잠겨 스스로 물로 가는 것은 세지 않음
				ActorMove.spook(a)
			a.state = "flee"
			var w := a.land.nearest_water(a.p, REACH, DEEP, 0.75, true)
			if w == Vector2.INF:
				w = a.land.nearest_water(a.p, REACH, 0.1, 0.75, true)
			a.tgt = w if w != Vector2.INF else a.p + ActorMove.away(a, P, d).normalized() * REACH
		if a.land.depth(a.p.x, a.p.y) > DEEP or (a.p.distance_to(a.tgt) < 0.3 and a.land.covered(a.p, 0.03 * U)):
			a.spot = a.p
			a.state = "dive"
			a.gone = true
			a.visible = false
			a.returns = true
			a.back = c.return_after * 1.5
			return
		var dir := a.tgt - a.p
		if dir.length() > 1e-6:
			go = dir.normalized()
			speed = FLEE_SPEED
	elif d < r_a:
		ActorMove.warn(a, P)
		a.state = "alert"
		var to := ActorMove.person(P) - a.p
		ActorMove.turn(a, ActorMove.face_yaw(to.x, to.y), dt, 2.0)
	elif a.p.distance_to(a.hole) > 0.5 and a.state != "haul":
		a.state = "haul"  # 물에서 나와(오다가 멈칫했으면 거기서) 누웠던 자리로
	elif a.state == "haul":
		var e := a.hole - a.p
		if e.length() < 0.2:
			a.state = "rest"
			a.t = 10.0 + a.rand() * 10.0
		else:
			go = e.normalized()
			speed = 0.5
	else:
		if a.state == "alert":
			a.state = "idle"
			a.t = 2.0
		if a.t <= 0.0:
			var r := a.rand()
			if a.state == "rest" or (a.stage < 2 and r < 0.5):
				a.state = "idle"
				a.t = 3.0 + a.rand() * 3.0
			elif r < 0.25:
				a.state = "scan"
				a.t = 2.0
			else:
				a.state = "rest" if a.stage >= 2 else "idle"
				a.t = 10.0 + a.rand() * 15.0
	var moving := false
	if go != Vector2.ZERO:
		moving = ActorMove.step(a, go.x, go.y, speed, dt, 0.1 * U, 2.0)
	if moving:
		a.mode = "move"
	elif a.state == "alert" or a.state == "scan" or a.state == "flee":
		a.mode = "alert"
	elif a.state == "rest":
		a.mode = "rest"
	else:
		a.mode = "idle"
	a.mode_speed = clampf(speed / 0.5, 1.0, 2.5) if moving else 1.0
