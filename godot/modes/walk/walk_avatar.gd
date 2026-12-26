class_name WalkAvatar
extends Node3D
## 3인칭의 사람 모형(GD-0 walk-ctl). 앞은 -Z, 발밑이 원점, 키 약 1.5m.
## - 기본은 godot/assets/person/ 의 glb(MODEL_DIR, 하나. 민영의 지킴이). USE_KEEPER 를 끄거나 glb 가 없으면 코드로 지은 임시 모형(둥글고 통통한 모양)
## - 조각(PARTS: 모자, 옷, 가방)마다 재질 칸 하나(SLOTS: person_hat, person_coat, person_bag). set_look 으로 조각마다 빛깔을 입힘.
##   값의 꼴은 {"hat": "#DBCCA8", "coat": "#6B8566", "bag": "#8C5C3D"}(Store.LOOK_FIRST, core/store.gd). 모형을 만드는 법과 이름은 modes/walk/README.md "사람 모형"
## - 모자는 꼴이 다른 것(hat_2, hat_3 ...)이 더 올 수 있음. 모두 person_hat 칸을 쓰고, 처음에는 hat 만 보임(show_hat)
## - 서 있기(숨 쉬듯 조금 오르내림), 걷기(통통 튀고 좌우로 흔들림, 발과 팔이 엇갈림), 뛰기(더 크게, 앞으로 기욺), 앉기(낮아지고 발이 앞으로)를 몸으로 가름.
##   모형에 동작(이웃 모형과 같은 이름 idle, move, rest. 있으면 run, work 도)이 있으면 그것을 틂(ANIMS)
## - 가는 쪽으로 몸을 부드럽게 돌림. 쌍안경, 사진기를 들면 보는 쪽으로 돌고 팔을 얼굴로 올림

## 블렌더 모형을 두는 곳. 이 아래 glb 하나를 씀(여럿이면 이름 순 첫째). 없거나 꺼 두었으면 임시 모형
const MODEL_DIR := "res://assets/person/"
## 지킴이 모형(keeper.glb)을 쓸지. 12월 23일에는 "고친 뒤에 써"로 꺼 두었고, 12월 25일에 민영의 원본을 고쳐(tools/person/fix_keeper.py) 1.1.0 에 켬.
## 임시 모형으로 되돌리려면 이 값을 false 로. 꺼 둔 동안은 glb 를 읽지 않고, 한 번만 켜 보려면 실행 인자 -- --keeper
const USE_KEEPER := true
## 빛깔을 고르는 조각
const PARTS := ["hat", "coat", "bag"]
## 조각 -> 모형의 재질 칸 이름
const SLOTS := {"hat": "person_hat", "coat": "person_coat", "bag": "person_bag"}
## 몸의 상태 -> 모형의 동작 이름(이웃 모형과 같은 이름. actors/actor_anim.gd). 모형에 없으면 INSTEAD 의 것
const ANIMS := {"idle": "idle", "walk": "move", "run": "run", "sit": "rest", "work": "work"}
const INSTEAD := {"run": "move", "work": "rest"}
const SLOW_ANIMS := ["rest", "work"]
## 걷기와 뛰기의 한 바퀴에 몸이 나아가는 거리(m). 걷는 빠르기(2.16, 4.59 m/s)와 발소리의 박자(walk.gd 의 bob: 1초에 7, 11라디안, 반 바퀴에 한 걸음)에서 나온 값이고,
## 모형의 동작(tools/person/fix_keeper.py 의 GAITS)도 이 거리에 맞춰 발을 디딤. 바꾸면 함께 바꿈
const STRIDE := {"walk": 1.939, "run": 2.622}
## 팔을 얼굴로 올린 자세가 든 동작과 그 뼈. 쌍안경, 사진기를 든 만큼 섞음
const BINOC := "binoc"
const ARM_BONES := ["upper_arm.L", "forearm.L", "upper_arm.R", "forearm.R"]
## 땅에 닿을 점을 고를 때 뼈 둘레를 나눈 수와, 보지 않는 뼈(팔, 머리, 몸통은 땅에 닿을 일이 없음)
const LOW_DIRS := 20
const HIGH_BONES := ["torso", "head", "upper_arm.L", "forearm.L", "upper_arm.R", "forearm.R"]
const SKIN := Color(0.93, 0.80, 0.68)
const BOOT := Color(0.25, 0.21, 0.19)
const TURN := 8.0  # 가는 쪽으로 몸을 돌리는 빠르기(1/초)

