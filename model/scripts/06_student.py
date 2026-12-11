"""증류: 함께 배우는 신경망(선생)의 점수를, 문헌의 방향을 어길 수 없게 묶은 작은 부스팅(학생)이 따라 배운다.
1) 공간 블록 5겹으로 학생의 점수를 잰다 (선생, 정답으로 배운 부스팅과 견줌)
2) 땅 한 칸어치를 바꿨을 때 점수가 문헌과 반대로 움직이는 실제 지점의 비율 (선생 대 학생)
3) 모든 자료로 학생을 만들고, 지역 하나씩 뺀 학생 다섯도 만든다 (설명이 흔들리지 않는가를 보려고)
4) 단계 문턱(실제 지점 순위의 50%, 90%)과 가린 지역에서 단계마다 실제로 기록된 비율
5) 아직 모름: 판의 땅 비율이 학습 지점과 얼마나 먼지 (Meyer와 Pebesma 2021의 거리 지수)
나오는 것: results/student_1+5.json, cache/student_06.json (학생 JSON 의 첫 판. 06b, 13b 가 이어 받음), export/student_check.json
12월 7일: 한 파일을 여러 단계가 덮어쓰지 않게, 학생 JSON 을 export 가 아니라 cache/student_06.json 에 씀 (GD-48)"""
import json, sys, time, numpy as np, pandas as pd, torch
from sklearn.ensemble import HistGradientBoostingClassifier, HistGradientBoostingRegressor
from sklearn.metrics import roc_auc_score
from scipy.spatial import cKDTree
from feat import *
torch.set_num_threads(8); t0 = time.time()
def log(*a): print(*a, round(time.time() - t0), "s", flush=True)
# 신경망은 05_compare.py 와 같은 것
import torch.nn as nn
class MLP(nn.Module):
    def __init__(s, i, o, h=256):
        super().__init__(); s.net = nn.Sequential(nn.Linear(i, h), nn.ReLU(), nn.Dropout(0.2), nn.Linear(h, h), nn.ReLU(), nn.Dropout(0.2), nn.Linear(h, o))
    def forward(s, x): return s.net(x)
def fit_net(A, Yt, seed, epochs=40):
    torch.manual_seed(seed); net = MLP(A.shape[1], Yt.shape[1]); opt = torch.optim.AdamW(net.parameters(), lr=2e-3, weight_decay=1e-4)
    a = torch.tensor(A); y = torch.tensor(Yt.astype(np.float32)); lf = nn.BCEWithLogitsLoss()
    for ep in range(epochs):
        net.train(); pm = torch.randperm(len(a))
        for i in range(0, len(a), 256):
            j = pm[i:i + 256]; opt.zero_grad(); lf(net(a[j]), y[j]).backward(); opt.step()
    net.eval(); return net
def logits(nets, B):
    with torch.no_grad(): return np.mean([m(torch.tensor(B)).numpy() for m in nets], 0)
auc = lambda y, p: float(roc_auc_score(y, p)) if 0 < y.sum() < len(y) else float("nan")

WU = sys.argv[1].split("+") if len(sys.argv) > 1 else ["1"]          # 쓰는 창
SHP = dict(max_iter=int(sys.argv[2]) if len(sys.argv) > 2 else 80, learning_rate=0.1, max_leaf_nodes=6, l2_regularization=1.0, min_samples_leaf=40, random_state=0)
v, Y, SP, L = load(); fold = blocks(v.lat.values, v.lon.values); n, S = Y.shape
LC = cols(WU); names = LC + ["dw", "dw2", "lognsp"]; X = np.c_[v[LC].values, effort(v)].astype(np.float64)
IDS = list(FIELD); TI = [SP.index(FIELD[k][0]) for k in IDS]
NSP = float(np.median(v.nsp.values))
def cst(gid): d = DIRS[gid]; return [d.get(c.split("_")[0], 0) if c in LC else 0 for c in names]
def standardize(Xtr): mu, sd = Xtr.mean(0), Xtr.std(0) + 1e-6; return mu, sd
TK = sys.argv[3] if len(sys.argv) > 3 else "ens"                    # 선생: net(함께 배우는 신경망) / ens(신경망과 방향 묶은 부스팅의 로짓 평균)
NL_ = len(LC); sq = lambda Z: np.c_[np.sqrt(np.clip(Z[:, :NL_], 0, None)), Z[:, NL_:]]   # 신경망 입력은 제곱근으로 편다
BHP = dict(max_iter=300, learning_rate=0.05, max_leaf_nodes=15, l2_regularization=1.0, random_state=0)
lgt = lambda p: np.log(np.clip(p, 1e-6, 1 - 1e-6) / (1 - np.clip(p, 1e-6, 1 - 1e-6)))
def teacher(Xtr, Ytr):
    """선생이 내는 것: 들녘 7종의 로짓 (열 차례는 IDS)"""
    Q = sq(Xtr); mu, sd = standardize(Q); nets = [fit_net(((Q - mu) / sd).astype(np.float32), Ytr, s) for s in range(3)]
    net = lambda Z: logits(nets, ((sq(Z) - mu) / sd).astype(np.float32))[:, TI]
    if TK == "net": return net
    bs = [HistGradientBoostingClassifier(**BHP, monotonic_cst=cst(g)).fit(Xtr, Ytr[:, TI[c]]) for c, g in enumerate(IDS)]
    return lambda Z: (net(Z) + np.c_[[lgt(b.predict_proba(Z)[:, 1]) for b in bs]].T) / 2
