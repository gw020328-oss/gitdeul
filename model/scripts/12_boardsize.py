"""판 크기 견주기: 게임 판 37칸이 기록 범위 안에 드는가, 그리고 판을 바꾸면 어려운 발길의 점수가 움직이는가.
A) 팀 기준 설계: 판 = 3km 칸. 둘레 9km = 판 1/9 + 실제 들녘 칸의 가운데 모습 8/9 (예전 점검의 "가까운 범위" 방식)
B) 이번 설계(core): 판 = 반지름 1km. 둘레 5km = 판 1/25 + 들녘 지점의 가운데 모습
C) 이번 설계(landscape): 판을 두 창 모두로 봄
판 모음: 집 1칸에 논, 물, 습지, 숲, 풀밭을 3칸(습지는 2칸) 간격으로 나눈 모든 판 + 데모 처음 땅.
칸과 땅: A 는 WorldCover 만 쓰므로 논 -> 농경지, 풀밭 -> 풀밭, 비닐하우스 -> 건물로 둔다.
나오는 것: results/boardsize.json"""
import json, numpy as np, pandas as pd, pickle
from scipy.spatial import cKDTree
from sklearn.ensemble import HistGradientBoostingClassifier
from feat import *
res = {}
# ---------- 판 모음 ----------
B = []
for a in range(0, 37, 3):
    for w in range(0, 37 - a, 3):
        for m in range(0, 37 - a - w, 2):
            for f in range(0, 37 - a - w - m, 3):
                B.append({"paddy": a, "water": w, "marsh": m, "wood": f, "grass": 36 - a - w - m - f, "house": 1})
START = {"paddy": 4, "water": 0, "marsh": 1, "wood": 2, "grass": 29, "house": 1}; B.append(START); res["판_수"] = len(B)
def aoa_setup(R, imp, folds):
    mu, sd = R.mean(0), R.std(0) + 1e-9; Z = (R - mu) / sd * imp; sub = np.random.default_rng(1).choice(len(Z), min(3000, len(Z)), replace=False); Zs, fs = Z[sub], folds[sub]
    dbar = float(np.mean([np.sqrt(((Zs[i] - Zs) ** 2).sum(1)).sum() / (len(Zs) - 1) for i in range(0, len(Zs), 7)])); di = np.zeros(len(Zs))
    for k in range(5): a_, b_ = fs != k, fs == k; di[b_] = cKDTree(Zs[a_]).query(Zs[b_])[0] / dbar
    q1, q3 = np.quantile(di, [.25, .75]); thr = q3 + 1.5 * (q3 - q1); T = cKDTree(Zs)
    return lambda Q: T.query((Q - mu) / sd * imp)[0] / dbar / thr
# ---------- A: 팀 기준 설계 ----------
U = pd.read_parquet(C / "train_cellday.parquet"); LANDS = ["농경지", "습지", "내륙물", "풀밭", "숲", "건물", "바다"]
L3, L9 = [k + "_3km" for k in LANDS], [k + "_9km" for k in LANDS]
cells = U.drop_duplicates(["cx", "cy"]).reset_index(drop=True)
bl = np.floor(cells.x.values / 50).astype(int) * 1000 + np.floor(cells.y.values / 50).astype(int); ub = np.unique(bl)
perm = np.random.default_rng(0).permutation(len(ub)); cf = np.array([{b: perm[i] % 5 for i, b in enumerate(ub)}[b] for b in bl])
farm = (cells["농경지_9km"] >= 0.15) & (cells["바다_9km"] < 0.02); bg9 = np.median(cells.loc[farm, L9].values, 0); bg9 /= bg9.sum()
dw = U.dw.values / 120.0; X = np.c_[U[L3 + L9].values, dw, dw ** 2, np.log1p(U.nsp.values), np.log1p(U.nlists.values)]
med = [75 / 120, (75 / 120) ** 2, np.log1p(np.median(U.nsp)), np.log1p(1)]
TA = {"두루미": "Grus japonensis", "황새": "Ciconia boyciana", "큰고니": "Cygnus cygnus"}
RULES = {"큰고니": {"내륙물": 1, "습지": 1, "건물": -1}, "황새": {"습지": 1, "농경지": 1, "내륙물": 1, "건물": -1}, "두루미": {"농경지": 1, "습지": 1, "건물": -1}}
T2A = {"paddy": "농경지", "grass": "풀밭", "wood": "숲", "water": "내륙물", "marsh": "습지", "house": "건물"}
def boardA(b):
    s = np.zeros(7)
    for t, c in b.items(): s[LANDS.index(T2A[t])] += c
    s /= s.sum(); return np.r_[s, bg9 * 8 / 9 + s / 9, med]
RK = {}; INR = {}
XA = np.array([boardA(b) for b in B]); imp = np.zeros(7); modA = {}
for ko in TA:
    cst = [RULES[ko].get(nm.split("_")[0], 0) for nm in L3 + L9] + [0] * 4
    mdl = HistGradientBoostingClassifier(max_iter=300, learning_rate=0.05, max_leaf_nodes=15, l2_regularization=1.0, random_state=0, monotonic_cst=cst).fit(X, U["y_" + ko].values); modA[ko] = mdl
    Xc = np.c_[cells[L3 + L9].values, np.tile(med, (len(cells), 1))]; b0 = mdl.predict_proba(Xc)[:, 1]; rng = np.random.default_rng(0)
    for j in range(7): Z = Xc.copy(); Z[:, j] = rng.permutation(Z[:, j]); imp[j] += np.abs(mdl.predict_proba(Z)[:, 1] - b0).mean()
