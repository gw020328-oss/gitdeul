"""겨울 방문표와 종 표를 만든다 (DuckDB SQL 판, 12월 7일 GD-48).
pandas 로 쓴 예전 03 과 같은 규칙이고, 같은 파일을 낸다 (pipeline/test_sql_equal.py 로 확인).
- 겨울: 11월~2월. 겨울의 이름은 그 겨울이 시작한 해(2024년 11월~2025년 2월이면 2024)
- 방문: eventID 하나. 5종 이상 적은 방문만 쓴다
- 같은 방문에서 안 적힌 종은 없음
- 장소: eBird 장소 번호(locality). 좌표는 그 장소의 첫 기록
SQL 이 거르기, 방문마다 묶기, 종마다 세기를 하고, pandas 는 열의 꼴 맞추기와 0/1 행렬 채우기만 한다.
나오는 것: cache/visits.parquet, cache/Y.npz (방문 x 종, 0/1), cache/species.csv"""
import duckdb, numpy as np, pandas as pd
from pathlib import Path
ROOT = Path(__file__).resolve().parents[2]; C = ROOT / "model/cache"

SQL_OBS = """
-- 1) 쓸 기록: 빈 값 없음, 겨울 달, 모델 범위 안. 큰기러기 두 종은 하나로. 줄 번호(rn)로 원본 차례를 지킴
CREATE TEMP TABLE obs AS
SELECT file_row_number AS rn, eventID, locality, decimalLatitude AS lat, decimalLongitude AS lon, year, month, day,
       CASE WHEN species IN ('Anser fabalis', 'Anser serrirostris') THEN 'Anser fabalis/serrirostris' ELSE species END AS species
FROM read_parquet($path, file_row_number = true)
WHERE eventID IS NOT NULL AND species IS NOT NULL AND decimalLatitude IS NOT NULL AND decimalLongitude IS NOT NULL
  AND year IS NOT NULL AND month IS NOT NULL AND day IS NOT NULL
  AND month IN (11, 12, 1, 2)
  AND decimalLatitude BETWEEN 33.0 AND 38.7 AND decimalLongitude BETWEEN 124.5 AND 131.0;

-- 2) 5종 이상 적은 방문
CREATE TEMP TABLE keep AS
SELECT eventID FROM obs GROUP BY eventID HAVING count(DISTINCT species) >= 5;

-- 3) 방문마다 한 줄. 값은 그 방문의 첫 줄(빈 값이 아닌 것)
CREATE TEMP TABLE v0 AS
SELECT o.eventID,
       arg_min(locality, rn) FILTER (WHERE locality IS NOT NULL) AS loc,
       arg_min(lat, rn) AS lat, arg_min(lon, rn) AS lon,
       arg_min(year, rn) AS year, arg_min(month, rn) AS month, arg_min(day, rn) AS day,
       count(DISTINCT species) AS nsp
FROM obs o SEMI JOIN keep k ON o.eventID = k.eventID
GROUP BY o.eventID;

-- 4) 있을 수 없는 날짜(2월 30일 등)를 빼고, 겨울 이름과 겨울의 며칠째
CREATE TEMP TABLE v1 AS
SELECT *, CAST(CASE WHEN month >= 11 THEN year ELSE year - 1 END AS BIGINT) AS season
FROM (SELECT *, try_strptime(printf('%04d-%02d-%02d', year, month, day), '%Y-%m-%d') AS date FROM v0)
WHERE date IS NOT NULL;

CREATE TEMP TABLE visits AS
WITH v2 AS (
  SELECT *, CAST(date_diff('day', make_date(season, 11, 1), CAST(date AS DATE)) AS BIGINT) AS dw,
         row_number() OVER (ORDER BY eventID) - 1 AS ord
  FROM v1
), lc AS (   -- 장소 좌표는 장소의 첫 방문(방문 번호 차례)의 것
  SELECT loc, arg_min(lat, ord) AS llat, arg_min(lon, ord) AS llon FROM v2 WHERE loc IS NOT NULL GROUP BY loc
)
SELECT v2.eventID, v2.loc, v2.year, v2.month, v2.day, v2.nsp, v2.date, v2.season, v2.dw, v2.dw // 7 AS week,
       lc.llat, lc.llon, row_number() OVER (ORDER BY v2.ord) - 1 AS vi
FROM v2 JOIN lc USING (loc)
ORDER BY v2.ord;

-- 5) 종마다 방문 수, 방문과 종의 짝
CREATE TEMP TABLE sp_count AS
SELECT species, count(DISTINCT o.eventID) AS events
FROM obs o SEMI JOIN visits v ON o.eventID = v.eventID GROUP BY species ORDER BY species;

CREATE TEMP TABLE pairs AS
SELECT DISTINCT v.vi, o.species FROM obs o JOIN visits v ON o.eventID = v.eventID;
"""


def build(obs_path):
    con = duckdb.connect()
    con.execute("SET threads = 4")
    con.execute(SQL_OBS.replace("$path", "'" + str(obs_path).replace("'", "''") + "'"))
    v = con.sql("SELECT * FROM visits").df()
    for c in ["year", "month", "day"]:
        v[c] = v[c].astype("Int16")                     # 예전 판과 같은 꼴 (01 이 Int16 으로 씀)
    v["date"] = v["date"].astype("datetime64[ns]")
    for c in ["eventID", "loc"]:
        v[c] = v[c].astype(object)
    # 종 차례: 예전과 똑같이 pandas 의 sort_values(내림차순)로 정함 (같은 수일 때의 차례까지 같게)
    cnt = con.sql("SELECT species, events FROM sp_count").df().set_index("species")["events"].sort_values(ascending=False)
    sp = cnt[cnt >= 50].index.tolist()
    pr = con.sql("SELECT vi, species FROM pairs").df()
    pr = pr[pr.species.isin(sp)]
    si = pd.Series(np.arange(len(sp)), index=sp)
    Y = np.zeros((len(v), len(sp)), dtype=np.uint8); Y[pr.vi.values, si[pr.species].values] = 1
    return v, Y, pd.DataFrame({"species": sp, "events": cnt[sp].values})


if __name__ == "__main__":
    v, Y, S = build(C / "obs_all.parquet")
    v.to_parquet(C / "visits.parquet", index=False)
    np.savez_compressed(C / "Y.npz", Y=Y); S.to_csv(C / "species.csv", index=False)
    print("방문", len(v), "장소", v["loc"].nunique(), "겨울", v.season.min(), "~", v.season.max(), "종(50회 이상)", len(S))
