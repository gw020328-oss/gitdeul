#!/usr/bin/env python3
"""bake_simple.js 가 받아 적은 JSON(작업 폴더)을 glb 로 쓴다.

    python3 godot/tools/bake/json_to_glb.py [--work=작업폴더] [--out=godot/assets/animals] [--only=crane,seal]

간단한 모형: 마디 묶음 + 그물(꼭짓점 빛깔) + 몸짓 토막(idle, feed, alert, move, rest, 새는 fly)
냇가 물고기: 그물 하나 + 모양 키 둘(몸이 물결치는 두 모양) + 몸짓 토막. 무게(weight)를 cos, sin 으로 돌려 물결을 냄.
"""
import json
import os
import sys

import numpy as np

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from glb_lib import FLOAT, USHORT, UINT, ARRAY_BUFFER, ELEMENT_ARRAY_BUFFER, GLB, add_animation, count_tris  # noqa: E402
import manifest as MF  # noqa: E402

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", "..", ".."))
MODE_ORDER = ["idle", "feed", "alert", "move", "rest", "fly"]
# 이름 끝의 -loop 는 고도가 가져오며 떼고 반복(loop_mode 선형)으로 바꾼다. 불러 쓰는 이름은 idle, feed 처럼 접미사 없이
LOOP = "-loop"


def arg(k, default=None):
    for a in sys.argv[1:]:
        if a.startswith("--" + k + "="):
            return a[len(k) + 3:]
    return default


def quat_matrix(q):
    x, y, z, w = q
    return np.array([[1 - 2 * (y * y + z * z), 2 * (x * y - z * w), 2 * (x * z + y * w)],
                     [2 * (x * y + z * w), 1 - 2 * (x * x + z * z), 2 * (y * z - x * w)],
                     [2 * (x * z - y * w), 2 * (y * z + x * w), 1 - 2 * (x * x + y * y)]])


def rest_worlds(d):
    """마디마다 쉬는 모습의 세계 행렬(4x4). 부모가 앞에 있음(깊이 우선 차례)"""
    nodes = d["nodes"]
    world = [None] * len(nodes)
    for i, n in enumerate(nodes):
        m = np.eye(4)
        m[:3, :3] = quat_matrix(n["r"]) * np.array(n["s"])
        m[:3, 3] = n["t"]
        world[i] = m if n["parent"] < 0 else world[n["parent"]] @ m
    return world


def rest_bbox(d):
    """쉬는 모습에서 그물 전체의 상자. 웹 판의 height 는 짓는 순간의 모습이라 몇 % 다를 수 있어 이것을 manifest 에 적음"""
    world = rest_worlds(d)
    pts = []
    for i, n in enumerate(d["nodes"]):
        if n["mesh"] >= 0:
            p = np.array(d["meshes"][n["mesh"]]["pos"]).reshape(-1, 3)
            pts.append(p @ world[i][:3, :3].T + world[i][:3, 3])
    a = np.concatenate(pts)
    return a.min(0), a.max(0)


