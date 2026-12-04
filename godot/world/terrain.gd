class_name Terrain
extends Node3D
## 판과 둘레의 들을 한 세모 격자로 지음. 웹 판 world3d.js의 buildTopology, computeLand, fieldAt(들녘 몫)을 옮김.
##
## - 셈은 웹 판의 땅 단위(1 = 2.7m)로 하고, 그물과 밖으로 내는 값은 미터(U를 곱함). 물건(glb)이 미터라서임
## - 판(구역의 칸)과 그 가장자리 띠는 그물 하나(Board). 칸을 바꾸면 그 칸에 닿은 꼭짓점만 다시 셈하고 이 그물만 다시 올림
## - 둘레의 들은 조각(Ring0..)으로 나눠 화면 밖은 그리지 않게 함. 바뀌지 않으므로 처음 한 번만 셈함
## - 땅의 맛은 꼭짓점 빛깔의 넓은 변화와 흩뿌린 작은 것(scatter.gd)으로 냄. 사진 같은 잔잡음은 깔지 않음(그림 방향)
## - 꼭짓점 빛깔은 sRGB 값 그대로 넣고 셰이더가 선형으로 바꿈(godot/README.md의 빛깔 약속)

const U := 2.7  # 웹 판 땅 단위 하나 = 2.7m
const SQ3 := 1.7320508075688772
## 물의 높이(땅 단위). 땅 안에서는 build 때 Content.vis_wl()에서 읽은 wl 을 씀.
## 이 상수는 다른 폴더(걷기, 이웃)가 아직 Terrain.WL 로 읽어서 남긴 거울 값이고, 시험이 Content 의 값과 같은지 지킴
const WL := -0.05
const OUT_H := TileLooks.OUT_H
const BUND_H := 0.062
const OUT := 2
const RING_SECTORS := 8

## 빛깔 (sRGB). 들녘 빛깔표(docs/그림_방향.md)의 볏짚 빛 둘레
const C_BUND := Color("b8a676")
const C_SNOW := Color("f0ebe3")
const C_PADDY := Color("c8a76c")
const C_FLOOD := Color("7d7262")
const C_BUND_F := Color("b4a175")
const C_DITCH := Color("7b6e58")
const C_ROAD := Color("ab9a7d")
const C_RUT := Color("8c7a60")
const C_FAR := Color("c6ae78")

var zone_id := "field"
var content: Content
var wl := WL  # 물의 높이(땅 단위). Content.vis_wl()
var tiles := {}  # "q,r" -> 칸 id
var items := {}  # "q,r" -> {"watergate": true}
var snowy := true
var rings := 3
var sub := 5  # 칸 반지름을 몇 조각으로 나누나(품질)

# 넓은 들 (웹 판 FL)
var zone_r := 0.0  # 구역 반지름(땅 단위)
var field_r := 0.0  # 걸을 수 있는 둘레의 반지름
var r_in := 0.0
var fade0 := 0.0
var fade1 := 0.0
var view_a := -0.6  # 구역의 바라보는 쪽
var ca := 0.0
var sa := 0.0
var ub := 0.0
var base_h := 0.0
var base_c := Color()
var base_snow := 0.0
var hides: Array[Vector2] = []  # 탐조대 자리(땅 단위)

# 격자
var s := 0.0
var M := 0
var size := 0
var cells: Array[Vector2i] = []
var cell_keys := PackedStringArray()
var cell_in := PackedByteArray()
var _cl_n := 0
var _cl := PackedInt32Array()  # (q, r)에서 칸 번호
var n := 0
var vx := PackedFloat32Array()
var vz := PackedFloat32Array()
var vh := PackedFloat32Array()
var vsn := PackedFloat32Array()  # 눈 잡음의 값(-1 이면 눈 없음)
var vpath := PackedFloat32Array()
var vcol := PackedColorArray()
var vnor := PackedVector3Array()
var vcells: Array[PackedInt32Array] = []
var in_idx := PackedInt32Array()
var out_idx := PackedInt32Array()
var dyn := PackedByteArray()
var nv := PackedByteArray()
var hs := PackedFloat32Array()  # 높이 격자 (웹 판 T.HS)
var sn_grid := PackedFloat32Array()
var _vgrid := PackedInt32Array()

# 판 그물
var board_tris := PackedInt32Array()  # 판 칸의 세모 + 가장자리 띠
var rim_edges: Array[Vector2i] = []  # 구역 가장자리의 변(꼭짓점 둘)
var rim_line: MeshInstance3D
var _board_vid := PackedInt32Array()  # 판 그물의 꼭짓점 차례 -> 전체 꼭짓점
var _board_local := {}  # 전체 꼭짓점 -> 판 그물의 차례
var _vert_tris := {}  # 판 그물 꼭짓점 -> 닿은 세모(board_tris 안의 첫 자리)

