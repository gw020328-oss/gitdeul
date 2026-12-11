"""가을 바닷가 모델용 표 하나: 갯벌의 바닥 동물(게, 조개, 갯지렁이). GD-48 (옛 GD-60의 표 몫)

원본: data_raw/sea_data/ (국가해양생태계종합조사 OpenAPI, 2015~2023. 고치지 않고 읽기만 함)
- 저서동물.csv 가운데 갯벌생태조사 (대형저서)
- 조사지점.csv 의 위경도 (갯벌생태조사의 저서생물, 없으면 퇴적환경 지점), 그래도 없으면 퇴적환경.csv 의 위경도

한 줄 = 한 번의 조사: (해, 조사선, 정점, 조사한 날). 정점은 조간대 높이(상, 중, 하 또는 1, 2, 3)
종마다 그 조사에서 나왔으면 1, 안 나왔으면 0. 같은 조사의 되풀이(reptitNum) 채집은 한 조사로 묶음
종: 국명으로 셈. 같은 종이 해마다 다른 학명(분류 바뀜, 철자)으로 적혀 있어서임(예: 농게 Uca arcuata 와 Tubuca arcuata)
      국명이 '~류'(무리 이름)이거나 비었으면, 같은 학명에 붙은 종 국명을 쓰고 그것도 없으면 학명으로 셈. 'sp.' 처럼 종까지 안 간 것은 뺌
쓰는 종: 조사 20번 이상 나온 종 (숲 표와 같은 문턱)
좌표: 위경도(WGS84)를 들녘, 숲과 같은 EPSG:5179 로 바꿔 1km 칸(cx, cy)을 붙임

나오는 것 (coast/cache/)
- flat_records.parquet : 조사 x 종 기록 (vi, sp, ko, sci, n). sp 가 종 열쇠. 한 조사에 같은 종이 여러 줄이면 한 줄로 묶고 n 에 줄 수
- flat_visits.parquet  : 조사표 (vi, yr, line, sta, level, date, month, doy, lat, lon, coord_src, x, y, cx, cy, nsp, nrec)
- flat_Y.npz           : Y (조사 x 종, 0/1)
- flat_species.csv     : sp, ko, sci(가장 많이 쓰인 학명), n_sci(쓰인 학명 수), events
- flat_log.json        : 거른 건수"""
import json
import sys
from pathlib import Path

import numpy as np
import pandas as pd

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[2]
sys.path.insert(0, str(ROOT / "model" / "scripts"))
from geo import to_tm  # noqa: E402

RAW = ROOT / "data_raw" / "sea_data"
C = HERE.parent / "cache"
C.mkdir(exist_ok=True)
MIN_EVENTS = 20
KEY = ["yr", "line", "sta"]
LEVEL = {"상": 1, "중": 2, "하": 3, "1": 1, "2": 2, "3": 3}
log = {}


def sci_name(d):
    g, s = d["gnsEngNm"].str.strip(), d["spcEngNm"].str.strip()
    ok = g.notna() & s.notna() & ~s.str.lower().isin(["sp.", "sp", "spp.", "spp"]) & ~s.str.contains(r"\bsp\.?$", na=False)
    return (g + " " + s).where(ok)


b = pd.read_csv(RAW / "저서동물.csv", dtype=str, encoding="utf-8-sig")
log["원본_줄"] = int(len(b))
b = b[b["bizSeCd"] == "갯벌생태조사"].copy()
log["갯벌_줄"] = int(len(b))
b["yr"], b["line"], b["sta"] = b["exmnYr"].astype(int), b["exmnLstaNo"].str.strip(), b["exmnStaNo"].str.strip()
b["date"] = pd.to_datetime(b["cllcYmd"], errors="coerce")
b["sci"] = sci_name(b)
b["ko"] = b["localNm"].str.strip()
grp = b["ko"].isna() | b["ko"].str.endswith("류", na=False)
# 무리 이름이나 빈 국명의 줄은, 같은 학명에 종 국명이 붙은 줄이 있으면 그 국명을 씀 (예: Heteromastus filiformis = 고리버들갯지렁이)
sci2ko = b[~grp].groupby("sci")["ko"].agg(lambda x: x.value_counts().index[0])
b["sp"] = b["ko"].where(~grp, b["sci"].map(sci2ko).fillna(b["sci"]))
log["날짜_빈_줄"] = int(b["date"].isna().sum())
log["종까지_안_간_줄(뺌)"] = int(b["sci"].isna().sum())
b = b[b["date"].notna() & b["sci"].notna()]

