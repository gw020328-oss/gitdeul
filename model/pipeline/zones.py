"""여름 숲과 가을 바닷가의 모델용 표 검사 (GD-48, 옛 GD-60 의 표 몫). 들녘 검사(tables.py)와 같은 틀, 같은 두 수준.

    python -m pipeline.zones forest     숲:    forest/cache 의 records, events, Y, species
    python -m pipeline.zones coast      바닷가: coast/cache 의 갯벌(flat_*)과 물새(bird_*)

들녘 검사(python -m pipeline)와 따로 둔 까닭: 들녘 검사의 결과 JSON 이 들녘 학생 단계의 문(deps)이라,
같은 파일에 숲과 바닷가를 섞으면 숲 자료만 바뀌어도 들녘 모델이 다시 돎.
나오는 것: pipeline/결과/검사_숲.md, .json / 검사_바닷가.md, .json. 멈춤이 걸리면 끝 값 1

검사 (구역마다 같은 네 가지를 먼저)
- 건수: 지금 표를 만든 때의 수와 같은가 (멈춤). 바뀌면 일부러 바꾼 것인지 사람이 봐야 함
- 좌표 범위: 한국 안(위도 33~39, 경도 124~132)인가 (멈춤)
- 빠진 값: 열쇠와 좌표, 날짜에 빈 값이 없는가 (멈춤)
- 한 조사에 같은 종이 두 번: 표에는 없어야 함(멈춤). 원본에 몇 줄 있었는지는 알림으로 셈
그리고 정답 행렬 Y 가 조사표, 종 표와 맞는가, 좌표 변환(geo.to_tm)이 pyproj 와 같은 1km 칸을 주는가"""
import datetime as dt
import json
import sys
import time

import numpy as np
import pandas as pd
import pandera.pandas as pa

from .common import MODEL, OUT, fmt
from .tables import HARD, SOFT, between, ck, run

KR_LAT, KR_LON = (33.0, 39.0), (124.0, 132.0)
FC = MODEL / "forest" / "cache"
CC = MODEL / "coast" / "cache"

# 지금 표를 만든 때의 수 (12월 7일). 숲은 12월 6일 손으로 돌린 표와 같음
EXPECT = {"forest_records": 1_060_850, "forest_events": 22_494, "forest_species": 205,
          "flat_visits": 3_376, "flat_species": 216, "bird_visits": 776, "bird_species": 67}


def cell_check(lat, lon, cx, cy, size=1000.0):
    """geo.to_tm 로 붙인 1km 칸을 pyproj 로 다시 셈: 어긋남(m)과 칸이 바뀐 점의 수"""
    from pyproj import Transformer
    from geo import to_tm
    t = Transformer.from_crs(4326, 5179, always_xy=True)
    px, py = t.transform(np.asarray(lon, float), np.asarray(lat, float))
    gx, gy = to_tm(np.asarray(lat, float), np.asarray(lon, float), 5179)
    d = np.hypot(px - gx, py - gy)
    moved = (np.floor(px / size) != np.asarray(cx)) | (np.floor(py / size) != np.asarray(cy))
    return {"점": int(len(d)), "가운데_mm": round(float(np.median(d)) * 1000, 3), "가장큰_mm": round(float(d.max()) * 1000, 3),
            "칸이_바뀐_점": int(moved.sum())}


def y_checks(Y, nrows, sp, key, mask=None):
    """정답 행렬이 조사표와 종 표에 맞는가 (표 전체 검사들)"""
    out = [
        ck(lambda d: Y.shape == (nrows, len(d)), "Y 모양 = 조사 수 x 종 수"),
        ck(lambda d: bool(np.isin(np.unique(Y), [0, 1]).all()), "Y 값이 0 또는 1"),
        ck(lambda d: pd.Series(Y.sum(0), index=d.index) == d["events"], "Y 열 합 = 종 표의 조사 수"),
        ck(lambda d: d["events"] >= 20, "조사 20번 이상 나온 종"),
    ]
    if mask is not None:
        out.append(ck(lambda d: not bool((Y.astype(bool) & ~mask).any()), "Y 가 1 인 칸은 가림(M)이 참"))
    return out


