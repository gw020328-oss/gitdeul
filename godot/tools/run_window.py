#!/usr/bin/env python3
"""화면을 뺏지 않고 고도로 그림을 찍거나 빠르기를 재는 길(G8). 맥에서 고도 앱을 `open -g -j`로 숨겨 띄움.

  godot/tools/run_window.sh [--timeout=60] [--idle=0] [--wait=3600] [--visible] -- <고도 명령줄 인자...>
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

손이 닿는 동안 기다릴 수 있음(12월 3일에 정했고, 12월 7일 규원이 기본을 바로 띄움으로 바꿈)
- 띄우기 전에 `ioreg -c IOHIDSystem`의 HIDIdleTime(마지막 키보드, 마우스 입력 뒤로 흐른 시간)을 읽음. 기본은 0(기다리지 않고 바로 띄움). `--idle=300`처럼 주면 그 초 넘게 손이 안 닿았을 때만 띄움
- `--idle`을 줬고 아직이면 30초마다 다시 보며 기다림. 기본은 최대 3600초(한 시간). 끝내 못 띄우면 아무것도 띄우지 않고 종료 코드 75(미뤘음)로 끝남
- 바꾸는 법: `--idle=300`(초, 0이 기본이라 안 기다리고 바로 띄움), `--wait=3600`. 환경 변수 GD_IDLE_MIN, GD_IDLE_WAIT도 같은 뜻(run.py가 이것으로 넘김)
- 띄우기 직전의 앞 앱을 적어 두었다가, 고도가 앞으로 오면 그 앱을 다시 앞으로 가져옴(`open -b`). 도는 동안 앞 앱이 바뀐 횟수를 출력 끝에 `FRONT_RESTORED=n`으로 적음. 완전히 막지는 못함

끝나는 값: 도구가 낸 값(0, 1, 2), 시간 넘김 124, 미뤘음 75, 끝 표시가 없으면 1.
"""
import contextlib
import os
import re
import shutil
import signal
import subprocess
import sys
import tempfile
import threading
import time
import uuid

try:
    import fcntl
except ImportError:  # 윈도우에는 없음. 잠금 없이 돎
    fcntl = None
from pathlib import Path

def lock_path() -> Path:
    """잠금 파일의 자리. 시험은 GD_WINDOW_LOCK으로 시험마다 따로 둔 파일을 씀(진짜 잠금을 건드리지 않게)"""
    env = os.environ.get("GD_WINDOW_LOCK")
    return Path(env) if env else Path(os.environ.get("TMPDIR", "/tmp")) / "gitdeul_godot_window.lock"


@contextlib.contextmanager
def window_lock(what: str = ""):
    """창을 띄우는 일은 한 번에 하나만. 여러 세션이 함께 부르면 차례를 서서 기다림(잠금 파일 $TMPDIR/gitdeul_godot_window.lock의 flock).
    run()이 늘 이것을 거치므로 shots, bench, snap 모두 한 문을 지남. 잠금은 프로세스가 죽으면 저절로 풀림.
    잠금은 창이 실제로 뜨는 동안만 쥠. 손 안 댈 때를 기다리는 동안에는 쥐지 않음(run() 참고)"""
    if fcntl is None:
        yield
        return
    f = open(lock_path(), "a+")
    waited = False
    try:
        while True:
            try:
                fcntl.flock(f, fcntl.LOCK_EX | fcntl.LOCK_NB)
                break
            except OSError:
                if not waited:
                    sys.stderr.write("다른 찍기나 재기가 창을 쓰는 중이라 기다림(%s)\n" % what)
                    waited = True
                time.sleep(1.0)
        yield
    finally:
        with contextlib.suppress(OSError):
            fcntl.flock(f, fcntl.LOCK_UN)
        f.close()

DEFERRED = 75  # 사용자의 손이 닿는 중이라 띄우지 않고 미룸(EX_TEMPFAIL)
IDLE_RE = re.compile(r'"HIDIdleTime"\s*=\s*(\d+)')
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


def idle_seconds():
    """마지막 키보드, 마우스 입력 뒤로 흐른 초. 읽지 못하면 None(맥이 아니거나 ioreg가 없음)"""
    try:
        out = subprocess.run(["ioreg", "-c", "IOHIDSystem"], capture_output=True, text=True, timeout=10).stdout
    except (OSError, subprocess.SubprocessError):
        return None
    m = IDLE_RE.search(out)
    return int(m.group(1)) / 1e9 if m else None


def wait_idle(min_idle: float, max_wait: float, poll: float = 30.0, log=print) -> bool:
    """사용자가 min_idle초 넘게 손을 안 댈 때까지 기다림. 그렇게 되면 True, max_wait가 지나도 아니면 False.
    읽지 못하면(맥이 아님) 기다리지 않고 True. min_idle이 0이하면 바로 True"""
    if min_idle <= 0:
        return True
    t0 = time.time()
    told = False
    while True:
        idle = idle_seconds()
        if idle is None or idle >= min_idle:
            return True
        if time.time() - t0 >= max_wait:
            return False
        if not told:
            log("사용자가 컴퓨터를 쓰는 중이라 창 띄우기를 미룸(손을 안 댄 지 %d초, %d초 넘어야 함). 최대 %d초 기다림" % (idle, min_idle, max_wait))
            told = True
        time.sleep(min(poll, max(0.2, max_wait - (time.time() - t0))))


