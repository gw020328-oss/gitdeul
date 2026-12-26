"""흐름의 들머리와 가운데 표 다섯 개에 pandera 틀을 씌워 검사함.

고른 표 (조사 글 2.2의 약한 곳 3번 "단계 사이 검사가 없음"을 메우는 자리)
- obs_all     01이 낸 탐조 기록. 흐름의 들머리. 01은 깨진 줄을 경고만 하고 버림
- farm_parcels 02가 낸 필지 1,118만 줄. 02는 DBF 행 수와 도형 수가 다르면 짧은 쪽에 맞춰 자름
- visits      03이 낸 겨울 방문표. 03은 빠진 값을 dropna 로 조용히 지움. 모델의 학습 행
- species + Y 03이 낸 종 표와 방문 x 종 정답 행렬
- sites       04가 낸 장소마다 땅 조건 (반지름 1km, 5km)
- land        feat.land_table(sites): 모델이 실제로 보는 땅 여덟 가지 비율

수준
- 멈춤: 다음 단계가 틀린 값을 그대로 쓰게 되는 것. 하나라도 걸리면 명령이 0이 아닌 값으로 끝남
- 알림: 다음 단계가 이미 걸러 내거나, 원본의 성질이라 멈출 까닭은 없지만 몇 건인지는 알아야 하는 것
"""
import re
import time

import numpy as np
import pandas as pd
import pandera.pandas as pa
from pandera.errors import SchemaErrors

from .common import CACHE, read_parquet

HARD, SOFT = "멈춤", "알림"

# 기대 건수: model/README.md 와 조사 글 2.1에 적힌, 지금 모델을 만든 때의 숫자
EXPECT = {"obs_all": 1_255_361, "farm_parcels": 11_182_563, "visits": 24_653, "sites": 7_229, "species": 208}
# 팜맵 구분마다 넓이 합(km²). 02 로그(cache/02_farmmap.log)의 값
FARM_KM2 = {"과수": 1410.301025, "논": 7296.437988, "밭": 6039.752930, "비경지": 24.938316, "시설": 791.980408}
# 한국 안: 넓게(독도, 마라도, 접경 포함)와 모델이 쓰는 범위(03의 거름)
KR_LAT, KR_LON = (32.5, 39.0), (124.0, 132.0)
MD_LAT, MD_LON = (33.0, 38.7), (124.5, 131.0)


def ck(fn, name):
    """이름이 붙은 검사 하나. fn 은 열(Series) 또는 표(DataFrame)를 받아 참거짓을 돌려줌."""
    return pa.Check(fn, name=name, error=name)


def _norm(chk):
    if chk.startswith("dtype("):
        return "꼴"
    return {"not_nullable": "빈 값 없음", "field_uniqueness": "겹침 없음",
            "column_in_dataframe": "열 있음", "column_in_schema": "모르는 열 없음"}.get(chk, chk)


def _items(schema):
    out = []
    if schema.strict:
        out.append(("(표)", "모르는 열 없음"))
    for name, col in schema.columns.items():
        out.append((name, "열 있음"))
        if col.dtype is not None:
            out.append((name, "꼴"))
        if not col.nullable:
            out.append((name, "빈 값 없음"))
        if col.unique:
            out.append((name, "겹침 없음"))
        for c in col.checks:
            out.append((name, c.name))
    for c in schema.checks:
        out.append(("(표)", c.name))
    return out


def run(table, schema, df, level, values=None, key=None):
    """틀 하나를 lazy 로 돌려, 검사마다 한 줄(걸린 수와 예 다섯)을 만듦. values 는 {검사 이름: 실제 값 글}."""
    values = values or {}
    fails = {}
    table_checks = {c.name for c in schema.checks}
    try:
        schema.validate(df, lazy=True)
    except SchemaErrors as e:
        fc = e.failure_cases
        # 표 전체 검사가 걸리면 pandera 는 걸린 행의 열마다 한 줄씩 냄. 행 번호로 한 번만 셈
        tc = fc[fc["check"].astype(str).isin(table_checks)]
        for k, g in tc.groupby(fc["check"].astype(str)):
            idx = pd.unique(g["index"].dropna())
            if len(idx) == 0:
                fails[("(표)", k)] = (1, g["failure_case"].astype(str).head(1).tolist())
            else:
                ex = df.loc[idx[:5], key].astype(str).tolist() if key else [f"행 {i}" for i in idx[:5]]
                fails[("(표)", k)] = (len(idx), ex)
        fc = fc[~fc["check"].astype(str).isin(table_checks)]
        col = fc["column"].astype(object).where(fc["column"].notna(), "(표)").astype(str)
        for (c, k), g in fc.groupby([col, fc["check"].astype(str)]):
            kk = (c, _norm(k))
            n0, ex0 = fails.get(kk, (0, []))
            fails[kk] = (n0 + len(g), (ex0 + g["failure_case"].astype(str).head(5).tolist())[:5])
    rows = []
    for c, k in _items(schema):
        if k == "열 있음" and (c, k) not in fails:
            continue          # 열이 있다는 것은 따로 줄을 세우지 않음 (꼴 검사가 같은 것을 봄)
        n, ex = fails.pop((c, k), (0, []))
        rows.append(dict(표=table, 열=c, 검사=k, 수준=level, 걸린수=n, 예=ex, 값=values.get(k, "")))
    for (c, k), (n, ex) in fails.items():
        rows.append(dict(표=table, 열=c, 검사=k, 수준=level, 걸린수=n, 예=ex, 값=""))
    return rows


