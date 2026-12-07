class_name RoomKit
extends RefCounted
## 방의 물건을 짓는 부품(G13). 웹 판 room.js 의 둥근 상자(rbox)를 옮김.
## 모서리를 죽인 둥근 상자, 통, 타원체를 꼭짓점 빛깔로 모아 그물 하나로 만듦. 무늬 그림이 없고, 넓은 면은
## 위가 조금 밝고 아래가 조금 어둡게 빛깔이 번짐(그림 방향: 뭉툭하고 둥근 모양, 무광).
## 빛깔은 sRGB 값 그대로 넣고, 재질은 mat()이 꼭짓점 빛깔을 쓰고 sRGB로 읽게 켬(godot/README.md의 꼭짓점 빛깔 약속).

var _v := PackedVector3Array()
var _n := PackedVector3Array()
var _c := PackedColorArray()
var _i := PackedInt32Array()
## 이 그물이 가진 세모 수(시험과 빠르기 확인)
var tri_count: int:
	get:
		return _i.size() / 3


## 자리와 돌림을 한 번에
static func xf(x: float, y: float, z: float, rx: float = 0.0, ry: float = 0.0, rz: float = 0.0) -> Transform3D:
	return Transform3D(Basis.from_euler(Vector3(rx, ry, rz)), Vector3(x, y, z))


