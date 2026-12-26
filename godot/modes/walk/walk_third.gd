class_name WalkThird
extends RefCounted
## 걷는 화면의 3인칭 카메라(GD-0 walk-ctl, 12월 19일. 12월 18일 view-3rd 시험에서 이어 옴). 기본은 중간 시점(사람 뒤 8m, 30도 내려다봄).
## WalkMode.third 가 "" 이면 이 파일은 아무 일도 하지 않음(1인칭). 후보 이름을 주면 사람 뒤 위에서 따라가는 카메라와 사람 모형(WalkAvatar)을 씀.
##
## - 카메라: 사람의 발 위 aim_h 에 있는 겨눔점에서 보는 쪽(walk.yaw)의 뒤로, 내려다보는 각만큼 올라간 dist 떨어진 자리.
##   카메라는 늘 walk.yaw 쪽을 봄. 그래서 막대와 W A S D 는 화면에서 보이는 쪽으로 걷고(walk.gd 는 1인칭과 같은 식), 끌면 사람 둘레를 돎
## - 위아래 끌기(walk.pitch)는 내려다보는 각을 바꿈(view_down). LOW 까지는 카메라가 겨눔점 둘레를 오르내리고,
##   더 올리면 카메라는 땅 가까이(ORBIT_LO)에 머물고 고개만 들어 지평선 위로 UP_MAX 까지 봄(GD-46, 12월 26일)
## - 쌍안경과 사진기를 들면 FP_TIME 초 동안 1인칭 눈자리로 옮겨 가고, 모형을 숨김. 내리면 같은 빠르기로 돌아옴.
##   들 때는 3인칭 화면 가운데에 있던 것(바라보던 이웃이 있으면 그 이웃)이 그대로 가운데에 오게 눈의 각을 정하고(raise), 내리면 들기 전의 각으로(lower)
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
## 3인칭에서 walk.pitch 의 아래 끝(중간 시점에서 44도 내려다봄)
const PITCH_LO := -0.45
## walk.pitch 가 여기까지면(중간 시점에서 16도 내려다봄) 곧은 비율(PITCH_K)이고, 더 올리면 갈수록 빨리 올려다봄(PITCH_UP). 끝은 pitch_hi
const PITCH_HI := 0.35
const PITCH_UP := 0.65  # PITCH_HI 를 넘은 만큼의 제곱에 곱해 더함. 기본 시선에서 끝까지 화면 높이의 0.7배쯤 끌면 닿음
const UP_MAX := 0.61  # 지평선 위로 올려다보는 끝(라디안, 35도)
## 내려다보는 각이 LOW 보다 작아지면 카메라는 ORBIT_LO 까지만 내려가고 눈길만 따로 올라감(그대로 돌면 땅 밑으로 들어감)
const LOW := 0.28
const ORBIT_LO := 0.1
const LEVEL := 0.5  # 지평선 가까이나 위를 보다가 걸으면 PITCH_HI 로 돌아오는 가장 큰 빠르기(walk.pitch, 1초에)
## 쌍안경, 사진기를 들 때 가운데로 삼을 이웃: 화면 안에 있고, 화면 가운데에서 아래로는 이 각(라디안) 안
const AIM_BELOW := 0.14
const AIM_NEAR := 0.1  # 나는 새처럼 바라보기에 잡히지 않는 이웃은 화면 가운데에서 이 각 안이면
const AIM_TURN := 0.6  # 이웃 쪽으로 몸을 돌리는 끝(라디안)
const FAR_LOOK := -0.04  # 볼 이웃이 없을 때 쌍안경이 보는 각(라디안. 지평선 바로 아래라 먼 들판과 그 위가 함께 보임)
const HEAD_ROOM := 0.35  # 쌍안경으로 키 큰 이웃을 볼 때 머리를 두는 자리(화면 가운데에서 위로, 세로 시야의 비)
const AIM_FAR := 60.0  # 화면 가운데에 있는 나무나 집을 찾는 거리(m)
const PITCH_MIN := 0.04
const PITCH_MAX := 1.35
const FP_TIME := 0.3  # 쌍안경, 사진기를 들고 내릴 때 1인칭과 3인칭 사이를 옮겨 가는 시간(초)
## 막대나 키로 걷는 동안 카메라가 사람 뒤로 돌아오는 가장 큰 빠르기(라디안/초). 0 이면 돌지 않음.
## 0.8 이었을 때 막대로 비스듬히 12초 걸으면 카메라가 390도 돌아 맴돌았음(12월 26일에 잼).
## 막대는 미는 쪽이 카메라를 따라 함께 돌아서, 돌려도 어긋남이 줄지 않고 끝없이 맴돎. 그래서 누른 곳으로 걷기(WalkMode.AUTO_TURN)와 달리 끔
const RECENTER := 0.0
## 가림을 피해 움직이는 것(거리, 각, 겨눔점, 높이)은 모두 _glide 로 따라감: [가장 큰 빠르기, 빠르기가 바뀌는 끝(1초에), 가까워질 때의 비율].
## 빠르기가 한 장면에 확 바뀌지 않아야 튀어 보이지 않음(12월 26일 잰 것: 목표가 계단처럼 바뀌는데 첫 장면이 가장 빨라서 튀었음)
const PULL_IN := [8.0, 16.0, 4.5]  # 가려서 당길 때(m)
const PULL_OUT := [3.5, 6.0, 1.6]  # 가림이 풀려 물러날 때(m)
const TURN_BY := [0.7, 1.4, 2.2]  # 가림을 피해 바꾼 내려다보는 각(라디안). 손으로 둘러본 각은 곧바로 따름
const LEAD_BY := [3.0, 9.0, 5.0]  # 앞이 막혀 겨눔점을 당기거나 다시 내밀 때(m)
const RISE_BY := [6.0, 25.0, 9.0]  # 딛는 높이와 땅을 피해 올린 높이(m)
## 걷는 쪽과 도는 쪽으로 이만큼 앞(초)까지 가림을 미리 봄. 이어질 가림이면 닿기 전에 당기기 시작하고, 곧 지나갈 가림이면 그대로 둠
const AHEAD := [0.0, 0.25, 0.5, 0.75, 1.0]
const AHEAD_EVERY := 0.1333  # 앞의 때를 모두 한 번씩 다시 보는 간격(초). 한 장면에 몰지 않고 차례로 하나씩 봄
const AHEAD_V := 3.0  # 앞의 가림까지 남은 1초에 이만큼(m)은 아직 덜 당겨도 됨
const BRIEF := 0.4  # 이보다 짧게 스치는 가림에는 당기지 않음(초)
const NEAR := 2.5  # 이보다 가까이(m)는
const NEAR_T := 0.9  # 가림이 이만큼 이어질 때만 당김(초). 줄기 하나 때문에 사람 코앞까지 들어가지 않게
const OUT_WAIT := 0.6  # 트인 지 이만큼 지나야 물러남(초). 나무 사이에서 당겼다 물러났다 하지 않게
const INSIDE := 3.5  # 숨는 자리에서 눈높이로 보는 동안 쥐고 있을 거리(m). 나올 때 한 번에 제 거리까지 물러나지 않고 여기서부터 천천히 물러남
const MIN_DIST := 0.3
const STEP := 0.25  # 가림을 찍어 보는 간격(m)
## 막힌 것의 둘레에서 카메라를 이만큼 떨어뜨림. 12월 19일 0.35m에서 줄임: 0.75배로 놓인 정자는 지붕 밑이 마루 위 1.5m라 0.35m면 카메라를 놓을 데가 없었음
const CAM_PAD := 0.2
## 가림을 피해 바꿔 볼 내려다보는 각(라디안, 기본 각에 더함). 낮게(탐조대와 정자 지붕 밑, 나무 가지 밑), 높게(울타리, 바위 너머)
const TRY := [-0.2, -0.36, -0.5, 0.25, 0.5]
const TRY_EVERY := 0.2  # 각을 모두 한 번씩 바꿔 보는 간격(초). 이것도 차례로 나눠 봄
const TRY_COST := 2.5  # 각을 1라디안 바꾸는 것을 거리 몇 m 손해로 치는가
const TRY_UNDER := 0.7  # 손으로 정한 각에서 물러날 수 있는 거리가 제 거리의 이만큼보다 짧을 때만 각을 바꿔 봄
const TRY_KEEP := 1.5  # 지금 고른 각은 이만큼(m) 좋게 쳐서, 비슷한 두 각을 오가지 않게 함
const TRY_STAY := 0.8  # 가림이 풀려도 이만큼은 고른 각을 지킴(초)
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
var held := -0.04  # 쌍안경, 사진기를 든 동안 간직한 3인칭의 walk.pitch
var eye_pitch := -0.04  # 내린 뒤 돌아오는 동안의 1인칭 눈길(마지막으로 보던 각)
var turn := 0.0  # 이웃 쪽으로 더 돌 만큼(라디안. 드는 동안 나눠 돎)
var lead := 0.0  # 겨눔점을 앞당긴 만큼(앞이 막히면 줄임)
var pulled := false  # 지금 가림으로 당겼는가(시험과 보고용)
var tried := false  # 이번 장면에 내려다보는 각을 바꿔 봤는가(시험과 보고용)
var _started := false
var _last_pos := Vector2(INF, INF)
var _obs: Array = []
var _obs_at := Vector2(INF, INF)
var _obs_t := 0.0
var _try_t := 0.0
var _try_i := 0  # 다음에 볼 각(0은 손으로 정한 각, 그 뒤로 TRY)
var _try_got: Array = []  # 이번 차례에 본 각마다의 트인 정도
var _try_off := 0.0  # 가림을 피해 고른 내려다보는 각의 차이
var _try_now := 0.0  # 그 차이 가운데 지금 화면에 든 만큼
var _try_clear := 0.0  # 손으로 정한 각이 트여 있은 시간
var _block_t := 0.0  # 가림이 이어진 시간
var _near_t := 0.0  # NEAR 안으로 당겨야 하는 가림이 이어진 시간
var _out_t := 0.0  # 물러날 수 있게 된 뒤의 시간
var _fits: Array = []  # AHEAD 의 때마다 물러날 수 있는 거리
var _fit_t := 0.5
var _fit_i := 0  # 다음에 볼 앞의 때
var _lift := 0.0  # 땅을 피해 올린 높이
var _v := {}  # _glide 로 따라가는 것들의 지금 빠르기
var _go := Vector2.ZERO  # 걷는 빠르기(m/초, 앞을 미리 볼 때)
var _spin := 0.0  # 보는 쪽이 도는 빠르기(라디안/초)
var _last_yaw := 0.0
var _list: Array = []  # 이번 장면의 카메라 쪽에 걸칠 수 있는 가림 후보
var _sight: Array = []  # 이번 장면의 사람 가슴과 머리


