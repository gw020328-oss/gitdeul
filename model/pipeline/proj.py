"""직접 쓴 좌표 변환(scripts/geo.py 의 to_tm)을 pyproj 와 견줌.

geo.to_tm 은 위경도를 EPSG:5179(UTM-K, 팜맵)와 EPSG:5186(중부원점, 내륙습지)로 바꾸는 Snyder(1987) 식임.
04 단계가 이 식으로 장소 중심을 팜맵 100m 격자에, 둘레 표본 점을 습지 50m 격자에 놓음.
pyproj(PROJ)를 바깥 기준으로 삼아 같은 점을 두 쪽으로 바꾸고, 어긋남을 m로 잼.

점 묶음
- 장소: 겨울 방문표의 장소 7,229곳 (모델이 실제로 쓰는 점)
- 고른 점: 모델 범위(위도 33.0~38.7, 경도 124.5~131.0)에 고르게 뿌린 5만 점 (바다 포함, 가장자리를 보려고)
- 필지: 팜맵 필지 중심 3만 개를 pyproj 로 위경도로 되돌린 점 (팜맵이 있는 곳)

덤: 내륙습지 SHP 를 geo.py 의 읽개와 pyogrio(GDAL)로 각각 읽어 도형 수, 넓이, 중심을 견줌.
고치지 않음. 어긋남이 크면 알리기만 함."""

import time

import numpy as np

from .common import CACHE, RAW, read_parquet


def _stats(d, lat, lon, lon0):
    i = int(np.argmax(d))
    band = {}
    off = np.abs(lon - lon0)
    for a in range(0, 6):
        s = (off >= a) & (off < a + 1)
        if s.any():
            band[f"{a}~{a + 1}도"] = float(d[s].max())
    return {"점": int(len(d)), "가운데_m": float(np.median(d)), "99%_m": float(np.quantile(d, 0.99)), "가장큰_m": float(d[i]),
            "가장큰_곳": {"위도": round(float(lat[i]), 4), "경도": round(float(lon[i]), 4), "중앙 경선에서 도": round(float(off[i]), 2)},
            "중앙경선에서_떨어진_만큼_가장큰_m": band}


def compare():
    import pyproj
    from pyproj import Transformer
    from geo import TM, to_tm

    t0 = time.time()
    rng = np.random.default_rng(0)
    sites = read_parquet(CACHE / "sites.parquet", ["lat", "lon"])
    fp = read_parquet(CACHE / "farm_parcels.parquet", ["x", "y"]).sample(30_000, random_state=1)
    back = Transformer.from_crs(5179, 4326, always_xy=True)
    flon, flat = back.transform(fp["x"].to_numpy(), fp["y"].to_numpy())
    sets = {
        "장소 7,229": (sites["lat"].to_numpy(), sites["lon"].to_numpy()),
        "고른 점 5만": (rng.uniform(33.0, 38.7, 50_000), rng.uniform(124.5, 131.0, 50_000)),
        "필지 중심 3만": (np.asarray(flat), np.asarray(flon)),
    }
    out = {"pyproj": pyproj.__version__, "PROJ": pyproj.proj_version_str, "좌표계": {}, "격자칸": {}}
    for epsg in (5179, 5186):
        tr = Transformer.from_crs(4326, epsg, always_xy=True)
        out["좌표계"][str(epsg)] = {"pyproj 가 고른 변환": tr.description, "묶음": {}}
        for nm, (lat, lon) in sets.items():
            gx, gy = to_tm(lat, lon, epsg)
            px, py = tr.transform(lon, lat)
            d = np.hypot(np.asarray(gx) - px, np.asarray(gy) - py)
            out["좌표계"][str(epsg)]["묶음"][nm] = _stats(d, lat, lon, TM[epsg]["lon0"])
    # 격자 칸이 바뀌는가: 04는 5179 로 장소 중심을 팜맵 100m 칸에, 5186 으로 둘레 점을 습지 50m 칸에 놓음
    for epsg, g, nm in ((5179, 100.0, "팜맵 100m 칸 (장소 중심)"), (5186, 50.0, "습지 50m 칸 (장소 중심)")):
        lat, lon = sets["장소 7,229"]
        gx, gy = to_tm(lat, lon, epsg)
        px, py = Transformer.from_crs(4326, epsg, always_xy=True).transform(lon, lat)
        moved = (np.floor(gx / g) != np.floor(px / g)) | (np.floor(gy / g) != np.floor(py / g))
        out["격자칸"][nm] = {"장소": int(len(lat)), "칸이 바뀐 장소": int(moved.sum())}
    out["초"] = round(time.time() - t0, 1)
    return out


def shp_reader():
    """덤: 내륙습지 SHP 를 geo.py 읽개와 pyogrio 로 견줌"""
    import zipfile
    import pyogrio
    import shapely
    from geo import iter_polygons, poly_area_centroid, read_dbf

    t0 = time.time()
    zp = RAW / "wetland_inland" / "inland_wetlands_20220720.zip"
    z = zipfile.ZipFile(zp)
    shp_name = [n for n in z.namelist() if n.endswith(".shp")][0]
    dbf_name = shp_name[:-4] + ".dbf"
    mine = {i: poly_area_centroid(r) for i, r in iter_polygons(z.read(shp_name)) if r}
    D, _ = read_dbf(z.read(dbf_name), fields=["LATITUDE", "LONGITUDE"], encoding="utf-8")
    gdf = pyogrio.read_dataframe(f"/vsizip/{zp}/{shp_name}")
    geoms = gdf.geometry.values
    ids = np.array(sorted(mine))
    a_mine = np.array([mine[i][0] for i in ids])
    c_mine = np.array([[mine[i][1], mine[i][2]] for i in ids])
    a_ref = shapely.area(geoms[ids])
    c = shapely.centroid(geoms[ids])
    c_ref = np.c_[shapely.get_x(c), shapely.get_y(c)]
    dc = np.hypot(*(c_mine - c_ref).T)
    rel = np.abs(a_mine - a_ref) / np.maximum(a_ref, 1e-9)
    lat_same = np.allclose(np.asarray(D["LATITUDE"], float), gdf["LATITUDE"].astype(float).to_numpy(), equal_nan=True) if "LATITUDE" in gdf else None
    return {"도형_geo": len(mine), "행_pyogrio": int(len(gdf)), "좌표계_pyogrio": str(gdf.crs.to_epsg() if gdf.crs else None),
            "넓이합_km2_geo": round(float(a_mine.sum() / 1e6), 4), "넓이합_km2_pyogrio": round(float(a_ref.sum() / 1e6), 4),
            "넓이_상대차_가장큰": float(rel.max()), "중심_차_가운데_m": float(np.median(dc)), "중심_차_가장큰_m": float(dc.max()),
            "DBF 위도 열이 같음": lat_same, "초": round(time.time() - t0, 1)}


def main():
    res = {"변환": compare()}
    try:
        res["습지 읽개"] = shp_reader()
    except Exception as e:  # 덤이라 실패해도 흐름은 이어 감. 실패를 그대로 적음
        res["습지 읽개"] = {"오류": f"{type(e).__name__}: {e}"}
    return res
