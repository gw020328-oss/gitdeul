class_name Scatter
extends Node3D
## 땅 위에 작은 것과 큰 것을 흩뿌림. 웹 판 world3d.js 의 genCell, genFieldCell, genFieldExtras, buildFar 의 소나무 몫을 옮기고,
## 웹 판의 코드 도형(원뿔, 공) 대신 그림 방향의 물건(assets/props/field/*.glb)을 씀.
##
## - 같은 물건은 MultiMesh 하나로 한 번에 그림. Mobile 렌더러는 저절로 묶어 그리지 않아서 직접 묶음(설계 7장)
## - 판(칸)의 것: 물건마다 MultiMesh 하나. 칸을 바꾸면 그 칸과 이웃 칸의 것만 다시 정하고 버퍼를 다시 씀
## - 둘레의 것: 12m 조각마다 물건마다 하나. 작은 것은 보이는 거리(visibility range)로 멀면 끔. 걷는 화면에서만 보임
## - 흩뿌림 양은 품질 단계의 scatter, 먼 것의 거리는 far(core/quality.gd)
## - 자리는 땅 단위로 정하고 미터로 바꿔 놓음(Terrain.U)

const U := Terrain.U
const CHUNK := 12.0  # 둘레 조각의 한 변(m)
const DIR := "res://assets/props/field/"

## 물건마다: 얼마나 멀리서 끄나(small, mid, big), 그림자를 드리우나
const PROPS := {
	"grass_tuft": {"vis": "small", "shadow": false},
	"stone_small": {"vis": "small", "shadow": false},
	"bush": {"vis": "mid", "shadow": true},
	"reed_clump": {"vis": "mid", "shadow": true},
	"straw_sheaves": {"vis": "mid", "shadow": true},
	"water_gate": {"vis": "mid", "shadow": true},
	"sign_post": {"vis": "mid", "shadow": true},
	"fence": {"vis": "mid", "shadow": true},
	"stone_big": {"vis": "big", "shadow": true},
	"bale_wrap": {"vis": "big", "shadow": true},
	"straw_stack": {"vis": "big", "shadow": true},
	"bare_tree": {"vis": "big", "shadow": true},
	"snow_pine": {"vis": "big", "shadow": true},
	"power_pole": {"vis": "big", "shadow": true},
	"bird_hide": {"vis": "big", "shadow": true},
	"farm_hut": {"vis": "big", "shadow": true},
	"greenhouse": {"vis": "big", "shadow": true},
	"pavilion": {"vis": "big", "shadow": true},
	"sotdae": {"vis": "big", "shadow": true},
	"pine_far": {"vis": "far", "shadow": false},
	"wire": {"vis": "big", "shadow": false},
}

var terrain: Terrain
var density := 1.0
var vis_end := {"small": 36.0, "mid": 70.0, "big": 200.0, "far": 0.0}
var shadows := true
var meshes := {}
var cell_items := {}  # 판의 칸 열쇠 -> [[이름, Transform3D, Color], ...]
var board_mmi := {}  # 이름 -> MultiMeshInstance3D
var board_root: Node3D
var ring_root: Node3D
var far_root: Node3D
## 걸어서 못 지나가는 것: Vector3(x, z, 반지름) 미터. 판의 것은 칸마다, 둘레의 것은 한 목록 (G4가 씀)
var board_solids := {}
var ring_solids: Array[Vector3] = []
## 나무 위에 앉는 자리(웹 판 W3.trees): 칸 열쇠 -> [Vector3 미터]
var perches := {}
var counts := {}


func setup(t: Terrain, q: Dictionary) -> void:
	terrain = t
	density = float(q.get("scatter", 1.0))
	shadows = bool(q.get("shadows", true))
	var far: float = q.get("far", 200.0)
	# 작은 것을 끄는 거리는 먼 것의 거리에 맞춰 줄임 (폰 낮음 60m면 작은 것 18m)
	vis_end = {"small": clampf(far * 0.18, 16.0, 44.0), "mid": clampf(far * 0.38, 30.0, 90.0), "big": far, "far": 0.0}
	for nm in PROPS:
		if nm == "wire":
			continue
		if not meshes.has(nm):
			meshes[nm] = _load_mesh(nm)
	if not meshes.has("wire"):
		var bm := BoxMesh.new()
		bm.size = Vector3(1, 1, 1)
		var wm := StandardMaterial3D.new()
		wm.albedo_color = Color("3d3640")
		wm.roughness = 1.0
		bm.material = wm
		meshes["wire"] = bm


