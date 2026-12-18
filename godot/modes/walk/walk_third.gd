class_name WalkThird
extends RefCounted
## 걷는 화면 3인칭 시점 시험(GD-0 view-3rd, 12월 18일). 완성 기능이 아니라 그림을 보고 3인칭으로 갈지 정하려는 시안.
## WalkMode.third 가 "" 이면 이 파일은 아무 일도 하지 않음(1인칭 그대로). 후보 이름을 주면 사람 뒤 위에서 따라가는 카메라와 임시 모형을 씀.
##
## - 카메라: 사람의 발 위 aim_h 에 있는 겨눔점에서 보는 쪽(yaw)의 뒤로, 내려다보는 각 pitch 만큼 올라간 dist 떨어진 자리
##   side 는 오른쪽 어깨로 비키는 만큼, lead 는 겨눔점을 보는 쪽으로 앞당기는 만큼(사람이 화면 아래쪽에 놓임)
## - 손으로 위아래를 둘러보면(walk.pitch) 내려다보는 각이 조금 바뀜. 가로(yaw)는 그대로 카메라가 돎
## - 쌍안경과 사진기를 들면(bin_k, cam_k) 지금의 1인칭 눈자리로 부드럽게 들어감. 바라보기 판정은 사람 자리와 yaw 를 그대로 씀
## - 가림: 겨눔점에서 카메라까지 사이에 나무, 바위, 집이 있으면 카메라를 그 앞까지 당김(가장 간단한 처리). 막힘을 위에서 본 원과 어림한 높이의 기둥으로 봄

## 후보 셋. 값은 여기에만 둠. pitch 는 라디안(아래로 내려다보는 각), dist 와 높이는 m, fov 는 세로 도
const VIEWS := {
	# 어깨 뒤 가까이: 사람 등이 화면 왼쪽 아래 크게. 땅이 지금의 1인칭과 비슷하게 보임
	"near": {"dist": 3.4, "pitch": 0.24, "fov": 50.0, "aim_h": 1.45, "side": 0.55, "lead": 0.0},
	# 중간: 뒤 위에서 몸 전체와 앞의 땅이 함께 보임
	"mid": {"dist": 8.0, "pitch": 0.52, "fov": 42.0, "aim_h": 0.9, "side": 0.0, "lead": 1.2},
	# 참고 그림(Bellwater)처럼 높이 내려다보기: 땅이 화면을 다 채우고 하늘이 거의 안 보임
	"high": {"dist": 16.0, "pitch": 0.84, "fov": 35.0, "aim_h": 0.7, "side": 0.0, "lead": 0.6},
}
const PITCH_K := 0.6  # 손으로 위아래로 둘러본 만큼(walk.pitch)을 내려다보는 각에 더하는 비율
const PITCH_MIN := 0.04
const PITCH_MAX := 1.3
const PULL_IN := 14.0  # 가려서 당길 때의 빠르기(1/초)
const PULL_OUT := 2.0  # 가림이 풀려 다시 물러날 때의 빠르기
const MIN_DIST := 1.2
const STEP := 0.3  # 가림을 찍어 보는 간격(m)
const CAM_PAD := 0.35  # 막힌 것의 둘레에서 카메라를 이만큼 떨어뜨림
## 가림으로 치는 기둥. 나무는 WalkLeaves.crowns 의 모형 키와 가장 넓은 둘레(CROWN_K 만큼 줄여 기둥으로 봄). 나무가 아닌 가는 막힘(말뚝, 작은 바위)은 POST_H,
## 집과 큰 바위는 SOLID_H 까지. 첫 그림(12월 18일)에서 모든 나무를 8m 기둥으로 봤더니 키 2~3m 눈 소나무 옆만 지나도 카메라가 사람 코앞까지 당겨졌음
const CROWN_K := 0.8
const POST_H := 1.0
const SOLID_H := 5.5
const SOLID_K := 1.35  # 집의 막힘 원은 네모난 바닥보다 작아서 넓혀 봄
const HIDE_K := 0.35  # 1인칭으로 이만큼 들어가면 모형을 숨김
const HIDE_DIST := 1.6  # 가림으로 이보다 가까이 당기면 모형을 숨김(카메라가 머리 속에 들어감)

var view := ""
var avatar: WalkAvatar
var dist := -1.0  # 지금의 카메라 거리(가림으로 당긴 것)
var base_y := 0.0
var pulled := false  # 지금 가림으로 당겼는가(시험과 보고용)
var _started := false


static func has_view(id: String) -> bool:
	return VIEWS.has(id)


func set_view(id: String, walk: Node3D) -> void:
	view = id if VIEWS.has(id) else ""
	_started = false
	if view != "" and avatar == null:
		avatar = WalkAvatar.new()
		avatar.name = "Avatar"
		walk.add_child(avatar)
		avatar.top_level = true
	if avatar != null:
		avatar.visible = view != ""