static func has_view(id: String) -> bool:
	return VIEWS.has(id)


func set_view(id: String, walk: Node3D) -> void:
	view = id if VIEWS.has(id) else ""
	held = -0.04
	turn = 0.0
	reset()
	if view != "" and avatar == null:
		avatar = WalkAvatar.new()
		avatar.name = "Avatar"
		walk.add_child(avatar)
		avatar.top_level = true
		if walk.has_method("get_look"):
			avatar.set_look(walk.get_look())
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
	_v.clear()
	_fits.clear()
	_try_i = 0
	_try_t = 0.0
	_fit_t = 0.5  # 각을 보는 장면과 앞을 보는 장면이 엇갈리게(초당 60장면)
	_block_t = 0.0
	_near_t = 0.0
	_out_t = 0.0
	_try_off = 0.0
	if avatar != null:
		avatar.reset()


## 한 장면의 카메라와 모형. eye 는 1인칭 눈자리(walk.gd 가 셈한 것). 쌍안경과 사진기를 든 만큼(fp) eye 쪽으로 옮김
func apply(walk, eye: Transform3D, dt: float, act: bool = true) -> void:
	var v: Dictionary = VIEWS[view]
	var pos: Vector2 = walk.pos
	var stand: float = walk.stand_y()
	if _started and pos.distance_to(_last_pos) > JUMP:
		reset()
	var yaw := float(walk.yaw)
	_track(pos, yaw, dt)
	var want_fp := 1.0 if act and (walk.binoc or walk.cam_on) else 0.0
	if not _started:
		base_y = stand
		fp = want_fp
	else:
		base_y = _glide("base", base_y, stand, dt, RISE_BY)
		fp = move_toward(fp, want_fp, dt / FP_TIME)
	var full := float(v.dist)
	_gather(walk, pos, full, dt)
	var fwd := Vector3(-sin(yaw), 0.0, -cos(yaw))
	var right := Vector3(cos(yaw), 0.0, -sin(yaw))
	var chest := Vector3(pos.x, base_y + float(v.aim_h), pos.y)
	var lead_to := _free_along(walk, chest, fwd, float(v.lead))
	lead = lead_to if not _started else _glide("lead", lead, lead_to, dt, LEAD_BY)
	var aim := chest + fwd * lead + right * float(v.side)
	var look_down := view_down(v, held if walk.binoc or walk.cam_on else float(walk.pitch))
	var p0 := orbit(look_down)
	_pick_off(walk, v, p0, dt)
	# 손으로 둘러본 각(p0)은 곧바로, 가림을 피해 바꾼 각만 천천히
	_try_now = _try_off if not _started else _glide("try", _try_now, _try_off, dt, TURN_BY)
	cam_pitch = clampf(p0 + _try_now, PITCH_MIN, PITCH_MAX)
	var back := back_dir(cam_pitch, yaw)
	var want := _fit_at(walk, v, 0.0, cam_pitch)
	pulled = want < full - 0.05
	_block_t = _block_t + dt if pulled else 0.0
	_near_t = _near_t + dt if want < NEAR else 0.0
	if not _started:
		dist = want
	else:
		var goal := _goal(walk, v, want, p0, dt)
		if walk.hide_view.settling(walk):
			goal = maxf(goal, minf(dist, INSIDE))
		_follow_dist(goal, dt)
		if walk.hide_view.k >= 1.0 and dist > INSIDE:  # 이때 3인칭의 자리는 화면에 나오지 않음
			dist = INSIDE
			_v.erase("dist")
	var at := aim + back * dist
	at.y += _ground_lift(walk, at, dt)
	_started = true
	# 올려다볼수록 손으로 정한 각을 그대로 씀(가림을 피해 바꾼 각은 카메라의 자리에만)
	var down := lerpf(cam_pitch, look_down, smoothstep(0.0, 1.0, (LOW - look_down) / LOW))
	var tp := Transform3D(Basis.from_euler(Vector3(-down, yaw, 0.0)), at)
	var k := smoothstep(0.0, 1.0, fp)
	tp = walk.hide_view.blend(tp)  # 숨는 자리 안의 눈높이(walk_hide.gd)
	walk.cam.transform = tp.interpolate_with(eye, k) if k > 0.001 else tp
	walk.cam.fov = lerpf(walk.hide_view.blend_fov(float(v.fov)), float(walk.fov), k)
	if listener != null:
		listener.global_transform = Transform3D(Basis.from_euler(Vector3(0.0, yaw, 0.0)), Vector3(pos.x, base_y + 1.25, pos.y))
	if avatar != null:
		var head := Vector3(pos.x, base_y + 1.25, pos.y)
		avatar.visible = k < HIDE_K and walk.cam.transform.origin.distance_to(head) > walk.hide_view.head_clear(HEAD_CLEAR)
		avatar.step(walk, Vector3(pos.x, base_y, pos.y), dt, fp)