var material: ShaderMaterial
var water_material: ShaderMaterial
var ice_material: ShaderMaterial
var board_mi: MeshInstance3D
var board_water: MeshInstance3D
var ring_water: MeshInstance3D
var ring_chunks: Array[MeshInstance3D] = []
var ring_near: Array[MeshInstance3D] = []
var stats := {}

# fieldAt 의 결과 (웹 판 FO)
var fo_h := 0.0
var fo_c := Color()
var fo_snow := 0.0
var fo_path := 0.0
var fo_kind := ""


func _init() -> void:
	material = ShaderMaterial.new()
	material.shader = preload("res://world/terrain.gdshader")
	water_material = ShaderMaterial.new()
	water_material.shader = preload("res://world/water.gdshader")
	ice_material = ShaderMaterial.new()
	ice_material.shader = water_material.shader
	ice_material.set_shader_parameter("ice", 1.0)


# ---------------------------------------------------------------- 짓기

## 구역의 땅을 처음부터 지음. t는 칸 열쇠에서 칸 id, it는 칸 열쇠에서 아이템 묶음
func build(c: Content, zid: String, t: Dictionary, it: Dictionary, sub_k: int) -> void:
	var t0 := Time.get_ticks_usec()
	content = c
	wl = c.vis_wl()
	zone_id = zid
	tiles = t.duplicate()
	items = it.duplicate(true)
	sub = sub_k
	var z: Dictionary = c.zone(zid)
	snowy = bool(z.cfg.get("snow", false))
	rings = 0
	for k in tiles:
		rings = maxi(rings, WorldHex.dist_k(k))
	_layout_field(z)
	_topology()
	var t1 := Time.get_ticks_usec()
	_compute_land(true, PackedInt32Array())
	var t2 := Time.get_ticks_usec()
	_build_meshes()
	_build_water(true)
	var t3 := Time.get_ticks_usec()
	stats = {"verts": n, "tris": (in_idx.size() + out_idx.size()) / 3, "board_tris": board_tris.size() / 3,
		"ms_topology": (t1 - t0) / 1000.0, "ms_land": (t2 - t1) / 1000.0, "ms_mesh": (t3 - t2) / 1000.0}
	material.set_shader_parameter("road_u", ub)
	material.set_shader_parameter("view_ca", ca)
	material.set_shader_parameter("view_sa", sa)


func _layout_field(z: Dictionary) -> void:
	zone_r = SQ3 * WorldHex.R * (rings + 0.5)
	field_r = maxf(11.5, zone_r + 7.7)
	r_in = field_r + 1.6
	fade0 = zone_r * 1.15
	fade1 = zone_r * 1.9
	view_a = -0.6
	ca = cos(view_a)
	sa = sin(view_a)
	var bt := TileLooks.look(content, z.base)
	base_h = bt["h"]
	base_c = Color(bt["c"])
	base_snow = bt["snow"]
	ub = zone_r + 2.5
	hides = [_uv(road_u(1.9) - 0.75, 1.9), _uv(-(zone_r + 1.7), road_v(-(zone_r + 1.7)) - 0.78)]


func _uv(u: float, v: float) -> Vector2:
	return Vector2(u * ca - v * sa, u * sa + v * ca)


func road_v(u: float) -> float:
	return 0.55 * sin(u * 0.16 + 0.7) + 0.25 * sin(u * 0.37 + 2.0) - 0.55 * sin(0.7) - 0.25 * sin(2.0)


func road_u(v: float) -> float:
	return ub + 0.4 * sin(v * 0.21 + 1.0)


func _cell_index(p: Vector2i) -> int:
	if absi(p.x) > _cl_n or absi(p.y) > _cl_n:
		return -1
	return _cl[(p.x + _cl_n) * (2 * _cl_n + 1) + (p.y + _cl_n)]


