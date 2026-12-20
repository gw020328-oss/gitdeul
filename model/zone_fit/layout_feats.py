"""GD-57 판의 놓임 변수 셋을 판과 지도에서 같은 식으로 셈 (2026-12-20, `reports/판의 입력 늘리기 (계획).md`)

변수(무리 칸 = 바닷가는 물가 무리, 숲은 숲 무리):
- edge : 이웃한 칸 짝 90개 가운데 두 무리가 맞닿은 짝의 몫
- big  : 무리 칸 가운데 가장 큰 이어진 덩어리에 든 몫(무리 칸이 없으면 0)
- cp   : 가운데 열아홉 칸의 무리 몫 - 둘레 열여덟 칸의 무리 몫
지도: 자리를 가운데로 37칸 육각 판을 놓고, 칸마다 일곱 점(가운데와 둘레 여섯)의 WorldCover 값 가운데 많은 쪽으로 무리를 정함.
쓰는 법: python layout_feats.py <coast|forest> <점 csv(src,row,lat,lon)> <나올 parquet>   (읽기만 함, 받기 없음)
"""
import os, sys, glob, math, zlib, time
from pathlib import Path
from collections import OrderedDict
import numpy as np

CELLS = [(q, r) for q in range(-3, 4) for r in range(-3, 4) if abs(q + r) <= 3]
IDX = {c: i for i, c in enumerate(CELLS)}
DIRS = [(1, 0), (-1, 0), (0, 1), (0, -1), (1, -1), (-1, 1)]
EDGES = np.array(sorted({tuple(sorted((IDX[c], IDX[(c[0] + dq, c[1] + dr)]))) for c in CELLS for dq, dr in DIRS if (c[0] + dq, c[1] + dr) in IDX}))
NBR = [[IDX[(c[0] + dq, c[1] + dr)] for dq, dr in DIRS if (c[0] + dq, c[1] + dr) in IDX] for c in CELLS]
RING = np.array([max(abs(q), abs(r), abs(q + r)) for q, r in CELLS]); INNER = RING <= 2; OUTER = RING == 3
assert len(CELLS) == 37 and len(EDGES) == 90 and INNER.sum() == 19 and OUTER.sum() == 18
SCALES = {"0.5": 0.5, "1": 1.0, "2": 2.0}   # 판의 가로(칸 일곱)가 지도에서 몇 km
GROUP = {"coast": {"mud", "mixed", "sand", "channel"}, "forest": {"broadleaf", "conifer", "valley"},
         "field": {"water", "marsh", "reedbed"}, "stream": {"riffle", "pool", "weir"}}   # 들녘, 냇가는 12월 20일 덧붙인 계획


def feats(G):
    """G: (N, 37) bool -> (N, 3) [edge, big, cp]"""
    G = np.asarray(G, bool); N = len(G)
    edge = (G[:, EDGES[:, 0]] != G[:, EDGES[:, 1]]).mean(1)
    lab = np.where(G, np.arange(37)[None, :], 99)
    while True:
        new = lab.copy()
        for i, nb in enumerate(NBR):
            m = np.min(lab[:, nb], 1); new[:, i] = np.where(G[:, i], np.minimum(new[:, i], m), 99)
        if (new == lab).all(): break
        lab = new
    cnt = np.zeros(N)
    for k in range(37): cnt = np.maximum(cnt, ((lab == k) & G).sum(1))
    n = G.sum(1); big = np.divide(cnt, n, out=np.zeros(N), where=n > 0)
    cp = G[:, INNER].mean(1) - G[:, OUTER].mean(1)
    return np.c_[edge, big, cp]


def board_layout(start, tiles, base):
    """base.json 의 처음 놓임('q,r' -> 칸) -> 37칸의 칸 번호"""
    L = np.full(37, tiles.index(base))
    for k, t in start.items():
        q, r = map(int, k.split(",")); L[IDX[(q, r)]] = tiles.index(t)
    return L


def walks(L0, T, n=2000, steps=20, seed=0):
    """처음 판에서 걸음 n개, 걸음마다 칸 하나를 steps번 바꿈. 반은 아무 칸 아무 종류, 반은 고른 종류가 있는 칸의 이웃 칸(뭉쳐 놓기).
    나오는 것: 판(M x 37 칸 번호), 이웃 짝(I, J: 한 걸음 앞뒤), 처음 판에서의 걸음 수"""
    rng = np.random.default_rng(seed); out = [L0.copy()]; I, J, D = [], [], [0]
    for w in range(n):
        L = L0.copy(); prev = 0
        for s in range(steps):
            if w % 2 == 0:
                c = int(rng.integers(37)); t = int(rng.choice([x for x in range(T) if x != L[c]]))
            else:
                t = int(rng.integers(T)); cand = sorted({b for a in np.where(L == t)[0] for b in NBR[a] if L[b] != t})
                if cand: c = int(rng.choice(cand))
                else:
                    c = int(rng.choice(np.where(L != t)[0])) if (L != t).any() else int(rng.integers(37))
                    if L[c] == t: t = (t + 1) % T
            L = L.copy(); L[c] = t; out.append(L); cur = len(out) - 1; I.append(prev); J.append(cur); D.append(s + 1); prev = cur
    return np.array(out), np.array(I), np.array(J), np.array(D)


