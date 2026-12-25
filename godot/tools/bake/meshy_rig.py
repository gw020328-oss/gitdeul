#!/usr/bin/env python3
"""줄인 그물(meshy_in_blend.py 의 npz)을 그 종의 간단한 모형(<id>.glb)의 뼈대에 묶어 glb 로 냄. meshy_in.sh 가 부름.

    python3 meshy_rig.py <id> <줄인.npz> [--out=폴더] [--yaw=도] [--no-manifest]

뼈대와 몸짓 토막은 간단한 모형의 것을 한 글자도 안 고치고 옮김(fly 만 뺌). 그래서 움직임 쪽 코드는 그대로임.
무게를 매기는 법: 간단한 모형은 조각마다 뼈가 하나임. 받은 꼭짓점마다 가장 가까운 조각의 뼈를 주고(왼쪽 꼭짓점은 오른쪽 다리에 안 붙음),
따로 떨어진 얼룩을 지우고, 그물의 이음을 따라 섞음(자리로 섞지 않으므로 옆 다리와 섞이지 않음).
"""
import copy
import os
import sys

import numpy as np

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import manifest as MF  # noqa: E402
import meshy_in_table  # noqa: E402
from glb_lib import ARRAY_BUFFER, ELEMENT_ARRAY_BUFFER, FLOAT, GLB, UBYTE, USHORT, add_animation, count_tris  # noqa: E402
from glb_read import Read  # noqa: E402

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", "..", ".."))
ANIMALS = os.path.join(ROOT, "godot", "assets", "animals")
AX = {"x": 0, "y": 1, "z": 2}


def arg(k, default=None):
    for a in sys.argv[1:]:
        if a.startswith("--" + k + "="):
            return a[len(k) + 3:]
    return default


def to_lin(c):
    c = np.asarray(c, float)
    return np.where(c <= 0.04045, c / 12.92, ((c + 0.055) / 1.055) ** 2.4)


def hex_rgb(h):
    return np.array([int(h[i:i + 2], 16) / 255 for i in (1, 3, 5)])


def lab(rgb):
    """sRGB -> CIELAB. 눈에 비슷한 빛깔끼리 가깝게"""
    m = np.array([[0.4124, 0.3576, 0.1805], [0.2126, 0.7152, 0.0722], [0.0193, 0.1192, 0.9505]])
    x = to_lin(rgb) @ m.T / np.array([0.9505, 1.0, 1.089])
    f = np.where(x > 0.008856, np.cbrt(x), 7.787 * x + 16 / 116)
    return np.stack([116 * f[..., 1] - 16, 500 * (f[..., 0] - f[..., 1]), 200 * (f[..., 1] - f[..., 2])], -1)


def nearest(a, b, chunk=512):
    """a 의 점마다 b 에서 가장 가까운 것의 (번호, 거리)"""
    idx, dist = [], []
    for i in range(0, len(a), chunk):
        d = ((a[i:i + chunk, None] - b[None]) ** 2).sum(2)
        k = d.argmin(1)
        idx.append(k)
        dist.append(np.sqrt(d[np.arange(len(k)), k]))
    return np.concatenate(idx), np.concatenate(dist)


def spread(P, n, rng_step=0.754877666):
    """세모 묶음 P(m,3,3) 위에 넓이를 따라 n 점을 고르게 뿌림. 난수 없음. (점, 세모 번호)"""
    area = np.linalg.norm(np.cross(P[:, 1] - P[:, 0], P[:, 2] - P[:, 0]), axis=1)
    cum = np.cumsum(area) / area.sum()
    k = np.minimum(np.searchsorted(cum, (np.arange(n) + 0.5) / n), len(P) - 1)
    u, v = (np.arange(n) * rng_step) % 1, (np.arange(n) * 0.569840291) % 1
    s = np.sqrt(u)[:, None]
    v = v[:, None]
    return P[k, 0] * (1 - s) + P[k, 1] * s * (1 - v) + P[k, 2] * s * v, k


def turn(p, deg):
    a = np.radians(deg)
    c, s = np.cos(a), np.sin(a)
    return np.stack([p[:, 0] * c + p[:, 2] * s, p[:, 1], -p[:, 0] * s + p[:, 2] * c], 1)


