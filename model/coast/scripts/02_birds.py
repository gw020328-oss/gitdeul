"""가을 바닷가 모델용 표 둘: 바닷가의 물새(저어새, 왜가리, 검은머리물떼새 등). GD-48 (옛 GD-60의 표 몫)

원본: data_raw/sea_data/ (국가해양생태계종합조사 OpenAPI 의 바닷새생태조사, 2015~2023. 읽기만 함)
- 바닷새.csv : 정점(exmnLstaNo, 예 WB03 영종도)과 날마다 종과 마릿수
- 조사지점.csv 의 물새 지점 위경도 (해마다 다를 수 있어 해와 정점으로 이음. 없으면 그 정점의 가운데 값)
정점 번호 맞추기: 2021년만 'EB-01' 꼴이라 '-'를 뺌. 'SB09(사천)'은 'SB09(사천만)'과 같은 곳으로 봄
좌표 오타 바로잡기: 같은 정점, 같은 이름의 곳인데 어느 해의 좌표가 다른 해들의 가운데에서 1km 넘게 떨어지면 가운데 값을 씀
    (2020~2022년 강화도 WB01 이 위도 37.594 가 아니라 34.594 로 적혀 330km 어긋남. 검사에서도 셈)

한 줄 = 한 번의 조사: (정점, 조사한 날). 종마다 그 조사에서 나왔으면 1, 안 나왔으면 0
- 한 조사에 같은 종이 여러 줄(무리마다 따로 센 것)이면 한 줄로 묶고 마릿수는 더함
- '~류', 'sp', 미동정처럼 종까지 안 간 이름은 뺌
- 조사로 쓰는 조건: 5종 이상 적힌 것 (들녘과 숲의 새와 같은 문턱. 완전 목록에 가까운 것만)
- 쓰는 종: 조사 20번 이상 나온 종
좌표: 위경도(WGS84)를 EPSG:5179 로 바꿔 1km 칸(cx, cy)을 붙임

나오는 것 (coast/cache/)
- bird_records.parquet : 조사 x 종 (vi, sp, n_rows, count)
- bird_visits.parquet  : 조사표 (vi, line, place, date, yr, month, doy, season, lat, lon, coord_src, x, y, cx, cy, nsp, nrec)
- bird_Y.npz           : Y (조사 x 종, 0/1)
- bird_species.csv     : sp, sci, events
- bird_log.json        : 거른 건수"""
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
MIN_EVENTS, MIN_SP = 20, 5
SEASON = {3: "봄", 4: "봄", 5: "봄", 6: "여름", 7: "여름", 8: "여름", 9: "가을", 10: "가을", 11: "가을", 12: "겨울", 1: "겨울", 2: "겨울"}
log = {}


def norm_line(x):
    return x.str.strip().str.replace("-", "", regex=False).str.replace("(사천)", "(사천만)", regex=False)

b = pd.read_csv(RAW / "바닷새.csv", dtype=str, encoding="utf-8-sig")
log["원본_줄"] = int(len(b))
b["line"], b["sp"], b["sci"] = norm_line(b["exmnLstaNo"]), b["localNm"].str.strip(), b["sciNm"].str.strip()
b["date"] = pd.to_datetime(b["cllcYmd"], errors="coerce")
b["count"] = pd.to_numeric(b["enttCnt"], errors="coerce")
log["날짜_빈_줄"] = int(b["date"].isna().sum())
bad = b["sp"].isna() | b["sp"].str.contains(r"류$|sp\.?$|미동정|불명|\?", regex=True, na=True)
log["종까지_안_간_줄(뺌)"] = int(bad.sum())
log["뺀_이름_예"] = b.loc[bad, "sp"].value_counts().head(8).to_dict()
b = b[~bad & b["date"].notna()]

v = b.groupby(["line", "date"]).agg(nsp=("sp", "nunique"), nrec=("sp", "size")).reset_index()
log["조사_전체"] = int(len(v))
log[f"{MIN_SP}종_아래라_뺀_조사"] = int((v["nsp"] < MIN_SP).sum())
v = v[v["nsp"] >= MIN_SP].sort_values(["line", "date"]).reset_index(drop=True)
v["yr"], v["month"], v["doy"] = v["date"].dt.year.astype(int), v["date"].dt.month.astype(int), v["date"].dt.dayofyear.astype(int)
v["season"] = v["month"].map(SEASON)

