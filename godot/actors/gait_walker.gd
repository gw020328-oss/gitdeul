class_name GaitWalker
extends RefCounted
## 걷는 새(두루미, 황새). 웹 판 updWalker.
## 상태: feed(먹이 찾기), look/scan(고개 들고 살핌), stroll(느긋하게 걸음), dance(두루미의 춤, 깃듦), alert(경계), away(물러남), fly, land.
## 사람이 다가오면 정한 거리(알아채기 1.35 땅 단위)에서 경계하고, 더 다가오면(달아나기 0.85) 물러나며, 뛰어오면 날아오름.
## 4초 넘게 가만히 서 있으면 경계를 품(알아채는 거리 0, 달아나는 거리 0.4).

const U := ActorCfg.U


static func update(a: Actor, dt: float, P: Dictionary) -> void:
	var c := a.cfg
	var fast := bool(P.get("fast", false))
	var quiet := float(P.get("still", 0.0)) > 4.0
	var r_a := 0.0 if quiet else (c.alert_run if fast else c.alert)
	var r_b := 0.4 * U if quiet else (c.flee_run if fast else c.flee)
	var d := ActorMove.sight(a, P)
	var want_feed := 0.0
	var want_alert := 0.0
	var go := Vector2.ZERO
	var speed := 0.0
	a.alt = 0.0
	if d < r_b and fast and a.flies():
		ActorMove.spook(a)  # 뛰어오면 날아오름
		ActorMove.start_fly(a, ActorMove.rot(a.p - ActorMove.person(P), (a.i - 1) * 0.3))
		return
	if d < r_b:
		a.state = "away"
		go = ActorMove.away(a, P, d)
		speed = (0.85 if d < 0.45 * U else 0.45) * U
		want_alert = 1.0
		a.calm = 3.0
		ActorMove.spook(a)
	elif d < r_a or a.calm > 0.0:
		a.calm = maxf(a.calm, 2.0) if d < r_a else a.calm - dt
		want_alert = 1.0
		if d < r_a:  # 가라앉는 동안(calm)의 경계는 알리지 않음
			ActorMove.warn(a, P)
		a.state = "alert"
	else:
		if a.state == "alert" or a.state == "away":
			a.state = "look"
			a.t = 1.5
		if a.t <= 0.0:
			if a.state == "feed":
				if a.stage == 3 and a.sp == "crane" and a.rand() < 0.35:
					a.state = "dance"
					a.t = 4.0
				elif a.rand() < 0.5 or not a.may("stroll"):
					a.state = "scan" if a.rand() < a.scan_p() else "look"  # 들름에서는 고개를 들고 살핀다(번갈아 경계)
					a.t = (2.5 if a.stage == 1 else 1.5) + a.rand() * 2.5
				else:
					a.state = "stroll"
					a.t = 7.0
					var ang := a.rand() * TAU
					var rr := (0.25 + a.rand() * 0.45) * U
					a.tgt = a.home + Vector2(cos(ang), sin(ang)) * rr
			else:
				a.state = "feed"
				a.t = (3.0 if a.stage == 1 else 5.0) + a.rand() * 6.0
		if a.state == "feed":
			want_feed = 0.9 + 0.1 * sin(a.clock * 4.6)
		if a.state == "scan":
			want_alert = 0.85
		if a.state == "dance":
			want_alert = 0.5 + 0.5 * sin(a.clock * 5.0)
			a.alt = absf(sin(a.clock * 4.2)) * 0.05 * U
			a.yaw += dt * 1.4 * (1.0 if a.i % 2 == 1 else -1.0)
		if a.state == "stroll":
			var e := a.tgt - a.p
			var l := e.length()
			if l < 0.05 * U:
				a.state = "feed"
				a.t = 5.0 + a.rand() * 5.0
			else:
				go = e / l
				speed = 0.15 * U
	var moving := false
	if go != Vector2.ZERO:
		moving = ActorMove.step(a, go.x, go.y, speed, dt, 0.15 * U)
		if not moving and a.state == "stroll":
			a.state = "feed"
			a.t = 4.0
	a.walking += ((1.0 if moving else 0.0) - a.walking) * minf(1.0, dt * 6.0)
	if moving:
		a.ph += dt * (speed / U) * 18.5
	if a.state == "alert" and a.prev != "alert" and a.prev != "away":
		a.alerted.emit()
	a.prev = a.state
	a.mode = "move" if moving else ("alert" if want_alert > 0.5 else ("feed" if want_feed > 0.0 else "idle"))
	# 걷는 빠르기에 맞춘 걸음: 두루미와 황새(Meshy)는 0.4 m/s 에서 한 바퀴 2.26초
	a.mode_speed = clampf(speed / (0.15 * U), 0.5, 6.0) if moving else 1.0
