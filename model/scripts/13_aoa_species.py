"""아직 모름을 종마다, 두 단계로 (12월 1일).
- 종마다 학생에게 중요한 땅에 무게를 둔 거리(Meyer와 Pebesma 2021). 판(1km)과 둘레(5km)를 따로 재고 큰 쪽을 씀 (landscape: 판이 두 창 모두)
- 문턱 T: 지역을 가린 교차검증에서 사분위수 범위의 1.5배 (예전과 같은 방법). 거리/T 를 r 이라 함
- r <= 1 범위 안, 1 < r <= H 덜 확실(단계는 보여 줌), r > H 아직 모름
- 근거: 가린 지역의 방문을 r 구간으로 나눠 땅만으로 잰 점수(AUC)를 다시 잼
- 판 모음: 플레이어가 흔히 만들 판에서 모름 비율을 전(판 전체 하나의 거리)과 후로 셈
읽는 것: cache/student_06b.json (06b 가 쓴 것. aoa, aoa5 가 들어 있음)
나오는 것: results/aoa_species.json, cache/aoaSp.json (13b 가 학생 JSON 에 넣음)"""
import json, pickle, itertools, numpy as np, pandas as pd
from scipy.spatial import cKDTree
from sklearn.metrics import roc_auc_score
from feat import *
P = pickle.load(open(C / "students.pkl", "rb")); ST = P["students"]
v, Y, SP, L = load(); fold = blocks(v.lat.values, v.lon.values); n = len(v)
M = json.load(open(C / "student_06b.json")); se = np.array(M["stdEffort"])
LC = cols(["1", "5"]); Ls = L[L[LC].notna().all(1)].reset_index(drop=True); XS = np.c_[Ls[LC].values, np.tile(se, (len(Ls), 1))]
lf = pd.Series(fold, index=v["loc"].values); lf = lf[~lf.index.duplicated()]; sfold = lf.reindex(Ls["loc"].values).fillna(-1).astype(int).values
SV = np.load(C / "student_oof.npz", allow_pickle=True)
R = {w: Ls[cols([w])].values for w in ["1", "5"]}; MU = {w: R[w].mean(0) for w in R}; SD = {w: R[w].std(0) + 1e-9 for w in R}
Z = {w: (R[w] - MU[w]) / SD[w] for w in R}
sub = np.random.default_rng(1).choice(len(Ls), 3000, replace=False)
res = {"species": {}}; EX = {"cols": LAND, "mu1": np.round(MU["1"], 5).tolist(), "sd1": np.round(SD["1"], 5).tolist(), "mu5": np.round(MU["5"], 5).tolist(), "sd5": np.round(SD["5"], 5).tolist(),
                             "ref1": np.round(Z["1"][sub], 4).tolist(), "ref5": np.round(Z["5"][sub], 4).tolist(), "species": {}}
auc = lambda y, p: round(float(roc_auc_score(y, p)), 3) if 0 < y.sum() < len(y) else None
BINS = [(0, 1), (1, 2), (2, 3), (3, 99)]
RATIO = {}
for gid in FIELD:
    rng = np.random.default_rng(0); b0 = ST[gid].predict(XS); spx = {}
    for w in ["1", "5"]:
        idx = [LC.index(c) for c in cols([w])]; imp = np.zeros(len(idx))
        for j, i in enumerate(idx):
            Zp = XS.copy(); Zp[:, i] = rng.permutation(Zp[:, i]); imp[j] = np.abs(ST[gid].predict(Zp) - b0).mean()
        wv = imp / imp.sum(); Zw = Z[w] * wv; Zs = Zw[sub]; fs = sfold[sub]
        dbar = float(np.mean([np.sqrt(((Zs[i] - Zs) ** 2).sum(1)).sum() / (len(Zs) - 1) for i in range(0, len(Zs), 7)]))
        di = np.zeros(len(Zs))
        for k in range(5): a, b = fs != k, fs == k; di[b] = cKDTree(Zs[a]).query(Zs[b])[0] / dbar
        q1, q3 = np.quantile(di, [.25, .75]); T = float(q3 + 1.5 * (q3 - q1))
        ds = np.zeros(len(Ls))   # 모든 장소: 그 지역을 뺀 기준점까지의 거리
        for k in range(5): a, b = (sfold != k), (sfold == k); ds[b] = cKDTree(Zw[a]).query(Zw[b])[0] / dbar
        spx[w] = dict(w=wv, dbar=dbar, T=T, r=ds / T)
    r = np.maximum(spx["1"]["r"], spx["5"]["r"]); RATIO[gid] = spx
    rv = pd.Series(r, index=Ls["loc"].values).reindex(v["loc"].values).values; y = Y[:, SP.index(FIELD[gid][0])]; s = SV[gid]
    rb = {}
    for lo, hi in BINS:
        m = (rv > lo) & (rv <= hi); rb[f"{lo}~{hi if hi < 99 else ''}"] = {"방문_비율": round(float(m.mean()), 3), "기록": int(y[m].sum()), "AUC": auc(y[m], s[m])}
    res["species"][FIELD[gid][1]] = {"importance_1km": dict(zip(LAND, np.round(spx["1"]["w"], 3).tolist())), "구간": rb}
    EX["species"][gid] = {k: {"w": np.round(spx[k]["w"], 5).tolist(), "dbar": round(spx[k]["dbar"], 5), "T": round(spx[k]["T"], 4)} for k in ["1", "5"]}
    print(FIELD[gid][1], json.dumps(rb, ensure_ascii=False), flush=True)