def _front_asn():
    return subprocess.run(["lsappinfo", "front"], capture_output=True, text=True).stdout.strip()


def _bundle_of(asn: str):
    out = subprocess.run(["lsappinfo", "info", "-only", "bundleid", asn], capture_output=True, text=True).stdout
    m = re.search(r'bundleID="([^"]+)"', out)
    return m.group(1) if m else None


class FrontGuard:
    """도는 동안 고도가 앞으로 오면 원래 앞에 있던 앱을 다시 앞으로 가져옴. 바뀐 횟수를 셈"""

    def __init__(self):
        self.restores = 0
        self.log = []
        self._stop = threading.Event()
        self._thread = None
        self._asn = None
        self._bundle = None

    def start(self):
        if sys.platform != "darwin" or not shutil.which("lsappinfo"):
            return
        try:
            self._asn = _front_asn()
            self._bundle = _bundle_of(self._asn) if self._asn else None
        except OSError:
            return
        if not self._bundle:
            return
        self._thread = threading.Thread(target=self._loop, daemon=True)
        self._thread.start()

    def _loop(self):
        while not self._stop.is_set():
            try:
                now = _front_asn()
                if now and now != self._asn:
                    b = _bundle_of(now) or ""
                    if len(self.log) < 40:
                        self.log.append("%s" % b)
                    if b.startswith("org.godotengine.godot"):
                        r = subprocess.run(["open", "-b", self._bundle], capture_output=True, text=True)
                        if len(self.log) < 40:
                            self.log.append("open -b %s rc=%d %s" % (self._bundle, r.returncode, r.stderr.strip()[:80]))
                        self.restores += 1
            except OSError:
                pass
            self._stop.wait(0.2)

    def stop(self):
        self._stop.set()
        if self._thread:
            self._thread.join(timeout=3)
            try:  # 끝난 직후에도 한 번 되돌림
                now = _front_asn()
                if now and self._asn and now != self._asn and (_bundle_of(now) or "").startswith("org.godotengine.godot"):
                    subprocess.run(["open", "-b", self._bundle], capture_output=True)
                    self.restores += 1
            except OSError:
                pass


def run(godot_args, timeout: float = 60.0, visible: bool = False):
    """고도를 돌려 (종료 코드, 출력)을 돌려줌. godot_args에는 `--`가 있어도 되고 없어도 됨.
    사용자의 손이 닿는 중이면 기다리고, 끝내 못 띄우면 (75, 설명)"""
    min_idle = float(os.environ.get("GD_IDLE_MIN", "0"))
    max_wait = float(os.environ.get("GD_IDLE_WAIT", "3600"))
    what = " ".join(a for a in godot_args if a.startswith("--scene=") or a.startswith("--set="))
    deadline = time.time() + max_wait
    while True:
        # 1) 손을 안 댈 때까지 기다림. 이 동안에는 잠금을 쥐지 않음(다른 세션의 확인 명령이 막히지 않게)
        if not wait_idle(min_idle, max(0.0, deadline - time.time())):
            return DEFERRED, "미뤘음: %d초를 기다렸으나 사용자가 계속 컴퓨터를 씀(손을 안 댄 지 %d초 넘어야 창을 띄움). 아무것도 띄우지 않았음\n" % (max_wait, min_idle)
        # 2) 잠금을 얻고(다른 창이 뜨는 중이면 차례를 기다림), 그사이 사용자가 돌아왔는지 다시 봄. 돌아왔으면 잠금을 놓고 1)로
        with window_lock(what):
            idle = idle_seconds()
            if min_idle > 0 and idle is not None and idle < min_idle:
                continue
            guard = FrontGuard()
            guard.start()
            try:
                code, out = _run(godot_args, timeout, visible)
            finally:
                guard.stop()
            break
    return code, out + "FRONT_RESTORED=%d\n" % guard.restores + ("FRONT_LOG=%s\n" % " | ".join(guard.log) if os.environ.get("GD_FRONT_DEBUG") else "")


def _run(godot_args, timeout: float, visible: bool):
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
        elif a.startswith("--idle="):
            os.environ["GD_IDLE_MIN"] = a.split("=", 1)[1]
        elif a.startswith("--wait="):
            os.environ["GD_IDLE_WAIT"] = a.split("=", 1)[1]
        else:
            sys.stderr.write("모르는 옵션: %s\n사용: run_window.sh [--timeout=60] [--idle=0] [--wait=3600] [--visible] -- <고도 인자...>\n" % a)
            return 2
    if argv and argv[0] == "--":
        argv.pop(0)
    if not argv:
        sys.stderr.write("사용: run_window.sh [--timeout=60] [--idle=0] [--wait=3600] [--visible] -- <고도 인자...>\n")
        return 2
    code, out = run(argv, timeout, visible)
    sys.stdout.write(out)
    return code


if __name__ == "__main__":
    sys.dont_write_bytecode = True
    sys.exit(main())
