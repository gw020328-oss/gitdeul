class_name TideWater
extends MeshInstance3D
## 바닷가의 오르내리는 물(바닷가 세션). 납작한 면 하나를 물높이에 둠. 땅의 기본 물(Terrain._build_water)은 물높이가 하나라
## 물때를 못 그리므로 바닷가에서는 숨기고 이것을 씀.
##   var w := TideWater.new(); parent.add_child(w)
##   w.build(ground_fn, x_min_m, x_max_m, z_half_m, cell_m, clip)   ground_fn: Callable(x_m, z_m) -> 땅 높이(미터)
##                                                    clip: Callable(x_m, z_m) -> bool. 거짓인 칸은 면을 깔지 않음(들 바깥 모서리가 밀물에 잠기지 않게). 없으면 다 깜
##   w.set_level(level_u)                              물높이(땅 단위). 물때마다 부름
##   w.refresh_ground()                                칸이 바뀌어 땅 높이가 달라졌을 때
## 면은 x_max_m(갯벌 둑 바로 뒤)까지만 덮어 둑 뒤 뭍이 밀물에 잠기지 않게 함. 서쪽은 먼바다까지 큰 판 하나.

const U := 2.7
const OUTER := 300.0

var _ground_fn: Callable
var _x0 := 0.0
var _x1 := 0.0
var _zh := 0.0
var _cell := 1.35
var _clip := Callable()
var level_u := -0.05
var tris := 0


func _init() -> void:
	name = "TideWater"
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var m := ShaderMaterial.new()
	m.shader = preload("res://world/zones/coast/tide_water.gdshader")
	m.set_shader_parameter("wave_nm", WaterTex.normal_map())
	material_override = m
	# 하늘빛과 해는 world.gd 의 set_time 이 이 무리의 재질에 넣음
	add_to_group(Terrain.WATER_GROUP)


func build(ground_fn: Callable, x_min_m: float, x_max_m: float, z_half_m: float, cell_m := 1.35, clip := Callable()) -> void:
	_ground_fn = ground_fn
	_clip = clip
	_x0 = x_min_m
	_x1 = x_max_m
	_zh = z_half_m
	_cell = cell_m
	refresh_ground()
	set_level(level_u)


func refresh_ground() -> void:
	var nx := maxi(1, int(ceil((_x1 - _x0) / _cell)))
	var nz := maxi(1, int(ceil(2.0 * _zh / _cell)))
	var pos := PackedVector3Array()
	var uv := PackedVector2Array()
	var nor := PackedVector3Array()
	var idx := PackedInt32Array()
	for i in nx + 1:
		var x := lerpf(_x0, _x1, float(i) / nx)
		for j in nz + 1:
			var z := lerpf(-_zh, _zh, float(j) / nz)
			pos.append(Vector3(x, 0.0, z))
			uv.append(Vector2(float(_ground_fn.call(x, z)), 0.0))
			nor.append(Vector3.UP)
	for i in nx:
		for j in nz:
			var a := i * (nz + 1) + j
			var b := a + 1
			var c := a + (nz + 1)
			var d := c + 1
			if _clip.is_valid():
				var cx := lerpf(_x0, _x1, (i + 0.5) / nx)
				var cz := lerpf(-_zh, _zh, (j + 0.5) / nz)
				if not bool(_clip.call(cx, cz)):
					continue
			idx.append_array([a, c, b, b, c, d])  # 위에서 볼 때 시계 방향이 앞면(고도)
	# 서쪽 먼바다: 큰 판 하나(땅이 깊음)
	var base := pos.size()
	for p in [Vector2(-OUTER, -OUTER), Vector2(-OUTER, OUTER), Vector2(_x0, -OUTER), Vector2(_x0, OUTER)]:
		pos.append(Vector3(p.x, 0.0, p.y))
		uv.append(Vector2(-1.0, 0.0))
		nor.append(Vector3.UP)
	idx.append_array([base, base + 2, base + 1, base + 1, base + 2, base + 3])
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = pos
	arr[Mesh.ARRAY_NORMAL] = nor
	arr[Mesh.ARRAY_TEX_UV] = uv
	arr[Mesh.ARRAY_INDEX] = idx
	var am := ArrayMesh.new()
	am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	am.custom_aabb = AABB(Vector3(-OUTER, -2.0, -OUTER), Vector3(OUTER * 2.0 + _x1, 4.0, OUTER * 2.0))
	mesh = am
	tris = idx.size() / 3


## 물높이(땅 단위)
func set_level(lvl_u: float) -> void:
	level_u = lvl_u
	position.y = lvl_u * U


func set_colors(deep: Color, sky: Color) -> void:
	var m := material_override as ShaderMaterial
	m.set_shader_parameter("deep_color", deep)
	m.set_shader_parameter("sky_color", sky)