# ---------------------------------------------------------------- 숲
def forest():
    rows, counts, extra = [], {}, {}
    R = pd.read_parquet(FC / "records.parquet")
    ev = pd.read_parquet(FC / "events.parquet")
    z = np.load(FC / "Y.npz"); Y, M = z["Y"], z["M"]
    sp = pd.read_csv(FC / "species.csv")
    counts.update({"숲 records (기록)": len(R), "숲 events (조사)": len(ev), "숲 species+Y (종)": len(sp)})

    # 기록: 02 가 거른 뒤의 모든 기록 (새는 4~8월만 조사로 씀)
    U = R[((R.grp == "bird") & R.month.between(4, 8)) | (R.grp == "mammal")]
    dup_rec = int(U.duplicated(["src", "grp", "cx", "cy", "year", "sp"]).sum())
    hard = pa.DataFrameSchema({
        "src": pa.Column(str, nullable=False, checks=ck(lambda s: s.isin(["nes5", "nes4", "knps"]), "출처가 nes5, nes4, knps")),
        "grp": pa.Column(str, nullable=False, checks=ck(lambda s: s.isin(["bird", "mammal"]), "무리가 bird, mammal")),
        "sp": pa.Column(str, nullable=False),
        "lat": pa.Column(float, nullable=False, checks=ck(between(*KR_LAT), "위도 33~39")),
        "lon": pa.Column(float, nullable=False, checks=ck(between(*KR_LON), "경도 124~132")),
        "date": pa.Column("datetime64[ns]", nullable=False),
        "year": pa.Column(int, nullable=False, checks=ck(between(2002, 2024), "해 2002~2024")),
        "cx": pa.Column(int, nullable=False), "cy": pa.Column(int, nullable=False),
    }, checks=[ck(lambda d: len(d) == EXPECT["forest_records"], f"건수 {EXPECT['forest_records']:,}")])
    soft = pa.DataFrameSchema(checks=[ck(lambda d: dup_rec == 0, "한 조사(출처, 무리, 칸, 해)에 같은 종 기록이 여러 줄")])
    vals = {f"건수 {EXPECT['forest_records']:,}": f"{len(R):,}", "한 조사(출처, 무리, 칸, 해)에 같은 종 기록이 여러 줄": f"{dup_rec:,}줄 (02 가 한 번으로 셈)"}
    rows += run("숲 records", hard, R, HARD, vals)
    for r in run("숲 records", soft, R.head(1), SOFT, vals):   # 원본의 성질을 세는 알림: 걸린 수 칸에 줄 수
        if r["걸린수"]:
            r["걸린수"], r["예"] = dup_rec, []
        rows.append(r)

    # 조사표
    per = U.merge(ev[["src", "grp", "cx", "cy", "year", "ei"]], on=["src", "grp", "cx", "cy", "year"])
    nsp_rec = per.groupby("ei")["sp"].nunique().reindex(ev["ei"]).fillna(0).astype(int).values
    hard = pa.DataFrameSchema({
        "src": pa.Column(str, nullable=False), "grp": pa.Column(str, nullable=False),
        "cx": pa.Column(int, nullable=False), "cy": pa.Column(int, nullable=False),
        "year": pa.Column(int, nullable=False, checks=ck(between(2002, 2024), "해 2002~2024")),
        "nsp": pa.Column(int, nullable=False), "nrec": pa.Column(int, nullable=False),
        "doy": pa.Column(float, nullable=False, checks=ck(between(1, 366), "해의 며칠째 1~366")),
        "ei": pa.Column(int, nullable=False, unique=True),
    }, strict=True, checks=[
        ck(lambda d: len(d) == EXPECT["forest_events"], f"건수 {EXPECT['forest_events']:,}"),
        ck(lambda d: ~d.duplicated(["src", "grp", "cx", "cy", "year"]), "한 조사(출처, 무리, 칸, 해)가 한 줄"),
        ck(lambda d: d["ei"] == pd.Series(np.arange(len(d)), index=d.index), "ei 가 0부터 차례"),
        ck(lambda d: pd.Series(np.where(d["grp"] == "bird", d["nsp"] >= 5, d["nsp"] >= 2), index=d.index), "새 5종, 포유류 2종 이상"),
        ck(lambda d: d["nsp"] == pd.Series(nsp_rec, index=d.index), "nsp = 기록에서 센 종 수"),
        ck(lambda d: pd.Series(Y.sum(1), index=d.index) <= d["nsp"], "Y 줄 합 <= nsp (드문 종은 Y 에 없음)"),
    ])
    rows += run("숲 events", hard, ev, HARD, {f"건수 {EXPECT['forest_events']:,}": f"{len(ev):,}"}, key="ei")

    # 종과 Y
    hard = pa.DataFrameSchema({
        "grp": pa.Column(str, nullable=False), "sp": pa.Column(str, nullable=False), "events": pa.Column(int, nullable=False),
    }, strict=True, checks=[ck(lambda d: len(d) == EXPECT["forest_species"], f"종 {EXPECT['forest_species']}"),
                            ck(lambda d: ~d.duplicated(["grp", "sp"]), "무리 안에서 종 이름이 한 번")] + y_checks(Y, len(ev), sp, "sp", M))
    rows += run("숲 species+Y", hard, sp, HARD, {f"종 {EXPECT['forest_species']}": str(len(sp)), "Y 모양 = 조사 수 x 종 수": f"{Y.shape[0]:,} x {Y.shape[1]}"}, key="sp")

    # 좌표: 1km 칸을 pyproj 로 다시 셈 (기록 전부)
    t = time.time(); extra["1km 칸 (geo.to_tm 대 pyproj, 기록 전부)"] = cell_check(R.lat.values, R.lon.values, R.cx.values, R.cy.values); extra["1km 칸 (geo.to_tm 대 pyproj, 기록 전부)"]["초"] = round(time.time() - t, 1)
    # 4차 조류: GDB 도형 좌표(EPSG:5186)와 LAT/LNG 열이 같은 곳을 가리키는가
    b = pd.read_parquet(FC / "rec_nes34_bird.parquet")
    b4 = b[b.src == "nes4"]
    geom_ok = b4.X.between(0, 1_000_000) & b4.Y.between(0, 1_000_000)
    ll_ok = b4.lat.between(*KR_LAT) & b4.lon.between(*KR_LON)
    both = b4[geom_ok & ll_ok]
    from pyproj import Transformer
    gx, gy = Transformer.from_crs(4326, 5186, always_xy=True).transform(both.lon.values, both.lat.values)
    d = np.hypot(gx - both.X.values, gy - both.Y.values)
    extra["4차 조류: LAT/LNG 열 대 GDB 도형(EPSG:5186)"] = {
        "4차 기록": int(len(b4)), "둘 다 있음": int(len(both)), "가운데_m": round(float(np.median(d)), 2), "99%_m": round(float(np.quantile(d, 0.99)), 1),
        "가장큰_m": round(float(d.max()), 1), "1km 넘게 어긋남": int((d > 1000).sum()),
        "위경도는 없고 도형만 있음 (지금 표에서 빠짐)": int((geom_ok & ~ll_ok).sum()), "위경도만 있음": int((~geom_ok & ll_ok).sum()),
        "둘 다 없음": int((~geom_ok & ~ll_ok).sum())}
    return rows, counts, extra


