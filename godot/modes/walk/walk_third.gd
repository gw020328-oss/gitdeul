class_name WalkThird
extends RefCounted
## 걷는 화면의 3인칭 카메라(GD-0 walk-ctl, 12월 19일. 12월 18일 view-3rd 시험에서 이어 옴). 기본은 중간 시점(사람 뒤 8m, 30도 내려다봄).
## WalkMode.third 가 "" 이면 이 파일은 아무 일도 하지 않음(1인칭). 후보 이름을 주면 사람 뒤 위에서 따라가는 카메라와 사람 모형(WalkAvatar)을 씀.
##
## - 카메라: 사람의 발 위 aim_h 에 있는 겨눔점에서 보는 쪽(walk.yaw)의 뒤로, 내려다보는 각만큼 올라간 dist 떨어진 자리.
##   카메라는 늘 walk.yaw 쪽을 봄. 그래서 막대와 W A S D 는 화면에서 보이는 쪽으로 걷고(walk.gd 는 1인칭과 같은 식), 끌면 사람 둘레를 돎
## - 위아래 끌기(walk.pitch)는 좁은 범위(PITCH_LO~PITCH_HI)에서만 내려다보는 각을 바꿈
## - 쌍안경과 사진기를 들면 FP_TIME 초 동안 1인칭 눈자리로 옮겨 가고, 모형을 숨김. 내리면 같은 빠르기로 돌아옴
## - 가림: 겨눔점에서 카메라 쪽으로 나무(높이마다의 둘레), 바위, 집, 탐조대와 정자의 벽과 지붕(WalkWalls.CAM_BOXES)이 있으면,
##   내려다보는 각을 조금 바꿔 트인 길을 찾고(탐조대 안에서는 낮게 깔아 트인 뒤로 봄), 그래도 막히면 막힌 것 앞까지 당김. 벽은 뚫지 않음
## - 바라보기, 놀람, 도감 적기는 이 파일과 상관없이 사람 자리(walk.pos)와 보는 쪽(walk.yaw)으로 셈함(1인칭과 같은 값)

