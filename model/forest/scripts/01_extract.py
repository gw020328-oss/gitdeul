"""조사 원본을 읽어 같은 모양의 표로 모은다. 원본은 고치지 않는다.
- 5차 전국자연환경조사(2019~2023) 조류, 포유류 (GDB)
- 3·4차 전국자연환경조사 조류 (GDB, 2006~2018)
- 5차 포유류 출현지점 (SHP, 위 GDB 포유류와 같은 조사로 보임: 건수를 견줌)
- 국립공원 생물자원 현황 (해마다 zip, 2002~2024)
- GBIF 포유류 (하늘다람쥐 등)
나오는 것: cache/rec_*.parquet (열: src, sp_ko, sp_sci, lat, lon, x, y, date, year, month, sheet, grid, extra...)"""
import sys, io, zipfile, struct, glob, time, numpy as np, pandas as pd
from pathlib import Path
HERE = Path(__file__).resolve().parent; sys.path.insert(0, str(HERE)); sys.path.insert(0, str(HERE.parents[1] / "scripts"))
from gdb import GDB
from geo import read_dbf
ROOT = HERE.parents[2]; RAW = ROOT / "data_raw"; C = HERE.parent / "cache"; t0 = time.time()
def log(*a): print(*a, round(time.time() - t0), "s", flush=True)
def xldate(v): return pd.to_datetime(pd.Series(v, dtype="float64"), unit="D", origin="1899-12-30", errors="coerce")

def dms(df, a, b, c):
    return pd.to_numeric(df[a], errors="coerce") + pd.to_numeric(df[b], errors="coerce") / 60 + pd.to_numeric(df[c], errors="coerce") / 3600

# ---------- 5차 (GDB) ----------
g = GDB(RAW / "nes5/nes5_survey_20241231.zip")
for grp in ["조류", "포유류"]:
    parts = []
    for nm, yrs in [(f"{grp}_멸종제외_19_22", "19_22"), (f"{grp}_멸종제외_23", "23")]:
        d = g.frame(nm); d.columns = [c.replace("관찰내용_", "") for c in d.columns]
        lat = pd.to_numeric(d["LAT"], errors="coerce") if "LAT" in d else pd.to_numeric(d.get("Y"), errors="coerce")
        lon = pd.to_numeric(d["LNG"], errors="coerce") if "LNG" in d else pd.to_numeric(d.get("X"), errors="coerce")
        # 23년 표의 X, Y 열이 위경도가 아닐 수 있어 도분초로 다시 셈
        lat2 = dms(d, "위도_도", "위도_분", "위도_초"); lon2 = dms(d, "경도_도", "경도_분", "경도_초")
        bad = ~lat.between(33, 39) | ~lon.between(124, 132); lat = lat.where(~bad, lat2); lon = lon.where(~bad, lon2)
        o = pd.DataFrame({"src": f"nes5_{yrs}", "grp": grp, "sp_ko": d["국명"], "sp_sci": d["학명"], "lat": lat, "lon": lon,
                          "date": xldate(d["조사일자"]), "sheet": d["도엽번호"], "grid": d["격자번호"], "sheetname": d["도엽명"],
                          "yr": pd.to_numeric(d.get("년도"), errors="coerce"), "round": d.get("조사차수"), "time": d.get("조사시간"), "habitat": d.get("서식지유형"), "count": d.get("개체수")})
        if grp == "포유류":
            sign = [c for c in ["포획", "관찰", "울음", "사체", "족적", "털", "식흔", "굴", "번식지", "배설물", "기타흔적"] if c in d]
            o["sign"] = d[sign].astype(str).apply(lambda r: ",".join(c for c, v in zip(sign, r) if v not in ("None", "", "0", "nan", "N")), axis=1)
        parts.append(o); log(nm, len(o))
    pd.concat(parts, ignore_index=True).to_parquet(C / f"rec_nes5_{'bird' if grp == '조류' else 'mammal'}.parquet", index=False)

# ---------- 3·4차 조류 (GDB) ----------
g = GDB(RAW / "nes34_birds/nes34_birds_20191231.zip")
d4 = g.frame("전국자연환경조사_조류_4차")
o4 = pd.DataFrame({"src": "nes4", "grp": "조류", "sp_ko": d4["국명"], "sp_sci": d4["학명"], "lat": pd.to_numeric(d4["LAT"], errors="coerce"), "lon": pd.to_numeric(d4["LNG"], errors="coerce"),
                   "date": xldate(d4["조사일자"]), "sheet": d4["도엽번호"], "grid": d4["격자번호"], "sheetname": d4["도엽명"], "round": None, "time": d4["조사시간"],
                   "habitat": d4["서식유형"], "count": d4["개체수"], "X": d4["_gx"], "Y": d4["_gy"]})
d3 = g.frame("전국자연환경조사_조류_3차")
o3 = pd.DataFrame({"src": "nes3", "grp": "조류", "sp_ko": d3["종_국명"], "sp_sci": d3["종_학명"], "lat": np.nan, "lon": np.nan,
                   "date": pd.to_datetime(d3["조사일자"].astype(str).str.replace(r"[^0-9]", "", regex=True).str[:8], format="%Y%m%d", errors="coerce"),
                   "sheet": pd.to_numeric(d3["도엽번호"], errors="coerce"), "grid": d3["격자번호"], "sheetname": d3["도엽명"], "round": None, "time": d3["조사시간"],
                   "habitat": None, "count": d3["개체수"], "X": d3["_gx"], "Y": d3["_gy"], "rawdate": d3["조사일자"]})
log("3차", len(o3), "4차", len(o4))
pd.concat([o4, o3], ignore_index=True).to_parquet(C / "rec_nes34_bird.parquet", index=False)

# ---------- 5차 포유류 출현지점 (SHP) ----------
z = zipfile.ZipFile(RAW / "nes5_mammal_points/nes5_mammal_points_20240326.zip")
nm = [n for n in z.namelist() if n.endswith(".dbf")][0]
dbf, flds = read_dbf(z.read(nm)); log("포유류 점 열", flds)
pd.DataFrame(dbf).to_parquet(C / "raw_mammal_points.parquet", index=False)

# ---------- 국립공원 ----------
parts = []
for f in sorted(glob.glob(str(RAW / "knps/*.zip"))):
    z = zipfile.ZipFile(f)
    for n in z.namelist():
        try: nn = n if (z.getinfo(n).flag_bits & 0x800) else n.encode("cp437").decode("cp949", "replace")
        except UnicodeEncodeError: nn = n
        if not nn.lower().endswith((".csv", ".xlsx", ".xls")): continue
        raw = z.read(n)
        if nn.lower().endswith(".csv"):
            for enc in ("utf-8-sig", "cp949"):
                try: d = pd.read_csv(io.BytesIO(raw), encoding=enc, dtype=str); break
                except Exception: d = None
        else:
            d = pd.read_excel(io.BytesIO(raw), dtype=str)
        if d is None: log("못 읽음", f, nn); continue
        d["_file"] = Path(f).name; parts.append(d); log(Path(f).name, nn, d.shape, list(d.columns)[:12])
K = pd.concat(parts, ignore_index=True); K.to_parquet(C / "raw_knps.parquet", index=False); log("국립공원", K.shape)
