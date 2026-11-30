"""실제 내륙 지점 400곳의 판(반지름 1km)을 37칸으로 옮긴다. 설명 점검(connect/explain_check.js)에 쓴다.
땅 비율 x 37 을 가장 큰 나머지 순으로 반올림한다. 습지는 습지 칸, 마른 들은 풀밭 칸, 건물은 집 칸으로 둔다."""
import json, numpy as np
from feat import *
_, _, _, L = load(); L = L[(L["바다_1"] < 0.02) & L[cols(["1"])].notna().all(1)].reset_index(drop=True)
rng = np.random.default_rng(3); idx = rng.choice(len(L), 400, replace=False)
T = {"논": "paddy", "마른들": "grass", "숲": "wood", "물": "water", "습지": "marsh", "건물": "house", "시설": "greenhouse"}
out = []
for i in idx:
    sh = np.array([L.loc[i, f"{k}_1"] for k in T]); sh = sh / sh.sum(); raw = sh * 37; c = np.floor(raw).astype(int)
    for j in np.argsort(-(raw - c))[: 37 - c.sum()]: c[j] += 1
    out.append({"loc": L.loc[i, "loc"], "lat": round(float(L.loc[i, "lat"]), 3), "lon": round(float(L.loc[i, "lon"]), 3), **{T[k]: int(x) for k, x in zip(T, c)}})
json.dump(out, open(ROOT / "model/results/site_boards.json", "w"), ensure_ascii=False)
print(len(out), "판")
