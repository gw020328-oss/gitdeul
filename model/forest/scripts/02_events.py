"""기록을 한 표로 모으고 조사 단위(사건)로 묶는다.
- 기록: 5차 조류·포유류(2019~2023), 4차 조류(2006~2018), 국립공원 조류·포유류(2002~2024)
  3차 조류는 좌표가 도엽 격자(약 4km) 수준이라 모델에서 뺌(표에는 셈)
- 새는 4~8월(여름 숲의 철)만. 포유류는 흔적(배설물, 굴, 족적)이 오래 남아 모든 달을 씀
- 칸: EPSG:5179 1km 네모. 사건 = (출처, 무리, 칸, 해). 같은 사건에서 안 적힌 같은 무리의 종은 없음으로 봄
- 사건으로 쓰는 조건: 새는 5종 이상, 포유류는 2종 이상 적힌 것 (완전 목록에 가까운 것만)
- 종: 사건 20개 이상 나온 종. 다른 무리의 종은 '모름'(가림)
나오는 것: cache/records.parquet, cache/events.parquet, cache/Y.npz (Y, M=가림), cache/species.csv"""
import sys, re, numpy as np, pandas as pd
from pathlib import Path
HERE = Path(__file__).resolve().parent; sys.path.insert(0, str(HERE.parents[1] / "scripts"))
from geo import to_tm
C = HERE.parent / "cache"
H = re.compile("[가-힣]")
def norm(s): return s.astype(str).str.replace(r"\s+", "", regex=True).str.replace("대만꽃사슴", "꽃사슴")

b5 = pd.read_parquet(C / "rec_nes5_bird.parquet"); m5 = pd.read_parquet(C / "rec_nes5_mammal.parquet"); b34 = pd.read_parquet(C / "rec_nes34_bird.parquet")
k = pd.read_parquet(C / "raw_knps.parquet")
R = []
for d, src, grp in [(b5, "nes5", "bird"), (m5, "nes5", "mammal"), (b34[b34.src == "nes4"], "nes4", "bird")]:
    dt = d.date
    if "yr" in d:   # 날짜가 빈 5차 포유류 기록은 '년도'의 7월 1일로 둠 (해만 쓰임. 철은 모름)
        yr = d.yr.where(d.yr.between(2015, 2024)); dt = dt.where(dt.notna(), pd.to_datetime(yr.astype("Int64").astype(str) + "-07-01", errors="coerce"))
    R.append(pd.DataFrame({"src": src, "grp": grp, "sp": norm(d.sp_ko), "sci": d.sp_sci, "lat": d.lat, "lon": d.lon, "date": dt}))
kk = k[k["생물분류"].isin(["조류", "포유류"])]
R.append(pd.DataFrame({"src": "knps", "grp": np.where(kk["생물분류"] == "조류", "bird", "mammal"), "sp": norm(kk["분류명"]), "sci": kk["학명"],
                       "lat": pd.to_numeric(kk["위도"], errors="coerce"), "lon": pd.to_numeric(kk["경도"], errors="coerce"), "date": pd.to_datetime(kk["조사일자"], errors="coerce")}))
R = pd.concat(R, ignore_index=True)
R = R[R.lat.between(33, 39) & R.lon.between(124, 132) & R.date.dt.year.between(2002, 2024) & R.sp.map(lambda s: bool(H.search(s)))].copy()
R = R[~R.sp.str.contains("sp\\.|속$|류$|미동정|불명", regex=True)]
R["year"] = R.date.dt.year.astype(int); R["month"] = R.date.dt.month.astype(int); R["doy"] = R.date.dt.dayofyear.astype(int)
x, y = to_tm(R.lat.values, R.lon.values, 5179); R["cx"] = np.floor(x / 1000).astype(int); R["cy"] = np.floor(y / 1000).astype(int)
R.to_parquet(C / "records.parquet", index=False)
print("기록", len(R), R.groupby(["src", "grp"]).size().to_dict())

U = R[((R.grp == "bird") & R.month.between(4, 8)) | (R.grp == "mammal")]
ev = U.groupby(["src", "grp", "cx", "cy", "year"]).agg(nsp=("sp", "nunique"), nrec=("sp", "size"), doy=("doy", "mean")).reset_index()
ev = ev[((ev.grp == "bird") & (ev.nsp >= 5)) | ((ev.grp == "mammal") & (ev.nsp >= 2))].reset_index(drop=True)
ev["ei"] = np.arange(len(ev))
U = U.merge(ev[["src", "grp", "cx", "cy", "year", "ei"]], on=["src", "grp", "cx", "cy", "year"])
cnt = U.groupby(["grp", "sp"]).ei.nunique()
sp = cnt[cnt >= 20].reset_index().rename(columns={"ei": "events"}).sort_values(["grp", "events"], ascending=[True, False]).reset_index(drop=True)
si = {(g, s): i for i, (g, s) in enumerate(zip(sp.grp, sp.sp))}
Y = np.zeros((len(ev), len(sp)), np.uint8); M = np.zeros((len(ev), len(sp)), bool)
gi = {g: np.array([si[(gg, s)] for gg, s in zip(sp.grp, sp.sp) if gg == g]) for g in ["bird", "mammal"]}
for g in gi: M[np.ix_(np.where(ev.grp.values == g)[0], gi[g])] = True
uu = U[[(g, s) in si for g, s in zip(U.grp, U.sp)]].drop_duplicates(["ei", "grp", "sp"])
Y[uu.ei.values, [si[(g, s)] for g, s in zip(uu.grp, uu.sp)]] = 1
# 칸 가운데의 위경도 (땅 조건을 칸마다 한 번 셈)
cells = ev[["cx", "cy"]].drop_duplicates().reset_index(drop=True)
ev.to_parquet(C / "events.parquet", index=False); cells.to_parquet(C / "cells.parquet", index=False)
np.savez_compressed(C / "Y.npz", Y=Y, M=M); sp.to_csv(C / "species.csv", index=False)
print("사건", len(ev), ev.groupby(["src", "grp"]).size().to_dict(), "칸", len(cells), "종", sp.grp.value_counts().to_dict())
print(ev.groupby("grp")[["nsp", "nrec"]].median())
