class_name TendMarks
extends Node3D
## 가꾸는 화면의 칸 표시. 땅 높이를 따라 깔리는 띠와 옅은 속칠.
##   무리 테두리: 고른 땅과 같은 칸들의 바깥 테두리(무리째). 웹 판 markType
##   손끝 칸: 마우스가 올라간 칸, 손가락이 닿은 칸. 굵은 테두리와, 바꿀 땅의 빛깔 속칠. 웹 판 showHover
##   바꿀 수 없는 칸: 붉은 테두리와 빗금 대신 붉은 속칠
##   이웃 자리: 도감에 적은 이웃이 앉은 칸 가운데의 작은 육각 고리와 옅은 속칠(GD-64, 3차 회의 영현 5번, 준형 들녘 3번)
## 자리는 미터. 칸의 셈은 WorldHex(땅 단위)에 Terrain.U를 곱함.

const U := 2.7
const SUBDIV := 6
## 물 칸은 웅덩이가 파여 있어 물낯 높이 위에 깜
const WATER_Y := -0.135
const LIFT := 0.07

const C_GROUP := Color(1.0, 0.97, 0.88, 0.9)
const C_CURSOR := Color(1.0, 0.99, 0.94, 1.0)
const C_BLOCK := Color("c4553e")
const C_SAME := Color(1.0, 0.99, 0.94, 0.75)
## 이웃 자리 표시의 빛깔(무리 테두리의 흰빛, 붉은 테두리와 갈리게 호박빛)
const C_HERE := Color(0.98, 0.76, 0.3, 0.95)
## 이웃 자리 고리의 크기(칸 반지름에 견줌)와 띠 폭(미터)
const HERE_R := 0.42
const HERE_W := 0.13

## 높이를 묻는 곳(WorldRoot). 없으면 평평한 땅
var world: Node = null

var _group: MeshInstance3D
var _cursor: MeshInstance3D
var _fill: MeshInstance3D
var _here: MeshInstance3D
var _mat_here: StandardMaterial3D
## 이웃 자리 표시를 한 칸들
var here_keys: Array = []
var _mat_group: StandardMaterial3D
var _mat_cursor: StandardMaterial3D
var _mat_fill: StandardMaterial3D
var group_keys: Array = []
var cursor_key := ""
var cursor_style := ""


func _ready() -> void:
	_mat_group = _make_mat(true, 1)
	_mat_cursor = _make_mat(true, 3)
	_mat_fill = _make_mat(true, 2)
	_mat_here = _make_mat(true, 1)
	_group = _mi("Group", _mat_group)
	_fill = _mi("Fill", _mat_fill)
	_here = _mi("Here", _mat_here)
	_cursor = _mi("Cursor", _mat_cursor)


func _make_mat(on_top: bool, prio: int) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.vertex_color_use_as_albedo = true
	m.vertex_color_is_srgb = true
	m.no_depth_test = on_top
	m.render_priority = prio
	return m