const DEFAULT := "mid"
## 후보 셋. 값은 여기에만 둠. pitch 는 라디안(아래로 내려다보는 각), dist 와 높이는 m, fov 는 세로 도
const VIEWS := {
	# 어깨 뒤 가까이: 사람 등이 화면 왼쪽 아래 크게. 땅이 지금의 1인칭과 비슷하게 보임
	"near": {"dist": 3.4, "pitch": 0.24, "fov": 50.0, "aim_h": 1.45, "side": 0.55, "lead": 0.0},
	# 중간(기본, 12월 18일 규원이 정함): 뒤 위에서 몸 전체와 앞의 땅이 함께 보임
	"mid": {"dist": 8.0, "pitch": 0.52, "fov": 42.0, "aim_h": 0.9, "side": 0.0, "lead": 1.2},
	# 높이 내려다보기: 땅이 화면을 다 채우고 하늘이 거의 안 보임
	"high": {"dist": 16.0, "pitch": 0.84, "fov": 35.0, "aim_h": 0.7, "side": 0.0, "lead": 0.6},
}
const PITCH_K := 0.6  # 손으로 위아래로 둘러본 만큼(walk.pitch)을 내려다보는 각에 더하는 비율
## 3인칭에서 walk.pitch 가 움직이는 범위. 중간 시점에서 내려다보는 각 16~44도(기본 30도)
const PITCH_LO := -0.45
const PITCH_HI := 0.35
const PITCH_MIN := 0.04
const PITCH_MAX := 1.35
const FP_TIME := 0.3  # 쌍안경, 사진기를 들고 내릴 때 1인칭과 3인칭 사이를 옮겨 가는 시간(초)
const RECENTER := 0.8  # 걷는 동안 카메라가 사람 뒤로 돌아오는 가장 큰 빠르기(라디안/초). 옆걸음과 뒷걸음에는 돌지 않음
const PULL_IN := 14.0  # 가려서 당길 때의 빠르기(1/초)
const PULL_OUT := 2.0  # 가림이 풀려 다시 물러날 때의 빠르기
const PITCH_RATE := 5.0  # 가림을 피해 바꾼 내려다보는 각으로 옮겨 가는 빠르기(1/초)
const MIN_DIST := 0.3
const STEP := 0.25  # 가림을 찍어 보는 간격(m)
## 막힌 것의 둘레에서 카메라를 이만큼 떨어뜨림. 12월 19일 0.35m에서 줄임: 0.75배로 놓인 정자는 지붕 밑이 마루 위 1.5m라 0.35m면 카메라를 놓을 데가 없었음
const CAM_PAD := 0.2
## 가림을 피해 바꿔 볼 내려다보는 각(라디안, 기본 각에 더함). 낮게(탐조대와 정자 지붕 밑, 나무 가지 밑), 높게(울타리, 바위 너머)
const TRY := [-0.2, -0.36, -0.5, 0.25, 0.5, 0.8]
const TRY_EVERY := 0.1  # 각을 바꿔 보는 간격(초)
const TRY_COST := 3.0  # 각을 1라디안 바꾸는 것을 거리 몇 m 손해로 치는가
## 가림으로 치는 것. 나무는 WalkLeaves.crown_shapes 의 높이별 둘레(CROWN_K 만큼 줄여 봄). 나무가 아닌 가는 막힘(말뚝, 작은 바위)은 POST_H,
## 집과 큰 바위는 SOLID_H 까지(땅에서). 12월 18일 첫 그림에서 모든 나무를 8m 기둥으로 봤더니 키 2~3m 눈 소나무 옆만 지나도 카메라가 코앞까지 당겨졌음
const CROWN_K := 0.8
const POST_H := 1.0
const SOLID_H := 5.5
const SOLID_K := 1.35  # 집의 막힘 원은 네모난 바닥보다 작아서 넓혀 봄
const HIDE_K := 0.35  # 1인칭으로 이만큼 들어가면 모형을 숨김
const HEAD_CLEAR := 1.3  # 카메라가 머리(발 위 1.25m)에서 이보다 가까우면 모형을 숨김(1인칭처럼). 탐조대 안에서 옆벽을 보면 1.1m까지 당겨져 모자가 화면을 채웠음
const JUMP := 3.0  # 한 장면에 이보다 멀리 옮기면(처음 자리, 시험) 부드럽게 따라가지 않고 바로 섬
const GATHER_MOVE := 1.0  # 가림 후보를 다시 모으는 거리(m)
const GATHER_T := 0.5  # 또는 시간(초)
const SIGHT_PAD := 0.15  # 사람까지의 눈길이 잎과 벽에서 이만큼은 떨어져야 트였다고 봄(나무 꼭대기를 스치는 것도 가림으로)
const THIN := 0.5  # 위에서 본 가로 세로가 모두 이보다 작은 상자(정자 기둥, 관찰대 다리)는 가는 것으로 침

var view := ""
var avatar: WalkAvatar
## 소리를 듣는 자리: 사람 머리(카메라가 아님). 이웃의 울음이 1인칭 때와 같은 크기로 들림
var listener: AudioListener3D
var dist := -1.0  # 지금의 카메라 거리(가림으로 당긴 것)
var cam_pitch := 0.0  # 지금 내려다보는 각(가림을 피해 바꾼 것)
var base_y := 0.0
var fp := 0.0  # 1인칭으로 들어간 정도(0~1, 곧게. 쓸 때는 smoothstep)
var lead := 0.0  # 겨눔점을 앞당긴 만큼(앞이 막히면 줄임)
var pulled := false  # 지금 가림으로 당겼는가(시험과 보고용)
var tried := false  # 이번 장면에 내려다보는 각을 바꿔 봤는가(시험과 보고용)
var _started := false
var _last_pos := Vector2(INF, INF)
var _obs: Array = []
var _obs_at := Vector2(INF, INF)
var _obs_t := 0.0
var _try_t := 0.0
var _try_off := 0.0  # 가림을 피해 고른 내려다보는 각의 차이
var _list: Array = []  # 이번 장면의 카메라 쪽에 걸칠 수 있는 가림 후보
var _sight: Array = []  # 이번 장면의 사람 가슴과 머리