# ------------------------------------------------------------------ 지도(WorldCover 10m, data_raw/worldcover, 02_land_points.py 와 같은 읽기)
# 지도 폴더: 환경 변수 GITDEUL_WORLDCOVER, 없으면 깃들 폴더(같은 폴더의 find_models.py 와 같은 자리)의 data_raw/worldcover
WC = os.path.join(os.environ.get("GITDEUL_WORLDCOVER") or str(Path.home() / "Desktop/dev/깃들/data_raw/worldcover"), ""); RES = 1 / 12000
_files = None; _cache = OrderedDict()
def _open():
    global _files
    if _files is None:
        import tifffile
        _files = {}
        if not glob.glob(WC + "*_Map.tif"):
            raise SystemExit(f"WorldCover 지도(*_Map.tif)를 {WC} 에서 찾지 못함. 환경 변수 GITDEUL_WORLDCOVER 에 지도 폴더를 줌")
        for f in glob.glob(WC + "*_Map.tif"):
            tf = tifffile.TiffFile(f); p = tf.pages[0]; tags = {t.name: t.value for t in p.tags.values()}
            _files[(round(tags["ModelTiepointTag"][3]), round(tags["ModelTiepointTag"][4]))] = (tf, p)
    return _files
def _tile(fk, ti):
    k = (fk, ti)
    if k in _cache: _cache.move_to_end(k); return _cache[k]
    tf, p = _open()[fk]; fh = tf.filehandle; fh.seek(p.dataoffsets[ti])
    a = np.frombuffer(zlib.decompress(fh.read(p.databytecounts[ti])), dtype=np.uint8).reshape(1024, 1024); _cache[k] = a
    if len(_cache) > 400: _cache.popitem(last=False)
    return a
def wc_sample(LA, LO):
    F = _open(); fx_ = (3 * np.floor(LO / 3)).astype(int); fy_ = (3 * np.floor(LA / 3) + 3).astype(int)
    row = ((fy_ - LA) / RES).astype(int); col = ((LO - fx_) / RES).astype(int); ti = (row // 1024) * 36 + (col // 1024)
    out = np.zeros(len(LO), np.uint8); key = fx_.astype(np.int64) * 10 ** 7 + fy_.astype(np.int64) * 10 ** 4 + ti
    o = np.argsort(key, kind="stable"); ks = key[o]; br = np.r_[0, np.where(np.diff(ks))[0] + 1, len(ks)]
    for a, b in zip(br[:-1], br[1:]):
        idx = o[a:b]; fk = (int(fx_[idx[0]]), int(fy_[idx[0]]))
        if fk in F: out[idx] = _tile(fk, int(ti[idx[0]]))[row[idx] % 1024, col[idx] % 1024]
    return out


def map_groups(zone, lat, lon, width_km):
    """자리마다 지도 위 37칸 판의 무리(N x 37 bool)와 빈 값(WorldCover 0)의 몫"""
    s = width_km * 1000 / 7.0
    cq = np.array([c[0] for c in CELLS]); cr = np.array([c[1] for c in CELLS])
    cx = s * (cq + cr / 2.0); cy = s * (math.sqrt(3) / 2) * cr
    ang = np.radians(np.arange(6) * 60 + 30); ox = np.r_[0, 0.35 * s * np.cos(ang)]; oy = np.r_[0, 0.35 * s * np.sin(ang)]
    X = cx[:, None] + ox[None, :]; Y = cy[:, None] + oy[None, :]   # 37 x 7 (m)
    N = len(lat); out = np.zeros((N, 37), bool); nod = np.zeros(N)
    for a in range(0, N, 4000):
        la, lo = lat[a:a + 4000, None, None], lon[a:a + 4000, None, None]
        LA = la + Y[None] / 110570.0; LO = lo + X[None] / (111320.0 * np.cos(np.radians(la)))
        v = wc_sample(LA.ravel(), LO.ravel()).reshape(len(la), 37, 7)
        g = ((v == 80) | (v == 0)) if zone == "coast" else (v == 10) if zone == "forest" else ((v == 80) | (v == 90))   # 바닷가: 물(80), 지도 밖 바다(0)도 물가로 봄
        out[a:a + 4000] = g.sum(2) >= 4; nod[a:a + 4000] = (v == 0).mean((1, 2))
    return out, nod


if __name__ == "__main__":
    import pandas as pd
    zone, pin, pout = sys.argv[1:4]; t0 = time.time()
    P = pd.read_csv(pin); U = P[["lat", "lon"]].drop_duplicates().reset_index(drop=True)
    res = U.copy()
    for nm, w in SCALES.items():
        G, nod = map_groups(zone, U.lat.values, U.lon.values, w); F = feats(G)
        res[f"edge_{nm}"], res[f"big_{nm}"], res[f"cp_{nm}"] = F.T; res[f"grp_{nm}"] = G.mean(1); res[f"nodata_{nm}"] = nod
        print("축척", nm, "km", f"{time.time() - t0:.0f}s", "무리 몫 가운데", round(float(np.median(G.mean(1))), 3), "빈 값 몫 평균", round(float(nod.mean()), 4), flush=True)
    P.merge(res, on=["lat", "lon"], how="left").to_parquet(pout); print("끝", len(P), "줄", len(U), "자리")