## glb 에서 그물을 꺼내고, 재질을 무광으로(빛을 부드럽게 감싸고 반짝임 없이) 맞춤
func _load_mesh(nm: String) -> Mesh:
	var sc: Node = (load(DIR + nm + ".glb") as PackedScene).instantiate()
	var mi := _find_mesh(sc)
	var m: Mesh = mi.mesh.duplicate() if mi else BoxMesh.new()
	sc.free()
	for s in m.get_surface_count():
		var mat := m.surface_get_material(s) as BaseMaterial3D
		if mat == null:
			continue
		mat = mat.duplicate()
		mat.diffuse_mode = BaseMaterial3D.DIFFUSE_LAMBERT_WRAP
		mat.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
		mat.roughness = 1.0
		m.surface_set_material(s, mat)
	return m


func _find_mesh(n: Node) -> MeshInstance3D:
	if n is MeshInstance3D and (n as MeshInstance3D).mesh:
		return n
	for c in n.get_children():
		var r := _find_mesh(c)
		if r:
			return r
	return null


# ---------------------------------------------------------------- 짓기

func build_all() -> void:
	for c in get_children():
		c.free()
	board_mmi.clear()
	cell_items.clear()
	board_solids.clear()
	ring_solids.clear()
	perches.clear()
	counts.clear()
	board_root = Node3D.new()
	board_root.name = "Board"
	add_child(board_root)
	ring_root = Node3D.new()
	ring_root.name = "Ring"
	add_child(ring_root)
	far_root = Node3D.new()
	far_root.name = "Far"
	add_child(far_root)
	for k in terrain.tiles:
		cell_items[k] = _gen_board_cell(k)
	_fill_board()
	var bag := {}
	for ci in terrain.cells.size():
		if terrain.cell_in[ci] == 0:
			_gen_field_cell(terrain.cell_keys[ci], bag)
	_gen_extras(bag)
	_fill_chunks(bag, ring_root)
	var fb := {}
	_gen_far(fb)
	_fill_chunks(fb, far_root)


## 칸이 바뀌었을 때: 그 칸과 이웃 칸만 다시 정함
func update_board(keys: PackedStringArray) -> void:
	var set := {}
	for k in keys:
		set[k] = true
		for nb in WorldHex.neighbors(k):
			if terrain.tiles.has(nb):
				set[nb] = true
	for k in set:
		cell_items[k] = _gen_board_cell(k)
	_fill_board()


func _put(list: Array, nm: String, x: float, y: float, z: float, yaw: float, sc: Vector3, col := Color(1, 1, 1), tilt := Vector2.ZERO) -> void:
	var b := Basis(Vector3.UP, yaw)
	if tilt != Vector2.ZERO:
		b = b * Basis(Vector3.RIGHT, tilt.x) * Basis(Vector3.FORWARD, tilt.y)
	b = b * Basis.from_scale(sc)
	list.append([nm, Transform3D(b, Vector3(x * U, y * U, z * U)), col])


## 칸 안의 아무 곳 (웹 판 rndIn)
func _rnd_in(key: String, r: WorldNoise.NoiseRng, margin := 0.06) -> Vector2:
	var c := WorldHex.center_k(key)
	var k := 1.0 - margin
	for i in 12:
		var dx := (r.next() * 2.0 - 1.0) * WorldHex.R * 0.866
		var dz := (r.next() * 2.0 - 1.0) * WorldHex.R
		if WorldHex.at_k(c.x + dx / k, c.y + dz / k) == key:
			return Vector2(c.x + dx, c.y + dz)
	return c


func _h(p: Vector2) -> float:
	return terrain.sample_u(p.x, p.y)


