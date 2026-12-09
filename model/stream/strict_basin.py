"""GD-32 더 엄한 시험 (2026-12-09)
공간 블록(50km 네모를 무작위로 다섯 묶음)은 이웃 네모가 다른 묶음에 들어가 같은 강줄기를 보고 배울 수 있음.
그래서 강줄기(물길)로 가리는 시험 셋을 더 함.
1 수계 통째로: 한강, 낙동강, 금강, 영산강 하나를 빼고 나머지 셋으로 배워 맞힘. 수계마다 AUC와 합친 AUC
2 중권역 묶음: 중권역 115개를 다섯 묶음에 무작위로(seed 0) 나눠 한 묶음씩 가림. 한 중권역의 지점은 늘 함께 가려짐
3 사는 수계 안에서 중권역 묶음: 어름치는 한강, 감돌고기는 금강 안에서만 2를 함. 한 수계에만 사는 종은 1로 잴 수 없어서
AUC 는 잡힌 줄 10개 넘고 안 잡힌 줄이 있는 곳만 잼
입력은 stream_fish.py 의 A(예전 틀)와 C(내보낸 것, 땅만). 설정과 방향도 같음
쓰는 법: python model/stream/strict_basin.py <정리표 폴더> .
나오는 것: model/stream/results/strict_basin.json"""
import sys, os, json, time
from pathlib import Path
import numpy as np, pandas as pd
from sklearn.ensemble import HistGradientBoostingClassifier
from sklearn.metrics import roc_auc_score
import sklearn
work, ROOT = sys.argv[1], Path(sys.argv[2]); t0 = time.time()
def log(*a): print(*a, flush=True)

# ---------- 자료 (exp14b 와 같게 읽음) ----------
S = pd.read_csv(os.path.join(work, "fish_site_feats.csv"))
F = pd.read_csv(os.path.join(work, "biomon_fish.csv.gz"), dtype=str); F = F[F.zone == "river"]
G = pd.read_csv(os.path.join(work, "biomon_fish_grade.csv.gz"), dtype=str); G = G[G.zone == "river"]
for d in (F, G):
    d["code"] = d.code.str.strip(); d["year"] = d.year.astype(float).astype(int); d["round"] = d["round"].astype(float).astype(int)
F = F[F.kor.fillna("").str.strip() != ""]; F["kor"] = F.kor.str.strip()
U = G[["code", "year", "round", "basin", "midbasin"]].drop_duplicates(["code", "year", "round"])
withfish = F[["code", "year", "round"]].drop_duplicates(); withfish["hasfish"] = 1
U = U.merge(withfish, on=["code", "year", "round"], how="left"); U = U[U.hasfish == 1].drop(columns="hasfish")
U = U.merge(S, on="code", how="inner").reset_index(drop=True)

# 땅 6가지: WorldCover 9가지를 게임 칸에 맞게 묶음. 관목은 자료에 거의 없음(평균 0.000)
LAND = ["숲", "풀밭", "농경지", "건물", "물", "바다"]
GROUP = {"숲": ["숲"], "풀밭": ["풀밭", "관목", "맨땅"], "농경지": ["농경지"], "건물": ["건물"], "물": ["내륙물", "습지"], "바다": ["바다"]}
WU = ["1", "5"]
def land_table(D):
    out = {}
    for w in WU:
        for k, src in GROUP.items(): out[f"{k}_{w}"] = D[[f"{s}_{w}km" for s in src]].sum(axis=1).values
    return pd.DataFrame(out, index=D.index)
LT = land_table(U); U = pd.concat([U, LT], axis=1)
LC9 = [c for c in S.columns if c.endswith(("_1km", "_5km", "_15km"))]
RV = ["r_dist_km", "r_dis_log", "r_ord", "r_upl_log", "r_dist_dn", "r_dist_up", "r_maxdis1km_log"]
L6 = list(LT.columns)
TILE2LAND = {"bankwood": "숲", "farm": "농경지", "village": "건물", "weir": "물"}
TILE2LAND_BANK = dict(TILE2LAND, bank="풀밭")   # 견줌: 둔치를 풀밭으로 셀 때
FEATS = {"A": LC9 + RV + ["round"], "B": L6 + RV + ["round"], "C": L6 + ["round"]}
ROUND_FIXED = 1   # 게임은 봄. 내보낸 모델은 조사 차례를 1(상반기)로 고정
RIVER_FIXED = S[RV].median()   # 보통 냇가: 조사 지점 하천 값의 가운데

