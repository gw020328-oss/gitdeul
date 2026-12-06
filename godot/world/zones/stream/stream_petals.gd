class_name StreamPetals
extends MultiMeshInstance3D
## 물에 떠내려가는 꽃잎. 봄의 표시. 웹 판 world3d.js(615df0a)의 brookPetals, W3.brookFrame 을 옮김.
## 냇물의 가운데 선을 따라 흐르는 쪽으로 천천히 떠내려가고, 들의 끝에 닿으면 위쪽에서 다시 나옴.
## 꽃잎 하나는 실제 1.5cm 쯤인데 보이도록 3cm 쯤으로 그림. MultiMesh 하나(그리기 한 번), 걷는 화면에서만 움직임.

const U := 2.7

var brook: StreamBrook
var span := 12.0  # 꽃잎이 오가는 x 의 끝(땅 단위)
var petals: Array[Dictionary] = []
var time := 0.0


## n 은 웹 판 70장에 흩뿌림 배율(0.5 아래로는 안 줄임)을 곱한 것
func setup(b: StreamBrook, field_r: float, dens: float) -> void:
	brook = b
	span = field_r - 0.8
	name = "Petals"
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var n := int(round(70.0 * maxf(0.5, dens)))
	var mesh := _petal_mesh()
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = mesh
	mm.instance_count = n
	multimesh = mm
	var r := WorldNoise.NoiseRng.new(4242)
	petals.clear()
	for i in n:
		petals.append({"x": -span + r.next() * span * 2.0, "l": (r.next() - 0.5) * 1.5, "s": 0.6 + r.next() * 0.6, "sz": 0.009 + r.next() * 0.006, "rot": r.next() * 6.0})
		mm.set_instance_color(i, StreamLooks.PINK[0] if r.next() < 0.7 else StreamLooks.WHITE)
	custom_aabb = AABB(Vector3(-span, -1, -span) * U, Vector3(span * 2.0, 2.0, span * 2.0) * U)
	step(0.0)


## 다섯 모 꽃잎 한 장(반지름 1, 누운 원판). 빛깔은 인스턴스 빛깔
static func _petal_mesh() -> ArrayMesh:
	var pos := PackedVector3Array()
	var nor := PackedVector3Array()
	for i in 5:
		var a0 := TAU * i / 5.0
		var a1 := TAU * (i + 1) / 5.0
		pos.append_array([Vector3.ZERO, Vector3(cos(a1), 0, sin(a1)), Vector3(cos(a0), 0, sin(a0))])
	for i in pos.size():
		nor.append(Vector3.UP)
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = pos
	arr[Mesh.ARRAY_NORMAL] = nor
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.roughness = 0.9
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.diffuse_mode = BaseMaterial3D.DIFFUSE_LAMBERT_WRAP
	m.surface_set_material(0, mat)
	return m


func step(dt: float) -> void:
	time += dt
	var mm := multimesh
	for i in petals.size():
		var p: Dictionary = petals[i]
		var b := brook.at(p.x, brook.z_at(p.x))
		var v: float = 0.03 + 0.09 * b.sp
		p.x += dt * v * p.s * b.fx
		p.rot += dt * 0.3 * (1.0 if p.l > 0.0 else -1.0)
		if p.x > span:
			p.x = -span
		var z: float = brook.z_at(p.x) + p.l * b.hw * 0.8 / maxf(0.3, b.fx)
		var y := brook.wl + 0.004 + sin(time * 1.3 + i) * 0.002
		var bs := Basis(Vector3.UP, p.rot) * Basis.from_scale(Vector3(p.sz, 1.0, p.sz * 0.8) * U)
		mm.set_instance_transform(i, Transform3D(bs, Vector3(p.x, y, z) * U))