## 마른 풀 포기 하나. kind: "dry" 둑과 풀밭, "stub" 논의 그루터기, "marsh" 습지
func _tuft(list: Array, p: Vector2, r: WorldNoise.NoiseRng, kind: String, s := 1.0) -> void:
	var h := _h(p)
	if h < terrain.wl + 0.012:
		return
	var sc: float
	var col: Color
	match kind:
		"stub":
			sc = (0.42 + r.next() * 0.2) * s
			col = Color(1.04 + r.next() * 0.06, 0.94 + r.next() * 0.06, 0.78 + r.next() * 0.06)
		"marsh":
			sc = (0.6 + r.next() * 0.3) * s
			col = Color(0.84 + r.next() * 0.06, 0.88 + r.next() * 0.06, 0.66)
		_:
			sc = (0.6 + r.next() * 0.45) * s
			col = Color(0.96 + r.next() * 0.1, 0.92 + r.next() * 0.08, 0.84 + r.next() * 0.08)
	_put(list, "grass_tuft", p.x, h - 0.004, p.y, r.next() * TAU, Vector3(sc, sc * (0.8 + r.next() * 0.45), sc), col, Vector2((r.next() - 0.5) * 0.25, (r.next() - 0.5) * 0.25))


func _stone(list: Array, p: Vector2, r: WorldNoise.NoiseRng, s := 1.0) -> void:
	var sc := (0.5 + r.next() * 0.9) * s
	var t := 0.9 + r.next() * 0.2
	_put(list, "stone_small", p.x, _h(p) - 0.01, p.y, r.next() * TAU, Vector3(sc, sc * (0.7 + r.next() * 0.5), sc), Color(t, t, t * 1.02))


func _gen_board_cell(key: String) -> Array:
	var list := []
	var tile: String = terrain.tiles.get(key, "grass")
	var look := TileLooks.look(terrain.content, tile)
	var veg: String = look.get("veg", "")
	var r := WorldNoise.NoiseRng.new(WorldNoise.hash_str(key) * 31 + 5)
	var d := density
	var c := WorldHex.center_k(key)
	var solids: Array[Vector3] = []
	var trees: Array[Vector3] = []
	var face := 0.677  # 가꾸는 화면의 처음 카메라 쪽(웹 판 TD.az)을 바라봄
	match veg:
		"stubble":
			for i in roundi(24 * d):
				var p := _rnd_in(key, r)
				if terrain.snow_at_u(p.x, p.y) > 0.55:
					r.next()
					continue
				_tuft(list, p, r, "stub")
			# 볏단 세움: 웹 판의 작은 볏짚 더미 넷을 두 무더기로
			for i in 2:
				var p := _rnd_in(key, r, 0.3)
				_put(list, "straw_sheaves", p.x, maxf(_h(p), terrain.wl) - 0.01, p.y, r.next() * TAU, Vector3.ONE * (0.6 + r.next() * 0.15))
			if terrain.items.has(key) and terrain.items[key].get("watergate", false):
				_put(list, "water_gate", c.x + 0.3, _h(Vector2(c.x + 0.3, c.y)), c.y, PI / 2, Vector3.ONE)
		"grass", "yard":
			for i in roundi((18 if veg == "grass" else 8) * d):
				_tuft(list, _rnd_in(key, r), r, "dry")
			for i in 2:
				if r.next() < 0.6:
					_stone(list, _rnd_in(key, r), r)
			if veg == "grass" and r.next() < 0.35:
				var p := _rnd_in(key, r, 0.2)
				_put(list, "bush", p.x, _h(p) - 0.01, p.y, r.next() * TAU, Vector3.ONE * (0.8 + r.next() * 0.4), Color(1.0, 0.97, 0.94))
		"marsh":
			for i in roundi(12 * d):
				_tuft(list, _rnd_in(key, r), r, "marsh")
			for i in 3:
				var p := _rnd_in(key, r, 0.1)
				_put(list, "reed_clump", p.x, maxf(_h(p), terrain.wl) - 0.02, p.y, r.next() * TAU, Vector3.ONE * (0.6 + r.next() * 0.35))
		"reed":
			for i in roundi(9 * maxf(d, 0.6)):
				var p := _rnd_in(key, r, 0.04)
				_put(list, "reed_clump", p.x, maxf(_h(p), terrain.wl) - 0.02, p.y, r.next() * TAU, Vector3.ONE * (0.75 + r.next() * 0.4), Color(1.0 + r.next() * 0.05, 1.0, 0.95))
		"pine":
			# 웹 판(world3d.js genCell 의 pine)처럼 한 칸에 다섯 그루, 키 1.9~2.8m(땅 단위 0.8 x 0.9~1.3).
			# 칸의 폭이 2.9m라 이보다 크면 가꾸는 화면에서 뒤 칸을 가림. glb(키 6.66m)를 줄이고 옆으로 조금 넓혀 두툼하게
			for i in 5:
				var p := _rnd_in(key, r, 0.22)
				var s := 0.8 * (0.9 + r.next() * 0.4) * U / 6.66
				var h := _h(p)
				_put(list, "snow_pine", p.x, h - 0.01, p.y, r.next() * TAU, Vector3(s * 1.3, s, s * 1.3), Color(0.95 + r.next() * 0.1, 0.95 + r.next() * 0.1, 0.95 + r.next() * 0.1))
				solids.append(Vector3(p.x * U, p.y * U, 0.2))
				trees.append(Vector3(p.x * U, h * U + 6.66 * s * 0.42, p.y * U))
			if r.next() < 0.5:
				var p := _rnd_in(key, r, 0.15)
				_put(list, "bush", p.x, _h(p) - 0.01, p.y, r.next() * TAU, Vector3.ONE * (0.7 + r.next() * 0.3))
			for i in roundi(5 * d):
				_tuft(list, _rnd_in(key, r), r, "dry", 0.9)
	match tile:
		"house":
			_put(list, "farm_hut", c.x, _h(c) - 0.01, c.y, face, Vector3.ONE * 0.8)
			solids.append(Vector3(c.x * U, c.y * U, 1.4))
		"greenhouse":
			_put(list, "greenhouse", c.x, _h(c) - 0.01, c.y, face, Vector3.ONE * 0.9)
			solids.append(Vector3(c.x * U, c.y * U, 1.3))
		"pavilion":
			_put(list, "pavilion", c.x, _h(c) - 0.01, c.y, face, Vector3.ONE * 0.75)
		"path":
			for i in 6:
				_stone(list, _rnd_in(key, r, 0.1), r, 0.6)
	board_solids[key] = solids
	perches[key] = trees
	return list


