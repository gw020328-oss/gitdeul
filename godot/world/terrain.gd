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
const SNOW_NONE := -9.0  # 꼭짓점의 눈 값: 눈이 없는 곳(셰이더는 -5 아래를 눈 없음으로 봄)
const OUT_H := TileLooks.OUT_H
const BUND_H := 0.062
const OUT := 2
const RING_SECTORS := 8


var zone_id := "field"
## 이 구역이 땅에 주는 것(world/world_zone.gd). build 에서 정함
var zone: WorldZone
var c_bund := Color("b8a676")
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
# 12월 19일(GD-0 넓은 땅 위의 가꿀 구역)까지 가꾸는 화면은 판을 두툼한 흙 덩어리로 그렸음(흙 단면 Skirt, 바닥 그늘 BaseShadow, 테두리 선 RimLine).
# 이제 가꾸는 화면도 둘레의 땅을 다 그리고, 구역의 테두리와 칸의 금은 땅 셰이더가 그림(tend_land.gdshaderinc). 그래서 그 셋은 짓지 않음
var _board_vid := PackedInt32Array()  # 판 그물의 꼭짓점 차례 -> 전체 꼭짓점
var _board_local := {}  # 전체 꼭짓점 -> 판 그물의 차례
var _vert_tris := {}  # 판 그물 꼭짓점 -> 닿은 세모(board_tris 안의 첫 자리)

var material: ShaderMaterial
## 물 그물이 드는 무리. world.gd 의 set_time 이 이 무리의 재질에 하늘빛과 해를 넣음(구역의 물도 이 무리에 듦)
const WATER_GROUP := "water_surface"

var water_material: ShaderMaterial
var ice_material: ShaderMaterial
var board_mi: MeshInstance3D
var board_water: MeshInstance3D
var ring_water: MeshInstance3D
## 둘레를 몇 방향으로 나누나, 방향마다 가까움과 멂으로 또 나누나(world_tier.gd 의 ring_sectors, ring_split). build 앞에 정함
var ring_sectors := RING_SECTORS
var ring_split := true
var ring_chunks: Array[MeshInstance3D] = []
var ring_near: Array[MeshInstance3D] = []
var stats := {}

# fieldAt 의 결과 (웹 판 FO)
var fo_h := 0.0
var fo_c := Color()
var fo_snow := 0.0
var fo_path := 0.0
var fo_kind := ""
var fo_fk := 0.0  # 숲 밀도(숲 구역)


func _init() -> void:
	material = ShaderMaterial.new()
	material.shader = preload("res://world/terrain.gdshader")
	material.set_shader_parameter("ground_nm", WorldTex.ground_normal())
	material.set_shader_parameter("ground_det", WorldTex.ground_detail())
	water_material = ShaderMaterial.new()
	water_material.shader = preload("res://world/water.gdshader")
	ice_material = ShaderMaterial.new()
	ice_material.shader = water_material.shader
	ice_material.set_shader_parameter("ice", 1.0)
	var nm := WaterTex.normal_map()
	water_material.set_shader_parameter("wave_nm", nm)
	ice_material.set_shader_parameter("wave_nm", nm)


# ---------------------------------------------------------------- 짓기