# ---------------------------------------------------------------- 바닷가
def coast():
    rows, counts, extra = [], {}, {}
    for name, lab, min_sp in [("flat", "갯벌", 1), ("bird", "물새", 5)]:
        v = pd.read_parquet(CC / f"{name}_visits.parquet")
        rec = pd.read_parquet(CC / f"{name}_records.parquet")
        Y = np.load(CC / f"{name}_Y.npz")["Y"]
        sp = pd.read_csv(CC / f"{name}_species.csv")
        lg = json.loads((CC / f"{name}_log.json").read_text(encoding="utf-8"))
        counts.update({f"{lab} visits (조사)": len(v), f"{lab} records (조사 x 종)": len(rec), f"{lab} species+Y (종)": len(sp)})
        key = ["yr", "line", "sta", "date"] if name == "flat" else ["line", "date"]
        cols = {
            "vi": pa.Column(int, nullable=False, unique=True),
            "line": pa.Column(str, nullable=False),
            "date": pa.Column("datetime64[ns]", nullable=False, checks=ck(lambda s: s.dt.year.between(2015, 2023), "해 2015~2023")),
            "month": pa.Column(int, nullable=False, checks=ck(between(1, 12), "달 1~12")),
            "lat": pa.Column(float, nullable=False, checks=ck(between(*KR_LAT), "위도 33~39")),
            "lon": pa.Column(float, nullable=False, checks=ck(between(*KR_LON), "경도 124~132")),
            "coord_src": pa.Column(str, nullable=False),
            "cx": pa.Column(int, nullable=False), "cy": pa.Column(int, nullable=False),
            "nsp": pa.Column(int, nullable=False, checks=ck(lambda s, m=min_sp: s >= m, f"적힌 종 {min_sp} 이상")),
        }
        if name == "flat":
            cols["sta"] = pa.Column(str, nullable=False)
            cols["level"] = pa.Column(nullable=False, checks=ck(lambda s: s.isin([1, 2, 3]), "조간대 높이 1, 2, 3"))
        ek = f"{name}_visits"
        hard = pa.DataFrameSchema(cols, checks=[
            ck(lambda d, e=ek: len(d) == EXPECT[e], f"건수 {EXPECT[ek]:,}"),
            ck(lambda d, k=key: ~d.duplicated(k), "한 조사(" + ", ".join(key) + ")가 한 줄"),
            ck(lambda d: d["vi"] == pd.Series(np.arange(len(d)), index=d.index), "vi 가 0부터 차례"),
            ck(lambda d, r=rec: d["nsp"] == r.groupby("vi").size().reindex(d["vi"]).fillna(0).astype(int).values, "nsp = 기록에서 센 종 수"),
            ck(lambda d, Y=Y: pd.Series(Y.sum(1), index=d.index) <= d["nsp"], "Y 줄 합 <= nsp"),
        ])
        vals = {f"건수 {EXPECT[ek]:,}": f"{len(v):,}"}
        rows += run(f"{lab} visits", hard, v, HARD, vals, key="vi")

        hard = pa.DataFrameSchema({"vi": pa.Column(int, nullable=False), "sp": pa.Column(str, nullable=False)}, checks=[
            ck(lambda d: ~d.duplicated(["vi", "sp"]), "한 조사에 같은 종이 한 줄"),
            ck(lambda d, v=v: d["vi"].isin(v["vi"]), "기록의 조사가 조사표에 있음"),
        ])
        rows += run(f"{lab} records", hard, rec, HARD, {}, key="sp")
        dup = lg.get("같은_조사에_같은_종_여러_줄(묶음)", 0)
        soft_names = {"원본에서 한 조사에 같은 종이 여러 줄 (표에서 한 줄로 묶음)": dup}
        if name == "flat":
            soft_names["학명이 둘 이상인 종 (국명으로 합침)"] = lg.get("학명이_둘_이상인_종(국명으로_합침)", 0)
            soft_names["종까지 안 간 줄 (뺌)"] = lg.get("종까지_안_간_줄(뺌)", 0)
            soft_names["그 해의 지점 좌표가 없어 다른 해나 퇴적 표에서 가져온 조사"] = int((v["coord_src"] != "저서생물").sum())
        else:
            soft_names["좌표 오타로 보고 바로잡은 지점 줄"] = len(lg.get("좌표_오타로_보고_바로잡은_지점줄", []))
            soft_names["5종 아래라 뺀 조사"] = lg.get("5종_아래라_뺀_조사", 0)
        soft = pa.DataFrameSchema(checks=[ck(lambda d, n=n: n == 0, k) for k, n in soft_names.items()])
        # 알림은 원본의 성질을 세는 것이라 표 한 줄로만 셈. 걸린 수 칸에 그 수를 넣음
        for r in run(f"{lab} 원본", soft, v.head(1), SOFT, {k: f"{n:,}" for k, n in soft_names.items()}):
            if r["걸린수"]:
                r["걸린수"], r["예"] = soft_names[r["검사"]], []
            rows.append(r)

        hard = pa.DataFrameSchema({"sp": pa.Column(str, nullable=False, unique=True), "events": pa.Column(int, nullable=False)},
                                  checks=[ck(lambda d, e=f"{name}_species": len(d) == EXPECT[e], f"종 {EXPECT[f'{name}_species']}")] + y_checks(Y, len(v), sp, "sp"))
        rows += run(f"{lab} species+Y", hard, sp, HARD, {f"종 {EXPECT[f'{name}_species']}": str(len(sp)), "Y 모양 = 조사 수 x 종 수": f"{Y.shape[0]:,} x {Y.shape[1]}"}, key="sp")
        c = cell_check(v.lat.values, v.lon.values, v.cx.values, v.cy.values)
        gx_ok = float(np.abs(v.x.values - __import__("geo").to_tm(v.lat.values, v.lon.values, 5179)[0]).max())
        c["표의 x 와 다시 센 x 의 차_m"] = round(gx_ok, 6)
        extra[f"{lab}: 1km 칸 (geo.to_tm 대 pyproj)"] = c
        extra[f"{lab}: 만든 때의 기록"] = {k: lg[k] for k in lg if k not in ("좌표_오타로_보고_바로잡은_지점줄", "뺀_이름_예")}
        if name == "bird":
            extra["물새: 좌표 오타로 보고 바로잡은 지점 줄"] = lg.get("좌표_오타로_보고_바로잡은_지점줄", [])
    return rows, counts, extra