# 조사(방문) = 해, 조사선, 정점, 날
v = b.groupby(KEY + ["date"]).agg(nsp=("sci", "nunique"), nrec=("sci", "size")).reset_index()
v = v.sort_values(KEY + ["date"]).reset_index(drop=True)

# 좌표: 갯벌 저서생물 지점 -> 갯벌 퇴적환경 지점 -> 같은 조사선과 정점의 다른 해
s = pd.read_csv(RAW / "조사지점.csv", dtype=str, encoding="utf-8-sig")
s = s[s["bizSeCd"] == "갯벌생태조사"].copy()
s["yr"], s["line"], s["sta"] = s["exmnYr"].astype(int), s["exmnLstaNo"].str.strip(), s["exmnStaNo"].str.strip()
s["lat"], s["lon"] = pd.to_numeric(s["exmnLat"], errors="coerce"), pd.to_numeric(s["exmnLot"], errors="coerce")
s = s.dropna(subset=["lat", "lon"])
spread = []
cands = []
for src, sub in [("저서생물", s[s["exmnBizSeCd"] == "저서생물"]), ("퇴적환경", s[s["exmnBizSeCd"] == "퇴적환경"])]:
    g = sub.groupby(KEY).agg(lat=("lat", "median"), lon=("lon", "median"), lat_rng=("lat", lambda x: x.max() - x.min()),
                             lon_rng=("lon", lambda x: x.max() - x.min())).reset_index()
    g["coord_src"] = src
    cands.append(g)
    spread.append(g.assign(src=src))
t = pd.read_csv(RAW / "퇴적환경.csv", dtype=str, encoding="utf-8-sig")
t = t[t["bizSeCd"] == "갯벌생태조사"].copy()
t["yr"], t["line"], t["sta"] = t["exmnYr"].astype(int), t["exmnLstaNo"].str.strip(), t["exmnStaNo"].str.strip()
t["lat"], t["lon"] = pd.to_numeric(t["exmnLat"], errors="coerce"), pd.to_numeric(t["exmnLot"], errors="coerce")
g = t.dropna(subset=["lat", "lon"]).groupby(KEY).agg(lat=("lat", "median"), lon=("lon", "median"), lat_rng=("lat", lambda x: x.max() - x.min()),
                                                    lon_rng=("lon", lambda x: x.max() - x.min())).reset_index()
g["coord_src"] = "퇴적환경.csv"
cands.append(g); spread.append(g.assign(src="퇴적환경.csv"))
c1 = pd.concat(cands).drop_duplicates(KEY, keep="first")
other = pd.concat(cands).groupby(["line", "sta"]).agg(lat=("lat", "median"), lon=("lon", "median")).reset_index()
other["coord_src"] = "다른 해"
v = v.merge(c1[KEY + ["lat", "lon", "coord_src"]], on=KEY, how="left")
miss = v["lat"].isna()
v.loc[miss, ["lat", "lon", "coord_src"]] = v.loc[miss, ["line", "sta"]].merge(other, on=["line", "sta"], how="left")[["lat", "lon", "coord_src"]].values
log["좌표_출처"] = v["coord_src"].fillna("없음").value_counts().to_dict()
sp_all = pd.concat(spread)
lat_m = sp_all["lat_rng"] * 110_570
lon_m = sp_all["lon_rng"] * 111_320 * np.cos(np.radians(sp_all["lat"]))
log["한_정점에_좌표가_여럿일_때_가장_큰_벌어짐_m"] = round(float(np.hypot(lat_m, lon_m).max()), 1)
log["좌표_없어_뺀_조사"] = int(v["lat"].isna().sum())
v = v.dropna(subset=["lat"]).reset_index(drop=True)
v["lat"], v["lon"] = v["lat"].astype(float), v["lon"].astype(float)
v["level"] = v["sta"].map(LEVEL).astype("Int8")
v["month"], v["doy"] = v["date"].dt.month.astype(int), v["date"].dt.dayofyear.astype(int)
x, y = to_tm(v["lat"].values, v["lon"].values, 5179)
v["x"], v["y"] = x, y
v["cx"], v["cy"] = np.floor(x / 1000).astype(int), np.floor(y / 1000).astype(int)
v["vi"] = np.arange(len(v))