## 지금 켜졌는가(스위치 또는 실행 인자). 시험과 그림 차림은 이 값을 바꿔 봄. 시험은 끝에 되돌림
static var keeper := USE_KEEPER or "--keeper" in OS.get_cmdline_user_args()
## 마지막으로 읽은 glb 의 길(시험용. 꺼 둔 동안 읽지 않는지 봄)
static var loaded := ""

var face := 0.0  # 몸이 보는 쪽(yaw 와 같은 꼴. -Z 가 0)
var from_model := false  # 블렌더 모형을 쓰는가
## 지금 입힌 값(Store.LOOK_FIRST 의 꼴: 조각 -> "#RRGGBB")
var look := {}
## 조각 -> 그 조각의 재질들(빛깔을 바꾸는 곳)
var mats := {}
## 모자의 꼴 -> 그 마디들. "hat" 이 처음 것, 더 온 꼴은 "hat_2", "hat_3" ...
var hats := {}
## 지금 보이는 모자의 꼴
var hat := "hat"
## 지금 몸의 상태: idle, walk, run, sit, work (시험과 동작 고르기)
var pose := "idle"
## 허리를 숙여 일하는 자세(오프닝의 물꼬). 모형에 work 동작이 있을 때만 씀(can_work)
var work := false
var _mv := 0.0
var _run := 0.0
var _t := 0.0
var _started := false
var _root: Node3D
var _foot: Array[Node3D] = []
var _arm: Array[Node3D] = []
var _anim: AnimationPlayer
var _sk: Skeleton3D
## 땅에 닿을 수 있는 꼭짓점: 뼈 번호 -> 그 뼈의 자리에서 본 점들(_low_points). 장면마다 가장 낮은 곳을 땅에 맞춤
var _low := {}
var _low_ready := false
## 뼈 번호 -> 팔을 올린 자세의 회전
var _raised := {}
var _last_at := Vector2(INF, INF)
var _speed := 0.0


## scene 을 주면 그 모형을(시험), 아니면 keeper 가 켜졌고 MODEL_DIR 에 glb 가 있으면 그것을, 그 밖에는 임시 모형을 지음
func _init(scene: PackedScene = null) -> void:
	_root = Node3D.new()
	_root.name = "Body"
	add_child(_root)
	if scene == null and keeper:
		scene = load_model(find_model(MODEL_DIR))
	if scene != null:
		_build_model(scene)
	if not from_model:
		_build_code()
	show_hat("hat")
	set_look({})


## dir 아래의 glb 하나(이름 순 첫째). 없으면 ""
static func find_model(dir: String) -> String:
	if not DirAccess.dir_exists_absolute(dir):
		return ""
	var names: PackedStringArray = ResourceLoader.list_directory(dir) if dir.begins_with("res://") else DirAccess.get_files_at(dir)
	var glbs: Array[String] = []
	for f in names:
		if f.get_extension().to_lower() == "glb":
			glbs.append(f)
	if glbs.is_empty():
		return ""
	glbs.sort()
	return dir.path_join(glbs[0])


## glb 를 장면으로. 들여온(import) 것은 그대로 읽고, 들여오지 않은 파일(시험의 대역)은 그 자리에서 읽음. 못 읽으면 null
static func load_model(path: String) -> PackedScene:
	if path == "":
		return null
	loaded = path
	if ResourceLoader.exists(path):
		return load(path) as PackedScene
	if not FileAccess.file_exists(path):
		return null
	var doc := GLTFDocument.new()
	var st := GLTFState.new()
	if doc.append_from_file(path, st) != OK:
		push_warning("사람 모형(%s)을 못 읽음" % path)
		return null
	var n := doc.generate_scene(st)
	if n == null:
		return null
	for c in n.find_children("*", "", true, false):
		c.owner = n
	var ps := PackedScene.new()
	ps.pack(n)
	n.free()
	return ps


