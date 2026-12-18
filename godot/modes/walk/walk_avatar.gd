class_name WalkAvatar
extends Node3D
## 3인칭 시점 시험의 임시 사람 모형(GD-0 view-3rd). 내려받지 않고 코드로 지은 둥글고 통통한 모양. 완성 모형이 아님.
## 몸통(달걀꼴), 머리, 모자, 등의 가방, 발 둘, 팔 둘. 앞은 -Z(모자 챙과 얼굴 쪽). 키 약 1.5m.
## 걸을 때 통통 튀고 좌우로 흔들리며 발과 팔이 엇갈림. 가는 쪽으로 몸을 돌림. 앉으면 낮아짐.

const TURN := 10.0  # 가는 쪽으로 몸을 돌리는 빠르기(1/초)
const COAT := Color(0.42, 0.52, 0.40)  # 풀빛 외투
const SKIN := Color(0.93, 0.80, 0.68)
const HAT := Color(0.86, 0.80, 0.66)
const BAG := Color(0.55, 0.36, 0.24)
const BOOT := Color(0.25, 0.21, 0.19)

var face := 0.0
var _mv := 0.0
var _started := false
var _root: Node3D
var _foot: Array[Node3D] = []
var _arm: Array[Node3D] = []


func _init() -> void:
	_root = Node3D.new()
	_root.name = "Body"
	add_child(_root)
	_part(_sphere(0.34, 0.92), Vector3(0, 0.62, 0), COAT, Vector3(1.0, 1.0, 0.9))
	_part(_sphere(0.215, 0.43), Vector3(0, 1.22, -0.02), SKIN)
	_part(_cyl(0.25, 0.27, 0.12), Vector3(0, 1.38, 0.0), HAT)
	_part(_cyl(0.17, 0.22, 0.16), Vector3(0, 1.48, 0.01), HAT)
	_part(_box(Vector3(0.34, 0.05, 0.16)), Vector3(0, 1.36, -0.27), HAT)  # 모자 챙(앞)
	_part(_box(Vector3(0.4, 0.44, 0.2)), Vector3(0, 0.74, 0.31), BAG)  # 등 가방(뒤)
	_part(_sphere(0.035, 0.07), Vector3(-0.08, 1.24, -0.2), BOOT)  # 눈
	_part(_sphere(0.035, 0.07), Vector3(0.08, 1.24, -0.2), BOOT)
	for sx in [-1.0, 1.0]:
		var f := Node3D.new()
		f.position = Vector3(0.13 * sx, 0.0, 0.0)
		_root.add_child(f)
		_part(_sphere(0.1, 0.12), Vector3(0, 0.06, -0.03), BOOT, Vector3(1.0, 1.0, 1.4), f)
		_foot.append(f)
		var a := Node3D.new()
		a.position = Vector3(0.33 * sx, 0.88, 0.0)
		a.rotation.z = 0.25 * sx
		_root.add_child(a)
		_part(_capsule(0.08, 0.42), Vector3(0, -0.17, 0), COAT, Vector3.ONE, a)
		_arm.append(a)


## 한 장면. at 은 발밑(땅 높이)
func step(walk, at: Vector3, dt: float) -> void:
	var d: Vector2 = walk.move_dir
	if not _started:
		face = float(walk.yaw)
		_started = true
	if walk.moving and d != Vector2.ZERO:
		var want := atan2(-d.x, -d.y)
		face += angle_difference(face, want) * minf(1.0, dt * TURN)
	_mv += ((1.0 if walk.moving else 0.0) - _mv) * minf(1.0, dt * 8.0)
	var ph: float = walk.bob
	var amp := 1.4 if walk.fast else 1.0
	var sit_k: float = walk.sit_k
	position = at
	rotation = Vector3(0.0, face, 0.0)
	_root.position.y = absf(sin(ph)) * 0.07 * _mv * amp
	_root.rotation = Vector3(-0.08 * _mv * amp, 0.0, sin(ph) * 0.09 * _mv)
	_root.scale = Vector3(1.0 + 0.08 * sit_k, 1.0 - 0.32 * sit_k, 1.0 + 0.08 * sit_k)
	for i in 2:
		var s := 1.0 if i == 0 else -1.0
		_foot[i].position.z = sin(ph) * 0.16 * s * _mv * amp
		_foot[i].position.y = maxf(0.0, cos(ph) * s) * 0.06 * _mv
		_arm[i].rotation.x = -sin(ph) * 0.6 * s * _mv * amp


func _part(m: Mesh, at: Vector3, col: Color, sc: Vector3 = Vector3.ONE, parent: Node3D = null) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = m
	var mat := StandardMaterial3D.new()
	mat.albedo_color = col
	mat.roughness = 0.85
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