def fit(p, lo, hi, axis, stretch):
    """상자를 간단한 모형의 상자에 맞춤. axis 는 똑같이, 나머지는 stretch 한도 안에서. 발밑과 가운데를 맞춤"""
    s = p.max(0) - p.min(0)
    k = (hi - lo) / np.maximum(s, 1e-9)
    k = np.clip(k, k[axis] / (1 + stretch), k[axis] * (1 + stretch))
    q = p * k
    c = (q.max(0) + q.min(0)) / 2
    q = q - c + (lo + hi) / 2
    q[:, 1] += lo[1] - q[:, 1].min()
    return q, k


def find_yaw(p, tri, tgt, lo, hi, axis):
    """앞을 찾음: 돌려 가며 간단한 모형과 겹쳐 가장 잘 맞는 각. (각, 뒤집은 각과 견준 또렷함)"""
    s, _ = spread(p[tri], 700)

    def score(d):
        q, _ = fit(turn(s, d), lo, hi, axis, 0.15)
        return nearest(q, tgt)[1].mean() + nearest(tgt, q)[1].mean()
    coarse = {d: score(d) for d in range(0, 360, 15)}
    best = min(coarse, key=coarse.get)
    fine = {d: score(d) for d in range(best - 10, best + 11, 2)}
    # 옆모습이 곧은 모형은 대개 90도 단위로 옴. 조금 차이면 그쪽을 믿음
    sq = round(best / 90) * 90
    b = min(fine, key=fine.get)
    if abs(sq - b) <= 10 and score(sq) <= fine[b] * 1.05:
        b = sq
    far = min(v for d, v in coarse.items() if abs((d - b + 180) % 360 - 180) >= 60)
    return b % 360, far / score(b)


def weld_edges(tri):
    e = np.concatenate([tri[:, [0, 1]], tri[:, [1, 2]], tri[:, [2, 0]]])
    return np.unique(np.concatenate([e, e[:, ::-1]]), axis=0)


def islands(n, e, same=None):
    """이어진 덩어리 번호. same 을 주면 그 값이 같은 이웃끼리만 이음"""
    if same is not None:
        e = e[same[e[:, 0]] == same[e[:, 1]]]
    c = np.arange(n)
    while True:
        m = c.copy()
        np.minimum.at(m, e[:, 0], c[e[:, 1]])
        m = m[m]
        if (m == c).all():
            return c
        c = m


def vote(labels, e, k, iters, self_w=2.0, keep=None):
    """이웃의 많은 쪽을 따라감. keep 이 참인 덩이의 꼭짓점은 그대로 둠"""
    n = len(labels)
    for _ in range(iters):
        cnt = np.zeros((n, k))
        cnt[np.arange(n), labels] += self_w
        np.add.at(cnt, (e[:, 0], labels[e[:, 1]]), 1)
        new = cnt.argmax(1)
        labels = np.where(keep[labels], labels, new) if keep is not None else new
    return labels