# ---------------------------------------------------------------- 빛깔

## 조각마다 빛깔을 입힘. 값의 꼴은 Store.LOOK_FIRST({"hat": "#DBCCA8", ...}). 빈 값, 못 읽는 값, 빠진 열쇠는 첫 값
func set_look(want: Dictionary) -> void:
	look = Store.fill_look(want)
	for p: String in PARTS:
		for m: BaseMaterial3D in mats.get(p, []):
			m.albedo_color = color(p)


## 지금 입힌 조각의 빛깔
func color(part: String) -> Color:
	return Color.html(look.get(part, Store.LOOK_FIRST.get(part, "#FFFFFF")))


## 모자의 꼴을 바꿈("hat", "hat_2" ...). 모형에 없는 꼴이면 그대로. 처음에는 "hat"
func show_hat(id: String) -> void:
	if not hats.has(id):
		return
	hat = id
	for k: String in hats:
		for n: Node3D in hats[k]:
			n.visible = k == id


## 모형에 있는 모자의 꼴들(이름 순)
func hat_shapes() -> Array:
	var ks := hats.keys()
	ks.sort()
	return ks


# ---------------------------------------------------------------- 한 장면

func reset() -> void:
	_started = false
	_last_at = Vector2(INF, INF)


## 지금 바라보는 이웃의 노드(없으면 null). 시험의 가짜 걷는 이처럼 look_node 가 없는 것도 받음
func _look_at(walk) -> Node3D:
	var n = walk.get("look_node")
	return n as Node3D if n != null and is_instance_valid(n) else null


## 한 장면. at 은 발밑(땅 높이), fp 는 쌍안경이나 사진기를 든 정도(0~1)
func step(walk, at: Vector3, dt: float, fp: float = 0.0) -> void:
	var d: Vector2 = walk.move_dir
	if not _started:
		face = float(walk.yaw)
		_mv = 1.0 if walk.moving else 0.0
		_started = true
	_t += dt
	if fp > 0.3:
		face += angle_difference(face, float(walk.yaw)) * minf(1.0, dt * TURN * 1.5)  # 쌍안경으로 보는 쪽
	elif walk.moving and d != Vector2.ZERO:
		face += angle_difference(face, atan2(-d.x, -d.y)) * minf(1.0, dt * TURN)
	elif _look_at(walk) != null:
		# 서서 이웃을 바라보는 동안은 그 이웃 쪽으로 몸을 돌림(등을 진 채 바라봐지는 것처럼 보이던 것)
		var to: Vector3 = _look_at(walk).global_position - at
		if Vector2(to.x, to.z).length() > 0.3:
			face += angle_difference(face, atan2(-to.x, -to.z)) * minf(1.0, dt * TURN * 0.5)
	face = wrapf(face, -PI, PI)
	_mv += ((1.0 if walk.moving else 0.0) - _mv) * minf(1.0, dt * 8.0)
	_run += ((1.0 if walk.moving and walk.fast else 0.0) - _run) * minf(1.0, dt * 6.0)
	var sit_k: float = walk.sit_k
	pose = "work" if work and can_work() else "sit" if sit_k > 0.5 else ("run" if walk.moving and walk.fast else ("walk" if walk.moving else "idle"))
	position = at
	rotation = Vector3(0.0, face, 0.0)
	var ph: float = walk.bob
	var amp := 1.0 + 0.5 * _run
	var breath := sin(_t * 2.2) * (1.0 - _mv) * (1.0 - sit_k)
	# 몸통: 걸으면 튀고 흔들림, 뛰면 앞으로 기욺, 앉으면 내려가고 조금 뒤로 기댐
	_root.position = Vector3(0.0, absf(sin(ph)) * 0.07 * _mv * amp + breath * 0.008 - 0.36 * sit_k, 0.0)
	_root.rotation = Vector3(-0.07 * _mv - 0.16 * _run + 0.1 * sit_k, 0.0, sin(ph) * 0.09 * _mv)
	_root.scale = Vector3(1.0, 1.0 + breath * 0.012, 1.0)
	if _anim != null:
		_play(walk, at, dt)
		_raise_arms(fp)
		# 기울기, 오르내림, 숨은 모두 동작의 것. 몸은 가장 낮은 곳이 땅에 닿게만 옮김(뛰는 동작은 두 발이 뜨는 때가 있어 파묻힌 만큼만)
		_root.rotation = Vector3.ZERO
		_root.scale = Vector3.ONE
		var y := _lowest()
		_root.position = Vector3(0.0, -lerpf(y, minf(y, 0.0), _run if _anim.has_animation("run") else 0.0), 0.0)
		return
	for i in 2:
		var s := 1.0 if i == 0 else -1.0
		# 발: 걸으면 엇갈림, 앉으면 앞으로 뻗음(몸통이 내려간 만큼 올려 땅에 둠)
		_foot[i].position = Vector3(0.13 * s, maxf(0.0, cos(ph) * s) * 0.06 * _mv * amp + 0.3 * sit_k, sin(ph) * 0.16 * s * _mv * amp - 0.3 * sit_k)
		# 팔: 걸으면 엇갈려 흔들림, 쌍안경을 들면 얼굴로
		var swing := -sin(ph) * (0.6 + 0.4 * _run) * s * _mv * amp
		_arm[i].rotation = Vector3(lerpf(swing - 0.5 * sit_k, -1.9, fp), 0.0, lerpf(0.25 * s, 0.05 * s, fp))