static func has_view(id: String) -> bool:
	return VIEWS.has(id)


func set_view(id: String, walk: Node3D) -> void:
	view = id if VIEWS.has(id) else ""
	reset()
	if view != "" and avatar == null:
		avatar = WalkAvatar.new()
		avatar.name = "Avatar"
		walk.add_child(avatar)
		avatar.top_level = true
		if walk.has_method("saved_look"):
			avatar.set_look(walk.saved_look())
	if avatar != null:
		avatar.visible = view != ""
	if view != "" and listener == null:
		listener = AudioListener3D.new()
		listener.name = "Ears"
		walk.add_child(listener)
		listener.top_level = true
	set_ears(view != "" and walk.visible)


## 소리를 사람 머리에서 들을지(3인칭이고 걷는 화면일 때). 아니면 카메라에서
func set_ears(on: bool) -> void:
	if listener == null or not listener.is_inside_tree():
		return
	if on:
		listener.make_current()
	elif listener.is_current():
		listener.clear_current()


## 다음 장면에서 부드럽게 따라가지 않고 바로 섬(화면에 들어올 때, 처음 자리로 옮길 때)
func reset() -> void:
	_started = false
	_obs_at = Vector2(INF, INF)
	if avatar != null:
		avatar.reset()


## 한 장면의 카메라와 모형. eye 는 1인칭 눈자리(walk.gd 가 셈한 것). 쌍안경과 사진기를 든 만큼(fp) eye 쪽으로 옮김
func apply(walk, eye: Transform3D, dt: float, act: bool = true) -> void:
	var v: Dictionary = VIEWS[view]
	var pos: Vector2 = walk.pos
	var stand: float = walk.stand_y()
	if _started and pos.distance_to(_last_pos) > JUMP:
		reset()
	_last_pos = pos
	var want_fp := 1.0 if act and (walk.binoc or walk.cam_on) else 0.0
	if not _started:
		base_y = stand
		fp = want_fp
	else:
		base_y += (stand - base_y) * minf(1.0, dt * 8.0)
		fp = move_toward(fp, want_fp, dt / FP_TIME)
	var yaw := float(walk.yaw)
	var full := float(v.dist)
	_gather(walk, pos, full, dt)
	var fwd := Vector3(-sin(yaw), 0.0, -cos(yaw))
	var right := Vector3(cos(yaw), 0.0, -sin(yaw))
	var chest := Vector3(pos.x, base_y + float(v.aim_h), pos.y)
	lead = _free_along(walk, chest, fwd, float(v.lead))
	var aim := chest + fwd * lead + right * float(v.side)
	_sight = [Vector3(pos.x, base_y + 0.9, pos.y), Vector3(pos.x, base_y + 1.3, pos.y)]
	_list = _along(Vector2(aim.x, aim.z), Vector2(-fwd.x, -fwd.z), full, lead + 0.6)
	var p0 := look_pitch(v, float(walk.pitch))
	var best_p := p0
	var c0 := fit_dist(walk, aim, back_dir(p0, yaw), full)
	var best_c := c0
	tried = c0 < full - 0.01
	_try_t += dt
	if not tried:
		_try_off = 0.0
	elif _try_t >= TRY_EVERY or not _started:
		# 막혔으면 내려다보는 각을 바꿔 봄(TRY_EVERY 초마다 한 번. 그 사이에는 앞에 고른 각)
		_try_t = 0.0
		_try_off = 0.0
		var best_s := c0
		for off: float in TRY:
			var p := clampf(p0 + off, PITCH_MIN, PITCH_MAX)
			var c := fit_dist(walk, aim, back_dir(p, yaw), full)
			var sc := c - absf(p - p0) * TRY_COST
			if sc > best_s + 0.05:
				best_s = sc
				_try_off = p - p0
	if tried:
		best_p = clampf(p0 + _try_off, PITCH_MIN, PITCH_MAX)
	if not _started:
		cam_pitch = best_p
	else:
		cam_pitch += (best_p - cam_pitch) * minf(1.0, dt * PITCH_RATE)
	var back := back_dir(cam_pitch, yaw)
	var want := c0 if is_equal_approx(cam_pitch, p0) else fit_dist(walk, aim, back, full)
	if not _started:
		dist = want
	elif want < dist:
		dist += (want - dist) * minf(1.0, dt * PULL_IN)
	else:
		dist += (want - dist) * minf(1.0, dt * PULL_OUT)
	dist = minf(dist, want)  # 당기는 중에도 막힌 것을 뚫지 않음
	pulled = want < full - 0.05
	_started = true
	var at := aim + back * dist
	var gy: float = walk.body.ground(at.x, at.z) + 0.4
	at.y = maxf(at.y, gy)
	var tp := Transform3D(Basis.from_euler(Vector3(-cam_pitch, yaw, 0.0)), at)
	var k := smoothstep(0.0, 1.0, fp)
	walk.cam.transform = tp.interpolate_with(eye, k) if k > 0.001 else tp
	walk.cam.fov = lerpf(float(v.fov), float(walk.fov), k)
	if listener != null:
		listener.global_transform = Transform3D(Basis.from_euler(Vector3(0.0, yaw, 0.0)), Vector3(pos.x, base_y + 1.25, pos.y))
	if avatar != null:
		var head := Vector3(pos.x, base_y + 1.25, pos.y)
		avatar.visible = k < HIDE_K and walk.cam.transform.origin.distance_to(head) > HEAD_CLEAR
		avatar.step(walk, Vector3(pos.x, base_y, pos.y), dt, fp)