def bind(q, tri, src_p, src_j, lo, hi, soft):
    """꼭짓점마다 뼈 넷과 무게"""
    n = len(q)
    e = weld_edges(tri)
    # 상자가 덜 맞은 축은 무게를 매길 때만 마저 맞춤(간단한 모형의 관절 자리에 겹치게)
    a, b = q.min(0), q.max(0)
    w = (q - a) / np.maximum(b - a, 1e-9) * (hi - lo) + lo
    smp, k = spread(src_p, 9000)
    sj = src_j[k]
    bones = np.unique(src_j)
    size = float((hi - lo).max())
    dist = np.full((n, len(bones)), np.inf)
    for bi, bo in enumerate(bones):
        s = smp[sj == bo]
        if len(s) == 0:
            s = src_p[src_j == bo].reshape(-1, 3)
        dist[:, bi] = nearest(w, s)[1]
        x = src_p[src_j == bo][:, :, 0]
        if x.min() > 0:
            dist[w[:, 0] < -0.01 * size, bi] = np.inf
        elif x.max() < 0:
            dist[w[:, 0] > 0.01 * size, bi] = np.inf
    lb = dist.argmin(1)
    lb = vote(lb, e, len(bones), 2)
    # 한 뼈의 꼭짓점이 여러 섬으로 흩어지면 가장 큰 섬(과 그 셋째 몫이 넘는 섬)만 두고 나머지는 이웃을 따르게 함
    for _ in range(12):
        c = islands(n, e, lb)
        size_of = np.bincount(c, minlength=n)[c]
        top = np.array([size_of[lb == i].max() if (lb == i).any() else 0 for i in range(len(bones))])
        stray = size_of < top[lb] * 0.33
        if not stray.any():
            break
        cnt = np.zeros((n, len(bones)))
        ok = ~stray[e[:, 1]]
        np.add.at(cnt, (e[ok, 0], lb[e[ok, 1]]), 1)
        go = stray & (cnt.sum(1) > 0)
        if not go.any():
            break
        lb = np.where(go, cnt.argmax(1), lb)
    W = np.zeros((n, len(bones)))
    W[np.arange(n), lb] = 1
    edge = np.linalg.norm(q[e[:, 0]] - q[e[:, 1]], axis=1).mean()
    iters = int(np.clip((soft * size / edge) ** 2 * 2, 2, 60))
    deg = np.maximum(np.bincount(e[:, 0], minlength=n), 1)[:, None]
    for _ in range(iters):
        s = np.zeros_like(W)
        np.add.at(s, e[:, 0], W[e[:, 1]])
        W = 0.5 * W + 0.5 * s / deg
    # 떨어진 작은 조각(눈알 같은 것)은 닿아 있는 몸을 통째로 따라감. 안 그러면 조각이 찌그러지거나 떨어져 나감
    c = islands(n, e)
    big = np.zeros(n, bool)
    small = []
    for r in np.unique(c):
        m = c == r
        if np.linalg.norm(q[m].max(0) - q[m].min(0)) < 0.08 * size:
            small.append(m)
        else:
            big |= m
    for m in small:
        if big.any():
            at = nearest(q[m], q[big])
            W[m] = W[np.nonzero(big)[0][at[0][at[1].argmin()]]]
    o = np.argsort(-W, axis=1, kind="stable")[:, :4]
    ww = np.take_along_axis(W, o, 1)
    ww[ww < 0.01] = 0
    ww /= ww.sum(1, keepdims=True)
    return np.where(ww > 0, bones[o], 0), ww, lb, bones, len(np.unique(c)), iters


def cut_weights(q, sp, bone_no):
    """표의 관절(joints)로 나눈 무게. (뼈 번호 넷, 무게 넷)"""
    def step(d, w):
        t = np.clip(d / w + 0.5, 0, 1)
        return t * t * (3 - 2 * t)
    W = {sp["body"]: np.ones(len(q))}
    for nm, s in sp["joints"].items():
        d = np.array(s["dir"], float)
        f = step((q - np.array(s.get("cut", s["at"]))) @ (d / np.linalg.norm(d)), s["soft"])
        if "side" in s:
            f = f * (q[:, 0] * s["side"] > 0)
        if "z" in s:
            z = q[:, 2] + s.get("lean", 0) * (abs(q[:, 0]) - abs(s["at"][0]))
            f = f * step(z - s["z"][0], s["soft"] * 0.5) * step(s["z"][1] - z, s["soft"] * 0.5)
        up = s.get("from", sp["body"])
        W[nm] = W[up] * f
        W[up] = W[up] * (1 - f)
    names = list(W)
    M = np.stack([W[k] for k in names], 1)
    o = np.argsort(-M, axis=1, kind="stable")[:, :4]
    ww = np.take_along_axis(M, o, 1)
    ww[ww < 0.01] = 0
    ww /= ww.sum(1, keepdims=True)
    return np.where(ww > 0, np.array([bone_no[k] for k in names])[o], 0), ww


def quat_mat(q):
    x, y, z, w = q
    return np.array([[1 - 2 * (y * y + z * z), 2 * (x * y - z * w), 2 * (x * z + y * w)], [2 * (x * y + z * w), 1 - 2 * (x * x + z * z), 2 * (y * z - x * w)],
                     [2 * (x * z - y * w), 2 * (y * z + x * w), 1 - 2 * (x * x + y * y)]])


