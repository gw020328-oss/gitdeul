class_name WalkAvatar
extends Node3D
## 3인칭의 사람 모형(GD-0 walk-ctl). 앞은 -Z, 발밑이 원점, 키 약 1.5m.
## - 블렌더로 만든 모형(MODEL_PATH)이 있으면 그것을 쓰고, 없으면 코드로 지은 임시 모형(둥글고 통통한 모양)을 씀
## - 조각(PARTS: 모자, 옷, 가방)마다 재질 하나. set_look 으로 조각마다 빛깔을 입힘. 모형을 만드는 법과 이름은 modes/walk/README.md "사람 모형"
## - 서 있기(숨 쉬듯 조금 오르내림), 걷기(통통 튀고 좌우로 흔들림, 발과 팔이 엇갈림), 뛰기(더 크게, 앞으로 기욺), 앉기(낮아지고 발이 앞으로)를 몸으로 가름.
##   모형에 같은 이름의 동작(ANIMS)이 있으면 그것을 틂
## - 가는 쪽으로 몸을 부드럽게 돌림. 쌍안경, 사진기를 들면 보는 쪽으로 돌고 팔을 얼굴로 올림

## 블렌더 모형의 자리. 없으면 임시 모형
const MODEL_PATH := "res://assets/person/person.glb"
## 빛깔을 고르는 조각(재질 칸 이름과 같음)
const PARTS := ["hat", "coat", "bag"]
## 빛깔을 고르지 않는 조각(재질 칸 이름)
const FIXED := ["skin", "boots"]
## 모형에 있으면 트는 동작 이름
const ANIMS := ["idle", "walk", "run", "sit"]
## 임시 모형의 처음 빛깔(값을 고르지 않았을 때)
const DEFAULT_LOOK := {
	"hat": Color(0.86, 0.80, 0.66),  # 밀짚빛 모자
	"coat": Color(0.42, 0.52, 0.40),  # 풀빛 외투
	"bag": Color(0.55, 0.36, 0.24),  # 갈색 가방
}
const SKIN := Color(0.93, 0.80, 0.68)
const BOOT := Color(0.25, 0.21, 0.19)
const TURN := 8.0  # 가는 쪽으로 몸을 돌리는 빠르기(1/초)

var face := 0.0  # 몸이 보는 쪽(yaw 와 같은 꼴. -Z 가 0)
var from_model := false  # 블렌더 모형을 쓰는가
## 지금 입힌 빛깔(조각 -> Color)
var look := {}
## 조각 -> 그 조각의 재질들(빛깔을 바꾸는 곳)
var mats := {}
## 지금 몸의 상태: idle, walk, run, sit (시험과 동작 고르기)
var pose := "idle"
var _base := {}  # 조각 -> 값을 고르지 않았을 때의 빛깔
var _mv := 0.0
var _run := 0.0
var _t := 0.0
var _started := false
var _root: Node3D
var _hips: Node3D
var _foot: Array[Node3D] = []
var _arm: Array[Node3D] = []
var _anim: AnimationPlayer


## scene 을 주면 그 모형을(시험), 아니면 MODEL_PATH 가 있으면 그것을, 없으면 임시 모형을 지음
func _init(scene: PackedScene = null) -> void:
	_root = Node3D.new()
	_root.name = "Body"
	add_child(_root)
	if scene == null:
		scene = model_scene()
	if scene != null:
		_build_model(scene)
	if not from_model:
		_build_code()
	set_look({})


static func model_scene() -> PackedScene:
	if ResourceLoader.exists(MODEL_PATH):
		return load(MODEL_PATH) as PackedScene
	return null


# ---------------------------------------------------------------- 빛깔

## 조각마다 빛깔을 입힘. {"hat": Color, "coat": Color, "bag": Color}. 빠진 조각은 처음 빛깔. Color 대신 "rrggbb" 글도 받음
func set_look(want: Dictionary) -> void:
	look = {}
	for p: String in PARTS:
		var c = to_color(want.get(p))
		look[p] = c if c is Color else _base.get(p, DEFAULT_LOOK[p])
		for m: BaseMaterial3D in mats.get(p, []):
			m.albedo_color = look[p]


## Color, "rrggbb", "#rrggbb" 를 Color 로. 못 읽으면 null
static func to_color(v: Variant) -> Variant:
	if v is Color:
		return v
	if v is String and Color.html_is_valid(v):
		return Color.html(v)
	return null


## 저장(Game.state.avatar)에 쓰는 꼴: 조각 -> "rrggbb". 모르는 조각과 못 읽는 값은 뺌
static func look_to_save(want: Dictionary) -> Dictionary:
	var out := {}
	for p: String in PARTS:
		var c = to_color(want.get(p))
		if c is Color:
			out[p] = (c as Color).to_html(false)
	return out


## 저장의 값(없으면 {})에서 조각 -> Color. 빠진 조각은 넣지 않음
static func look_from_save(v: Variant) -> Dictionary:
	var out := {}
	if v is Dictionary:
		for p: String in PARTS:
			var c = to_color(v.get(p))
			if c is Color:
				out[p] = c
	return out


# ---------------------------------------------------------------- 한 장면