func _topology() -> void:
	var out := maxi(OUT, ceili((field_r + 2.1) / (1.5 * WorldHex.R)) - rings)
	var clip2 := pow(field_r + 2.0, 2)
	s = WorldHex.R / sub
	M = sub * (2 * (rings + out) + 2)
	size = 2 * M + 1
	cells = WorldHex.disk(rings + out)
	_cl_n = rings + out
	var w := 2 * _cl_n + 1
	_cl = PackedInt32Array()
	_cl.resize(w * w)
	_cl.fill(-1)
	cell_keys = PackedStringArray()
	cell_in = PackedByteArray()
	cell_in.resize(cells.size())
	for i in cells.size():
		var c := cells[i]
		_cl[(c.x + _cl_n) * w + (c.y + _cl_n)] = i
		cell_keys.append(WorldHex.key(c.x, c.y))
		cell_in[i] = 1 if WorldHex.dist(c.x, c.y) <= rings else 0
	hs = PackedFloat32Array()
	hs.resize(size * size)
	hs.fill(OUT_H)
	sn_grid = PackedFloat32Array()
	sn_grid.resize(size * size)
	_vgrid = PackedInt32Array()
	_vgrid.resize(size * size)
	_vgrid.fill(-1)
	vx = PackedFloat32Array()
	vz = PackedFloat32Array()
	vcells = []
	var va := PackedInt32Array()
	var vb := PackedInt32Array()
	in_idx = PackedInt32Array()
	out_idx = PackedInt32Array()
	var d6: Array[Vector2] = []
	for i in 6:
		var a := PI / 180.0 * (30 + 60 * i)
		d6.append(Vector2(cos(a), sin(a)) * s * 0.2)
	var hx := s * SQ3 / 2.0
	for b in range(-M, M):
		for a in range(-M, M):
			for h in 2:
				var cav := a + (2.0 / 3.0 if h == 1 else 1.0 / 3.0)
				var cbv := b + (2.0 / 3.0 if h == 1 else 1.0 / 3.0)
				var cx := cav * hx
				var cz := s * (cav / 2.0 + cbv)
				var ci := _cell_index(WorldHex.at(cx, cz))
				if ci < 0 or (cell_in[ci] == 0 and cx * cx + cz * cz > clip2):
					continue
				var tri: Array[Vector2i] = [Vector2i(a, b), Vector2i(a, b + 1), Vector2i(a + 1, b)]
				if h == 1:
					tri = [Vector2i(a + 1, b), Vector2i(a, b + 1), Vector2i(a + 1, b + 1)]
				var ids := PackedInt32Array()
				for g in tri:
					var q := (g.y + M) * size + (g.x + M)
					var id := _vgrid[q]
					if id < 0:
						id = vx.size()
						_vgrid[q] = id
						var x := g.x * hx
						var z := s * (g.x / 2.0 + g.y)
						vx.append(x)
						vz.append(z)
						va.append(g.x)
						vb.append(g.y)
						var set := PackedInt32Array()
						for d in d6:
							var c2 := _cell_index(WorldHex.at(x + d.x, z + d.y))
							if not set.has(c2):
								set.append(c2)
						vcells.append(set)
					ids.append(id)
				if cell_in[ci] == 1:
					in_idx.append_array(ids)
				else:
					out_idx.append_array(ids)
	n = vx.size()
	vh = PackedFloat32Array()
	vh.resize(n)
	vsn = PackedFloat32Array()
	vsn.resize(n)
	vpath = PackedFloat32Array()
	vpath.resize(n)
	vcol = PackedColorArray()
	vcol.resize(n)
	vnor = PackedVector3Array()
	vnor.resize(n)
	# 칸을 바꿀 때 다시 셈할 곳 (웹 판 dyn, nv, nt)
	dyn = PackedByteArray()
	dyn.resize(n)
	for i in n:
		for ci in vcells[i]:
			if ci >= 0 and cell_in[ci] == 1:
				dyn[i] = 1
				break
	nv = dyn.duplicate()
	for i in range(0, out_idx.size(), 3):
		var p0 := out_idx[i]
		var p1 := out_idx[i + 1]
		var p2 := out_idx[i + 2]
		if dyn[p0] or dyn[p1] or dyn[p2]:
			nv[p0] = 1
			nv[p1] = 1
			nv[p2] = 1
	# 구역의 가장자리 변: 가꾸는 화면의 옅은 테두리 선을 그을 자리 (웹 판 T.rim)
	var edge := {}
	for i in range(0, in_idx.size(), 3):
		for e in 3:
			var p0 := in_idx[i + e]
			var p1 := in_idx[i + (e + 1) % 3]
			var ek := Vector2i(mini(p0, p1), maxi(p0, p1))
			edge[ek] = 0 if edge.has(ek) else 1
	rim_edges = []
	for ek: Vector2i in edge:
		if edge[ek] == 1:
			rim_edges.append(ek)
	board_tris = in_idx.duplicate()
	var ring_tris := PackedInt32Array()
	for i in range(0, out_idx.size(), 3):
		var p0 := out_idx[i]
		var p1 := out_idx[i + 1]
		var p2 := out_idx[i + 2]
		if nv[p0] or nv[p1] or nv[p2]:
			board_tris.append_array([p0, p1, p2])
		else:
			ring_tris.append_array([p0, p1, p2])
	out_idx = ring_tris  # 이제 out_idx는 판 그물에 들지 않은 둘레의 세모
	_board_vid = PackedInt32Array()
	_board_local = {}
	_vert_tris = {}
	for i in board_tris.size():
		var v := board_tris[i]
		if not _board_local.has(v):
			_board_local[v] = _board_vid.size()
			_board_vid.append(v)
		var t := i - i % 3
		if not _vert_tris.has(v):
			_vert_tris[v] = PackedInt32Array()
		var arr: PackedInt32Array = _vert_tris[v]
		arr.append(t)
		_vert_tris[v] = arr
	# 격자 자리를 꼭짓점에 묶어 둠(높이 격자를 채우려고)
	_va = va
	_vb = vb

