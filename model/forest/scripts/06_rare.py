"""드문 종을 두 가지로 더 본다.
A) 기록 줄이기: 흔한 숲 이웃 넷(소쩍새, 오소리, 노루, 멧토끼)의 학습용 있음 사건을 20, 50, 120개만 남김(두 번 뽑음).
   남기지 않은 있음은 그 종에게만 '모름'으로 가림(다른 종의 학습에는 그대로 쓰임). 평가는 가린 지역의 모든 사건.
   coral 의 은닉층은 네 종을 뺀 흔한 종만으로 배움(네 종의 정답을 보지 않음). net 은 줄인 정답으로 함께 배움
B) 하늘다람쥐: 조사 자료에 없음(멸종위기라 빠짐). GBIF 점 217개(59칸)를 있음, 포유류 조사 칸을 바탕으로 둔 있음-바탕 견주기.
   AUC 는 '있는 칸과 조사한 칸을 얼마나 가르나'이고 다른 종의 AUC와 뜻이 다름
나오는 것: results/rare.json"""
import os; os.environ.setdefault("OMP_NUM_THREADS", "4")
import json, numpy as np, pandas as pd, torch
from importlib import import_module
T = import_module("05_teacher")
from sklearn.ensemble import HistGradientBoostingClassifier
from sklearn.linear_model import LogisticRegression
C, RES, log, auc, lgt, HP = T.C, T.RES, T.log, T.auc, T.lgt, T.HP

ev, Y, M, sp = T.load(); n, S = Y.shape; fold = T.blocks(ev.lat.values, ev.lon.values)
X = np.c_[T.land_X(ev), T.effort_X(ev)]; XN = T.net_in(X)
TGT = ["소쩍새", "오소리", "노루", "멧토끼"]; TJ = [int(np.where(sp.sp.values == s)[0][0]) for s in TGT]
common = (sp.events.values >= 200); common[TJ] = False
RS, REPS = [20, 50, 120], [0, 1]
res = {"A": {s: {} for s in TGT}, "B": {}}
OOF = {(s, R, rp, k): np.full(n, np.nan) for s in TGT for R in RS for rp in REPS for k in ["tree", "glm", "net", "ens", "coral"]}
for f in range(5):
    tr, te = fold != f, fold == f; mu, sd = XN[tr].mean(0), XN[tr].std(0) + 1e-6
    A = ((XN[tr] - mu) / sd).astype(np.float32); B = ((XN[te] - mu) / sd).astype(np.float32)
    cn = T.fit_net(A, Y[tr][:, common], M[tr][:, common], 20 + f); hs = T.run_net(cn, A)[1]; ht = T.run_net(cn, B)[1]
    hm, hsd = hs.mean(0), hs.std(0) + 1e-6; hs = (hs - hm) / hsd; ht = (ht - hm) / hsd
    for R in RS:
        for rp in REPS:
            rng = np.random.default_rng(100 * R + rp + 7 * f); Mt = M[tr].copy()
            for j in TJ:
                pos = np.where(Mt[:, j] & (Y[tr][:, j] == 1))[0]; drop = rng.choice(pos, max(0, len(pos) - R), replace=False); Mt[drop, j] = False
            net = T.fit_net(A, Y[tr], Mt, 30 + rp); pn = T.run_net(net, B)[0]
            for s, j in zip(TGT, TJ):
                m = Mt[:, j]; ytr = Y[tr][m, j]; mte = M[te, j]; idx = np.where(te)[0][mte]
                pt = lgt(HistGradientBoostingClassifier(**HP).fit(X[tr][m], ytr).predict_proba(X[te][mte])[:, 1])
                OOF[(s, R, rp, "tree")][idx] = pt
                OOF[(s, R, rp, "glm")][idx] = LogisticRegression(C=0.1, max_iter=2000).fit(A[m], ytr).decision_function(B[mte])
                OOF[(s, R, rp, "net")][idx] = pn[mte, j]; OOF[(s, R, rp, "ens")][idx] = (pn[mte, j] + pt) / 2
                OOF[(s, R, rp, "coral")][idx] = LogisticRegression(C=0.05, max_iter=2000).fit(hs[m], ytr).decision_function(ht[mte])
    log("A 겹", f)