## 구역의 땅을 처음부터 지음. t는 칸 열쇠에서 칸 id, it는 칸 열쇠에서 아이템 묶음
func build(c: Content, zid: String, t: Dictionary, it: Dictionary, sub_k: int, zn: WorldZone = null) -> void:
	var t0 := Time.get_ticks_usec()
	zone = zn if zn != null else WorldZone.load_zone(zid)
	c_bund = zone.colors()["bund"]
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
	material.shader = zone.terrain_shader()
	var tp := zone.terrain_params(self)
	# 위에서 본 땅(풀 깔개, 부드러운 눈)은 구역이 줄 때만 켬. 구역을 바꿔도 앞 구역의 값이 남지 않게 먼저 끔
	material.set_shader_parameter("thatch", 0.0)
	material.set_shader_parameter("snow_soft", 0.0)
	material.set_shader_parameter("rich_ground", 0.0)
	for k in tp:
		material.set_shader_parameter(k, tp[k])
	if float(tp.get("thatch", 0.0)) > 0.0 or float(tp.get("snow_soft", 0.0)) > 0.0:
		material.set_shader_parameter("straw_tex", WorldTex.straw())
	# 촘촘한 질감(GD-0 rich): 구역이 rich_ground 를 주면 물건과 같은 재질 그림 묶음을 땅에도
	if float(tp.get("rich_ground", 0.0)) > 0.0:
		material.set_shader_parameter("rich_alb", PropLook.RICH_ALB)
		material.set_shader_parameter("rich_nrm", PropLook.RICH_NRM)
	material.set_shader_parameter("water_level", wl * U)
	if snowy:
		material.set_shader_parameter("hash_lut", WorldNoise.hash_lut())
	# 물빛 따위는 구역이 준 것만 넣음(주지 않으면 water.gdshader 의 기본값)
	var wp := zone.water(self)
	water_material.set_shader_parameter("shore_ice", 0.0)
	ice_material.set_shader_parameter("shore_ice", 0.0)
	for k in wp:
		if k != "ring_ice":
			water_material.set_shader_parameter(k, wp[k])
			ice_material.set_shader_parameter(k, wp[k])


func _layout_field(z: Dictionary) -> void:
	zone_r = SQ3 * WorldHex.R * (rings + 0.5)
	field_r = maxf(11.5, zone_r + 7.7)
	r_in = field_r + 1.6
	fade0 = zone_r * 1.15
	fade1 = zone_r * 1.9
	var bt := look(z.base)
	base_h = bt["h"]
	base_c = Color(bt["c"])
	base_snow = bt["snow"]
	zone.layout(self)
	ca = cos(view_a)
	sa = sin(view_a)


## 칸의 생김새(구역의 표)에 높이(Content)를 붙임
func look(tile: String) -> Dictionary:
	return TileLooks.look(content, tile, zone.looks(), zone.fallback_look())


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
		return look("paddy+watergate")
	return look(t)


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
	var hook := zone.has_board_hook()
	var keep_a := zone.keep_alpha()  # 둘레의 알파를 땅 셰이더에 넘기는 구역(숲, 냇가)
	if hook:
		zone.board_begin(self)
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
		if not keep_a:
			c.a = 1.0
		sb /= kk
		pth /= kk
		if bund and kk > 1:
			h = maxf(h, BUND_H)
			c = c_bund
			sb = -0.05
		if hook and dyn[i]:
			var hv := {"h": h, "c": c, "sb": sb}
			zone.board_vertex(self, x, z, hv)
			h = hv["h"]
			c = hv["c"]
			sb = hv["sb"]
		# 눈: 꼭짓점에는 칸의 눈 치우침(sb)만 넣고, 눈 잡음(fbm)과 경계는 셰이더가 화소마다 셈(세모 모양으로 각지지 않게. 그래픽 올리기 8).
		# 눈이 없는 곳은 SNOW_NONE. 빛깔(c)은 눈 없는 흙빛 그대로. 높이와 묻기(snow_at)에는 웹 판과 같은 셈을 씀
		var raw := SNOW_NONE
		var sn := 0.0
		if snowy and h >= wl + 0.014:
			raw = sb
			sn = WorldNoise.sstep(0.5, 0.6, WorldNoise.fbm(x * 0.9 + 3.0, z * 0.9 + 7.0) + sb)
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


# ---------------------------------------------------------------- 둘레의 들 (구역이 줌)

## 판에서 멀어질수록 살짝 오르내림. 판 가까이는 0 (웹 판 und). 구역의 field_at 이 씀
func und(x: float, z: float, r: float) -> float:
	return (WorldNoise.fbm(x * 0.16 + 4.0, z * 0.16 + 9.0) - 0.5) * 0.26 * WorldNoise.sstep(zone_r + 1.2, field_r, r)


## 들 너머 너른 들의 높이(구역의 far_y)
func far_y(x: float, z: float, d: float) -> float:
	return zone.far_y(self, x, z, d)


