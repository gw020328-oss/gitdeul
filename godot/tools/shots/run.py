#!/usr/bin/env python3
"""장면 찍기의 진입점(G8). 장면마다 고도 창을 따로 띄워 shots.gd로 찍고, 창이 멈추면 시간 넘김으로 죽이고 다시 함.

  python3 godot/tools/shots/run.py --set=field --out=/어디/폴더
  python3 godot/tools/shots/run.py --set=field --out=/어디/폴더 --repeat=3     세 번 찍어 화소까지 같은지 봄
  python3 godot/tools/shots/run.py --list                                    장면 목록
  python3 godot/tools/shots/run.py bench --set=field --out=/어디/폴더          빠르기 재기(tools/bench.gd). 창이 멈추면 다시 함
  python3 godot/tools/shots/run.py bench --set=field --repeat=2 --out=...     두 번 재서 단계마다 가운데 값이 얼마나 다른지 적음

고를 것
  --set=묶음이나 장면 이름(쉼표로 여럿, all이면 전부. 기본 field)
  --out=<폴더>        그림을 둘 곳. manifest.json(장면마다 크기, 단계, 렌더러, 그리기 횟수)도 여기에 씀
  --tier=pc_low       모든 장면의 품질 단계를 바꿔 찍음
  --repeat=N          N번 찍어 둘째부터 첫째와 화소로 견줌. 다르면 1로 끝남. 그림은 <폴더>/run1, run2, ... (bench에서는 N번 재서 견줌)
  --timeout=60        장면 하나에 주는 초. 넘으면 죽이고 다시 함
  --tiers=all         (bench) 잴 품질 단계. all 또는 쉼표로 나눈 이름
  --quiet-wait=120    (bench) 재기 전에 다른 고도 창이 없어지길 기다리는 최대 초(0이면 기다리지 않음). 그래도 남으면 경고만 하고 잼
  --size=pc           (bench) 창 크기를 모두 pc나 phone으로
  --reps=9 --frames=300  (bench) 한 번에 frames 장면을 재는 것을 reps번 되풀이
  --retries=4         실패하거나 시간이 넘었을 때 더 해 보는 횟수(고도가 오류를 냈을 때는 다시 하지 않음)
  --godot=godot       고도 실행 파일
  --one-by-one        장면마다 고도를 따로 띄움. 기본은 한 번에 모아 찍음(고도를 한 번만 띄워 앞의 앱이 덜 바뀜). 모아 찍다 못 찍은 장면만 하나씩 다시 함
  --visible           창을 숨기지 않고 그냥 띄움(화면을 뺏음). 기본은 tools/run_window.py가 `open -g -j`로 숨겨 띄움
  --idle=300          사용자가 이 초 넘게 손을 안 댈 때만 창을 띄움. 아직이면 30초마다 다시 보며 기다림. 0이면 바로 띄움(규원이 말한 때만 씀)
  --idle-wait=3600    기다리는 최대 초. 넘으면 아무것도 띄우지 않고 종료 코드 75(미뤘음)로 끝나며 <폴더>/미뤘음.md에 다시 돌릴 명령을 적음
  --lenient           출력에 ERROR: 줄이 있어도 실패로 치지 않음(SCRIPT ERROR와 Parse Error는 늘 실패)

끝나는 값: 0 모두 찍음(그리고 --repeat의 그림이 모두 같음), 1 찍지 못한 장면이 있거나 반복한 그림이 다름, 2 쓰기를 잘못함, 75 사용자가 컴퓨터를 쓰는 중이라 미룸.
창을 띄우는 일이라 화면이 있는 맥에서만 됨(--headless는 그림을 그리지 않음). 도는 동안 창이 잠깐씩 뜸.
같은 컴퓨터에서 세션 여럿이 창을 함께 띄우면 그리기가 멈추고 재는 값이 흔들림. 이 도구끼리는 잠금 파일(TMPDIR의 gitdeul_godot_window.lock)로 차례를 서고,
빠르기를 잴 때는 다른 고도 창이 없어지길 기다림. 도구를 거치지 않은 창(snap.gd 등)은 막지 못함.
"""
import argparse
import contextlib
import json
import os
import re
import signal
import subprocess
import sys
import time
from pathlib import Path