# ---------------------------------------------------------------- 가림과 땅을 피해 부드럽게 따라가기

## x 를 goal 로 옮김. 빠르기의 끝, 빠르기가 바뀌는 끝을 지켜서 떠날 때와 닿을 때 모두 매끄러움. 초당 장면 수가 달라도 같은 길
func _glide(key: String, x: float, goal: float, dt: float, by: Array) -> float:
	var e := goal - x
	var to := signf(e) * minf(float(by[0]), minf(absf(e) * float(by[2]), sqrt(1.4 * float(by[1]) * absf(e))))
	var now := move_toward(float(_v.get(key, 0.0)), to, float(by[1]) * dt)
	_v[key] = now
	return x + now * dt


## 걷는 빠르기와 도는 빠르기(앞을 미리 볼 때 씀)
func _track(pos: Vector2, yaw: float, dt: float) -> void:
	if not _started or dt <= 0.0:
		_go = Vector2.ZERO
		_spin = 0.0
	else:
		var k := minf(1.0, dt * 12.0)
		_go += ((pos - _last_pos) / dt - _go) * k
		var d := angle_difference(_last_yaw, yaw)
		_spin += ((clampf(d / dt, -3.0, 3.0) if absf(d) < 0.5 else 0.0) - _spin) * k
	_last_pos = pos
	_last_yaw = yaw


