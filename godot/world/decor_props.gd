class_name DecorProps
extends Node3D
## 구역마다 놓는 것(data/zone_decor.json)과 완성의 솟대를 코드로 빚어 땅 위에 세움. 가꾸는 화면과 걷는 화면이 같은 땅을 봄.
## 생김새는 작업_설명서/구역_꾸미기와_돈_설계.md 3장, 5장의 꼴과 빛깔에서 출발하되, 폰의 가꾸는 화면에서 한눈에 보이게 BOOST 배로 키움(칸을 넘지 않게).
## 치수는 땅 단위(칸의 반지름 0.62)로 적고 Terrain.U(2.7m)를 곱함. 둥글고 통통한 무광.
## 칸이 바뀌면(Bus.land) 그 구역의 것을 모두 다시 지음(많아야 수십 개라 가벼움).

const BOOST := 1.45
const C_WOOD := Color("7a5a3a")
const C_WOOD_LIGHT := Color("a07850")
const C_ISLE := Color("6f8a44")
const C_REED := Color("d6b56a")
const C_FENCE := Color("9a7448")
const C_STRAW := Color("e0b85a")
const C_STRAW_DARK := Color("b98f3c")
const C_BENCH := Color("8f6440")
const C_STONE := Color("8e8a82")
const C_BIRD := Color("c9a57a")
const C_GRAVEL := Color("d6cdbb")
const C_GRAVEL_DARK := Color("a89f90")
const C_ROCK := Color("8e8a82")
const C_BOX := Color("b0763f")
const C_HOLE := Color("3a332c")
const C_PLATFORM := Color("c08d58")
const C_MARK := Color("b5b0a6")
const C_SNAG := Color("d2c7b3")
const C_SHELTER := Color("7d6249")
const C_ROOF := Color("a5764a")
const C_SALT := Color("efe9dd")
const C_SHRUB := Color("5e7a3e")
const C_SHRUB_LIGHT := Color("7c9a4e")
const C_BERRY := Color("c4523a")
const C_LOG_TOP := Color("d3a66e")
const C_SIGN := Color("a87b4e")
const C_SEALROCK := Color("57534f")
const C_SEALROCK_TOP := Color("7b756d")
const C_ROOST := Color("d8c59a")
const C_ROOST_TOP := Color("cdb684")
const C_SPOONISLE := Color("8c8a5a")
const C_BOAT := Color("8b4f32")
const C_BOAT_IN := Color("d2ab7c")
const C_NET := Color("4f6f7c")
const C_FLOAT := Color("d9763c")

## 가꾸는 화면의 카메라 쪽(땅 위의 방향). 구멍이나 판이 있는 앞면을 이쪽으로 돌리고, 나무가 많은 칸에서는 이쪽으로 당겨 놓음
const FRONT := 0.675
const PULL := 0.2
const SOTDAE_CLEAR := 0.75
## 집이나 물이 가운데를 차지한 칸: 앞쪽 가장자리에 작게 놓음
const EDGE_TILES := ["village", "farm", "valley"]
const EDGE_PULL := 0.3
const EDGE_SCALE := 0.7
## 앞면이 있는 것(카메라 쪽을 봄). 나머지는 칸마다 아무 쪽
const FACING := ["duckbox", "stonemark", "platform", "snag", "goralshelter", "shrubs", "logbench", "woodmark", "boat", "netrack"]

var world: Node
var _mats := {}


func setup(w: Node) -> void:
	world = w
	rebuild()


func rebuild() -> void:
	for c in get_children():
		remove_child(c)
		c.queue_free()
	if world == null or world.terrain == null:
		return
	var zid: String = world.zone_id
	var st: Dictionary = Game.state.get("z", {}).get(zid, {}) if Game.state.has("z") else {}
	var zc = world.content().zone(zid)
	if zc == null:
		return
	var by: Dictionary = zc.get("decorBy", {})
	var dec: Dictionary = st.get("decor", {})
	for k in dec:
		if by.has(dec[k]):
			var n := make(str(dec[k]), _depth(spot(by[dec[k]], k, str(st.tiles.get(k, "")))))
			if n != null:
				n.name = "Decor_" + str(dec[k]) + "_" + k.replace(",", "_").replace("-", "m")
				_place(n, k, str(dec[k]), by[dec[k]], str(st.tiles.get(k, "")))
	if Num.truthy(st.get("done")):
		var at := sotdae_spot(st)
		if at.size() == 2:
			var s := make("sotdae")
			s.name = "Sotdae"
			add_child(s)
			var p: Vector2 = at[0]
			s.position = Vector3(p.x, world.height_at(p.x, p.y) - 0.02, p.y)
			s.rotation.y = at[1]
			s.scale = Vector3.ONE * 0.7  # 집보다 너무 높지 않게


