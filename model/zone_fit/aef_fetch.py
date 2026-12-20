"""GD-57 위성 임베딩(AlphaEarth Foundations) 읽기. 아직 돌리지 않음 (2026-12-20, `reports/남은 두 안 해 보기 (계획).md`)

바깥으로 나가는 요청을 함. 내려받기 허락을 받은 뒤에만 돌림.
자료: Source Cooperative tge-labs/aef, CC-BY 4.0
  "The AlphaEarth Foundations Satellite Embedding dataset is produced by Google and Google DeepMind."
  https://source.coop/tge-labs/aef/v1/annual/<해>/<UTM 구역>/<이름>.tiff  (계정 없음)

하는 일
1. 색인(aef_index_stac_geoparquet.parquet, 미리 받아 둔 로컬 파일)에서 그 해의 조각 가운데 점들을 덮는 것을 고름
2. --dry-run: 받을 조각 수와 짐작 양(줄인 층 한 장 = 칸 수 x 64바이트)을 적고 멈춤
3. 조각마다 HTTP 범위 읽기로 머리(IFD)와 가장 가까운 줄인 층만 읽음. 받은 바이트를 세어 --limit-mb 를 넘으면 그 자리에서 멈춤
4. 점마다 줄인 층의 칸 값을 붙임. 8비트 값 v 를 ((v/127.5)**2)*sign(v) 로 되돌림, -128 은 빈 칸(NaN)
   조각은 아래에서 위로 놓여 있다는 README 의 경고가 있어, 딸린 .vrt 의 GeoTransform 을 먼저 읽고, 없으면 GeoTIFF 꼬리표로 셈(둘 다 줄 방향의 부호를 그대로 따름)

쓰는 법
  점 모음 만들기(받기 없음): python aef_fetch.py points coast <깃들 폴더> <바닷가 흐름 폴더> <나올 csv>
  양 세기(색인만 읽음, 받기 없음): python aef_fetch.py fetch --index <색인> --points <csv> --year 2021 --dry-run
  받기: python aef_fetch.py fetch --index <색인> --points <csv> --year 2021 --level 128 --limit-mb <총괄이 알린 값> --out <npz>

필요한 것: tifffile, requests, pandas, pyarrow (모두 시스템 파이썬에 있음). 줄인 층이 zlib 로 안 풀리는 눌림(ZSTD 등)이면
tifffile 이 imagecodecs 를 찾으며 멈춤. 그때는 따로 둔 환경에 imagecodecs 를 깔고 그 환경으로 돌림(시스템 파이썬에 깔지 않음).
"""
import argparse, io, json, math, re, struct, sys, time
from pathlib import Path
import numpy as np, pandas as pd

BASE = "https://data.source.coop/tge-labs/aef/v1/annual"   # 색인의 href 가 있으면 그것을 씀


# ------------------------------------------------------------------ 점 모음 (받기 없음)
def points_coast(gd, exp, out):
    exp = Path(exp); P = []
    ev = pd.read_parquet(exp / "out/birds_events.parquet") if (exp / "out/birds_events.parquet").exists() else pd.read_parquet(exp / "out/autumn_events.parquet")
    loc = ev.groupby("loc").agg(lat=("lat", "mean"), lon=("lon", "mean")).reset_index(); P.append(pd.DataFrame({"key": "E|" + loc["loc"].astype(str), "lat": loc.lat, "lon": loc.lon}))
    u = pd.read_parquet(exp / "out/flat.parquet"); st = u.groupby(["line", "lv"]).agg(lat=("lat", "mean"), lon=("lon", "mean")).reset_index()
    P.append(pd.DataFrame({"key": "F|" + st.line.astype(str) + "|" + st.lv.astype(str), "lat": st.lat, "lon": st.lon}))
    hu = exp / "out/halophyte_units.parquet"
    if hu.exists():
        h = pd.read_parquet(hu); P.append(pd.DataFrame({"key": "H|" + h.uid.astype(str), "lat": h.lat, "lon": h.lon}))
    D = pd.concat(P, ignore_index=True).dropna(); D.to_csv(out, index=False); print("점", len(D), D.key.str[0].value_counts().to_dict(), "->", out)


# ------------------------------------------------------------------ 좌표: 위경도 -> UTM (model/scripts/geo.py 의 횡메르카토르 식)
def utm_xy(lat, lon, zone, gd):
    sys.path.insert(0, str(Path(gd) / "model/scripts")); import geo
    epsg = 32600 + zone
    if epsg not in geo.TM: geo.TM[epsg] = dict(lat0=0.0, lon0=zone * 6 - 183.0, k0=0.9996, fe=500_000.0, fn=0.0)
    return geo.to_tm(lat, lon, epsg)