## t 초 뒤의 사람과 보는 쪽에서, 내려다보는 각 p 로 물러날 수 있는 거리. 그때의 가림 후보(_list, _sight)도 정해 둠
func _fit_at(walk, v: Dictionary, t: float, p: float) -> float:
	var pos: Vector2 = walk.pos + _go * t
	var yaw := float(walk.yaw) + _spin * minf(t, 0.3)
	var y := base_y
	if t > 0.0:
		y += float(walk.body.ground(pos.x, pos.y)) - float(walk.body.ground(walk.pos.x, walk.pos.y))
	var fwd := Vector3(-sin(yaw), 0.0, -cos(yaw))
	var aim := Vector3(pos.x, y + float(v.aim_h), pos.y) + fwd * lead + Vector3(cos(yaw), 0.0, -sin(yaw)) * float(v.side)
	_sight = [Vector3(pos.x, y + 0.9, pos.y), Vector3(pos.x, y + 1.3, pos.y)]
	_list = _along(Vector2(aim.x, aim.z), Vector2(-fwd.x, -fwd.z), float(v.dist), lead + 0.6)
	return fit_dist(walk, aim, back_dir(p, yaw), float(v.dist))


## 막혔으면 내려다보는 각을 바꿔 봄(TRY_EVERY 초에 걸쳐 하나씩). 지금과 조금 뒤를 함께 보고, 지금 고른 각을 좋게 쳐서 오가지 않게 함
func _pick_off(walk, v: Dictionary, p0: float, dt: float) -> void:
	var n := TRY.size() + 1
	if not _started:
		for i in n:
			_try_one(walk, v, p0)
		return
	_try_t += dt * n / TRY_EVERY
	for i in mini(n, int(_try_t + 1e-4)):
		_try_t -= 1.0
		_try_one(walk, v, p0)


