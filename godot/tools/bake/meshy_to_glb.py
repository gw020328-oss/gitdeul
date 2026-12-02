#!/usr/bin/env python3
"""두루미, 황새, 큰고니(Meshy 모형)를 고도가 읽는 glb 로 바꾼다. 종마다 둘.

    python3 godot/tools/bake/meshy_to_glb.py [--out=godot/assets/animals] [--only=crane,stork,swan]

  <id>_meshy_tex.glb    무늬 그림이 있는 것(지금 모습 그대로). 무늬 그림은 원본 JPEG 2048x2048 한 장
  <id>_meshy_color.glb  무늬 그림을 떼고 큰 빛깔 덩이 서너 가지(꼭짓점 빛깔)로 옮긴 것(그림 방향의 "가" 길)

웹 판의 자세 js(game/demo/models/*.js)가 입력이다. 자세 여덟 벌(stand, feed, alert, stepA, stepB, feedHalf, feedQ1, feedQ3)은
같은 그물의 꼭짓점을 옮긴 것이라 glb 의 모양 키(morph target)로 그대로 들어간다. 모양 키의 무게를 시간에 따라 돌리는 것이 몸짓 토막이고,
무게의 식은 actors.js(updWalker, updFloater)의 것을 그대로 옮겼다.

바뀐 것 둘(웹 판과 다름):
  - 앞이 +X 이던 것을 +Z 로 돌려 간단한 모형과 맞춤(꼭짓점에 구워 넣음)
  - 크기를 미터로 바꿈. 웹 판은 그물의 키를 1 로 두고 종마다 배율(두루미 .56, 황새 .43, 큰고니 .273)을 곱한 뒤 1 m = 1/2.68 로 읽는다
"""
import base64
import io
import json
import math
import os
import sys

import numpy as np
from PIL import Image

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from glb_lib import FLOAT, USHORT, UBYTE, ARRAY_BUFFER, ELEMENT_ARRAY_BUFFER, GLB, add_animation, count_tris  # noqa: E402
import manifest as MF  # noqa: E402

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", "..", ".."))
WORLD_PER_M = 1 / 2.68          # actors.js 의 SCALE
LOOP = "-loop"


def arg(k, default=None):
    for a in sys.argv[1:]:
        if a.startswith("--" + k + "="):
            return a[len(k) + 3:]
    return default


def hex_lin(h):
    """#RRGGBB(sRGB) -> 선형 0~1"""
    c = [int(h[i:i + 2], 16) / 255 for i in (1, 3, 5)]
    return [x / 12.92 if x <= 0.04045 else ((x + 0.055) / 1.055) ** 2.4 for x in c]


# 종마다: 원본 js, 웹 판의 배율, 쓸 모양 키(차례는 js 의 order 에서), 빛깔 덩이 나누는 법
SPECIES = {
    "crane": {
        "js": "crane_meshy_anim.js", "scale": 0.56, "walker": True,
        "targets": ["feed", "alert", "stepA", "stepB", "feedHalf", "feedQ1", "feedQ3"],
        "feed_hz": 4.6, "feed_lo": 0.8, "feed_hi": 1.0,
        "rough": 0.72,
        # 덩이: 이름, 빛깔(sRGB). 나누는 규칙은 classify_crane (그림 방향 세션의 맛보기와 같음)
        "blobs": [("흰 몸", "#F0EBE2"), ("먹빛(목, 날개 끝, 다리)", "#2F2C33"), ("회갈색(부리)", "#8E877C"), ("붉은 정수리", "#C2453A")],
    },
    "stork": {
        "js": "stork_meshy.js", "scale": 0.43, "walker": True,
        "targets": ["feed", "alert", "stepA", "stepB", "feedHalf", "feedQ1", "feedQ3"],
        "feed_hz": 4.6, "feed_lo": 0.8, "feed_hi": 1.0,
        "rough": 0.72,
        "blobs": [("흰 몸", "#F0EBE2"), ("먹빛(날개 깃, 부리)", "#2F2C33"), ("붉은빛(다리, 눈 둘레)", "#B5473A")],
    },
    "swan": {
        "js": "swan_meshy.js", "scale": 0.273, "walker": False,
        # 큰고니는 걷지 않아 stepA, stepB 가 비어 있다. 웹 판도 다섯 개만 쓴다
        "targets": ["feed", "alert", "feedHalf", "feedQ1", "feedQ3"],
        "feed_hz": 3.1, "feed_lo": 0.45, "feed_hi": 1.0,       # 웹 판은 .84~1.0(늘 깊이 묻음). 목의 굽이가 보이는 얕은 때를 섞음
        # 고개를 물에 묻는 자세(feed 와 사이 자세)에서 몸을 앞으로 기울여 꼬리가 물 위로 올라오게 한다(G6가 본 것: 목이 물 밑으로 들어가 흰 덩어리로만 보임).
        # 도(degree). 기울임 축은 몸 옆(x), 축의 자리는 [높이, 앞뒤] m. 물 높이(모형 원점에서 7.3 cm 위)에 둠
        "tilt_deg": {"feed": 18.0, "feedQ3": 13.0, "feedHalf": 8.0, "feedQ1": 4.0}, "tilt_pivot": [0.073, 0.05],
        "smooth_iters": 12, "smooth_self": 1.0,       # 부리의 잔 검은 점이 남지 않게 더 세게 다듬음
        "rough": 0.72,
        "blobs": [("흰 몸", "#F0EBE2"), ("먹빛(부리 끝, 다리)", "#2F2C33"), ("노란 부리 밑동", "#E2B93B")],
    },
}


