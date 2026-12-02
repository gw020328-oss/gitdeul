@tool
extends EditorScenePostImport
## 모든 glb와 gltf를 들일 때 한 번 도는 스크립트. project.godot의 [importer_defaults] scene에 걸려 있음.
## 이 파일의 자리를 바꾸면 project.godot의 경로도 함께 바꿈. 주인은 G0(통합 차례에서만 고침).
##
## 하는 일: 꼭짓점 빛깔(COLOR_0)이 든 조각의 재질이 그 빛깔을 바탕빛으로 쓰게 함.
## 까닭: 고도 4.7.2의 glTF 읽기는 재질을 COLOR_0보다 먼저 읽어서, 그물의 첫 조각 재질은
##       vertex_color_use_as_albedo가 꺼진 채로 들어옴. 물건이 하얗게 보임(그림 방향 세션과 설계 세션이 12월 2일에 봄).
## 무늬 그림이 있는 모형(Meshy 두루미 등)에는 빛깔 자료가 없어 손대지 않음.
## 빛깔 공간 이야기는 아래 VERTEX_COLOR_AS_SRGB에.

## 참이면 꼭짓점 빛깔을 sRGB로 바꿔 넣고 재질의 vertex_color_is_srgb를 켬.
## glTF의 COLOR_0는 선형인데, Compatibility 렌더러가 이를 그대로 쓰면 빛깔이 짙고 어둡게 나옴.
## sRGB로 바꿔 넣고 표시를 켜면 Mobile에서는 셰이더가 되돌려 같은 빛깔이 되고, Compatibility에서도 맞음.
## G0의 시험 결과는 godot/README.md의 "렌더러" 단락.
const VERTEX_COLOR_AS_SRGB := true


func _post_import(scene: Node) -> Object:
	_fix(scene)
	return scene


func _fix(n: Node) -> void:
	if n is MeshInstance3D and n.mesh is ArrayMesh:
		n.mesh = fix_mesh(n.mesh)
	for c in n.get_children():
		_fix(c)


## 시험에서도 부르려고 static으로 둠
static func fix_mesh(m: ArrayMesh) -> ArrayMesh:
	var any := false
	for s in m.get_surface_count():
		if m.surface_get_format(s) & Mesh.ARRAY_FORMAT_COLOR:
			any = true
	if not any:
		return m
	if VERTEX_COLOR_AS_SRGB:
		m = _colors_to_srgb(m)
	for s in m.get_surface_count():
		if not (m.surface_get_format(s) & Mesh.ARRAY_FORMAT_COLOR):
			continue
		var mat := m.surface_get_material(s) as BaseMaterial3D
		if mat == null:
			continue
		mat.vertex_color_use_as_albedo = true
		mat.vertex_color_is_srgb = VERTEX_COLOR_AS_SRGB
	return m


## 조각마다 COLOR 값을 선형에서 sRGB로 바꾼 새 그물을 지음. 이름, 재질, 모양 키, 멀리서 쓸 낮은 판(LOD)을 그대로 옮김
static func _colors_to_srgb(m: ArrayMesh) -> ArrayMesh:
	var out := ArrayMesh.new()
	out.resource_name = m.resource_name
	out.blend_shape_mode = m.blend_shape_mode
	for b in m.get_blend_shape_count():
		out.add_blend_shape(m.get_blend_shape_name(b))
	for s in m.get_surface_count():
		var fmt := m.surface_get_format(s)
		var arrays := m.surface_get_arrays(s)
		var blends := m.surface_get_blend_shape_arrays(s)
		var lods := _surface_lods(m, s)
		if fmt & Mesh.ARRAY_FORMAT_COLOR:
			var cols: PackedColorArray = arrays[Mesh.ARRAY_COLOR]
			for i in cols.size():
				cols[i] = cols[i].linear_to_srgb()
			arrays[Mesh.ARRAY_COLOR] = cols
		# 자료 갈래 표시는 arrays에서 고도가 다시 정함. 압축 같은 그 밖의 표시만 그대로 넘김
		var keep := fmt & ~(Mesh.ARRAY_FORMAT_VERTEX | Mesh.ARRAY_FORMAT_NORMAL | Mesh.ARRAY_FORMAT_TANGENT | Mesh.ARRAY_FORMAT_COLOR | Mesh.ARRAY_FORMAT_TEX_UV | Mesh.ARRAY_FORMAT_TEX_UV2 | Mesh.ARRAY_FORMAT_BONES | Mesh.ARRAY_FORMAT_WEIGHTS | Mesh.ARRAY_FORMAT_INDEX | Mesh.ARRAY_FORMAT_BLEND_SHAPE_MASK)
		out.add_surface_from_arrays(m.surface_get_primitive_type(s), arrays, blends, lods, keep)
		out.surface_set_material(s, m.surface_get_material(s))
		out.surface_set_name(s, m.surface_get_name(s))
	return out


## 조각의 LOD 목록을 {거리: 색인} 꼴로 꺼냄(add_surface_from_arrays가 받는 꼴)
static func _surface_lods(m: ArrayMesh, s: int) -> Dictionary:
	var lods := {}
	var info := RenderingServer.mesh_get_surface(m.get_rid(), s)
	if not info.has("lods"):
		return lods
	var wide: bool = int(info.get("vertex_count", 0)) > 65535
	for l in info["lods"]:
		var raw: PackedByteArray = l["index_data"]
		var idx := PackedInt32Array()
		if wide:
			idx = raw.to_int32_array()
		else:
			var n := raw.size() / 2
			idx.resize(n)
			for i in n:
				idx[i] = raw.decode_u16(i * 2)
		lods[l["edge_length"]] = idx
	return lods