func _try_one(walk, v: Dictionary, p0: float) -> void:
	var full := float(v.dist)
	if _try_i == 0:
		_try_got = [_worth(walk, v, p0)]
		tried = float(_try_got[0]) < full * TRY_UNDER  # 조금 당기면 되는 가림에는 각을 바꾸지 않고, 바꿨던 각도 되돌림
		_try_clear = 0.0 if tried or not _started else _try_clear + TRY_EVERY
		if not tried and (_try_clear >= TRY_STAY or not _started):
			_try_off = 0.0
	elif tried:
		_try_got.append(_worth(walk, v, clampf(p0 + float(TRY[_try_i - 1]), PITCH_MIN, PITCH_MAX)))
	_try_i = (_try_i + 1) % (TRY.size() + 1)
	if _try_i != 0 or not tried:
		return
	var best := float(_try_got[0]) + (TRY_KEEP if _started and _try_off == 0.0 else 0.0)
	var pick := 0.0
	for i in TRY.size():
		var off := clampf(p0 + float(TRY[i]), PITCH_MIN, PITCH_MAX) - p0
		var sc := float(_try_got[i + 1]) - absf(off) * TRY_COST
		if _started and absf(_try_off - off) < 0.05:
			sc += TRY_KEEP
		if sc > best + 0.05:
			best = sc
			pick = off
	_try_off = pick


## 내려다보는 각 p 가 얼마나 트였나: 지금과 0.3초 뒤에 물러날 수 있는 거리의 평균
func _worth(walk, v: Dictionary, p: float) -> float:
	var c := _fit_at(walk, v, 0.0, p)
	return c if not _started or (_go.length() < 0.2 and absf(_spin) < 0.1) else (c + _fit_at(walk, v, 0.3, p)) * 0.5


## 이번 장면에 카메라가 향할 거리. want 는 지금 물러날 수 있는 거리
func _goal(walk, v: Dictionary, want: float, p0: float, dt: float) -> float:
	var full := float(v.dist)
	var n := AHEAD.size() - 1
	var still := _go.length() < 0.2 and absf(_spin) < 0.1 and absf(_try_off - _try_now) < 0.02
	_fit_t += dt * n / AHEAD_EVERY
	var todo := mini(n, int(_fit_t + 1e-2))
	_fit_t = maxf(0.0, _fit_t - todo)
	if _fits.size() != AHEAD.size():
		_fits.resize(AHEAD.size())
		_fits.fill(want)
		todo = n
	if still:
		_fits.fill(want)
	elif todo > 0:
		var now_list := _list  # 가림 후보는 지금 것을 돌려 둠
		var now_sight := _sight
		for i in todo:
			_fit_i = _fit_i % n + 1
			_fits[_fit_i] = _fit_at(walk, v, AHEAD[_fit_i], clampf(p0 + lerpf(_try_now, _try_off, AHEAD[_fit_i] / 0.6), PITCH_MIN, PITCH_MAX))
		_list = now_list
		_sight = now_sight
	_fits[0] = want
	var goal := full
	var i := 0
	while i < AHEAD.size():
		if float(_fits[i]) >= full - 0.05:
			i += 1
			continue
		# 이어진 가림 한 토막(i 부터 j 앞까지)
		var j := i
		var need := full
		var close := _near_t if i == 0 else 0.0  # NEAR 안으로 당겨야 하는 때의 길이
		while j < AHEAD.size() and float(_fits[j]) < full - 0.05:
			need = minf(need, float(_fits[j]) + AHEAD_V * float(AHEAD[j]))
			if float(_fits[j]) < NEAR and j > 0:
				close += float(AHEAD[j]) - float(AHEAD[j - 1])
			j += 1
		var last: float = float(AHEAD[j - 1]) - float(AHEAD[i]) + (_block_t if i == 0 else 0.15)
		if last >= BRIEF:
			goal = minf(goal, need if close >= NEAR_T else maxf(need, minf(NEAR, dist)))
		elif i == 0:
			goal = minf(goal, dist)  # 곧 지나갈 가림: 당기지도 물러나지도 않음
		i = j
	return goal