## 그 칸에서 설 자리(미터, xz). 나무가 많은 칸은 카메라 쪽으로 조금 당기고, 집이나 물이 있는 칸은 가장자리
static func spot(def: Dictionary, k: String, tile_id: String) -> Vector2:
	var c := WorldHex.center_k(k)
	var dir := Vector2(sin(FRONT), cos(FRONT))
	if def.kind == "decor" and tile_id in EDGE_TILES:
		c += dir * EDGE_PULL
	elif def.has("clear"):
		c += dir * PULL
	return c * Terrain.U


## 놓는 것 둘레에서 치울 나무와 풀: 칸 열쇠 -> [자리(미터), 반지름(미터)]. 치울 것이 없는 구역과 빈 판은 빈 사전
static func clearings(cont: Content, zid: String, sotdae := Vector2.INF) -> Dictionary:
	var out := {}
	var st: Dictionary = Game.state.get("z", {}).get(zid, {}) if Game.state.has("z") else {}
	var zc = cont.zone(zid)
	if zc == null:
		return out
	for k in st.get("decor", {}):
		var def = zc.get("decorBy", {}).get(st.decor[k])
		if def != null and def.has("clear"):
			var tid := str(st.tiles.get(k, ""))
			if not tid in EDGE_TILES:
				out[k] = [spot(def, k, tid), float(def.clear) * Terrain.U]
	# 숲의 솟대는 나무에 묻히지 않게 그 칸을 조금 비움
	if sotdae != Vector2.INF:
		var sk := WorldHex.at_k(sotdae.x / Terrain.U, sotdae.y / Terrain.U)
		if not out.has(sk):
			out[sk] = [sotdae, SOTDAE_CLEAR * Terrain.U]
	return out


## 그 자리의 물 깊이(미터). 바닷가는 밀물 때의 깊이(물때에 따라 잠기고 드러남)
func _depth(p: Vector2) -> float:
	if world.zone_id == "coast":
		return maxf(0.0, (Tide.MEAN + Tide.AMP) * Terrain.U - world.height_at(p.x, p.y))
	return maxf(0.0, float(world.water_at(p.x, p.y).get("depth", 0.0)))


## 그 자리에 놓음. 쉼섬은 물 위에 뜸
func _place(n: Node3D, k: String, id: String, def: Dictionary, tile_id: String) -> void:
	add_child(n)
	var c := spot(def, k, tile_id)
	var y: float = world.height_at(c.x, c.y)
	if id == "restisle":
		var w: Dictionary = world.water_at(c.x, c.y)
		if float(w.get("depth", 0.0)) > 0.0:
			y = float(w.level) - 0.02
	n.position = Vector3(c.x, y - 0.02, c.y)
	# 칸마다 조금씩 돌려 줄 맞춘 느낌을 덜어 냄(칸 열쇠로 정해 늘 같음)
	var h := float(abs(k.hash()) % 628) / 100.0
	if id in FACING:
		n.rotation.y = FRONT + (h / TAU - 0.5) * 0.5
	elif id != "fence":
		n.rotation.y = h
	if def.kind == "decor" and tile_id in EDGE_TILES:
		n.scale = Vector3.ONE * EDGE_SCALE


## 완성한 숲의 솟대 자리(미터). 그 밖에는 Vector2.INF
static func forest_sotdae(w: Node) -> Vector2:
	var st: Dictionary = Game.state.get("z", {}).get("forest", {}) if Game.state.has("z") else {}
	if w.zone_id != "forest" or not Num.truthy(st.get("done")) or not w.zone.has_method("tree_hide_m"):
		return Vector2.INF
	var at := edge_spot(st.get("tiles", {}), w.zone.tree_hide_m() / Terrain.U, 1)
	return at[0] if at.size() == 2 else Vector2.INF