def load_js(name):
    t = open(os.path.join(ROOT, "game", "demo", "models", name), encoding="utf-8").read()
    return json.loads(t[t.index("{"):t.rindex("}") + 1])


def dec(b, dt):
    return np.frombuffer(base64.b64decode(b), dtype=dt)


# ---------------------------------------------------------------- 빛깔 덩이
def classify(species, rgb):
    """꼭짓점마다 덩이 번호. rgb: (n,3) 0~1 (sRGB 그대로의 그림 빛깔)"""
    r, g, b = rgb[:, 0], rgb[:, 1], rgb[:, 2]
    lum = 0.3 * r + 0.59 * g + 0.11 * b
    lab = np.zeros(len(rgb), dtype=np.int32)
    if species == "crane":          # 0 흰, 1 먹, 2 회갈색, 3 붉은
        lab[:] = 2
        lab[lum > 0.5] = 0
        lab[lum < 0.2] = 1
        lab[(r - g > 0.15) & (r > 0.3)] = 3
    elif species == "stork":        # 0 흰, 1 먹, 2 붉은
        lab[:] = 1
        lab[lum > 0.5] = 0
        lab[(r - g > 0.15) & (r > 0.3)] = 2
    else:                           # 큰고니: 0 흰(옅은 회색 그늘 포함), 1 먹, 2 노랑
        lab[:] = 1
        lab[lum > 0.42] = 0
        lab[(r > 0.55) & (g > 0.45) & (b < 0.35) & (r - b > 0.3)] = 2
    return lab


def smooth_labels(lab, idx, pos, k, iters=6, self_w=2.0):
    """이웃 꼭짓점의 덩이를 따라가 잔무늬를 지운다. 자리가 같은 꼭짓점은 하나로 본다"""
    key = np.round(pos * 4000).astype(np.int64)
    _, weld = np.unique(key, axis=0, return_inverse=True)
    weld = weld.reshape(-1)
    nrep = weld.max() + 1
    rep_lab = np.zeros(nrep, dtype=np.int32)
    first = np.full(nrep, -1, dtype=np.int64)
    for i in range(len(weld) - 1, -1, -1):     # 가장 앞 꼭짓점의 덩이를 대표로(사전 순서에 기대지 않게 앞에서)
        first[weld[i]] = i
    rep_lab = lab[first]
    tri = idx.reshape(-1, 3)
    a, b, c = weld[tri[:, 0]], weld[tri[:, 1]], weld[tri[:, 2]]
    e = np.concatenate([np.stack([a, b], 1), np.stack([b, a], 1), np.stack([b, c], 1), np.stack([c, b], 1), np.stack([c, a], 1), np.stack([a, c], 1)])
    e = np.unique(e, axis=0)
    e = e[e[:, 0] != e[:, 1]]
    for _ in range(iters):
        cnt = np.zeros((nrep, k))
        cnt[np.arange(nrep), rep_lab] += self_w
        np.add.at(cnt, (e[:, 0], rep_lab[e[:, 1]]), 1)
        rep_lab = np.argmax(cnt, axis=1).astype(np.int32)
    return rep_lab[weld]


# ---------------------------------------------------------------- 몸짓 토막
def feed_weights(f, targets):
    """f(0~1) -> 모양 키 무게. actors.js 의 식: feed = max(0,4f-3), 사이 자세 셋은 삼각 모양"""
    t = lambda c: max(0.0, 1 - abs(f - c) * 4)
    w = {k: 0.0 for k in targets}
    w["feed"] = max(0.0, 4 * f - 3)
    w["feedQ1"], w["feedHalf"], w["feedQ3"] = t(0.25), t(0.5), t(0.75)
    return w