## 걷는 동안 카메라를 사람 뒤로 돌릴 만큼(라디안). 앞으로 걸을수록 세게, 옆걸음과 뒷걸음은 0(돌면 막대 쪽이 바뀌어 맴돌게 됨)
static func recenter(yaw: float, move_dir: Vector2, dt: float) -> float:
	if move_dir == Vector2.ZERO:
		return 0.0
	var want := atan2(-move_dir.x, -move_dir.y)
	var da := angle_difference(yaw, want)
	var w := maxf(0.0, cos(da))
	return clampf(da, -RECENTER * w * dt, RECENTER * w * dt)


## 1인칭으로 들어간 정도(0~1, 부드럽게)
func fp_k() -> float:
	return smoothstep(0.0, 1.0, fp)


## 손으로 위아래로 둘러본 만큼을 더한 내려다보는 각
static func look_pitch(v: Dictionary, walk_pitch: float) -> float:
	return clampf(float(v.pitch) - (walk_pitch + 0.04) * PITCH_K, PITCH_MIN, PITCH_MAX)


## 겨눔점에서 카메라 쪽(뒤 위)
static func back_dir(p: float, yaw: float) -> Vector3:
	return Basis.from_euler(Vector3(-p, yaw, 0.0)).z


static func aim_point(v: Dictionary, pos: Vector2, y: float, yaw: float) -> Vector3:
	var fwd := Vector3(-sin(yaw), 0.0, -cos(yaw))
	var right := Vector3(cos(yaw), 0.0, -sin(yaw))
	return Vector3(pos.x, y + float(v.aim_h), pos.y) + fwd * float(v.lead) + right * float(v.side)


## 가림이 없을 때의 카메라(자리와 보는 쪽)
static func view_xform(v: Dictionary, pos: Vector2, y: float, yaw: float, look_p: float) -> Transform3D:
	var p := look_pitch(v, look_p)
	var b := Basis.from_euler(Vector3(-p, yaw, 0.0))
	var aim := aim_point(v, pos, y, yaw)
	return Transform3D(b, aim + b.z * float(v.dist))