for s, j in zip(TGT, TJ):
    m = M[:, j]; y = Y[m, j]
    for R in RS:
        res["A"][s][str(R)] = {k: round(float(np.mean([auc(y, OOF[(s, R, rp, k)][m]) for rp in REPS])), 4) for k in ["tree", "glm", "net", "ens", "coral"]}
        log(s, R, res["A"][s][str(R)])
    json.dump(res, open(RES / "rare.json", "w"), ensure_ascii=False, indent=1)

# ---------- B) 하늘다람쥐 ----------
L = pd.concat([pd.read_parquet(C / "land.parquet"), pd.read_parquet(C / "fsq_land.parquet")]).drop_duplicates(["cx", "cy"])
pres = pd.read_parquet(C / "fsq_cells.parquet")[["cx", "cy"]].assign(y=1)
bg = ev[ev.grp == "mammal"][["cx", "cy"]].drop_duplicates().assign(y=0)
bg = bg.merge(pres[["cx", "cy"]], how="left", indicator=True); bg = bg[bg._merge == "left_only"].drop(columns="_merge")
D = pd.concat([pres, bg]).merge(L, on=["cx", "cy"]).reset_index(drop=True)
D["nsp"] = np.exp(np.median(np.log(ev[ev.grp == "mammal"].nsp))); D["nrec"] = np.exp(np.median(np.log(ev[ev.grp == "mammal"].nrec))); D["doy"] = 182; D["src"] = "nes5"; D["grp"] = "mammal"
XB = np.c_[T.land_X(D), T.effort_X(D)]; XBN = T.net_in(XB); yb = D.y.values; fb = T.blocks(D.lat.values, D.lon.values); LO = T.land_X(D)
common = (sp.events.values >= 200)
PB = {k: np.zeros(len(D)) for k in ["tree", "glm", "coral"]}
for f in range(5):
    tr, te = fb != f, fb == f; trn = fold != f
    mu, sd = XN[trn].mean(0), XN[trn].std(0) + 1e-6
    cn = T.fit_net(((XN[trn] - mu) / sd).astype(np.float32), Y[trn][:, common], M[trn][:, common], 40 + f)
    H = T.run_net(cn, ((XBN - mu) / sd).astype(np.float32))[1]; hm, hsd = H[tr].mean(0), H[tr].std(0) + 1e-6; H = (H - hm) / hsd
    w = np.where(yb[tr] == 1, (yb[tr] == 0).sum() / max(1, yb[tr].sum()), 1.0)
    PB["tree"][te] = HistGradientBoostingClassifier(**HP).fit(LO[tr], yb[tr], sample_weight=w).predict_proba(LO[te])[:, 1]
    lm, ls = LO[tr].mean(0), LO[tr].std(0) + 1e-6
    PB["glm"][te] = LogisticRegression(C=0.1, max_iter=3000, class_weight="balanced").fit((LO[tr] - lm) / ls, yb[tr]).decision_function((LO[te] - lm) / ls)
    PB["coral"][te] = LogisticRegression(C=0.05, max_iter=3000, class_weight="balanced").fit(H[tr], yb[tr]).decision_function(H[te])
    log("B 겹", f, "있음", int(yb[te].sum()))
res["B"] = {"있음_칸": int(yb.sum()), "바탕_칸": int((yb == 0).sum()), **{k: round(auc(yb, PB[k]), 4) for k in PB},
            "겹마다_있음": [int(yb[fb == f].sum()) for f in range(5)]}
log("하늘다람쥐", res["B"]); np.savez_compressed(C / "fsq_oof.npz", **PB, y=yb, fold=fb)
json.dump(res, open(RES / "rare.json", "w"), ensure_ascii=False, indent=1)
