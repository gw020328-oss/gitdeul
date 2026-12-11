"""칸마다 둘레의 땅과 높이를 센다. 반지름 1km(판)와 5km(둘레). 들녘의 04_land.py와 같은 방법에 높이를 더함.
- WorldCover 2021 (10m): 숲 10, 관목 20, 풀밭 30, 농경지 40, 건물 50, 맨땅 60, 물 80, 습지 90. 바다는 들녘이 만든 바다 격자(model/cache/seamask.npz, 읽기만)
- Copernicus DEM GLO-30: 3초(약 90m)로 줄인 모자이크에서 평균 높이, 평균 경사, 높이의 표준편차(기복). 판은 둘레보다 얼마나 낮은가(골짜기 정도)
- DEM 파일은 deflate와 실수 예측자로 눌려 있어 tifffile만으로는 안 풀림. 직접 푼다
나오는 것: cache/dem3.npz, cache/land.parquet"""
import glob, math, time, zlib, numpy as np, pandas as pd, tifffile
from pathlib import Path
from collections import OrderedDict
HERE = Path(__file__).resolve().parent; ROOT = HERE.parents[2]; C = HERE.parent / "cache"; t0 = time.time()
def log(*a): print(*a, round(time.time() - t0), "s", flush=True)

# ---------- DEM 모자이크 (3초) ----------
LAT_N, LON_W, NLAT, NLON, D = 39.0, 124.0, 6, 8, 1200      # 1도에 1,200칸
DEMF = C / "dem3.npz"
def read_dem(f):
    tf = tifffile.TiffFile(f); p = tf.pages[0]; fh = tf.filehandle; tw, tl = p.tilewidth, p.tilelength; nx = -(-p.shape[1] // tw)
    out = np.zeros(p.shape, np.float32)
    for i, (o, n) in enumerate(zip(p.dataoffsets, p.databytecounts)):
        fh.seek(o); b = np.frombuffer(zlib.decompress(fh.read(n)), np.uint8).reshape(tl, 4 * tw)
        b = np.cumsum(b, axis=1, dtype=np.uint8).reshape(tl, 4, tw).transpose(0, 2, 1).copy()   # 실수 예측자 되돌리기
        a = b.view(">f4").reshape(tl, tw); r, c = (i // nx) * tl, (i % nx) * tw; h, w = min(tl, p.shape[0] - r), min(tw, p.shape[1] - c); out[r:r + h, c:c + w] = a[:h, :w]
    tags = {t.name: t.value for t in p.tags.values()}; tp = tags["ModelTiepointTag"]; return out, round(tp[3]), round(tp[4])
if not DEMF.exists():
    E = np.zeros((NLAT * D, NLON * D), np.float32)
    for f in sorted(glob.glob(str(ROOT / "data_raw/dem/*.tif"))):
        a, lw, ln = read_dem(f); s = a.shape[0] // D
        a = a[:D * s, :D * s].reshape(D, s, D, s).mean((1, 3))
        r0 = int(round((LAT_N - ln) * D)); c0 = int(round((lw - LON_W) * D)); E[r0:r0 + D, c0:c0 + D] = a
    E = np.clip(E, 0, None)
    dy = 3 / 3600 * 110570.0; lat = LAT_N - (np.arange(E.shape[0]) + 0.5) / D; dx = (3 / 3600 * 111320.0 * np.cos(np.radians(lat)))[:, None]
    gy, gx = np.gradient(E); S = np.degrees(np.arctan(np.hypot(gx / dx, gy / dy)))
    np.savez_compressed(DEMF, elev=E.astype(np.int16), slope=np.clip(S, 0, 90).astype(np.uint8)); log("DEM 모자이크", E.shape)
DM = np.load(DEMF); ELEV = DM["elev"].astype(np.float32); SLOPE = DM["slope"].astype(np.float32)

# ---------- WorldCover (들녘 04_land.py와 같음) ----------
FILES = {}
for f in glob.glob(str(ROOT / "data_raw/worldcover/*_Map.tif")):
    tf = tifffile.TiffFile(f); p = tf.pages[0]; tags = {t.name: t.value for t in p.tags.values()}
    FILES[(round(tags["ModelTiepointTag"][3]), round(tags["ModelTiepointTag"][4]))] = (tf, p)
RES = 1 / 12000
cache = OrderedDict()
def tile(fk, ti):
    k = (fk, ti)
    if k in cache: cache.move_to_end(k); return cache[k]
    tf, p = FILES[fk]; fh = tf.filehandle; fh.seek(p.dataoffsets[ti])
    a = np.frombuffer(zlib.decompress(fh.read(p.databytecounts[ti])), dtype=np.uint8).reshape(1024, 1024); cache[k] = a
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
SEAM = np.load(ROOT / "model/cache/seamask.npz")["sea"]; G = 750; SLAT, SLON = 39.0, 123.0

# ---------- 칸 가운데 (EPSG:5179 1km 칸 -> 위경도) ----------
def tm_inv(x, y):
    """EPSG:5179 -> 위경도. 정방향 식을 뉴턴법으로 되돌림 (geo.to_tm 을 씀)"""
    import sys; sys.path.insert(0, str(ROOT / "model/scripts")); from geo import to_tm
    la = np.full(len(x), 37.0); lo = np.full(len(x), 127.5)
    for _ in range(8):
        X0, Y0 = to_tm(la, lo, 5179); X1, _ = to_tm(la, lo + 1e-4, 5179); _, Y1 = to_tm(la + 1e-4, lo, 5179)
        lo += (x - X0) / ((X1 - X0) / 1e-4); la += (y - Y0) / ((Y1 - Y0) / 1e-4)
    return la, lo
import sys
CIN, COUT = (sys.argv[1], sys.argv[2]) if len(sys.argv) > 2 else ("cells.parquet", "land.parquet")   # 다른 칸 모음(하늘다람쥐 점)에도 씀
cells = pd.read_parquet(C / CIN)
la_, lo_ = tm_inv((cells.cx.values + 0.5) * 1000, (cells.cy.values + 0.5) * 1000); cells["lat"] = la_; cells["lon"] = lo_
WC = {"숲": [10], "풀덤불": [20, 30], "농경지": [40], "건물": [50], "맨땅": [60], "습지": [90]}
rows = []
order = np.lexsort((cells.lon.values, np.floor(cells.lat.values * 10)))
for n_, i in enumerate(order):
    la, lo = cells.lat.values[i], cells.lon.values[i]; r = {"cx": cells.cx.values[i], "cy": cells.cy.values[i], "lat": la, "lon": lo}
    for rad, step, tag in [(1.0, 2, "1"), (5.0, 10, "5")]:
        dla = rad / 110.57; dlo = rad / (math.cos(math.radians(la)) * 111.32)
        lats = np.arange(la - dla, la + dla, RES * step); lons = np.arange(lo - dlo, lo + dlo, RES * step)
        LO, LA = np.meshgrid(lons, lats); LO = LO.ravel(); LA = LA.ravel()
        ins = ((LA - la) * 110.57) ** 2 + ((LO - lo) * math.cos(math.radians(la)) * 111.32) ** 2 <= rad * rad
        LA, LO = LA[ins], LO[ins]; c = wc_sample(LA, LO); ok = c > 0; nn = max(1, ok.sum())
        isea = SEAM[np.clip(((SLAT - LA) * G).astype(int), 0, SEAM.shape[0] - 1), np.clip(((LO - SLON) * G).astype(int), 0, SEAM.shape[1] - 1)] & (c == 80)
        for k, codes in WC.items(): r[f"{k}_{tag}"] = np.isin(c, codes).sum() / nn
        r[f"물_{tag}"] = ((c == 80) & ~isea).sum() / nn; r[f"바다_{tag}"] = isea.sum() / nn; r[f"valid_{tag}"] = ok.mean()
        # 높이 (3초 격자)
        rr = np.clip(((LAT_N - LA) * D).astype(int), 0, ELEV.shape[0] - 1); cc = np.clip(((LO - LON_W) * D).astype(int), 0, ELEV.shape[1] - 1)
        u = np.unique(rr * 100000 + cc); rr, cc = u // 100000, u % 100000; e = ELEV[rr, cc]; s = SLOPE[rr, cc]
        r[f"높이_{tag}"] = float(e.mean()); r[f"경사_{tag}"] = float(s.mean()); r[f"기복_{tag}"] = float(e.std())
    r["골짜기"] = r["높이_5"] - r["높이_1"]   # 판이 둘레보다 낮을수록 큼
    rows.append(r)
    if n_ % 2000 == 0: log("칸", n_, "/", len(cells))
F = pd.DataFrame(rows); F.to_parquet(C / COUT, index=False); log("끝", len(F)); print(F.describe().T.round(3).to_string())