def student_fit(Xtr, target, gid): return HistGradientBoostingRegressor(**SHP, monotonic_cst=cst(gid)).fit(Xtr, np.clip(target, -12, 12))

# ---------- 1) 공간 블록 ----------
P = {k: np.zeros((n, len(IDS))) for k in ["teacher", "student", "student_free", "hard_boost_small"]}
Xv = np.c_[v[LC].values, std_effort(n, NSP)]; SSTD = np.zeros((n, len(IDS))); FS = {g: [] for g in IDS}
for k in range(5):
    tr, te = fold != k, fold == k; T = teacher(X[tr], Y[tr]); Ltr = T(X[tr]); Lte = T(X[te])
    for c, gid in enumerate(IDS):
        P["teacher"][te, c] = Lte[:, c]
        sm = student_fit(X[tr], Ltr[:, c], gid); FS[gid].append(sm); P["student"][te, c] = sm.predict(X[te]); SSTD[te, c] = sm.predict(Xv[te])
        P["student_free"][te, c] = HistGradientBoostingRegressor(**SHP).fit(X[tr], np.clip(Ltr[:, c], -12, 12)).predict(X[te])
        P["hard_boost_small"][te, c] = HistGradientBoostingClassifier(**SHP, monotonic_cst=cst(gid)).fit(X[tr], Y[tr, TI[c]]).predict_proba(X[te])[:, 1]
    log("겹", k)
res = {"windows": WU, "teacher": TK, "student_params": SHP, "spatial": {}}
for c, gid in enumerate(IDS):
    y = Y[:, TI[c]]; res["spatial"][FIELD[gid][1]] = {k: round(auc(y, P[k][:, c]), 3) for k in P}
    log(FIELD[gid][1], res["spatial"][FIELD[gid][1]])
res["spatial"]["평균"] = {k: round(float(np.mean([res["spatial"][FIELD[g][1]][k] for g in IDS])), 3) for k in P}

# ---------- 3) 모든 자료로 선생과 학생 ----------
T_all = teacher(X, Y); L_all = T_all(X)
students = {gid: student_fit(X, L_all[:, c], gid) for c, gid in enumerate(IDS)}
fold_students = FS      # 지역 하나씩 뺀 학생 다섯: 1) 에서 만든 것 (선생도 그 지역을 못 봤다)
log("전체 학생")

# 실제 지점 (장소마다 한 줄, 조사 조건은 1월 중순, 보통 목록)
Ls = L[L[LC].notna().all(1)].reset_index(drop=True); XS = np.c_[Ls[LC].values, std_effort(len(Ls), NSP)]
lf = pd.Series(fold, index=v["loc"].values); lf = lf[~lf.index.duplicated()]; sfold = lf.reindex(Ls["loc"].values).fillna(-1).astype(int).values   # 장소의 겹은 그 장소 방문의 겹

# ---------- 2) 문헌의 방향 ----------
step = {w: (1 / 37 if w == "1" else 1 / (37 * 25)) for w in WU}      # 판 한 칸이 그 창에서 차지하는 몫
def move(Z, a, b):
    Z = Z.copy(); ok = np.ones(len(Z), bool)
    for w in WU:
        ia, ib = LC.index(f"{a}_{w}"), LC.index(f"{b}_{w}"); ok &= Z[:, ia] >= step[w]; Z[:, ia] -= step[w]; Z[:, ib] += step[w]
    return Z, ok