## 지금 트는 동작 이름(모형에 동작이 없으면 "")
func anim_name() -> String:
	return String(_anim.current_animation) if _anim != null else ""


## 모형에 허리를 숙여 일하는 동작이 있는가
func can_work() -> bool:
	return _anim != null and _anim.has_animation("work")


## 몸의 상태에 맞는 동작을 dt 초만큼 틂. 걷기와 뛰기는 몸이 나아간 거리만큼 틀어 발이 미끄러지지 않게 하고, 다 걷는 빠르기면 발소리(walk.bob)와 때를 맞춤
func _play(walk, at: Vector3, dt: float) -> void:
	var nm: String = ANIMS.get(pose, "idle")
	if not _anim.has_animation(nm):
		nm = INSTEAD.get(nm, "idle")
	if not _anim.has_animation(nm):
		nm = "idle"
	if not _anim.has_animation(nm):
		return
	var going := pose == "walk" or pose == "run"
	var beat := fposmod(float(walk.bob) / TAU, 1.0)
	if _anim.current_animation != nm:
		# 앉기와 숙이기로 드나들 때는 천천히(몸의 높이가 크게 바뀜)
		var slow: bool = nm in SLOW_ANIMS or String(_anim.current_animation) in SLOW_ANIMS
		_anim.play(nm, 0.2 if going or not slow else 0.4)
		if going:
			_anim.seek(beat * _anim.current_animation_length)
	var k := 1.0
	if going:
		var full: float = 2.16 if pose == "walk" else 4.59
		var go: float = STRIDE[pose]
		# 나아간 빠르기. 처음 한 장면이거나 자리가 튀었으면 이 땅에서의 빠르기로
		var now := Vector2(at.x, at.z)
		var v := now.distance_to(_last_at) / dt if dt > 0.0 and _last_at.x != INF else 0.0
		if v < 0.1 or v > full * 1.5:
			v = full * (float(walk.body.pace(walk.pos.x, walk.pos.y)) if walk.body != null else 1.0)
			_speed = v
		_speed += (v - _speed) * minf(1.0, dt * 10.0)
		var turns := _speed / go  # 1초에 몇 바퀴
		if _speed > full * 0.9 and dt > 0.0:
			var off := wrapf(beat - _anim.current_animation_position / _anim.current_animation_length, -0.5, 0.5)
			turns *= 1.0 + clampf(off * 2.0, -0.15, 0.15)
		k = turns * _anim.current_animation_length
	_last_at = Vector2(at.x, at.z)
	_anim.speed_scale = k
	_anim.advance(dt)