func _fill_board() -> void:
	var by := {}
	for k in cell_items:
		for it in cell_items[k]:
			if not by.has(it[0]):
				by[it[0]] = []
			by[it[0]].append(it)
	for nm in board_mmi.keys():
		if not by.has(nm):
			board_mmi[nm].multimesh.instance_count = 0
	for nm in by:
		var mmi: MultiMeshInstance3D = board_mmi.get(nm)
		if mmi == null:
			mmi = _new_mmi(nm, "Board_" + nm, false)
			board_root.add_child(mmi)
			board_mmi[nm] = mmi
		_write(mmi.multimesh, by[nm])
	counts["board"] = _count(by)


func _count(by: Dictionary) -> int:
	var c := 0
	for nm in by:
		c += by[nm].size()
	return c


func _new_mmi(nm: String, node_name: String, use_range: bool) -> MultiMeshInstance3D:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = meshes[nm]
	var mmi := MultiMeshInstance3D.new()
	mmi.name = node_name
	mmi.multimesh = mm
	var p: Dictionary = PROPS[nm]
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if (shadows and p["shadow"]) else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if use_range:
		var e: float = vis_end[p["vis"]]
		if e > 0.0:
			mmi.visibility_range_end = e
	return mmi


## [이름, Transform3D, Color] 목록을 MultiMesh 버퍼 하나로 씀 (하나씩 넣는 것보다 훨씬 빠름)
func _write(mm: MultiMesh, list: Array) -> void:
	var buf := PackedFloat32Array()
	buf.resize(list.size() * 16)
	var o := 0
	for it in list:
		var t: Transform3D = it[1]
		var c: Color = it[2]
		var b := t.basis
		buf[o] = b.x.x; buf[o + 1] = b.y.x; buf[o + 2] = b.z.x; buf[o + 3] = t.origin.x
		buf[o + 4] = b.x.y; buf[o + 5] = b.y.y; buf[o + 6] = b.z.y; buf[o + 7] = t.origin.y
		buf[o + 8] = b.x.z; buf[o + 9] = b.y.z; buf[o + 10] = b.z.z; buf[o + 11] = t.origin.z
		buf[o + 12] = c.r; buf[o + 13] = c.g; buf[o + 14] = c.b; buf[o + 15] = c.a
		o += 16
	mm.instance_count = list.size()
	if list.size() > 0:
		mm.buffer = buf