def between(lo, hi):
    return lambda s: s.between(lo, hi)


# ---------------------------------------------------------------- obs_all
def check_obs():
    df = read_parquet(CACHE / "obs_all.parquet")
    n = len(df)
    dup = int(df.duplicated(["eventID", "species"]).sum())
    hard = pa.DataFrameSchema({
        "eventID": pa.Column(nullable=True),
        "species": pa.Column(nullable=True),
        "decimalLatitude": pa.Column(float, nullable=False),
        "decimalLongitude": pa.Column(float, nullable=False),
        "year": pa.Column(nullable=True),
        "month": pa.Column(nullable=True, checks=ck(between(1, 12), "달 1~12")),
        "day": pa.Column(nullable=True, checks=ck(between(1, 31), "날 1~31")),
        "individualCount": pa.Column(nullable=True), "samplingProtocol": pa.Column(nullable=True),
        "samplingEffort": pa.Column(nullable=True), "coordinateUncertaintyInMeters": pa.Column(nullable=True),
        "locality": pa.Column(nullable=True), "taxonRank": pa.Column(nullable=True), "recordedBy": pa.Column(nullable=True),
    }, strict=True, checks=[ck(lambda d: len(d) == EXPECT["obs_all"], f"건수 {EXPECT['obs_all']:,}")])
    soft = pa.DataFrameSchema({
        "eventID": pa.Column(nullable=False),
        "species": pa.Column(nullable=False),
        "decimalLatitude": pa.Column(checks=ck(between(*KR_LAT), "위도가 한국 안 (32.5~39.0)")),
        "decimalLongitude": pa.Column(checks=ck(between(*KR_LON), "경도가 한국 안 (124.0~132.0)")),
        "year": pa.Column(nullable=False, checks=ck(between(1950, 2026), "해 1950~2026")),
        "month": pa.Column(nullable=False), "day": pa.Column(nullable=False),
        "taxonRank": pa.Column(nullable=False, checks=ck(lambda s: s.isin(["SPECIES", "SUBSPECIES"]), "종 또는 아종 기록")),
        "coordinateUncertaintyInMeters": pa.Column(nullable=True, checks=ck(lambda s: s <= 1000, "좌표 불확실성 1km 이하")),
    }, checks=[ck(lambda d: ~d.duplicated(["eventID", "species"]), "같은 방문에 같은 종이 두 줄")])
    vals = {f"건수 {EXPECT['obs_all']:,}": f"{n:,}", "같은 방문에 같은 종이 두 줄": f"{dup:,}"}
    rows = run("obs_all", hard, df, HARD, vals, key="eventID") + run("obs_all", soft, df, SOFT, vals, key="eventID")
    # 01 로그: pandas 가 깨진 줄을 버릴 때 남기는 말 (on_bad_lines="warn"). DVC 단계가 로그를 남김
    lp = CACHE / "01_extract.log"
    if lp.exists():
        nbad = lp.read_text(encoding="utf-8", errors="replace").count("Skipping line")
        rows.append(dict(표="obs_all", 열="(로그)", 검사="01 로그에 버린 줄 없음", 수준=HARD, 걸린수=nbad, 예=[], 값=f"{nbad}줄"))
    return n, rows