## 카메라를 놓을 거리: 겨눔점에서 back 쪽으로 넓은 것(벽, 지붕, 잎, 집)에 막히지 않고(clear_dist),
## 카메라에서 사람의 가슴과 머리(_sight)까지 눈길이 트인 가장 먼 거리. 가는 것(기둥, 줄기, 말뚝)은 눈길을 조금만 가리므로 카메라가 그 속에만 들지 않게 함
func fit_dist(walk, aim: Vector3, back: Vector3, full: float) -> float:
	var d := clear_dist(walk, aim, back, full)
	if _sees(walk, aim + back * d):
		return d
	var lo := MIN_DIST
	var hi := d
	for i in 6:
		var mid := (lo + hi) * 0.5
		if _sees(walk, aim + back * mid):
			lo = mid
		else:
			hi = mid
	return lo


## 겨눔점 aim 에서 back 쪽으로 넓은 것에 막히지 않고 물러날 수 있는 거리(full 까지). 그 자리가 가는 것의 속이면 앞으로 당김
func clear_dist(walk, aim: Vector3, back: Vector3, full: float) -> float:
	var a2 := Vector2(aim.x, aim.z)
	if _obs_at.x == INF or a2.distance_to(_obs_at) > GATHER_MOVE + 2.0:
		_gather(walk, a2, full, 0.0)
	var list := _along(a2, Vector2(back.x, back.z), full, 0.1)
	var n := maxi(1, ceili(full / STEP))
	var d := full
	for i in range(1, n + 1):
		var t := full * float(i) / float(n)
		var q := aim + back * t
		if ((i & 1) == 0 or i == n) and q.y < float(walk.body.ground(q.x, q.z)) + 0.25 or _hit(walk, list, q, CAM_PAD, false):
			d = full * float(i - 1) / float(n)
			break
	while d > MIN_DIST and _hit(walk, list, aim + back * d, CAM_PAD, true):
		d -= STEP
	return maxf(MIN_DIST, d)


## 카메라 자리 c 에서 사람의 가슴과 머리가 넓은 것에 가리지 않는가
func _sees(walk, c: Vector3) -> bool:
	if _list.is_empty():
		return true
	var c2 := Vector2(c.x, c.z)
	var p2 := Vector2(_sight[0].x, _sight[0].z)
	var near := []
	for o: Dictionary in _list:
		if not o.thin and (o.c as Vector2).distance_to(WalkWalls.closest(o.c, c2, p2)) < float(o.r) + SIGHT_PAD:
			near.append(o)
	if near.is_empty():
		return true
	for to: Vector3 in _sight:
		var n := maxi(1, ceili(c.distance_to(to) / 0.2))
		for i in range(1, n):
			if _hit(walk, near, c.lerp(to, float(i) / float(n)), SIGHT_PAD, false):
				return false
	return true


## from 에서 dir 쪽으로 want 까지 막힘 없이 나아갈 수 있는 거리(겨눔점을 앞당길 때. 탐조대 앞벽 너머로 앞당기지 않게)
func _free_along(walk, from: Vector3, dir: Vector3, want: float) -> float:
	if want <= 0.0:
		return 0.0
	var list := _along(Vector2(from.x, from.z), Vector2(dir.x, dir.z), want, 0.6)
	var n := maxi(1, ceili(want / 0.2))
	for i in range(1, n + 1):
		var q := from + dir * (want * float(i) / float(n))
		if _hit(walk, list, q, 0.15, true):
			return want * float(i - 1) / float(n)
	return want


## 점 q 가 가림 후보 list 의 하나에서 pad 안인가. thin 이 거짓이면 가는 것(기둥, 줄기, 말뚝)은 치지 않음
func _hit(walk, list: Array, q: Vector3, pad: float, thin: bool) -> bool:
	var q2 := Vector2(q.x, q.z)
	for o: Dictionary in list:
		if not thin and o.thin:
			continue
		var d2 := q2.distance_to(o.c)
		if d2 >= float(o.r) + pad:
			continue  # 위에서 봐도 닿지 않음
		match int(o.k):
			0:
				if q.y > float(o.top) + pad:
					continue
				# 나무의 그 높이 둘레(WalkLeaves.crown_r_at 을 풀어 씀. 장면마다 많이 불러서)
				var my := (q.y - float(o.y0)) / float(o.sy)
				if my < float(o.lo) or my > float(o.hi):
					continue
				var rr: PackedFloat32Array = o.rs
				var b := clampi(int((my - float(o.lo)) / float(o.step)), 0, rr.size() - 1)
				var r := maxf(rr[b], maxf(rr[maxi(0, b - 1)], rr[mini(rr.size() - 1, b + 1)])) * float(o.side) * CROWN_K
				if d2 < r + pad:
					return true
			1:
				if q.y - float(walk.body.ground(q.x, q.z)) < float(o.h):
					return true
			2:
				if WalkWalls.in_box(o.b, q, pad):
					return true
	return false


