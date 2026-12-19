class_name FarLand
extends Node3D
## 들 너머의 너른 들과 먼 산 (웹 판 buildFar). 걷는 화면에서만 보임.
## 능선 다중 프랙탈(ridged multifractal) 지형으로 실제 한국 겨울 산맥의 주능선·지릉·골짜기를 깎고,
## far_land.gdshader 로 바위·침엽수림·눈골·먼 논배미 질감과 방향성 대기 원근을 입힘.

const U := Terrain.U

var mat: ShaderMaterial
var tris := 0
## 참이면 산줄기 여럿을 그물 하나로 모아 한 번에 그림(폰. world_tier.gd 의 merge_static). 같은 재질이라 그림은 같음
var merge_ridges := false
var _ridge_arr: Array = []


func build(t: Terrain) -> void:
	for c in get_children():
		c.free()
	tris = 0
	if mat == null:
		mat = ShaderMaterial.new()
		mat.shader = preload("res://world/far_land.gdshader")
		mat.set_shader_parameter("detail_nm", WorldTex.ground_normal(6.0))
	_plain(t)
	var o := t.r_in - 10.0  # 넓은 들이 있으면 능선을 들 바깥으로 밂
	_ridge_arr = [PackedVector3Array(), PackedColorArray(), PackedInt32Array()]
	for rd in t.zone.ridges():
		_ridge(rd[0] + o, rd[1] + o, rd[2], rd[3], Color(rd[4]), Color(rd[5]), rd[6], t.snowy)
	if merge_ridges and not (_ridge_arr[2] as PackedInt32Array).is_empty():
		_add(_ridge_arr[0], _ridge_arr[1], _ridge_arr[2], "Ridges")


## 너른 들: 가운데가 뚫린 둥근 띠. 들의 끝과 같은 높이와 빛깔로 이어짐
func _plain(t: Terrain) -> void:
	var SEG := 80
	var RING := 24
	var pc: Color = t.zone.plain_color()
	var snow_c: Color = t.zone.colors()["snow"]
	# 땅에 마른 풀 깔개를 까는 구역(들녘)은 너른 들도 땅 셰이더로 그림(GD-0): 걸을 수 있는 끝에서 결과 눈과 빛이 끊기지 않게.
	# 빛깔은 들의 끝과 같은 빛, 알파는 풀이 덮는 정도, UV 는 땅 그물과 같은 꼴(길 0, 눈 치우침)
	var tp := t.zone.terrain_params(t)
	# plain_ground 가 거짓이면(숲, 냇가: 풀 깔개는 쓰지만 너른 들은 먼 들 셰이더 그대로. 폰 걷는 화면의 값을 늘리지 않게) 예전처럼
	var ground := float(tp.get("thatch", 0.0)) > 0.0 and bool(tp.get("plain_ground", true))
	var sb: float = float(tp.get("plain_snow", 0.0)) if t.snowy else Terrain.SNOW_NONE
	var pos := PackedVector3Array()
	var col := PackedColorArray()
	var uv := PackedVector2Array()
	var idx := PackedInt32Array()
	for j in RING + 1:
		var f := float(j) / RING
		var d := t.r_in + (82.0 - t.r_in) * f * f
		for i in SEG + 1:
			var a := float(i) / SEG * TAU
			var x := cos(a) * d
			var z := sin(a) * d
			var y := t.far_y(x, z, d)
			pos.append(Vector3(x, y, z) * U)
			if ground:
				col.append(Color(pc.r, pc.g, pc.b, float(tp.get("plain_cover", 0.85))))
				uv.append(Vector2(0.0, sb))
				continue
			var sn := WorldNoise.sstep(0.45, 0.62, WorldNoise.fbm(x * 0.21 + 3.0, z * 0.21 + 7.0)) if t.snowy else 0.0
			var k := 0.96 + 0.08 * WorldNoise.vnoise(x * 0.3, z * 0.3)
			col.append((pc * k).lerp(snow_c, sn * 0.88))
	for j in RING:
		for i in SEG:
			var a := j * (SEG + 1) + i
			var b := a + 1
			var c := a + SEG + 1
			var d2 := c + 1
			if ground:
				# 땅 셰이더는 뒷면을 그리지 않으므로 위에서 보아 앞면이 되게 차례를 뒤집음(먼 들 셰이더는 양면)
				idx.append_array([a, c, b, b, c, d2])
			else:
				idx.append_array([a, b, c, b, d2, c])
	_add(pos, col, idx, "Plain", uv if ground else PackedVector2Array(), t.material if ground else null)