sys.dont_write_bytecode = True          # godot/tools/에 __pycache__를 남기지 않음
HERE = Path(__file__).resolve().parent
GODOT_DIR = HERE.parent.parent          # godot/
sys.path.insert(0, str(HERE.parent))    # godot/tools/ 의 compare.py
import compare  # noqa: E402
import run_window  # noqa: E402

try:
    import fcntl
except ImportError:  # 윈도우에는 없음. 잠금 없이 돎
    fcntl = None

FIXED_FPS = "30"
LOCK_PATH = Path(os.environ.get("TMPDIR", "/tmp")) / "gitdeul_godot_window.lock"
BAD_LINE = re.compile(r"SCRIPT ERROR|Parse Error")
ERR_LINE = re.compile(r"^ERROR:")


@contextlib.contextmanager
def window_lock(what: str):
    """고도 창을 띄우는 이 도구끼리 차례를 서게 함(같은 컴퓨터의 세션 여럿이 창을 함께 띄우면 그리기가 멈추고 재는 값이 흔들림).
    다른 세션이 따로 띄운 창은 막지 못함. 그것은 other_windows()로 알아봄"""
    if fcntl is None:
        yield
        return
    f = open(LOCK_PATH, "a+")
    waited = False
    try:
        while True:
            try:
                fcntl.flock(f, fcntl.LOCK_EX | fcntl.LOCK_NB)
                break
            except OSError:
                if not waited:
                    print("다른 찍기나 재기가 창을 쓰는 중이라 기다림(%s)" % what)
                    waited = True
                time.sleep(1.0)
        yield
    finally:
        with contextlib.suppress(OSError):
            fcntl.flock(f, fcntl.LOCK_UN)
        f.close()


def other_windows() -> list:
    """이 도구가 띄운 것이 아닌, 창이 있는 고도 프로세스의 명령줄들(화면 없는 --headless는 뺌)"""
    try:
        out = subprocess.run(["ps", "-axo", "pid=,command="], capture_output=True, text=True, timeout=10).stdout
    except (OSError, subprocess.SubprocessError):
        return []
    mine = {str(os.getpid()), str(os.getppid())}
    found = []
    for line in out.splitlines():
        pid, _, cmd = line.strip().partition(" ")
        if pid in mine or "--headless" in cmd or "--path" not in cmd:
            continue
        if re.search(r"(^|/)[Gg]odot[^ ]* ", cmd) and "gitdeul_godot_window" not in cmd and "ps -axo" not in cmd:
            if "shots/run.py" in cmd or "bash" in cmd or "zsh" in cmd:
                continue
            found.append(cmd[:160])
    return found


def wait_quiet(seconds: float) -> list:
    """다른 고도 창이 없어질 때까지 기다림. 끝내 남아 있으면 그 목록을 돌려줌"""
    t0 = time.time()
    noted = False
    while True:
        others = other_windows()
        if not others or time.time() - t0 >= seconds:
            return others
        if not noted:
            print("다른 고도 창이 돌고 있어 끝나길 기다림(최대 %d초). 재는 값이 흔들리기 때문임" % seconds)
            noted = True
        time.sleep(2.0)


class Deferred(Exception):
    """사용자의 손이 닿는 중이라 창을 띄우지 못하고 미룸(종료 코드 75)"""


def check_deferred(code: int, out: str):
    if code == run_window.DEFERRED:
        raise Deferred(out.strip())


def load_catalog() -> dict:
    return json.loads((HERE / "sets.json").read_text(encoding="utf-8"))


def pick(cat: dict, which: str) -> list:
    wanted = [w.strip() for w in which.split(",") if w.strip()]
    scenes = cat["scenes"]
    known = {"all"} | set(scenes) | {s.get("set") for s in scenes.values()}
    unknown = [w for w in wanted if w not in known]
    if unknown:
        raise SystemExit("모르는 묶음이나 장면: %s (--list로 봄)" % ", ".join(unknown))
    return [i for i, s in scenes.items() if "all" in wanted or i in wanted or s.get("set") in wanted]