# ---------- 판 모음 ----------
LI = {k: i for i, k in enumerate(LAND)}
def shares(b):
    s = np.zeros(8)
    for t, c in b.items(): s[LI[TILE2LAND[t]]] += c
    return s / s.sum()
def r_species(gid, sh):
    out = 0
    for w in ["1", "5"]:
        e = EX["species"][gid][w]; z = (sh - MU[w]) / SD[w] * np.array(e["w"]); ref = np.array(EX["ref" + w]) * np.array(e["w"])
        out = max(out, np.sqrt(((ref - z) ** 2).sum(1)).min() / e["dbar"] / e["T"])
    return out
def r_global(sh):   # 전: 지금 쓰는 판 전체 하나의 거리 (landscape)
    d = 0
    for key in ["aoa", "aoa5"]:
        A = M[key]; z = (sh - np.array(A["mu"])) / np.array(A["sd"]) * np.array(A["w"]); d = max(d, np.sqrt(((np.array(A["ref"]) - z) ** 2).sum(1)).min() / A["dbar"] / A["threshold"])
    return d
STARTS = {"새 처음 땅": {"paddy": 14, "grass": 15, "wood": 7, "house": 1}, "예전 처음 땅": {"paddy": 4, "grass": 29, "wood": 2, "marsh": 1, "house": 1}}
boards = []
for nm, st in STARTS.items():
    for mm, ww, rr, pp, ff in itertools.product(range(0, 5), range(0, 7), range(0, 3), [0, 4, 8], [-2, 0, 2]):
        if mm + ww + rr > 8: continue
        b = {k: 0 for k in ["paddy", "grass", "wood", "marsh", "water", "reedbed", "house"]}; b.update(st)
        b["marsh"] += mm; b["water"] += ww; b["reedbed"] += rr; b["paddy"] += pp; b["wood"] += ff; b["grass"] -= mm + ww + rr + pp + ff
        if b["grass"] < 0 or b["wood"] < 0: continue
        boards.append((nm, mm + ww + rr, b))
print("판 모음", len(boards), flush=True)
rows = []
for nm, wet, b in boards:
    sh = shares(b); rg = r_global(sh); rs = {g: r_species(g, sh) for g in FIELD}
    rows.append(dict(start=nm, wet=wet, rg=rg, **{"r_" + g: rs[g] for g in FIELD}))
D = pd.DataFrame(rows); res["boards"] = {"판_수": len(D)}
for H in [2.0, 3.0]:
    tab = {}
    for (nm, grp) in D.groupby("start"):
        for lab, g2 in [("전체", grp), ("물과 습지 1~4칸", grp[(grp.wet >= 1) & (grp.wet <= 4)])]:
            rr = g2[["r_" + g for g in FIELD]].values
            tab[f"{nm} / {lab}"] = {"판": int(len(g2)), "전_판전체_모름_%": round(float((g2.rg > 1).mean() * 100), 1),
                                    "후_한종이라도_모름_%": round(float((rr > H).any(1).mean() * 100), 1), "후_어려운발길_셋_중_모름_%": round(float((rr[:, :3] > H).mean() * 100), 1),
                                    "후_덜확실_%": round(float(((rr > 1) & (rr <= H)).mean() * 100), 1)}
    res["boards"][f"H={H}"] = tab; print("H", H, json.dumps(tab, ensure_ascii=False), flush=True)
json.dump(res, open(ROOT / "model/results/aoa_species.json", "w"), ensure_ascii=False, indent=1)
json.dump(EX, open(C / "aoaSp.json", "w"))