func _follow_dist(goal: float, dt: float) -> void:
	_out_t = _out_t + dt if goal > dist + 0.05 else 0.0
	if goal > dist and _out_t < OUT_WAIT:
		goal = dist
	dist = maxf(MIN_DIST, _glide("dist", dist, goal, dt, PULL_IN if goal < dist or float(_v.get("dist", 0.0)) < 0.0 else PULL_OUT))


## 카메라 자리 at 이 땅(물낯) 0.4m 위에 있도록 올릴 높이. 걷는 쪽 앞의 땅을 미리 보고 천천히 올리고, 땅에 묻히는 것만 바로 막음
func _ground_lift(walk, at: Vector3, dt: float) -> float:
	var need := 0.0
	for t: float in [0.0, 0.2, 0.4]:
		need = maxf(need, float(walk.body.ground(at.x + _go.x * t, at.z + _go.y * t)) + 0.4 - at.y)
	_lift = need if not _started else maxf(0.0, _glide("lift", _lift, need, dt, RISE_BY))
	return maxf(_lift, float(walk.body.ground(at.x, at.z)) + 0.15 - at.y)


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


## 손으로 위아래로 둘러본 만큼을 더한 내려다보는 각(음수면 올려다봄)
static func view_down(v: Dictionary, walk_pitch: float) -> float:
	var over := maxf(0.0, walk_pitch - PITCH_HI)
	return clampf(float(v.pitch) - (walk_pitch + 0.04) * PITCH_K - over * over * PITCH_UP, -UP_MAX, PITCH_MAX)


## 올려다보는 끝(UP_MAX)에 닿는 walk.pitch
static func pitch_hi(v: Dictionary) -> float:
	var rest := maxf(0.0, float(v.pitch) - (PITCH_HI + 0.04) * PITCH_K + UP_MAX)
	return PITCH_HI + (sqrt(PITCH_K * PITCH_K + 4.0 * PITCH_UP * rest) - PITCH_K) / (2.0 * PITCH_UP)


## 내려다보는 각 down 일 때 카메라가 겨눔점 위로 올라간 각. LOW 까지는 같고, 그 아래로는 매끄럽게 ORBIT_LO 로
static func orbit(down: float) -> float:
	return down if down >= LOW else ORBIT_LO + (LOW - ORBIT_LO) * exp((down - LOW) / (LOW - ORBIT_LO))


static func look_pitch(v: Dictionary, walk_pitch: float) -> float:
	return orbit(view_down(v, walk_pitch))


## 걷는 동안 지평선 가까이나 위를 보던 눈길을 PITCH_HI 로 천천히 되돌린 walk.pitch(그 아래는 손으로 정한 그대로)
static func level(walk_pitch: float, dt: float) -> float:
	var over := walk_pitch - PITCH_HI
	return walk_pitch if over <= 0.0 else walk_pitch - minf(over, minf(LEVEL, over * 1.5 + 0.02) * dt)


# ---------------------------------------------------------------- 쌍안경, 사진기를 들고 내릴 때의 눈길