var _va := PackedInt32Array()
var _vb := PackedInt32Array()


# ---------------------------------------------------------------- 높이와 빛깔

func _look_of(ci: int) -> Dictionary:
	var k := cell_keys[ci]
	var t: String = tiles.get(k, "grass")
	if t == "paddy" and items.has(k) and items[k].get("watergate", false):
		return TileLooks.look(content, "paddy+watergate")
	return TileLooks.look(content, t)


func _cell_height(v: Dictionary, x: float, z: float) -> float:
	var h: float = v["h"]
	var rough: float = v.get("rough", 0.0)
	if rough > 0.0:
		h += (WorldNoise.fbm(x * 3.0, z * 3.0) - 0.5) * rough
	return h


## only가 비면 first일 때 전부, 아니면 판의 꼭짓점 전부. only가 있으면 그 꼭짓점만
func _compute_land(first: bool, only: PackedInt32Array) -> void:
	var looks: Array[Dictionary] = []
	var padd := PackedByteArray()
	looks.resize(cells.size())
	padd.resize(cells.size())
	for ci in cells.size():
		if cell_in[ci] == 1:
			looks[ci] = _look_of(ci)
			var t: String = tiles.get(cell_keys[ci], "")
			padd[ci] = 1 if t == "paddy" or t == "farmland" else 0
	var list: PackedInt32Array = only
	if only.is_empty():
		list = PackedInt32Array()
		for i in n:
			if first or dyn[i]:
				list.append(i)
	for i in list:
		var x := vx[i]
		var z := vz[i]
		var h := 0.0
		var c := Color(0, 0, 0)
		var sb := 0.0
		var pth := 0.0
		var kk := 0
		var bund := false
		var have_fo := false
		for ci in vcells[i]:
			if ci < 0 or cell_in[ci] == 0:
				if not have_fo:
					field_at(x, z)
					have_fo = true
				h += fo_h
				c += fo_c
				sb += fo_snow
				pth += fo_path
				kk += 1
				continue
			var v: Dictionary = looks[ci]
			h += _cell_height(v, x, z)
			c += Color(v["c"])
			sb += v["snow"]
			if padd[ci]:
				bund = true
			kk += 1
		h /= kk
		c /= float(kk)
		c.a = 1.0
		sb /= kk
		pth /= kk
		if bund and kk > 1:
			h = maxf(h, BUND_H)
			c = C_BUND
			sb = -0.05
		# 눈: 꼭짓점에는 눈 잡음의 값(raw)만 넣고, 경계는 셰이더가 화소마다 그음(세모 모양으로 각지지 않게).
		# 빛깔(c)은 눈 없는 흙빛 그대로. 높이와 묻기(snow_at)에는 웹 판과 같은 셈을 씀
		var raw := -1.0
		var sn := 0.0
		if snowy and h >= wl + 0.014:
			raw = WorldNoise.fbm(x * 0.9 + 3.0, z * 0.9 + 7.0) + sb
			sn = WorldNoise.sstep(0.5, 0.6, raw)
		h += sn * 0.014
		vh[i] = h
		vsn[i] = raw
		vpath[i] = pth
		vcol[i] = c
		var q := (_vb[i] + M) * size + (_va[i] + M)
		hs[q] = h
		sn_grid[q] = sn


func _face_normal(a: int, b: int, c: int) -> Vector3:
	var pa := Vector3(vx[a], vh[a], vz[a])
	var u := Vector3(vx[b], vh[b], vz[b]) - pa
	var w := Vector3(vx[c], vh[c], vz[c]) - pa
	return u.cross(w)


