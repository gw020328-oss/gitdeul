"""손으로 쓴 좌표 변환(scripts/geo.py)을 검증한다.
1) 되돌리기: 위경도 -> TM -> 위경도 가 제자리로 오는가 (식이 스스로 맞는지만 봄)
2) 내륙습지(EPSG:5186): 경계를 직접 읽어 구한 넓이 중심과, 표의 LONGITUDE/LATITUDE 를 5186 으로 바꾼 점의 차이(m).
   표의 점은 넓이 중심이 아닐 수 있어서 하나하나는 흩어진다. 변환이 틀리면 모든 습지가 한쪽으로 밀리므로, 차이의 가운데 값(동서, 남북)을 본다.
   볼록한 작은 습지(넓이 중심이 습지 안에 있는 것)만 따로도 본다.
3) 팜맵(EPSG:5179): 논 필지 중심을 위경도로 되돌려 WorldCover(10m)에서 농경지(40)인지 본다.
   필지 중심을 동서남북으로 -50~+50m 밀어 가며 같은 비율을 세고, 비율이 가장 높은 자리가 (0, 0)인지 본다.
   변환이 틀려 밀려 있으면 가장 높은 자리가 0에서 벗어난다.
나오는 것: results/proj_check.json"""
import glob, json, math, zipfile, zlib, numpy as np, pandas as pd, tifffile
from pathlib import Path
from matplotlib.path import Path as MPath
from geo import to_tm, TM, A, E2, _merid, read_dbf, iter_polygons, poly_area_centroid
ROOT = Path(__file__).resolve().parents[2]; C = ROOT / "model/cache"; res = {}

def from_tm(x, y, epsg):
    """TM -> 위경도 (Snyder 1987 의 역식)"""
    p = TM[epsg]; x = (np.asarray(x, float) - p["fe"]) / p["k0"]; M = _merid(math.radians(p["lat0"])) + (np.asarray(y, float) - p["fn"]) / p["k0"]
    e1 = (1 - math.sqrt(1 - E2)) / (1 + math.sqrt(1 - E2)); mu = M / (A * (1 - E2 / 4 - 3 * E2 ** 2 / 64 - 5 * E2 ** 3 / 256))
    p1 = mu + (3 * e1 / 2 - 27 * e1 ** 3 / 32) * np.sin(2 * mu) + (21 * e1 ** 2 / 16 - 55 * e1 ** 4 / 32) * np.sin(4 * mu) + (151 * e1 ** 3 / 96) * np.sin(6 * mu) + (1097 * e1 ** 4 / 512) * np.sin(8 * mu)
    ep2 = E2 / (1 - E2); C1 = ep2 * np.cos(p1) ** 2; T1 = np.tan(p1) ** 2; N1 = A / np.sqrt(1 - E2 * np.sin(p1) ** 2); R1 = A * (1 - E2) / (1 - E2 * np.sin(p1) ** 2) ** 1.5; D = x / N1
    lat = p1 - N1 * np.tan(p1) / R1 * (D ** 2 / 2 - (5 + 3 * T1 + 10 * C1 - 4 * C1 ** 2 - 9 * ep2) * D ** 4 / 24 + (61 + 90 * T1 + 298 * C1 + 45 * T1 ** 2 - 252 * ep2 - 3 * C1 ** 2) * D ** 6 / 720)
    lon = math.radians(p["lon0"]) + (D - (1 + 2 * T1 + C1) * D ** 3 / 6 + (5 - 2 * C1 + 28 * T1 - 3 * C1 ** 2 + 8 * ep2 + 24 * T1 ** 2) * D ** 5 / 120) / np.cos(p1)
    return np.degrees(lat), np.degrees(lon)

# ---------- 1) 되돌리기 ----------
rng = np.random.default_rng(0); la = rng.uniform(33, 38.7, 5000); lo = rng.uniform(124.5, 131, 5000); res["round_trip_m"] = {}
for e in (5179, 5186):
    x, y = to_tm(la, lo, e); la2, lo2 = from_tm(x, y, e)
    d = np.hypot((la2 - la) * 110570, (lo2 - lo) * 111320 * np.cos(np.radians(la))); res["round_trip_m"][str(e)] = float(d.max())
print("되돌리기 가장 큰 차이(m)", res["round_trip_m"])

# ---------- 2) 내륙습지 ----------
z = zipfile.ZipFile(ROOT / "data_raw/wetland_inland/inland_wetlands_20220720.zip")
shp = z.read([n for n in z.namelist() if n.endswith(".shp")][0]); D_, _ = read_dbf(z.read([n for n in z.namelist() if n.endswith(".dbf")][0]), encoding="utf-8")
rows = []
for i, rings in iter_polygons(shp):
    if not rings: continue
    a, cx, cy = poly_area_centroid(rings); inside = False
    for r in rings: inside ^= MPath(r).contains_point((cx, cy))
    rows.append((i, a, cx, cy, inside))
