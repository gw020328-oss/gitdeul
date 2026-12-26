class_name Actor
extends Node3D
## 판 위의 이웃 하나(웹 판 actors.js 의 a). 그룹 "actors" 에 듦.
## 움직임은 갈래마다 따로 있는 상태 기계(gait_*.gd)가 정하고, 이 노드는 자리와 몸짓과 모형만 쥠. 자리는 미터.
## 걷는 화면(G4)이 읽는 꼴: global_position, sp, move, state, gone, intruder, guest (modes/walk/README.md).

## 경계를 시작했을 때(걷는 새가 알아채고 처음 경계로 들어갈 때). 소리(audio/)가 두루미 울음을 이웃의 자리에서 틀려고 받음
signal alerted

const GROUP := "actors"
const U := ActorCfg.U

# --- 걷는 화면이 읽는 꼴
var sp := ""  # 종 id
var move := "ground"  # walker, floater, hover, swim, plant, ground, perch, lounger, stand
var state := "idle"  # 움직임마다의 상태. away, fly, land 는 바라보지 못함
var gone := false
var intruder := false
var guest := false

# --- 이웃의 몸
var kind := "bird"
var zone := ""
var cell := ""
var i := 0  # 같은 종 가운데 몇째
var stage := 1  # 들름 1, 머묾 2, 깃듦 3
var wary := 1.0  # 단계에 따라 거리에 곱하는 값
var p := Vector2.ZERO  # 땅 위 자리 x, z (m)
var home := Vector2.ZERO  # 오는 칸의 가운데
var spot := Vector2.ZERO  # 처음 선 자리
var tgt := Vector2.ZERO  # 가려는 자리
var yaw := 0.0
var pitch := 0.0
var alt := 0.0  # 땅(물)에서 뜬 높이
var y0 := 0.0  # 몸을 놓은 땅의 높이
var base_y := NAN  # 날거나 내려앉는 동안 높이의 기준
var perch_y := NAN  # 나무 위에 앉는 높이
var t := 0.0  # 지금 상태가 남은 시간
var clock := 0.0
var calm := 0.0
var walking := 0.0  # 걷는 정도 0~1
var ph := 0.0  # 걸음의 때
var prev := ""
var orb := 0.0
var dive := 0.0
var mode := "idle"  # 모형에게 부르는 몸짓 이름
var mode_speed := 1.0

# --- 모형
var meshy := false  # 그림에서 만든 무거운 모형인가
var rig := {}  # 간단한 뼈대에 묶은 Meshy 모형(ActorModels.info). 없으면 빈 사전. meshy 는 거짓인 채로 간단한 모형처럼 움직임
var swapped := false  # 날아오르며 간단한 모형으로 바꿨는가
var h := 0.0  # 그림에서 만든 모형의 키(m). 간단한 모형이면 0
var size := 0.0  # 몸의 크기(m)
var model_scale := 1.0
var model: Node3D = null
var anim: ActorAnim = null
var wings: ActorWings = null  # 받은 모형에 붙인 나는 몸(날개막, 날개). 없으면 null
var show_fish: ActorIntruderFish = null  # 불청객 물고기의 몸빛과 물살. 다른 이웃은 null
var pending := {}  # 세우기 전에 정한 모형과 배율({info, scale}). build_model 이 씀
var acc := 0.0  # 덜 자주 셈할 때 쌓아 둔 시간
var ticks := 0  # 지금까지 셈한 횟수(덜 자주 셈하는지 시험이 봄)

# --- 날기와 내려앉기
var leaving := false
var returns := false  # 놀라 날아갔다가 조용해지면 돌아오는가
var back := 0.0  # 돌아오기까지 남은 시간(초)
var fly := {}  # fx, fz, fv, vmax, climb, ft
var land_info := {}  # x0, z0, x1, z1, h, t, dur