## 쌍안경, 사진기를 든 만큼(fp 0~1) 팔을 얼굴로. 모형이 보이는 것은 앞쪽 짧은 동안뿐이라(walk_third.gd 의 HIDE_K) 그 안에 다 올림
func _raise_arms(fp: float) -> void:
	var k := smoothstep(0.0, 0.4, fp)
	if k <= 0.0:
		return
	for b: int in _raised:
		_sk.set_bone_pose_rotation(b, _sk.get_bone_pose_rotation(b).slerp(_raised[b], k))


## 팔을 올린 자세를 모형의 동작에서 읽어 둠. 없으면 빈 채로(팔을 올리지 않음)
func _read_raised() -> void:
	if _sk == null or not _anim.has_animation(BINOC):
		return
	var an := _anim.get_animation(BINOC)
	for nm: String in ARM_BONES:
		var b := _sk.find_bone(nm)
		if b < 0:
			continue
		for t in an.get_track_count():
			if an.track_get_type(t) == Animation.TYPE_ROTATION_3D and an.track_get_path(t).get_concatenated_subnames() == nm:
				_raised[b] = an.rotation_track_interpolate(t, 0.0)


## 지금 자세에서 가장 낮은 곳의 높이(m, 몸의 원점에서)
func _lowest() -> float:
	if not _low_ready:
		_low_ready = true
		_low = _low_points()
	if _low.is_empty():
		return 0.0
	var to_root := Transform3D.IDENTITY
	var n: Node3D = _sk
	while n != _root:
		to_root = n.transform * to_root
		n = n.get_parent() as Node3D
	var y := INF
	for b: int in _low:
		var x := to_root * _sk.get_bone_global_pose(b)
		var up := Vector3(x.basis.x.y, x.basis.y.y, x.basis.z.y)
		for p: Vector3 in _low[b]:
			y = minf(y, up.dot(p) + x.origin.y)
	return y


## 땅에 닿을 수 있는 점만 추림: 뼈마다 옆축(x) 둘레로 LOW_DIRS 쪽, 그 저마다 왼쪽, 가운데, 오른쪽으로 가장 멀리 나온 꼭짓점
func _low_points() -> Dictionary:
	if _sk == null:
		return {}
	var out := {}
	var all := _bone_points(_sk)
	for b: int in all:
		if _sk.get_bone_name(b) in HIGH_BONES:
			continue
		var keep := {}
		for i in LOW_DIRS:
			var a := TAU * i / LOW_DIRS
			for x: float in [-0.3, 0.0, 0.3]:
				var d := Vector3(x, cos(a), sin(a))
				var best := -INF
				var at := Vector3.ZERO
				for p: Vector3 in all[b]:
					var k := d.dot(p)
					if k > best:
						best = k
						at = p
				keep[at] = true
		out[b] = PackedVector3Array(keep.keys())
	return out


## 뼈 번호 -> 그 뼈를 가장 크게 따르는 꼭짓점들(뼈의 자리에서 본 것)
static func _bone_points(sk: Skeleton3D) -> Dictionary:
	var seen := {}
	for mi: MeshInstance3D in sk.find_children("*", "MeshInstance3D", true, false):
		if mi.skin == null or not (mi.mesh is ArrayMesh):
			continue
		for s in mi.mesh.get_surface_count():
			var arr := mi.mesh.surface_get_arrays(s)
			if arr[Mesh.ARRAY_BONES] == null or arr[Mesh.ARRAY_WEIGHTS] == null:
				continue
			var vs: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
			var bs: PackedInt32Array = arr[Mesh.ARRAY_BONES]
			var ws: PackedFloat32Array = arr[Mesh.ARRAY_WEIGHTS]
			var per := bs.size() / vs.size()
			for v in vs.size():
				var best := v * per
				for k in range(1, per):
					if ws[v * per + k] > ws[best]:
						best = v * per + k
				var bind := bs[best]
				var bone := mi.skin.get_bind_bone(bind)
				if bone < 0:
					bone = sk.find_bone(mi.skin.get_bind_name(bind))
				if bone < 0:
					continue
				if not seen.has(bone):
					seen[bone] = {}
				seen[bone][mi.skin.get_bind_pose(bind) * vs[v]] = true
	var out := {}
	for b: int in seen:
		out[b] = PackedVector3Array(seen[b].keys())
	return out


