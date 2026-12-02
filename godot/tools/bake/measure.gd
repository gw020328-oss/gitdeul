extends SceneTree
## 이웃 모형마다 면 묶음(surface), 재질, 뼈, 세모, 그리기 횟수 어림을 표로 냄(G5). 화면 없이 돎.
##   godot --headless --path godot --script res://tools/bake/measure.gd -- [--out=표.md]
## 그리기 횟수 어림: 면 묶음 하나가 보이는 그림에서 한 번, 그림자를 드리우면 그림자 갈래(2048 갈래 둘)마다 한 번씩 더.
## 한 마리가 가까이서 두 갈래에 걸리면 면 묶음 x 3, 한 갈래면 x 2, 그림자를 안 드리우면 x 1. 아래는 한 갈래(x 2)와 두 갈래(x 3)를 다 적음.
## 실제 센 값은 창을 띄운 재기(tools/bake/draws.gd)에서 나옴.

func _init() -> void:
	var out := ""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out = a.substr(6)
	var f := FileAccess.open("res://assets/animals/manifest.json", FileAccess.READ)
	var M: Dictionary = (JSON.parse_string(f.get_as_text()) as Dictionary)["models"]
	var lines := ["| 파일 | 그물 | 면 묶음 | 재질 | 뼈 | 세모 | 그리기(그림자 한 갈래) | 그리기(두 갈래) |", "|---|---:|---:|---:|---:|---:|---:|---:|"]
	var total := [0, 0, 0]
	for k in M.keys():
		var n: Node = (load("res://assets/animals/" + k) as PackedScene).instantiate()
		var meshes := 0
		var surfs := 0
		var mats := {}
		var tris := 0
		for mi in n.find_children("*", "MeshInstance3D", true, false):
			var m: Mesh = (mi as MeshInstance3D).mesh
			meshes += 1
			for s in m.get_surface_count():
				surfs += 1
				var mat := m.surface_get_material(s)
				mats[mat.get_rid() if mat else RID()] = true
				var arr := m.surface_get_arrays(s)
				var idx = arr[Mesh.ARRAY_INDEX]
				tris += (idx.size() if idx != null and idx.size() > 0 else (arr[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()) / 3
		var bones := 0
		for sk in n.find_children("*", "Skeleton3D", true, false):
			bones += (sk as Skeleton3D).get_bone_count()
		lines.append("| %s | %d | %d | %d | %d | %d | %d | %d |" % [k, meshes, surfs, mats.size(), bones, tris, surfs * 2, surfs * 3])
		total[0] += surfs
		total[1] += tris
		n.free()
	lines.append("")
	lines.append("합계: 면 묶음 %d, 세모 %d" % [total[0], total[1]])
	var text := "\n".join(lines)
	print(text)
	if out != "":
		var w := FileAccess.open(out, FileAccess.WRITE)
		w.store_string(text + "\n")
	quit(0)