# --- 구역마다의 움직임(냇가, 숲, 바닷가)
var leader: Actor = null  # 무리 짓는 물고기의 우두머리(첫째)
var fear := 0.0  # 사람이 달아나는 거리 안에 있은 시간(얼어붙기에 씀)
var phase := 0.0  # 갈래마다 쓰는 시계(달리다 멈추기, 물때 등)
var hop := {}  # 가지에서 가지로 옮기는 중(x0, z0, y0, x1, z1, y1, t, dur)
var perches: Array = []  # 앉을 수 있는 나무 자리(Vector3)
var clings: Array = []  # 줄기에 매달릴 자리(Transform3D). perches 와 같은 차례. 비면 가지에 앉음
var cling := -1  # 지금(옮기는 중이면 떠나온) 매달린 자리의 번호
var hole := Vector2.ZERO  # 게의 구멍

var cfg: ActorCfg
var land: ActorLand
var rng := RandomNumberGenerator.new()
var _gates := {}


func _init() -> void:
	rotation_order = EULER_ORDER_YXZ  # 웹 판과 같게: 돌고 나서 기울임


func _enter_tree() -> void:
	add_to_group(GROUP)


func rand() -> float:
	return rng.randf()


## 이 자리에 마른땅이나 물이 맞는가(움직임에 따라 다름)
func ok(x: float, z: float) -> bool:
	match move:
		"floater":
			return land.is_water(x, z)
		"swim":
			return land.is_water(x, z, ActorCfg.FISH_MIN_DEPTH)
		"walker":
			return land.is_land(x, z, 0.1 * U)
		"shore":
			return land.is_land(x, z, 0.12 * U)  # 갯벌의 새는 얕은 물까지 걸어 들어감
		"amphibian":
			if not land.is_land(x, z, 99.0):  # 수달은 물과 뭍 어디든(집 칸만 빼고)
				return false
			var gap := land.trunk_gap(Vector2(x, z))  # 나무 밑동은 비켜 감. 이미 붙어 있으면 멀어지는 쪽만
			return gap > GaitAmphibian.CLEAR or gap > land.trunk_gap(p)
		"lounger":
			return land.is_open(x, z)  # 물범도 어디든. 누울 바위와 바다가 판 밖이라 둘레까지
	return land.is_land(x, z)


## 그 몸짓이 열리는 단계(장면표). 0 이면 모든 단계
func gate(t_name: String) -> int:
	if not _gates.has(t_name):
		_gates[t_name] = ActorCfg.gate_of(sp, kind, move, t_name)
	return _gates[t_name]


func may(t_name: String) -> bool:
	return stage >= gate(t_name)


## 쉬는 틈에 고개를 들고 살필 확률. 들름은 늘, 머묾부터는 가끔
func scan_p() -> float:
	return 1.0 if stage == 1 else 0.35


## 날 수 있는가: 새이고 간단한 모형에 fly 토막이 있음. 무거운 모형은 설정(heavyFly)이 켜졌을 때만
func flies() -> bool:
	return kind == "bird" and ActorModels.can_fly(sp) and (not meshy or cfg.heavy_fly)


## 모형을 세움. info 는 ActorModels.info 의 답. 없으면 임시 덩어리
func set_model(info: Dictionary, scale: float, with_anim: bool, anim_offset: float = 0.0) -> void:
	if model != null:
		if model.is_inside_tree():
			model.queue_free()
		else:
			model.free()
		model = null
		anim = null
		wings = null
	model_scale = scale
	if info.is_empty():
		model = _blob()
	else:
		model = (info.scene as PackedScene).instantiate()
	model.scale = Vector3.ONE * scale
	if not rig.is_empty() and info == rig:
		wings = ActorWings.fit(sp, model)
	elif meshy:
		wings = ActorBigWings.fit_big(sp, model)
	add_child(model)
	if not info.is_empty() and with_anim:
		anim = ActorAnim.attach(model, anim_offset)
	if kind == "fish":
		_no_shadow(model)
	if ActorIntruderFish.fits(self) and show_fish == null:
		show_fish = ActorIntruderFish.new(self)


## 세우기 전에 정해 둔 모형(pending)을 들임
func build_model(with_anim: bool) -> void:
	if pending.is_empty():
		return
	set_model(pending.info, float(pending.scale), with_anim, rand() * 2.0)
	pending = {}