## 쌍안경이나 사진기를 듦: 3인칭의 각을 간직하고, 화면 가운데에 있던 것을 눈자리에서 보는 각을 walk.pitch 로.
## 쌍안경은 볼 이웃이 없으면 먼 데(FAR_LOOK)를 보고, 사진기는 가까운 것도 찍으니 가운데의 것을 지킴
func raise(walk) -> void:
	held = float(walk.pitch)
	if _started and fp > 0.001:
		walk.pitch = eye_pitch  # 내리던 중이거나 쌍안경과 사진기를 바꿔 듦: 보던 눈길 그대로
		return
	if not _started:
		walk.cam.transform = view_xform(VIEWS[view], walk.pos, walk.stand_y(), walk.yaw, held)
		walk.cam.fov = float(VIEWS[view].fov)
	else:
		_catch_up(walk)
	var eye := Vector3(walk.pos.x, walk.stand_y() + walk.cfg.eye, walk.pos.y)
	var n := _target(walk)
	var xf: Transform3D = walk.cam.transform
	var to := (WalkWatch.body_mid(n) if n != null else _ray_end(walk, xf.origin, -xf.basis.z, eye)) - eye
	var far := maxf(0.05, Vector2(to.x, to.z).length())
	var p := atan2(to.y, far)
	if walk.binoc and n != null:
		# 가까운 키 큰 이웃은 몸 가운데를 보면 머리가 잘림. 머리가 들어오게 올리되, 몸 가운데도 화면에 남게
		var room := deg_to_rad(walk.cfg.binoc_fov) * HEAD_ROOM
		var head := atan2(n.global_position.y + WalkWatch.head_h(n) - eye.y, far)
		p = maxf(p, minf(head - room, p + room))
	elif walk.binoc:
		p = maxf(p, FAR_LOOK)  # 볼 이웃이 없으면 발 앞의 땅 대신 먼 데. 나무 꼭대기나 하늘을 보던 중이면 그대로
	walk.pitch = clampf(p, -WalkCfg.PITCH_MAX, WalkCfg.PITCH_MAX)
	turn = clampf(angle_difference(float(walk.yaw), atan2(-to.x, -to.z)), -AIM_TURN, AIM_TURN)


## 내림: 들기 전의 3인칭 각으로 돌아감(돌아오는 동안 눈길은 보던 각에서 시작)
func lower(walk) -> void:
	eye_pitch = float(walk.pitch)
	walk.pitch = held
	turn = 0.0


## 이번 장면에 이웃 쪽으로 돌 만큼. 눈자리에 닿을 때(FP_TIME) 다 돎
func turn_step(dt: float) -> float:
	if turn == 0.0:
		return 0.0
	var d := turn * clampf(dt / maxf(1e-4, (1.0 - fp) * FP_TIME), 0.0, 1.0)
	turn -= d
	return d


## 카메라는 앞 장면에 놓은 것이라, 그 뒤에 자리나 보는 쪽이 바뀌었으면 사람 둘레로 그만큼 옮겨 맞춤(드는 셈이 앞 장면의 쪽을 보지 않게)
func _catch_up(walk) -> void:
	var xf: Transform3D = walk.cam.transform
	var spin := Basis(Vector3.UP, angle_difference(atan2(xf.basis.z.x, xf.basis.z.z), float(walk.yaw)))
	var was := Vector3(_last_pos.x, base_y, _last_pos.y)
	var now := Vector3(walk.pos.x, base_y if _last_pos.distance_to(walk.pos) < JUMP else float(walk.stand_y()), walk.pos.y)
	walk.cam.transform = Transform3D(spin * xf.basis, now + spin * (xf.origin - was))


## 들 때 볼 이웃: 보는 쪽 가까이의 바라보던 이웃, 쌍안경에 잡힐 이웃, 옆쪽의 바라보던 이웃, 화면 가운데의 나는 새. 없으면 null.
## 바라보기의 폭(30도)은 쌍안경(13도)보다 넓어서, 곁의 이웃을 늘 먼저 고르면 가운데에 둔 먼 이웃을 두고 몸이 옆으로 돎(바닷가의 물범과 칠게)
func _target(walk) -> Node3D:
	var xf: Transform3D = walk.cam.transform
	var near: Variant = walk.look_node
	var off := _cos_off(walk, near)
	if off > WalkCfg.CONE_BINOC and _aimable(walk, near, xf):
		return near
	var n: Variant = (walk.watch.pick(walk.actor_list(), walk.pos, walk.yaw, 1.0, walk.hide != "")[0] as Dictionary).get("node") if walk.watch != null else null
	if _aimable(walk, n, xf):
		return n
	if off > WalkCfg.CONE and _aimable(walk, near, xf):
		return near
	var best := AIM_NEAR
	var bird: Node3D = null
	for a: Dictionary in walk.actor_list():
		if a.gone or a.state == "away" or not (a.node is Node3D):
			continue
		var to := WalkWatch.body_mid(a.node) - xf.origin
		if to.length() < AIM_FAR and to.angle_to(-xf.basis.z) < best:
			best = to.angle_to(-xf.basis.z)
			bird = a.node
	return bird


## 사람에게서 본 이웃의 쪽과 보는 쪽 사이의 코사인(이웃이 없으면 -1)
func _cos_off(walk, n: Variant) -> float:
	if n == null or not is_instance_valid(n) or not (n is Node3D):
		return -1.0
	var d: Vector2 = Vector2(n.global_position.x, n.global_position.z) - walk.pos
	return cos(angle_difference(float(walk.yaw), atan2(-d.x, -d.y)))