def write_simple(d):
    """간단한 모형: 마디마다 흩어진 그물(9~15개, 그리기 9~15번)을 뼈대 하나에 묶인 그물 하나로 합친다(그리기 1번).
    마디가 뼈가 되고, 그물의 꼭짓점은 제 마디 뼈에 무게 1로 붙는다. 몸짓은 뼈의 자리, 돌림, 크기 열쇠."""
    g = GLB()
    mat = g.material("gd_vertex_color", rough=0.93, metal=0.0)
    nodes = d["nodes"]
    N = len(nodes)
    world = rest_worlds(d)
    P, NR, C, J = [], [], [], []
    for i, n in enumerate(nodes):
        if n["mesh"] < 0:
            continue
        m = d["meshes"][n["mesh"]]
        A = world[i][:3, :3]
        p = np.array(m["pos"], dtype=np.float64).reshape(-1, 3)
        nr = np.array(m["nrm"], dtype=np.float64).reshape(-1, 3)
        P.append(p @ A.T + world[i][:3, 3])
        nn = nr @ np.linalg.inv(A)                      # 법선은 역행렬의 전치(행 벡터 꼴로는 n @ A^-1)
        NR.append(nn / np.maximum(np.linalg.norm(nn, axis=1, keepdims=True), 1e-12))
        C.append(np.array(m["col"], dtype=np.float64).reshape(-1, 3))
        J.append(np.full(len(p), i))
    P, NR, C, J = np.concatenate(P), np.concatenate(NR), np.concatenate(C), np.concatenate(J)
    joints = np.zeros((len(P), 4), dtype=np.uint16)
    joints[:, 0] = J
    weights = np.zeros((len(P), 4), dtype=np.float32)
    weights[:, 0] = 1.0
    attrs = {"POSITION": g.accessor(P.astype(np.float32), FLOAT, "VEC3", ARRAY_BUFFER, minmax=True),
             "NORMAL": g.accessor(NR.astype(np.float32), FLOAT, "VEC3", ARRAY_BUFFER),
             "COLOR_0": g.accessor(C.astype(np.float32), FLOAT, "VEC3", ARRAY_BUFFER),
             "TEXCOORD_0": g.dummy_uv(len(P)),
             "JOINTS_0": g.accessor(joints, USHORT, "VEC4", ARRAY_BUFFER),
             "WEIGHTS_0": g.accessor(weights, FLOAT, "VEC4", ARRAY_BUFFER)}
    g.meshes.append({"name": "body", "primitives": [{"attributes": attrs, "material": mat, "mode": 4}]})
    ibm = np.stack([np.linalg.inv(w).T.reshape(-1) for w in world]).astype(np.float32)     # 열 우선
    ibm_acc = g.accessor(ibm.reshape(-1, 16), FLOAT, "MAT4")
    # 마디 번호: 0 = model(뼈가 아님. 메타와 그물을 쥠), 1..N = 원래 마디(뼈), N+1 = 그물 마디
    out = [{"name": "model", "children": [1, N + 1],
            "extras": {"gd_id": d["id"], "gd_kind": d["kind"], "gd_height": round(d["height"], 4),
                       "gd_length": round(d["length"], 4), "gd_width": round(d["width"], 4)}}]
    for i, n in enumerate(nodes):
        nd = {"name": n["name"]}
        t, r, s = n["t"], n["r"], n["s"]
        if any(abs(x) > 1e-9 for x in t):
            nd["translation"] = [round(x, 6) for x in t]
        if any(abs(a - b) > 1e-9 for a, b in zip(r, [0, 0, 0, 1])):
            nd["rotation"] = [round(x, 6) for x in r]
        if any(abs(x - 1) > 1e-9 for x in s):
            nd["scale"] = [round(x, 6) for x in s]
        out.append(nd)
    for i, n in enumerate(nodes):
        if n["parent"] >= 0:
            out[n["parent"] + 1].setdefault("children", []).append(i + 1)
    out.append({"name": "body", "mesh": 0, "skin": 0})
    g.nodes = out
    g.skins = [{"joints": list(range(1, N + 1)), "skeleton": 1, "inverseBindMatrices": ibm_acc}]
    for mode in MODE_ORDER:
        c = d["clips"].get(mode)
        if not c:
            continue
        add_animation(g, mode + LOOP, [(tr["node"] + 1, tr["path"], tr["times"], tr["values"]) for tr in c["tracks"]])
    return g