def run_once(godot: str, scene_id: str, size, tier, out_dir: Path, timeout: float, lenient: bool, visible: bool = False):
    """장면 하나를 한 번 찍음. (성공 여부, 다시 해 볼 만한가, 설명, SHOT 사전 또는 None)"""
    cmd = [godot, "--path", str(GODOT_DIR), "--resolution", "%dx%d" % tuple(size), "--fixed-fps", FIXED_FPS,
           "--script", "res://tools/shots/shots.gd", "--",
           "--scene=" + scene_id, "--out=" + str(out_dir), "--timeout=%d" % max(5, int(timeout) - 5)]
    if tier:
        cmd.append("--tier=" + tier)
    # 창이 멈추면 자식까지 죽이려고 새 프로세스 묶음으로 띄움
    with window_lock(scene_id):
        code, out = run_window.run(cmd[1:], timeout=timeout + 10, visible=visible)
    check_deferred(code, out)
    class _P:  # 아래 판정이 쓰는 모양만 맞춤
        returncode = code
    p = _P()
    if code == 124:
        return False, True, "시간 넘김(%d초). 창이 그리기를 멈춘 듯" % timeout, None
    shot = None
    for line in out.splitlines():
        if line.startswith("SHOT "):
            shot = json.loads(line[5:])
    if p.returncode == 2:
        return False, True, "고도가 시간 넘김(2)으로 끝남. 창이 그리기를 멈춘 듯", None
    bad = [l for l in out.splitlines() if BAD_LINE.search(l) or (not lenient and ERR_LINE.match(l))]
    if bad:
        return False, False, "고도 출력에 오류: " + " / ".join(bad[:3]), None
    if p.returncode != 0:
        return False, False, "고도가 %d로 끝남. 끝 출력: %s" % (p.returncode, " | ".join(out.strip().splitlines()[-3:])), None
    if shot is None or not (out_dir / shot["file"]).exists():
        return False, True, "그림이 안 남음(SHOT 줄이 없음)", None
    return True, False, "", shot


def shoot_scene(args, cat, scene_id, out_dir: Path):
    scene = cat["scenes"][scene_id]
    size = cat["sizes"][scene["size"]]
    tier = args.tier or scene["tier"]
    last = ""
    for attempt in range(args.retries + 1):
        ok, again, why, shot = run_once(args.godot, scene_id, size, args.tier, out_dir, args.timeout, args.lenient, args.visible)
        if ok:
            if [shot["width"], shot["height"]] != list(size):
                return False, "그림 크기 %dx%d가 창 크기 %dx%d와 다름" % (shot["width"], shot["height"], size[0], size[1]), shot
            shot["attempts"] = attempt + 1
            return True, "", shot
        last = why
        print("  %s: %s%s" % (scene_id, why, "  -> 다시 함 (%d/%d)" % (attempt + 1, args.retries) if again and attempt < args.retries else ""))
        if not again:
            break
        time.sleep(1.0)
    return False, last, {"scene": scene_id, "tier": tier}


def run_batch(args, cat, ids, out_dir: Path):
    """장면 여럿을 고도 한 번에 찍음. (찍힌 SHOT 사전 목록, 설명). 고도를 한 번만 띄우므로 앞의 앱이 덜 바뀜"""
    first = cat["scenes"][ids[0]]
    size = cat["sizes"][first["size"]]
    per = args.timeout
    total = min(per * len(ids), 900.0)
    cmd = ["godot", "--path", str(GODOT_DIR), "--resolution", "%dx%d" % tuple(size), "--fixed-fps", FIXED_FPS,
           "--script", "res://tools/shots/shots.gd", "--",
           "--scene=" + ",".join(ids), "--out=" + str(out_dir), "--timeout=%d" % max(5, int(total) - 5)]
    if args.tier:
        cmd.append("--tier=" + args.tier)
    with window_lock("묶음 %d장" % len(ids)):
        code, out = run_window.run(cmd[1:], timeout=total + 10, visible=args.visible)
    check_deferred(code, out)
    shots = [json.loads(l[5:]) for l in out.splitlines() if l.startswith("SHOT ")]
    bad = [l for l in out.splitlines() if BAD_LINE.search(l) or (not args.lenient and ERR_LINE.match(l))]
    why = "시간 넘김" if code == 124 else ("고도 출력에 오류: " + " / ".join(bad[:2]) if bad else ("고도가 %d로 끝남" % code if code else ""))
    shots = [x for x in shots if (out_dir / x["file"]).exists() and [x["width"], x["height"]] == cat["sizes"][cat["scenes"][x["scene"]]["size"]]]
    return shots, why


