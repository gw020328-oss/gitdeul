extends TestCase
## tools/run_window.py의 종료 코드 읽기와 시간 넘김을, 고도 대신 가짜 실행 파일로 봄. 창을 띄우지 않음(--visible 길).
## run_window.py는 맥 전용(open, ioreg, 잠금 fcntl)이고 이 시험은 sh 가짜 실행 파일을 쓰므로, 맥이 아니거나 python3가 없으면 건너뜀(실패가 아님. 건너뛴 수는 결과 줄 끝에 나옴).

var DIR := "user://test_tools_window_%d" % OS.get_process_id()


## 못 도는 환경이면 건너뜀을 알리고 ""를 돌려줌(각 시험은 ""면 바로 끝냄)
func _py() -> String:
	if OS.get_name() != "macOS":
		skip("run_window.py는 맥 전용이라 %s에서는 안 돎" % OS.get_name())
		return ""
	var out := []
	if OS.execute("python3", ["-c", "pass"], out, true) != 0:
		skip("python3가 없음")
		return ""
	return "python3"


## 이 시험이 쓰는 잠금 파일. 진짜 잠금($TMPDIR/gitdeul_godot_window.lock)을 건드리지 않음
func _lock() -> String:
	return ProjectSettings.globalize_path(DIR.path_join("window.lock"))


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
	OS.set_environment("GD_WINDOW_LOCK", _lock())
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
	OS.unset_environment("GD_WINDOW_LOCK")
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
	OS.unset_environment("GD_WINDOW_LOCK")
	return true


func test_손이_닿는_중이면_미룸() -> bool:
	var py := _py()
	if py == "":
		return true
	OS.set_environment("GODOT", _fake("never.sh", 'echo 불리면_안됨; echo EXIT_CODE=0'))
	OS.set_environment("GD_WINDOW_LOCK", _lock())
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
	OS.unset_environment("GD_WINDOW_LOCK")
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
	OS.set_environment("GD_WINDOW_LOCK", _lock())
	var script := ProjectSettings.globalize_path("res://tools/run_window.py")
	var cmd := '"%s" -B "%s" --visible --idle=0 -- --path x >/dev/null & "%s" -B "%s" --visible --idle=0 -- --path x >/dev/null & wait' % [py, script, py, script]
	OS.execute("sh", ["-c", cmd], [], true)
	var lines := FileAccess.get_file_as_string(log_path).strip_edges().split("\n")
	eq(Array(lines), ["start", "end", "start", "end"], "두 호출이 겹치지 않고 차례로 돎")
	_rm()
	OS.unset_environment("GODOT")
	OS.unset_environment("GD_WINDOW_LOCK")
	return true


## 손 안 댈 때를 기다리는 동안 잠금을 쥐지 않음: 기다리는 run_window를 띄워 두고, 그사이 다른 프로세스가 같은 잠금 파일을 바로 얻을 수 있어야 함
func test_기다리는_동안_잠금을_안_쥠() -> bool:
	var py := _py()
	if py == "":
		return true
	DirAccess.make_dir_recursive_absolute(DIR)
	OS.set_environment("GODOT", _fake("never2.sh", "echo EXIT_CODE=0"))
	OS.set_environment("GD_WINDOW_LOCK", _lock())
	var script := ProjectSettings.globalize_path("res://tools/run_window.py")
	var orch := """
import fcntl, subprocess, sys, time
w = subprocess.Popen([sys.executable, '-B', sys.argv[1], '--visible', '--idle=99999999', '--wait=5', '--', '--path', 'x'], stdout=subprocess.PIPE, stderr=subprocess.STDOUT)
time.sleep(1.5)
f = open(sys.argv[2], 'a+')
try:
    fcntl.flock(f, fcntl.LOCK_EX | fcntl.LOCK_NB)
    print('FREE')
except OSError:
    print('HELD')
w.wait()
print('rc=%d' % w.returncode)
"""
	var out := []
	OS.execute(py, ["-B", "-c", orch, script, _lock()], out, true)
	var text := "".join(out)
	ok(text.contains("FREE"), "기다리는 동안 잠금이 비어 있음: " + text)
	ok(text.contains("rc=75"), "끝내 못 띄우면 75: " + text)
	_rm()
	OS.unset_environment("GODOT")
	OS.unset_environment("GD_WINDOW_LOCK")
	return true


## 다른 프로세스가 진짜 잠금을 쥐고 있어도 이 시험들은 바로 끝남(시험은 따로 둔 잠금 파일만 씀)
func test_진짜_잠금을_쥐어도_시험은_빠름() -> bool:
	var py := _py()
	if py == "":
		return true
	DirAccess.make_dir_recursive_absolute(DIR)
	OS.set_environment("GODOT", _fake("quick.sh", "echo EXIT_CODE=0"))
	OS.set_environment("GD_WINDOW_LOCK", _lock())
	var script := ProjectSettings.globalize_path("res://tools/run_window.py")
	# 진짜 잠금(기본 자리 $TMPDIR/gitdeul_godot_window.lock)을 쥔 프로세스를 흉내 냄. 시험 전용 TMPDIR을 줘서 진짜 파일은 건드리지 않음.
	# 자식에게는 GD_WINDOW_LOCK(시험이 따로 둔 잠금)도 가므로, 진짜 자리를 읽지 않으면 막히지 않음
	var tmp := ProjectSettings.globalize_path(DIR)
	var held := tmp.path_join("gitdeul_godot_window.lock")
	var orch := """
import fcntl, os, subprocess, sys, time
f = open(sys.argv[2], 'a+')
fcntl.flock(f, fcntl.LOCK_EX)
t0 = time.time()
env = dict(os.environ, TMPDIR=os.path.dirname(sys.argv[2]))
r = subprocess.run([sys.executable, '-B', sys.argv[1], '--visible', '--idle=0', '--', '--path', 'x'], capture_output=True, text=True, env=env, timeout=20)
print('rc=%d %.1f' % (r.returncode, time.time() - t0))
"""
	var out := []
	OS.execute(py, ["-B", "-c", orch, script, held], out, true)
	var text := "".join(out).strip_edges()
	ok(text.begins_with("rc=0"), "다른 잠금이 잡혀 있어도 호출이 끝남: " + text)
	var secs := float(text.split(" ")[-1]) if text.contains(" ") else 99.0
	ok(secs < 5.0, "몇 초 안에 끝남: " + text)
	_rm()
	OS.unset_environment("GODOT")
	OS.unset_environment("GD_WINDOW_LOCK")
	return true