def quat_mul(a, b):
    x1, y1, z1, w1 = np.moveaxis(np.asarray(a, float), -1, 0)
    x2, y2, z2, w2 = np.moveaxis(np.asarray(b, float), -1, 0)
    return np.stack([w1 * x2 + x1 * w2 + y1 * z2 - z1 * y2, w1 * y2 - x1 * z2 + y1 * w2 + z1 * x2, w1 * z2 + x1 * y2 - y1 * x2 + z1 * w2, w1 * w2 - x1 * x2 - y1 * y2 - z1 * z2], -1)


def refit(nodes, clips, sp):
    """관절을 받은 몸의 자리로 옮김. nodes 와 clips 를 고치고 뼈마다의 쉬는 자리(역행렬)를 냄.
    clips: {이름: {(마디, 갈래): (때, 값)}}. 돌림은 간단한 모형의 것 그대로(calm, rest 만 고침)"""
    no = {n["name"]: i for i, n in enumerate(nodes)}
    par = {c: i for i, n in enumerate(nodes) for c in n.get("children", [])}
    old = {i: np.array(n.get("translation", [0, 0, 0]), float) for i, n in enumerate(nodes)}
    world = {}

    def walk(i, up):
        n = nodes[i]
        j = sp["joints"].get(n["name"])
        if j:
            n["translation"] = [round(float(v), 6) for v in (np.linalg.inv(up) @ np.array([*j["at"], 1.0]))[:3]]
        m = np.eye(4)
        m[:3, :3] = quat_mat(n.get("rotation", [0, 0, 0, 1])) * np.array(n.get("scale", [1, 1, 1]))
        m[:3, 3] = n.get("translation", [0, 0, 0])
        world[i] = up @ m
        for c in n.get("children", []):
            walk(c, world[i])
    walk(0, np.eye(4))
    rest_q = {i: np.array(n.get("rotation", [0, 0, 0, 1]), float) for i, n in enumerate(nodes)}
    conj = np.array([-1, -1, -1, 1])
    for name, ch in clips.items():
        for (i, path), (t, v) in list(ch.items()):
            if path == "translation":
                ch[i, path] = (t, v - old[i] + np.array(nodes[i].get("translation", [0, 0, 0])))
            k = sp.get("calm", {}).get(name, {}).get(nodes[i]["name"])
            if path == "rotation" and k is not None:
                d = quat_mul(v, rest_q[i] * conj)
                d *= np.where(d[:, 3:] < 0, -1, 1)
                a = np.arccos(np.clip(d[:, 3:], -1, 1))
                ax = d[:, :3] / np.maximum(np.sin(a), 1e-9)
                ch[i, path] = (t, quat_mul(np.concatenate([ax * np.sin(a * k), np.cos(a * k)], 1), rest_q[i]))
        if not sp.get("legs"):
            continue
        # 몸을 낮추면 다리의 관절도 그만큼 낮추고 다리를 줄여 발을 땅에 둠(간단한 모형은 발이 땅에서 뜸)
        mid = par[no[sp["body"]]]
        up = world[par[mid]][1, 1]
        base = np.array(nodes[mid].get("translation", [0, 0, 0]), float)
        t, v = ch.get((mid, "translation"), (np.zeros(1), base[None]))
        r = sp.get("rest") if name == "rest" else None
        if r:
            v = np.repeat((base - [0, r["drop"] / up, 0])[None], len(t), 0)
        ch[mid, "translation"] = (t, v)
        drop = max(0.0, float((base[1] - v[:, 1]).min())) * up
        for leg in sp["legs"]:
            i = no[leg]
            at = np.array(nodes[i]["translation"], float)
            ch[i, "translation"] = (np.zeros(1), (at - [0, drop / up, 0])[None])
            fold = (r or {}).get("legs", {}).get(leg)
            tall = sp["joints"][leg]["at"][1]
            ch[i, "scale"] = (np.zeros(1), np.array([[1, 1 if fold else (tall - drop) / tall, 1]]))
            if fold:
                h = np.radians(fold) / 2
                ch[i, "rotation"] = (np.zeros(1), np.array([[np.sin(h), 0, 0, np.cos(h)]]))
    # 줄기를 쥐고 매달린 몸짓: 서 있는 몸짓에 다리의 돌림만 바꿈(발을 가운데로 모으고 앞발은 위, 뒷발은 아래로 뻗음)
    if sp.get("cling"):
        for new, base in (("cling", "idle"), ("cling_alert", "alert")):
            clips[new] = dict(clips[base])
            for leg, (reach, grip) in sp["cling"].items():
                x, z = np.radians([reach, grip]) / 2
                clips[new][no[leg], "rotation"] = (np.zeros(1), quat_mul([0, 0, np.sin(z), np.cos(z)], [np.sin(x), 0, 0, np.cos(x)])[None])
    return {i: np.linalg.inv(w) for i, w in world.items()}