# ---------------------------------------------------------------- farm_parcels
def check_parcels():
    from pyproj import Transformer
    df = read_parquet(CACHE / "farm_parcels.parquet")
    n = len(df)
    df["cls"] = df["cls"].astype(str)
    # 바깥 기준(pyproj)으로 필지 중심(EPSG:5179)을 위경도로 되돌려 한국 안인지 봄
    tr = Transformer.from_crs(5179, 4326, always_xy=True)
    lon, lat = tr.transform(df["x"].to_numpy(), df["y"].to_numpy())
    df["lat"], df["lon"] = lat, lon
    km2 = (df.groupby("cls")["area"].sum() / 1e6).to_dict()
    km2_txt = ", ".join(f"{k} {v:,.1f}" for k, v in sorted(km2.items()))
    area_ok = all(abs(km2.get(k, 0) - v) < 0.1 for k, v in FARM_KM2.items()) and set(km2) == set(FARM_KM2)
    n_dup = int(df.duplicated(["x", "y", "area", "cls"]).sum())
    hard = pa.DataFrameSchema({
        "x": pa.Column(float, nullable=False), "y": pa.Column(float, nullable=False),
        "area": pa.Column(nullable=False, checks=ck(lambda s: s >= 0, "넓이가 음수 아님")),
        "cls": pa.Column(nullable=False, checks=ck(lambda s: s.isin(list(FARM_KM2)), "구분이 논, 밭, 과수, 시설, 비경지")),
        "lat": pa.Column(checks=ck(between(*KR_LAT), "중심이 한국 안 (pyproj 로 되돌린 위도)")),
        "lon": pa.Column(checks=ck(between(*KR_LON), "중심이 한국 안 (pyproj 로 되돌린 경도)")),
    }, strict=True, checks=[ck(lambda d: len(d) == EXPECT["farm_parcels"], f"건수 {EXPECT['farm_parcels']:,}"),
                            ck(lambda d: area_ok, "구분마다 넓이 합이 02 로그와 같음")])
    soft = pa.DataFrameSchema({
        "area": pa.Column(checks=ck(lambda s: s > 0, "넓이가 0보다 큼")),
    }, checks=[ck(lambda d: ~d.duplicated(["x", "y", "area", "cls"]), "중심, 넓이, 구분이 모두 같은 필지")])
    vals = {f"건수 {EXPECT['farm_parcels']:,}": f"{n:,}", "구분마다 넓이 합이 02 로그와 같음": km2_txt + " km²",
            "중심, 넓이, 구분이 모두 같은 필지": f"{n_dup:,}"}
    rows = run("farm_parcels", hard, df, HARD, vals) + run("farm_parcels", soft, df, SOFT, vals)
    # 02 로그: DBF 행 수와 도형 수가 다를 때 남기는 말
    log = (CACHE / "02_farmmap.log").read_text(encoding="utf-8")
    nlen = log.count("길이가 다름")
    rows.append(dict(표="farm_parcels", 열="(로그)", 검사="02 로그에 '길이가 다름' 없음", 수준=HARD, 걸린수=nlen, 예=[], 값=f"{nlen}줄"))
    return n, rows