W = pd.DataFrame(rows, columns=["i", "area", "cx", "cy", "inside"])
W["px"], W["py"] = to_tm(D_["LATITUDE"][W.i.values], D_["LONGITUDE"][W.i.values], 5186)
W["dx"], W["dy"] = W.cx - W.px, W.cy - W.py; W["d"] = np.hypot(W.dx, W.dy)
def summ(t): return {"습지": int(len(t)), "차이_가운데_m": round(float(t.d.median()), 1), "차이_90%_m": round(float(t.d.quantile(.9)), 1),
                     "동서_치우침_가운데_m": round(float(t.dx.median()), 2), "남북_치우침_가운데_m": round(float(t.dy.median()), 2), "10m_안_비율": round(float((t.d <= 10).mean()), 3)}
small = W[W.inside & (W.area < 2e5)]
res["wetland_5186"] = {"전체": summ(W), "넓이 중심이 습지 안이고 20ha 아래": summ(small)}
print("습지", json.dumps(res["wetland_5186"], ensure_ascii=False))

# ---------- 3) 팜맵 논 대 WorldCover ----------
FILES = {}
for f in glob.glob(str(ROOT / "data_raw/worldcover/*_Map.tif")):
    tf = tifffile.TiffFile(f); p = tf.pages[0]; tags = {t.name: t.value for t in p.tags.values()}
    FILES[(round(tags["ModelTiepointTag"][3]), round(tags["ModelTiepointTag"][4]))] = (tf, p)
RES = 1 / 12000; cache = {}
def wc(LA, LO):
    fx = (3 * np.floor(LO / 3)).astype(int); fy = (3 * np.floor(LA / 3) + 3).astype(int)
    row = ((fy - LA) / RES).astype(int); col = ((LO - fx) / RES).astype(int); ti = (row // 1024) * 36 + col // 1024; out = np.zeros(len(LA), np.uint8)
    key = fx.astype(np.int64) * 10 ** 7 + fy * 10 ** 4 + ti
    for k in np.unique(key):
        s = key == k; fk = (int(fx[s][0]), int(fy[s][0])); t = int(ti[s][0])
        if fk not in FILES: continue
        if (fk, t) not in cache:
            tf, p = FILES[fk]; fh = tf.filehandle; fh.seek(p.dataoffsets[t]); cache[(fk, t)] = np.frombuffer(zlib.decompress(fh.read(p.databytecounts[t])), np.uint8).reshape(1024, 1024)
        out[s] = cache[(fk, t)][row[s] % 1024, col[s] % 1024]
    return out
fp = pd.read_parquet(C / "farm_parcels.parquet"); fp = fp[(fp.cls.astype(str) == "논") & (fp.area > 5000)]
pick = fp.sample(30000, random_state=1)
# 몇 곳: 평야 다섯 곳 둘레 20km 안의 필지 (철원, 김포, 김제·만경, 나주, 서산)
PLACES = {"철원": (38.24, 127.25), "김포": (37.66, 126.62), "김제": (35.80, 126.88), "나주": (35.00, 126.70), "서산": (36.70, 126.45)}
SH = np.arange(-50, 51, 10); res["farm_5179"] = {}
def shift_table(px, py):
    T = np.zeros((len(SH), len(SH)))
    for a, ddx in enumerate(SH):
        for b, ddy in enumerate(SH):
            la_, lo_ = from_tm(px + ddx, py + ddy, 5179); T[b, a] = (wc(la_, lo_) == 40).mean()
    return T
def report(nm, px, py):
    T = shift_table(px, py); bi = np.unravel_index(T.argmax(), T.shape)
    r = {"필지": int(len(px)), "제자리_농경지_비율": round(float(T[len(SH) // 2, len(SH) // 2]), 3), "가장_높은_자리_동서_m": int(SH[bi[1]]), "가장_높은_자리_남북_m": int(SH[bi[0]]),
         "가장_높은_비율": round(float(T.max()), 3), "50m_밀었을_때_평균": round(float(np.mean([T[0, :].mean(), T[-1, :].mean(), T[:, 0].mean(), T[:, -1].mean()])), 3)}
    res["farm_5179"][nm] = r; print("팜맵", nm, r, flush=True); return T
T_all = report("전국 표본 3만", pick.x.values, pick.y.values)
res["farm_5179_table_전국"] = {"밀기_m": SH.tolist(), "비율_행남북_열동서": np.round(T_all, 3).tolist()}
for nm, (la0, lo0) in PLACES.items():
    x0, y0 = to_tm(la0, lo0, 5179); s = fp[np.hypot(fp.x - x0, fp.y - y0) < 20000]
    if len(s) > 4000: s = s.sample(4000, random_state=2)
    report(nm, s.x.values, s.y.values)
json.dump(res, open(ROOT / "model/results/proj_check.json", "w"), ensure_ascii=False, indent=1)
