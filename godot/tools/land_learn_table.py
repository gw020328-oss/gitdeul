#!/usr/bin/env python3
"""tools/land_learn_sim.gd 가 낸 줄(.jsonl 여럿)을 표로. python3 godot/tools/land_learn_table.py /자리/*.jsonl"""
import json
import math
import sys

rows = [json.loads(l) for f in sys.argv[1:] for l in open(f, encoding="utf-8")]


def table(name, rs, t):
    d = [(r["loss1"] - r["loss0"]) / r["m"] for r in rs if r["m"]]
    mean = sum(d) / len(d)
    half = 1.96 * math.sqrt(sum((x - mean) ** 2 for x in d) / (len(d) - 1) / len(d))
    m = sum(r["m"] for r in rs)
    first = [x for r in rs for x in r["first"][t]]
    wrong = sum(1 for x in first if x[1] * x[2] <= 0)

    def share(k):
        a, b = (sum(r[k][t][j] for r in rs) for j in (0, 1))
        return "%d/%d (%.1f%%)" % (b, a + b, 100 * b / max(1, a + b))
    on, off = sum(r["on"] for r in rs), sum(r["off"] for r in rs)
    print("%s | 저장 %d | 로그 손실 %.4f -> %.4f, 차이 %.4f (95%% %.4f ~ %.4f) | 처음 말한 것 가운데 틀림 %d/%d (%.1f%%) | 날마다 %s | 마지막 날 %s | 하루에 온 이웃 %.3f -> %.3f (%+.1f%%)" % (
        name, len(rs), sum(r["loss0"] for r in rs) / m, sum(r["loss1"] for r in rs) / m, mean, mean - half, mean + half,
        wrong, len(first), 100 * wrong / max(1, len(first)), share("daily"), share("last"),
        off / len(rs) / 30, on / len(rs) / 30, 100 * (on / off - 1)))


for v in dict.fromkeys(r["v"] for r in rows):
    for t in rows[0]["first"]:
        print("== 크기 %s, 문턱 %s" % (v, t))
        of = [r for r in rows if r["v"] == v]
        for z in dict.fromkeys(r["zone"] for r in of):
            table(z, [r for r in of if r["zone"] == z], t)
        table("모두", of, t)
