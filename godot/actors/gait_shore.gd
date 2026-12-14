class_name GaitShore
extends RefCounted
## 갯벌의 새(저어새, 왜가리, 넓적부리도요). 웹 판은 땅의 이웃(ground)으로 걸었음. 게임 쪽으로 더한 것:
## 물때에 따라 먹는 자리를 옮김(20초마다 물가에서 물때에 맞는 거리로: 썰물이면 물가에서 1m, 밀물이면 9m 떨어진 높은 곳),
## 종마다 먹는 법(ActorCfg.TRAITS): 저어새는 걸으며 부리를 저음(sweep), 왜가리는 오래 서서 노리다 한 번 찌름(stalk), 도요는 달리다 멈춤(dash).
## 사람이 달아나는 거리 안으로 오면 날아오름(웹 판 ground 의 새와 같음, 조용하면 돌아옴). 얕은 물(0.32m 안)까지는 걸어 들어감.
## 물때 값은 ActorLand.tide_level()(바닷가 땅 쪽이 서면 tide_fn 에 꽂음). 상태: feed, stalk, strike, sweep, stroll, rest, alert, look.

const U := ActorCfg.U
const TIDE_EVERY := 20.0


static func update(a: Actor, dt: float, P: Dictionary) -> void:
	var c := a.cfg
	var tr: Dictionary = ActorCfg.TRAITS.get(a.sp, {})
	var fast := bool(P.get("fast", false))
	var quiet := float(P.get("still", 0.0)) > 4.0
	var d := ActorMove.sight(a, P)
	var r_a := 0.3 * U if quiet else (c.alert_run if fast else c.alert)
	var r_b := 0.3 * U if quiet else (c.flee_run if fast else c.flee)
	# 물때에 따라 먹는 자리를 옮김
	a.phase -= dt
	if a.phase <= 0.0:
		a.phase = TIDE_EVERY
		retarget_home(a)
	var go := Vector2.ZERO
	var speed := 0.0
	if d < r_b:
		ActorMove.spook(a)
		ActorMove.start_fly(a, ActorMove.rot(a.p - ActorMove.person(P), ((a.i % 3) - 1) * 0.35))
		return
	elif d < r_a or a.calm > 0.0:
		a.calm = maxf(a.calm, 2.0) if d < r_a else a.calm - dt
		if d < r_a:  # 가라앉는 동안(calm)의 경계는 알리지 않음
			ActorMove.warn(a, P)
		a.state = "alert"
		var to := ActorMove.person(P) - a.p
		ActorMove.turn(a, ActorMove.face_yaw(to.x, to.y) + 1.2, dt, 2.0)
	else:
		if a.state == "alert":
			a.state = "look"
			a.t = 1.5
		if a.t <= 0.0:
			_next(a, tr)
		var e := a.tgt - a.p
		var l := e.length()
		if a.state == "stroll" or a.state == "sweep":
			if l < 0.05 * U:
				a.t = 0.0
			else:
				go = e / l
				if a.state == "sweep":
					speed = 0.07 * U
				elif bool(tr.get("stalk", false)):
					speed = 0.04 * U
				elif bool(tr.get("dash", false)):
					a.ph += dt
					speed = 0.13 * U * 2.5 if fmod(a.ph, 1.4) < 0.6 else 0.0
					if speed == 0.0:
						go = Vector2.ZERO
				else:
					speed = 0.1 * U
	var moving := false
	if go != Vector2.ZERO:
		moving = ActorMove.step(a, go.x, go.y, speed, dt, 0.1 * U)
		if not moving:
			a.t = 0.0
	if a.state == "sweep":
		# 걷다가 부리를 물에 담가 저음: 1.6초 가운데 0.9초는 걷고 0.7초는 저음
		a.mode = "move" if fmod(a.clock, 1.6) < 0.9 and moving else "feed"
	elif moving:
		a.mode = "move"
	elif a.state == "alert" or a.state == "look":
		a.mode = "alert"
	elif a.state == "feed" or a.state == "strike":
		a.mode = "feed" if a.state == "strike" or not bool(tr.get("stalk", false)) else "idle"
	elif a.state == "rest":
		a.mode = "rest"
	else:
		a.mode = "idle"
	a.mode_speed = clampf(speed / (0.1 * U), 0.5, 3.0) if moving else 1.0


static func _next(a: Actor, tr: Dictionary) -> void:
	var r := a.rand()
	if a.state == "stalk" and r < 0.6:
		a.state = "strike"  # 왜가리가 노리다 한 번 찌름
		a.t = 0.8
		return
	if r < 0.15 and a.stage >= 2:
		a.state = "rest"
		a.t = 5.0 + a.rand() * 5.0
	elif bool(tr.get("stalk", false)) and r < 0.7:
		a.state = "stalk"
		a.t = 8.0 + a.rand() * 12.0  # 오래 서서 노림
	elif r < 0.5:
		a.state = "feed"
		a.t = 2.0 + a.rand() * 3.0
	else:
		a.state = "sweep" if bool(tr.get("sweep", false)) else "stroll"
		a.t = 6.0
		var ang := a.rand() * TAU
		var q := a.home + Vector2.from_angle(ang) * (0.1 + a.rand() * 0.3) * U
		a.tgt = q if a.ok(q.x, q.y) else a.p


## 물때에 맞는 자리로 먹는 구역(home)을 옮김. 물가에서 want m 떨어진 걸을 수 있는 자리를 둘레 7m 안에서 고름
static func retarget_home(a: Actor) -> void:
	var level := a.land.tide_level()
	var want := lerpf(1.0, 9.0, level)
	var best := a.home
	var best_score := INF
	for k in 16:
		var q := a.spot + Vector2.from_angle(TAU * k / 16.0) * (1.0 + float(k % 4) * 2.0)
		if not a.ok(q.x, q.y):
			continue
		var score := absf(a.land.water_distance(q, 14.0) - want)
		if score < best_score:
			best_score = score
			best = q
	a.home = best