func reset() -> void:
	_started = false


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
	face = wrapf(face, -PI, PI)
	_mv += ((1.0 if walk.moving else 0.0) - _mv) * minf(1.0, dt * 8.0)
	_run += ((1.0 if walk.moving and walk.fast else 0.0) - _run) * minf(1.0, dt * 6.0)
	var sit_k: float = walk.sit_k
	pose = "sit" if sit_k > 0.5 else ("run" if walk.moving and walk.fast else ("walk" if walk.moving else "idle"))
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
		_play(pose, walk)
		return
	for i in 2:
		var s := 1.0 if i == 0 else -1.0
		# 발: 걸으면 엇갈림, 앉으면 앞으로 뻗음(몸통이 내려간 만큼 올려 땅에 둠)
		_foot[i].position = Vector3(0.13 * s, maxf(0.0, cos(ph) * s) * 0.06 * _mv * amp + 0.3 * sit_k, sin(ph) * 0.16 * s * _mv * amp - 0.3 * sit_k)
		# 팔: 걸으면 엇갈려 흔들림, 쌍안경을 들면 얼굴로
		var swing := -sin(ph) * (0.6 + 0.4 * _run) * s * _mv * amp
		_arm[i].rotation = Vector3(lerpf(swing - 0.5 * sit_k, -1.9, fp), 0.0, lerpf(0.25 * s, 0.05 * s, fp))


## 동작이 없으면 가까운 것으로: run 은 walk, 나머지는 idle
const ANIM_FALLBACK := {"run": ["run", "walk", "idle"], "walk": ["walk", "idle"], "sit": ["sit", "idle"], "idle": ["idle"]}


func _play(want: String, walk) -> void:
	var nm := ""
	for c: String in ANIM_FALLBACK.get(want, ["idle"]):
		if _anim.has_animation(c):
			nm = c
			break
	if nm == "":
		return
	if _anim.current_animation != nm:
		_anim.play(nm, 0.2)
	_anim.speed_scale = (float(walk.body.pace(walk.pos.x, walk.pos.y)) if walk.body != null else 1.0) if nm in ["walk", "run"] else 1.0
	# 동작이 몸을 움직이므로 코드의 흔들림은 걷기의 기울기만 남김
	_root.position = Vector3.ZERO


# ---------------------------------------------------------------- 짓기

## 블렌더 모형: 재질 칸 이름(또는 표면 이름)이 PARTS, FIXED 인 표면을 찾아 조각마다 재질을 따로 둠
func _build_model(scene: PackedScene) -> void:
	var inst := scene.instantiate()
	if not (inst is Node3D):
		inst.free()
		return
	var n := inst as Node3D
	n.rotation.y = PI  # 블렌더의 앞(-Y)은 고도에서 +Z 로 옴. 이 모형의 앞은 -Z
	_root.add_child(n)
	for mi in n.find_children("*", "MeshInstance3D", true, false):
		var m := mi as MeshInstance3D
		if m.mesh == null:
			continue
		for s in m.mesh.get_surface_count():
			var mat := m.get_active_material(s)
			var part := part_name(mat.resource_name if mat != null else "")
			if part == "":
				part = part_name(m.mesh.surface_get_name(s))
			if part == "" or not (part in PARTS):
				continue
			var own: BaseMaterial3D = (mat.duplicate() as BaseMaterial3D) if mat is BaseMaterial3D else StandardMaterial3D.new()
			m.set_surface_override_material(s, own)
			if not mats.has(part):
				mats[part] = []
				_base[part] = own.albedo_color
			mats[part].append(own)
	for p: String in PARTS:
		if not mats.has(p):
			push_warning("사람 모형(%s)에 재질 칸 %s 가 없음" % [MODEL_PATH, p])
	var ap := n.find_children("*", "AnimationPlayer", true, false)
	if not ap.is_empty():
		_anim = ap[0] as AnimationPlayer
		for a in ["idle", "walk", "run"]:
			if _anim.has_animation(a):
				_anim.get_animation(a).loop_mode = Animation.LOOP_LINEAR
	from_model = not mats.is_empty()
	if not from_model:
		n.queue_free()


## 재질 칸 이름에서 조각 이름. 블렌더가 붙이는 ".001" 과 대소문자는 봐 줌. 모르는 이름이면 ""
static func part_name(raw: String) -> String:
	var nm := raw.to_lower().strip_edges()
	var dot := nm.find(".")
	if dot >= 0:
		nm = nm.substr(0, dot)
	return nm if nm in PARTS or nm in FIXED else ""


## 임시 모형: 몸통(달걀꼴), 머리, 모자, 등의 가방, 발 둘, 팔 둘
func _build_code() -> void:
	for p: String in PARTS:
		mats[p] = [_mat(DEFAULT_LOOK[p])]
		_base[p] = DEFAULT_LOOK[p]
	var coat: StandardMaterial3D = mats.coat[0]
	var hat: StandardMaterial3D = mats.hat[0]
	var bag: StandardMaterial3D = mats.bag[0]
	var skin := _mat(SKIN)
	var boots := _mat(BOOT)
	_part("Coat", _sphere(0.34, 0.92), Vector3(0, 0.62, 0), coat, Vector3(1.0, 1.0, 0.9))
	_part("Skin", _sphere(0.215, 0.43), Vector3(0, 1.22, -0.02), skin)
	_part("Hat", _cyl(0.25, 0.27, 0.12), Vector3(0, 1.38, 0.0), hat)
	_part("HatTop", _cyl(0.17, 0.22, 0.16), Vector3(0, 1.48, 0.01), hat)
	_part("HatBrim", _box(Vector3(0.34, 0.05, 0.16)), Vector3(0, 1.36, -0.27), hat)  # 모자 챙(앞)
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
