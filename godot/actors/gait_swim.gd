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
				# 집 둘레에서 고르되, 뭍이면 몇 번 더 고름(물가에 머리를 대고 밀지 않게). 끝내 없으면 그 자리
				var pick := a.p
				for tries in 6:
					var ang := a.rand() * TAU
					var rr := (0.1 + a.rand() * 0.4) * U
					var q := a.home + Vector2(cos(ang), sin(ang)) * rr
					if a.ok(q.x, q.y):
						pick = q
						break
				a.tgt = pick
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


## 사람(또는 우두머리)에게서 멀어지는 쪽으로 0.6~1.2 땅 단위 튀어 나감. spread 라디안만큼 어긋나게.
## 그쪽이 뭍이면 물가에 머리를 박지 않도록 물 안으로 이어지는 쪽을 고름: 멀어지는 쪽에서 가까운 각부터 양옆으로 돌려 보고,
## 길이도 줄여 봄. 사람 쪽(뒤로 90도 넘게)으로는 가지 않음. 물 안의 쪽이 없으면 짧게 제자리에서 튐
const DART_TURNS: Array[float] = [0.0, 0.35, -0.35, 0.7, -0.7, 1.05, -1.05, 1.4, -1.4]


static func _dart(a: Actor, away_v: Vector2, spread: float) -> void:
	var dir := away_v.normalized() if away_v.length() > 1e-6 else Vector2.from_angle(a.rand() * TAU)
	dir = dir.rotated((a.rand() - 0.5) * 2.0 * spread)
	var dist := (0.6 + a.rand() * 0.6) * U
	a.state = "dart"
	a.t = 2.0
	for k: float in [1.0, 0.6, 0.35]:
		for ang: float in DART_TURNS:
			var d := dir.rotated(ang)
			if _wet_path(a, d, dist * k):
				a.tgt = a.p + d * dist * k
				return
	a.tgt = a.p + dir * 0.15 * U


## a.p 에서 d 쪽으로 len 만큼 가는 길이 물고기가 설 수 있는 물 안인가(네 점을 봄)
static func _wet_path(a: Actor, d: Vector2, len: float) -> bool:
	for f: float in [0.25, 0.5, 0.75, 1.0]:
		var q := a.p + d * len * f
		if not a.ok(q.x, q.y):
			return false
	return true
