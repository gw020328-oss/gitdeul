#!/usr/bin/env python3
"""화면을 뺏지 않고 고도로 그림을 찍거나 빠르기를 재는 길(G8). 맥에서 고도 앱을 `open -g -j`로 숨겨 띄움.

  godot/tools/run_window.sh [--timeout=60] [--visible] -- <고도 명령줄 인자...>
  예: godot/tools/run_window.sh -- --path godot --resolution 1920x1080 --fixed-fps 30 --script res://tools/snap.gd -- --out=/tmp/a.png --mode=walk

하는 일
- `open -g -j -W -n /Applications/Godot.app --stdout .. --stderr .. --args <인자>`로 띄움. 앞에 있는 앱이 바뀌지 않고, 창이 사용자 눈앞에 뜨지 않음
  (-g는 앞으로 가져오지 않음, -j는 숨겨서 띄움, -n은 새 사본, -W는 끝날 때까지 기다림)
- 숨긴 창에서는 고도가 그리지 않으므로(가려진 창은 그리지 않음) `--hidden`을 인자 끝에 붙여 줌. 도구(snap.gd, shots.gd, bench.gd)가 이것을 보고 force_draw로 그림
- open은 앱의 종료 코드를 돌려주지 못해서, 도구가 마지막 줄에 찍는 `EXIT_CODE=n`을 읽어 이 명령의 종료 코드로 삼음. 그 줄이 없으면 1
- 시간(--timeout, 기본 60초)이 넘으면 앱을 죽이고 124로 끝남
- 고도의 출력(stdout과 stderr)은 끝난 뒤 이 명령의 stdout으로 냄
- `--visible`을 주면 예전 길(앱을 그냥 띄움. 화면을 뺏음). 맥이 아니거나 고도 앱을 못 찾아도 이 길로 감
- 고도 앱의 자리는 GODOT_APP 환경 변수, 없으면 `godot`(GODOT 환경 변수로 바꿈)의 실제 자리에서 찾음

끝나는 값: 도구가 낸 값(0, 1, 2), 시간 넘김 124, 끝 표시가 없으면 1.
"""
import os
import re
import shutil
import signal
import subprocess
import sys
import tempfile
import time
import uuid
from pathlib import Path

EXIT_RE = re.compile(r"^EXIT_CODE=(-?\d+)\s*$", re.M)


def godot_binary() -> str:
    return os.environ.get("GODOT", "godot")


def find_app():
    """고도 앱 번들(.app)의 자리. 못 찾으면 None"""
    env = os.environ.get("GODOT_APP")
    if env and Path(env).is_dir():
        return env
    exe = shutil.which(godot_binary())
    if exe:
        real = os.path.realpath(exe)
        m = re.match(r"(.*\.app)/Contents/MacOS/", real)
        if m:
            return m.group(1)
    return None


def run(godot_args, timeout: float = 60.0, visible: bool = False):
    """고도를 돌려 (종료 코드, 출력)을 돌려줌. godot_args에는 `--`가 있어도 되고 없어도 됨"""
    args = list(godot_args)
    # open으로 띄운 앱은 이 명령의 작업 폴더를 모르므로 상대 자리를 절대 자리로 바꿈
    for i, a in enumerate(args):
        if a == "--path" and i + 1 < len(args):
            args[i + 1] = os.path.abspath(args[i + 1])
        elif a.startswith("--out="):
            args[i] = "--out=" + os.path.abspath(a[6:])
    app = None if (visible or sys.platform != "darwin") else find_app()
    if app is None:
        # 예전 길: 그냥 띄움(맥에서는 화면을 뺏음). --hidden은 붙이지 않음(보이는 창은 저절로 그림)
        p = subprocess.Popen([godot_binary()] + args, stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True, start_new_session=True)
        try:
            out, _ = p.communicate(timeout=timeout)
        except subprocess.TimeoutExpired:
            os.killpg(p.pid, signal.SIGKILL)
            out, _ = p.communicate()
            return 124, (out or "") + "\n시간 넘김(%d초)\n" % timeout
        m = EXIT_RE.findall(out)
        return (int(m[-1]) if m else p.returncode), out
    if "--" not in args:
        args.append("--")
    run_id = uuid.uuid4().hex[:12]
    args += ["--hidden", "--run-id=" + run_id]
    with tempfile.TemporaryDirectory(prefix="gd_window_") as tmp:
        log = Path(tmp) / "out.txt"
        log.write_text("")
        cmd = ["open", "-g", "-j", "-W", "-n", app, "--stdout", str(log), "--stderr", str(log), "--args"] + args
        p = subprocess.Popen(cmd, stdout=subprocess.DEVNULL, stderr=subprocess.PIPE, text=True, start_new_session=True)
        timed_out = False
        try:
            p.wait(timeout=timeout)
        except subprocess.TimeoutExpired:
            timed_out = True
            subprocess.run(["pkill", "-f", "run-id=" + run_id], check=False)
            time.sleep(0.5)
            subprocess.run(["pkill", "-9", "-f", "run-id=" + run_id], check=False)
            try:
                os.killpg(p.pid, signal.SIGKILL)
            except OSError:
                pass
            p.wait()
        out = log.read_text(errors="replace")
        err = (p.stderr.read() if p.stderr else "") or ""
    if err.strip():
        out += "\nopen: " + err.strip() + "\n"
    if timed_out:
        return 124, out + "\n시간 넘김(%d초)\n" % timeout
    m = EXIT_RE.findall(out)
    if not m:
        return 1, out + "\n끝 표시(EXIT_CODE=)가 없음: 고도가 도중에 죽었거나 도구가 끝내지 못함\n"
    return int(m[-1]), out


def main(argv=None) -> int:
    argv = list(sys.argv[1:] if argv is None else argv)
    timeout, visible = 60.0, False
    while argv and argv[0].startswith("--") and argv[0] != "--":
        a = argv.pop(0)
        if a.startswith("--timeout="):
            timeout = float(a.split("=", 1)[1])
        elif a == "--visible":
            visible = True
        else:
            sys.stderr.write("모르는 옵션: %s\n사용: run_window.sh [--timeout=60] [--visible] -- <고도 인자...>\n" % a)
            return 2
    if argv and argv[0] == "--":
        argv.pop(0)
    if not argv:
        sys.stderr.write("사용: run_window.sh [--timeout=60] [--visible] -- <고도 인자...>\n")
        return 2
    code, out = run(argv, timeout, visible)
    sys.stdout.write(out)
    return code


if __name__ == "__main__":
    sys.dont_write_bytecode = True
    sys.exit(main())
