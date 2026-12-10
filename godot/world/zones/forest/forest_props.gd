class_name ForestProps
extends RefCounted
## 숲 물건의 대역. 그림 방향 세션의 글(`assets/props/forest/<이름>.glb`)이 나오기 전까지 코드로 지은 둥근 덩이를 씀.
## 글이 있으면 그것을 먼저 씀(get_mesh). 물건 하나는 면 하나, 재질 하나(꼭짓점 빛깔)라서 한 물건이 그리기 한 번.
## 빛깔은 docs/그림_방향.md 여름 숲 빛깔표: 잎 4F8A4A, 짙은 잎 2F5E3F, 이끼 8AAE58, 바위 8F8C86, 나무껍질 6C5548. 무광.
## 단위는 미터. 모양은 덩어리지고 둥글게(깃 없음, 잔무늬 없음).

const DIR := "res://assets/props/forest/"

const BARK := Color("6c5548")
const BARK_DARK := Color("54423a")
const LEAF := Color("4f8a4a")
const LEAF_LIGHT := Color("66a152")
const LEAF_DARK := Color("2f5e3f")
const MOSS := Color("8aae58")
const ROCK := Color("8f8c86")
const WOOD := Color("b7956a")

## 이름 -> 설명. tris 는 시험이 지키는 예산(그림 방향 문서의 표와 계획.md 3장)
const SPECS := {
	"oak_near": {"tris": 400, "height": 8.0},
	"oak_mid": {"tris": 100, "height": 8.0},
	"oak_board": {"tris": 250, "height": 3.0},
	"fir_near": {"tris": 500, "height": 10.0},
	"fir_mid": {"tris": 120, "height": 10.0},
	"fir_board": {"tris": 300, "height": 2.7},
	"fern": {"tris": 160, "height": 0.5},
	"shrub_green": {"tris": 500, "height": 1.0},
	"stump": {"tris": 100, "height": 0.4},
	"log_pile": {"tris": 200, "height": 0.8},
	"nest_box": {"tris": 100, "height": 0.35},
	"path_block": {"tris": 150, "height": 0.9},
	"tree_hide": {"tris": 400, "height": 3.0},
}

static var _cache := {}
static var _mat: StandardMaterial3D = null


static func names() -> Array:
	return SPECS.keys()


## 재질 하나(꼭짓점 빛깔, 무광, 빛을 부드럽게 감쌈)
static func material() -> StandardMaterial3D:
	if _mat == null:
		_mat = StandardMaterial3D.new()
		_mat.vertex_color_use_as_albedo = true
		_mat.vertex_color_is_srgb = true
		_mat.roughness = 1.0
		_mat.diffuse_mode = BaseMaterial3D.DIFFUSE_LAMBERT_WRAP
		_mat.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
		_mat.cull_mode = BaseMaterial3D.CULL_DISABLED  # 대역은 감는 방향을 따지지 않고 양면으로 그림
	return _mat


## 이름의 물건. glb 가 있으면 그것(재질은 무광으로), 없으면 대역
static func get_mesh(nm: String) -> Mesh:
	if _cache.has(nm):
		return _cache[nm]
	var m: Mesh = null
	var path := DIR + nm + ".glb"
	if ResourceLoader.exists(path):
		m = _from_glb(path)
	if m == null:
		m = build(nm)
	_cache[nm] = m
	return m


static func is_stand_in(nm: String) -> bool:
	return not ResourceLoader.exists(DIR + nm + ".glb")


static func _from_glb(path: String) -> Mesh:
	var ps := load(path) as PackedScene
	if ps == null:
		return null
	var sc: Node = ps.instantiate()
	var mi := _find_mesh(sc)
	var m: Mesh = mi.mesh.duplicate() if mi else null
	sc.free()
	if m == null:
		return null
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


static func _find_mesh(n: Node) -> MeshInstance3D:
	if n is MeshInstance3D and (n as MeshInstance3D).mesh:
		return n
	for c in n.get_children():
		var r := _find_mesh(c)
		if r:
			return r
	return null