## bag: "이름|조각x|조각z" -> 목록. 조각마다 MultiMesh 하나
func _fill_chunks(bag: Dictionary, parent: Node3D) -> void:
	var total := 0
	for key in bag:
		var parts: PackedStringArray = key.split("|")
		var nm := parts[0]
		var mmi := _new_mmi(nm, "%s_%s_%s" % [nm, parts[1], parts[2]], true)
		parent.add_child(mmi)
		_write(mmi.multimesh, bag[key])
		total += bag[key].size()
	counts[parent.name] = total
	counts[parent.name + "_nodes"] = bag.size()


func _bag_put(bag: Dictionary, nm: String, x: float, y: float, z: float, yaw: float, sc: Vector3, col := Color(1, 1, 1), tilt := Vector2.ZERO) -> void:
	var cx := floori(x * U / CHUNK)
	var cz := floori(z * U / CHUNK)
	var k := "%s|%d|%d" % [nm, cx, cz]
	if not bag.has(k):
		bag[k] = []
	_put(bag[k], nm, x, y, z, yaw, sc, col, tilt)


## 둘레의 들 한 칸 (웹 판 genFieldCell 의 들녘 몫)
func _gen_field_cell(key: String, bag: Dictionary) -> void:
	var c := WorldHex.center_k(key)
	var rc := c.length()
	if rc > terrain.field_r + 1.4:
		return
	var r := WorldNoise.NoiseRng.new(WorldNoise.hash_str(key) * 17 + 3)
	var zr := terrain.zone_r
	var far := rc > terrain.field_r - 0.5
	var dens := density * (1.0 - 0.6 * WorldNoise.sstep(zr + 2.0, terrain.field_r, rc))
	var tmp := []
	for i in roundi(9 * dens):
		var p := _rnd_in(key, r)
		terrain.field_at(p.x, p.y)
		if terrain.fo_kind != "paddy" or terrain.snow_at_u(p.x, p.y) > 0.5:
			continue
		_tuft(tmp, p, r, "stub")
	for i in roundi(6 * dens):
		var p := _rnd_in(key, r)
		terrain.field_at(p.x, p.y)
		if terrain.fo_kind == "bund" or terrain.fo_kind == "plain" or (terrain.fo_kind == "ditch" and r.next() < 0.5):
			_tuft(tmp, p, r, "dry")
	for i in roundi(2 * dens):
		var p := _rnd_in(key, r)
		terrain.field_at(p.x, p.y)
		if terrain.fo_kind == "ditch":
			_put(tmp, "reed_clump", p.x, maxf(_h(p), terrain.wl) - 0.02, p.y, r.next() * TAU, Vector3.ONE * (0.55 + r.next() * 0.3))
	if r.next() < 0.35 * dens:
		var p := _rnd_in(key, r)
		terrain.field_at(p.x, p.y)
		if terrain.fo_kind != "road" and terrain.fo_kind != "flood" and terrain.fo_kind != "ditch":
			_stone(tmp, p, r, 1.2)
	terrain.field_at(c.x, c.y)
	var ck := terrain.fo_kind
	if r.next() < 0.07 and ck == "bund":
		var p := _rnd_in(key, r, 0.2)
		_put(tmp, "bush", p.x, _h(p) - 0.01, p.y, r.next() * TAU, Vector3.ONE * (0.8 + r.next() * 0.5), Color(1.0, 0.96, 0.92))
	var near_hide := false
	for hd in terrain.hides:
		if hd.distance_to(c) < 1.6:
			near_hide = true
	# 곤포 사일리지 무더기 (실제 지름 1.2m)
	# 둑길에서 1.2(땅 단위) 안쪽에는 두지 않음: 길을 걷는 눈앞을 가리지 않게
	var cu := c.x * terrain.ca + c.y * terrain.sa
	var cv := -c.x * terrain.sa + c.y * terrain.ca
	var road_d := minf(absf(cv - terrain.road_v(cu)), absf(cu - terrain.road_u(cv)))
	var off_road := road_d > 1.6
	if not far and not near_hide and off_road and rc > zr + 1.5 and ck == "paddy" and r.next() < 0.035:
		for i in 3 + int(r.next() * 3):
			var p := Vector2(c.x + (r.next() - 0.5) * 0.7, c.y + (r.next() - 0.5) * 0.7)
			terrain.field_at(p.x, p.y)
			if terrain.fo_kind != "paddy":
				continue
			var yaw := r.next() * TAU
			_put(tmp, "bale_wrap", p.x, _h(p) - 0.005, p.y, yaw, Vector3.ONE, Color(1, 1, 1), Vector2(PI / 2 if r.next() < 0.5 else 0.0, 0))
			ring_solids.append(Vector3(p.x * U, p.y * U, 0.7))
	# 볏짚 낟가리: 논 가운데 드문드문
	if not far and not near_hide and off_road and rc > zr + 1.8 and ck == "paddy" and r.next() < 0.02:
		var p := _rnd_in(key, r, 0.3)
		_put(tmp, "straw_stack", p.x, _h(p) - 0.01, p.y, r.next() * TAU, Vector3.ONE * (0.85 + r.next() * 0.2))
		ring_solids.append(Vector3(p.x * U, p.y * U, 0.9))
	# 논둑의 겨울나무
	if rc > zr + 2.2 and r.next() < 0.035 and road_d > 1.0:
		var p := _rnd_in(key, r, 0.25)
		terrain.field_at(p.x, p.y)
		if terrain.fo_kind == "bund" or terrain.fo_kind == "paddy":
			var s := 0.85 + r.next() * 0.35
			_put(tmp, "bare_tree", p.x, _h(p) - 0.01, p.y, r.next() * TAU, Vector3.ONE * s)
			ring_solids.append(Vector3(p.x * U, p.y * U, 0.22 * s))
			if not perches.has(key):
				perches[key] = []
			perches[key].append(Vector3(p.x * U, (_h(p) + 1.6) * U, p.y * U))
	for it in tmp:
		var t: Transform3D = it[1]
		var cx := floori(t.origin.x / CHUNK)
		var cz := floori(t.origin.z / CHUNK)
		var k := "%s|%d|%d" % [it[0], cx, cz]
		if not bag.has(k):
			bag[k] = []
		bag[k].append(it)


