"""팜맵 필지 1,118만 줄을 100m 격자에 넓이로 쌓기: 04 단계의 numpy 판과 DuckDB SQL 판.

04_land.py 는 필지 중심을 100m 칸에 넣고 넓이를 np.add.at 으로 float32 배열에 더함.
SQL 판은 같은 일을 GROUP BY 한 문장으로 함. 더하기를 double 로 한 뒤 float32 로 바꿈.
    python -m pipeline.farm_grid [farm_parcels.parquet 길] [sites.parquet 길]
두 격자와, 그 격자로 셈한 장소마다의 논, 밭과 과수, 시설 비율(반지름 1km, 5km)을 견줌."""
import json
import math
import sys
import time

import numpy as np

from .common import CACHE, OUT, read_parquet

FG = 100.0
FCLS = {"논": 0, "밭": 1, "과수": 1, "시설": 2}

SQL = """
WITH p AS (
  SELECT CASE cls WHEN '논' THEN 0 WHEN '시설' THEN 2 ELSE 1 END AS k,
         CAST(floor(x / 100.0) AS BIGINT) AS gx, CAST(floor(y / 100.0) AS BIGINT) AS gy, area
  FROM read_parquet($path)
  WHERE CAST(cls AS VARCHAR) IN ('논', '밭', '과수', '시설')
)
SELECT k, gx, gy, sum(area) AS area, min(gx) OVER () AS gx0, min(gy) OVER () AS gy0,
       max(gx) OVER () AS gx1, max(gy) OVER () AS gy1
FROM p GROUP BY k, gx, gy
"""


def grid_numpy(path):
    """04_land.py 의 팜맵 부분과 같은 코드"""
    fp = read_parquet(path)
    fp = fp[fp.cls.astype(str).isin(FCLS)]; fk = fp.cls.astype(str).map(FCLS).values
    fx = np.floor(fp.x.values / FG).astype(np.int64); fy = np.floor(fp.y.values / FG).astype(np.int64)
    FX0, FY0 = fx.min(), fy.min(); FNX, FNY = fx.max() - FX0 + 1, fy.max() - FY0 + 1
    FARM = np.zeros((3, FNX, FNY), np.float32)
    for k in range(3):
        s = fk == k; np.add.at(FARM[k], (fx[s] - FX0, fy[s] - FY0), fp.area.values[s].astype(np.float32))
    return FARM, int(FX0), int(FY0)


def grid_sql(path):
    import duckdb
    con = duckdb.connect()
    g = con.sql(SQL.replace("$path", "'" + str(path).replace("'", "''") + "'")).df()
    FX0, FY0 = int(g.gx0.iloc[0]), int(g.gy0.iloc[0]); FNX, FNY = int(g.gx1.iloc[0]) - FX0 + 1, int(g.gy1.iloc[0]) - FY0 + 1
    FARM = np.zeros((3, FNX, FNY), np.float32)
    FARM[g.k.values, g.gx.values - FX0, g.gy.values - FY0] = g.area.values.astype(np.float32)
    return FARM, FX0, FY0


def site_shares(FARM, FX0, FY0, sites):
    """04_land.py 와 같은 원 안 더하기 (반지름 1km, 5km)"""
    from geo import to_tm
    out = {}
    FNX, FNY = FARM.shape[1:]
    for rad, tag in ((1.0, "1"), (5.0, "5")):
        rr = int(rad * 1000 / FG); g = np.arange(-rr, rr + 1); gx, gy = np.meshgrid(g, g); m = (gx ** 2 + gy ** 2) * FG * FG <= (rad * 1000) ** 2
        ox, oy = gx[m], gy[m]; da = math.pi * (rad * 1000) ** 2
        vals = np.zeros((len(sites), 3))
        for i, (la, lo) in enumerate(zip(sites.lat.values, sites.lon.values)):
            cx, cy = to_tm(la, lo, 5179)
            X_, Y_ = int(np.floor(cx / FG)) - FX0 + ox, int(np.floor(cy / FG)) - FY0 + oy
            ok = (X_ >= 0) & (X_ < FNX) & (Y_ >= 0) & (Y_ < FNY)
            for k in range(3):
                vals[i, k] = float(FARM[k][X_[ok], Y_[ok]].sum() / da)
        for k, nm in enumerate(["farm_paddy", "farm_dry", "farm_gh"]):
            out[f"{nm}_{tag}"] = vals[:, k]
    return out


def compare(parcels=CACHE / "farm_parcels.parquet", sites_path=CACHE / "sites.parquet"):
    t = time.time(); A, ax0, ay0 = grid_numpy(parcels); t_np = time.time() - t
    t = time.time(); B, bx0, by0 = grid_sql(parcels); t_sql = time.time() - t
    res = {"초_numpy": round(t_np, 1), "초_sql": round(t_sql, 1), "격자_모양_같음": A.shape == B.shape and (ax0, ay0) == (bx0, by0)}
    if res["격자_모양_같음"]:
        nz = (A != 0) | (B != 0); d = np.abs(A - B); rel = d[nz] / np.maximum(np.abs(A[nz]), 1e-12)
        res.update({"넓이가_있는_칸": int(nz.sum()), "값이_똑같은_칸": int((A[nz] == B[nz]).sum()),
                    "칸_가장_큰_차_m2": float(d.max()), "칸_가장_큰_상대차": float(rel.max()),
                    "합_km2_numpy": [round(float(A[k].sum(dtype=np.float64)) / 1e6, 3) for k in range(3)],
                    "합_km2_sql": [round(float(B[k].sum(dtype=np.float64)) / 1e6, 3) for k in range(3)]})
        S = read_parquet(sites_path)
        sa, sb = site_shares(A, ax0, ay0, S), site_shares(B, bx0, by0, S)
        res["장소"] = {}
        for c in sa:
            ref = S[c].to_numpy()
            res["장소"][c] = {"numpy판_대_sites.parquet_가장큰차": float(np.abs(sa[c] - ref).max()),
                             "sql판_대_numpy판_가장큰차": float(np.abs(sb[c] - sa[c]).max()),
                             "sql판_대_numpy판_다른_장소": int((sb[c] != sa[c]).sum())}
    return res


if __name__ == "__main__":
    a = sys.argv[1:]
    r = compare(*a) if a else compare()
    OUT.mkdir(parents=True, exist_ok=True)
    (OUT / "필지격자_sql_비교.json").write_text(json.dumps(r, ensure_ascii=False, indent=1), encoding="utf-8")
    print(json.dumps(r, ensure_ascii=False, indent=1))
