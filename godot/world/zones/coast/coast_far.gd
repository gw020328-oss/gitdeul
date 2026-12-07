class_name CoastFar
extends Node3D
## 바닷가의 먼 풍경: 뭍 쪽(동쪽)의 먼 산 세 겹과 서쪽 바다의 먼 섬 몇 개. 걷는 화면에서만 보임(zone.gd가 보임을 맞춤).
## 웹 판 buildFar 의 sea 몫: 먼 산 높이에 k = sstep(0.05, 0.4, cos(각))를 곱해 바다 쪽(서쪽)에는 산이 없고, 섬은 둥근 덩이 몇 개.
## 산의 층 빛깔은 그림 방향 가을 바닷가 빛깔표(B19A9F, 958AA3, C6BCC8). 능선 짓기는 world/far_land.gd 의 _ridge 와 같고 바다 쪽을 뺌.

const U := Terrain.U

## 안쪽 반지름, 바깥 반지름, 가장 높은 곳(땅 단위), 씨앗, 아래 빛, 위 빛
const RIDGES := [
	[12.5, 20.0, 1.6, 3, "b8a29f", "c9b9bd"],
	[24.0, 36.0, 5.0, 1, "b19a9f", "cbbec6"],
	[40.0, 60.0, 11.0, 2, "958aa3", "d2c9d6"],
]

var _mat: StandardMaterial3D
var tris := 0


func build(t: Terrain) -> void:
	for c in get_children():
		c.free()
	tris = 0
	_mat = StandardMaterial3D.new()
	_mat.vertex_color_use_as_albedo = true
	_mat.vertex_color_is_srgb = true
	_mat.roughness = 1.0
	_mat.diffuse_mode = BaseMaterial3D.DIFFUSE_LAMBERT_WRAP
	_mat.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
	_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	var o := t.r_in - 10.0
	for rd in RIDGES:
		_ridge(rd[0] + o, rd[1] + o, rd[2], rd[3], Color(rd[4]), Color(rd[5]))
	_islands(t)


func _ridge(r0: float, r1: float, hmax: float, seed_: int, lo: Color, hi: Color) -> void:
	var SEG := 160
	var ROW := 8
	var ph := seed_ * 13.7
	var pos := PackedVector3Array()
	var col := PackedColorArray()
	var idx := PackedInt32Array()
	for j in ROW + 1:
		var tt := float(j) / ROW
		for i in SEG + 1:
			var a := float(i) / SEG * TAU
			var ca := cos(a)
			var sa := sin(a)
			var nx := ca * 2.4 + ph
			var nz := sa * 2.4 + ph
			var peak := WorldNoise.fbm(nx * 3.3 + 9.0, nz * 3.3)
			var k := WorldNoise.sstep(0.05, 0.4, ca)   # 바다 쪽(서쪽)에는 산이 없음
			var hh := hmax * (0.18 + 0.82 * WorldNoise.fbm(nx, nz)) * (0.6 + 0.8 * peak * peak) * k
			var rad := r0 + (r1 - r0) * tt
			var y := hh * pow(sin(tt * PI / 2.0), 1.5) + (WorldNoise.fbm(ca * rad * 0.4 + 3.0, sa * rad * 0.4) - 0.5) * hmax * 0.18 * tt * k - 0.45
			pos.append(Vector3(ca * rad, y, sa * rad) * U)
			var m := WorldNoise.sstep(0.3, 0.98, tt * (0.85 + 0.3 * WorldNoise.fbm(nx * 5.0, nz * 5.0)))
			col.append(lo.lerp(hi, m))
	for j in ROW:
		for i in SEG:
			var a2 := j * (SEG + 1) + i
			var b := a2 + 1
			var c := a2 + SEG + 1
			idx.append_array([a2, c, b, b, c, c + 1])
	var nor := PackedVector3Array()
	nor.resize(pos.size())
	for i in range(0, idx.size(), 3):
		var f := (pos[idx[i + 1]] - pos[idx[i]]).cross(pos[idx[i + 2]] - pos[idx[i]])
		nor[idx[i]] += f
		nor[idx[i + 1]] += f
		nor[idx[i + 2]] += f
	for i in nor.size():
		var v := nor[i].normalized()
		nor[i] = -v if v.y < 0.0 else v
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = pos
	arr[Mesh.ARRAY_NORMAL] = nor
	arr[Mesh.ARRAY_COLOR] = col
	arr[Mesh.ARRAY_INDEX] = idx
	var m2 := ArrayMesh.new()
	m2.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	var mi := MeshInstance3D.new()
	mi.name = "Ridge%d" % seed_
	mi.mesh = m2
	mi.material_override = _mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	tris += idx.size() / 3


## 바다의 먼 섬: 낮고 둥근 덩이 몇 개를 MultiMesh 하나로(그리기 하나)
func _islands(t: Terrain) -> void:
	var sm := SphereMesh.new()
	sm.radius = 1.0
	sm.height = 2.0
	sm.radial_segments = 14
	sm.rings = 7
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color("a39aaa")
	mat.roughness = 1.0
	mat.diffuse_mode = BaseMaterial3D.DIFFUSE_LAMBERT_WRAP
	mat.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
	sm.material = mat
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = sm
	var r := WorldNoise.NoiseRng.new(2024)
	var list: Array[Transform3D] = []
	for i in 7:
		# 서쪽 바다(각 150~210도)에 흩음. 반지름 22~58m, 높이 5~13m, 100~225m 밖
		var a := deg_to_rad(150.0 + r.next() * 60.0)
		var d := (t.r_in + 25.0 + r.next() * 45.0) * U
		var w := 22.0 + r.next() * 36.0
		var hgt := 5.0 + r.next() * 8.0
		var b := Basis(Vector3.UP, r.next() * TAU) * Basis.from_scale(Vector3(w, hgt, w * (0.5 + r.next() * 0.4)))
		list.append(Transform3D(b, Vector3(cos(a) * d, -2.0, sin(a) * d)))
	mm.instance_count = list.size()
	for i in list.size():
		mm.set_instance_transform(i, list[i])
	var mmi := MultiMeshInstance3D.new()
	mmi.name = "Islands"
	mmi.multimesh = mm
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mmi)
	tris += list.size() * 14 * 7 * 2