res["directions"] = {}
sig = lambda z: 1 / (1 + np.exp(-z))
for c, gid in enumerate(IDS):
    rr = {}
    for land, sgn in DIRS[gid].items():
        for other in ["마른들", "숲", "건물", "논", "물"]:
            if other == land or DIRS[gid].get(other, 0) == sgn: continue
            # 좋은 땅이면 다른 땅을 그 땅으로 바꿈 (오르길 기대), 나쁜 땅이면 그 땅을 다른 땅으로 바꿈 (오르길 기대)
            a, b = (other, land) if sgn > 0 else (land, other)
            Z, ok = move(XS, a, b)
            if ok.sum() < 100: continue
            d_t = T_all(Z[ok])[:, c] - T_all(XS[ok])[:, c]; d_s = students[gid].predict(Z[ok]) - students[gid].predict(XS[ok])
            rr[f"{a}->{b}"] = {"지점": int(ok.sum()), "선생_반대": round(float((d_t < -1e-9).mean()), 3), "학생_반대": round(float((d_s < -1e-9).mean()), 3),
                               "선생_평균변화_%": round(float(100 * (sig(T_all(Z[ok])[:, c]).mean() / sig(T_all(XS[ok])[:, c]).mean() - 1)), 1)}
    res["directions"][FIELD[gid][1]] = rr; log("방향", FIELD[gid][1], rr)

# ---------- 4) 단계 ----------
res["bands"] = {}; TH = {}; SV = {}
for c, gid in enumerate(IDS):
    s_all = students[gid].predict(XS); q4 = np.quantile(s_all, [0.01, 0.5, 0.9, 0.995]); TH[gid] = q4.tolist(); q = q4[1:]
    # 가린 지역에서: 학생 점수(그 지역을 못 본 학생)로 단계를 나누고 실제 기록률을 센다
    # 땅만으로 단계를 매기려고, 그 지역을 못 본 학생을 1월 중순 보통 목록으로 잰다
    sv = SSTD[:, c]; band = np.zeros(n, int)
    for k in range(5):   # 문턱은 그 학생이 배운 지역의 실제 지점으로 정한다
        qk = np.quantile(fold_students[gid][k].predict(XS[sfold != k]), [0.5, 0.9]); te = fold == k
        band[te] = np.where(sv[te] >= qk[1], 2, np.where(sv[te] >= qk[0], 1, 0))
    y = Y[:, TI[c]]; SV[gid] = sv.copy()
    res["bands"][FIELD[gid][1]] = {"방문_비율": [round(float((band == b).mean()), 3) for b in range(3)], "실제_기록률_%": [round(float(100 * y[band == b].mean()), 2) if (band == b).any() else None for b in range(3)],
                                    "땅만으로_AUC": round(auc(y, sv), 3)}
    log("단계", FIELD[gid][1], res["bands"][FIELD[gid][1]])

# ---------- 5) 아직 모름 ----------
NC = cols(["1"]); ni = [LC.index(cn) for cn in NC]
imp = np.zeros(len(NC))
for c, gid in enumerate(IDS):   # 판 창의 땅마다, 값을 섞었을 때 학생 점수가 얼마나 흔들리는가 (중요도)
    base = students[gid].predict(XS); rng = np.random.default_rng(0)
    for j, i in enumerate(ni):
        Z = XS.copy(); Z[:, i] = rng.permutation(Z[:, i]); imp[j] += np.abs(students[gid].predict(Z) - base).mean()
imp = imp / imp.sum(); Rn = Ls[NC].values; mu_n, sd_n = Rn.mean(0), Rn.std(0) + 1e-9; Zr = (Rn - mu_n) / sd_n * imp
rng = np.random.default_rng(1); sub = rng.choice(len(Zr), min(3000, len(Zr)), replace=False); Zs = Zr[sub]; fs = sfold[sub]
dbar = float(np.mean([np.sqrt(((Zs[i] - Zs) ** 2).sum(1)).sum() / (len(Zs) - 1) for i in range(0, len(Zs), 7)]))
di = np.zeros(len(Zs))
for k in range(5):
    a, b = fs != k, fs == k; di[b] = cKDTree(Zs[a]).query(Zs[b])[0] / dbar
q1, q3 = np.quantile(di, [0.25, 0.75]); thr = float(q3 + 1.5 * (q3 - q1))
# 문턱 밖의 땅에서 정말 덜 맞히는가: 모든 지점의 거리를 그 지역을 뺀 기준점으로 재고, 방문의 점수를 안과 밖으로 나눠 AUC
dsite = np.zeros(len(Zr))
for k in range(5):
    a, b = sfold != k, sfold == k; dsite[b] = cKDTree(Zr[a]).query(Zr[b])[0] / dbar
