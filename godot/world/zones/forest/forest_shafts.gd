class_name ForestShafts
extends RefCounted
## 숲의 빛줄기: 나뭇잎 사이로 내리는 해의 줄기 몇 가닥. 길쭉한 반투명 판 둘을 십자로 세워 더하기로 그림(그리기 한 번, 세모 몇십 개).
## 걷는 화면에서만 보이고(가꾸는 화면은 숲 위에서 보므로), 낮과 해 질 녘에만 있고 밤에는 꺼짐. 해 방향을 따라 기움.
## 자리는 땅 단위가 아닌 미터. 숲 바닥의 큰 나무 사이(고리 길 바깥, 걸을 수 있는 둘레 안쪽)에 흩어 놓고, 한 가닥의 폭은 1~1.8m.

const COUNT := 14
const HEIGHT := 12.0

var mmi: MultiMeshInstance3D
var _spots: Array[Vector3] = []
var _scales: Array[float] = []


## land: ForestLand(미터 변환은 U). count 가닥을 놓을 자리를 정함(밀도가 낮은 단계는 줄임)
func build(parent: Node3D, land: ForestLand, density: float, count := COUNT) -> void:
	var n := maxi(0, roundi(count * clampf(density, 0.0, 1.0)))
	var r := WorldNoise.NoiseRng.new(9091)
	for i in n:
		var a := r.next() * TAU
		var d := land.zone_r + 2.0 + r.next() * (land.field_r - land.zone_r - 5.0)
		_spots.append(Vector3(cos(a) * d, 0.0, sin(a) * d) * ForestLand.U)
		_scales.append(0.8 + r.next() * 0.8)
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = _mesh()
	mm.instance_count = n
	mmi = MultiMeshInstance3D.new()
	mmi.name = "ForestShafts"
	mmi.multimesh = mm
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mmi)
	update(Vector3(0.4, 0.5, 0.2).normalized(), 1.0)


## 해 방향(sun_dir 은 해 쪽을 향함)과 세기(0~1)를 맞춤. 세기 0 이면 감춤
func update(sun_dir: Vector3, strength: float) -> void:
	if mmi == null:
		return
	mmi.visible = strength > 0.02 and sun_dir.y > 0.02
	if not mmi.visible:
		return
	var down := -sun_dir.normalized()
	var side := down.cross(Vector3.UP).normalized()
	var fwd := side.cross(down).normalized()
	for i in _spots.size():
		var s := _scales[i]
		var b := Basis(side * s, down * 1.0, fwd * s)
		# 줄기 높이의 위쪽에서 내려와 땅에 닿게: 중심을 해 쪽으로 반 길이 옮김
		var center := _spots[i] - down * HEIGHT * 0.5
		mmi.multimesh.set_instance_transform(i, Transform3D(b, center + Vector3(0, 0.0, 0)))
		mmi.multimesh.set_instance_color(i, Color(1.0, 0.95, 0.78, clampf(strength, 0.0, 1.0) * (0.55 + 0.45 * float(i % 3) / 2.0)))


## 십자로 세운 판 둘. 가운데가 짙고 가장자리가 투명한 세 줄 꼭짓점, 위아래 끝도 투명(모서리가 안 보이게)
func _mesh() -> ArrayMesh:
	var pos := PackedVector3Array()
	var col := PackedColorArray()
	var idx := PackedInt32Array()
	var rows := [-0.5, -0.3, 0.1, 0.5]
	var row_a := [0.0, 0.14, 0.14, 0.0]
	for k in 2:
		var ax := Vector3(1, 0, 0) if k == 0 else Vector3(0, 0, 1)
		var base := pos.size()
		var hw := 0.8
		for ri in rows.size():
			for ci in 3:
				var x := (ci - 1) * hw
				pos.append(ax * x + Vector3(0, rows[ri] * HEIGHT, 0))
				col.append(Color(1, 1, 1, row_a[ri] * (1.0 if ci == 1 else 0.0)))
		for ri in rows.size() - 1:
			for ci in 2:
				var a := base + ri * 3 + ci
				idx.append_array([a, a + 1, a + 4, a, a + 4, a + 3])
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = pos
	arr[Mesh.ARRAY_COLOR] = col
	arr[Mesh.ARRAY_INDEX] = idx
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mat.vertex_color_use_as_albedo = true
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.disable_receive_shadows = true
	m.surface_set_material(0, mat)
	return m