def normals(q, tri):
    f = np.cross(q[tri[:, 1]] - q[tri[:, 0]], q[tri[:, 2]] - q[tri[:, 0]])
    n = np.zeros_like(q)
    for i in range(3):
        np.add.at(n, tri[:, i], f)
    return n / np.maximum(np.linalg.norm(n, axis=1, keepdims=True), 1e-12)


def colours(rgb, e, sp):
    """꼭짓점마다 덩이 번호. 표(meshy_in_table.py)의 셋째 칸 빛깔 가운데 가장 가까운 것"""
    ref = [(i, hex_rgb(h)) for i, b in enumerate(sp["blobs"]) for h in b[2]]
    own = np.array([i for i, _ in ref])
    at, _ = nearest(lab(rgb), lab(np.array([c for _, c in ref])))
    keep = np.array([b[3] for b in sp["blobs"]])
    return vote(own[at], e, len(sp["blobs"]), sp["smooth"], keep=keep)


def add_eyes(q, tri, blob, J, W, sp):
    """표의 eyes 자리에 둥근 눈을 얹음. 꼭짓점 빛깔만으로는 성긴 그물에서 눈이 모나게 나옴.
    받은 그림의 눈 둘레는 다른 덩이로 지우고, 받은 눈알보다 조금 큰 공의 앞쪽만 같은 그물에 더함. 뼈는 가장 가까운 꼭짓점의 것"""
    ey, SEG = sp["eyes"], 20
    parts = [[q], [tri], [blob.copy()], [J], [W]]
    count = len(q)

    def cap(mid, n, r, deg, rings, b, like):
        """공(mid, r)에서 n 쪽으로 deg 도까지의 겉"""
        nonlocal count
        u = np.cross([0, 1, 0], n)
        u /= np.linalg.norm(u)
        v = np.cross(n, u)
        ang = np.arange(SEG) / SEG * 2 * np.pi
        pts = [mid + n * r]
        for t in np.radians(deg) * np.arange(1, rings + 1) / rings:
            pts += list(mid + r * (n * np.cos(t) + np.sin(t) * (np.cos(ang)[:, None] * u + np.sin(ang)[:, None] * v)))
        f = [[0, 1 + i, 1 + (i + 1) % SEG] for i in range(SEG)]
        for a in range(1, 1 + (rings - 1) * SEG, SEG):
            for i in range(SEG):
                j = (i + 1) % SEG
                f += [[a + i, a + SEG + i, a + SEG + j], [a + i, a + SEG + j, a + j]]
        for lst, x in zip(parts, (np.array(pts), np.array(f) + count, np.full(len(pts), b), np.repeat(J[[like]], len(pts), 0), np.repeat(W[[like]], len(pts), 0))):
            lst.append(x)
        count += len(pts)

    for side in (1, -1):
        flip = np.array([side, 1, 1])
        c, n = np.array(ey["at"], float) * flip, np.array(ey["dir"], float) * flip
        n /= np.linalg.norm(n)
        d = np.linalg.norm(q - c, axis=1)
        parts[2][0][(d < ey["wipe"]) & np.isin(blob, ey["gone"])] = ey["skin"]
        like = nearest((c + n * ey["r"])[None], q)[0][0]
        cap(c, n, ey["r"], ey["deg"], 5, ey["dark"], like)
        if "shine" in ey:
            # 반짝임: 위 앞쪽에 작은 점 하나
            m = n + np.array([0, 0.42, 0.30])
            m /= np.linalg.norm(m)
            cap(c + m * ey["r"] * 0.85, m, ey["r"] * 0.2, 90, 2, ey["shine"], like)
    return [np.concatenate(x) for x in parts]


