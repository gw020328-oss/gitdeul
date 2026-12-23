extends SceneTree
## 시험 달리개. tests/ 아래(하위 폴더 포함, fixtures 제외)의 test_*.gd를 모두 찾아 돎.
##   godot --headless --path godot --script res://tests/run.gd
##   godot --headless --path godot --script res://tests/run.gd -- --only=core    (파일 이름에 core가 든 것만)
## 실패가 하나라도 있으면 1, 없으면 0으로 끝남.
## 구문 오류로 이 달리개 자체가 돌지 못하면 고도는 0으로 끝나므로, 늘 tools/check.sh로 돌림(godot/README.md).

const ROOT := "res://tests"
const SKIP_DIRS := ["fixtures"]
## 시험은 진짜 user://settings.cfg를 읽거나 쓰지 않음(여러 작업 사본이 같은 user://를 함께 씀). 시험마다 기본값의 설정으로 시작하고 이 프로세스만의 파일을 씀
var _settings_path := "user://test_run_settings_%d.cfg" % OS.get_process_id()
var _game: Node = null
var _real_settings: Variant = null

var files_run := 0
var tests_run := 0
var skipped := 0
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
	_sweep_stale()
	_game = root.get_node_or_null("Game")
	if _game != null:
		_real_settings = _game.get("settings")
	for f in files:
		if only != "" and not f.get_file().contains(only):
			continue
		await _run_file(f)
	if _game != null:
		_remove_settings_file()
		_game.set("settings", _real_settings)
	if files_run == 0:
		failed += 1
		printerr("FAIL 돌린 시험 파일이 없음")
	# 건너뛴 시험이 있을 때만 줄 맨 끝에 덧붙임(맥에서는 없어서 줄이 그대로임. 이 줄을 읽는 쪽이 앞부분만 보아도 같음)
	print("결과: 파일 %d, 시험 %d, 확인 %d 통과, %d 실패%s" % [files_run, tests_run, passed, failed, (", 건너뜀 %d" % skipped) if skipped > 0 else ""])
	await _let_audio_go()
	quit(1 if failed > 0 else 0)


## 소리 스레드가 멈춘 소리를 놓을 때까지 기다림. 플레이어 노드를 지워도 재생은 소리 스레드가 다음에 섞을 때(0.1초쯤 뒤)에야 놓임.
## 마지막 시험이 main.tscn을 지운 직후 끝내면 음악과 바람 소리가 남아 "resources still in use at exit" 오류 줄이 가끔 났음.
## 섞기를 한 번만 지나도 놓이지만 넉넉히 세 번을 기다림. 소리 장치가 섞지 않으면 3초 뒤 그냥 끝냄
func _let_audio_go() -> void:
	await process_frame   # queue_free로 지운 노드가 먼저 사라지게
	var mixes := 0
	var last := AudioServer.get_time_since_last_mix()
	var until := Time.get_ticks_msec() + 3000
	while mixes < 3 and Time.get_ticks_msec() < until:
		OS.delay_msec(1)
		var now := AudioServer.get_time_since_last_mix()
		if now < last:
			mixes += 1
		last = now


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
		_fresh_settings()
		var r = await case.call(name)
		if r != true:
			failed += 1
			printerr("  FAIL %s: 끝까지 못 돎(실행 오류이거나 return true가 빠짐)" % name)
		case._cleanup()
	passed += case.passed
	failed += case.failed
	skipped += case.skipped


## 시험 하나마다 설정을 기본값으로 되돌림(앞 시험이 막대 방식을 켜 두었거나 사람의 설정 파일이 있어도 같은 출발)
func _fresh_settings() -> void:
	if _game == null:
		return
	_remove_settings_file()
	var cls := load("res://core/settings.gd") as GDScript
	_game.set("settings", cls.new(_settings_path))
	_game.call("apply_graphics")


func _remove_settings_file() -> void:
	if FileAccess.file_exists(_settings_path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(_settings_path))


## 끝난 프로세스가 user://에 남긴 임시 자리를 치움(도구와 시험이 프로세스 번호를 붙여 쓰는 것들)
func _sweep_stale() -> void:
	var kit := load("res://tools/shots/shot_kit.gd") as GDScript
	if kit != null:
		kit.call("sweep_stale")
