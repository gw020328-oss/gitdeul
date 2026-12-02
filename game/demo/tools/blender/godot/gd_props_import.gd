@tool
extends EditorScenePostImport
# 깃들 물건(glb)을 고도로 들일 때 한 번 도는 스크립트. 블렌더 틀(game/demo/tools/blender)이 만든 glb 에 쓴다.
#
# 하는 일: 재질 이름이 gd_ 로 시작하면 꼭짓점 빛깔을 바탕빛으로 쓰게 한다(vertex_color_use_as_albedo).
# 까닭: 고도 4.7.2 의 glTF 읽기(modules/gltf/gltf_document.cpp)는 한 그물 안에서 재질을 읽은 뒤에 COLOR_0 를 본다.
#       그래서 그물의 첫 조각이 쓰는 재질(gd_vertex_matte)은 이 표시가 꺼진 채로 들어와 물건이 하얗게 보인다.
#       둘째 조각부터(gd_glow)는 켜진다. 2026년 12월 2일에 고도 4.7.2 로 확인함.
#
# 쓰는 법: project.godot 에 아래를 넣으면 모든 glb 가 이 스크립트를 거친다(프로젝트 설정 > 가져오기 기본값 > Scene 과 같다).
#   [importer_defaults]
#   scene={ "import_script/path": "res://tools/gd_props_import.gd" }
# 이 파일의 자리를 바꾸면 위 경로도 바꾼다.

func _post_import(scene: Node) -> Object:
	_fix(scene)
	return scene

func _fix(n: Node) -> void:
	if n is MeshInstance3D and n.mesh:
		var m: Mesh = n.mesh
		for s in m.get_surface_count():
			var mat := m.surface_get_material(s) as BaseMaterial3D
			if mat and str(mat.resource_name).begins_with("gd_") and (m.surface_get_format(s) & Mesh.ARRAY_FORMAT_COLOR):
				mat.vertex_color_use_as_albedo = true
				mat.vertex_color_is_srgb = false        # glTF 의 COLOR_0 는 선형이다
	for c in n.get_children():
		_fix(c)