def write_md(title, res):
    T = res
    L = [f"# {title}", "", f"돌린 때 {T['돌린때']}. 걸린 시간 {T['초']}초. 명령 `python -m pipeline.zones {T['구역']}`.", "",
         "| 표 | 건수 | 검사 | 멈춤 걸림 | 알림 걸림 |", "|---|---|---|---|---|"]
    rows = T["rows"]
    for t, n in T["counts"].items():
        rs = [r for r in rows if r["표"] == t.split(" (")[0]]
        h = sum(1 for r in rs if r["수준"] == HARD and r["걸린수"]); s = sum(1 for r in rs if r["수준"] == SOFT and r["걸린수"])
        L.append(f"| {t} | {fmt(n)} | {len(rs)} | {h} | {s} |")
    others = sorted({r["표"] for r in rows} - {t.split(" (")[0] for t in T["counts"]})
    for t in others:
        rs = [r for r in rows if r["표"] == t]
        L.append(f"| {t} | | {len(rs)} | {sum(1 for r in rs if r['수준'] == HARD and r['걸린수'])} | {sum(1 for r in rs if r['수준'] == SOFT and r['걸린수'])} |")
    bad = [r for r in rows if r["걸린수"]]
    L += ["", "걸린 것" if bad else "걸린 것 없음", ""]
    if bad:
        L += ["| 표 | 열 | 검사 | 수준 | 걸린 수 | 실제 값 | 예 |", "|---|---|---|---|---|---|---|"]
        for r in sorted(bad, key=lambda r: (r["수준"] != HARD, r["표"])):
            L.append(f"| {r['표']} | {r['열']} | {r['검사']} | {r['수준']} | {fmt(r['걸린수'])} | {r['값']} | {', '.join(str(e) for e in r['예'][:3])} |")
    L += ["", "## 좌표와 만든 때의 기록", ""]
    for k, v in T["덤"].items():
        L.append(f"- {k}: " + (json.dumps(v, ensure_ascii=False, default=str) if not isinstance(v, list) else f"{len(v)}줄 " + json.dumps(v, ensure_ascii=False, default=str)))
    L += ["", f"<details><summary>모든 검사 ({len(rows)}개)</summary>", "", "| 표 | 열 | 검사 | 수준 | 걸린 수 | 실제 값 |", "|---|---|---|---|---|---|"]
    L += [f"| {r['표']} | {r['열']} | {r['검사']} | {r['수준']} | {fmt(r['걸린수'])} | {r['값']} |" for r in rows]
    L += ["", "</details>", ""]
    return "\n".join(L)


def main(what):
    t0 = time.time()
    fn, title, stem = {"forest": (forest, "여름 숲 모델용 표 검사", "숲"), "coast": (coast, "가을 바닷가 모델용 표 검사", "바닷가")}[what]
    rows, counts, extra = fn()
    res = {"구역": what, "돌린때": dt.datetime.now().strftime("%Y-%m-%d %H:%M"), "초": round(time.time() - t0, 1), "counts": counts, "rows": rows, "덤": extra}
    OUT.mkdir(parents=True, exist_ok=True)
    (OUT / f"검사_{stem}.json").write_text(json.dumps(res, ensure_ascii=False, indent=1, default=str), encoding="utf-8")
    md = write_md(title, res)
    (OUT / f"검사_{stem}.md").write_text(md, encoding="utf-8")
    print(md)
    hard = [r for r in rows if r["수준"] == HARD and r["걸린수"]]
    if hard:
        print(f"\n멈춤 수준 검사 {len(hard)}개가 걸림", file=sys.stderr)
        return 1
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1]))