## 능선 한 겹: 능선형 프랙탈(ridged noise)로 날렵한 봉우리와 골짜기 지릉을 조각
func _ridge(r0: float, r1: float, hmax: float, seed: int, lo: Color, hi: Color, snowcap: float, snowy: bool) -> void:
	var SEG := 200
	var ROW := 12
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
			var nx := ca * 2.5 + ph
			var nz := sa * 2.5 + ph
			# 한국 겨울 산맥 윤곽: 완만한 대산괴(65%) + 절제된 주능선·지릉(35%)으로 뾰족한 톱니 대신 묵직한 산세
			var base_n := WorldNoise.fbm(nx * 0.85, nz * 0.85)
			var mid_n := WorldNoise.fbm(nx * 2.1 + 5.2, nz * 2.1 + 3.4)
			var r1_n := 1.0 - absf(WorldNoise.fbm(nx * 2.2 + 9.0, nz * 2.2 + 1.3) * 2.0 - 1.0)
			var ridge_shape := lerpf(mid_n, r1_n * r1_n, 0.42)
			var hh := hmax * (0.28 + 0.72 * base_n) * (0.58 + 0.68 * ridge_shape)
			var rad := r0 + (r1 - r0) * tt
			# 비탈면 침식 골짜기(완만한 지릉)
			var spur := (WorldNoise.fbm(ca * rad * 0.22 + 3.0 + ph * 0.2, sa * rad * 0.22 + ph * 0.3) - 0.5) * 1.15
			var profile := pow(sin(tt * PI * 0.5), 1.25)
			var y := hh * profile + spur * hmax * 0.16 * sin(tt * PI) - 0.45
			pos.append(Vector3(ca * rad, y, sa * rad) * U)
			var alt := clampf(y / maxf(hmax * 0.92, 0.1), 0.0, 1.0)
			var m := WorldNoise.sstep(0.18, 0.92, alt * (0.85 + 0.3 * WorldNoise.fbm(nx * 4.5, nz * 4.5)))
			var c := lo.lerp(hi, m)
			if snowy and snowcap > 0.0:
				var gully_snow := WorldNoise.sstep(0.46, 0.86, alt + spur * 0.22) * snowcap
				c = c.lerp(Color("dfe5ef"), gully_snow)
			col.append(c)
	for j in ROW:
		for i in SEG:
			var a := j * (SEG + 1) + i
			var b := a + 1
			var c := a + SEG + 1
			idx.append_array([a, c, b, b, c, c + 1])
	if merge_ridges:
		var base: int = (_ridge_arr[0] as PackedVector3Array).size()
		for i in idx.size():
			idx[i] += base
		_ridge_arr[0].append_array(pos)
		_ridge_arr[1].append_array(col)
		_ridge_arr[2].append_array(idx)
		return
	_add(pos, col, idx, "Ridge%d" % seed)


func _add(pos: PackedVector3Array, col: PackedColorArray, idx: PackedInt32Array, nm: String, uv := PackedVector2Array(), m_over: Material = null) -> void:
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
	if not uv.is_empty():
		arr[Mesh.ARRAY_TEX_UV] = uv
	arr[Mesh.ARRAY_INDEX] = idx
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	var mi := MeshInstance3D.new()
	mi.name = nm
	mi.mesh = m
	mi.material_override = m_over if m_over != null else mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	tris += idx.size() / 3