func _normals_all() -> void:
	vnor.fill(Vector3.ZERO)
	for idx in [board_tris, out_idx]:
		var arr: PackedInt32Array = idx
		for i in range(0, arr.size(), 3):
			var f := _face_normal(arr[i], arr[i + 1], arr[i + 2])
			vnor[arr[i]] += f
			vnor[arr[i + 1]] += f
			vnor[arr[i + 2]] += f
	for i in n:
		vnor[i] = vnor[i].normalized() if vnor[i].length_squared() > 0.0 else Vector3.UP


## 판 그물 안에서 verts의 법선을 다시 셈(그 꼭짓점에 닿은 세모만)
func _normals_some(verts: PackedInt32Array) -> void:
	for v in verts:
		var acc := Vector3.ZERO
		for t in _vert_tris.get(v, PackedInt32Array()):
			acc += _face_normal(board_tris[t], board_tris[t + 1], board_tris[t + 2])
		vnor[v] = acc.normalized() if acc.length_squared() > 0.0 else Vector3.UP


# ---------------------------------------------------------------- 넓은 들 (들녘)

func _und(x: float, z: float, r: float) -> float:
	return (WorldNoise.fbm(x * 0.16 + 4.0, z * 0.16 + 9.0) - 0.5) * 0.26 * WorldNoise.sstep(zone_r + 1.2, field_r, r)


func far_y(x: float, z: float, d: float) -> float:
	return base_h - 0.012 + (WorldNoise.fbm(x * 0.15 + 2.0, z * 0.15) - 0.5) * 0.3 * WorldNoise.sstep(r_in + 1.0, r_in + 8.0, d)


## 둘레의 들의 한 자리(땅 단위): 높이, 빛깔, 눈, 길인지, 무엇인지. 결과는 fo_ 값들에 (웹 판 fieldAt의 들녘 몫)
func field_at(x: float, z: float) -> void:
	var r := sqrt(x * x + z * z)
	var u := x * ca + z * sa
	var v := -x * sa + z * ca
	var zr := zone_r
	# 웹 판의 0.94~1.06 얼룩(지름 1.2m)은 털 결처럼 보여서 넓고 옅게 바꿈
	var jit := 0.975 + 0.05 * WorldNoise.vnoise(x * 0.8, z * 0.8)
	var away := WorldNoise.sstep(zr + 0.5, zr + 3.2, r)
	var fade := WorldNoise.sstep(field_r + 1.9, field_r + 0.3, r)
	var lift := _und(x, z, r)
	var ground := maxf(base_h + lift, wl + 0.03)
	var h := ground
	var c := base_c * jit
	var sn := base_snow
	var path := 0.0
	var kind := "plain"
	# 겨울 논: 살짝 휜 논배미. 배미마다 높이가 조금 달라 둑이 낮은 계단이 됨
	var wu := u + (WorldNoise.fbm(x * 0.2 + 3.0, z * 0.2) - 0.5) * 1.7 + (WorldNoise.fbm(x * 0.55, z * 0.55 + 6.0) - 0.5) * 0.35
	var wv := v + (WorldNoise.fbm(x * 0.19 + 8.0, z * 0.19 + 1.0) - 0.5) * 1.5 + (WorldNoise.fbm(x * 0.6 + 2.0, z * 0.6) - 0.5) * 0.3
	var PU := 2.7
	var PV := 1.9
	var pu := wu + 0.4
	var pv := wv + 0.2
	var iu := floorf(pu / PU)
	var iv := floorf(pv / PV)
	var fu := pu - iu * PU
	var fv := pv - iv * PV
	var keep_u := WorldNoise.hash2(iu if fu < PU / 2.0 else iu + 1.0, iv + 50.0) > 0.22
	var keep_v := WorldNoise.hash2(iu + 70.0, iv if fv < PV / 2.0 else iv + 1.0) > 0.22
	var bd := minf(minf(fu, PU - fu) if keep_u else 9.0, minf(fv, PV - fv) if keep_v else 9.0)
	var cu := (iu + 0.5) * PU - 0.4
	var cv := (iv + 0.5) * PV - 0.2
	var pcx := cu * ca - cv * sa
	var pcz := cu * sa + cv * ca
	var floor_h := maxf(base_h + _und(pcx, pcz, sqrt(pcx * pcx + pcz * pcz)) - 0.012, wl + 0.025)
	# 배미마다 아주 조금 다른 볏짚 빛 (줄무늬 대신 넓은 빛깔 차이)
	var tone := 0.96 + 0.08 * WorldNoise.hash2(iu + 11.0, iv + 3.0)
	kind = "paddy"
	h = lerpf(h, floor_h, away)
	c = c.lerp(C_PADDY * Color(tone * jit, tone * jit, tone * jit), away)
	sn = lerpf(sn, -0.06, away)
	var frozen := WorldNoise.hash2(iu, iv) < 0.16 and floor_h < wl + 0.09
	if frozen:
		var t := WorldNoise.sstep(0.07, 0.16, bd) * away * fade
		h = lerpf(h, wl - 0.022, t)
		c = c.lerp(C_FLOOD, t)
		sn = lerpf(sn, -1.0, t)
		if t > 0.5:
			kind = "flood"
	var bt := (1.0 - WorldNoise.sstep(0.03, 0.085, bd)) * away * fade
	h += 0.04 * bt
	c = c.lerp(C_BUND_F, bt)
	sn = lerpf(sn, -0.12, bt)
	if bt > 0.6:
		kind = "bund"
	# 작은 물길: 둘째 둑길 옆을 굽이쳐 흐름
	var dc := absf(u - road_u(v) - 0.9 - 0.28 * sin(v * 0.43))
	var ct := (1.0 - WorldNoise.sstep(0.09, 0.19, dc)) * away * fade
	if ct > 0.0:
		h = lerpf(h, wl - 0.06, ct)
		c = c.lerp(C_DITCH, ct)
		sn = lerpf(sn, -1.0, ct)
		if ct > 0.5:
			kind = "ditch"
	# 둑길 둘: 살짝 굽은 흙길. 판까지 이어짐. 바퀴 자국은 셰이더가 그림(꼭짓점보다 가늘어서)
	var da := absf(v - road_v(u))
	var db := absf(u - road_u(v))
	var rt := maxf(WorldNoise.dike(da, 0.26, 0.2), WorldNoise.dike(db, 0.24, 0.18)) * fade
	if rt > 0.0:
		var top := ground + 0.045 * away
		h = lerpf(h, top, rt)
		c = c.lerp(C_ROAD, rt)
		sn = lerpf(sn, -0.45, rt)
		if rt > 0.6:
			kind = "road"
	path = maxf(1.0 - WorldNoise.sstep(0.24, 0.3, da), 1.0 - WorldNoise.sstep(0.22, 0.28, db)) * fade
	# 들의 끝: 멀리 보이는 너른 들의 높이와 빛깔로 섞음
	if fade < 1.0:
		var t2 := 1.0 - fade
		h = lerpf(h, far_y(x, z, maxf(r, r_in)) + 0.006, t2)
		c = c.lerp(C_FAR, t2)
	c.a = 1.0
	fo_h = h
	fo_c = c
	fo_snow = sn
	fo_path = path
	fo_kind = kind