func _uv(u: float, v: float) -> Vector2:
	return Vector2(u * terrain.ca - v * terrain.sa, u * terrain.sa + v * terrain.ca)


## 둘레의 큰 것: 전봇대와 전깃줄, 먼 마을, 탐조대, 솟대와 푯말, 울타리 (웹 판 genFieldExtras)
func _gen_extras(bag: Dictionary) -> void:
	var t := terrain
	var zr := t.zone_r
	var poles: Array = []
	var u := -t.field_r
	while u <= t.field_r:
		var p := _uv(u, t.road_v(u) + 0.78)
		var rr := p.length()
		poles.append(null if (rr > t.field_r + 0.4 or rr < zr + 0.8) else p)
		u += 4.6
	var ry := t.view_a
	for i in poles.size():
		var p = poles[i]
		if p == null:
			continue
		var pp: Vector2 = p
		var h := _h(pp) - 0.01
		_bag_put(bag, "power_pole", pp.x, h, pp.y, -ry, Vector3.ONE)
		ring_solids.append(Vector3(pp.x * U, pp.y * U, 0.2))
		if i + 1 < poles.size() and poles[i + 1] != null:
			var q: Vector2 = poles[i + 1]
			var hq := _h(q) - 0.01
			var a := Vector3(pp.x * U, h * U + 7.4, pp.y * U)
			var b := Vector3(q.x * U, hq * U + 7.4, q.y * U)
			var side := Vector3(cos(ry + PI / 2), 0, sin(ry + PI / 2))
			for off in [-0.55, 0.55]:
				var m: Vector3 = (a + b) / 2.0 + side * off - Vector3(0, 0.25, 0)
				var l := a.distance_to(b)
				var yaw := atan2(b.x - a.x, b.z - a.z)
				var bs := Basis(Vector3.UP, yaw) * Basis.from_scale(Vector3(0.025, 0.025, l))
				var k := "wire|%d|%d" % [floori(m.x / CHUNK), floori(m.z / CHUNK)]
				if not bag.has(k):
					bag[k] = []
				bag[k].append(["wire", Transform3D(bs, m), Color(1, 1, 1)])
	# 먼 마을: 판을 바라보는 쪽 들 끝에 농막과 비닐하우스 몇 채
	var rr2 := WorldNoise.NoiseRng.new(77 + 5)
	var va := t.view_a + 0.5
	var vr := t.field_r - 1.4
	for i in 5:
		var a := va + (rr2.next() - 0.5) * 0.3
		var d := vr + (rr2.next() - 0.5) * 1.2
		var x := cos(a) * d
		var z := sin(a) * d
		t.field_at(x, z)
		if t.fo_kind == "road" or t.fo_kind == "ditch" or t.fo_h < terrain.wl + 0.02:
			continue
		var nm := "farm_hut" if i % 2 == 0 else "greenhouse"
		_bag_put(bag, nm, x, _h(Vector2(x, z)) - 0.02, z, atan2(-x, -z) + (rr2.next() - 0.5) * 0.4, Vector3.ONE * 0.9)
		ring_solids.append(Vector3(x * U, z * U, 1.8))
	# 탐조대: 판을 바라보게 길가에
	for hd in t.hides:
		_bag_put(bag, "bird_hide", hd.x, _h(hd) - 0.005, hd.y, atan2(-hd.x, -hd.y), Vector3.ONE)
	# 판으로 들어오는 둑길 어귀에 솟대와 푯말, 길을 따라 울타리 몇 칸
	var ent := _uv(zr + 0.9, t.road_v(zr + 0.9) - 0.45)
	_bag_put(bag, "sotdae", ent.x, _h(ent) - 0.01, ent.y, -ry + PI / 2, Vector3.ONE)
	var sg := _uv(zr + 1.3, t.road_v(zr + 1.3) + 0.42)
	_bag_put(bag, "sign_post", sg.x, _h(sg) - 0.01, sg.y, -ry - PI / 2, Vector3.ONE)
	for i in 5:
		var uu := zr + 3.2 + i * 0.74
		var f := _uv(uu, t.road_v(uu) - 0.5)
		var f2 := _uv(uu + 0.74, t.road_v(uu + 0.74) - 0.5)
		_bag_put(bag, "fence", f.x, _h(f) - 0.01, f.y, atan2(f2.x - f.x, f2.y - f.y) + PI / 2, Vector3.ONE)
	# 길가의 볏단 몇 무더기
	var rs := WorldNoise.NoiseRng.new(4242)
	for i in 6:
		var uu := zr + 5.5 + rs.next() * (t.field_r - zr - 6.0)
		var p := _uv(uu, t.road_v(uu) + (1.15 if rs.next() < 0.5 else -1.15) + (rs.next() - 0.5) * 0.3)
		t.field_at(p.x, p.y)
		if t.fo_kind == "ditch" or t.fo_kind == "flood":
			continue
		_bag_put(bag, "straw_sheaves", p.x, _h(p) - 0.01, p.y, rs.next() * TAU, Vector3.ONE * (0.8 + rs.next() * 0.3))