## 대역을 지음
static func build(nm: String) -> ArrayMesh:
	var b := Bag.new()
	match nm:
		"oak_near":
			_oak(b, 1.0, 3, 5, 8)
		"oak_mid":
			_oak(b, 1.0, 1, 4, 7)
		"oak_board":
			_oak(b, 0.3, 3, 5, 8)
		"fir_near":
			_fir(b, 1.0, 5, 9)
		"fir_mid":
			_fir(b, 1.0, 3, 6)
		"fir_board":
			_fir(b, 0.27, 4, 8)
		"fern":
			_fern(b)
		"shrub_green":
			_shrub(b)
		"stump":
			_stump(b)
		"log_pile":
			_logs(b)
		"nest_box":
			_nest_box(b)
		"path_block":
			_path_block(b)
		"tree_hide":
			_tree_hide(b)
		_:
			b.sphere(Vector3(0, 0.5, 0), Vector3(0.5, 0.5, 0.5), 4, 6, LEAF)
	var m := b.to_mesh()
	m.surface_set_material(0, material())
	return m


static func triangles(m: Mesh) -> int:
	var t := 0
	for s in m.get_surface_count():
		var arr := m.surface_get_arrays(s)
		var idx = arr[Mesh.ARRAY_INDEX]
		t += (idx.size() if idx != null else (arr[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()) / 3
	return t


# ---------------------------------------------------------------- 물건들

static func _tone(c: Color, k: float) -> Color:
	return Color(clampf(c.r * k, 0, 1), clampf(c.g * k, 0, 1), clampf(c.b * k, 0, 1))


## 활엽 큰 나무: 줄기, 둥근 잎 덩이(밑은 어둡고 위는 밝음), 낮은 가지 하나(+x 쪽, 앉을 자리)
static func _oak(b: Bag, k: float, crowns: int, rings: int, segs: int) -> void:
	b.cyl(Vector3(0, -0.15 * k, 0), Vector3(0.05 * k, 3.6 * k, 0), 0.34 * k, 0.2 * k, 6, BARK, true)
	if crowns >= 3:
		b.cyl(Vector3(0.1 * k, 1.9 * k, 0), Vector3(1.0 * k, 2.15 * k, 0), 0.09 * k, 0.07 * k, 5, BARK_DARK, true)
	b.sphere(Vector3(0, 5.6 * k, 0), Vector3(2.7, 2.35, 2.7) * k, rings, segs, LEAF)
	if crowns >= 2:
		b.sphere(Vector3(1.55 * k, 4.5 * k, 0.6 * k), Vector3(1.95, 1.7, 1.95) * k, rings, segs, _tone(LEAF, 0.86))
		b.sphere(Vector3(-1.4 * k, 4.95 * k, -0.8 * k), Vector3(2.0, 1.8, 2.0) * k, rings, segs, LEAF_LIGHT)


## 여름 침엽수: 층진 짙은 잎(눈 없음)
static func _fir(b: Bag, k: float, tiers: int, segs: int) -> void:
	b.cyl(Vector3(0, -0.15 * k, 0), Vector3(0, 2.2 * k, 0), 0.3 * k, 0.15 * k, 6, BARK, true)
	for i in tiers:
		var f := float(i) / maxf(tiers - 1, 1)
		var y := (1.5 + f * 5.2) * k
		var r := (2.5 - f * 1.55) * k
		var h := (3.2 - f * 0.9) * k
		b.cone(Vector3(0, y, 0), r, h, segs, _tone(LEAF_DARK, 0.9 + f * 0.25))


static func _fern(b: Bag) -> void:
	for i in 6:
		var a := float(i) / 6.0 * TAU + 0.3
		var d := Vector3(cos(a), 0.0, sin(a))
		b.cyl(Vector3.ZERO, d * 0.28 + Vector3(0, 0.42, 0), 0.04, 0.01, 4, _tone(MOSS, 0.85 + 0.08 * (i % 3)), false)
		b.cyl(d * 0.28 + Vector3(0, 0.42, 0), d * 0.5 + Vector3(0, 0.28, 0), 0.03, 0.005, 4, _tone(MOSS, 0.95), false)


static func _shrub(b: Bag) -> void:
	b.sphere(Vector3(0, 0.45, 0), Vector3(0.65, 0.45, 0.65), 5, 9, _tone(LEAF, 0.9))
	b.sphere(Vector3(0.45, 0.35, 0.2), Vector3(0.4, 0.33, 0.4), 4, 7, LEAF_LIGHT)
	b.sphere(Vector3(-0.35, 0.3, -0.3), Vector3(0.38, 0.3, 0.38), 4, 7, _tone(LEAF, 0.8))


static func _stump(b: Bag) -> void:
	b.cyl(Vector3(0, -0.05, 0), Vector3(0, 0.38, 0), 0.32, 0.27, 7, BARK, true)
	b.disc(Vector3(0, 0.381, 0), 0.27, 7, WOOD)


static func _logs(b: Bag) -> void:
	for p in [[Vector3(-0.8, 0.2, -0.3), Vector3(0.8, 0.2, -0.3)], [Vector3(-0.8, 0.2, 0.3), Vector3(0.8, 0.2, 0.3)], [Vector3(-0.8, 0.55, 0.0), Vector3(0.8, 0.55, 0.0)]]:
		b.cyl(p[0], p[1], 0.2, 0.2, 6, BARK, true)
		b.disc(p[1] + Vector3(0.001, 0, 0), 0.19, 6, WOOD, Vector3.RIGHT)


static func _nest_box(b: Bag) -> void:
	b.box(Vector3(0, 0.17, 0), Vector3(0.28, 0.34, 0.24), WOOD)
	b.box(Vector3(0, 0.37, 0), Vector3(0.36, 0.06, 0.32), BARK_DARK)


static func _path_block(b: Bag) -> void:
	b.cyl(Vector3(-0.8, 0.28, 0), Vector3(0.8, 0.28, 0), 0.14, 0.14, 6, BARK, true)
	b.cyl(Vector3(-0.7, -0.05, 0), Vector3(-0.7, 0.8, 0), 0.06, 0.05, 5, WOOD, true)
	b.cyl(Vector3(0.7, -0.05, 0), Vector3(0.7, 0.8, 0), 0.06, 0.05, 5, WOOD, true)
	b.cyl(Vector3(-0.7, 0.72, 0), Vector3(0.7, 0.72, 0), 0.025, 0.025, 4, Color("d9c9a4"), false)


## 나무 위 관찰대: 굵은 다리 넷 위의 마루(윗면 DECK_TOP m, 반폭 DECK_HALF m), 앞과 옆의 낮은 난간, 뒤(-z)의 사다리.
## 앞(+z)이 판 쪽. 걷는 화면은 마루 윗면만큼 눈을 올림(walk_walls.gd 의 FLOORS)
const DECK_TOP := 1.9
const DECK_HALF := 1.05


static func _tree_hide(b: Bag) -> void:
	var t := DECK_TOP
	var h := DECK_HALF
	for sx in [-0.9, 0.9]:
		for sz in [-0.9, 0.9]:
			b.cyl(Vector3(sx, -0.1, sz), Vector3(sx * 0.97, t - 0.12, sz * 0.97), 0.1, 0.085, 6, BARK, false)
	b.box(Vector3(0, t - 0.08, 0), Vector3(h * 2.0, 0.16, h * 2.0), WOOD)
	b.box(Vector3(0, t - 0.2, 0), Vector3(h * 2.0 - 0.1, 0.08, 0.16), BARK_DARK)
	# 난간: 앞과 양옆. 굵은 가로대 하나와 모서리 기둥
	for c in [Vector3(-h + 0.06, 0, h - 0.06), Vector3(h - 0.06, 0, h - 0.06), Vector3(-h + 0.06, 0, -h + 0.06), Vector3(h - 0.06, 0, -h + 0.06)]:
		b.cyl(c + Vector3(0, t, 0), c + Vector3(0, t + 0.85, 0), 0.06, 0.055, 5, BARK, true)
	b.cyl(Vector3(-h + 0.06, t + 0.8, h - 0.06), Vector3(h - 0.06, t + 0.8, h - 0.06), 0.05, 0.05, 5, WOOD, false)
	b.cyl(Vector3(-h + 0.06, t + 0.8, -h + 0.06), Vector3(-h + 0.06, t + 0.8, h - 0.06), 0.05, 0.05, 5, WOOD, false)
	b.cyl(Vector3(h - 0.06, t + 0.8, -h + 0.06), Vector3(h - 0.06, t + 0.8, h - 0.06), 0.05, 0.05, 5, WOOD, false)
	# 사다리(뒤)
	for sx in [-0.28, 0.28]:
		b.cyl(Vector3(sx, -0.05, -h - 0.45), Vector3(sx, t + 0.05, -h - 0.02), 0.04, 0.04, 4, WOOD, false)
	for i in 4:
		var k := (i + 1) / 5.0
		var z := lerpf(-h - 0.45, -h - 0.02, k)
		b.cyl(Vector3(-0.28, t * k, z), Vector3(0.28, t * k, z), 0.03, 0.03, 4, WOOD, false)


# ---------------------------------------------------------------- 그물 짓기

class Bag:
	var pos := PackedVector3Array()
	var nor := PackedVector3Array()
	var col := PackedColorArray()
	var idx := PackedInt32Array()

	func _v(p: Vector3, n: Vector3, c: Color) -> int:
		pos.append(p)
		nor.append(n)
		col.append(c)
		return pos.size() - 1

	## 납작하게 눌린 공(rings 줄 x segs 쪽). 꼭짓점 빛깔은 아래를 조금 어둡게
	func sphere(center: Vector3, radii: Vector3, rings: int, segs: int, c: Color) -> void:
		var base := pos.size()
		for i in range(rings + 1):
			var th := PI * float(i) / rings
			for j in range(segs):
				var ph := TAU * float(j) / segs
				var n := Vector3(sin(th) * cos(ph), cos(th), sin(th) * sin(ph))
				var shade := 0.82 + 0.18 * (n.y * 0.5 + 0.5)
				_v(center + n * radii, (n / radii).normalized(), Color(c.r * shade, c.g * shade, c.b * shade))
		for i in rings:
			for j in segs:
				var a := base + i * segs + j
				var b2 := base + i * segs + (j + 1) % segs
				var c2 := base + (i + 1) * segs + j
				var d := base + (i + 1) * segs + (j + 1) % segs
				if i > 0:
					idx.append_array([a, c2, b2])
				if i < rings - 1:
					idx.append_array([b2, c2, d])

	## a 에서 b 까지의 원기둥(r0 에서 r1). cap 이 참이면 위를 막음
	func cyl(a: Vector3, b: Vector3, r0: float, r1: float, segs: int, c: Color, cap: bool) -> void:
		var ax := (b - a).normalized()
		var side := ax.cross(Vector3.UP if absf(ax.y) < 0.95 else Vector3.RIGHT).normalized()
		var up := ax.cross(side)
		var base := pos.size()
		for j in segs:
			var ph := TAU * float(j) / segs
			var dir := side * cos(ph) + up * sin(ph)
			_v(a + dir * r0, dir, _dark(c, 0.88))
			_v(b + dir * r1, dir, c)
		for j in segs:
			var i0 := base + j * 2
			var i1 := base + ((j + 1) % segs) * 2
			idx.append_array([i0, i0 + 1, i1, i1, i0 + 1, i1 + 1])
		if cap:
			var top := _v(b, ax, c)
			for j in segs:
				var i0 := base + j * 2 + 1
				var i1 := base + ((j + 1) % segs) * 2 + 1
				idx.append_array([top, i1, i0])

	## 바닥 반지름 r, 높이 h 의 원뿔(밑은 막지 않음)
	func cone(base_c: Vector3, r: float, h: float, segs: int, c: Color) -> void:
		var tip := _v(base_c + Vector3(0, h, 0), Vector3.UP, c)
		var ring := pos.size()
		for j in segs:
			var ph := TAU * float(j) / segs
			var dir := Vector3(cos(ph), 0.0, sin(ph))
			_v(base_c + dir * r, (dir + Vector3(0, r / h, 0)).normalized(), _dark(c, 0.82))
		for j in segs:
			idx.append_array([tip, ring + (j + 1) % segs, ring + j])
		var bc := _v(base_c, Vector3.DOWN, _dark(c, 0.7))
		for j in segs:
			idx.append_array([bc, ring + j, ring + (j + 1) % segs])

	func disc(center: Vector3, r: float, segs: int, c: Color, normal := Vector3.UP) -> void:
		var side := normal.cross(Vector3.UP if absf(normal.y) < 0.95 else Vector3.RIGHT).normalized()
		var up := normal.cross(side)
		var mid := _v(center, normal, c)
		var ring := pos.size()
		for j in segs:
			var ph := TAU * float(j) / segs
			_v(center + (side * cos(ph) + up * sin(ph)) * r, normal, c)
		for j in segs:
			idx.append_array([mid, ring + (j + 1) % segs, ring + j] if normal.y >= 0.0 else [mid, ring + j, ring + (j + 1) % segs])

	func box(center: Vector3, size: Vector3, c: Color) -> void:
		var h := size * 0.5
		var faces := [
			[Vector3.UP, Vector3(-h.x, h.y, -h.z), Vector3(h.x, h.y, -h.z), Vector3(h.x, h.y, h.z), Vector3(-h.x, h.y, h.z), 1.0],
			[Vector3.DOWN, Vector3(-h.x, -h.y, h.z), Vector3(h.x, -h.y, h.z), Vector3(h.x, -h.y, -h.z), Vector3(-h.x, -h.y, -h.z), 0.7],
			[Vector3.RIGHT, Vector3(h.x, -h.y, h.z), Vector3(h.x, h.y, h.z), Vector3(h.x, h.y, -h.z), Vector3(h.x, -h.y, -h.z), 0.9],
			[Vector3.LEFT, Vector3(-h.x, -h.y, -h.z), Vector3(-h.x, h.y, -h.z), Vector3(-h.x, h.y, h.z), Vector3(-h.x, -h.y, h.z), 0.9],
			[Vector3.BACK, Vector3(-h.x, -h.y, h.z), Vector3(-h.x, h.y, h.z), Vector3(h.x, h.y, h.z), Vector3(h.x, -h.y, h.z), 0.85],
			[Vector3.FORWARD, Vector3(h.x, -h.y, -h.z), Vector3(h.x, h.y, -h.z), Vector3(-h.x, h.y, -h.z), Vector3(-h.x, -h.y, -h.z), 0.85],
		]
		for f in faces:
			var cc := _dark(c, f[5])
			var i0 := _v(center + f[1], f[0], cc)
			var i1 := _v(center + f[2], f[0], cc)
			var i2 := _v(center + f[3], f[0], cc)
			var i3 := _v(center + f[4], f[0], cc)
			idx.append_array([i0, i1, i2, i0, i2, i3])

	static func _dark(c: Color, k: float) -> Color:
		return Color(c.r * k, c.g * k, c.b * k, c.a)

	func to_mesh() -> ArrayMesh:
		var arr := []
		arr.resize(Mesh.ARRAY_MAX)
		arr[Mesh.ARRAY_VERTEX] = pos
		arr[Mesh.ARRAY_NORMAL] = nor
		arr[Mesh.ARRAY_COLOR] = col
		arr[Mesh.ARRAY_INDEX] = idx
		var m := ArrayMesh.new()
		m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
		return m