# ---------------------------------------------------------------- 짓기

## 블렌더 모형: 재질 칸 이름(또는 표면 이름)이 SLOTS 인 표면을 찾아 조각마다 재질을 따로 둠. 모자 꼴(hat, hat_2 ...)은 마디 이름으로 가름
func _build_model(scene: PackedScene) -> void:
	var inst := scene.instantiate()
	if not (inst is Node3D):
		inst.free()
		return
	var n := inst as Node3D
	n.rotation.y = PI  # 이웃 모형과 같이 앞이 +Z 로 옴. 이 모형의 앞은 -Z
	_root.add_child(n)
	for mi in n.find_children("*", "MeshInstance3D", true, false):
		var m := mi as MeshInstance3D
		if m.mesh == null:
			continue
		var hid := hat_id(m.name)
		if hid != "":
			if not hats.has(hid):
				hats[hid] = []
			hats[hid].append(m)
		for s in m.mesh.get_surface_count():
			var mat := m.get_active_material(s)
			var part := part_name(mat.resource_name if mat != null else "")
			if part == "":
				part = part_name(m.mesh.surface_get_name(s))
			if part == "":
				continue
			var own: BaseMaterial3D = (mat.duplicate() as BaseMaterial3D) if mat is BaseMaterial3D else StandardMaterial3D.new()
			m.set_surface_override_material(s, own)
			if not mats.has(part):
				mats[part] = []
			mats[part].append(own)
	for p: String in PARTS:
		if not mats.has(p):
			push_warning("사람 모형에 재질 칸 %s 가 없음" % SLOTS[p])
	var ap := n.find_children("*", "AnimationPlayer", true, false)
	if not ap.is_empty():
		_anim = ap[0] as AnimationPlayer
		_anim.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL  # step 이 틂(그 뒤에 팔과 땅을 맞춤)
		for a in ["idle", "move", "run", "rest", "work"]:
			if _anim.has_animation(a):
				_anim.get_animation(a).loop_mode = Animation.LOOP_LINEAR
		var sks := n.find_children("*", "Skeleton3D", true, false)
		if not sks.is_empty():
			_sk = sks[0] as Skeleton3D
		_read_raised()
	from_model = not mats.is_empty()
	if not from_model:
		_anim = null
		_sk = null
		hats.clear()
		n.queue_free()


## 재질 칸 이름에서 조각 이름(person_hat -> hat). 대소문자, 블렌더가 붙이는 ".001", 고도가 glb 를 읽으며 바꾼 "_001"과
## 같은 이름이 겹쳐 붙인 숫자("person_hat2")는 봐 줌. 모르는 이름이면 ""
static func part_name(raw: String) -> String:
	var nm := raw.to_lower().strip_edges()
	for p: String in PARTS:
		var slot: String = SLOTS[p]
		if nm == slot:
			return p
		if nm.begins_with(slot):
			var tail := nm.substr(slot.length())
			if tail.begins_with(".") or tail.begins_with("_"):
				tail = tail.substr(1)
			if tail != "" and tail.is_valid_int() and not tail.begins_with("-") and not tail.begins_with("+"):
				return p
	return ""


## 마디 이름에서 모자의 꼴: "hat" -> "hat", "hat_2" -> "hat_2". 고도가 바꾼 "hat_001", "hat_2_001" 도 봐 줌. 모자가 아니면 ""
static func hat_id(raw: String) -> String:
	var nm := raw.to_lower().strip_edges()
	var dot := nm.find(".")
	if dot >= 0:
		nm = nm.substr(0, dot)
	if nm == "hat":
		return "hat"
	if not nm.begins_with("hat_"):
		return ""
	var num := nm.substr(4).get_slice("_", 0)
	if not num.is_valid_int():
		return ""
	return "hat" if int(num) < 2 else "hat_" + str(int(num))