# ------------------------------------------------------------------ 범위 읽기 파일
class RangeFile(io.RawIOBase):
    """requests 로 Range 요청을 보내는 읽기 전용 파일. 64KB 묶음으로 붙잡아 둠. 받은 바이트를 셈"""
    BLK = 1 << 16
    def __init__(self, url, sess, budget):
        self.url, self.s, self.pos, self.cache, self.budget = url, sess, 0, {}, budget
        r = self.s.head(url, allow_redirects=True, timeout=60); r.raise_for_status(); self.size = int(r.headers["Content-Length"])
    def readable(self): return True
    def seekable(self): return True
    def tell(self): return self.pos
    def seek(self, off, whence=0):
        self.pos = off if whence == 0 else self.pos + off if whence == 1 else self.size + off; return self.pos
    def _blk(self, i):
        if i not in self.cache:
            a = i * self.BLK; b = min(self.size, a + self.BLK) - 1
            if self.budget["used"] + (b - a + 1) > self.budget["limit"]: raise RuntimeError(f"받는 양 한도에 닿음: {self.budget['used'] / 1e6:.1f} MB")
            r = self.s.get(self.url, headers={"Range": f"bytes={a}-{b}"}, timeout=120); r.raise_for_status()
            self.cache[i] = r.content; self.budget["used"] += len(r.content)
        return self.cache[i]
    def read(self, n=-1):
        if n is None or n < 0: n = self.size - self.pos
        out = bytearray(); end = min(self.size, self.pos + n)
        while self.pos < end:
            i = self.pos // self.BLK; o = self.pos - i * self.BLK; c = self._blk(i)[o: o + (end - self.pos)]; out += c; self.pos += len(c)
        return bytes(out)
    def readinto(self, b):
        d = self.read(len(b)); b[: len(d)] = d; return len(d)


# ------------------------------------------------------------------ 색인
def load_index(path, year):
    ix = pd.read_parquet(path); cols = list(ix.columns); print("색인 열", cols[:30], "줄", len(ix))
    yc = next((c for c in cols if c.lower() in ("year", "datetime", "start_datetime")), None)
    if yc is None: sys.exit("색인에 해 열이 없음. 열 이름을 보고 고칠 것")
    yv = pd.to_datetime(ix[yc]).dt.year if "date" in yc else ix[yc]
    ix = ix[yv.astype(int) == int(year)].reset_index(drop=True)
    # 경계: STAC geoparquet 의 bbox 묶음 열, 또는 따로 놓인 네 열
    if "bbox" in cols and isinstance(ix.bbox.iloc[0], dict):
        bb = pd.DataFrame(list(ix.bbox)); ix["W"], ix["S"], ix["E"], ix["N"] = bb.xmin, bb.ymin, bb.xmax, bb.ymax
    else:
        m = {k: next((c for c in cols if c.lower() in v), None) for k, v in {"W": ("xmin", "minx", "west"), "S": ("ymin", "miny", "south"), "E": ("xmax", "maxx", "east"), "N": ("ymax", "maxy", "north")}.items()}
        if None in m.values(): sys.exit(f"색인에서 경계 열을 못 찾음: {cols}")
        for k, c in m.items(): ix[k] = ix[c]
    hc = next((c for c in cols if c.lower() in ("href", "path", "url", "location")), None)
    if hc is None and "assets" in cols:
        ix["href"] = [next((v.get("href") for v in (a or {}).values() if isinstance(v, dict) and str(v.get("href", "")).endswith(".tiff")), None) for a in ix.assets]; hc = "href"
    if hc is None: sys.exit(f"색인에서 파일 자리 열을 못 찾음: {cols}")
    ix["href"] = ix[hc]
    return ix


def zone_of(href):
    m = re.search(r"/(\d{2})([NS])/", str(href)); return (int(m.group(1)), m.group(2)) if m else None


def geotransform(href, sess, budget, tif):
    """딸린 .vrt 의 GeoTransform 이 먼저. 없으면 GeoTIFF 꼬리표(ModelPixelScale, ModelTiepoint)"""
    vrt = re.sub(r"\.tiff?$", ".vrt", href)
    try:
        r = sess.get(vrt, timeout=60)
        if r.ok:
            budget["used"] += len(r.content); g = re.search(r"<GeoTransform>([^<]+)</GeoTransform>", r.text)
            if g: return [float(v) for v in g.group(1).split(",")], "vrt"
    except Exception as e: print("vrt 못 읽음", e)
    p = tif.pages[0]; tg = {t.name: t.value for t in p.tags.values()}
    sc, tp = tg["ModelPixelScaleTag"], tg["ModelTiepointTag"]
    return [tp[3] - tp[0] * sc[0], sc[0], 0.0, tp[4] + tp[1] * sc[1], 0.0, -sc[1]], "tags"