# ---------------------------------------------------------------- visits
def check_visits():
    df = read_parquet(CACHE / "visits.parquet")
    n = len(df)
    nloc = df["loc"].nunique()
    seasons = f"{int(df['season'].min())}~{int(df['season'].max())}"
    hard = pa.DataFrameSchema({
        "eventID": pa.Column(str, nullable=False, unique=True),
        "loc": pa.Column(str, nullable=False),
        "year": pa.Column(nullable=False), "month": pa.Column(nullable=False, checks=ck(lambda s: s.isin([11, 12, 1, 2]), "겨울 달(11, 12, 1, 2월)")),
        "day": pa.Column(nullable=False, checks=ck(between(1, 31), "날 1~31")),
        "nsp": pa.Column(int, nullable=False, checks=ck(lambda s: s >= 5, "적은 종 5 이상")),
        "date": pa.Column("datetime64[ns]", nullable=False),
        "season": pa.Column(int, nullable=False),
        "dw": pa.Column(int, nullable=False, checks=ck(between(0, 120), "겨울의 며칠째 0~120")),
        "week": pa.Column(int, nullable=False),
        "llat": pa.Column(float, nullable=False, checks=ck(between(*MD_LAT), "위도가 모델 범위 (33.0~38.7)")),
        "llon": pa.Column(float, nullable=False, checks=ck(between(*MD_LON), "경도가 모델 범위 (124.5~131.0)")),
        "vi": pa.Column(int, nullable=False),
    }, strict=True, checks=[
        ck(lambda d: len(d) == EXPECT["visits"], f"건수 {EXPECT['visits']:,}"),
        ck(lambda d: d["loc"].nunique() == EXPECT["sites"], f"장소 {EXPECT['sites']:,}곳"),
        ck(lambda d: d["week"] == d["dw"] // 7, "주 = 며칠째 // 7"),
        ck(lambda d: d["season"] == np.where(d["month"] >= 11, d["year"], d["year"] - 1), "겨울 이름 = 시작한 해"),
        ck(lambda d: (d["date"].dt.year == d["year"]) & (d["date"].dt.month == d["month"]) & (d["date"].dt.day == d["day"]), "날짜와 해, 달, 날이 같음"),
        ck(lambda d: d["vi"] == pd.Series(np.arange(len(d)), index=d.index), "vi 가 0부터 차례"),
        ck(lambda d: d.groupby("loc")["llat"].transform("nunique").eq(1) & d.groupby("loc")["llon"].transform("nunique").eq(1), "장소마다 좌표 하나"),
    ])
    soft = pa.DataFrameSchema({"season": pa.Column(checks=ck(between(2009, 2025), "겨울 2009~2025 (README)"))})
    vals = {f"건수 {EXPECT['visits']:,}": f"{n:,}", f"장소 {EXPECT['sites']:,}곳": f"{nloc:,}", "겨울 2009~2025 (README)": seasons}
    return df, n, run("visits", hard, df, HARD, vals, key="eventID") + run("visits", soft, df, SOFT, vals, key="eventID")


# ---------------------------------------------------------------- species + Y
def check_species(visits):
    from feat import FIELD
    sp = pd.read_csv(CACHE / "species.csv")
    Y = np.load(CACHE / "Y.npz")["Y"]
    n = len(sp)
    sp = sp.assign(y_sum=Y.sum(0) if Y.shape[1] == len(sp) else np.nan)
    field = [v[0] for v in FIELD.values()]
    missing = [s for s in field if s not in set(sp["species"])]
    hard = pa.DataFrameSchema({
        "species": pa.Column(str, nullable=False, unique=True),
        "events": pa.Column(int, nullable=False, checks=ck(lambda s: s >= 50, "방문 50번 이상 적힌 종")),
        "y_sum": pa.Column(nullable=False),
    }, strict=True, checks=[
        ck(lambda d: len(d) == EXPECT["species"], f"종 {EXPECT['species']}"),
        ck(lambda d: Y.shape == (len(visits), len(d)), "Y 모양 = 방문 수 x 종 수"),
        ck(lambda d: bool(np.isin(np.unique(Y), [0, 1]).all()), "Y 값이 0 또는 1"),
        ck(lambda d: d["y_sum"] == d["events"], "Y 열 합 = 종 표의 방문 수"),
        ck(lambda d: not missing, "들녘 7종이 종 표에 있음"),
    ])
    vals = {f"종 {EXPECT['species']}": f"{n}", "Y 모양 = 방문 수 x 종 수": f"{Y.shape[0]:,} x {Y.shape[1]}",
            "들녘 7종이 종 표에 있음": ", ".join(missing) if missing else "7종 모두"}
    return n, run("species+Y", hard, sp, HARD, vals, key="species")


# ---------------------------------------------------------------- sites
WC = ["wc_forest", "wc_shrub", "wc_grass", "wc_crop", "wc_built", "wc_bare", "wc_wet", "wc_water", "wc_sea"]


def check_sites(visits):
    df = read_parquet(CACHE / "sites.parquet")
    n = len(df)
    vloc = visits.groupby("loc").agg(llat=("llat", "first"), llon=("llon", "first"))
    m = df.merge(vloc, left_on="loc", right_index=True, how="left")
    cols = {"loc": pa.Column(str, nullable=False, unique=True),
            "lat": pa.Column(float, nullable=False, checks=ck(between(*MD_LAT), "위도가 모델 범위")),
            "lon": pa.Column(float, nullable=False, checks=ck(between(*MD_LON), "경도가 모델 범위"))}
    soft_cols = {}
    for w in ("1", "5"):
        for c in WC + ["inv_wet", "inv_any", "valid"]:
            cols[f"{c}_{w}"] = pa.Column(float, nullable=True, checks=ck(between(0, 1), "비율 0~1"))
        for c in ["farm_paddy", "farm_dry", "farm_gh"]:
            cols[f"{c}_{w}"] = pa.Column(float, nullable=False, checks=ck(lambda s: s >= 0, "넓이 비율이 음수 아님"))
            soft_cols[f"{c}_{w}"] = pa.Column(checks=ck(lambda s: s <= 1, "넓이 비율 1 이하"))
    hard_checks = [ck(lambda d: len(d) == EXPECT["sites"], f"건수 {EXPECT['sites']:,}"),
                   ck(lambda d: set(d["loc"]) == set(visits["loc"]), "장소 목록 = 방문표의 장소 목록"),
                   ck(lambda d: (m["lat"] == m["llat"]) & (m["lon"] == m["llon"]), "좌표 = 방문표의 장소 좌표")]
    soft_checks = [ck(lambda d: d[[f"{c}_{w}" for w in ("1", "5") for c in WC + ["inv_wet", "inv_any"]]].notna().all(1), "WorldCover 값이 빈 장소 없음")]
    for w in ("1", "5"):
        hard_checks.append(ck(lambda d, w=w: (d[f"inv_wet_{w}"] <= d[f"inv_any_{w}"] + 1e-12) | d[f"inv_wet_{w}"].isna(), f"습지 지도 안의 풀밭 <= 습지 지도 안 ({w}km)"))
        soft_checks.append(ck(lambda d, w=w: (d[[f"{c}_{w}" for c in WC]].sum(1) - 1).abs().lt(1e-6) | d[f"valid_{w}"].isna(), f"WorldCover 아홉 갈래 합 = 1 ({w}km)"))
        soft_checks.append(ck(lambda d, w=w: d[f"valid_{w}"].isna() | (d[f"valid_{w}"] >= 0.9), f"WorldCover 값이 있는 칸 90% 이상 ({w}km)"))
    hard = pa.DataFrameSchema(cols, strict=True, checks=hard_checks)
    soft = pa.DataFrameSchema(soft_cols, checks=soft_checks)
    vals = {f"건수 {EXPECT['sites']:,}": f"{n:,}"}
    return df, n, run("sites", hard, df, HARD, vals, key="loc") + run("sites", soft, df, SOFT, vals, key="loc")


# ---------------------------------------------------------------- land (모델이 보는 땅 표)
def check_land(sites):
    from feat import LAND, land_table
    L = land_table(sites)
    n = len(L)
    cols, soft_cols, hard_checks, soft_checks = {"loc": pa.Column(str, nullable=False, unique=True)}, {}, [], []
    for w in ("1", "5"):
        for k in LAND:
            cols[f"{k}_{w}"] = pa.Column(float, nullable=False, checks=ck(between(0, 1), "비율 0~1"))
        cols[f"tot_raw_{w}"] = pa.Column(float, nullable=False, checks=ck(lambda s: s >= 0, "합치기 전 합이 음수 아님"))
        soft_cols[f"tot_raw_{w}"] = pa.Column(checks=[ck(lambda s: s > 0, "합치기 전 합이 0보다 큼 (땅 자료가 있음)"),
                                                     ck(lambda s: s <= 1.05, "팜맵과 WorldCover 겹침 5% 이하")])
        hard_checks.append(ck(lambda d, w=w: ((d[[f"{k}_{w}" for k in LAND]].sum(1) - 1).abs() < 1e-6) | (d[f"tot_raw_{w}"] == 0), f"여덟 땅의 합 = 1 ({w}km)"))
    hard = pa.DataFrameSchema(cols, strict=True, checks=hard_checks)
    soft = pa.DataFrameSchema(soft_cols)
    vals = {}
    for w in ("1", "5"):
        t = L[f"tot_raw_{w}"]
        vals_w = f"{w}km 가운데 {t.median():.3f}, 1.05 넘는 곳 {(t > 1.05).sum():,}, 가장 큰 값 {t.max():.3f}"
        vals.setdefault("팜맵과 WorldCover 겹침 5% 이하", "")
        vals["팜맵과 WorldCover 겹침 5% 이하"] += ("; " if vals["팜맵과 WorldCover 겹침 5% 이하"] else "") + vals_w
    return n, run("land (모델 입력)", hard, L, HARD, vals, key="loc") + run("land (모델 입력)", soft, L, SOFT, vals, key="loc")


def main():
    t0 = time.time()
    rows, counts, secs = [], {}, {}

    def step(name, fn, *a):
        t = time.time(); r = fn(*a); secs[name] = round(time.time() - t, 1); return r

    n, r = step("obs_all", check_obs); counts["obs_all"] = n; rows += r
    n, r = step("farm_parcels", check_parcels); counts["farm_parcels"] = n; rows += r
    visits, n, r = step("visits", check_visits); counts["visits"] = n; rows += r
    n, r = step("species+Y", check_species, visits); counts["species+Y"] = n; rows += r
    sites, n, r = step("sites", check_sites, visits); counts["sites"] = n; rows += r
    n, r = step("land (모델 입력)", check_land, sites); counts["land (모델 입력)"] = n; rows += r
    return {"rows": rows, "counts": counts, "secs": secs, "total_s": round(time.time() - t0, 1)}