# ---------------------------------------------------------------- 그물

func _build_meshes() -> void:
	_normals_all()
	for ch in get_children():
		ch.free()
	ring_chunks.clear()
	ring_near.clear()
	board_mi = MeshInstance3D.new()
	board_mi.name = "Board"
	board_mi.material_override = material
	board_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF  # 땅은 거의 평평해서 그림자를 드리우지 않아도 됨(자기 그림자 줄무늬도 없어짐)
	add_child(board_mi)
	_upload_board()
	_build_rim()
	# 둘레를 방향(여덟)과 거리(가까움, 멂)로 나눔. 가꾸는 화면은 가까운 것만 그림
	var lim := pow(fade1 + 0.25, 2)
	var parts: Array[PackedInt32Array] = []
	parts.resize(RING_SECTORS * 2)
	for i in range(0, out_idx.size(), 3):
		var a := out_idx[i]
		var b := out_idx[i + 1]
		var c := out_idx[i + 2]
		var x := (vx[a] + vx[b] + vx[c]) / 3.0
		var z := (vz[a] + vz[b] + vz[c]) / 3.0
		var sec := int(floorf((atan2(z, x) + PI) / TAU * RING_SECTORS)) % RING_SECTORS
		var far := 0 if x * x + z * z < lim else 1
		parts[sec * 2 + far].append_array([a, b, c])
	for p in parts.size():
		if parts[p].is_empty():
			continue
		var mi := MeshInstance3D.new()
		mi.name = "Ring%d" % p
		mi.mesh = _mesh_from(parts[p])
		mi.material_override = material
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi)
		ring_chunks.append(mi)
		if p % 2 == 0:
			ring_near.append(mi)