# 기록: 조사 x 종 한 줄
r = b.merge(v[KEY + ["date", "vi"]], on=KEY + ["date"], how="inner")
log["같은_조사에_같은_종_여러_줄(묶음)"] = int(r.duplicated(["vi", "sp"]).sum())
nsci = r.groupby("sp")["sci"].nunique()
log["학명이_둘_이상인_종(국명으로_합침)"] = int((nsci > 1).sum())
top_sci = r.groupby("sp")["sci"].agg(lambda x: x.value_counts().index[0])
ko = r.groupby("sp")["ko"].agg(lambda x: x.value_counts().index[0] if x.notna().any() else None)
ko = pd.Series(np.where(ko.index.str.contains("[가-힣]"), ko.index, ko.values), index=ko.index)   # 종 열쇠가 국명이면 그것
rec = r.groupby(["vi", "sp"]).size().rename("n").reset_index()
rec["ko"], rec["sci"] = rec["sp"].map(ko), rec["sp"].map(top_sci)
v = v.drop(columns=["nsp", "nrec"]).merge(rec.groupby("vi").agg(nsp=("sp", "size"), nrec=("n", "sum")).reset_index(), on="vi")
cnt = rec.groupby("sp")["vi"].nunique()
sp = cnt[cnt >= MIN_EVENTS].rename("events").reset_index().sort_values(["events", "sp"], ascending=[False, True]).reset_index(drop=True)
sp["ko"], sp["sci"], sp["n_sci"] = sp["sp"].map(ko), sp["sp"].map(top_sci), sp["sp"].map(nsci)
log["종_전체"], log["종_20번_이상"] = int(len(cnt)), int(len(sp))
si = {k: i for i, k in enumerate(sp["sp"])}
Y = np.zeros((len(v), len(sp)), np.uint8)
uu = rec[rec["sp"].isin(si)]
Y[uu["vi"].values, uu["sp"].map(si).values] = 1

cols = ["vi", "yr", "line", "sta", "level", "date", "month", "doy", "lat", "lon", "coord_src", "x", "y", "cx", "cy", "nsp", "nrec"]
v[cols].to_parquet(C / "flat_visits.parquet", index=False)
rec[["vi", "sp", "ko", "sci", "n"]].to_parquet(C / "flat_records.parquet", index=False)
np.savez_compressed(C / "flat_Y.npz", Y=Y)
sp[["sp", "ko", "sci", "n_sci", "events"]].to_csv(C / "flat_species.csv", index=False)
log.update({"조사": int(len(v)), "정점": int(v.groupby(["line", "sta"]).ngroups), "조사선": int(v["line"].nunique()),
            "1km_칸": int(v.groupby(["cx", "cy"]).ngroups), "해": f"{v['yr'].min()}~{v['yr'].max()}",
            "달": v["month"].value_counts().sort_index().to_dict()})
(C / "flat_log.json").write_text(json.dumps(log, ensure_ascii=False, indent=1, default=int), encoding="utf-8")
print(json.dumps(log, ensure_ascii=False, indent=1, default=int))