def shoot_all(args, cat, ids, out_dir: Path):
    out_dir.mkdir(parents=True, exist_ok=True)
    manifest, failed = [], []
    done = {}
    if not args.one_by_one and len(ids) > 1:
        t0 = time.time()
        shots, why = run_batch(args, cat, ids, out_dir)
        for x in shots:
            x["attempts"] = 1
            done[x["scene"]] = x
        print("한 번에 %d장 가운데 %d장 찍음 (%.1f초)%s" % (len(ids), len(done), time.time() - t0, "  못 찍은 것은 하나씩 다시 함: " + why if len(done) < len(ids) else ""))
    for sid in ids:
        t0 = time.time()
        if sid in done:
            ok, why, shot = True, "", done[sid]
        else:
            ok, why, shot = shoot_scene(args, cat, sid, out_dir)
        if ok:
            note = (" 메모: " + "; ".join(shot["notes"])) if shot["notes"] else ""
            print("찍음 %-24s %dx%d %-9s 그리기 %2d, 세모 %6d%s%s" % (
                sid, shot["width"], shot["height"], shot["tier"], shot["draws"], shot["prims"],
                ", %d번째 시도" % shot["attempts"] if shot["attempts"] > 1 else "", note))
            manifest.append(shot)
        else:
            print("못 찍음 %s: %s" % (sid, why))
            failed.append(sid)
    (out_dir / "manifest.json").write_text(json.dumps(manifest, ensure_ascii=False, indent=1) + "\n", encoding="utf-8")
    return failed


BENCH_HEADER = "| 장면 | 단계 | 창 | 3D 배율 | 한 장면(ms) | 흔들림(%) | 느린 장면(ms) | 초당 장면 | 그리기 | 세모 |"
BENCH_DIVIDER = "|---|---|---|---|---|---|---|---|---|---|"


def bench_row(r: dict) -> str:
    return "| %s | %s | %s | %.2f | %.2f | %.1f | %.2f | %.0f | %d | %d |" % (
        r["scene"], r["tier"], r["size"], r["scale_3d"], r["median_ms"], r["spread_pct"], r["p95_ms"], r["fps"], r["draws"], r["prims"])


def bench_once(args, scene_id: str, size, timeout: float):
    """장면 하나의 빠르기를 한 번 잼. (성공 여부, 다시 해 볼 만한가, 설명, 행 목록)"""
    cmd = [args.godot, "--path", str(GODOT_DIR), "--resolution", "%dx%d" % tuple(size),
           "--script", "res://tools/bench.gd", "--", "--scene=" + scene_id, "--tiers=" + args.tiers,
           "--reps=%d" % args.reps, "--frames=%d" % args.frames, "--timeout=%d" % max(5, int(timeout) - 5)]
    if args.size:
        cmd.append("--size=" + args.size)
    with window_lock(scene_id):
        if args.quiet_wait > 0:
            noisy = wait_quiet(args.quiet_wait)
            if noisy:
                print("경고: 다른 고도 창이 아직 돌고 있음. 이 값은 흔들릴 수 있음: " + noisy[0])
        code, out = run_window.run(cmd[1:], timeout=timeout + 10, visible=args.visible)
    check_deferred(code, out)
    class _P:
        returncode = code
    p = _P()
    if code == 124:
        return False, True, "시간 넘김(%d초). 창이 그리기를 멈춘 듯" % timeout, []
    rows = [json.loads(l[6:]) for l in out.splitlines() if l.startswith("BENCH ")]
    if p.returncode == 2:
        return False, True, "고도가 시간 넘김(2)으로 끝남. 창이 그리기를 멈춘 듯", []
    bad = [l for l in out.splitlines() if BAD_LINE.search(l) or (not args.lenient and ERR_LINE.match(l))]
    if bad:
        return False, False, "고도 출력에 오류: " + " / ".join(bad[:3]), []
    if p.returncode != 0 or not rows:
        return False, False, "고도가 %d로 끝남. 끝 출력: %s" % (p.returncode, " | ".join(out.strip().splitlines()[-3:])), []
    return True, False, "", rows