## 한 장면의 카메라와 모형. eye 는 1인칭 눈자리(walk.gd 가 셈한 것). 쌍안경과 사진기를 든 만큼(fp_k) eye 쪽으로 옮김
func apply(walk, eye: Transform3D, dt: float) -> void:
	var v: Dictionary = VIEWS[view]
	var pos: Vector2 = walk.pos
	var stand: float = walk.stand_y()
	if not _started:
		base_y = stand
		dist = float(v.dist)
	else:
		base_y += (stand - base_y) * minf(1.0, dt * 8.0)
	var tp := view_xform(v, pos, base_y, float(walk.yaw), float(walk.pitch))
	# 가림: 겨눔점에서 카메라 쪽으로 막힌 것까지
	var aim := aim_point(v, pos, base_y, float(walk.yaw))
	var want := clear_dist(walk, aim, tp.origin, float(v.dist))
	if not _started:
		dist = want
	elif want < dist:
		dist += (want - dist) * minf(1.0, dt * PULL_IN)
	else:
		dist += (want - dist) * minf(1.0, dt * PULL_OUT)
	pulled = want < float(v.dist) - 0.05
	_started = true
	var back := (tp.origin - aim).normalized()
	tp.origin = aim + back * dist
	var gy: float = walk.body.ground(tp.origin.x, tp.origin.z) + 0.4
	tp.origin.y = maxf(tp.origin.y, gy)
	var k := fp_k(walk)
	walk.cam.transform = tp.interpolate_with(eye, k) if k > 0.001 else tp
	walk.cam.fov = lerpf(float(v.fov), float(walk.fov), k)
	if avatar != null:
		avatar.visible = k < HIDE_K and dist > HIDE_DIST
		avatar.step(walk, Vector3(pos.x, base_y, pos.y), dt)


## 1인칭으로 들어간 정도: 쌍안경이나 사진기를 든 만큼
static func fp_k(walk) -> float:
	var k := maxf(float(walk.bin_k), float(walk.cam_k))
	return smoothstep(0.0, 1.0, k)


static func aim_point(v: Dictionary, pos: Vector2, y: float, yaw: float) -> Vector3:
	var fwd := Vector3(-sin(yaw), 0.0, -cos(yaw))
	var right := Vector3(cos(yaw), 0.0, -sin(yaw))
	return Vector3(pos.x, y + float(v.aim_h), pos.y) + fwd * float(v.lead) + right * float(v.side)


## 가림이 없을 때의 카메라(자리와 보는 쪽)
static func view_xform(v: Dictionary, pos: Vector2, y: float, yaw: float, look_pitch: float) -> Transform3D:
	var p := clampf(float(v.pitch) - (look_pitch + 0.04) * PITCH_K, PITCH_MIN, PITCH_MAX)
	var b := Basis.from_euler(Vector3(-p, yaw, 0.0))
	var aim := aim_point(v, pos, y, yaw)
	return Transform3D(b, aim + b.z * float(v.dist))


## 겨눔점에서 카메라 쪽으로 가린 것 없이 물러날 수 있는 거리
func clear_dist(walk, aim: Vector3, cam_at: Vector3, full: float) -> float:
	var body: WalkBody = walk.body
	var d := cam_at - aim
	var n := maxi(1, int(full / STEP))
	var circles := _circles_along(walk, aim, cam_at)
	for i in range(2, n + 1):
		var t := float(i) / float(n)
		var q := aim + d * t
		var gy := body.ground(q.x, q.z)
		if q.y < gy + 0.25:
			return maxf(MIN_DIST, full * float(i - 1) / float(n))
		var hy := q.y - gy
		for c: Vector4 in circles:
			if hy < c.w and Vector2(q.x - c.x, q.z - c.y).length() < c.z + CAM_PAD:
				return maxf(MIN_DIST, full * float(i - 1) / float(n))
	return full


## 길 위의 막힌 것(x, z, 반지름, 높이)
func _circles_along(walk, a: Vector3, b: Vector3) -> Array[Vector4]:
	var out: Array[Vector4] = []
	var seen := {}
	var span := Vector2(b.x - a.x, b.z - a.z).length()
	var n := maxi(1, int(span / 2.5))
	for i in n + 1:
		var q := a.lerp(b, float(i) / float(n))
		if walk.body.leaves != null:
			for c: Vector4 in walk.body.leaves.crowns_near(q.x, q.z, 3.0):
				if seen.has(c):
					continue
				seen[c] = true
				out.append(Vector4(c.x, c.y, c.z * CROWN_K, c.w))
		if walk.world != null and walk.world.has_method("solids_near"):
			for s: Vector3 in walk.world.solids_near(q.x, q.z):
				if seen.has(s):
					continue
				seen[s] = true
				if s.z <= 0.5:
					out.append(Vector4(s.x, s.y, s.z, POST_H))  # 줄기는 위의 crowns 가 덮음
				else:
					out.append(Vector4(s.x, s.y, s.z * SOLID_K, SOLID_H))
	return out
