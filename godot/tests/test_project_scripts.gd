extends TestCase
## 프로젝트의 모든 .gd를 읽어 봄. 시험이 없는 스크립트의 구문 오류도 여기서 걸림.
## 편집기에서만 도는 스크립트(extends Editor...)는 게임으로 돌릴 때 읽을 수 없어 뺌. 그것들은 --import에서 걸림.

const SKIP_DIRS := [".godot", "addons"]


func test_모든_스크립트를_읽음() -> bool:
	var files := _find("res://")
	ok(files.size() > 5, "스크립트를 찾음(%d개)" % files.size())
	for f in files:
		if _editor_only(f):
			continue
		var s := load(f) as GDScript
		ok(s != null and s.can_instantiate(), "읽힘: " + f)
	return true


func _editor_only(path: String) -> bool:
	var head := FileAccess.get_file_as_string(path).substr(0, 600)
	return head.contains("extends Editor")


func _find(dir: String) -> Array[String]:
	var out: Array[String] = []
	for d in DirAccess.get_directories_at(dir):
		if d not in SKIP_DIRS and not d.begins_with("."):
			out.append_array(_find(dir.path_join(d)))
	for f in DirAccess.get_files_at(dir):
		if f.ends_with(".gd"):
			out.append(dir.path_join(f))
	return out