## 전체 꼭짓점 번호로 된 세모 목록에서 그물 하나를 지음(꼭짓점은 그 그물 안의 번호로 다시 매김)
func _mesh_from(tris: PackedInt32Array) -> ArrayMesh:
	var local := {}
	var pos := PackedVector3Array()
	var nor := PackedVector3Array()
	var col := PackedColorArray()
	var uv := PackedVector2Array()
	var idx := PackedInt32Array()
	idx.resize(tris.size())
	for i in tris.size():
		var v := tris[i]
		var l: int = local.get(v, -1)
		if l < 0:
			l = pos.size()
			local[v] = l
			pos.append(Vector3(vx[v], vh[v], vz[v]) * U)
			nor.append(vnor[v])
			col.append(vcol[v])
			uv.append(Vector2(vpath[v], vsn[v]))
		idx[i] = l
	return _array_mesh(pos, nor, col, uv, idx)


func _array_mesh(pos: PackedVector3Array, nor: PackedVector3Array, col: PackedColorArray, uv: PackedVector2Array, idx: PackedInt32Array) -> ArrayMesh:
	# 고도는 앞면을 시계 반대 방향이 아니라 시계 방향으로 봄. 웹 판(three.js)의 차례를 뒤집어 넣음
	for i in range(0, idx.size(), 3):
		var t := idx[i + 1]
		idx[i + 1] = idx[i + 2]
		idx[i + 2] = t
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = pos
	arr[Mesh.ARRAY_NORMAL] = nor
	arr[Mesh.ARRAY_COLOR] = col
	arr[Mesh.ARRAY_TEX_UV] = uv
	arr[Mesh.ARRAY_INDEX] = idx
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	return m


func _upload_board() -> void:
	var cnt := _board_vid.size()
	var pos := PackedVector3Array()
	var nor := PackedVector3Array()
	var col := PackedColorArray()
	var uv := PackedVector2Array()
	pos.resize(cnt)
	nor.resize(cnt)
	col.resize(cnt)
	uv.resize(cnt)
	for l in cnt:
		var v := _board_vid[l]
		pos[l] = Vector3(vx[v], vh[v], vz[v]) * U
		nor[l] = vnor[v]
		col[l] = vcol[v]
		uv[l] = Vector2(vpath[v], vsn[v])
	var idx := PackedInt32Array()
	idx.resize(board_tris.size())
	for i in board_tris.size():
		idx[i] = _board_local[board_tris[i]]
	board_mi.mesh = _array_mesh(pos, nor, col, uv, idx)


## 가꾸는 화면에서만 판의 경계를 아주 옅은 선으로 그음 (웹 판 buildRimLine, 진하기 0.28)
func _build_rim() -> void:
	if rim_line == null:
		rim_line = MeshInstance3D.new()
		rim_line.name = "RimLine"
		rim_line.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.albedo_color = Color(1.0, 0.97, 0.9, 0.3)
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.no_depth_test = false
		m.render_priority = 2
		rim_line.material_override = m
		add_child(rim_line)
	var pos := PackedVector3Array()
	var wd := 0.016
	for e in rim_edges:
		var a := e.x
		var b := e.y
		var ax := vx[a]
		var az := vz[a]
		var bx := vx[b]
		var bz := vz[b]
		var dx := bx - ax
		var dz := bz - az
		var l := maxf(sqrt(dx * dx + dz * dz), 1e-6)
		var nx := -dz / l
		var nz := dx / l
		var ya := maxf(vh[a], wl) + 0.012
		var yb := maxf(vh[b], wl) + 0.012
		var p1 := Vector3(ax - nx * wd, ya, az - nz * wd) * U
		var p2 := Vector3(bx - nx * wd, yb, bz - nz * wd) * U
		var p3 := Vector3(bx + nx * wd, yb, bz + nz * wd) * U
		var p4 := Vector3(ax + nx * wd, ya, az + nz * wd) * U
		pos.append_array([p1, p2, p3, p1, p3, p4])
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = pos
	var m2 := ArrayMesh.new()
	if not pos.is_empty():
		m2.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	rim_line.mesh = m2
	var mat := rim_line.material_override as StandardMaterial3D
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED


## 물: 물 높이보다 낮은 꼭짓점이 있는 세모만 평평한 물로. 판의 물은 칸을 바꿀 때마다, 둘레의 물(얼음)은 처음 한 번
func _build_water(first: bool) -> void:
	var wl_m := wl * U
	if board_water:
		board_water.free()
		board_water = null
	board_water = _water_mesh(in_idx, water_material, "BoardWater")
	if first:
		if ring_water:
			ring_water.free()
			ring_water = null
		var ring := PackedInt32Array()
		# 둘레의 물은 판에 들지 않은 세모와 판 그물의 띠 세모(칸이 아닌 것)
		ring.append_array(out_idx)
		for i in range(in_idx.size(), board_tris.size()):
			ring.append(board_tris[i])
		ring_water = _water_mesh(ring, ice_material if snowy else water_material, "RingWater")
	if board_water:
		board_water.position.y = 0.0
	if ring_water:
		ring_water.position.y = 0.0
	stats["water_level_m"] = wl_m


func _water_mesh(tris: PackedInt32Array, mat: Material, nm: String) -> MeshInstance3D:
	var pos := PackedVector3Array()
	for i in range(0, tris.size(), 3):
		var a := tris[i]
		var b := tris[i + 1]
		var c := tris[i + 2]
		if minf(vh[a], minf(vh[b], vh[c])) < wl + 0.004:
			pos.append(Vector3(vx[a], wl, vz[a]) * U)
			pos.append(Vector3(vx[c], wl, vz[c]) * U)
			pos.append(Vector3(vx[b], wl, vz[b]) * U)
	if pos.is_empty():
		return null
	var nor := PackedVector3Array()
	nor.resize(pos.size())
	nor.fill(Vector3.UP)
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = pos
	arr[Mesh.ARRAY_NORMAL] = nor
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	var mi := MeshInstance3D.new()
	mi.name = nm
	mi.mesh = m
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	return mi


# ---------------------------------------------------------------- 칸 바꾸기

## 칸이 바뀌었을 때: 그 칸에 닿은 꼭짓점만 다시 셈하고 판 그물을 다시 올림. 걸린 시간(ms)을 돌려줌
func update_cells(changed: Dictionary) -> float:
	var t0 := Time.get_ticks_usec()
	var cis := {}
	for k in changed:
		tiles[k] = changed[k]
		var ci := _cell_index(WorldHex.parse(k))
		if ci >= 0:
			cis[ci] = true
	# 닿은 꼭짓점: 바뀐 칸이나 그 이웃 칸을 가진 꼭짓점(논 둑은 이웃 칸에 따라 생기므로)
	var touch := {}
	for ci in cis.keys():
		touch[ci] = true
		for nb in WorldHex.neighbors(cell_keys[ci]):
			var c2 := _cell_index(WorldHex.parse(nb))
			if c2 >= 0:
				touch[c2] = true
	var verts := PackedInt32Array()
	for v in _board_vid:
		if not dyn[v]:
			continue
		for ci in vcells[v]:
			if cis.has(ci):
				verts.append(v)
				break
	_compute_land(false, verts)
	# 법선: 바뀐 꼭짓점과, 그 꼭짓점과 세모를 나눈 꼭짓점
	var nset := {}
	for v in verts:
		for t in _vert_tris.get(v, PackedInt32Array()):
			nset[board_tris[t]] = true
			nset[board_tris[t + 1]] = true
			nset[board_tris[t + 2]] = true
	var nlist := PackedInt32Array(nset.keys())
	_normals_some(nlist)
	_upload_board()
	_build_rim()
	_build_water(false)
	return (Time.get_ticks_usec() - t0) / 1000.0


# ---------------------------------------------------------------- 묻기 (미터)

## 땅의 높이(미터). 웹 판 W3.sample
func height_at(xm: float, zm: float) -> float:
	return sample_u(xm / U, zm / U) * U


## 땅 단위로 높이
func sample_u(x: float, z: float) -> float:
	var af := x / (s * SQ3 / 2.0)
	var bf := z / s - af / 2.0
	var i := floori(af)
	var j := floori(bf)
	if i < -M or j < -M or i >= M or j >= M:
		return OUT_H
	var fa := af - i
	var fb := bf - j
	var q := (j + M) * size + (i + M)
	if fa + fb <= 1.0:
		return hs[q] * (1.0 - fa - fb) + hs[q + 1] * fa + hs[q + size] * fb
	return hs[q + size + 1] * (fa + fb - 1.0) + hs[q + 1] * (1.0 - fb) + hs[q + size] * (1.0 - fa)


func snow_at_u(x: float, z: float) -> float:
	var af := x / (s * SQ3 / 2.0)
	var i := roundi(af)
	var j := roundi(z / s - af / 2.0)
	if i < -M or j < -M or i > M or j > M:
		return 0.0
	return sn_grid[(j + M) * size + (i + M)]


func in_zone_u(x: float, z: float) -> bool:
	var p := WorldHex.at(x, z)
	return WorldHex.dist(p.x, p.y) <= rings