def clips_for(sp):
    T = sp["targets"]
    out = {}
    zero = {k: 0.0 for k in T}

    def pack(frames, times):
        return times, [[fr[k] for k in T] for fr in frames]

    out["idle"] = pack([zero, zero], [0.0, 2.0])
    out["rest"] = pack([zero, zero], [0.0, 2.0])         # 쉬는 자세가 따로 없어 서 있는 자세. 단계에 따라 움직임 쪽이 정함
    al = dict(zero)
    al["alert"] = 1.0
    out["alert"] = pack([al, al], [0.0, 2.0])
    # 먹기: f = 중심 + 폭 * sin(w t). 한 바퀴가 한 토막
    hz = sp["feed_hz"]
    mid, amp = (sp["feed_lo"] + sp["feed_hi"]) / 2, (sp["feed_hi"] - sp["feed_lo"]) / 2
    dur = 2 * math.pi / hz
    N = 24
    times = [dur * i / N for i in range(N + 1)]
    frames = [feed_weights(mid + amp * math.sin(2 * math.pi * i / N), T) for i in range(N + 1)]
    out["feed"] = pack(frames, times)
    if sp["walker"]:
        # 걷기: ph 가 초당 2.775(풀어 걷는 빠르기 .15 * 18.5)로 늘고, stepA = max(0,sin ph), stepB = max(0,-sin ph)
        rate = 0.15 * 18.5
        dur = 2 * math.pi / rate
        N = 24
        frames = []
        for i in range(N + 1):
            s = math.sin(2 * math.pi * i / N)
            fr = dict(zero)
            fr["stepA"], fr["stepB"] = max(0.0, s), max(0.0, -s)
            frames.append(fr)
        out["move"] = pack(frames, [dur * i / N for i in range(N + 1)])
    else:
        out["move"] = pack([zero, zero], [0.0, 2.0])      # 떠 있는 새는 자세가 변하지 않고 자리만 옮긴다
    return out