## 가림 후보 가운데 위에서 본 선분(from 에서 dir 쪽으로 span)에서 margin 안에 걸칠 수 있는 것
func _along(from: Vector2, dir: Vector2, span: float, margin: float) -> Array:
	var out := []
	var d := dir.normalized() if dir.length() > 1e-5 else Vector2.ZERO
	var to := from + d * span
	for o: Dictionary in _obs:
		var c: Vector2 = o.c
		if c.distance_to(WalkWalls.closest(c, from, to)) < float(o.r) + CAM_PAD + margin:
			out.append(o)
	return out


## 사람 둘레(카메라 거리 + 3m)의 가림 후보를 모아 둠. 사람이 GATHER_MOVE 넘게 옮기거나 GATHER_T 초가 지나면 다시 모음
## 하나는 {k: 0 나무, 1 기둥, 2 상자, c: 위에서 본 가운데, r: 위에서 본 둘레 반지름, ...}
func _gather(walk, pos: Vector2, full: float, dt: float) -> void:
	_obs_t += dt
	if _obs_at.x != INF and pos.distance_to(_obs_at) < GATHER_MOVE and _obs_t < GATHER_T:
		return
	_obs_at = pos
	_obs_t = 0.0
	_obs.clear()
	var reach := full + 3.0
	var body: WalkBody = walk.body
	if body == null:
		return
	if body.leaves != null:
		for t: Dictionary in body.leaves.crown_shapes_near(pos.x, pos.y, reach):
			if pos.distance_to(t.c) < reach + float(t.r):
				_obs.append({"k": 0, "c": t.c, "r": float(t.r) * CROWN_K, "t": t, "top": float(t.top), "thin": false,
					"y0": float(t.y0), "sy": float(t.sy), "side": float(t.side), "lo": float(t.pf.lo), "hi": float(t.pf.hi),
					"step": maxf(1e-5, (float(t.pf.hi) - float(t.pf.lo)) / WalkLeaves.BINS), "rs": t.pf.r})
	if body.walls != null:
		for b: Dictionary in body.walls.cam_boxes_near(pos.x, pos.y, reach):
			var sz: Vector3 = (b.box as AABB).size * float(b.k)
			_obs.append({"k": 2, "c": b.c, "r": b.r, "b": b, "thin": sz.x <= THIN and sz.z <= THIN})
	var w = walk.world
	if w == null or not w.has_method("solids_near"):
		return
	var seen := {}
	# solids_near 는 칸과 그 이웃만 보므로 둘레를 몇 자리에서 물음
	var spots: Array[Vector2] = [pos]
	for ring in [4.0, 8.0, 12.0]:
		if ring > reach:
			break
		for i in 8:
			var a := TAU * i / 8.0
			spots.append(pos + Vector2(cos(a), sin(a)) * ring)
	for p in spots:
		for s: Vector3 in w.solids_near(p.x, p.y):
			if seen.has(s):
				continue
			seen[s] = true
			var c := Vector2(s.x, s.y)
			if pos.distance_to(c) > reach + s.z:
				continue
			if s.z <= 0.5:
				_obs.append({"k": 1, "c": c, "r": s.z, "h": POST_H, "thin": true})
			else:
				_obs.append({"k": 1, "c": c, "r": s.z * SOLID_K, "h": SOLID_H, "thin": false})