dA = aoa_setup(cells[L3].values, imp / imp.sum(), cf)(XA[:, :7]); inA = dA <= 1
rA = {"설계": "판 = 3km 칸, 둘레 9km 는 들녘 칸 가운데 모습 8/9", "범위_안_판_비율": round(float(inA.mean()), 3), "처음_땅_거리": round(float(dA[-1]), 2), "종": {}}
Xc = np.c_[cells[L3 + L9].values, np.tile(med, (len(cells), 1))]
for ko, mdl in modA.items():
    ref = np.sort(mdl.predict_proba(Xc[farm.values])[:, 1]); pb = mdl.predict_proba(XA)[:, 1]; rk = np.searchsorted(ref, pb) / len(ref)
    RK.setdefault("A_팀기준_3km", {})[ko] = rk; rA["종"][ko] = {"처음_땅_순위": round(float(rk[-1]), 2), "범위_안_판의_순위_범위": [round(float(rk[inA].min()), 2), round(float(rk[inA].max()), 2)], "범위_안에서_상위10%_판_비율": round(float((rk[inA] >= 0.9).mean()), 3)}
INR["A_팀기준_3km"] = inA; res["A_팀기준_3km"] = rA; print(json.dumps(rA, ensure_ascii=False), flush=True)
# ---------- B, C: 이번 설계 ----------
M = json.load(open(ROOT / "model/export/student_field.json")); P = pickle.load(open(C / "students.pkl", "rb"))["students"]; LI = {k: i for i, k in enumerate(LAND)}
_, _, _, Ls = load(); LC = cols(["1", "5"]); Ls = Ls[Ls[LC].notna().all(1)]; fm = ((Ls["논_5"] >= .15) & (Ls["바다_5"] < .02)).values
XS = np.c_[Ls[LC].values, np.tile(M["stdEffort"], (len(Ls), 1))]
def sh(b):
    s = np.zeros(8)
    for t, c in b.items(): s[LI[TILE2LAND[t]]] += c
    return s / s.sum()
S1 = np.array([sh(b) for b in B]); bg = np.array(M["background5"])
def dist(A_, Q): mu, sd, w = map(np.array, (A_["mu"], A_["sd"], A_["w"])); return cKDTree(np.array(A_["ref"])).query((Q - mu) / sd * w)[0] / A_["dbar"] / A_["threshold"]
d1 = dist(M["aoa"], S1); d5 = dist(M["aoa5"], S1)
for tag, X5, dd in [("B_이번_core_1km", bg * 24 / 25 + S1 / 25, d1), ("C_이번_landscape", S1, np.maximum(d1, d5))]:
    XB = np.c_[S1, X5, np.tile(M["stdEffort"], (len(B), 1))]; inB = dd <= 1
    r = {"범위_안_판_비율": round(float(inB.mean()), 3), "처음_땅_거리": round(float(dd[-1]), 2), "종": {}}
    for gid, ko in [("crane", "두루미"), ("stork", "황새"), ("swan", "큰고니")]:
        ref = np.sort(P[gid].predict(XS[fm])); rk = np.searchsorted(ref, P[gid].predict(XB)) / len(ref)
        RK.setdefault(tag, {})[ko] = rk; r["종"][ko] = {"처음_땅_순위": round(float(rk[-1]), 2), "범위_안_판의_순위_범위": [round(float(rk[inB].min()), 2), round(float(rk[inB].max()), 2)], "범위_안에서_상위10%_판_비율": round(float((rk[inB] >= 0.9).mean()), 3)}
    INR[tag] = inB; res[tag] = r; print(tag, json.dumps(r, ensure_ascii=False), flush=True)
# 처음 땅 안: 범위 안이고 어려운 발길 셋이 모두 낮음(들녘 순위 50% 아래)인 판 가운데, 데모 처음 땅과 가장 적게 다른 것
res["처음_땅_안"] = {}; diff = np.array([sum(abs(b[t] - START[t]) for t in START) / 2 for b in B])
for cut, cname in [(0.5, "셋_모두_낮음"), (0.9, "셋_모두_높음이_아님")]:
    for tag in RK:
        ok = INR[tag] & np.all([RK[tag][ko] < cut for ko in RK[tag]], axis=0); key = tag + "_" + cname
        if not ok.any(): res["처음_땅_안"][key] = None; continue
        i = int(np.where(ok)[0][np.argmin(diff[ok])])
        res["처음_땅_안"][key] = {"판": B[i], "바꾼_칸": int(diff[i]), "순위": {ko: round(float(RK[tag][ko][i]), 2) for ko in RK[tag]}, "조건을_채우는_판_수": int(ok.sum())}
print(json.dumps(res["처음_땅_안"], ensure_ascii=False))
json.dump(res, open(ROOT / "model/results/boardsize.json", "w"), ensure_ascii=False, indent=1)
