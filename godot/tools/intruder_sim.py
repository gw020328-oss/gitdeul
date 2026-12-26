#!/usr/bin/env python3
"""불청객 모의(intruder_sim.gd)를 구역, 가꾸기, 씨앗 토막으로 나눠 넷씩 함께 돌리고 표로 모음(GD-46).

    python3 godot/tools/intruder_sim.py [--runs=200] [--jobs=4] [--zones=stream,forest,coast] [--policies=normal,even,lean,random] [--stay=1] [--from=0]
"""
import json, os, subprocess, sys
from concurrent.futures import ThreadPoolExecutor

GODOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
a = dict(x.lstrip("-").split("=", 1) for x in sys.argv[1:])
runs, jobs = int(a.get("runs", 200)), int(a.get("jobs", 4))
zones = a.get("zones", "stream,forest,coast").split(",")
stay, base = a.get("stay", "0"), int(a.get("from", 0))
pols = a.get("policies", "normal,even,lean,random").split(",")
CHUNK = 50


def one(t):
    z, p, f = t
    c = ["godot", "--headless", "--no-header", "--path", GODOT, "--script", "res://tools/intruder_sim.gd", "--",
         f"--zone={z}", f"--policy={p}", f"--stay={stay}", f"--from={base + f}", f"--runs={min(CHUNK, runs - f)}"]
    r = subprocess.run(c, capture_output=True, text=True)
    lines = [l for l in r.stdout.splitlines() if l.startswith("{")]
    if r.returncode or not lines or "ERROR" in r.stderr:
        raise SystemExit(f"걸림 {t}: {r.stderr[-1500:]}")
    return t, json.loads(lines[-1])


tasks = [(z, p, f) for f in range(0, runs, CHUNK) for z in zones for p in pols]
got = {}
with ThreadPoolExecutor(jobs) as ex:
    for (z, p, f), d in ex.map(one, tasks):
        got.setdefault((z, p), []).append(d)

print("| 구역 | 가꾸기 | 판 | 온 횟수 끔 | 온 횟수 켬 | 온 날의 몫 끔 | 켬 | 올 수 있던 아침마다 끔 | 켬 | 깃든 이웃 끔 | 켬 | 차이 | 미리 알린 날의 몫 끔 | 켬 | 치우침 10/50/90 | 곱한 배 10/50/90 |")
print("|" + "---|" * 16)
came = {}
for (z, p), ds in got.items():
    n = sum(d["runs"] for d in ds)
    m = lambda s, k: sum(d[s][k] * d["runs"] for d in ds) / n
    q = lambda k: "/".join("%.2f" % (sum(d["on"][k][i] for d in ds) / len(ds)) for i in (0, 2, 4))
    came[z, p] = m("on", "came")
    s0, s1 = m("off", "settled"), m("on", "settled")
    who = {}
    for d in ds:
        for k, v in d["on"]["who"].items():
            who[k] = who.get(k, 0) + v
    print(f"| {z} | {p} | {n} | {m('off','came'):.2f} | {came[z,p]:.2f} | {m('off','day_share'):.3f} | {m('on','day_share'):.3f} | {m('off','per_chance'):.3f} | {m('on','per_chance'):.3f} | {s0:.3f} | {s1:.3f} | {(s1/s0-1)*100 if s0 else 0:+.1f}% | {m('off','warn_share'):.2f} | {m('on','warn_share'):.2f} | {q('skew_q')} | {q('factor_q')} |")
    print(f"  {z} {p}: 누가 {who}, 까닭 땅을 말한 몫 {m('on','blamed'):.2f}, 첫 토막 마지막 판 {({k: v for k, v in ds[0]['board'].items() if v})}", file=sys.stderr)
for z in zones:
    if (z, "even") in came and (z, "lean") in came:
        print(f"{z}: 한쪽으로 / 고르게 = {came[z,'lean'] / max(1e-9, came[z,'even']):.2f}")