SPECIES = [
    # id, 이름, 학명, dirs, 근거
    ("eoreumchi", "어름치", "Hemibarbus mylodon", {"건물": -1, "농경지": -1, "숲": 1, "물": -1},
     "exp14b(예전 어름치 실험)과 같음: 맑은 중상류 자갈 여울, 하천 공사와 개발에 약함(2024 무주남대천 산란탑 연구, 2026 멸종위기종 소개). 물 -1은 고인 물(댐, 보)"),
    ("gamdol", "감돌고기", "Pseudopungtungia nigra", {"물": -1},
     "물 -1: 보와 댐 공사로 물이 고이면 나쁨(species.json 꺼리는 칸 보, https://jinan.grandculture.net/jinan/toc/GC05800006). 마을(건물)은 species.json 에서 짐작이라 안 묶음"),
    ("ssogari", "쏘가리", "Siniperca scherzeri", {}, "species.json 의 좋아하는 칸(깊은 물, 여울)은 땅 지도에 없음. 안 묶음"),
    ("ayu", "은어", "Plecoglossus altivelis", {"물": -1},
     "물 -1: 보가 있으면 오르내리기 어려움(species.json, http://www.grandculture.net/seongju/toc/GC08400258)"),
    ("pirami", "피라미", "Zacco platypus", {}, "여울만 좋아함(땅 지도에 없음). 안 묶음"),
    ("galgyeoni", "참갈겨니", "Zacco koreanus", {}, "물가 숲은 species.json 에서 짐작이라 안 묶음"),
    ("beodeulchi", "버들치", "Rhynchocypris oxycephalus", {}, "물가 숲, 깊은 물 모두 species.json 에서 짐작이라 안 묶음"),
]
A_NAME = {"숲": ["숲"], "풀밭": ["풀밭", "관목", "맨땅"], "농경지": ["농경지"], "건물": ["건물"], "물": ["내륙물"], "바다": ["바다"]}
def cst_for(flist, dirs, setname):
    c = np.zeros(len(flist), dtype=int)
    for k, d in dirs.items():
        if setname == "A":
            for s in A_NAME[k]:
                for t in ("1km", "5km", "15km"): c[flist.index(f"{s}_{t}")] = d
        else:
            for w in WU: c[flist.index(f"{k}_{w}")] = d
    return c

def model(cst=None):
    kw = dict(max_iter=300, learning_rate=0.05, max_leaf_nodes=15, l2_regularization=1.0, random_state=0)
    if cst is not None: kw["monotonic_cst"] = cst
    return HistGradientBoostingClassifier(**kw)



pres = {k: set(map(tuple, v[["code", "year", "round"]].values)) for k, v in F.groupby("kor")}
keys = list(map(tuple, U[["code", "year", "round"]].values))
def Y(sp): s = pres.get(sp, set()); return np.array([k in s for k in keys], dtype=int)

basin = U.basin.values; mid = U.midbasin.values; BAS = ["한강", "낙동강", "금강", "영산강"]
um = np.unique(mid); pm = np.random.default_rng(0).permutation(len(um)); mf = {m: pm[i] % 5 for i, m in enumerate(um)}
mfold = np.array([mf[m] for m in mid])
HOME = {"어름치": "한강", "감돌고기": "금강"}
def auc(y, p): return round(float(roc_auc_score(y, p)), 3) if 10 <= y.sum() < len(y) else None
def grouped(X, y, c, groups, keys, sub):
    p = np.full(len(y), np.nan); per = {}
    for g in keys:
        tr, te = sub & (groups != g), sub & (groups == g)
        if y[tr].sum() < 5 or te.sum() == 0: per[str(g)] = None; continue
        p[te] = model(c).fit(X[tr], y[tr]).decision_function(X[te]); per[str(g)] = auc(y[te], p[te])
    ok = sub & ~np.isnan(p)
    return {"pooled": auc(y[ok], p[ok]), "per_group": per}
spatial_ref = json.load(open(ROOT / "model/stream/results/scores.json"))["species"]
res = {"made": time.strftime("%Y-%m-%d"), "sklearn": sklearn.__version__, "midbasins": int(len(um)),
       "tests": {"basin_out": "수계 하나를 통째로 가리고 나머지 셋으로 배워 맞힘", "midbasin5": "중권역을 다섯 묶음으로(seed 0) 나눠 한 묶음씩 가림",
                 "home_midbasin5": "사는 수계 안에서만 중권역 다섯 묶음"}, "species": {}}
allm = np.ones(len(U), bool)
for gid, kor, sci, dirs, why in SPECIES:
    y = Y(kor); r = {"name": kor, "by_basin_detections": {b: int(y[basin == b].sum()) for b in BAS}}
    for name in ["A", "C"]:
        flist = FEATS[name]; X = U[flist].values.astype(float); c = cst_for(flist, dirs, name)
        o = {"spatial_block": spatial_ref[gid][name]["spatial"]}
        o["basin_out"] = grouped(X, y, c, basin, BAS, allm)
        o["midbasin5"] = grouped(X, y, c, mfold, range(5), allm)
        if kor in HOME: o["home_midbasin5"] = dict(grouped(X, y, c, mfold, range(5), basin == HOME[kor]), basin=HOME[kor])
        r[name] = o; log(kor, name, json.dumps(o, ensure_ascii=False))
    res["species"][gid] = r
json.dump(res, open(ROOT / "model/stream/results/strict_basin.json", "w"), ensure_ascii=False, indent=1)
log("끝")
