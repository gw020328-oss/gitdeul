#!/usr/bin/env python3
"""금본 비교: 웹 판(dump_web.js)과 고도 판(dump.gd)의 날마다 상태를 견준다 (설계 4장, 끝 기준 2).

    python3 godot/tools/golden/diff.py <웹 판 폴더> <고도 판 폴더>

두 폴더의 같은 이름 파일(<구역>_<사람>.jsonl)을 줄마다 글자까지 견준다. 다른 줄이 있으면
처음 다른 날과 값의 자리(예: S.z.field.here.crane.cell), 두 값을 적고 1로 끝난다. 모두 같으면 0.
"""
import json
import os
import sys


def first_diff(a, b, path="") -> tuple:
    if type(a) != type(b) and not (isinstance(a, (int, float)) and isinstance(b, (int, float))):
        return path, a, b
    if isinstance(a, dict):
        if list(a.keys()) != list(b.keys()):
            return path + " (열쇠)", list(a.keys()), list(b.keys())
        for k in a:
            r = first_diff(a[k], b[k], path + "." + k if path else k)
            if r:
                return r
        return None
    if isinstance(a, list):
        if len(a) != len(b):
            return path + " (길이)", len(a), len(b)
        for i, (x, y) in enumerate(zip(a, b)):
            r = first_diff(x, y, "%s[%d]" % (path, i))
            if r:
                return r
        return None
    if a != b:
        return path, a, b
    return None


def main() -> int:
    if len(sys.argv) != 3:
        print(__doc__)
        return 2
    wa, ga = sys.argv[1], sys.argv[2]
    names = sorted(f for f in os.listdir(wa) if f.endswith(".jsonl"))
    if not names:
        print("견줄 파일이 없음:", wa)
        return 2
    bad = 0
    total = 0
    for name in names:
        gp = os.path.join(ga, name)
        if not os.path.exists(gp):
            print("고도 판에 없음:", name)
            bad += 1
            continue
        wl = open(os.path.join(wa, name), encoding="utf-8").read().splitlines()
        gl = open(gp, encoding="utf-8").read().splitlines()
        same = sum(1 for x, y in zip(wl, gl) if x == y)
        total += len(wl)
        if len(wl) != len(gl):
            print("%s: 줄 수가 다름 %d, %d" % (name, len(wl), len(gl)))
            bad += 1
        if same == len(wl) == len(gl):
            print("%s: %d줄 같음" % (name, len(wl)))
            continue
        for x, y in zip(wl, gl):
            if x != y:
                a, b = json.loads(x), json.loads(y)
                where = "씨앗 %s, %s일째" % (a.get("s"), a.get("d"))
                r = first_diff(a, b)
                if r:
                    print("%s: %d/%d줄 같음. 처음 다른 곳 %s, %s\n  웹 판 %s\n  고도 판 %s" % (name, same, len(wl), where, r[0], json.dumps(r[1], ensure_ascii=False)[:300], json.dumps(r[2], ensure_ascii=False)[:300]))
                else:
                    # 값은 같고 글만 다름(숫자를 쓰는 꼴 등)
                    i = next(i for i, (c, d) in enumerate(zip(x, y)) if c != d)
                    print("%s: %d/%d줄 같음. 처음 다른 곳 %s, 값은 같고 글이 다름\n  웹 판 ...%s...\n  고도 판 ...%s..." % (name, same, len(wl), where, x[max(0, i - 80):i + 80], y[max(0, i - 80):i + 80]))
                break
        bad += 1
    print("결과: 파일 %d, 줄 %d, 다른 파일 %d" % (len(names), total, bad))
    return 1 if bad else 0


if __name__ == "__main__":
    sys.exit(main())
