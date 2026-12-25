#!/usr/bin/env python3
"""manifest.json 에서 모형마다의 세모 수, 크기, 파일 크기 표(godot/assets/animals/표.md)를 만든다.

모바일이 목표라 세모 수와 무늬 그림의 크기를 아끼는 쪽으로 본다. 아래 값을 넘으면 표에서 무겁다고 짚는다.
  - 세모 2,500: 그림 방향 글의 "다른 사람이 모형을 만들 때" 기준
  - 무늬 그림: 2048x2048 한 장은 모바일에서 VRAM 압축(ASTC 4x4)으로 약 5.3 MB(밉맵 포함)
"""
import json
import os

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", "..", ".."))
DIR = os.path.join(ROOT, "godot", "assets", "animals")
TRI_LIMIT = 2500
KIND = {"bird": "새", "mammal": "짐승", "fish": "물고기", "crab": "게", "plant": "풀", "person": "사람"}
ROLE = {"simple": "간단한 모형", "fish_stream": "냇가 물고기(새 모형)", "meshy_tex": "그림에서 만든 모형, 무늬 그림", "meshy_color": "그림에서 만든 모형, 빛깔 덩이"}
CLIPS = ["idle", "feed", "alert", "move", "rest", "fly"]


def main():
    M = json.load(open(os.path.join(DIR, "manifest.json"), encoding="utf-8"))["models"]
    rows = []
    for f, e in M.items():
        flag = []
        if e["tris"] > TRI_LIMIT:
            flag.append("세모 %d배" % round(e["tris"] / TRI_LIMIT))
        if e.get("texture_bytes"):
            flag.append("무늬 그림 2048x2048")
        rows.append((f, e, flag))
    kind_order = {"bird": 0, "mammal": 1, "fish": 2, "crab": 3, "plant": 4, "person": 5}
    rows.sort(key=lambda r: (kind_order.get(r[1]["kind"], 9), r[1]["role"] != "simple", r[0]))
    out = ["# 이웃 모형의 세모 수와 크기", "",
           "tools/bake 가 manifest.json 에서 만든 표임. 손으로 고치지 않음(`godot/tools/bake/bake.sh`).",
           "크기는 미터. 키, 길이(앞뒤), 폭(좌우)은 쉬는 자세에서 잼. 파일 크기는 glb 한 개(무늬 그림과 몸짓 토막 포함).", "",
           "| 파일 | 갈래 | 만든 길 | 세모 | 면 묶음 | 뼈 | 파일 KB | 키 | 길이 | 폭 | 몸짓 | 짚을 것 |", "|---|---|---|---:|---:|---:|---:|---:|---:|---:|---|---|"]
    tot_t = tot_b = 0
    for f, e, flag in rows:
        clips = ",".join(c for c in CLIPS if c in e["clips"])
        out.append("| %s | %s | %s | %d | %d | %d | %.0f | %.2f | %.2f | %.2f | %s | %s |" % (
            f, KIND.get(e["kind"], e["kind"]), ROLE.get(e["role"], e["role"]), e["tris"], e.get("surfaces", 0), e.get("bones", 0), e["bytes"] / 1024, e["height"], e["length"], e["width"], clips, ", ".join(flag)))
        tot_t += e["tris"]
        tot_b += e["bytes"]
    heavy = [(f, e) for f, e, _ in rows if e["tris"] > TRI_LIMIT or e.get("texture_bytes")]
    out += ["", "한 마리가 쓰는 그리기는 면 묶음 하나에 그림자 갈래 수를 더한 만큼임(모두 면 묶음 1이라 그림자 갈래 하나면 2번). 뼈는 간단한 모형과 그 뼈대에 묶은 받은 모형(meshy_in.sh)에만 있음(마디 하나가 뼈 하나).", "", "합계: 파일 %d개, 세모 %d, %.1f MB(저장소에 들어가는 glb 크기)." % (len(rows), tot_t, tot_b / 1048576), "",
            "## 무거운 것", ""]
    out.append("세모 %d 넘음 또는 무늬 그림이 있는 것:" % TRI_LIMIT)
    out.append("")
    for f, e in heavy:
        out.append("- %s: 세모 %d, 파일 %.1f MB%s" % (f, e["tris"], e["bytes"] / 1048576, ", 무늬 그림 %.1f MB(2048x2048 JPEG)" % (e["texture_bytes"] / 1048576) if e.get("texture_bytes") else ""))
    open(os.path.join(DIR, "표.md"), "w", encoding="utf-8").write("\n".join(out) + "\n")
    print("표 %d줄 -> godot/assets/animals/표.md" % len(rows))


if __name__ == "__main__":
    main()