# ---------------------------------------------------------------- glb
def build(species, which, d, sp):
    P = {k: dec(v["p"], np.int16).astype(np.float64).reshape(-1, 3) * d["scale"] for k, v in d["poses"].items()}
    N = {k: dec(v["n"], np.int8).astype(np.float64).reshape(-1, 3) / 127 for k, v in d["poses"].items()}
    uv = dec(d["uv"], np.uint16).astype(np.float64).reshape(-1, 2) / 65535
    idx = dec(d["idx"], np.uint16).astype(np.uint32)
    k = sp["scale"] / WORLD_PER_M          # 그물 키 1 -> 미터

    def face_z(a):                          # +X 가 앞인 것을 +Z 로: Y 둘레로 -90도. (x, y, z) -> (-z, y, x)
        return np.stack([-a[:, 2], a[:, 1], a[:, 0]], axis=1)

    base = face_z(P["stand"]) * k
    nrm = face_z(N["stand"])
    nrm = nrm / np.maximum(np.linalg.norm(nrm, axis=1, keepdims=True), 1e-9)
    g = GLB()
    tex_bytes = None
    attrs = {}
    if which == "tex":
        tex = d["tex"].split(",", 1)[1]
        tex_bytes = base64.b64decode(tex)
        ti = g.texture(tex_bytes)
        mat = g.material("gd_meshy_tex", rough=sp["rough"], metal=0.0, double_sided=False, texture=ti)
    else:
        mat = g.material("gd_meshy_color", rough=0.9, metal=0.0, double_sided=False)
    attrs["POSITION"] = g.accessor(base.astype(np.float32), FLOAT, "VEC3", ARRAY_BUFFER, minmax=True)
    attrs["NORMAL"] = g.accessor(nrm.astype(np.float32), FLOAT, "VEC3", ARRAY_BUFFER)
    blob_share = None
    if which == "tex":
        attrs["TEXCOORD_0"] = g.accessor(uv.astype(np.float32), FLOAT, "VEC2", ARRAY_BUFFER)
    else:
        img = Image.open(io.BytesIO(base64.b64decode(d["tex"].split(",", 1)[1]))).convert("RGB")
        a = np.asarray(img, dtype=np.float64) / 255
        h, w = a.shape[:2]
        px = np.clip(np.rint(uv[:, 0] * (w - 1)).astype(int), 0, w - 1)
        py = np.clip(np.rint(uv[:, 1] * (h - 1)).astype(int), 0, h - 1)
        rgb = a[py, px]
        kk = len(sp["blobs"])
        lab = smooth_labels(classify(species, rgb), idx, base, kk, iters=sp.get("smooth_iters", 6), self_w=sp.get("smooth_self", 2.0))
        pal = np.array([hex_lin(h_) for _, h_ in sp["blobs"]])
        col = np.rint(np.clip(pal[lab], 0, 1) * 255).astype(np.uint8)
        col4 = np.concatenate([col, np.full((len(col), 1), 255, np.uint8)], axis=1)
        attrs["COLOR_0"] = g.accessor(col4, UBYTE, "VEC4", ARRAY_BUFFER, normalized=True)
        attrs["TEXCOORD_0"] = g.dummy_uv(len(base))
        blob_share = [round(float((lab == i).mean()), 3) for i in range(kk)]
    ia = g.accessor(idx, USHORT, "SCALAR", ELEMENT_ARRAY_BUFFER)
    targets = []
    for name in sp["targets"]:
        tp = face_z(P[name]) * k
        tn = face_z(N[name])
        deg = sp.get("tilt_deg", {}).get(name, 0.0)
        if deg:                                           # 앞이 내려가고 꼬리가 올라가는 기울임(축은 x)
            a = math.radians(deg)
            c, s_ = math.cos(a), math.sin(a)
            py, pz = sp["tilt_pivot"]
            y, z = tp[:, 1] - py, tp[:, 2] - pz
            tp = np.stack([tp[:, 0], py + y * c - z * s_, pz + y * s_ + z * c], axis=1)
            ny, nz = tn[:, 1], tn[:, 2]
            tn = np.stack([tn[:, 0], ny * c - nz * s_, ny * s_ + nz * c], axis=1)
        dp = tp - base
        dn = tn - face_z(N["stand"])
        targets.append({"POSITION": g.sparse_accessor(dp.astype(np.float32)), "NORMAL": g.sparse_accessor(dn.astype(np.float32))})
    # 움직이지 않는 모양 키는 빼지 않는다(이름을 맞춰 두기 위해). 모두 0이면 접근자가 None 이라 키 자체를 뺀다
    keep = [i for i, t in enumerate(targets) if t["POSITION"] is not None]
    names = [sp["targets"][i] for i in keep]
    targets = [{kk_: v for kk_, v in targets[i].items() if v is not None} for i in keep]
    g.meshes.append({"name": "body", "primitives": [{"attributes": attrs, "indices": ia, "material": mat, "mode": 4, "targets": targets}],
                     "weights": [0.0] * len(keep), "extras": {"targetNames": names}})
    size = (base.max(0) - base.min(0))
    g.nodes = [{"name": "model", "children": [1], "extras": {"gd_id": species, "gd_kind": "bird", "gd_height": round(float(size[1]), 4),
                                                             "gd_length": round(float(size[2]), 4), "gd_width": round(float(size[0]), 4)}},
               {"name": "body", "mesh": 0}]
    for mode, (times, ws) in clips_for(sp).items():
        ws = np.array([[row[sp["targets"].index(n)] for n in names] for row in ws])
        add_animation(g, mode + LOOP, [(1, "weights", times, ws.reshape(-1))])
    return g, size, blob_share, len(tex_bytes) if tex_bytes else 0


def main():
    out = os.path.abspath(arg("out", os.path.join(ROOT, "godot", "assets", "animals")))
    only = arg("only")
    only = only.split(",") if only else list(SPECIES)
    os.makedirs(out, exist_ok=True)
    entries = {}
    for species in only:
        sp = SPECIES[species]
        d = load_js(sp["js"])
        for which in ("tex", "color"):
            g, size, share, texb = build(species, which, d, sp)
            data = g.pack(extras={"gd_source": sp["js"]})
            fname = "%s_meshy_%s.glb" % (species, which)
            with open(os.path.join(out, fname), "wb") as f:
                f.write(data)
            clips = {a["name"][:-len(LOOP)]: round(max(g.accessors[s["input"]]["max"][0] for s in a["samplers"]), 4) for a in g.animations}
            entries[fname] = {"id": species, "role": "meshy_" + which, "kind": "bird", "stage": None, "tris": count_tris(g), "bytes": len(data),
                              "height": round(float(size[1]), 4), "length": round(float(size[2]), 4), "width": round(float(size[0]), 4), "ground": 0.0, "surfaces": 1, "bones": 0,
                              "clips": clips, "forward": "+Z", "texture_bytes": texb or None,
                              "blobs": [{"name": n, "color": h, "share": s} for (n, h), s in zip(sp["blobs"], share)] if share else None}
            print("%-24s 세모 %6d  %8.1f KB  그림 %5.0f KB  몸짓 %s" % (fname, entries[fname]["tris"], len(data) / 1024, texb / 1024, ",".join(clips)))
    MF.update(os.path.join(out, "manifest.json"), entries)


if __name__ == "__main__":
    main()
