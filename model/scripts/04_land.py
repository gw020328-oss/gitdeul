"""장소마다 둘레의 땅 조건을 센다. 반지름 1km(판)와 5km(둘레).
- WorldCover 2021 (10m): 숲 10, 관목 20, 풀밭 30, 농경지 40, 건물 50, 맨땅 60, 물 80, 습지 90
- 바다: WorldCover 의 물 가운데 넓게 이어진 것 (약 150m 격자에서 가는 물길을 지우고 큰 덩어리만 남김)
- 내륙습지 지도: 50m 격자로 칠해 두고 표본 점이 그 안에 드는지 본다
- 팜맵: 필지 중심을 100m 격자에 넓이로 쌓고 원 안을 더한다
나오는 것: cache/seamask.npz, cache/wetland_cells.npy, cache/sites.parquet"""
import glob, math, time, zlib, zipfile, numpy as np, pandas as pd, tifffile
from pathlib import Path
from collections import OrderedDict
from scipy import ndimage
from matplotlib.path import Path as MPath
from geo import to_tm, iter_polygons
ROOT = Path(__file__).resolve().parents[2]; C = ROOT / "model/cache"; t0 = time.time()
def log(*a): print(*a, round(time.time() - t0), "s", flush=True)

# ---------- WorldCover 파일 ----------
FILES = {}
for f in glob.glob(str(ROOT / "data_raw/worldcover/*_Map.tif")):
    tf = tifffile.TiffFile(f); p = tf.pages[0]; tags = {t.name: t.value for t in p.tags.values()}
    FILES[(round(tags["ModelTiepointTag"][3]), round(tags["ModelTiepointTag"][4]))] = (tf, p)   # (서쪽 경도, 북쪽 위도)
RES = 1 / 12000
def read_tile(fk, ti):
    tf, p = FILES[fk]; fh = tf.filehandle; fh.seek(p.dataoffsets[ti])
    return np.frombuffer(zlib.decompress(fh.read(p.databytecounts[ti])), dtype=np.uint8).reshape(1024, 1024)

