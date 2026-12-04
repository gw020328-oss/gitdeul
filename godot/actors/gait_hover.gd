class_name GaitHover
extends RefCounted
## 떠서 사냥하는 새(황조롱이). 웹 판 updHover: 들판 위에 떠서 살핌. 사람을 알아채지 않음(웹 판도 그러함).
## 들름: 앉아 있음(땅에서 idle). 머묾: 둥글게 돌며 1.1 땅 단위 높이에 떠 있음. 깃듦: 14초마다 내리꽂음.

const U := ActorCfg.U


static func update(a: Actor, dt: float) -> void:
	var s := a.stage
	var rr := 0.0 if s == 1 else 0.5 * U
	var w := 0.0 if s == 1 else 0.35
	a.orb += dt * w
	a.p = a.home + Vector2(cos(a.orb), sin(a.orb)) * rr
	var base := 0.0 if s == 1 else 1.1 * U
	if s == 3:
		a.dive += dt
		var c := fmod(a.dive, 14.0)
		a.alt = base * (1.0 - sin((c - 12.0) / 2.0 * PI) * 0.8) if c > 12.0 else base
	elif s == 1:
		a.alt = 0.0  # 앉은 채로. 웹 판은 앉은 새도 위아래로 흔들렸는데, 앉은 새가 떠다니면 어색해서 뺌
	else:
		a.alt = base + sin(a.clock * 1.1) * 0.04 * U
	if w != 0.0:
		a.yaw = ActorMove.face_yaw(-sin(a.orb), cos(a.orb))
	a.mode = "idle" if s == 1 else "fly"  # 떠 있을 때는 날갯짓을 함
	a.mode_speed = 1.0
