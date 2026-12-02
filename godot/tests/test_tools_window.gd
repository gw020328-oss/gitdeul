extends TestCase
## tools/run_window.py의 종료 코드 읽기와 시간 넘김을, 고도 대신 가짜 실행 파일로 봄. 창을 띄우지 않음(--visible 길).
## python3가 없으면 건너뜀(출력에 알림).

var DIR := "user://test_tools_window_%d" % OS.get_process_id()


func _py() -> String:
	var out := []
	return "python3" if OS.execute("python3", ["-c", "pass"], out, true) == 0 else ""


func _fake(name: String, body: String) -> String:
	DirAccess.make_dir_recursive_absolute(DIR)
	var path := ProjectSettings.globalize_path(DIR.path_join(name))
	var f := FileAccess.open(path, FileAccess.WRITE)
	f.store_string("#!/bin/sh\n" + body + "\n")
	f.close()
	OS.execute("chmod", ["+x", path], [], true)
	return path


func _run(py: String, fake: String, extra: Array) -> Dictionary:
	OS.set_environment("GODOT", fake)
	var out := []
	var script := ProjectSettings.globalize_path("res://tools/run_window.py")
	var code := OS.execute(py, ["-B", script, "--visible", "--idle=0"] + extra + ["--", "--path", "x"], out, true)
	return {"code": code, "text": "".join(out)}


func _rm() -> void:
	for f in DirAccess.get_files_at(DIR):
		DirAccess.remove_absolute(DIR.path_join(f))
	DirAccess.remove_absolute(DIR)


func test_종료_표시를_읽음() -> bool:
	var py := _py()
	if py == "":
		print("  건너뜀: python3가 없음")
		return true
	var r := _run(py, _fake("ok.sh", 'echo "hello $@"; echo EXIT_CODE=0'), [])
	eq(r["code"], 0, "표시가 0이면 0")
	ok(r["text"].contains("hello --path"), "출력을 그대로 냄")
	r = _run(py, _fake("two.sh", 'echo EXIT_CODE=2'), [])
	eq(r["code"], 2, "표시가 2면 2")
	r = _run(py, _fake("late.sh", 'echo EXIT_CODE=1; echo EXIT_CODE=0'), [])
	eq(r["code"], 0, "마지막 표시를 따름")
	_rm()
	OS.unset_environment("GODOT")
	return true


func test_시간_넘김은_124() -> bool:
	var py := _py()
	if py == "":
		return true
	var t0 := Time.get_ticks_msec()
	var r := _run(py, _fake("hang.sh", "sleep 20"), ["--timeout=1"])
	eq(r["code"], 124, "시간이 넘으면 124")
	ok(Time.get_ticks_msec() - t0 < 10000, "20초를 기다리지 않고 죽임")
	ok(r["text"].contains("시간 넘김"), "알림")
	_rm()
	OS.unset_environment("GODOT")
	return true


func test_손이_닿는_중이면_미룸() -> bool:
	var py := _py()
	if py == "":
		return true
	OS.set_environment("GODOT", _fake("never.sh", 'echo 불리면_안됨; echo EXIT_CODE=0'))
	var out := []
	var script := ProjectSettings.globalize_path("res://tools/run_window.py")
	# 99999999초 넘게 손을 안 대야 띄운다고 하면 늘 미룸. 1초만 기다림
	var t0 := Time.get_ticks_msec()
	var code := OS.execute(py, ["-B", script, "--visible", "--idle=99999999", "--wait=1", "--", "--path", "x"], out, true)
	var text := "".join(out)
	eq(code, 75, "미루면 75")
	ok(not text.contains("불리면_안됨"), "미룰 때는 고도를 부르지 않음")
	ok(text.contains("미뤘음"), "알림")
	ok(Time.get_ticks_msec() - t0 < 15000, "오래 기다리지 않음")
	_rm()
	OS.unset_environment("GODOT")
	return true


func test_손_안_댄_시간을_읽음() -> bool:
	var py := _py()
	if py == "":
		return true
	var out := []
	var code := OS.execute(py, ["-B", "-c", "import sys; sys.path.insert(0, sys.argv[1]); import run_window as r; v = r.idle_seconds(); print('NONE' if v is None else v)", ProjectSettings.globalize_path("res://tools")], out, true)
	eq(code, 0, "읽기 실행: " + "".join(out))
	var t := "".join(out).strip_edges()
	ok(t == "NONE" or float(t) >= 0.0, "숫자나 NONE: " + t)
	return true


func test_창은_한_번에_하나만() -> bool:
	var py := _py()
	if py == "":
		return true
	var log_path := ProjectSettings.globalize_path(DIR.path_join("order.txt"))
	var fake := _fake("slow.sh", 'echo start >> "%s"; sleep 1; echo end >> "%s"; echo EXIT_CODE=0' % [log_path, log_path])
	OS.set_environment("GODOT", fake)
	var script := ProjectSettings.globalize_path("res://tools/run_window.py")
	var cmd := '"%s" -B "%s" --visible --idle=0 -- --path x >/dev/null & "%s" -B "%s" --visible --idle=0 -- --path x >/dev/null & wait' % [py, script, py, script]
	OS.execute("sh", ["-c", cmd], [], true)
	var lines := FileAccess.get_file_as_string(log_path).strip_edges().split("\n")
	eq(Array(lines), ["start", "end", "start", "end"], "두 호출이 겹치지 않고 차례로 돎")
	_rm()
	OS.unset_environment("GODOT")
	return true
