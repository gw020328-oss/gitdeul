extends SceneTree
## 시험 달리개. tests/ 아래(하위 폴더 포함, fixtures 제외)의 test_*.gd를 모두 찾아 돎.
##   godot --headless --path godot --script res://tests/run.gd
##   godot --headless --path godot --script res://tests/run.gd -- --only=core    (파일 이름에 core가 든 것만)
## 실패가 하나라도 있으면 1, 없으면 0으로 끝남.
## 구문 오류로 이 달리개 자체가 돌지 못하면 고도는 0으로 끝나므로, 늘 tools/check.sh로 돌림(godot/README.md).

const ROOT := "res://tests"
const SKIP_DIRS := ["fixtures"]

var files_run := 0
var tests_run := 0
var passed := 0
var failed := 0


func _initialize() -> void:
	var only := ""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--only="):
			only = a.substr(7)
	var files := _find(ROOT)
	files.sort()
	await process_frame   # root가 나무에 들어간 뒤에 시작함
	for f in files:
		if only != "" and not f.get_file().contains(only):
			continue
		await _run_file(f)
	if files_run == 0:
		failed += 1
		printerr("FAIL 돌린 시험 파일이 없음")
	print("결과: 파일 %d, 시험 %d, 확인 %d 통과, %d 실패" % [files_run, tests_run, passed, failed])
	quit(1 if failed > 0 else 0)


func _find(dir: String) -> Array[String]:
	var out: Array[String] = []
	for d in DirAccess.get_directories_at(dir):
		if d not in SKIP_DIRS and not d.begins_with("."):
			out.append_array(_find(dir.path_join(d)))
	for f in DirAccess.get_files_at(dir):
		if f.begins_with("test_") and f.ends_with(".gd"):
			out.append(dir.path_join(f))
	return out


func _run_file(path: String) -> void:
	files_run += 1
	print("- ", path.trim_prefix(ROOT + "/"))
	var script := load(path) as GDScript
	if script == null or not script.can_instantiate():
		failed += 1
		printerr("  FAIL %s: 못 읽음(구문 오류?)" % path)
		return
	var case = script.new()
	if not (case is TestCase):
		failed += 1
		printerr("  FAIL %s: TestCase를 extends 하지 않음" % path)
		return
	case.tree = self
	for m in script.get_script_method_list():
		var name: String = m["name"]
		if not name.begins_with("test_"):
			continue
		tests_run += 1
		case.current = name
		var r = await case.call(name)
		if r != true:
			failed += 1
			printerr("  FAIL %s: 끝까지 못 돎(실행 오류이거나 return true가 빠짐)" % name)
		case._cleanup()
	passed += case.passed
	failed += case.failed