# ---------- 바다 가르기 ----------
SEA = C / "seamask.npz"; G = 750   # 1/750 도 격자 (약 150m)
LAT_N, LON_W = 39.0, 123.0; NR, NC = int(6 * G), int(9 * G)
if not SEA.exists():
    W = np.zeros((NR, NC), np.float32); V = np.zeros((NR, NC), np.float32)
    for (lw, ln), (tf, p) in FILES.items():
        nt = int(math.ceil(36000 / 1024))
        for ti in range(len(p.dataoffsets)):
            if p.databytecounts[ti] == 0: continue
            a = read_tile((lw, ln), ti); r0, c0 = (ti // nt) * 1024, (ti % nt) * 1024
            h, w = min(1024, 36000 - r0), min(1024, 36000 - c0); a = a[:h, :w]
            hb, wb = h // 16, w // 16; a = a[:hb * 16, :wb * 16].reshape(hb, 16, wb, 16)
            gr = int(round((LAT_N - ln) * G)) + r0 // 16; gc = int(round((lw - LON_W) * G)) + c0 // 16
            W[gr:gr + hb, gc:gc + wb] += (a == 80).mean((1, 3)); V[gr:gr + hb, gc:gc + wb] += (a > 0).mean((1, 3))
        log("바다 격자", lw, ln)
    water = W > 0.5
    disk = lambda r: (np.add.outer(np.arange(-r, r + 1) ** 2, np.arange(-r, r + 1) ** 2) <= r * r)
    op = ndimage.binary_opening(water, structure=disk(8))           # 폭 2.4km 보다 가는 물을 지운다
    lab, n = ndimage.label(op); sz = ndimage.sum(np.ones_like(lab), lab, index=np.arange(1, n + 1))
    big = np.isin(lab, 1 + np.where(sz * (0.148 ** 2) > 3000)[0])   # 3,000km² 넘는 덩어리만 바다
    sea = water & ndimage.binary_dilation(big, structure=disk(12))
    np.savez_compressed(SEA, sea=sea); log("바다 격자 끝. 바다 칸", int(sea.sum()), "물 칸", int(water.sum()))
SEAM = np.load(SEA)["sea"]

# ---------- 내륙습지를 50m 격자로 ----------
WETF = C / "wetland_cells.npy"; WG = 50.0
if not WETF.exists():
    z = zipfile.ZipFile(ROOT / "data_raw/wetland_inland/inland_wetlands_20220720.zip")
    shp = z.read([n for n in z.namelist() if n.endswith(".shp")][0]); cells = []
    for i, rings in iter_polygons(shp):
        if not rings: continue
        allp = np.vstack(rings); x0, y0 = np.floor(allp.min(0) / WG); x1, y1 = np.ceil(allp.max(0) / WG)
        gx, gy = np.meshgrid(np.arange(x0, x1 + 1), np.arange(y0, y1 + 1)); pts = np.c_[(gx.ravel() + .5) * WG, (gy.ravel() + .5) * WG]
        ins = np.zeros(len(pts), bool)
        for r in rings: ins ^= MPath(r).contains_points(pts)        # 짝홀 규칙: 구멍은 빠진다
        k = (gx.ravel()[ins].astype(np.int64) * 100000 + gy.ravel()[ins].astype(np.int64)); cells.append(k)
    cells = np.unique(np.concatenate(cells)); np.save(WETF, cells); log("습지 격자 칸", len(cells), "넓이 km²", len(cells) * WG * WG / 1e6)
WET = np.load(WETF)

# ---------- 팜맵을 100m 격자에 ----------
FG = 100.0
fp = pd.read_parquet(C / "farm_parcels.parquet")
FCLS = {"논": 0, "밭": 1, "과수": 1, "시설": 2}
fp = fp[fp.cls.astype(str).isin(FCLS)]; fk = fp.cls.astype(str).map(FCLS).values
fx = np.floor(fp.x.values / FG).astype(np.int64); fy = np.floor(fp.y.values / FG).astype(np.int64)
FX0, FY0 = fx.min(), fy.min(); FNX, FNY = fx.max() - FX0 + 1, fy.max() - FY0 + 1
FARM = np.zeros((3, FNX, FNY), np.float32)
for k in range(3):
    s = fk == k; np.add.at(FARM[k], (fx[s] - FX0, fy[s] - FY0), fp.area.values[s])
log("팜맵 격자", FARM.shape, "논 km²", FARM[0].sum() / 1e6, "밭과수", FARM[1].sum() / 1e6, "시설", FARM[2].sum() / 1e6)
del fp

# ---------- 장소마다 ----------
v = pd.read_parquet(C / "visits.parquet"); S = v.groupby("loc").agg(lat=("llat", "first"), lon=("llon", "first")).reset_index()
cache = OrderedDict()
def tile(fkk, ti):
    k = (fkk, ti)
    if k in cache: cache.move_to_end(k); return cache[k]
    a = read_tile(fkk, ti); cache[k] = a
    if len(cache) > 800: cache.popitem(last=False)
    return a
def wc_sample(LA, LO):
    fx_ = (3 * np.floor(LO / 3)).astype(int); fy_ = (3 * np.floor(LA / 3) + 3).astype(int)
    row = ((fy_ - LA) / RES).astype(int); col = ((LO - fx_) / RES).astype(int); ti = (row // 1024) * 36 + (col // 1024)
    out = np.zeros(len(LO), np.uint8); key = fx_.astype(np.int64) * 10 ** 7 + fy_.astype(np.int64) * 10 ** 4 + ti
    o = np.argsort(key, kind="stable"); ks = key[o]; br = np.r_[0, np.where(np.diff(ks))[0] + 1, len(ks)]
    for a, b in zip(br[:-1], br[1:]):
        idx = o[a:b]; fkk = (int(fx_[idx[0]]), int(fy_[idx[0]]))
        if fkk in FILES: out[idx] = tile(fkk, int(ti[idx[0]]))[row[idx] % 1024, col[idx] % 1024]
    return out
WINS = [(1.0, 2, "1"), (5.0, 10, "5")]
OFF = {}
for rad, step, tag in WINS:
    rr = int(rad * 1000 / FG); g = np.arange(-rr, rr + 1); gx, gy = np.meshgrid(g, g); m = (gx ** 2 + gy ** 2) * FG * FG <= (rad * 1000) ** 2
    OFF[tag] = (gx[m], gy[m])
rows = []
order = np.lexsort((S.lon.values, np.floor(S.lat.values * 10)))
for n_, i in enumerate(order):
    la, lo = S.lat.values[i], S.lon.values[i]; r = {"loc": S["loc"].values[i]}
    cx, cy = to_tm(la, lo, 5179)
    for rad, step, tag in WINS:
        dla = rad / 110.57; dlo = rad / (math.cos(math.radians(la)) * 111.32)
        lats = np.arange(la - dla, la + dla, RES * step); lons = np.arange(lo - dlo, lo + dlo, RES * step)
        LO, LA = np.meshgrid(lons, lats); LO = LO.ravel(); LA = LA.ravel()
        inside = ((LA - la) * 110.57) ** 2 + ((LO - lo) * math.cos(math.radians(la)) * 111.32) ** 2 <= rad * rad
        LA, LO = LA[inside], LO[inside]; c = wc_sample(LA, LO); ok = c > 0; nn = ok.sum()
        sr = ((LAT_N - LA) * G).astype(int); sc = ((LO - LON_W) * G).astype(int)
        isea = SEAM[np.clip(sr, 0, NR - 1), np.clip(sc, 0, NC - 1)] & (c == 80)
        wx, wy = to_tm(LA, LO, 5186); wk = np.floor(wx / WG).astype(np.int64) * 100000 + np.floor(wy / WG).astype(np.int64)
        pos = np.clip(np.searchsorted(WET, wk), 0, len(WET) - 1); inwet = WET[pos] == wk
        for code, nm in [(10, "wc_forest"), (20, "wc_shrub"), (30, "wc_grass"), (40, "wc_crop"), (50, "wc_built"), (60, "wc_bare"), (90, "wc_wet")]:
            r[f"{nm}_{tag}"] = (c == code).sum() / nn if nn else np.nan
        r[f"wc_water_{tag}"] = ((c == 80) & ~isea).sum() / nn if nn else np.nan
        r[f"wc_sea_{tag}"] = isea.sum() / nn if nn else np.nan
        r[f"inv_wet_{tag}"] = (inwet & np.isin(c, [20, 30, 60])).sum() / nn if nn else np.nan   # 습지 지도 안의 풀, 관목, 맨땅 (WorldCover 습지와 겹치지 않게)
        r[f"inv_any_{tag}"] = inwet[ok].mean() if nn else np.nan
        gx0 = int(np.floor(cx / FG)) - FX0; gy0 = int(np.floor(cy / FG)) - FY0; ox, oy = OFF[tag]
        X_, Y_ = gx0 + ox, gy0 + oy; okf = (X_ >= 0) & (X_ < FNX) & (Y_ >= 0) & (Y_ < FNY); da = math.pi * (rad * 1000) ** 2
        for k, nm in enumerate(["farm_paddy", "farm_dry", "farm_gh"]): r[f"{nm}_{tag}"] = float(FARM[k][X_[okf], Y_[okf]].sum() / da)
        r[f"valid_{tag}"] = nn / max(1, len(c))
    rows.append(r)
    if n_ % 500 == 0: log("장소", n_, "/", len(S))
F = pd.DataFrame(rows); S = S.merge(F, on="loc"); S.to_parquet(C / "sites.parquet", index=False)
log("끝", len(S)); print(S.describe().T.round(3).to_string())
