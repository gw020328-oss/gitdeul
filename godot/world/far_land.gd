class_name FarLand
extends Node3D
## 들 너머의 너른 들과 먼 산 (웹 판 buildFar). 걷는 화면에서만 보임.
## 먼 산은 네 겹. 겹마다 빛깔표의 먼 산 빛(가까이부터 BBA2AE, A08DAA, C8BBCC)을 쓰고, 안개가 겹마다 옅게 물러나게 함(공기 원근).
## 웹 판은 누런 한 빛깔이었음. 실제 지형 자료는 쓰지 않음(내려받기라 따로 정함). 대신 능선을 잡음으로 지음.

const U := Terrain.U

## 겹마다: 안쪽 반지름, 바깥 반지름, 가장 높은 곳(땅 단위), 씨앗, 아래 빛, 위 빛, 꼭대기 눈
const RIDGES := [
	[12.5, 20.0, 2.0, 3, "9c8a7c", "bca99c", 0.0],
	[21.0, 31.0, 6.0, 1, "9a8698", "b9a6b6", 0.3],
	[34.0, 50.0, 13.0, 2, "8f7ea2", "c2b4cc", 0.55],
	[54.0, 76.0, 22.0, 5, "a99cbc", "ddd5e4", 0.85],
]

var mat: StandardMaterial3D
var tris := 0


func build(t: Terrain) -> void:
	for c in get_children():
		c.free()
	tris = 0
	if mat == null:
		mat = StandardMaterial3D.new()
		mat.vertex_color_use_as_albedo = true
		mat.vertex_color_is_srgb = true
		mat.roughness = 1.0
		mat.diffuse_mode = BaseMaterial3D.DIFFUSE_LAMBERT_WRAP
		mat.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
		mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_plain(t)
	var o := t.r_in - 10.0  # 넓은 들이 있으면 능선을 들 바깥으로 밂 (웹 판과 같음)
	for rd in RIDGES:
		_ridge(rd[0] + o, rd[1] + o, rd[2], rd[3], Color(rd[4]), Color(rd[5]), rd[6], t.snowy)


## 너른 들: 가운데가 뚫린 둥근 띠. 들의 끝과 같은 높이와 빛깔로 이어짐
func _plain(t: Terrain) -> void:
	var SEG := 72
	var RING := 22
	var pos := PackedVector3Array()
	var col := PackedColorArray()
	var idx := PackedInt32Array()
	for j in RING + 1:
		var f := float(j) / RING
		var d := t.r_in + (80.0 - t.r_in) * f * f
		for i in SEG + 1:
			var a := float(i) / SEG * TAU
			var x := cos(a) * d
			var z := sin(a) * d
			var y := t.far_y(x, z, d)
			pos.append(Vector3(x, y, z) * U)
			var sn := WorldNoise.sstep(0.46, 0.62, WorldNoise.fbm(x * 0.21 + 3.0, z * 0.21 + 7.0)) if t.snowy else 0.0
			var k := 0.97 + 0.06 * WorldNoise.vnoise(x * 0.3, z * 0.3)
			col.append((Terrain.C_FAR * k).lerp(Terrain.C_SNOW, sn * 0.9))
	for j in RING:
		for i in SEG:
			var a := j * (SEG + 1) + i
			var b := a + 1
			var c := a + SEG + 1
			var d2 := c + 1
			idx.append_array([a, b, c, b, d2, c])
	_add(pos, col, idx, "Plain")


## 능선 한 겹. 앞(판 쪽)에서 뒤로 오르는 띠이고, 뒤 가장자리가 능선이 됨
func _ridge(r0: float, r1: float, hmax: float, seed: int, lo: Color, hi: Color, snowcap: float, snowy: bool) -> void:
	var SEG := 160
	var ROW := 8
	var ph := seed * 13.7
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
			# 큰 굴곡과 봉우리. 웹 판의 셈에 봉우리를 조금 더 세움
			var peak := WorldNoise.fbm(nx * 3.3 + 9.0, nz * 3.3)
			var hh := hmax * (0.18 + 0.82 * WorldNoise.fbm(nx, nz)) * (0.6 + 0.8 * peak * peak)
			var rad := r0 + (r1 - r0) * tt
			var y := hh * pow(sin(tt * PI / 2.0), 1.5) + (WorldNoise.fbm(ca * rad * 0.4 + 3.0, sa * rad * 0.4) - 0.5) * hmax * 0.18 * tt - 0.45
			pos.append(Vector3(ca * rad, y, sa * rad) * U)
			var m := WorldNoise.sstep(0.3, 0.98, tt * (0.85 + 0.3 * WorldNoise.fbm(nx * 5.0, nz * 5.0)))
			var c := lo.lerp(hi, m)
			if snowy and snowcap > 0.0:
				var cap := WorldNoise.sstep(0.55, 0.85, y / maxf(hmax, 0.1)) * snowcap
				c = c.lerp(Color("eeeaf0"), cap)
			col.append(c)
	for j in ROW:
		for i in SEG:
			var a := j * (SEG + 1) + i
			var b := a + 1
			var c := a + SEG + 1
			idx.append_array([a, c, b, b, c, c + 1])
	_add(pos, col, idx, "Ridge%d" % seed)


func _add(pos: PackedVector3Array, col: PackedColorArray, idx: PackedInt32Array, nm: String) -> void:
	var nor := PackedVector3Array()
	nor.resize(pos.size())
	for i in range(0, idx.size(), 3):
		var f := (pos[idx[i + 1]] - pos[idx[i]]).cross(pos[idx[i + 2]] - pos[idx[i]])
		nor[idx[i]] += f
		nor[idx[i + 1]] += f
		nor[idx[i + 2]] += f
	for i in nor.size():
		var v := nor[i].normalized()
		nor[i] = -v if v.y < 0.0 else v  # 하늘 쪽을 보게
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = pos
	arr[Mesh.ARRAY_NORMAL] = nor
	arr[Mesh.ARRAY_COLOR] = col
	arr[Mesh.ARRAY_INDEX] = idx
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	var mi := MeshInstance3D.new()
	mi.name = nm
	mi.mesh = m
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	tris += idx.size() / 3