s = pd.read_csv(RAW / "조사지점.csv", dtype=str, encoding="utf-8-sig")
s = s[s["exmnBizSeCd"] == "물새"].copy()
s["yr"], s["line"] = s["exmnYr"].astype(int), norm_line(s["exmnLstaNo"])
s["lat"], s["lon"] = pd.to_numeric(s["exmnLat"], errors="coerce"), pd.to_numeric(s["exmnLot"], errors="coerce")
s = s.dropna(subset=["lat", "lon"])
s["place_n"] = s["wtchSarNm"].fillna("").str.replace(r"[\s/\-]", "", regex=True)
med = s.groupby(["line", "place_n"])[["lat", "lon"]].transform("median")
dev = np.hypot((s["lat"] - med["lat"]) * 110_570, (s["lon"] - med["lon"]) * 111_320 * np.cos(np.radians(med["lat"])))
fix = dev > 1000
log["좌표_오타로_보고_바로잡은_지점줄"] = s.loc[fix, ["yr", "line", "wtchSarNm", "lat", "lon"]].assign(어긋남_km=(dev[fix] / 1000).round(1)).to_dict("records")
s.loc[fix, ["lat", "lon"]] = med.loc[fix, ["lat", "lon"]].values
by_yr = s.groupby(["yr", "line"]).agg(lat=("lat", "median"), lon=("lon", "median"), place=("wtchSarNm", "first")).reset_index()
by_line = s.groupby("line").agg(lat=("lat", "median"), lon=("lon", "median"), place=("wtchSarNm", "first")).reset_index()
rng = s.groupby("line").agg(a=("lat", lambda x: x.max() - x.min()), o=("lon", lambda x: x.max() - x.min()), la=("lat", "mean"))
log["한_정점의_해마다_좌표가_가장_크게_벌어진_m"] = round(float(np.hypot(rng["a"] * 110_570, rng["o"] * 111_320 * np.cos(np.radians(rng["la"]))).max()), 1)
v = v.merge(by_yr, on=["yr", "line"], how="left")
v["coord_src"] = np.where(v["lat"].notna(), "그 해", None)
m = v["lat"].isna()
f = v.loc[m, ["line"]].merge(by_line, on="line", how="left")
v.loc[m, ["lat", "lon", "place"]] = f[["lat", "lon", "place"]].values
v.loc[m & v["lat"].notna(), "coord_src"] = "정점 가운데"
log["좌표_출처"] = v["coord_src"].fillna("없음").value_counts().to_dict()
log["좌표_없어_뺀_조사"] = int(v["lat"].isna().sum())
v = v.dropna(subset=["lat"]).reset_index(drop=True)
v["lat"], v["lon"] = v["lat"].astype(float), v["lon"].astype(float)
x, y = to_tm(v["lat"].values, v["lon"].values, 5179)
v["x"], v["y"] = x, y
v["cx"], v["cy"] = np.floor(x / 1000).astype(int), np.floor(y / 1000).astype(int)
v["vi"] = np.arange(len(v))

r = b.merge(v[["line", "date", "vi"]], on=["line", "date"], how="inner")
log["같은_조사에_같은_종_여러_줄(묶음)"] = int(r.duplicated(["vi", "sp"]).sum())
rec = r.groupby(["vi", "sp"]).agg(n_rows=("sp", "size"), count=("count", "sum")).reset_index()
sci = r.groupby("sp")["sci"].agg(lambda x: x.value_counts().index[0] if x.notna().any() else None)
cnt = rec.groupby("sp")["vi"].nunique()
sp = cnt[cnt >= MIN_EVENTS].rename("events").reset_index().sort_values(["events", "sp"], ascending=[False, True]).reset_index(drop=True)
sp["sci"] = sp["sp"].map(sci)
log["종_전체"], log["종_20번_이상"] = int(len(cnt)), int(len(sp))
si = {k: i for i, k in enumerate(sp["sp"])}
Y = np.zeros((len(v), len(sp)), np.uint8)
uu = rec[rec["sp"].isin(si)]
Y[uu["vi"].values, uu["sp"].map(si).values] = 1

cols = ["vi", "line", "place", "date", "yr", "month", "doy", "season", "lat", "lon", "coord_src", "x", "y", "cx", "cy", "nsp", "nrec"]
v[cols].to_parquet(C / "bird_visits.parquet", index=False)
rec.to_parquet(C / "bird_records.parquet", index=False)
np.savez_compressed(C / "bird_Y.npz", Y=Y)
sp[["sp", "sci", "events"]].to_csv(C / "bird_species.csv", index=False)
log.update({"조사": int(len(v)), "정점": int(v["line"].nunique()), "1km_칸": int(v.groupby(["cx", "cy"]).ngroups),
            "해": f"{v['yr'].min()}~{v['yr'].max()}", "철": v["season"].value_counts().to_dict()})
(C / "bird_log.json").write_text(json.dumps(log, ensure_ascii=False, indent=1, default=int), encoding="utf-8")
print(json.dumps(log, ensure_ascii=False, indent=1, default=int))