func _mi(nm: String, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = nm
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.material_override = mat
	add_child(mi)
	return mi


func _h(x: float, z: float) -> float:
	var h := 0.0
	if world != null and world.get("terrain") != null:
		h = world.height_at(x, z)
		if world.tile_at(x, z) == "water":
			h = maxf(h, WATER_Y)
	return h + LIFT


static func center_m(k: String) -> Vector2:
	return WorldHex.center_k(k) * U


## 칸의 꼭짓점 i(0~5)의 자리(미터). 꼭짓점의 각은 60i - 30도
static func corner_m(k: String, i: int) -> Vector2:
	var a := deg_to_rad(60.0 * i - 30.0)
	return center_m(k) + Vector2(cos(a), sin(a)) * WorldHex.R * U


## 칸 하나의 가장자리 하나(꼭짓점 i에서 i+1)를 땅에 깔린 띠로. w는 안쪽으로 들인 폭(미터)
func _edge(st: SurfaceTool, k: String, i: int, w: float, col: Color) -> void:
	var c := center_m(k)
	var a := corner_m(k, i)
	var b := corner_m(k, (i + 1) % 6)
	var shrink := 1.0 - w / (WorldHex.R * U)
	for s in SUBDIV:
		var p0 := a.lerp(b, float(s) / SUBDIV)
		var p1 := a.lerp(b, float(s + 1) / SUBDIV)
		var q0 := c + (p0 - c) * shrink
		var q1 := c + (p1 - c) * shrink
		var v := [p0, p1, q1, q0]
		var y := [_h(p0.x, p0.y), _h(p1.x, p1.y), _h(q1.x, q1.y), _h(q0.x, q0.y)]
		for t in [0, 1, 2, 0, 2, 3]:
			st.set_color(col)
			st.add_vertex(Vector3(v[t].x, y[t], v[t].y))


## 고른 땅의 무리 테두리. keys가 비면 지움
func set_group(keys: Array) -> void:
	group_keys = keys.duplicate()
	if keys.is_empty():
		_group.mesh = null
		return
	var inset := {}
	for k in keys:
		inset[k] = true
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for k in keys:
		var p := WorldHex.parse(k)
		for d in WorldHex.DIRS:
			var nk := WorldHex.key(p.x + d.x, p.y + d.y)
			if inset.has(nk):
				continue
			var off := WorldHex.center(p.x + d.x, p.y + d.y) - WorldHex.center(p.x, p.y)
			var th := rad_to_deg(atan2(off.y, off.x))
			var i := posmod(roundi(th / 60.0), 6)  # 그 쪽을 보는 가장자리는 꼭짓점 th-30에서 th+30(꼭짓점 i에서 i+1)
			_edge(st, k, i, 0.16, C_GROUP)
	_group.mesh = st.commit()


## 손끝 칸. style: "ok"(바꿀 수 있음), "same"(이미 그 땅이거나 도구 없음), "block"(바꿀 수 없음), ""(지움)
## fill은 바꿀 땅의 빛깔(알파 없이). ok일 때만 속칠함
func set_cursor(k: String, style: String, fill: Color = Color(0, 0, 0, 0)) -> void:
	cursor_key = k
	cursor_style = style
	if k == "" or style == "":
		_cursor.mesh = null
		_fill.mesh = null
		return
	var col := C_CURSOR
	var w := 0.3
	if style == "block":
		col = C_BLOCK
	elif style == "same":
		col = C_SAME
		w = 0.22
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 6:
		_edge(st, k, i, w, col)
	_cursor.mesh = st.commit()
	var fc := Color(0, 0, 0, 0)
	if style == "ok" and fill.a > 0.0:
		fc = Color(fill.r, fill.g, fill.b, 0.55)
	elif style == "block":
		fc = Color(C_BLOCK.r, C_BLOCK.g, C_BLOCK.b, 0.22)
	if fc.a == 0.0:
		_fill.mesh = null
		return
	var sf := SurfaceTool.new()
	sf.begin(Mesh.PRIMITIVE_TRIANGLES)
	var c := center_m(k)
	var cy := _h(c.x, c.y)
	for i in 6:
		var a := corner_m(k, i)
		var b := corner_m(k, (i + 1) % 6)
		for s in SUBDIV:
			var p0 := a.lerp(b, float(s) / SUBDIV)
			var p1 := a.lerp(b, float(s + 1) / SUBDIV)
			for p in [c, p0, p1]:
				sf.set_color(fc)
				var y := cy if p == c else _h(p.x, p.y)
				sf.add_vertex(Vector3(p.x, y, p.y))
	_fill.mesh = sf.commit()


## 이웃 자리 표시. keys는 도감에 적은 이웃이 앉은 칸들. 비면 지움
func set_here(keys: Array) -> void:
	here_keys = keys.duplicate()
	if keys.is_empty():
		_here.mesh = null
		return
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var fc := Color(C_HERE.r, C_HERE.g, C_HERE.b, 0.28)
	for k in keys:
		var c := center_m(k)
		var cy := _h(c.x, c.y)
		var r := WorldHex.R * U * HERE_R
		for i in 6:
			var a0 := deg_to_rad(60.0 * i - 30.0)
			var a1 := deg_to_rad(60.0 * (i + 1) - 30.0)
			var o0 := c + Vector2(cos(a0), sin(a0)) * r
			var o1 := c + Vector2(cos(a1), sin(a1)) * r
			var in0 := c + (o0 - c) * (1.0 - HERE_W / r)
			var in1 := c + (o1 - c) * (1.0 - HERE_W / r)
			# 고리 띠
			var v := [o0, o1, in1, in0]
			for t in [0, 1, 2, 0, 2, 3]:
				st.set_color(C_HERE)
				st.add_vertex(Vector3(v[t].x, _h(v[t].x, v[t].y), v[t].y))
			# 안쪽 옅은 속칠
			for p in [c, in0, in1]:
				st.set_color(fc)
				st.add_vertex(Vector3(p.x, cy if p == c else _h(p.x, p.y), p.y))
	_here.mesh = st.commit()