def palette(rgb, k=8):
    """받은 그림의 빛깔을 k 덩이로 줄여 (빛깔, 몫). 표의 셋째 칸을 고를 때 봄"""
    x = lab(rgb)
    c = x[[0]]
    for _ in range(k - 1):
        c = np.concatenate([c, x[[nearest(x, c)[1].argmax()]]])
    for _ in range(15):
        at = nearest(x, c)[0]
        c = np.array([x[at == i].mean(0) if (at == i).any() else c[i] for i in range(k)])
    at = nearest(x, c)[0]
    out = [("#%02x%02x%02x" % tuple(np.rint(np.median(rgb[at == i], 0) * 255).astype(int)), float((at == i).mean())) for i in range(k) if (at == i).any()]
    return sorted(out, key=lambda t: -t[1])


def main():
    sp_id, npz = [a for a in sys.argv[1:] if not a.startswith("--")][:2]
    sp = meshy_in_table.get(sp_id)
    out = os.path.abspath(arg("out", ANIMALS))
    warn = []
    d = np.load(npz)
    p, tri, rgb = d["pos"], d["tri"].astype(np.int64), d["rgb"]
    r = Read(os.path.join(ANIMALS, sp_id + ".glb"))
    at = r.j["meshes"][0]["primitives"][0]["attributes"]
    S = r.acc(at["POSITION"]).astype(float).reshape(-1, 3, 3)
    SJ = r.acc(at["JOINTS_0"])[::3, 0].astype(int)
    lo, hi = S.reshape(-1, 3).min(0), S.reshape(-1, 3).max(0)
    axis = AX[sp["fit"]]
    yaw = arg("yaw", sp["yaw"])
    if yaw is None:
        yaw, sure = find_yaw(p, tri, spread(S, 700)[0], lo, hi, axis)
        print("앞 찾기: %d도 돌림(다른 쪽보다 %.2f배 잘 맞음)" % (yaw, sure))
        if sure < 1.2:
            warn.append("앞뒤가 헷갈림. 견줌 그림에서 앞이 틀렸으면 --yaw=%d 로 다시" % ((yaw + 180) % 360))
    q, k = fit(turn(p, float(yaw)), lo, hi, axis, sp["stretch"])
    size, want = q.max(0) - q.min(0), hi - lo
    for i, nm in enumerate(["폭이", "키가", "길이가"]):
        if abs(size[i] / want[i] - 1) > 0.02:
            warn.append("%s 간단한 모형과 다름: %.3f m, 간단한 모형 %.3f m" % (nm, size[i], want[i]))
    e = weld_edges(tri)
    skin = copy.deepcopy(r.j["skins"][0])
    if sp.get("joints"):
        J, W = cut_weights(q, sp, {r.j["nodes"][i]["name"]: k for k, i in enumerate(skin["joints"])})
        shells, iters = len(np.unique(islands(len(q), e))), 0
    else:
        J, W, lb, bones, shells, iters = bind(q, tri, S, SJ, lo, hi, sp["soft"])
        lost = [int(b) for i, b in enumerate(bones) if not (lb == i).any()]
        if lost:
            warn.append("꼭짓점을 못 받은 뼈: %s" % ", ".join("n%d" % (b) for b in lost))
    blob = colours(rgb, e, sp)
    if sp.get("eyes"):
        q, tri, blob, J, W = add_eyes(q, tri, blob, J, W, sp)
        size = q.max(0) - q.min(0)         # 눈자루 끝의 눈처럼 상자 밖으로 나온 만큼도 적음
    share = np.bincount(blob, minlength=len(sp["blobs"])) / len(blob)
    print("받은 그림의 빛깔: " + "  ".join("%s %d%%" % (h, round(s * 100)) for h, s in palette(rgb)))
    print("덩이: " + "  ".join("%s %d%%" % (b[0], round(s * 100)) for b, s in zip(sp["blobs"], share)))
    for b, s in zip(sp["blobs"], share):
        if s == 0:
            warn.append("빈 덩이: %s. meshy_in_table.py 의 셋째 칸을 위의 빛깔로 고침" % b[0])

    g = GLB()
    mat = g.material("gd_meshy_color", rough=0.9, metal=0.0, double_sided=False)
    pal = np.rint(to_lin(np.array([hex_rgb(b[1]) for b in sp["blobs"]])) * 255).astype(np.uint8)
    n = len(q)
    if n > 65535:
        raise SystemExit("꼭짓점이 너무 많음: %d" % n)
    attrs = {"POSITION": g.accessor(q, FLOAT, "VEC3", ARRAY_BUFFER, minmax=True),
             "NORMAL": g.accessor(normals(q, tri), FLOAT, "VEC3", ARRAY_BUFFER),
             "COLOR_0": g.accessor(np.concatenate([pal[blob], np.full((n, 1), 255, np.uint8)], 1), UBYTE, "VEC4", ARRAY_BUFFER, normalized=True),
             "TEXCOORD_0": g.dummy_uv(n),
             "JOINTS_0": g.accessor(J, USHORT, "VEC4", ARRAY_BUFFER),
             "WEIGHTS_0": g.accessor(W, FLOAT, "VEC4", ARRAY_BUFFER)}
    ia = g.accessor(tri.reshape(-1), USHORT, "SCALAR", ELEMENT_ARRAY_BUFFER)
    g.meshes.append({"name": "body", "primitives": [{"attributes": attrs, "indices": ia, "material": mat, "mode": 4}]})
    # 뼈대와 몸짓은 간단한 모형에서 그대로
    g.nodes = copy.deepcopy(r.j["nodes"])
    kind = g.nodes[0]["extras"]["gd_kind"]
    g.nodes[0]["extras"].update(gd_height=round(float(size[1]), 4), gd_length=round(float(size[2]), 4), gd_width=round(float(size[0]), 4))
    moves = {}
    for a in r.j["animations"]:
        if a["name"].startswith("fly"):
            continue                        # 접은 날개는 펼 수 없음. 날 때는 간단한 모형으로 바꿔 끼움
        ch = moves[a["name"].replace("-loop", "")] = {}
        for c in a["channels"]:
            s = a["samplers"][c["sampler"]]
            ch[c["target"]["node"], c["target"]["path"]] = (r.acc(s["input"])[:, 0], r.acc(s["output"]))
    ibm = r.acc(skin["inverseBindMatrices"])
    if sp.get("joints"):
        inv = refit(g.nodes, moves, sp)
        ibm = np.stack([inv[i].T.reshape(-1) for i in skin["joints"]])
    skin["inverseBindMatrices"] = g.accessor(ibm, FLOAT, "MAT4")
    g.skins = [skin]
    clips = {}
    for name, m in moves.items():
        ch = [(i, path, t, v) for (i, path), (t, v) in m.items()]
        add_animation(g, name + "-loop", ch)
        clips[name] = round(float(max(c[2][-1] for c in ch)), 4)
    data = g.pack(extras={"gd_source": "meshy_in"})
    fname = sp_id + "_meshy_color.glb"
    os.makedirs(out, exist_ok=True)
    if sp.get("trial") and out == ANIMALS:
        raise SystemExit("%s 는 시험에만 씀. --out= 으로 다른 폴더를 줌" % sp_id)
    with open(os.path.join(out, fname), "wb") as f:
        f.write(data)
    if out == ANIMALS:
        MF.update(os.path.join(out, "manifest.json"), {fname: {
            "id": sp_id, "role": "meshy_color", "kind": kind, "stage": None, "tris": count_tris(g), "bytes": len(data),
            "height": round(float(size[1]), 4), "length": round(float(size[2]), 4), "width": round(float(size[0]), 4), "ground": round(float(q[:, 1].min()), 4),
            "surfaces": 1, "bones": len(skin["joints"]), "clips": clips, "forward": "+Z", "received": True,
            "blobs": [{"name": b[0], "color": b[1], "share": round(float(s), 3)} for b, s in zip(sp["blobs"], share)]}})
    print("%s: 세모 %d, %.0f KB, 키 %.3f 길이 %.3f 폭 %.3f m, 조각 %d, 섞기 %d번" % (fname, count_tris(g), len(data) / 1024, size[1], size[2], size[0], shells, iters))
    for w in warn:
        print("볼 것: " + w)


if __name__ == "__main__":
    main()
