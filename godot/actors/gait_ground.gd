class_name GaitGround
extends RefCounted
## 땅의 이웃(기러기, 짐승, 게). 웹 판 updGround: 먹고, 살피고, 조금씩 옮겨 다님.
## 상태: feed, idle, scan(고개 들고 살핌), stroll, rest(머묾부터), alert, away, fly(새), land.
## 새는 달아나는 거리 안으로 들어오면 날아오르고, 짐승과 게는 물러남. 4초 서 있으면 두 거리가 0.3 땅 단위로 줄어듦.

const U := ActorCfg.U


static func update(a: Actor, dt: float, P: Dictionary) -> void:
	var c := a.cfg
	var fast := bool(P.get("fast", false))
	var quiet := float(P.get("still", 0.0)) > 4.0
	var d := ActorMove.sight(a, P)
	var r_a := 0.3 * U if quiet else (c.alert_run if fast else c.alert)
	var r_b := 0.3 * U if quiet else (c.flee_run if fast else c.flee)
	var go := Vector2.ZERO
	var speed := 0.0
	if d < r_b:
		ActorMove.spook(a)
		var dir := a.p - ActorMove.person(P)
		if a.kind == "bird":
			ActorMove.start_fly(a, ActorMove.rot(dir, ((a.i % 3) - 1) * 0.35))
			return
		# 짐승마다의 버릇(ActorCfg.TRAITS, 게임 쪽 규칙): 얼어붙었다가 달아남, 지그재그, 빠르기
		var tr: Dictionary = ActorCfg.TRAITS.get(a.sp, {})
		var freeze := float(tr.get("freeze", 0.0))
		if freeze > 0.0 and a.fear < freeze:
			a.fear += dt
			a.state = "alert"
			var to2 := ActorMove.person(P) - a.p
			ActorMove.turn(a, ActorMove.face_yaw(to2.x, to2.y), dt, 4.0)
		else:
			a.state = "away"
			go = ActorMove.away(a, P, d)
			if bool(tr.get("zig", false)):
				go = go.rotated(sin(a.clock * 6.0) * 0.6)
			speed = (0.5 if a.kind == "crab" else 0.9) * U * float(tr.get("flee", 1.0))
		a.calm = 3.0
	elif d < r_a or a.calm > 0.0:
		a.calm = maxf(a.calm, 2.0) if d < r_a else a.calm - dt
		if d < r_a:  # 가라앉는 동안(calm)의 경계는 알리지 않음
			ActorMove.warn(a, P)
		a.state = "alert"
		if bool(P.get("on", false)):
			var to := ActorMove.person(P) - a.p
			ActorMove.turn(a, ActorMove.face_yaw(to.x, to.y) + (1.2 if a.kind == "bird" else 0.0), dt, 2.0)
	else:
		a.fear = 0.0
		if a.state == "alert" or a.state == "away":
			a.state = "idle"
			a.t = 1.5
		if a.t <= 0.0:
			if a.state == "feed":
				if a.rand() < 0.5:
					a.state = "scan" if a.rand() < a.scan_p() else "idle"
					a.t = (2.5 if a.stage == 1 else 1.2) + a.rand() * 2.0
				else:
					a.state = "stroll"
					a.t = 6.0
					var ang := a.rand() * TAU
					var rr := (0.15 + a.rand() * 0.4) * U
					a.tgt = a.home + Vector2(cos(ang), sin(ang)) * rr
			elif a.state == "rest":
				a.state = "feed"
				a.t = 4.0 + a.rand() * 5.0
			else:
				a.state = "rest" if a.stage >= 2 and a.rand() < 0.3 else "feed"
				a.t = (3.0 if a.stage == 1 else 5.0) + a.rand() * 5.0
		if a.state == "stroll":
			var e := a.tgt - a.p
			var l := e.length()
			if l < 0.04 * U:
				a.state = "feed"
				a.t = 4.0 + a.rand() * 4.0
			else:
				go = e / l
				var tr2: Dictionary = ActorCfg.TRAITS.get(a.sp, {})
				speed = (0.1 if a.kind == "crab" else 0.13) * U * float(tr2.get("stroll", 1.0))
				if bool(tr2.get("dash", false)):  # 달리다 멈추기: 1.2초 가운데 0.5초 달리고 쉼
					a.phase += dt
					speed = speed * 2.2 if fmod(a.phase, 1.2) < 0.5 else 0.0
					if speed == 0.0:
						go = Vector2.ZERO
	var moving := false
	if go != Vector2.ZERO:
		moving = ActorMove.step(a, go.x, go.y, speed, dt, 0.08 * U)
		if not moving and a.state == "stroll":
			a.state = "feed"
			a.t = 3.0
	if moving:
		a.mode = "move"
	elif a.state == "alert" or a.state == "away" or a.state == "scan":
		a.mode = "alert"
	elif a.state == "feed":
		a.mode = "feed"
	elif a.state == "rest":
		a.mode = "rest"
	else:
		a.mode = "idle"
	a.mode_speed = clampf(speed / (0.13 * U), 0.8, 2.2) if moving else 1.0
