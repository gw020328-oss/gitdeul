class_name GaitAmphibian
extends RefCounted
## 수달(냇가). 물과 뭍을 오감. 웹 판에는 이 움직임이 없고(수달은 땅의 짐승 ground 로 걸었음) 게임 쪽으로 새로 만듦.
## 상태: swim(물에서 헤엄), feed(물에서 먹이 잡기), haul(물가로 올라감), rest(뭍에서 쉼, 머묾부터), stroll(뭍을 걸음), alert(경계), flee(물로 달아남), dive(잠수해 사라짐).
## 사람이 달아나는 거리 안으로 오면 물로 달려가 잠수하고, 사람이 조용하면(가만히 서 있거나 멀리 있으면) 14초쯤 뒤 가까운 물에서 다시 나옴(날아간 새와 같은 길, Actor.returns).

const U := ActorCfg.U
const WATER_SPEED := 0.25 * U
const LAND_SPEED := 0.15 * U
const RUN_SPEED := 2.0
const CLEAR := 0.4  # m. 걸을 때 나무 밑동과 두는 틈
const REST_CLEAR := 0.65  # m. 쉴 자리와 나무 밑동의 틈(몸 길이의 반 남짓. 어느 쪽으로 돌아도 안 닿음)
const GENTLE := 0.4  # 완만한 둑의 기울기(높이/길이)


static func update(a: Actor, dt: float, P: Dictionary) -> void:
	var c := a.cfg
	var fast := bool(P.get("fast", false))
	var quiet := float(P.get("still", 0.0)) > 4.0
	var d := ActorMove.sight(a, P)
	var r_a := 0.3 * U if quiet else (c.alert_run if fast else c.alert)
	var r_b := 0.3 * U if quiet else (c.flee_run if fast else c.flee)
	var in_water := a.land.is_water(a.p.x, a.p.y, 0.03 * U)
	var go := Vector2.ZERO
	var speed := 0.0
	if d < r_b or a.state == "flee":
		if a.state != "flee":
			ActorMove.spook(a)
			a.state = "flee"
		if in_water:
			_dive(a)
			return
		var w := a.land.nearest_water(a.p, 12.0)
		var dir := (w - a.p) if w != Vector2.INF else ActorMove.away(a, P, d)
		if dir.length() > 1e-6:
			go = dir.normalized()
			speed = RUN_SPEED
		a.calm = 3.0
	elif d < r_a or a.calm > 0.0:
		a.calm = maxf(a.calm, 2.0) if d < r_a else a.calm - dt
		if d < r_a:  # 가라앉는 동안(calm)의 경계는 알리지 않음
			ActorMove.warn(a, P)
		a.state = "alert"
		if bool(P.get("on", false)):
			var to := ActorMove.person(P) - a.p
			ActorMove.turn(a, ActorMove.face_yaw(to.x, to.y), dt, 2.0)
	else:
		if a.state == "alert" or a.state == "flee":
			a.state = "swim" if in_water else "stroll"
			a.t = 1.0
		if a.t <= 0.0:
			_next(a, in_water)
		if a.state in ["swim", "haul", "stroll"]:
			var e := a.tgt - a.p
			var l := e.length()
			if l < 0.1 * U:
				a.t = 0.0
			else:
				go = e / l
				speed = WATER_SPEED if in_water else LAND_SPEED
	var moving := false
	if go != Vector2.ZERO:
		moving = ActorMove.step(a, go.x, go.y, speed, dt, 0.08 * U, 3.0)
		if not moving:
			a.t = 0.0
	if moving:
		a.mode = "move"
	elif a.state == "alert" or a.state == "flee":
		a.mode = "alert"
	elif a.state == "feed":
		a.mode = "feed"
	elif a.state == "rest":
		a.mode = "rest"
	else:
		a.mode = "idle"
	a.mode_speed = clampf(speed / LAND_SPEED, 0.8, 4.0) if moving else 1.0


## 다음 할 일: 물에서는 헤엄과 먹이 잡기를 되풀이하다 가끔 물가로, 뭍에서는 쉬거나 걷다가 물로
static func _next(a: Actor, in_water: bool) -> void:
	var r := a.rand()
	if in_water:
		if a.state == "swim" and r < 0.4:
			a.state = "feed"
			a.t = 2.5 + a.rand() * 2.5
		elif a.state != "haul" and r > 0.85:
			a.state = "haul"
			_toward(a, false)
		else:
			a.state = "swim"
			a.t = 5.0
			a.tgt = _pick(a, true)
	else:
		if a.state == "haul" or a.state == "stroll":
			a.state = "rest" if a.stage >= 2 else "idle"
			a.t = 6.0 + a.rand() * 6.0
		elif a.state == "rest" or a.state == "idle":
			a.state = "stroll"
			_toward(a, true)
		else:
			a.state = "stroll"
			_toward(a, true)


## 갈 자리와 거기 닿을 만큼의 시간. 둑을 오르다 시간이 다 되어 비탈에서 눕지 않게 함
static func _toward(a: Actor, want_water: bool) -> void:
	a.tgt = _pick(a, want_water)
	a.t = a.p.distance_to(a.tgt) / LAND_SPEED + 2.0


## 집 칸 둘레에서 물(want_water)이거나 뭍인 자리 하나. 나무 밑동에 붙은 자리는 빼고, 넘을 둑이 완만하고(GENTLE) 뭍이면 쉴 데가 평평한 것을 고름.
## 그런 데가 없으면 그 가운데 가장 완만한 자리. 못 찾으면 있던 자리
static func _pick(a: Actor, want_water: bool) -> Vector2:
	var best := a.p
	var least := INF
	for k in 24:
		var ang := a.rand() * TAU
		var q := a.home + Vector2.from_angle(ang) * (0.1 + a.rand() * 0.5) * U
		if not a.ok(q.x, q.y) or a.land.is_water(q.x, q.y, 0.03 * U) != want_water or a.land.trunk_gap(q) < REST_CLEAR:
			continue
		var g := a.land.steepest(a.p, q)
		if not want_water:
			var half := (q - a.p).normalized() * 0.5
			g += 2.0 * a.land.steepest(q - half, q + half)  # 쉴 자리는 평평한 데를 먼저
			if a.land.sample(q.x, q.y) < a.land.water_y + 0.05:
				g += 1.0  # 젖은 물가보다 마른 자리를 먼저
		if g < least:
			best = q
			least = g
		if g < GENTLE:
			break
	return best


## 잠수: 사라졌다가 같은 물가에서 다시 나옴
static func _dive(a: Actor) -> void:
	a.spot = a.p
	a.state = "dive"
	a.gone = true
	a.visible = false
	a.returns = true
	a.back = a.cfg.return_after * (0.6 + a.rand() * 0.5)