func _blob() -> Node3D:
	var b: Array = ActorCfg.BLOB.get(kind, ActorCfg.BLOB.bird)
	var root := Node3D.new()
	var mi := MeshInstance3D.new()
	var sph := SphereMesh.new()
	sph.radius = 0.5
	sph.height = 1.0
	mi.mesh = sph
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(String(b[1]))
	mat.roughness = 0.8
	mi.material_override = mat
	var hh := float(b[0])
	mi.scale = Vector3(hh * 0.5, hh * 0.5, hh * 0.9)
	mi.position.y = hh * 0.35
	root.add_child(mi)
	return root


func _no_shadow(n: Node) -> void:
	if n is GeometryInstance3D:
		(n as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for c in n.get_children():
		_no_shadow(c)


## 뼈대에 묶은 Meshy 모형(rig)은 날개를 못 폄. 날 때(on 거짓)는 간단한 모형으로, 내려앉으면(on 참) 다시 바꿔 끼움. 크기는 같음
func wear_rig(on: bool) -> void:
	if rig.is_empty() or (wings != null and wings.clip == "fly"):  # 날개를 붙인 모형은 그대로 날음
		return
	var info: Dictionary = rig if on else ActorModels.info(ActorModels.path_for(sp, false))
	if not pending.is_empty():
		pending.info = info  # 아직 안 세웠으면 세울 것만 바꿈
	elif model != null and model.scene_file_path != (info.scene as PackedScene).resource_path:
		set_model(info, model_scale, anim != null)


## 날아오르는 순간 그림에서 만든 모형을 같은 종의 간단한 모형으로 바꿈. 선 키를 맞춤. 받은 몸에 날개를 붙였으면(ActorBigWings) 안 바꿈
func swap_to_simple() -> void:
	wear_rig(false)
	if not meshy or wings != null:
		return
	var info := ActorModels.info(ActorModels.path_for(sp, false))
	var sc := 1.0
	if sp != "swan":
		sc = h / maxf(0.2, float(info.get("height", 1.0)))
	var was_y := position.y
	set_model(info, sc, true)
	y0 = land.water_y - 0.012 * U if sp == "swan" else was_y - alt
	meshy = false
	swapped = true
	h = 0.0


## 몸을 놓음. 웹 판 place(): 걷는 새는 땅에, 떠 있는 새는 물낯에, 나는 새는 날기 시작한 높이에
func place() -> void:
	var wy := land.water_y
	var y: float
	var roll := 0.0
	var tilt := pitch
	if meshy and (state == "fly" or state == "land") and not is_nan(base_y):
		position = Vector3(p.x, base_y + alt, p.y)
		rotation = Vector3(pitch, yaw, 0.0)
		y0 = base_y
		return
	if meshy and sp == "swan":
		y = wy - 0.1 * h + sin(clock * 1.3) * 0.003 * U
		roll = sin(clock * 0.9) * 0.012
		position = Vector3(p.x, y, p.y)
		rotation = Vector3(0.0, yaw, roll)
		y0 = y
		return
	if meshy:
		y = land.sample(p.x, p.y) - 0.004 * U + absf(sin(ph)) * 0.005 * U * walking + alt
		position = Vector3(p.x, y, p.y)
		rotation = Vector3(0.0, yaw, 0.0)
		y0 = y - alt
		return
	if not is_nan(base_y) and (state == "fly" or state == "land"):
		y = base_y
	elif cling >= 0:
		_place_cling()
		return
	elif not is_nan(perch_y):
		y = perch_y
	elif move == "floater":
		# 물이 없는 곳에서는 땅 위에 섬(물 높이에 두면 땅 밑에 묻힘)
		y = maxf(wy - 0.012 * U + sin(clock * 1.3) * 0.003 * U, land.sample(p.x, p.y) - 0.003 * U)
	elif move == "swim":
		y = _fish_y(wy)
	elif move == "amphibian" and not rig.is_empty():
		# 물에서는 등만 물낯 위. 둑을 오르내릴 때는 몸을 땅에 맞춰 기울임. 물 위의 몫은 뜬 높이로 쳐서 둘이 이어짐(얕으면 바닥을 디딤)
		var lie := _lie(wy - float(ActorCfg.RIG_SINK.get(sp, size * 0.3)) + sin(clock * 1.5) * 0.003 * U, 0.5)
		y = lie.x - 0.003 * U
		tilt = lie.y
	elif move == "amphibian" and land.is_water(p.x, p.y, 0.03 * U):
		y = wy - size * 0.3 + sin(clock * 1.5) * 0.003 * U  # 물에서는 등만 물낯 위
	elif move == "lounger":
		var lie := _lie()
		y = lie.x - 0.003 * U
		tilt = lie.y
	else:
		y = maxf(land.sample(p.x, p.y), wy - 0.01 * U if move == "plant" else -9.0) - 0.003 * U
	position = Vector3(p.x, y + alt, p.y)
	rotation = Vector3(tilt, yaw, 0.0)
	y0 = y
	if move == "swim":
		_tint_fish()
	if show_fish != null:
		rotation.z = sin(clock * 0.8 + i * 2.0) * ActorCfg.INTRUDER_ROLL
		show_fish.place(self, clock - _shown_at)
		_shown_at = clock


## 줄기의 k 째 자리에 매달림
func hold(k: int) -> void:
	cling = k
	var t: Transform3D = clings[k]
	p = Vector2(t.origin.x, t.origin.z)
	perch_y = t.origin.y
	yaw = atan2(-t.basis.y.x, -t.basis.y.z)


## 줄기에 매달린 몸: 배는 줄기에, 머리는 위로. 옮기는 동안(hop)에는 처음과 끝의 다섯째 몫에서 활공하는 몸과 섞음
func _place_cling() -> void:
	var t: Transform3D = clings[cling]
	var w := 1.0
	if not hop.is_empty():
		var u := float(hop.t) / float(hop.dur)
		w = 1.0 - smoothstep(0.0, 0.2, u) if u < 0.5 else smoothstep(0.8, 1.0, u)
		if u >= 0.5:
			t = clings[int(hop.k)]
	var fly_q := Quaternion.from_euler(Vector3(pitch, yaw, 0.0))
	quaternion = fly_q.slerp(t.basis.get_rotation_quaternion(), w)
	position = Vector3(p.x, perch_y, p.y) + t.basis.y * (ActorCfg.CLING_LIFT * model_scale * w)
	y0 = perch_y


## 누운 몸(물범)이 놓일 높이와 앞뒤 기울기(높이, 라디안). 몸을 따라 다섯 자리에서 바위 윗면(없으면 땅)을 재어
## 그 기울기에 배를 맞추고, 볼록한 데가 배를 뚫지 않게 가장 높은 곳까지 올림(다리가 있는 수달은 lift_k 로 덜 올림).
## float_y 는 물에 뜬 몸의 높이. 땅이 그보다 낮으면 그 높이로 침
func _lie(float_y: float = -INF, lift_k: float = 1.0) -> Vector2:
	var fwd := Vector2(sin(yaw), cos(yaw))
	var at: Array[float] = [-0.5, -0.25, 0.0, 0.25, 0.5]
	var hs: Array[float] = []
	var mean := 0.0
	var slope := 0.0
	for s in at:
		var q := p + fwd * s
		var top := land.rock_top(q.x, q.y)
		hs.append(maxf(land.sample(q.x, q.y) if is_nan(top) else top, float_y))
		mean += hs[-1] / at.size()
		slope += s * hs[-1] / 0.625  # 0.625 = 자리들의 제곱의 합
	var lift := 0.0
	for k in at.size():
		lift = maxf(lift, hs[k] - (mean + slope * at[k]))
	return Vector2(mean + lift * lift_k, -atan(slope))


## 물빛에 묻힌 물고기: land.fish_look 의 tint 를 amount 만큼 섞은 빛깔을 모형 재질에 곱함(재질은 이웃마다 복제해 바꿈).
## 0.4초마다 한 번만 물어 가볍게 함. 물빛 함수가 없으면 아무것도 안 함
var _tint_t := 0.0
var _shown_at := 0.0
var _tint_mats: Array[StandardMaterial3D] = []


func _tint_fish() -> void:
	if not land.fish_look_fn.is_valid() or model == null:
		return
	if clock < _tint_t:
		return
	_tint_t = clock + 0.4
	var look := land.fish_look(p.x, p.y, position.y)
	if look.is_empty():
		return
	if show_fish != null:
		show_fish.dye(look.get("tint", Color.WHITE), float(look.get("amount", 0.0)) * ActorCfg.INTRUDER_VEIL)
		return
	if _tint_mats.is_empty():
		for m in model.find_children("*", "MeshInstance3D", true, false):
			var mi := m as MeshInstance3D
			for k in mi.mesh.get_surface_count():
				var src := mi.get_active_material(k) as StandardMaterial3D
				if src != null:
					var dup := src.duplicate() as StandardMaterial3D
					mi.set_surface_override_material(k, dup)
					_tint_mats.append(dup)
	var tint: Color = look.get("tint", Color.WHITE)
	var amount := float(look.get("amount", 0.0))
	for m in _tint_mats:
		m.albedo_color = Color.WHITE.lerp(tint, amount)


## 물고기가 서는 높이: 종마다의 깊이(물낯 0 ~ 바닥 1)에 가라앉되 보이는 깊이(FISH_MAX_SINK)까지만, 바닥에서 몸 반만큼 위까지.
## 아주 얕으면 등이 물 위로 조금 나옴(웹 판처럼). 헤엄칠 때 아래위로 조금 흔들림
func _fish_y(wy: float) -> float:
	var depth := land.depth(p.x, p.y)
	if show_fish != null:  # 불청객은 등이 물낯에 닿게. 얕으면 바닥에서 뜬 만큼 더 나옴
		return maxf(wy - size * ActorCfg.INTRUDER_BACK, land.sample(p.x, p.y) + 0.03) + sin(clock * 1.7 + i) * 0.004 * U
	var half := size * 0.5
	var want := wy - minf(depth * float(ActorCfg.FISH_LEVEL.get(sp, 0.5)), ActorCfg.FISH_MAX_SINK)
	var lo := land.sample(p.x, p.y) + maxf(half, 0.08)  # 바닥에서 0.08m 넘게(냇가 세션의 바람)
	var hi := wy - maxf(half * 0.6, 0.05)  # 물 위에서 0.05m 넘게
	var y := clampf(want, lo, maxf(lo, hi)) if lo <= hi else lo
	return y + sin(clock * 1.7 + i) * 0.004 * U


## 한 번 셈. 움직임 갈래의 상태 기계를 돌리고 몸을 놓고 몸짓을 부름. P 는 사람(걷는 화면의 observer())
func tick(dt: float, P: Dictionary) -> void:
	ticks += 1
	clock += dt
	t -= dt
	if gone:
		ActorMove.update_gone(self, dt, P)
		return
	if state == "fly":
		ActorMove.upd_fly(self, dt)
	elif state == "land":
		ActorMove.upd_land(self, dt)
	else:
		match move:
			"walker":
				GaitWalker.update(self, dt, P)
			"floater":
				GaitFloater.update(self, dt, P)
			"ground":
				GaitGround.update(self, dt, P)
			"swim":
				GaitSwim.update(self, dt, P)
			"hover":
				GaitHover.update(self, dt)
			"amphibian":
				GaitAmphibian.update(self, dt, P)
			"perch", "glider":
				GaitPerch.update(self, dt, P)
			"burrower":
				GaitBurrower.update(self, dt, P)
			"lounger":
				GaitLounger.update(self, dt, P)
			"shore":
				GaitShore.update(self, dt, P)
			_:
				GaitStill.update(self, dt)
	if gone:
		return
	place()
	if wings != null:
		wings.update(mode == wings.clip, dt)
	if anim != null:
		anim.play("idle" if move == "plant" else mode, mode_speed)


## 안 보이거나 먼 이웃은 몸짓을 멈춤
func set_far(far: bool) -> void:
	if anim != null:
		anim.set_active(not far)