## 꼭짓점 빛깔을 쓰는 무광 재질. 빛깔을 따로 곱하고 싶으면 tint
static func mat(tint: Color = Color.WHITE, rough: float = 1.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.vertex_color_is_srgb = true
	m.albedo_color = tint
	m.roughness = rough
	m.metallic = 0.0
	m.metallic_specular = 0.15
	return m


## 한 빛깔 재질(그물이 꼭짓점 빛깔을 갖지 않는 물건: 불빛 등). 안 비치는 빛은 emit 으로
static func flat(c: Color, emit: float = 0.0, rough: float = 1.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = rough
	m.metallic = 0.0
	m.metallic_specular = 0.15
	if emit > 0.0:
		m.emission_enabled = true
		m.emission = c
		m.emission_energy_multiplier = emit
	return m


# ---------------------------------------------------------------- 모양

## 둥근 상자. size 는 겉치수(m), r 은 모서리 반지름, grad 는 위아래 빛깔 번짐(0.1이면 위 +10%, 아래 -10%)
func box(size: Vector3, c: Color, t: Transform3D = Transform3D.IDENTITY, r: float = 0.03, grad: float = 0.1, seg: int = 1) -> void:
	r = maxf(1e-4, minf(r, minf(size.x, minf(size.y, size.z)) * 0.5 - 1e-4))
	var n := seg * 2 + 1  # 홀수: 가운데 칸이 평평한 쪽으로 감
	var hs := 0.5 / float(n)
	var half := size * 0.5 - Vector3(r, r, r)
	for axis in 3:
		for s in [-1.0, 1.0]:
			var u := (axis + 1) % 3
			var w := (axis + 2) % 3
			var base := _v.size()
			for j in n + 1:
				for i in n + 1:
					var p := Vector3.ZERO
					p[axis] = s * 0.5
					p[u] = -0.5 + float(i) / float(n)
					p[w] = -0.5 + float(j) / float(n)
					var q := Vector3(p.x - signf(p.x) * hs, p.y - signf(p.y) * hs, p.z - signf(p.z) * hs)
					var nm := q.normalized() if q.length() > 1e-6 else Vector3(
						(1.0 if axis == 0 else 0.0) * s, (1.0 if axis == 1 else 0.0) * s, (1.0 if axis == 2 else 0.0) * s)
					var pos := Vector3(nm.x * r + signf(p.x) * half.x, nm.y * r + signf(p.y) * half.y, nm.z * r + signf(p.z) * half.z)
					_push(t * pos, (t.basis * nm).normalized(), _shade(c, pos.y / maxf(size.y * 0.5, 1e-4), grad))
			for j in n:
				for i in n:
					var a := base + j * (n + 1) + i
					_tri(a, a + 1, a + n + 2)
					_tri(a, a + n + 2, a + n + 1)


## 모서리가 날카로운 판(벽, 마루, 널판). 면마다 법선이 하나(24점)
func slab(size: Vector3, c: Color, t: Transform3D = Transform3D.IDENTITY, grad: float = 0.0) -> void:
	var h := size * 0.5
	for axis in 3:
		for s in [-1.0, 1.0]:
			var u := (axis + 1) % 3
			var w := (axis + 2) % 3
			var nm := Vector3.ZERO
			nm[axis] = s
			var base := _v.size()
			for corner in 4:
				var p := Vector3.ZERO
				p[axis] = s * h[axis]
				p[u] = h[u] * (1.0 if (corner == 1 or corner == 2) else -1.0)
				p[w] = h[w] * (1.0 if corner >= 2 else -1.0)
				_push(t * p, (t.basis * nm).normalized(), _shade(c, p.y / maxf(h.y, 1e-4), grad))
			_tri(base, base + 1, base + 2)
			_tri(base, base + 2, base + 3)


## 위로 선 통(축은 y). rb 가 0 보다 작으면 위아래가 같은 반지름. 윗면 아랫면을 막음(cap)
func cyl(radius: float, height: float, c: Color, t: Transform3D = Transform3D.IDENTITY, sides: int = 14, grad: float = 0.1, r_top: float = -1.0, cap_top: bool = true, cap_bot: bool = true) -> void:
	var rt := radius if r_top < 0.0 else r_top
	var base := _v.size()
	var slope := (radius - rt) / maxf(height, 1e-4)
	for k in sides + 1:
		var a := TAU * float(k) / float(sides)
		var dx := cos(a)
		var dz := sin(a)
		var nm := Vector3(dx, slope, dz).normalized()
		_push(t * Vector3(dx * radius, -height * 0.5, dz * radius), (t.basis * nm).normalized(), _shade(c, -1.0, grad))
		_push(t * Vector3(dx * rt, height * 0.5, dz * rt), (t.basis * nm).normalized(), _shade(c, 1.0, grad))
	for k in sides:
		var a := base + k * 2
		_tri(a, a + 1, a + 3)
		_tri(a, a + 3, a + 2)
	for top in [true, false]:
		if (top and not cap_top) or (not top and not cap_bot):
			continue
		var y := height * 0.5 if top else -height * 0.5
		var rr := rt if top else radius
		var nm2 := Vector3(0, 1 if top else -1, 0)
		var ctr := _v.size()
		_push(t * Vector3(0, y, 0), (t.basis * nm2).normalized(), _shade(c, 1.0 if top else -1.0, grad))
		for k in sides + 1:
			var a := TAU * float(k) / float(sides)
			_push(t * Vector3(cos(a) * rr, y, sin(a) * rr), (t.basis * nm2).normalized(), _shade(c, 1.0 if top else -1.0, grad))
		for k in sides:
			_tri(ctr, ctr + 1 + k, ctr + 2 + k)


## 타원체(주전자, 쿠션, 연기 덩이)
func ball(radii: Vector3, c: Color, t: Transform3D = Transform3D.IDENTITY, rings: int = 8, sides: int = 12, grad: float = 0.12) -> void:
	var base := _v.size()
	for j in rings + 1:
		var phi := PI * float(j) / float(rings)
		for k in sides + 1:
			var th := TAU * float(k) / float(sides)
			var d := Vector3(sin(phi) * cos(th), cos(phi), sin(phi) * sin(th))
			var nm := Vector3(d.x / radii.x, d.y / radii.y, d.z / radii.z).normalized()
			_push(t * Vector3(d.x * radii.x, d.y * radii.y, d.z * radii.z), (t.basis * nm).normalized(), _shade(c, d.y, grad))
	for j in rings:
		for k in sides:
			var a := base + j * (sides + 1) + k
			_tri(a, a + sides + 1, a + sides + 2)
			_tri(a, a + sides + 2, a + 1)


## 세모 기둥(박공). 점 셋은 x,y 평면에 있고 z 로 두께만큼 늘임. 가운데 z=0
func prism(p0: Vector2, p1: Vector2, p2: Vector2, thick: float, c: Color, t: Transform3D = Transform3D.IDENTITY) -> void:
	var pts := [p0, p1, p2]
	var h := thick * 0.5
	for side in [-1.0, 1.0]:
		var base := _v.size()
		var nm := Vector3(0, 0, side)
		for p in pts:
			_push(t * Vector3(p.x, p.y, side * h), (t.basis * nm).normalized(), c)
		_tri(base, base + 1, base + 2)
	for k in 3:
		var a: Vector2 = pts[k]
		var b: Vector2 = pts[(k + 1) % 3]
		var e := (b - a)
		var nm2 := Vector3(e.y, -e.x, 0).normalized()
		var base2 := _v.size()
		for pz in [-h, h]:
			_push(t * Vector3(a.x, a.y, pz), (t.basis * nm2).normalized(), c)
			_push(t * Vector3(b.x, b.y, pz), (t.basis * nm2).normalized(), c)
		_tri(base2, base2 + 1, base2 + 3)
		_tri(base2, base2 + 3, base2 + 2)


## 그물을 만듦(재질은 쓰는 쪽이 mat()으로)
func build() -> ArrayMesh:
	var m := ArrayMesh.new()
	if _v.is_empty():
		return m
	var arr: Array = []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = _v
	arr[Mesh.ARRAY_NORMAL] = _n
	arr[Mesh.ARRAY_COLOR] = _c
	arr[Mesh.ARRAY_INDEX] = _i
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	return m


## 그물을 가진 MeshInstance3D 하나
func instance(parent: Node, node_name: String, material: Material, cast_shadow: bool = true) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = node_name
	mi.mesh = build()
	mi.material_override = material
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if cast_shadow else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi


# ---------------------------------------------------------------- 안쪽

func _shade(c: Color, k: float, grad: float) -> Color:
	var f := 1.0 + grad * clampf(k, -1.0, 1.0)
	return Color(minf(c.r * f, 1.0), minf(c.g * f, 1.0), minf(c.b * f, 1.0), c.a)


func _push(p: Vector3, nm: Vector3, c: Color) -> void:
	_v.append(p)
	_n.append(nm)
	_c.append(c)


## 세모 하나. 고도는 시계 방향이 앞면이라, 바깥(법선) 쪽에서 볼 때 시계 방향이 되게 순서를 바로잡음
func _tri(a: int, b: int, c: int) -> void:
	var g := (_v[b] - _v[a]).cross(_v[c] - _v[a])
	var nm := _n[a] + _n[b] + _n[c]
	if g.length_squared() < 1e-14:
		return
	if g.dot(nm) > 0.0:
		_i.append_array([a, c, b])
	else:
		_i.append_array([a, b, c])
