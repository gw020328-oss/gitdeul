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
			var n := make(str(dec[k]))
			if n != null:
				n.name = "Decor_" + str(dec[k]) + "_" + k.replace(",", "_").replace("-", "m")
				_place(n, k, str(dec[k]))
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


## 그 칸의 가운데(미터)에 놓음. 쉼섬은 물 위에 뜸
func _place(n: Node3D, k: String, id: String) -> void:
	add_child(n)
	var c := WorldHex.center_k(k) * Terrain.U
	var y: float = world.height_at(c.x, c.y)
	if id == "restisle":
		var w: Dictionary = world.water_at(c.x, c.y)
		if float(w.get("depth", 0.0)) > 0.0:
			y = float(w.level) - 0.02
	n.position = Vector3(c.x, y - 0.02, c.y)
	# 칸마다 조금씩 돌려 줄 맞춘 느낌을 덜어 냄(칸 열쇠로 정해 늘 같음)
	n.rotation.y = float(abs(k.hash()) % 628) / 100.0 if id != "fence" else 0.0


## 솟대의 자리: 집 칸에서 판 가운데 쪽 가장자리(설계 5장, 들녘은 집 앞). [자리(미터, xz), 돌림] 또는 []
func sotdae_spot(st: Dictionary) -> Array:
	var tiles: Dictionary = st.get("tiles", {})
	var house := ""
	for k in tiles:
		if tiles[k] == "house":
			house = k
			break
	if house == "":
		return []
	var c := WorldHex.center_k(house)
	var dir := (-c).normalized() if c.length() > 0.01 else Vector2(0, 1)
	var p := (c + dir * WorldHex.R * 0.78) * Terrain.U
	return [p, atan2(dir.x, dir.y)]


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


static func _box(x: float, y: float, z: float) -> BoxMesh:
	var m := BoxMesh.new()
	m.size = Vector3(x, y, z)
	return m


## id 하나의 모형. 없는 id면 null
func make(id: String) -> Node3D:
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
		_:
			n.free()
			return null
	return n