def bench_all(args, cat, ids):
    rows, failed = [], []
    todo = list(ids)
    if not args.one_by_one and len(ids) > 1:
        # 고도를 한 번만 띄워 모두 잼. 창 크기는 장면마다 고도 안에서 바꿈
        size = cat["sizes"][cat["scenes"][ids[0]]["size"]]
        ok, _again, why, got = bench_once(args, ",".join(ids), size, min(args.timeout * len(ids), 1800.0))
        if ok:
            for r in got:
                print(bench_row(r))
            return got, []
        print("  한 번에 재기 실패(%s). 장면마다 따로 잼" % why)
    for sid in todo:
        size = cat["sizes"][cat["scenes"][sid]["size"]]
        for attempt in range(args.retries + 1):
            ok, again, why, got = bench_once(args, sid, size, args.timeout)
            if ok:
                rows.extend(got)
                for r in got:
                    print(bench_row(r))
                break
            print("  %s: %s%s" % (sid, why, "  -> 다시 함 (%d/%d)" % (attempt + 1, args.retries) if again and attempt < args.retries else ""))
            if not again:
                failed.append(sid)
                break
            time.sleep(1.0)
        else:
            failed.append(sid)
    return rows, failed


def bench_main(args, cat, ids, out: Path) -> int:
    out.mkdir(parents=True, exist_ok=True)
    runs, failed_any = [], False
    for k in range(1, max(1, args.repeat) + 1):
        if args.repeat > 1:
            print("== %d번째 ==" % k)
        print(BENCH_HEADER)
        print(BENCH_DIVIDER)
        rows, failed = bench_all(args, cat, ids)
        failed_any |= bool(failed)
        if failed:
            print("못 잰 장면: " + ", ".join(failed))
        runs.append(rows)
        sub = out if args.repeat <= 1 else out / ("run%d" % k)
        sub.mkdir(parents=True, exist_ok=True)
        (sub / "bench.json").write_text(json.dumps(rows, ensure_ascii=False, indent=1) + "\n", encoding="utf-8")
        (sub / "bench.md").write_text("\n".join([BENCH_HEADER, BENCH_DIVIDER] + [bench_row(r) for r in rows]) + "\n", encoding="utf-8")
    if args.repeat > 1:
        lines = ["| 장면 | 단계 | " + " | ".join("%d번째(ms)" % (i + 1) for i in range(len(runs))) + " | 차이(%) |",
                 "|---|---|" + "---|" * (len(runs) + 1)]
        worst = 0.0
        for r0 in runs[0]:
            meds = []
            for run in runs:
                m = [r for r in run if r["scene"] == r0["scene"] and r["tier"] == r0["tier"]]
                meds.append(m[0]["median_ms"] if m else None)
            if None in meds:
                continue
            d = (max(meds) - min(meds)) / (sum(meds) / len(meds)) * 100.0
            worst = max(worst, d)
            lines.append("| %s | %s | %s | %.1f |" % (r0["scene"], r0["tier"], " | ".join("%.2f" % x for x in meds), d))
        lines.append("")
        lines.append("가운데 값이 가장 크게 어긋난 것: %.1f%%" % worst)
        print("\n두 번 이상 잰 값의 차이")
        print("\n".join(lines))
        (out / "bench_repeat.md").write_text("\n".join(lines) + "\n", encoding="utf-8")
    return 1 if failed_any else 0