## 둘레의 들의 한 자리(땅 단위): 높이, 빛깔, 눈, 길인지, 무엇인지. 결과는 fo_ 값들에 (구역의 field_at)
func field_at(x: float, z: float) -> void:
	zone.field_at(self, x, z)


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
	# 둘레를 방향(PC 여덟, 폰 여섯)과 거리(가까움, 멂. 폰은 나누지 않음)로 나눔. 화면 밖의 조각은 그리지 않음
	var lim := pow(fade1 + 0.25, 2)
	var parts: Array[PackedInt32Array] = []
	parts.resize(ring_sectors * 2)
	for i in range(0, out_idx.size(), 3):
		var a := out_idx[i]
		var b := out_idx[i + 1]
		var c := out_idx[i + 2]
		var x := (vx[a] + vx[b] + vx[c]) / 3.0
		var z := (vz[a] + vz[b] + vz[c]) / 3.0
		var sec := int(floorf((atan2(z, x) + PI) / TAU * ring_sectors)) % ring_sectors
		var far := 0 if (x * x + z * z < lim or not ring_split) else 1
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


## 물: 물 높이보다 낮은 꼭짓점이 있는 세모만 평평한 물로. 판의 물은 칸을 바꿀 때마다, 둘레의 물(얼음)은 처음 한 번
func _build_water(first: bool) -> void:
	if zone.replaces_water():
		return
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
		ring_water = _water_mesh(ring, ice_material if bool(zone.water(self).get("ring_ice", snowy)) else water_material, "RingWater")
	if board_water:
		board_water.position.y = 0.0
	if ring_water:
		ring_water.position.y = 0.0
	stats["water_level_m"] = wl_m


func _water_mesh(tris: PackedInt32Array, mat: Material, nm: String) -> MeshInstance3D:
	var pos := PackedVector3Array()
	var uv := PackedVector2Array()
	for i in range(0, tris.size(), 3):
		var a := tris[i]
		var b := tris[i + 1]
		var c := tris[i + 2]
		if minf(vh[a], minf(vh[b], vh[c])) < wl + 0.004:
			pos.append(Vector3(vx[a], wl, vz[a]) * U)
			pos.append(Vector3(vx[c], wl, vz[c]) * U)
			pos.append(Vector3(vx[b], wl, vz[b]) * U)
			# 깊이(미터): 물 셰이더가 얕은 곳과 깊은 곳의 빛깔, 물가의 부드러운 가장자리를 냄. 물 밖 꼭짓점은 음수
			uv.append(Vector2((wl - vh[a]) * U, 0.0))
			uv.append(Vector2((wl - vh[c]) * U, 0.0))
			uv.append(Vector2((wl - vh[b]) * U, 0.0))
	if pos.is_empty():
		return null
	var nor := PackedVector3Array()
	nor.resize(pos.size())
	nor.fill(Vector3.UP)
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = pos
	arr[Mesh.ARRAY_NORMAL] = nor
	arr[Mesh.ARRAY_TEX_UV] = uv
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	var mi := MeshInstance3D.new()
	mi.name = nm
	mi.mesh = m
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.add_to_group(WATER_GROUP)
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
	# 구역의 꼭짓점 다듬기가 이웃 칸까지 미치면(들녘의 둥근 물가) 이웃 칸의 꼭짓점도 다시 셈
	var reach := cis if not (zone.has_board_hook() and zone.board_hook_wide()) else touch
	for v in _board_vid:
		if not dyn[v]:
			continue
		for ci in vcells[v]:
			if reach.has(ci):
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


## 땅 단위 자리의 땅 빛깔(가장 가까운 꼭짓점의 빛깔, sRGB. 알파는 풀이 덮는 정도). 땅 그물 밖이면 base_c.
## 풀 포기가 바닥 빛깔을 이어받게 할 때 씀(Scatter._write, PropLook.GROUND_TINT)
func color_at_u(x: float, z: float) -> Color:
	var af := x / (s * SQ3 / 2.0)
	var i := roundi(af)
	var j := roundi(z / s - af / 2.0)
	if i < -M or j < -M or i > M or j > M:
		return base_c
	var id := _vgrid[(j + M) * size + (i + M)]
	if id < 0 or id >= vcol.size():
		return base_c
	return vcol[id]


func in_zone_u(x: float, z: float) -> bool:
	var p := WorldHex.at(x, z)
	return WorldHex.dist(p.x, p.y) <= rings