## 들 너머의 먼 숲 (웹 판 buildFar 의 소나무 몫). 덩어리로 모이게 각도에 잡음을 씀
func _gen_far(bag: Dictionary) -> void:
	var t := terrain
	var r := WorldNoise.NoiseRng.new(123)
	var n := roundi(lerpf(60.0, 220.0, clampf(density, 0.0, 1.0)))
	var placed := 0
	var tries := 0
	while placed < n and tries < n * 8:
		tries += 1
		var a := r.next() * TAU
		var grove := WorldNoise.fbm(cos(a) * 2.2 + 5.0, sin(a) * 2.2 + 1.0)
		if r.next() > WorldNoise.sstep(0.35, 0.6, grove):
			continue
		var d := t.r_in + 4.0 + pow(r.next(), 0.8) * 26.0  # 들 바로 뒤에 벽처럼 서지 않게 멀리 흩음
		var x := cos(a) * d
		var z := sin(a) * d
		var s := 0.8 + r.next() * 0.6
		var y := t.far_y(x, z, d) - 0.01
		var tone := 0.9 + r.next() * 0.2
		_bag_put(bag, "pine_far", x, y, z, r.next() * TAU, Vector3(s, s * (0.9 + r.next() * 0.3), s), Color(tone, tone, tone))
		placed += 1
	# 멀리 잎 진 나무 몇 그루
	for i in roundi(18 * density):
		var a := r.next() * TAU
		var d := t.r_in + 0.5 + r.next() * 6.0
		var x := cos(a) * d
		var z := sin(a) * d
		_bag_put(bag, "bare_tree", x, t.far_y(x, z, d) - 0.01, z, r.next() * TAU, Vector3.ONE * (0.9 + r.next() * 0.5))
