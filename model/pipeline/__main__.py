"""깃들 자료 흐름의 첫 층: 자료 검사(tables)와 좌표 검증(proj)을 한 번에 돌리고 결과 표를 남김.

    bash pipeline/run.sh            (model/ 에서. 환경 길을 맞춰 아래를 부름)
    uv run --frozen python -m pipeline [tables|proj]

나오는 것: pipeline/결과/검사_결과.md (한눈에 보는 표), pipeline/결과/검사_결과.json (모든 숫자)
멈춤 수준의 검사가 하나라도 걸리면 끝 값이 1임."""
import datetime as dt
import json
import platform
import sys
import time

from . import proj, tables
from .common import OUT, fmt


def versions():
    import duckdb, numpy, pandas, pandera, pyproj, pyogrio, shapely
    return {"python": platform.python_version(), "pandas": pandas.__version__, "numpy": numpy.__version__,
            "pandera": pandera.__version__, "duckdb": duckdb.__version__, "pyproj": pyproj.__version__,
            "PROJ": pyproj.proj_version_str, "pyogrio": pyogrio.__version__, "shapely": shapely.__version__}


def _m(x):
    return f"{x:.6f}" if x < 1 else f"{x:,.2f}"


def write_md(res):
    L = [f"# 자료 검사와 좌표 검증 결과", "",
         f"돌린 때 {res['돌린때']}. 걸린 시간 {res['초']}초. 명령 `bash pipeline/run.sh`.",
         "판: " + ", ".join(f"{k} {v}" for k, v in res["판"].items()), ""]
    if "자료검사" in res:
        T = res["자료검사"]; rows = T["rows"]
        L += ["## 자료 검사", "",
              "| 표 | 건수 | 검사 | 멈춤 걸림 | 알림 걸림 | 초 |", "|---|---|---|---|---|---|"]
        for t, n in T["counts"].items():
            rs = [r for r in rows if r["표"] == t]
            h = sum(1 for r in rs if r["수준"] == "멈춤" and r["걸린수"])
            s = sum(1 for r in rs if r["수준"] == "알림" and r["걸린수"])
            L.append(f"| {t} | {fmt(n)} | {len(rs)} | {h} | {s} | {T['secs'].get(t, '')} |")
        bad = [r for r in rows if r["걸린수"]]
        L += ["", "걸린 것" if bad else "걸린 것 없음", ""]
        if bad:
            L += ["| 표 | 열 | 검사 | 수준 | 걸린 수 | 실제 값 | 예 |", "|---|---|---|---|---|---|---|"]
            for r in sorted(bad, key=lambda r: (r["수준"] != "멈춤", r["표"])):
                ex = ", ".join(str(e) for e in r["예"][:3])
                L.append(f"| {r['표']} | {r['열']} | {r['검사']} | {r['수준']} | {fmt(r['걸린수'])} | {r['값']} | {ex} |")
        L += ["", "<details><summary>모든 검사 (" + str(len(rows)) + "개)</summary>", "",
              "| 표 | 열 | 검사 | 수준 | 걸린 수 | 실제 값 |", "|---|---|---|---|---|---|"]
        for r in rows:
            L.append(f"| {r['표']} | {r['열']} | {r['검사']} | {r['수준']} | {fmt(r['걸린수'])} | {r['값']} |")
        L += ["", "</details>", ""]
    if "좌표검증" in res:
        P = res["좌표검증"]["변환"]
        L += ["## 좌표 변환 검증 (geo.py 의 to_tm 대 pyproj)", "",
              "| 좌표계 | 점 묶음 | 점 | 가운데 m | 99% m | 가장 큰 m | 가장 큰 곳 (위도, 경도, 중앙 경선에서 도) |", "|---|---|---|---|---|---|---|"]
        for e, v in P["좌표계"].items():
            for nm, s in v["묶음"].items():
                g = s["가장큰_곳"]
                L.append(f"| {e} | {nm} | {fmt(s['점'])} | {_m(s['가운데_m'])} | {_m(s['99%_m'])} | {_m(s['가장큰_m'])} | {g['위도']}, {g['경도']}, {g['중앙 경선에서 도']} |")
        L += ["", "중앙 경선에서 떨어진 만큼 가장 큰 어긋남(m, 고른 점 5만)", "", "| 좌표계 | " + " | ".join(next(iter(P["좌표계"].values()))["묶음"]["고른 점 5만"]["중앙경선에서_떨어진_만큼_가장큰_m"]) + " |"]
        L.append("|---" * (1 + len(next(iter(P["좌표계"].values()))["묶음"]["고른 점 5만"]["중앙경선에서_떨어진_만큼_가장큰_m"])) + "|")
        for e, v in P["좌표계"].items():
            b = v["묶음"]["고른 점 5만"]["중앙경선에서_떨어진_만큼_가장큰_m"]
            L.append(f"| {e} | " + " | ".join(_m(x) for x in b.values()) + " |")
        L += ["", "| 격자 | 장소 | 칸이 바뀐 장소 |", "|---|---|---|"]
        for nm, s in P["격자칸"].items():
            L.append(f"| {nm} | {fmt(s['장소'])} | {fmt(s['칸이 바뀐 장소'])} |")
        L += ["", "pyproj 가 고른 변환: " + "; ".join(f"{e} = {v['pyproj 가 고른 변환']}" for e, v in P["좌표계"].items()), ""]
        W = res["좌표검증"].get("습지 읽개", {})
        L += ["## 덤: 내륙습지 SHP 읽개 (geo.py 대 pyogrio)", ""]
        if "오류" in W:
            L.append(f"돌지 않음: {W['오류']}")
        else:
            L += ["| 무엇 | geo.py | pyogrio |", "|---|---|---|",
                  f"| 도형 수 | {W['도형_geo']:,} | {W['행_pyogrio']:,} |",
                  f"| 넓이 합 km² | {W['넓이합_km2_geo']} | {W['넓이합_km2_pyogrio']} |",
                  "", f"넓이 상대 차 가장 큰 값 {W['넓이_상대차_가장큰']:.2e}. 중심 차 가운데 {_m(W['중심_차_가운데_m'])}m, 가장 큰 {_m(W['중심_차_가장큰_m'])}m. "
                  f"좌표계(pyogrio 가 .prj 에서 읽음) EPSG:{W['좌표계_pyogrio']}. DBF 위도 열이 같음: {W['DBF 위도 열이 같음']}."]
        L.append("")
    return "\n".join(L)


def main(argv):
    what = argv[1:] or ["tables", "proj"]
    t0 = time.time()
    res = {"돌린때": dt.datetime.now().strftime("%Y-%m-%d %H:%M"), "판": versions()}
    if "tables" in what:
        print("자료 검사...", flush=True)
        res["자료검사"] = tables.main()
    if "proj" in what:
        print("좌표 검증...", flush=True)
        res["좌표검증"] = proj.main()
    res["초"] = round(time.time() - t0, 1)
    OUT.mkdir(parents=True, exist_ok=True)
    (OUT / "검사_결과.json").write_text(json.dumps(res, ensure_ascii=False, indent=1, default=str), encoding="utf-8")
    md = write_md(res)
    (OUT / "검사_결과.md").write_text(md, encoding="utf-8")
    print(md)
    hard = [r for r in res.get("자료검사", {}).get("rows", []) if r["수준"] == "멈춤" and r["걸린수"]]
    if hard:
        print(f"\n멈춤 수준 검사 {len(hard)}개가 걸림", file=sys.stderr)
        return 1
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv))