## 들 때 가운데로 삼을 만한 이웃인가: 화면 안에 보이고, 화면 가운데보다 한참 아래(하늘을 볼 때 발치)가 아님
func _aimable(walk, n: Variant, xf: Transform3D) -> bool:
	if n == null or not is_instance_valid(n) or not (n is Node3D):
		return false
	var q := xf.affine_inverse() * WalkWatch.body_mid(n)
	if q.z > -0.1:
		return false
	var sz: Vector2 = walk.get_viewport().get_visible_rect().size
	var t := tan(deg_to_rad(float(walk.cam.fov)) * 0.5)
	return absf(q.y / -q.z) < t and absf(q.x / -q.z) < t * sz.x / maxf(1.0, sz.y) and atan2(q.y, -q.z) > -AIM_BELOW


## from 에서 dir 로 본 눈길이 처음 닿는 곳(사람보다 앞의 나무, 집, 벽, 땅). 아무것도 없으면 eye 에서 그쪽으로 아주 먼 곳
func _ray_end(walk, from: Vector3, dir: Vector3, eye: Vector3) -> Vector3:
	var flat := Vector2(dir.x, dir.z).normalized()
	var a2 := Vector2(from.x, from.z)
	var list := []
	if walk.body.leaves != null:
		for t: Dictionary in walk.body.leaves.crown_shapes_near(walk.pos.x, walk.pos.y, AIM_FAR):
			if (t.c as Vector2).distance_to(WalkWalls.closest(t.c, a2, a2 + flat * AIM_FAR)) < float(t.r):
				list.append(t)
	var boxes: Array = walk.body.walls.cam_boxes_near(walk.pos.x, walk.pos.y, AIM_FAR) if walk.body.walls != null else []
	var prev := 0.0
	var t := 0.0
	while t < AIM_FAR * 2.0:
		var q := from + dir * t
		var q2 := Vector2(q.x, q.z)
		if (q2 - (walk.pos as Vector2)).dot(flat) > 0.6:
			var g: float = walk.body.ground(q.x, q.z)
			if q.y <= g:
				for i in 10:
					var mid := (prev + t) * 0.5
					var m := from + dir * mid
					if m.y <= float(walk.body.ground(m.x, m.z)):
						t = mid
					else:
						prev = mid
				return from + dir * t
			for c: Dictionary in list:
				if q2.distance_to(c.c) < WalkLeaves.crown_r_at(c, q.y) * CROWN_K:
					return q
			for b: Dictionary in boxes:
				if WalkWalls.in_box(b, q, 0.0):
					return q
			if q.y - g < SOLID_H:
				for s: Vector3 in walk.world.solids_near(q.x, q.z):
					if s.z > 0.5 and q2.distance_to(Vector2(s.x, s.y)) < s.z:
						return q
		prev = t
		t += 0.2 if t < 20.0 else 0.5
	return eye + dir * 1000.0


## 겨눔점에서 카메라 쪽(뒤 위)
static func back_dir(p: float, yaw: float) -> Vector3:
	return Basis.from_euler(Vector3(-p, yaw, 0.0)).z


static func aim_point(v: Dictionary, pos: Vector2, y: float, yaw: float) -> Vector3:
	var fwd := Vector3(-sin(yaw), 0.0, -cos(yaw))
	var right := Vector3(cos(yaw), 0.0, -sin(yaw))
	return Vector3(pos.x, y + float(v.aim_h), pos.y) + fwd * float(v.lead) + right * float(v.side)


## 가림이 없을 때의 카메라(자리와 보는 쪽)
static func view_xform(v: Dictionary, pos: Vector2, y: float, yaw: float, look_p: float) -> Transform3D:
	var aim := aim_point(v, pos, y, yaw)
	return Transform3D(Basis.from_euler(Vector3(-view_down(v, look_p), yaw, 0.0)), aim + back_dir(look_pitch(v, look_p), yaw) * float(v.dist))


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
			# 닿는 자리를 STEP 보다 잘게 좁힘(찍는 간격만큼 계단처럼 바뀌지 않게)
			var lo := full * float(i - 1) / float(n)
			var hi := t
			for k in 5:
				var mid := (lo + hi) * 0.5
				var m := aim + back * mid
				if m.y < float(walk.body.ground(m.x, m.z)) + 0.25 or _hit(walk, list, m, CAM_PAD, false):
					hi = mid
				else:
					lo = mid
			d = lo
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