## to(땅 단위)에 가장 가까운 칸의 그쪽 가장자리. inward는 판의 끝에서 몇 둘레 들어올지. [자리(미터), 돌림]
static func edge_spot(tiles: Dictionary, to: Vector2, inward := 0) -> Array:
	var c := Vector2.ZERO
	var best := INF
	var rim := 0
	for k in tiles:
		var h := WorldHex.parse(k)
		rim = maxi(rim, WorldHex.dist(h.x, h.y))
	for k in tiles:
		var h := WorldHex.parse(k)
		if WorldHex.dist(h.x, h.y) > rim - inward:
			continue
		var d := WorldHex.center_k(k).distance_to(to)
		if d < best - 0.001:
			best = d
			c = WorldHex.center_k(k)
	if best == INF:
		return []
	var dir := (to - c).normalized()
	var p := c + dir * WorldHex.R * 0.7
	if inward > 0:
		# 판 안쪽에 설 때는 뒤 칸의 나무와 겹치지 않게 화면 왼쪽으로 비켜 섬
		p = c + Vector2(-cos(FRONT), sin(FRONT)) * WorldHex.R * 0.7
	return [p * Terrain.U, atan2(dir.x, dir.y)]


## 솟대의 자리(설계 5장): 들녘은 집 앞, 냇가는 수중 카메라 둑, 숲은 나무 위 관찰대 쪽, 바닷가는 탐조대 쪽.
## 숲의 관찰대와 바닷가의 탐조대는 판 밖이라 가꾸는 화면에 안 보임. 그래서 그쪽에 가장 가까운 판의 가장자리에 세움. [자리(미터, xz), 돌림] 또는 []
func sotdae_spot(st: Dictionary) -> Array:
	var tiles: Dictionary = st.get("tiles", {})
	var c := Vector2.ZERO
	var dir := Vector2(0, 1)
	match str(world.zone_id):
		"field":
			var house := ""
			for k in tiles:
				if tiles[k] == "house":
					house = k
					break
			if house == "":
				return []
			c = WorldHex.center_k(house)
			dir = (-c).normalized() if c.length() > 0.01 else dir
			c += dir * WorldHex.R * 0.78
		"stream":
			if world.terrain.hides.is_empty():
				return []
			# 카메라 앞의 물을 가리지 않게 둑 쪽(물에서 먼 쪽)으로 비켜 섬
			c = world.terrain.hides[0] + Vector2(-0.12, 0.3)
		"forest":
			# 판의 맨 뒤 모서리는 화면 위로 잘려 한 둘레 들어와 섬
			return edge_spot(tiles, world.zone.tree_hide_m() / Terrain.U, 1)
		_:
			return [] if world.terrain.hides.is_empty() else edge_spot(tiles, world.terrain.hides[0])
	return [c * Terrain.U, atan2(dir.x, dir.y)]


func _mat(c: Color) -> StandardMaterial3D:
	var key := c.to_html()
	if _mats.has(key):
		return _mats[key]
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = 1.0
	m.metallic_specular = 0.2
	_mats[key] = m
	return m


## 땅 단위 치수를 미터로(키운 배까지)
static func u(v: float) -> float:
	return v * Terrain.U * BOOST


func _add(parent: Node3D, mesh: Mesh, c: Color, pos: Vector3, rot := Vector3.ZERO, scl := Vector3.ONE) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = _mat(c)
	mi.position = pos
	mi.rotation = rot
	mi.scale = scl
	parent.add_child(mi)
	return mi


static func _cyl(d: float, h: float, top := -1.0) -> CylinderMesh:
	var m := CylinderMesh.new()
	m.bottom_radius = d * 0.5
	m.top_radius = (d if top < 0 else top) * 0.5
	m.height = h
	m.radial_segments = 12
	m.rings = 1
	return m


static func _ball(d: float) -> SphereMesh:
	var m := SphereMesh.new()
	m.radius = d * 0.5
	m.height = d
	m.radial_segments = 14
	m.rings = 7
	return m


## 반구(배의 몸). 위가 둥글고 아래가 트임
static func _half_bowl() -> SphereMesh:
	var m := SphereMesh.new()
	m.radius = 0.5
	m.height = 0.5
	m.is_hemisphere = true
	m.radial_segments = 18
	m.rings = 6
	return m


## 앞을 보는 검은 둥근 구멍
func _hole(parent: Node3D, d: float, pos: Vector3) -> void:
	_add(parent, _cyl(d, u(0.012)), C_HOLE, pos, Vector3(PI * 0.5, 0, 0))


static func _box(x: float, y: float, z: float) -> BoxMesh:
	var m := BoxMesh.new()
	m.size = Vector3(x, y, z)
	return m


