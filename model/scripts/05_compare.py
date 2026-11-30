"""선생 모델 견주기: 겨울 새 208종을 함께 배우는 신경망 대 종마다 따로 배우는 부스팅.
시험 1: 50km 공간 블록 5겹. 가린 블록의 방문을 맞힌다 (AUC).
시험 2: 2023~24 겨울까지로 배우고 2024~25, 2025~26(12월까지) 겨울을 맞힌다.
입력: 판(1km)만 / 판과 둘레(1km, 5km). 둘 다 조사 조건(날짜, 목록의 종 수)을 함께 넣는다.
나오는 것: results/compare.json, cache/teacher_oof_{창}.npz"""
import json, sys, time, numpy as np, torch, torch.nn as nn
from sklearn.ensemble import HistGradientBoostingClassifier
from sklearn.metrics import roc_auc_score
from feat import *
torch.set_num_threads(8); t0 = time.time()
def log(*a): print(*a, round(time.time() - t0), "s", flush=True)
v, Y, SP, _ = load(); fold = blocks(v.lat.values, v.lon.values); n, S = Y.shape
TG = [FIELD[k][0] for k in FIELD] + list(EXTRA); TI = [SP.index(s) for s in TG]; KO = [FIELD[k][1] for k in FIELD] + list(EXTRA.values())
GID = list(FIELD) + [None] * len(EXTRA)
log("방문", n, "종", S, "블록 묶음별 방문", np.bincount(fold).tolist())
HP = dict(max_iter=300, learning_rate=0.05, max_leaf_nodes=15, l2_regularization=1.0, random_state=0)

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
def std(Xtr, *o):
    mu, sd = Xtr.mean(0), Xtr.std(0) + 1e-6; return [((a - mu) / sd).astype(np.float32) for a in (Xtr,) + o]
def cst(gid, names):
    d = DIRS.get(gid, {}) if gid else {}; return [d.get(c.split("_")[0], 0) if "_" in c else 0 for c in names]
auc = lambda y, p: float(roc_auc_score(y, p)) if 0 < y.sum() < len(y) else float("nan")

res = {"n_visits": int(n), "n_species": int(S), "targets": dict(zip(KO, TG))}
for wins in (["1"], ["1", "5"]):
    tag = "+".join(wins); names = cols(wins) + ["dw", "dw2", "lognsp"]; X = np.c_[v[cols(wins)].values, effort(v)]
    P = {"joint_net": np.zeros((n, S), np.float32), "boost": np.zeros((n, len(TG))), "boost_dir": np.zeros((n, len(TG)))}
    for k in range(5):
        tr, te = fold != k, fold == k; A, B = std(X[tr], X[te]); nets = [fit_net(A, Y[tr], s) for s in range(3)]
        P["joint_net"][te] = logits(nets, B)
        for c, j in enumerate(TI):
            P["boost"][te, c] = HistGradientBoostingClassifier(**HP).fit(X[tr], Y[tr, j]).predict_proba(X[te])[:, 1]
            P["boost_dir"][te, c] = HistGradientBoostingClassifier(**HP, monotonic_cst=cst(GID[c], names)).fit(X[tr], Y[tr, j]).predict_proba(X[te])[:, 1]
        log(tag, "겹", k)
    np.savez_compressed(C / f"teacher_oof_{tag}.npz", logit=P["joint_net"], fold=fold)
    r = {}
    for c, (ko, j) in enumerate(zip(KO, TI)):
        y = Y[:, j]; r[ko] = {"방문": int(y.sum()), "따로_부스팅": round(auc(y, P["boost"][:, c]), 3), "따로_부스팅_방향": round(auc(y, P["boost_dir"][:, c]), 3), "함께_신경망": round(auc(y, P["joint_net"][:, j]), 3)}
        log(tag, ko, r[ko])
    res[f"spatial_{tag}"] = r
    # 다음 겨울
    tr = v.season.values <= 2023; A, = std(X[tr]); mu, sd = X[tr].mean(0), X[tr].std(0) + 1e-6
    nets = [fit_net(A, Y[tr], s) for s in range(3)]; r2 = {}
    boosts = [HistGradientBoostingClassifier(**HP).fit(X[tr], Y[tr, j]) for j in TI]
    for ts in (2024, 2025):
        te = v.season.values == ts; B = ((X[te] - mu) / sd).astype(np.float32); Lg = logits(nets, B)
        for c, (ko, j) in enumerate(zip(KO, TI)):
            y = Y[te, j]; r2.setdefault(ko, {})[str(ts)] = {"방문": int(y.sum()), "따로_부스팅": round(auc(y, boosts[c].predict_proba(X[te])[:, 1]), 3), "함께_신경망": round(auc(y, Lg[:, j]), 3)}
    res[f"next_winter_{tag}"] = r2; log(tag, "다음 겨울", r2)
(ROOT / "model/results").mkdir(exist_ok=True)
json.dump(res, open(ROOT / "model/results/compare.json", "w"), ensure_ascii=False, indent=1); log("끝")