## 임시 모형: 몸통(달걀꼴), 머리, 모자, 등의 가방, 발 둘, 팔 둘. 재질 칸 이름은 블렌더 모형과 같음
func _build_code() -> void:
	for p: String in PARTS:
		var mat := _mat(Color.html(Store.LOOK_FIRST[p]))
		mat.resource_name = SLOTS[p]
		mats[p] = [mat]
	var coat: StandardMaterial3D = mats.coat[0]
	var hat_mat: StandardMaterial3D = mats.hat[0]
	var bag: StandardMaterial3D = mats.bag[0]
	var skin := _mat(SKIN)
	var boots := _mat(BOOT)
	_part("Coat", _sphere(0.34, 0.92), Vector3(0, 0.62, 0), coat, Vector3(1.0, 1.0, 0.9))
	_part("Skin", _sphere(0.215, 0.43), Vector3(0, 1.22, -0.02), skin)
	var h := Node3D.new()
	h.name = "hat"
	_root.add_child(h)
	hats["hat"] = [h]
	_part("Hat", _cyl(0.25, 0.27, 0.12), Vector3(0, 1.38, 0.0), hat_mat, Vector3.ONE, h)
	_part("HatTop", _cyl(0.17, 0.22, 0.16), Vector3(0, 1.48, 0.01), hat_mat, Vector3.ONE, h)
	_part("HatBrim", _box(Vector3(0.34, 0.05, 0.16)), Vector3(0, 1.36, -0.27), hat_mat, Vector3.ONE, h)  # 모자 챙(앞)
	_part("Bag", _box(Vector3(0.4, 0.44, 0.2)), Vector3(0, 0.74, 0.31), bag)  # 등 가방(뒤)
	_part("BagFlap", _box(Vector3(0.42, 0.12, 0.22)), Vector3(0, 0.93, 0.31), bag)
	_part("EyeL", _sphere(0.035, 0.07), Vector3(-0.08, 1.24, -0.2), boots)
	_part("EyeR", _sphere(0.035, 0.07), Vector3(0.08, 1.24, -0.2), boots)
	for sx in [-1.0, 1.0]:
		var f := Node3D.new()
		f.name = "Foot" + ("L" if sx < 0 else "R")
		f.position = Vector3(0.13 * sx, 0.0, 0.0)
		_root.add_child(f)
		_part("Boot", _sphere(0.1, 0.12), Vector3(0, 0.06, -0.03), boots, Vector3(1.0, 1.0, 1.4), f)
		_foot.append(f)
		var a := Node3D.new()
		a.name = "Arm" + ("L" if sx < 0 else "R")
		a.position = Vector3(0.33 * sx, 0.88, 0.0)
		a.rotation.z = 0.25 * sx
		_root.add_child(a)
		_part("Sleeve", _capsule(0.08, 0.42), Vector3(0, -0.17, 0), coat, Vector3.ONE, a)
		_part("Hand", _sphere(0.06, 0.12), Vector3(0, -0.39, 0), skin, Vector3.ONE, a)
		_arm.append(a)


static func _mat(col: Color) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = col
	mat.roughness = 0.85
	return mat


func _part(nm: String, m: Mesh, at: Vector3, mat: Material, sc: Vector3 = Vector3.ONE, parent: Node3D = null) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = nm
	mi.mesh = m
	mi.material_override = mat
	mi.position = at
	mi.scale = sc
	(parent if parent != null else _root).add_child(mi)
	return mi


static func _sphere(r: float, h: float) -> SphereMesh:
	var m := SphereMesh.new()
	m.radius = r
	m.height = h
	m.radial_segments = 20
	m.rings = 10
	return m


static func _cyl(top: float, bottom: float, h: float) -> CylinderMesh:
	var m := CylinderMesh.new()
	m.top_radius = top
	m.bottom_radius = bottom
	m.height = h
	m.radial_segments = 20
	return m


static func _box(s: Vector3) -> BoxMesh:
	var m := BoxMesh.new()
	m.size = s
	return m


static func _capsule(r: float, h: float) -> CapsuleMesh:
	var m := CapsuleMesh.new()
	m.radius = r
	m.height = h
	m.radial_segments = 12
	m.rings = 4
	return m