## 바닥(0)에서 h까지 솟은 둥근 둔덕
func _dome(parent: Node3D, x: float, z: float, h: float, c: Color, pos := Vector3.ZERO, yaw := 0.0) -> void:
	_add(parent, _ball(1.0), c, pos, Vector3(0, yaw, 0), Vector3(x, h * 2.0, z))


## id 하나의 모형. 없는 id면 null. depth는 그 자리의 물 깊이(미터): 물에 놓는 것은 그만큼 더 높게 빚어 물 위로 드러나게 함
func make(id: String, depth := 0.0) -> Node3D:
	var n := Node3D.new()
	match id:
		"perch":
			# 나무 기둥과 꼭대기 가로대(끝은 둥글게). 눈과 마른 풀 위에서 갈리게 진한 나무
			var h := u(1.1)
			_add(n, _cyl(u(0.075), h, u(0.06)), C_WOOD, Vector3(0, h * 0.5, 0))
			_add(n, _cyl(u(0.05), u(0.42)), C_WOOD, Vector3(0, h, 0), Vector3(0, 0, PI * 0.5))
			for sx in [-1.0, 1.0]:
				_add(n, _ball(u(0.065)), C_WOOD, Vector3(sx * u(0.21), h, 0))
			# 밑동의 흙더미
			_add(n, _ball(u(0.22)), C_STONE, Vector3(0, 0, 0), Vector3.ZERO, Vector3(1, 0.35, 1))
		"restisle":
			# 납작한 타원 섬과 갈대 다발
			_add(n, _ball(u(0.5)), C_ISLE, Vector3(0, u(0.02), 0), Vector3.ZERO, Vector3(1, 0.26, 0.7))
			for i in 5:
				var a := TAU * i / 5.0
				var r := u(0.1) if i % 2 == 0 else u(0.05)
				var hh := u(0.22) if i % 2 == 0 else u(0.16)
				_add(n, _cyl(u(0.05), hh, 0.0), C_REED, Vector3(cos(a) * r, u(0.045) + hh * 0.5, sin(a) * r * 0.7))
		"fence":
			# 칸 가장자리 세 변을 따라 말뚝과 가로대 둘
			var rr := WorldHex.R * Terrain.U * 0.86
			for e in 3:
				var a0 := PI / 6.0 + TAU * e / 6.0
				var a1 := a0 + TAU / 6.0
				var p0 := Vector3(cos(a0) * rr, 0, sin(a0) * rr)
				var p1 := Vector3(cos(a1) * rr, 0, sin(a1) * rr)
				var ph := u(0.28)
				for i in 4:
					var p := p0.lerp(p1, i / 3.0)
					_add(n, _cyl(u(0.04), ph), C_FENCE, p + Vector3(0, ph * 0.5, 0))
				var mid := (p0 + p1) * 0.5
				var ln := p0.distance_to(p1)
				var yaw := atan2(p1.x - p0.x, p1.z - p0.z)
				for yy in [0.45, 0.8]:
					_add(n, _box(u(0.03), u(0.03), ln), C_FENCE, mid + Vector3(0, ph * yy, 0), Vector3(0, yaw, 0))
		"ricestack":
			# 볏가리 셋: 원뿔과 꼭대기의 작은 구. 둘레에 진한 띠로 볏단 결
			for i in 3:
				var a := TAU * i / 3.0 + 0.4
				var off := Vector3(cos(a), 0, sin(a)) * u(0.17)
				var s := 1.0 if i == 0 else 0.82
				var hh := u(0.36) * s
				_add(n, _cyl(u(0.3) * s, hh, u(0.04)), C_STRAW, off + Vector3(0, hh * 0.5, 0))
				_add(n, _cyl(u(0.31) * s, u(0.03)), C_STRAW_DARK, off + Vector3(0, hh * 0.3, 0))
				_add(n, _ball(u(0.08) * s), C_STRAW_DARK, off + Vector3(0, hh, 0))
		"bench":
			# 긴 판과 다리 둘, 등받이
			var lh := u(0.14)
			_add(n, _box(u(0.46), u(0.045), u(0.14)), C_BENCH, Vector3(0, lh, 0))
			for sx in [-1.0, 1.0]:
				_add(n, _box(u(0.05), lh, u(0.11)), C_WOOD, Vector3(sx * u(0.18), lh * 0.5, 0))
			_add(n, _box(u(0.46), u(0.08), u(0.03)), C_BENCH, Vector3(0, lh + u(0.1), -u(0.06)))
			for sx in [-1.0, 1.0]:
				_add(n, _box(u(0.03), u(0.1), u(0.03)), C_WOOD, Vector3(sx * u(0.18), lh + u(0.05), -u(0.06)))
		"sotdae":
			# 가는 장대 꼭대기에 둥근 나무 새, 밑에 둥근 돌 셋(설계 5장)
			var h := u(1.6)
			_add(n, _cyl(u(0.055), h, u(0.04)), C_WOOD, Vector3(0, h * 0.5, 0))
			var bird := Node3D.new()
			bird.position = Vector3(0, h + u(0.03), 0)
			n.add_child(bird)
			_add(bird, _ball(u(0.16)), C_BIRD, Vector3.ZERO, Vector3.ZERO, Vector3(1, 0.5, 0.5))
			_add(bird, _ball(u(0.07)), C_BIRD, Vector3(u(0.07), u(0.035), 0))
			_add(bird, _cyl(u(0.03), u(0.06), 0.0), C_WOOD, Vector3(u(0.12), u(0.035), 0), Vector3(0, 0, -PI * 0.5))
			for i in 3:
				var a := TAU * i / 3.0
				_add(n, _ball(u(0.11)), C_STONE, Vector3(cos(a), 0, sin(a)) * u(0.07), Vector3.ZERO, Vector3(1, 0.6, 1))
		"gravel", "gravel_old":
			# 여울 바닥의 둥근 자갈 무더기. 얕은 물 위로 등이 살짝 드러남. 쓸린 것은 절반만
			var cnt := 18 if id == "gravel" else 8
			for i in cnt:
				var a := i * 2.4
				var r := u(0.27) * sqrt((i + 0.4) / 18.0)
				var d := u(0.1 + 0.035 * float(i * 7 % 5) / 4.0)
				_dome(n, d, d * 0.85, depth + u(0.03 + 0.012 * (i % 3)), C_GRAVEL if i % 3 != 1 else C_GRAVEL_DARK, Vector3(cos(a) * r, 0, sin(a) * r), a)
		"bigrock":
			# 큰 돌 셋을 V자로
			for q: Array in [[0.0, -0.13, 0.36, 0.2], [-0.2, 0.12, 0.28, 0.15], [0.2, 0.12, 0.26, 0.13]]:
				_dome(n, u(q[2]), u(q[2] * 0.8), depth + u(q[3]), C_ROCK, Vector3(u(q[0]), 0, u(q[1])), q[0] * 2.0)
		"duckbox":
			# 물가 나무 줄기와 앞에 구멍 난 상자, 비스듬한 지붕
			var h := u(0.82) + depth
			_add(n, _cyl(u(0.12), h, u(0.09)), C_WOOD, Vector3(0, h * 0.5, 0))
			var bx := Vector3(0, h - u(0.2), u(0.1))
			_add(n, _box(u(0.2), u(0.26), u(0.18)), C_BOX, bx)
			_hole(n, u(0.085), bx + Vector3(0, u(0.04), u(0.092)))
			_add(n, _box(u(0.27), u(0.03), u(0.27)), C_WOOD_LIGHT, bx + Vector3(0, u(0.155), u(0.02)), Vector3(0.25, 0, 0))
		"platform":
			# 평상: 넓은 판과 다리 넷, 판 위의 살
			var lh := u(0.12)
			_add(n, _box(u(0.5), u(0.05), u(0.35)), C_PLATFORM, Vector3(0, lh + depth, 0))
			for i in 4:
				_add(n, _box(u(0.02), u(0.012), u(0.35)), C_WOOD_LIGHT, Vector3(u(-0.15 + 0.1 * i), lh + depth + u(0.028), 0))
			for sx in [-1.0, 1.0]:
				for sz in [-1.0, 1.0]:
					_add(n, _box(u(0.05), lh + depth, u(0.05)), C_WOOD, Vector3(sx * u(0.21), (lh + depth) * 0.5, sz * u(0.14)))
		"stonemark":
			# 머리가 둥근 돌과 받침, 앞면의 새긴 자국
			_dome(n, u(0.34), u(0.22), depth + u(0.05), C_STONE)
			var h := u(0.3) + depth
			_add(n, _box(u(0.2), h, u(0.1)), C_MARK, Vector3(0, h * 0.5, 0))
			_add(n, _cyl(u(0.2), u(0.1)), C_MARK, Vector3(0, h, 0), Vector3(PI * 0.5, 0, 0))
			for i in 2:
				_add(n, _box(u(0.1), u(0.022), u(0.01)), C_HOLE, Vector3(0, h - u(0.02 + 0.07 * i), u(0.052)))
		"snag":
			# 껍질 벗은 줄기, 부러진 꼭대기, 짧은 가지 둘, 검은 구멍 둘
			var h := u(0.9) + depth
			_add(n, _cyl(u(0.17), h, u(0.11)), C_SNAG, Vector3(0, h * 0.5, 0))
			_add(n, _cyl(u(0.11), u(0.12), u(0.02)), C_SNAG, Vector3(u(0.015), h + u(0.05), 0), Vector3(0, 0, -0.25))
			_add(n, _cyl(u(0.06), u(0.26), u(0.03)), C_SNAG, Vector3(u(0.13), h * 0.72, 0), Vector3(0, 0, -0.95))
			_add(n, _cyl(u(0.05), u(0.2), u(0.025)), C_SNAG, Vector3(-u(0.11), h * 0.55, 0), Vector3(0, 0, 0.95))
			_hole(n, u(0.08), Vector3(0, h * 0.82, u(0.062)))
			_hole(n, u(0.055), Vector3(u(0.01), h * 0.6, u(0.07)))
		"goralshelter":
			# 기둥 넷과 비스듬한 지붕, 안의 흰 무기물 덩이
			for sx in [-1.0, 1.0]:
				_add(n, _cyl(u(0.055), u(0.4)), C_SHELTER, Vector3(sx * u(0.2), u(0.2), u(0.15)))
				_add(n, _cyl(u(0.055), u(0.28)), C_SHELTER, Vector3(sx * u(0.2), u(0.14), -u(0.15)))
			_add(n, _box(u(0.54), u(0.045), u(0.44)), C_ROOF, Vector3(0, u(0.36), 0), Vector3(-0.38, 0, 0))
			_add(n, _box(u(0.13), u(0.13), u(0.13)), C_SALT, Vector3(0, u(0.065), u(0.05)), Vector3(0, 0.4, 0))
		"shrubs":
			# 낮은 덤불 넷을 한 줄로, 붉은 열매 몇 알
			for i in 4:
				var d := u([0.22, 0.26, 0.24, 0.19][i])
				var p := Vector3(u(-0.24 + 0.16 * i), 0, u(0.04 if i % 2 == 0 else -0.04))
				_dome(n, d, d, d * 0.85, C_SHRUB if i % 2 == 0 else C_SHRUB_LIGHT, p)
				for j in 3:
					var a := 0.5 + j * 0.9
					_add(n, _ball(u(0.03)), C_BERRY, p + Vector3(cos(a) * d * 0.36, d * 0.58, sin(a) * d * 0.36))
		"logbench":
			# 반으로 켠 통나무와 짧은 통나무 다리 둘
			var lh := u(0.13) + depth
			_add(n, _cyl(u(0.15), u(0.5)), C_WOOD, Vector3(0, lh, 0), Vector3(0, 0, PI * 0.5), Vector3(0.6, 1, 1))
			_add(n, _box(u(0.5), u(0.02), u(0.13)), C_LOG_TOP, Vector3(0, lh + u(0.045), 0))
			for sx in [-1.0, 1.0]:
				_add(n, _cyl(u(0.1), lh), C_WOOD, Vector3(sx * u(0.16), lh * 0.5, 0))
		"woodmark":
			# 기둥과 화살 꼴 판 둘
			var h := u(0.5) + depth
			_add(n, _cyl(u(0.06), h), C_WOOD, Vector3(0, h * 0.5, 0))
			for i in 2:
				var sx := 1.0 if i == 0 else -1.0
				var at := Vector3(sx * u(0.05), h - u(0.06 + 0.13 * i), u(0.035))
				_add(n, _box(u(0.27), u(0.095), u(0.03)), C_SIGN, at)
				_add(n, _box(u(0.067), u(0.067), u(0.03)), C_SIGN, at + Vector3(sx * u(0.135), 0, 0), Vector3(0, 0, PI * 0.25))
		"sealrock":
			# 넓적한 바위 두 층. 아래층은 밀물에 거의 잠기고 썰물에 드러남
			_dome(n, u(0.68), u(0.5), depth + u(0.015), C_SEALROCK)
			_dome(n, u(0.54), u(0.38), depth + u(0.12), C_SEALROCK_TOP, Vector3(-u(0.03), 0, 0))
			_dome(n, u(0.2), u(0.18), depth + u(0.07), C_SEALROCK_TOP, Vector3(u(0.22), 0, u(0.1)))
		"tideroost":
			# 밀물에도 마른 둥근 모래 둔덕과 조개껍데기
			_dome(n, u(0.62), u(0.56), depth + u(0.1), C_ROOST)
			_dome(n, u(0.3), u(0.5), depth + u(0.108), C_ROOST_TOP, Vector3(u(0.1), 0, 0), 0.5)
			for i in 5:
				var a := i * 1.9
				_add(n, _ball(u(0.045)), C_SALT, Vector3(cos(a) * u(0.2), depth + u(0.085), sin(a) * u(0.18)), Vector3.ZERO, Vector3(1, 0.5, 1))
		"spoonbillisle":
			# 작은 섬과 덤불 둘, 둘레의 말뚝 여덟과 줄
			_dome(n, u(0.6), u(0.46), depth + u(0.09), C_SPOONISLE)
			_dome(n, u(0.17), u(0.17), depth + u(0.2), C_SHRUB, Vector3(-u(0.08), 0, -u(0.03)))
			_dome(n, u(0.14), u(0.14), depth + u(0.17), C_SHRUB_LIGHT, Vector3(u(0.09), 0, u(0.03)))
			var ph := depth + u(0.2)
			for i in 8:
				var p0 := Vector3(cos(TAU * i / 8.0) * u(0.31), 0, sin(TAU * i / 8.0) * u(0.25))
				var p1 := Vector3(cos(TAU * (i + 1) / 8.0) * u(0.31), 0, sin(TAU * (i + 1) / 8.0) * u(0.25))
				_add(n, _cyl(u(0.035), ph), C_FENCE, p0 + Vector3(0, ph * 0.5, 0))
				_add(n, _box(u(0.014), u(0.014), p0.distance_to(p1)), C_FENCE, (p0 + p1) * 0.5 + Vector3(0, ph - u(0.04), 0), Vector3(0, atan2(p1.x - p0.x, p1.z - p0.z), 0))
		"boat":
			# 갯가에 올려 조금 기운 배: 둥근 몸과 밝은 안쪽, 앉는 판 둘
			var hull := Node3D.new()
			hull.position = Vector3(0, u(0.15) + depth, 0)
			hull.rotation = Vector3(0.22, 0, 0.05)
			n.add_child(hull)
			_add(hull, _half_bowl(), C_BOAT, Vector3.ZERO, Vector3(PI, 0, 0), Vector3(u(0.62), u(0.32), u(0.27)))
			_add(hull, _cyl(1.0, u(0.012)), C_BOAT, Vector3.ZERO, Vector3.ZERO, Vector3(u(0.62), 1, u(0.27)))
			_add(hull, _cyl(1.0, u(0.012)), C_BOAT_IN, Vector3(0, u(0.006), 0), Vector3.ZERO, Vector3(u(0.54), 1, u(0.2)))
			for sx in [-1.0, 1.0]:
				_add(hull, _box(u(0.05), u(0.025), u(0.21)), C_WOOD, Vector3(sx * u(0.11), u(0.02), 0))
		"netrack":
			# 기둥 둘과 가로대, 그 사이에 그물코가 보이는 그물과 뜸
			var h := u(0.5) + depth
			for sx in [-1.0, 1.0]:
				_add(n, _cyl(u(0.05), h), C_SIGN, Vector3(sx * u(0.25), h * 0.5, 0))
			_add(n, _cyl(u(0.045), u(0.58)), C_SIGN, Vector3(0, h - u(0.02), 0), Vector3(0, 0, PI * 0.5))
			for i in 8:
				_add(n, _box(u(0.013), u(0.33), u(0.013)), C_NET, Vector3(u(-0.21 + 0.06 * i), h - u(0.19), 0))
			for i in 5:
				_add(n, _box(u(0.43), u(0.013), u(0.013)), C_NET, Vector3(0, h - u(0.075 + 0.07 * i), 0))
			for i in 4:
				_add(n, _ball(u(0.05)), C_FLOAT, Vector3(u(-0.18 + 0.12 * i), h - u(0.36), 0))
		_:
			n.free()
			return null
	return n