def write_fish(d):
    g = GLB()
    real = d["scale"]
    mat = g.material("gd_fish", rough=d["rough"], metal=d["metal"])
    pos = np.array(d["pos"], dtype=np.float32).reshape(-1, 3) * real
    col = np.array(d["col"], dtype=np.float32).reshape(-1, 3)
    nrm = np.array(d["nrm"], dtype=np.float32).reshape(-1, 3)
    idx = np.array(d["idx"], dtype=np.uint32)
    k1 = np.array(d["k1"], dtype=np.float32).reshape(-1, 3) * real
    k2 = np.array(d["k2"], dtype=np.float32).reshape(-1, 3) * real
    attrs = {"POSITION": g.accessor(pos, FLOAT, "VEC3", ARRAY_BUFFER, minmax=True),
             "NORMAL": g.accessor(nrm, FLOAT, "VEC3", ARRAY_BUFFER),
             "COLOR_0": g.accessor(col, FLOAT, "VEC3", ARRAY_BUFFER),
             "TEXCOORD_0": g.dummy_uv(len(pos))}
    small = len(pos) < 65535
    ia = g.accessor(idx, USHORT if small else UINT, "SCALAR", ELEMENT_ARRAY_BUFFER)
    targets = [{"POSITION": g.sparse_accessor(k1)}, {"POSITION": g.sparse_accessor(k2)}]
    g.meshes.append({"name": "body", "primitives": [{"attributes": attrs, "indices": ia, "material": mat, "mode": 4, "targets": targets}],
                     "weights": [0, 0], "extras": {"targetNames": ["wave_cos", "wave_sin"]}})
    g.nodes = [{"name": "model", "children": [1], "extras": {"gd_id": d["id"], "gd_kind": "fish", "gd_height": round(d["height"], 4),
                                                             "gd_length": round(d["length"], 4), "gd_width": round(d["width"], 4)}},
               {"name": "body", "mesh": 0}]
    for mode in MODE_ORDER:
        c = d["clips"].get(mode)
        if not c:
            continue
        add_animation(g, mode + LOOP, [(1, "weights", c["times"], c["weights"]), (1, "rotation", c["times"], c["rotation"])])
    return g


def main():
    work = os.path.abspath(arg("work", os.path.join(ROOT, "godot", ".godot", "bake_work")))
    out = os.path.abspath(arg("out", os.path.join(ROOT, "godot", "assets", "animals")))
    only = arg("only")
    only = only.split(",") if only else None
    os.makedirs(out, exist_ok=True)
    entries = {}
    for fn in sorted(os.listdir(work)):
        if not fn.endswith(".json") or not (fn.startswith("simple_") or fn.startswith("fish_")):
            continue
        d = json.load(open(os.path.join(work, fn)))
        base = d["name"]
        if only and d["id"] not in only:
            continue
        if base.startswith("fish_"):
            g, role = write_fish(d), "fish_stream"
            fname = base[len("fish_"):] + ".glb"
        else:
            g, role = write_simple(d), "simple"
            fname = base[len("simple_"):] + ".glb"
        data = g.pack(extras={"gd_source": base})
        with open(os.path.join(out, fname), "wb") as f:
            f.write(data)
        clips = {a["name"][:-len(LOOP)]: round(max(g.accessors[s["input"]]["max"][0] for s in a["samplers"]), 4) for a in g.animations}
        if role == "simple":
            lo, hi = rest_bbox(d)
        else:
            r = d["scale"]
            P = np.array(d["pos"]).reshape(-1, 3) * r
            lo, hi = P.min(0), P.max(0)
        entries[fname] = {"id": d["id"], "role": role, "kind": d["kind"], "stage": d.get("stage") or None, "tris": count_tris(g),
                          "bytes": len(data), "height": round(float(hi[1] - lo[1]), 4), "length": round(float(hi[2] - lo[2]), 4), "width": round(float(hi[0] - lo[0]), 4),
                          "ground": round(float(lo[1]), 4), "surfaces": 1, "bones": len(d["nodes"]) if role == "simple" else 0, "clips": clips, "forward": "+Z"}
        print("%-26s 세모 %5d  %7.1f KB  몸짓 %s" % (fname, entries[fname]["tris"], len(data) / 1024, ",".join(clips)))
    MF.update(os.path.join(out, "manifest.json"), entries)


if __name__ == "__main__":
    main()