dv = pd.Series(dsite, index=Ls["loc"].values).reindex(v["loc"].values).values; outv = dv > thr
res["aoa_check"] = {"밖인_방문_비율": round(float(np.nanmean(outv)), 3)}
for c, gid in enumerate(IDS):
    y = Y[:, TI[c]]; res["aoa_check"][FIELD[gid][1]] = {"안_AUC": round(auc(y[~outv], P["student"][~outv, c]), 3), "밖_AUC": round(auc(y[outv], P["student"][outv, c]), 3), "밖의_기록": int(y[outv].sum())}
res["aoa"] = {"importance": dict(zip([c.split("_")[0] for c in NC], np.round(imp, 3).tolist())), "dbar": dbar, "threshold": thr, "ref_points": int(len(Zs))}
log("아직 모름 문턱", thr)

# ---------- 판의 바탕 (둘레 창을 쓸 때만) ----------
bg = None
if "5" in WU:
    m5 = Ls[[f"{k}_5" for k in LAND]].values; farm = Ls["논_5"].values >= 0.15; bg = np.median(m5[farm & (Ls["바다_5"].values < 0.02)], 0); bg = bg / bg.sum()
    res["background_5km"] = dict(zip(LAND, np.round(bg, 3).tolist()))

# ---------- 내보내기 ----------
FOLD_TREES = 50   # 지역 뺀 학생은 앞의 나무 50개만 내보낸다 (설명이 흔들리는지 보는 데만 쓴다)
def export_tree(est, ntree=None):
    trees = []
    for it in est._predictors[:ntree]:
        nd = it[0].nodes; tr = []
        for r in nd:
            tr.append([int(r["feature_idx"]), float("%.8g" % r["num_threshold"]), int(r["left"]), int(r["right"])] if not r["is_leaf"] else [round(float(r["value"]), 5)])   # 잎은 값 하나
        trees.append(tr)
    return {"base": round(float(np.ravel(est._baseline_prediction)[0]), 6), "trees": trees}
out = {"zone": "field", "version": "2026-11-30", "source": "GBIF.org (23 November 2026) GBIF Occurrence Download https://doi.org/10.15468/dl.mkjcs3",
       "features": names, "land": LAND, "windows": WU, "tileShare": {w: step[w] for w in WU}, "stdEffort": std_effort(1, NSP)[0].round(6).tolist(),
       "tile2land": TILE2LAND, "background5": None if bg is None else np.round(bg, 5).tolist(),
       "species": {}, "aoa": {"cols": [c.split("_")[0] for c in NC], "mu": np.round(mu_n, 5).tolist(), "sd": np.round(sd_n, 5).tolist(), "w": np.round(imp, 5).tolist(),
                              "dbar": round(dbar, 5), "threshold": round(thr, 4), "ref": np.round(Zs, 4).tolist()}}
for c, gid in enumerate(IDS):
    out["species"][gid] = {"name": FIELD[gid][1], "sci": FIELD[gid][0], "dirs": DIRS[gid], "cuts": [round(x, 5) for x in TH[gid]],
                           "model": export_tree(students[gid]), "folds": [export_tree(m, FOLD_TREES) for m in fold_students[gid]]}
EXP = ROOT / "model/export"; EXP.mkdir(exist_ok=True)
import pickle; pickle.dump({"students": students, "folds": fold_students, "names": names}, open(C / "students.pkl", "wb"))
json.dump(out, open(C / "student_06.json", "w"), ensure_ascii=False, separators=(",", ":"))
# 내보낸 나무가 파이썬과 같은 값을 내는지 확인할 표본
chk = {"X": np.round(XS[:50], 6).tolist(), "pred": {gid: np.round(students[gid].predict(np.round(XS[:50], 6)), 6).tolist() for gid in IDS}}
json.dump(chk, open(EXP / "student_check.json", "w"))
# 설명 점검에 쓸 실제 지점 표본
np.savez_compressed(C / "student_oof.npz", **SV, cuts=np.array([TH[g] for g in IDS]), ids=np.array(IDS))
np.savez_compressed(C / "student_sites.npz", XS=XS, sfold=sfold, loc=Ls["loc"].values)
json.dump(res, open(ROOT / f"model/results/student_{'+'.join(WU)}.json", "w"), ensure_ascii=False, indent=1)
log("끝. 학생 JSON 크기 KB", round((C / "student_06.json").stat().st_size / 1024))
