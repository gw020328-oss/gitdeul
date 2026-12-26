class_name GaitFloater
extends RefCounted
## 물에 떠 있는 새(큰고니, 청둥오리, 원앙). 웹 판 updFloater.
## 상태: float(떠 있음), dip(고개를 물에 묻고 먹음. 머묾부터), scan(고개 들고 살핌), rest(물에서 쉼), alert(경계), fly, land.
## 알아채는 거리 1.3, 달아나는 거리 0.9(땅 단위). 사람이 오면 조용히 물러나고, 뛰어오면 물을 차고 날아오름.

const U := ActorCfg.U


static func update(a: Actor, dt: float, P: Dictionary) -> void:
	var c := a.cfg
	var fast := bool(P.get("fast", false))
	var d := ActorMove.sight(a, P)
	var r_a := c.alert_run * 0.8 if fast else 1.3 * U
	var r_b := c.flee_run * 0.8 if fast else 0.9 * U
	var want_feed := 0.0
	var want_alert := 0.0
	var go := Vector2.ZERO
	var speed := 0.0
	if d < r_b and fast and a.flies():
		ActorMove.spook(a)  # 뛰어오면 물을 차고 날아오름
		ActorMove.start_fly(a, ActorMove.rot(a.p - ActorMove.person(P), (a.i - 1) * 0.3))
		return
	if d < r_a:
		ActorMove.warn(a, P)
		a.state = "alert"
		want_alert = 1.0
		if d < r_b:
			go = ActorMove.away(a, P, d)
			speed = 0.1 * U
			ActorMove.spook(a)
		a.t = 2.0
	else:
		if a.state == "alert":
			a.state = "float"
			a.t = 1.5
		if a.t <= 0.0:
			if a.state == "dip" or a.state == "rest" or not a.may("feed"):
				var next := "float"
				if a.rand() < a.scan_p() * 0.5:
					next = "scan"
				elif not a.meshy and a.may("rest") and a.gate("rest") != 0 and a.rand() < 0.35:
					next = "rest"
				a.state = next
				a.t = 5.0 + a.rand() * 6.0
				var ang := a.rand() * TAU
				var rr := (0.1 + a.rand() * 0.3) * U
				a.tgt = a.home + Vector2(cos(ang), sin(ang)) * rr
			else:
				a.state = "dip"
				a.t = 2.5 + a.rand() * 2.5
		if a.state == "dip":
			want_feed = 0.92 + 0.08 * sin(a.clock * 3.1)
		if a.state == "scan":
			want_alert = 0.8
		if a.state != "dip" and a.state != "rest":
			var e := a.tgt - a.p
			var l := e.length()
			if l > 0.04 * U:
				go = e / l
				speed = 0.035 * U
	var moving := false
	if go != Vector2.ZERO:
		var look := (a.h if a.h > 0.0 else 0.15 * U) * 0.8
		moving = ActorMove.step(a, go.x, go.y, speed, dt, look, 1.2)
	a.mode = "alert" if want_alert > 0.5 else ("feed" if want_feed > 0.0 else ("rest" if a.state == "rest" else ("move" if moving else "idle")))
	a.mode_speed = 1.0
