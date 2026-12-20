"""GD-57 AEF 조각의 줄인 층(128x128, 약 640m)만 읽어 점에 붙임. 따로 둔 환경(~/.cache/gitdeul_aef_venv, rasterio)으로 돌림 (2026-12-20)
.vrt 는 쓰지 않음. GDAL 이 GeoTIFF 의 ModelTransformationTag(y 눈금 +10, 아래에서 위로)를 그대로 읽어 자리를 셈.
쓰는 법: python aef_read.py <점 csv> <조각 json> <나올 npz> <한도 MB>
한도: 조각마다 받는 양을 어림(줄인 층 1 MB + 머리 0.5 MB로 넉넉히)해 넘기 전에 멈춤"""
import sys, csv, json, math, time
import numpy as np, rasterio
from rasterio.enums import Resampling

pts_f, tiles_f, out_f, lim = sys.argv[1], sys.argv[2], sys.argv[3], float(sys.argv[4]); STEP = float(sys.argv[5]) if len(sys.argv) > 5 else 1.5   # 조각마다 어림 MB
keys, lat, lon = [], [], []
with open(pts_f) as f:
    for r in csv.DictReader(f): keys.append(r["key"]); lat.append(float(r["lat"])); lon.append(float(r["lon"]))
lat, lon = np.array(lat), np.array(lon); T = json.load(open(tiles_f))

# 위경도 -> UTM (model/scripts/geo.py 와 같은 Snyder 식, GRS80)
A = 6378137.0; F = 1 / 298.257222101; E2 = F * (2 - F); EP2 = E2 / (1 - E2)
def merid(phi):
    e2, e4, e6 = E2, E2 ** 2, E2 ** 3
    return A * ((1 - e2 / 4 - 3 * e4 / 64 - 5 * e6 / 256) * phi - (3 * e2 / 8 + 3 * e4 / 32 + 45 * e6 / 1024) * np.sin(2 * phi) + (15 * e4 / 256 + 45 * e6 / 1024) * np.sin(4 * phi) - (35 * e6 / 3072) * np.sin(6 * phi))
def utm(la, lo, zone):
    phi = np.radians(la); lam = np.radians(lo); lam0 = math.radians(zone * 6 - 183.0); k0 = 0.9996
    N = A / np.sqrt(1 - E2 * np.sin(phi) ** 2); Tt = np.tan(phi) ** 2; C = EP2 * np.cos(phi) ** 2; Aa = (lam - lam0) * np.cos(phi)
    x = k0 * N * (Aa + (1 - Tt + C) * Aa ** 3 / 6 + (5 - 18 * Tt + Tt ** 2 + 72 * C - 58 * EP2) * Aa ** 5 / 120) + 500000.0
    y = k0 * (merid(phi) + N * np.tan(phi) * (Aa ** 2 / 2 + (5 - Tt + 9 * C + 4 * C ** 2) * Aa ** 4 / 24 + (61 - 58 * Tt + Tt ** 2 + 600 * C - 330 * EP2) * Aa ** 6 / 720))
    return x, y

emb = np.full((len(keys), 64), np.nan, np.float32); tile = np.full(len(keys), -1); used = 0.0; t0 = time.time(); paths = list(T)
ENV = dict(GDAL_DISABLE_READDIR_ON_OPEN="EMPTY_DIR", CPL_VSIL_CURL_ALLOWED_EXTENSIONS=".tiff", GDAL_HTTP_USERAGENT="Mozilla/5.0", GDAL_HTTP_MAX_RETRY="3", GDAL_HTTP_RETRY_DELAY="2", VSI_CACHE="TRUE")
with rasterio.Env(**ENV):
    for k, p in enumerate(paths):
        if used + STEP > lim: print(f"한도 {lim} MB 에 닿을 것 같아 멈춤(어림 {used:.0f} MB)"); break
        v = T[p]; w, s, e, n = v["bbox"]; m = (lon >= w) & (lon <= e) & (lat >= s) & (lat <= n) & np.isnan(emb[:, 0])
        if not m.any(): continue
        url = p.replace("s3://us-west-2.opendata.source.coop/", "https://data.source.coop/")
        assert url.startswith("https://data.source.coop/tge-labs/aef/v1/annual/2023/"), url
        zone = int(v["zone"][:-1])
        try:
            with rasterio.open(url, overview_level=5) as src:   # 0=4096, 1=2048, ... 5=128
                assert src.width == 128 and src.height == 128 and src.count == 64, (src.width, src.height, src.count)
                a = src.read(); tr = src.transform
        except Exception as ex:
            print("못 읽음", url, ex); used += 0.2; continue
        used += STEP
        idx = np.where(m)[0]; x, y = utm(lat[idx], lon[idx], zone)
        col = np.floor((x - tr.c) / tr.a).astype(int); row = np.floor((y - tr.f) / tr.e).astype(int)
        ok = (row >= 0) & (row < 128) & (col >= 0) & (col < 128); idx, row, col = idx[ok], row[ok], col[ok]
        val = a[:, row, col].T.astype(np.float32); val = np.where(val == -128, np.nan, np.sign(val) * (val / 127.5) ** 2)
        good = ~np.isnan(val).any(1); emb[idx[good]] = val[good]; tile[idx[good]] = k
        if k == 0: print("변환", tr, flush=True)
        print(f"조각 {k + 1}/{len(paths)} {v['zone']} 점 {good.sum()}/{m.sum()} 어림 {used:.0f} MB {time.time() - t0:.0f}s", flush=True)
np.savez_compressed(out_f, key=np.array(keys), emb=emb, tile=tile, paths=np.array(paths))
print("끝 채운 점", int((~np.isnan(emb[:, 0])).sum()), "/", len(keys), "어림", round(used), "MB")