def _main(argv=None) -> int:
    ap = argparse.ArgumentParser(description="장면 찍기와 빠르기 재기(창을 띄워 장면마다 한 프로세스)")
    ap.add_argument("mode", nargs="?", default="shoot", choices=["shoot", "bench"])
    ap.add_argument("--tiers", default="all")
    ap.add_argument("--size")
    ap.add_argument("--quiet-wait", type=float, default=120.0, help="(bench) 다른 고도 창이 없어지길 기다리는 최대 초. 0이면 기다리지 않음")
    ap.add_argument("--reps", type=int, default=9)
    ap.add_argument("--frames", type=int, default=300)
    ap.add_argument("--set", default="field")
    ap.add_argument("--out")
    ap.add_argument("--tier")
    ap.add_argument("--repeat", type=int, default=1)
    ap.add_argument("--timeout", type=float, default=60.0)
    ap.add_argument("--retries", type=int, default=4)
    ap.add_argument("--godot", default=os.environ.get("GODOT", "godot"))
    ap.add_argument("--lenient", action="store_true")
    ap.add_argument("--idle", type=float, default=None, help="사용자가 이 초 넘게 손을 안 댈 때만 창을 띄움(기본 300, 0이면 바로 띄움. 0은 규원이 말한 때만)")
    ap.add_argument("--idle-wait", type=float, default=None, help="손을 안 댈 때까지 기다리는 최대 초(기본 3600). 넘으면 미루고 종료 코드 75")
    ap.add_argument("--one-by-one", action="store_true", help="장면마다 고도를 따로 띄움(기본은 한 번에 모아 찍음)")
    ap.add_argument("--visible", action="store_true", help="화면을 뺏는 예전 길(창을 그냥 띄움). 기본은 숨겨서 띄움(tools/run_window.py)")
    ap.add_argument("--list", action="store_true")
    args = ap.parse_args(argv)
    os.environ["GODOT"] = args.godot
    if args.idle is not None:
        os.environ["GD_IDLE_MIN"] = str(args.idle)
    if args.idle_wait is not None:
        os.environ["GD_IDLE_WAIT"] = str(args.idle_wait)
    cat = load_catalog()
    ids = pick(cat, args.set)
    if args.list:
        for i in ids:
            s = cat["scenes"][i]
            print("\t".join([i, s["set"], s["mode"], s.get("time", "-"), s["tier"], s["size"]]))
        return 0
    if not args.out:
        ap.error("--out=<폴더>가 필요함")
    if args.tier and args.tier not in ("phone_low", "phone_mid", "pc_low", "pc_mid", "pc_high"):
        ap.error("모르는 품질 단계: " + args.tier)
    out = Path(args.out)
    if args.mode == "bench":
        return bench_main(args, cat, ids, out)
    if args.repeat <= 1:
        failed = shoot_all(args, cat, ids, out)
        print("\n그림 %d장 가운데 %d장 못 찍음" % (len(ids), len(failed)) if failed else "\n그림 %d장 모두 찍음: %s" % (len(ids), out))
        return 1 if failed else 0
    # 반복: 같은 장면이면 화소까지 같아야 함
    failed_any = False
    for k in range(1, args.repeat + 1):
        print("== %d번째 ==" % k)
        failed_any |= bool(shoot_all(args, cat, ids, out / ("run%d" % k)))
    mismatch = []
    for k in range(2, args.repeat + 1):
        rows = compare.compare(out / "run1", out / ("run%d" % k), out / ("diff_run1_run%d" % k), quiet=True)
        for r in rows:
            if "note" in r or r["changed"] > 0:
                why = r["note"] if "note" in r else "%d화소 다름, 평균 %.3f" % (r["changed"], r["mean"])
                mismatch.append((k, r["name"], why))
    if mismatch:
        print("\n같은 장면인데 그림이 다름:")
        for k, n, why in mismatch:
            print("  run%d %s: %s" % (k, n, why))
    elif not failed_any:
        print("\n%d번 찍은 그림 %d장이 화소까지 같음" % (args.repeat, len(ids)))
    return 1 if (failed_any or mismatch) else 0


def main(argv=None) -> int:
    try:
        return _main(argv)
    except Deferred as e:
        argv_s = " ".join(sys.argv)
        print("\n" + str(e))
        out = None
        for i, a in enumerate(sys.argv):
            if a.startswith("--out="):
                out = a[6:]
        if out:
            Path(out).mkdir(parents=True, exist_ok=True)
            Path(out, "미뤘음.md").write_text("사용자가 컴퓨터를 쓰는 중이라 창을 띄우지 않고 미뤘음. 손을 안 댈 때 아래를 다시 돌림.\n\n    python3 " + argv_s + "\n\n" + str(e) + "\n", encoding="utf-8")
        return run_window.DEFERRED


if __name__ == "__main__":
    sys.exit(main())
