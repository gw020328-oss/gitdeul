"""겨울 방문 표와 종 표를 만든다.
- 겨울: 11월~2월. 겨울의 이름은 그 겨울이 시작한 해(2024년 11월~2025년 2월이면 2024)
- 방문: eventID 하나. 5종 넘게(5종 이상) 적은 방문만 쓴다
- 같은 방문에서 안 적힌 종은 없음
- 장소: eBird 장소 번호(locality). 좌표는 그 장소의 첫 기록
나오는 것: cache/visits.parquet, cache/Y.npz (방문 x 종, 0/1), cache/species.csv"""
import numpy as np, pandas as pd
from pathlib import Path
ROOT = Path(__file__).resolve().parents[2]; C = ROOT / "model/cache"
d = pd.read_parquet(C / "obs_all.parquet", columns=["eventID", "species", "decimalLatitude", "decimalLongitude", "year", "month", "day", "locality"])
d = d.dropna(subset=["eventID", "species", "decimalLatitude", "decimalLongitude", "year", "month", "day"])
d = d[d.month.isin([11, 12, 1, 2])]
d = d[d.decimalLatitude.between(33.0, 38.7) & d.decimalLongitude.between(124.5, 131.0)]
# 큰기러기: eBird가 둘로 나눈 두 종을 하나로 본다 (게임의 큰기러기)
d.loc[d.species.isin(["Anser fabalis", "Anser serrirostris"]), "species"] = "Anser fabalis/serrirostris"
per = d.groupby("eventID").species.nunique(); keep = per[per >= 5].index; d = d[d.eventID.isin(keep)]
v = d.groupby("eventID").agg(loc=("locality", "first"), lat=("decimalLatitude", "first"), lon=("decimalLongitude", "first"),
                             year=("year", "first"), month=("month", "first"), day=("day", "first"), nsp=("species", "nunique")).reset_index()
v["date"] = pd.to_datetime(dict(year=v.year.astype(int), month=v.month.astype(int), day=v.day.astype(int)), errors="coerce")
v = v.dropna(subset=["date"]).reset_index(drop=True)
v["season"] = np.where(v.month >= 11, v.year, v.year - 1).astype(int)
v["dw"] = (v.date - pd.to_datetime(v.season.astype(str) + "-11-01")).dt.days.astype(int)   # 겨울의 며칠째 (11월 1일 = 0)
v["week"] = v.dw // 7
# 장소 좌표는 장소마다 하나로 맞춘다
lc = v.groupby("loc").agg(llat=("lat", "first"), llon=("lon", "first")).reset_index(); v = v.merge(lc, on="loc")
v["vi"] = np.arange(len(v)); v = v.sort_values("vi").reset_index(drop=True)
cnt = d[d.eventID.isin(v.eventID)].groupby("species").eventID.nunique().sort_values(ascending=False)
sp = cnt[cnt >= 50].index.tolist()
ix = pd.Series(np.arange(len(v)), index=v.eventID); si = pd.Series(np.arange(len(sp)), index=sp)
dd = d[d.species.isin(sp) & d.eventID.isin(v.eventID)][["eventID", "species"]].drop_duplicates()
Y = np.zeros((len(v), len(sp)), dtype=np.uint8); Y[ix[dd.eventID].values, si[dd.species].values] = 1
v.drop(columns=["lat", "lon"]).to_parquet(C / "visits.parquet", index=False)
np.savez_compressed(C / "Y.npz", Y=Y); pd.DataFrame({"species": sp, "events": cnt[sp].values}).to_csv(C / "species.csv", index=False)
print("방문", len(v), "장소", v["loc"].nunique(), "겨울", v.season.min(), "~", v.season.max(), "종(50회 이상)", len(sp))
print(v.groupby("season").size().to_dict())
for s in ["Grus japonensis", "Ciconia boyciana", "Cygnus cygnus", "Falco tinnunculus", "Anser fabalis/serrirostris", "Anser albifrons", "Anas platyrhynchos", "Antigone vipio", "Grus monacha"]:
    j = sp.index(s); print(s, int(Y[:, j].sum()), "방문,", v.loc[Y[:, j] == 1, "loc"].nunique(), "장소")
