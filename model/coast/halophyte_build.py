"""GD-57 가을 바닷가의 풀(해당화, 갈대, 칠면초)을 새와 같은 꼴의 입력으로 잇기 (2026-12-20)

자료(읽기만 함): data_raw/halophyte (국가해양생태계종합조사 갯벌 염생식물. 종 11,011줄, 정점 989줄)
단위: 정점-해. 그 해에 적힌 종이 있음, 같은 정점-해에 적히지 않은 종은 없음(조사표가 정점의 식물을 모두 적는다고 봄)
입력(새와 같음): 둘레 10km 갯벌 정점의 펄, 섞인 바닥, 모래 몫 x 둘레 1km 갯벌 몫, 1 - 둘레 1km 갯벌 몫
  둘레 1km 갯벌 몫은 WorldCover(물 + 바다)로, 바닷가 흐름의 02_land_points.py 를 그대로 불러 셈

쓰는 법: python halophyte_build.py <깃들 폴더> <바닷가 흐름 폴더(…/coast/exp)>
나오는 것: <바닷가 흐름>/out/halophyte_units.parquet, halophyte_Y.npz (새로 만드는 파일. 있던 파일은 건드리지 않음)
"""
import sys, math, subprocess
from pathlib import Path
import numpy as np, pandas as pd

GD, EXP = Path(sys.argv[1]), Path(sys.argv[2]); H = GD / "data_raw/halophyte"
sp = pd.read_csv(H / "halophyte_species.csv.gz"); stn = pd.read_csv(H / "halophyte_stations.csv.gz")
sp["korNm"] = sp.korNm.astype(str).str.strip()
# 좌표가 빈 줄은 정점 표(옛 번호, 새 번호)로 채움
cmap = {}
for _, r in stn.iterrows():
    for k in (r.ognSt, r.updtSt):
        if isinstance(k, str): cmap.setdefault(k.strip(), (r.latitude, r.longitude))
miss = sp.latitude.isna() | sp.longitude.isna()
sp.loc[miss, "latitude"] = sp.loc[miss, "stnCd"].map(lambda k: cmap.get(str(k).strip(), (np.nan, np.nan))[0])
sp.loc[miss, "longitude"] = sp.loc[miss, "stnCd"].map(lambda k: cmap.get(str(k).strip(), (np.nan, np.nan))[1])
sp = sp.dropna(subset=["latitude", "longitude"])
U = sp.groupby(["stnCd", "cllcYear"]).agg(lat=("latitude", "mean"), lon=("longitude", "mean"), month=("cllcMnth", "first"), nsp=("korNm", "nunique")).reset_index()
U["uid"] = np.arange(len(U)); p = sp.merge(U[["stnCd", "cllcYear", "uid"]], on=["stnCd", "cllcYear"]).drop_duplicates(["uid", "korNm"])
cnt = p.korNm.value_counts(); SPP = [k for k in cnt.index if cnt[k] >= 10]; idx = {k: i for i, k in enumerate(SPP)}
Y = np.zeros((len(U), len(SPP)), np.float32); q = p[p.korNm.isin(idx)]; Y[q.uid.values, q.korNm.map(idx).values] = 1
print("정점-해", len(U), "정점", U.stnCd.nunique(), "종(10 이상)", len(SPP), {k: int(cnt.get(k, 0)) for k in ["해당화", "갈대", "칠면초"]})
# 둘레 1km 땅: 02_land_points.py 를 그대로 부름
pts = U.assign(key="H|" + U.uid.astype(str))[["key", "lat", "lon"]]
pc = EXP / "out/halophyte_points.csv"; pl = EXP / "out/halophyte_points_land.parquet"; pts.to_csv(pc, index=False)
if not pl.exists():
    subprocess.run([sys.executable, "scripts/02_land_points.py", str(pc), str(pl)], cwd=EXP, check=True)
L = pd.read_parquet(pl); U = U.assign(key="H|" + U.uid.astype(str)).merge(L, on="key", how="left")
U["flat_1"] = U.water_1 + U.sea_1
# 둘레 10km 갯벌 정점의 칸 몫(05_birds.py 와 같은 셈)
u = pd.read_parquet(EXP / "out/flat.parquet"); st = u.groupby(["line", "lv"]).agg(lat=("lat", "mean"), lon=("lon", "mean"), tile=("tile", lambda x: x.mode().iloc[0])).reset_index()
fx = st.lon.values * math.cos(math.radians(36)) * 111.32; fy = st.lat.values * 110.57
ex = U.lon.values * math.cos(math.radians(36)) * 111.32; ey = U.lat.values * 110.57
sh = np.zeros((len(U), 3)); has = np.zeros(len(U))
for i in range(len(U)):
    m = np.hypot(fx - ex[i], fy - ey[i]) <= 10
    if m.sum(): has[i] = 1; sh[i] = [(st.tile.values[m] == t).mean() for t in ["mud", "mixed", "sand"]]
U["f_mud"], U["f_mixed"], U["f_sand"] = sh.T; U["f_has"] = has
U.to_parquet(EXP / "out/halophyte_units.parquet"); np.savez_compressed(EXP / "out/halophyte_Y.npz", Y=Y, sp=np.array(SPP, dtype=object))
print("둘레 10km 에 갯벌 정점", int(has.sum()), "/", len(U), "갯벌 몫 가운데", round(float(U.flat_1.median()), 3))
