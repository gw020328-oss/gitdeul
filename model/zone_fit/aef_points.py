"""GD-57 위성 임베딩을 붙일 점과 덮는 조각을 셈(받기 없음). 2026-12-20
점: 바닷가 행의 자리(find_models.py --points), 해외 있음(비영리 조건 뺌, 불확실 2km 아래, 러시아는 동경 100도 동쪽), 해외 배경(있음 점마다 20km 안 무작위, 있음의 열 배, 많아야 5,000, 씨앗 0)
쓰는 법: python aef_points.py <바닷가 행 csv> <해외 기록 csv.gz> <색인> <해> <나올 점 csv> <나올 조각 json>"""
import sys, json, numpy as np, pandas as pd
rows, ovs, idx, year, out_pts, out_tiles = sys.argv[1:7]; year = int(year)
K = pd.read_csv(rows); P = [pd.DataFrame({"key": "K|" + K.src + "|" + K.row.astype(str), "lat": K.lat, "lon": K.lon, "kind": "kr"})]
O = pd.read_csv(ovs); n0 = len(O)
O = O[~O.license.astype(str).str.contains("by-nc") & ~(O.coordinateUncertaintyInMeters > 2000) & ~((O.countryCode == "RU") & (O.decimalLongitude < 100))].reset_index(drop=True)
print("해외", n0, "->", len(O), O.groupby(["ko", "countryCode"]).size().to_dict())
P.append(pd.DataFrame({"key": "O|" + O.ko + "|" + O.key.astype(str), "lat": O.decimalLatitude, "lon": O.decimalLongitude, "kind": "op"}))
rng = np.random.default_rng(0)
for ko, g in O.groupby("ko"):
    n = min(5000, 10 * len(g)); c = g.sample(n, replace=True, random_state=0)
    r = 20 * np.sqrt(rng.random(n)); a = 2 * np.pi * rng.random(n)
    la = c.decimalLatitude.values + r * np.sin(a) / 110.57; lo = c.decimalLongitude.values + r * np.cos(a) / (111.32 * np.cos(np.radians(c.decimalLatitude.values)))
    P.append(pd.DataFrame({"key": [f"B|{ko}|{i}" for i in range(n)], "lat": la, "lon": lo, "kind": "ob"}))
D = pd.concat(P, ignore_index=True); D.to_csv(out_pts, index=False)
ix = pd.read_parquet(idx, columns=["path", "year", "utm_zone", "wgs84_west", "wgs84_south", "wgs84_east", "wgs84_north"]); ix = ix[ix.year == year].reset_index(drop=True)
la, lo = D.lat.values, D.lon.values; use = {}
for i, r in ix.iterrows():
    m = (lo >= r.wgs84_west) & (lo <= r.wgs84_east) & (la >= r.wgs84_south) & (la <= r.wgs84_north)
    if m.any(): use[r.path] = {"zone": r.utm_zone, "n": int(m.sum()), "kinds": D.kind[m].value_counts().to_dict(), "bbox": [r.wgs84_west, r.wgs84_south, r.wgs84_east, r.wgs84_north]}
kr = sum(1 for v in use.values() if "kr" in v["kinds"]); ov = len(use) - kr
print("점", D.kind.value_counts().to_dict(), "조각", len(use), "(한국 점이 든 조각", kr, ")", "구역", pd.Series([v["zone"] for v in use.values()]).value_counts().to_dict())
json.dump(use, open(out_tiles, "w"), ensure_ascii=False, indent=0)
