class_name GaitSwim
extends RefCounted
## 물고기(냇가의 어름치, 감돌고기, 쏘가리, 은어, 피라미, 참갈겨니, 버들치와 불청객 배스, 블루길).
## 상태: swim(느리게 헤엄), idle(멈춤), feed(바닥 훑기. 바닥에 사는 물고기), dart(놀라 튀어 나감).
## 웹 판 updSwim 은 물고기마다 제멋대로 돌고 사람이 뛰어서 1.1 땅 단위 안으로 오면 흩어짐. 그것은 그대로이고(놀람 알림도 그때만),
## 게임 쪽으로 더한 것: 무리 짓는 종(ActorCfg.SCHOOL)은 첫째를 따라 돌고, 걸어서 달아나는 거리(0.85) 안으로 가도 흩어짐(알림 없음),
## 우두머리가 튀면 무리가 함께 튐, 바닥에 사는 종은 가끔 바닥을 훑음. 서는 깊이는 Actor._fish_y 와 ActorCfg.FISH_LEVEL.

const U := ActorCfg.U
const SWIM_SPEED := 0.12 * U
const DART_SPEED := 1.2


static func update(a: Actor, dt: float, P: Dictionary) -> void:
	var near_p := ActorMove.near(P)
	var run_scare := near_p and bool(P.get("fast", false)) and a.p.distance_to(ActorMove.person(P)) < 1.1 * U  # 웹 판
	var walk_scare := ActorMove.sight(a, P) < a.cfg.flee * 0.8  # 게임 쪽으로 더함
	if a.state != "dart":
		if run_scare:
			ActorMove.spook(a)
		if run_scare or walk_scare:
			_dart(a, a.p - ActorMove.person(P), 0.3)
		elif a.leader != null and a.leader.state == "dart":
			_dart(a, a.leader.tgt - a.leader.p, 0.5)
	var moving := false
	var speed := SWIM_SPEED
	if a.state == "dart":
		speed = DART_SPEED
		var e := a.tgt - a.p
		if e.length() < 0.25 or a.t <= 0.0:
			a.state = "swim"
			a.t = 1.0 + a.rand() * 2.0
		else:
			moving = ActorMove.step(a, e.x / e.length(), e.y / e.length(), speed, dt, 0.06 * U, 6.0)
			if not moving:
				a.state = "swim"
				a.t = 0.5
	elif a.leader != null and a.leader != a:
		# 무리: 우두머리 둘레의 자기 자리를 따라 돎. 멀어지면 빨리
		var ang := a.i * 2.4 + a.clock * 0.05
		var ring := (0.4 + 0.12 * a.i) * 1.0
		var goal := a.leader.p + Vector2(cos(ang), sin(ang)) * ring
		var e := goal - a.p
		var l := e.length()
		if l > 0.15:
			speed = SWIM_SPEED * (1.0 + minf(2.0, l / 1.5))
			moving = ActorMove.step(a, e.x / l, e.y / l, speed, dt, 0.06 * U, 2.5)
		a.state = "swim"
	else:
		if a.t <= 0.0:
			var r := a.rand()
			var bottom := float(ActorCfg.FISH_LEVEL.get(a.sp, 0.5)) > 0.7
			if a.state == "swim" and r < 0.3:
				a.state = "idle"
				a.t = 1.0 + a.rand() * 2.0
			elif a.state == "swim" and bottom and r < 0.55:
				a.state = "feed"
				a.t = 2.0 + a.rand() * 2.0
			else:
				a.state = "swim"
				a.t = 2.0 + a.rand() * 4.0
				var ang := a.rand() * TAU
				var rr := (0.1 + a.rand() * 0.4) * U
				a.tgt = a.home + Vector2(cos(ang), sin(ang)) * rr
		if a.state == "swim":
			var e := a.tgt - a.p
			var l := e.length()
			if l > 0.03 * U:
				moving = ActorMove.step(a, e.x / l, e.y / l, speed, dt, 0.06 * U, 2.5)
	if a.state == "dart" or (moving and a.state == "swim"):
		a.mode = "move"
	elif a.state == "feed":
		a.mode = "feed"
	else:
		a.mode = "idle"
	a.mode_speed = clampf(speed / SWIM_SPEED, 0.6, 4.0) if a.mode == "move" else 1.0


## 사람(또는 우두머리)에게서 멀어지는 쪽으로 0.6~1.2 땅 단위 튀어 나감. spread 라디안만큼 어긋나게
static func _dart(a: Actor, away_v: Vector2, spread: float) -> void:
	var dir := away_v.normalized() if away_v.length() > 1e-6 else Vector2.from_angle(a.rand() * TAU)
	dir = dir.rotated((a.rand() - 0.5) * 2.0 * spread)
	a.state = "dart"
	a.tgt = a.p + dir * (0.6 + a.rand() * 0.6) * U
	a.t = 2.0
