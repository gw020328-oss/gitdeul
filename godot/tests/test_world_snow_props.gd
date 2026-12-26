extends TestCase
## 눈은 겨울 들녘에만(GD-46, 12월 26일): 다른 구역이 빌려 쓰는 들녘의 물건(탐조대, 농막, 정자, 돌, 풀)에 눈과 서리가 없고, 지붕은 그대로 있음. 화면 없이 돎.


func _snow_tris(m: Mesh) -> int:
	var n := 0
	for i in m.get_surface_count():
		var arr := m.surface_get_arrays(i)
		var idx: PackedInt32Array = arr[Mesh.ARRAY_INDEX]
		var col: PackedColorArray = arr[Mesh.ARRAY_COLOR]
		n += (idx.size() - PropLook._no_snow(idx, col).size()) / 3
	return n


## 지붕의 윗면이 덮는 넓이(위에서 본 세모 넓이의 합, 높이의 절반 위)
func _roof(m: Mesh) -> float:
	var out := 0.0
	var bb := m.get_aabb()
	for i in m.get_surface_count():
		var arr := m.surface_get_arrays(i)
		var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		var idx: PackedInt32Array = arr[Mesh.ARRAY_INDEX]
		for t in range(0, idx.size(), 3):
			var a := v[idx[t]]
			var c := (v[idx[t + 2]] - a).cross(v[idx[t + 1]] - a)
			if absf(c.y) > c.length() * 0.5 and a.y > bb.position.y + bb.size.y * 0.6:
				out += absf(c.y) * 0.25
	return out


func test_눈은_들녘에만() -> bool:
	var main: Node = add_node((load("res://main.tscn") as PackedScene).instantiate())
	main.name = "Main"
	Game.new_game("", "")
	await frames(2)
	var world = main.get_node("World")
	world.build("field")
	for nm in PropLook.SNOW_CAPS:
		ok(_snow_tris(world.scatter.meshes[nm]) > 20, "들녘의 %s 에는 눈이 있음" % nm)
	for zid in ["stream", "forest", "coast"]:
		world.build(zid)
		var sc: Scatter = world.scatter
		for nm in sc.props:
			if sc.props[nm].has("mesh") or not sc.meshes.has(nm) or nm == "wire":
				continue
			var m: Mesh = sc.meshes[nm]
			for i in m.get_surface_count():
				var mat := m.surface_get_material(i) as ShaderMaterial
				if mat != null and mat.shader == PropLook.PROP_SHADER:
					eq(float(mat.get_shader_parameter("frost_amt")), 0.0, "%s %s: 서리 없음" % [zid, nm])
					eq(float(mat.get_shader_parameter("no_snow_auto")), 1.0, "%s %s: 흰 데를 눈으로 바꾸지 않음" % [zid, nm])
			if nm in PropLook.SNOW_CAPS:
				eq(_snow_tris(m), 0, "%s %s: 얹힌 눈이 없음" % [zid, nm])
				ok(_roof(m) > 3.0, "%s %s: 지붕은 그대로 (%.1f m2)" % [zid, nm, _roof(m)])
	Game.new_game("", "")
	return true