def fetch(a):
    import requests, tifffile
    P = pd.read_csv(a.points); ix = load_index(a.index, a.year)
    hit = []
    for i, r in ix.iterrows():
        inside = (P.lon >= r.W) & (P.lon <= r.E) & (P.lat >= r.S) & (P.lat <= r.N)
        if inside.any(): hit.append((i, np.where(inside)[0]))
    est = len(hit) * a.level * a.level * 64
    print(f"해 {a.year}, 점 {len(P)}, 덮는 조각 {len(hit)}, 줄인 층 {a.level}x{a.level} 날것 짐작 {est / 1e6:.1f} MB(머리와 .vrt 는 따로)")
    if a.dry_run: return
    if est > a.limit_mb * 1e6: sys.exit(f"짐작이 한도 {a.limit_mb} MB 를 넘음. 멈춤")
    sess = requests.Session(); budget = {"used": 0, "limit": a.limit_mb * 1e6}
    emb = np.full((len(P), 64), np.nan, np.float32); src = np.full(len(P), -1); t0 = time.time()
    for k, (i, idx) in enumerate(hit):
        href = ix.href[i]; href = href if str(href).startswith("http") else f"{BASE}/{href.lstrip('/')}"
        z = zone_of(href)
        if z is None or z[1] != "N": print("구역을 못 읽음, 건너뜀", href); continue
        try:
            f = RangeFile(href, sess, budget); tif = tifffile.TiffFile(f)
            gt, how = geotransform(href, sess, budget, tif)
            ser = tif.series[0]; lv = min(ser.levels, key=lambda s_: abs(s_.shape[-2] - a.level) if len(s_.shape) == 3 and s_.shape[0] == 64 else abs(s_.shape[0] - a.level))
            arr = lv.asarray()
            if arr.shape[0] != 64: arr = np.moveaxis(arr, -1, 0)   # (높이, 너비, 띠) 꼴이면 띠를 앞으로
            full = ser.shape; H0 = full[-2] if full[0] == 64 else full[0]; W0 = full[-1] if full[0] == 64 else full[1]
            fy, fx = H0 / arr.shape[1], W0 / arr.shape[2]
            x, y = utm_xy(P.lat.values[idx], P.lon.values[idx], z[0], a.gd)
            col = np.floor((x - gt[0]) / gt[1] / fx).astype(int); row = np.floor((y - gt[3]) / gt[5] / fy).astype(int)
            ok = (row >= 0) & (row < arr.shape[1]) & (col >= 0) & (col < arr.shape[2])
            v = arr[:, row[ok], col[ok]].T.astype(np.float32)
            e = np.where(v == -128, np.nan, np.sign(v) * (v / 127.5) ** 2)
            put = idx[ok]; new = np.isnan(emb[put, 0]); emb[put[new]] = e[new]; src[put[new]] = i
            print(f"조각 {k + 1}/{len(hit)} {how} 층 {arr.shape} 점 {ok.sum()} 받은 것 {budget['used'] / 1e6:.1f} MB {time.time() - t0:.0f}s", flush=True)
        except RuntimeError as e:
            print(e); break
    np.savez_compressed(a.out, key=P.key.values, emb=emb, tile=src, year=a.year, level=a.level)
    json.dump({"tiles": len(hit), "mb": round(budget["used"] / 1e6, 2), "filled": int((~np.isnan(emb[:, 0])).sum()), "points": len(P)}, open(str(a.out) + ".json", "w"))
    print("끝", a.out, f"{budget['used'] / 1e6:.1f} MB", "채운 점", int((~np.isnan(emb[:, 0])).sum()), "/", len(P))


if __name__ == "__main__":
    if len(sys.argv) > 1 and sys.argv[1] == "points":
        points_coast(sys.argv[3], sys.argv[4], sys.argv[5]); sys.exit()
    ap = argparse.ArgumentParser(); ap.add_argument("cmd"); ap.add_argument("--index", required=True); ap.add_argument("--points", required=True)
    ap.add_argument("--year", type=int, default=2021); ap.add_argument("--level", type=int, default=128); ap.add_argument("--limit-mb", type=float, default=0)
    ap.add_argument("--out", default="aef_points.npz"); ap.add_argument("--gd", default=str(Path.home() / "Desktop/dev/깃들")); ap.add_argument("--dry-run", action="store_true")
    fetch(ap.parse_args())
