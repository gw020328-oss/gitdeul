class_name CrabTraces
extends Node3D
## 바닷가 게의 흔적(게를 키우지 않고 흔적과 몸짓으로 보이게 함). 단계마다 남는 것이 다름(species.json 의 stages 와 맞춤).
##   들름(1): 새로 판 구멍 한두 개(검은 구멍 + 젖은 흙 테)
##   머묾(2): 게마다 새 구멍. 엽낭게·달랑게는 구멍 둘레에 모래 경단이 짧게 남음(도감 실제 이야기와 stagesFrom 문헌에 있음)
##   깃듦(3): 그 칸에 구멍 무리가 퍼짐(오래 남는 자리). 엽낭게·달랑게는 구멍마다 모래 경단이 햇살처럼 퍼짐
## 농게와 칠게는 모래 경단을 남긴다는 근거가 없어 구멍과 무리만 씀.
## 게가 바뀌면(종, 단계, 자리) 두 장면 뒤에 다시 그림(게 노드가 선 다음 그 구멍 자리를 읽음).
##   var t := CrabTraces.new(); parent.add_child(t); t.update(world)   장면마다(zone.process)

const PELLETS := ["sandbubbler", "ghostcrab"]  # 모래 경단을 남기는 게(근거: species.json story, stagesFrom.stay)
const HOLE_R := 0.05
const PELLET_R := 0.011

var sig := ""
var marks := {}  # 시험이 읽음: {종: {"stage": n, "holes": n, "pellets": n}}
var _wait := 0
var _holes: MultiMeshInstance3D
var _rims: MultiMeshInstance3D
var _pellets: MultiMeshInstance3D


func _init() -> void:
	name = "CrabTraces"
	_holes = _mm(_disk(), Color(0.13, 0.09, 0.07))
	_rims = _mm(_ring(), Color(0.45, 0.32, 0.25))
	_pellets = _mm(_ball(), Color(0.88, 0.80, 0.66))


func update(world: Node3D) -> void:
	var s := _sig()
	if s != sig:
		sig = s
		_wait = 2
	if _wait > 0:
		_wait -= 1
		if _wait == 0:
			rebuild(world)


func _sig() -> String:
	if Game.state == null or not Game.state.z.has("coast"):
		return ""
	var Z: Dictionary = Game.state.z["coast"]
	var parts := []
	for sp in Z.here:
		if ActorCfg.move_of(String(sp), "") == "burrower":
			parts.append("%s@%s:%d" % [sp, Z.here[sp].get("cell", ""), Game.sim.stage(String(sp))])
	parts.sort()
	return ",".join(parts)


func rebuild(world: Node3D) -> void:
	marks = {}
	var holes: Array[Vector3] = []
	var pellets: Array[Vector3] = []
	var by_sp := {}
	for a in get_tree().get_nodes_in_group("actors"):
		if String(a.get("move")) != "burrower":
			continue
		var sp := String(a.get("sp"))
		if not by_sp.has(sp):
			by_sp[sp] = {"stage": 1, "spots": [], "home": a.get("home")}
		by_sp[sp].stage = maxi(by_sp[sp].stage, int(a.get("stage")))
		var p: Vector2 = a.get("spot")
		if not by_sp[sp].spots.has(p):
			by_sp[sp].spots.append(p)
	for sp in by_sp:
		var st: int = by_sp[sp].stage
		var spots: Array = by_sp[sp].spots
		var rng := RandomNumberGenerator.new()
		rng.seed = hash(sp + sig)
		var mine: Array[Vector2] = []
		var n_fresh := mini(2, spots.size()) if st == 1 else spots.size()
		for i in n_fresh:
			mine.append(spots[i])
		if st >= 3:
			# 무리가 퍼짐: 칸 가운데 둘레 1m 안에 구멍 아홉 개 더
			var c: Vector2 = by_sp[sp].home if by_sp[sp].home is Vector2 else spots[0]
			for i in 9:
				var q := c + Vector2.from_angle(rng.randf() * TAU) * (0.25 + sqrt(rng.randf()) * 0.85)
				if not String(world.tile_at(q.x, q.y)) in ["mud", "mixed", "sand"]:
					continue  # 물길, 모래언덕, 양식장에는 파지 않음
				mine.append(q)
		var np := 0
		for h in mine:
			holes.append(Vector3(h.x, world.height_at(h.x, h.y), h.y))
			if sp in PELLETS and st >= 2:
				# 모래 경단: 구멍에서 햇살처럼 뻗는 줄. 머묾은 짧게 세 줄, 깃듦은 길게 여섯 줄
				var rays := 3 if st == 2 else 6
				var len_n := 3 if st == 2 else 7
				var a0 := rng.randf() * TAU
				for k in rays:
					var ang := a0 + TAU * k / rays + rng.randf_range(-0.25, 0.25)
					for j in len_n:
						var d := HOLE_R + 0.05 + j * 0.026 + rng.randf() * 0.008
						var q := h + Vector2.from_angle(ang + rng.randf_range(-0.12, 0.12)) * d
						pellets.append(Vector3(q.x, world.height_at(q.x, q.y), q.y))
						np += 1
		marks[sp] = {"stage": st, "holes": mine.size(), "pellets": np}
	_fill(_holes, holes, 0.004, 1.0)
	_fill(_rims, holes, 0.003, 1.0)
	_fill(_pellets, pellets, PELLET_R * 0.6, 1.0)


func _fill(mi: MultiMeshInstance3D, at: Array[Vector3], lift: float, sc: float) -> void:
	var mm := mi.multimesh
	mm.instance_count = at.size()
	for i in at.size():
		var p := at[i]
		var b := Basis.from_euler(Vector3(0, float(i) * 2.39, 0)).scaled(Vector3.ONE * sc)
		mm.set_instance_transform(i, Transform3D(b, p + Vector3(0, lift, 0)))


func _mm(mesh: Mesh, col: Color) -> MultiMeshInstance3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.roughness = 1.0
	m.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
	mesh.surface_set_material(0, m)
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	return mi


func _disk() -> Mesh:
	var c := CylinderMesh.new()
	c.top_radius = HOLE_R
	c.bottom_radius = HOLE_R
	c.height = 0.008
	c.radial_segments = 14
	c.rings = 1
	return _baked(c)


func _ring() -> Mesh:
	var t := TorusMesh.new()
	t.inner_radius = HOLE_R * 0.9
	t.outer_radius = HOLE_R * 1.75
	t.rings = 16
	t.ring_segments = 6
	var a := _baked(t)
	return a


func _ball() -> Mesh:
	var s := SphereMesh.new()
	s.radius = PELLET_R
	s.height = PELLET_R * 1.4
	s.radial_segments = 8
	s.rings = 4
	return _baked(s)


## 기본 꼴 메시를 ArrayMesh 로 굳힘(surface_set_material 을 쓰려고). 테는 납작하게 눌러 펄에 붙임
func _baked(p: PrimitiveMesh) -> ArrayMesh:
	var arr := p.get_mesh_arrays()
	if p is TorusMesh:
		var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		for i in v.size():
			v[i].y *= 0.35
		arr[Mesh.ARRAY_VERTEX] = v
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	return m
