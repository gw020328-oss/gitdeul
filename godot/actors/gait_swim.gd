class_name GaitSwim
extends RefCounted
## 물고기(틀만 맞춰 둠. 냇가의 물고기와 물빛은 G12). 웹 판 updSwim: 물속을 천천히 돎. 뛰어서 다가오면 흩어짐.

const U := ActorCfg.U


static func update(a: Actor, dt: float, P: Dictionary) -> void:
	if ActorMove.near(P) and bool(P.get("fast", false)):
		var dir := a.p - ActorMove.person(P)
		var d := dir.length()
		if d < 1.1 * U:
			ActorMove.spook(a)
			a.tgt = a.p + dir / (d if d != 0.0 else 1.0) * 0.6 * U
			a.t = 2.0
	if a.t <= 0.0:
		a.t = 2.0 + a.rand() * 4.0
		var ang := a.rand() * TAU
		var rr := (0.1 + a.rand() * 0.4) * U
		a.tgt = a.home + Vector2(cos(ang), sin(ang)) * rr
	var e := a.tgt - a.p
	var l := e.length()
	var moving := false
	if l > 0.03 * U:
		moving = ActorMove.step(a, e.x / l, e.y / l, 0.12 * U, dt, 0.06 * U, 2.5)
	a.mode = "move" if moving else "idle"
	a.mode_speed = 1.0
