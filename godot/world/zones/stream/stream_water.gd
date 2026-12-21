class_name StreamWater
extends RefCounted
## 봄 냇가의 물 그물과 물빛. 웹 판 world3d.js(615df0a)의 brookWaterMesh 를 옮김.
##
## 물 높이보다 낮은 땅 세모만 평평한 물로 만들고(들녘과 같은 길), 꼭짓점마다
## 깊이(물 높이 - 땅 높이, 땅 단위), 흐르는 쪽, 빠르기를 구워 넣음. 셰이더(brook_water.gdshader)가 빛깔과 맑기를 정함.
##
## 이웃(G6)이 부르는 것: StreamWater.fish_look(brook, height_fn, x_m, z_m, y_m) 아래 글 참고

const SHADER := preload("res://world/zones/stream/brook_water.gdshader")
const U := 2.7

## 물고기가 비쳐 보이는 가장 깊은 곳(물 위에서 아래로 m). 이보다 깊으면 물빛에 거의 묻힘
const FISH_VISIBLE_DEPTH_M := 0.6

## 물의 재질 하나(판과 둘레가 함께 씀). caustics 가 거짓이면 어른거리는 빛을 끔(폰 낮음)
static func material(caustics := true, rich := false) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	if rich:
		# 촘촘한 질감(GD-46 세 구역): 잔물결 층(12)을 흐르는 쪽으로 흘림. 폰 낮음은 끔(품질 단계의 rich)
		m.set_shader_parameter("rich_on", 1.0)
		m.set_shader_parameter("rich_alb", PropLook.RICH_ALB)
		m.set_shader_parameter("rich_nrm", PropLook.RICH_NRM)
	m.shader = SHADER
	m.set_shader_parameter("ripple", ripple_texture())
	m.set_shader_parameter("wave_nm", WaterTex.normal_map())
	m.set_shader_parameter("shallow_color", StreamLooks.WATER_SHALLOW)
	m.set_shader_parameter("deep_color", StreamLooks.WATER_DEEP)
	m.set_shader_parameter("foam_color", StreamLooks.WATER_FOAM)
	m.set_shader_parameter("caustics", 1.0 if caustics else 0.0)
	m.set_shader_parameter("unit", U)
	m.render_priority = 1
	return m


## 물결 잡음 그림(64x64, 이음매 없이 되풀이됨). 파일이 아니라 재질을 만들 때 지음(구역을 지을 때 한 번).
## 정적 변수에 붙들어 두면 끝날 때 새므로 두지 않음. R 과 G 가 서로 다른 잡음
static func ripple_texture() -> ImageTexture:
	var n := 64
	var img := Image.create(n, n, true, Image.FORMAT_RGB8)
	for y in n:
		for x in n:
			var r := _tile_noise(x, y, n, 8, 11.0) * 0.65 + _tile_noise(x, y, n, 16, 37.0) * 0.35
			var g := _tile_noise(x, y, n, 8, 53.0) * 0.65 + _tile_noise(x, y, n, 16, 71.0) * 0.35
			img.set_pixel(x, y, Color(r, g, 0.5))
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)


## 이음매 없는 값 잡음: 격자 cells 칸이 그림 한 장에 꼭 맞게 되풀이됨
static func _tile_noise(x: int, y: int, n: int, cells: int, seed: float) -> float:
	var fx := float(x) / n * cells
	var fy := float(y) / n * cells
	var ix := floori(fx)
	var iy := floori(fy)
	var u := fx - ix
	var v := fy - iy
	u = u * u * (3.0 - 2.0 * u)
	v = v * v * (3.0 - 2.0 * v)
	var h := func(a: int, b: int) -> float:
		return WorldNoise.hash2(float(posmod(a, cells)) + seed, float(posmod(b, cells)) + seed * 0.37)
	return lerpf(lerpf(h.call(ix, iy), h.call(ix + 1, iy), u), lerpf(h.call(ix, iy + 1), h.call(ix + 1, iy + 1), u), v)


## 물 그물. vx, vz, vh 는 땅의 꼭짓점(땅 단위), tris 는 세모(꼭짓점 번호 셋씩, 웹 판 차례).
## 물 높이 wl 보다 낮은 꼭짓점이 있는 세모만 넣음. 물이 없으면 null
static func build_mesh(brook: StreamBrook, vx: PackedFloat32Array, vz: PackedFloat32Array, vh: PackedFloat32Array, tris: PackedInt32Array) -> ArrayMesh:
	var wl := brook.wl
	var pos := PackedVector3Array()
	var uv := PackedVector2Array()
	var uv2 := PackedVector2Array()
	var cache := {}
	for i in range(0, tris.size(), 3):
		var a := tris[i]
		var b := tris[i + 1]
		var c := tris[i + 2]
		if minf(vh[a], minf(vh[b], vh[c])) >= wl + 0.004:
			continue
		for v in [a, c, b]:  # 고도는 시계 방향이 앞면(땅과 같이 뒤집음)
			var bake: Array = cache.get(v, [])
			if bake.is_empty():
				bake = bake_point(brook, vx[v], vz[v], vh[v])
				cache[v] = bake
			pos.append(Vector3(vx[v], wl, vz[v]) * U)
			uv.append(bake[0])
			uv2.append(bake[1])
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
	arr[Mesh.ARRAY_TEX_UV2] = uv2
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	return m


## 한 점에 굽는 값: [흐르는 쪽 Vector2(fx, fz), Vector2(깊이(땅 단위), 빠르기)]
static func bake_point(brook: StreamBrook, x: float, z: float, ground: float) -> Array:
	var dep := maxf(0.0, brook.wl - ground)
	var b := brook.at(x, z)
	return [Vector2(b.fx, b.fz), Vector2(dep, StreamBrook.water_speed(b, dep))]


## 물고기가 그 자리에서 어떻게 보이나. 자리와 높이는 미터, height_fn(x_m, z_m) 은 땅 높이(m)를 돌려줌(WorldRoot.height_at).
## 돌려주는 것
##   water_y   물 높이(m)              depth   물고기가 물 위에서 얼마나 아래에 있나(m, 물 밖이면 0)
##   bed_y     바닥 높이(m)            room    물고기가 설 수 있는 물의 깊이(m, 바닥에서 물 위까지)
##   tint      물고기 빛깔에 섞을 물빛(sRGB)      amount  섞는 양 0~0.75 (웹 판 stream_fish.js 와 같은 셈)
##   visible   물빛에 묻히지 않고 보이나(depth 가 FISH_VISIBLE_DEPTH_M 안)
static func fish_look(brook: StreamBrook, height_fn: Callable, x_m: float, z_m: float, y_m: float) -> Dictionary:
	var water_y := brook.wl * U
	var bed_y: float = height_fn.call(x_m, z_m)
	var depth := maxf(0.0, water_y - y_m)
	var k := 1.0 - exp(-6.5 * depth / U)
	return {
		"water_y": water_y, "bed_y": bed_y, "depth": depth, "room": maxf(0.0, water_y - bed_y),
		"tint": StreamLooks.WATER_SHALLOW.lerp(StreamLooks.WATER_DEEP, k),
		"amount": lerpf(0.35, 0.75, k) * k,
		"visible": depth <= FISH_VISIBLE_DEPTH_M,
	}
