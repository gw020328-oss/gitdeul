extends TestCase
## glb 가져오기 기본값(tools/import/glb_import.gd). 시험용 물건 셋(tests/fixtures/glb)으로 봄.
## 물건은 저장소의 game/demo_models/props/field/(main 136bb3b)에서 복사함. 물건이 바뀌어도 이 시험이 흔들리지 않게 따로 둠.

const FILES := ["bush", "farm_hut", "grass_tuft"]


func test_꼭짓점_빛깔을_씀() -> bool:
	for f in FILES:
		var scene: Node = (load("res://tests/fixtures/glb/%s.glb" % f) as PackedScene).instantiate()
		var surfaces := 0
		for mi in scene.find_children("*", "MeshInstance3D", true, false):
			if str(mi.name).ends_with("-colonly"):
				fail("%s: -colonly가 보이는 그물로 남음" % f)
			var m: Mesh = mi.mesh
			for s in m.get_surface_count():
				if not (m.surface_get_format(s) & Mesh.ARRAY_FORMAT_COLOR):
					continue
				surfaces += 1
				var mat := m.surface_get_material(s) as BaseMaterial3D
				ok(mat != null and mat.vertex_color_use_as_albedo, "%s 조각 %d: 꼭짓점 빛깔을 바탕빛으로" % [f, s])
				ok(mat != null and mat.vertex_color_is_srgb, "%s 조각 %d: sRGB 표시" % [f, s])
		ok(surfaces > 0, "%s: 빛깔이 든 조각이 있음" % f)
		scene.free()
	return true


## 들인 빛깔이 glb 원본(선형)을 sRGB로 바꾼 값인지 봄. 원본은 GLTFDocument로 직접 읽음.
## 가져오기가 꼭짓점 차례를 바꾸므로 빛깔 갈래마다 값을 정렬해 견줌
func test_빛깔은_sRGB로_바뀜() -> bool:
	var raw := _raw_colors("res://tests/fixtures/glb/bush.glb")
	var scene: Node = (load("res://tests/fixtures/glb/bush.glb") as PackedScene).instantiate()
	var mi: MeshInstance3D = scene.find_children("*", "MeshInstance3D", true, false)[0]
	var got: PackedColorArray = mi.mesh.surface_get_arrays(0)[Mesh.ARRAY_COLOR]
	eq(got.size(), raw.size(), "꼭짓점 수")
	var worst := 0.0
	for ch in 3:
		var a := PackedFloat32Array()
		var b := PackedFloat32Array()
		for c in got:
			a.append(c[ch])
		for c in raw:
			b.append(c.linear_to_srgb()[ch])
		a.sort()
		b.sort()
		for i in mini(a.size(), b.size()):
			worst = maxf(worst, absf(a[i] - b[i]))
	near(worst, 0.0, 2.0 / 255.0, "가장 큰 어긋남(8비트 두 칸 안)")
	scene.free()
	return true


func test_멀리서_쓸_낮은_판이_남음() -> bool:
	var scene: Node = (load("res://tests/fixtures/glb/farm_hut.glb") as PackedScene).instantiate()
	var mi: MeshInstance3D = scene.find_children("*", "MeshInstance3D", true, false)[0]
	var info := RenderingServer.mesh_get_surface(mi.mesh.get_rid(), 0)
	ok(info.get("lods", []).size() > 0, "LOD가 있음")
	scene.free()
	return true


func test_충돌_모양() -> bool:
	var scene: Node = (load("res://tests/fixtures/glb/farm_hut.glb") as PackedScene).instantiate()
	ok(scene.find_children("*", "StaticBody3D", true, false).size() > 0, "-colonly가 충돌체가 됨")
	scene.free()
	return true


func _raw_colors(path: String) -> PackedColorArray:
	var doc := GLTFDocument.new()
	var st := GLTFState.new()
	doc.append_from_file(ProjectSettings.globalize_path(path), st)
	var root := doc.generate_scene(st)
	var out := PackedColorArray()
	for mi in root.find_children("*", "MeshInstance3D", true, false):
		if not str(mi.name).ends_with("-colonly"):
			out = mi.mesh.surface_get_arrays(0)[Mesh.ARRAY_COLOR]
			break
	root.free()
	return out
