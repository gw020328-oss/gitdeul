"""선생을 고른다 (판과 둘레, 1km+5km).
A) 신경망 입력을 제곱근으로 펴 본 것, 신경망과 방향 묶은 부스팅을 합친 것 (점수의 로짓 평균)
B) 기록이 적을 때: 두루미, 황새, 흑두루미의 학습용 기록을 30, 60, 120 방문만 남기고 가린 지역을 맞힌다.
   남기지 않은 기록이 있는 방문은 학습에서 뺀다(없음으로 바꾸지 않는다). 다른 종의 기록은 그대로다.
나오는 것: results/teacher.json"""
import json, time, numpy as np, torch, torch.nn as nn
from sklearn.ensemble import HistGradientBoostingClassifier
from sklearn.metrics import roc_auc_score
from feat import *
torch.set_num_threads(8); t0 = time.time()
def log(*a): print(*a, round(time.time() - t0), "s", flush=True)
v, Y, SP, _ = load(); fold = blocks(v.lat.values, v.lon.values); n, S = Y.shape
TG = [FIELD[k][0] for k in FIELD] + list(EXTRA); TI = [SP.index(s) for s in TG]; KO = [FIELD[k][1] for k in FIELD] + list(EXTRA.values()); GID = list(FIELD) + [None] * len(EXTRA)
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
auc = lambda y, p: float(roc_auc_score(y, p)) if 0 < y.sum() < len(y) else float("nan")
lgt = lambda p: np.log(np.clip(p, 1e-6, 1 - 1e-6) / (1 - np.clip(p, 1e-6, 1 - 1e-6)))
WU = ["1", "5"]; names = cols(WU) + ["dw", "dw2", "lognsp"]; X = np.c_[v[cols(WU)].values, effort(v)]
Xs = X.copy(); Xs[:, :len(cols(WU))] = np.sqrt(Xs[:, :len(cols(WU))])
def cst(gid): d = DIRS.get(gid, {}) if gid else {}; return [d.get(c.split("_")[0], 0) if "_" in c else 0 for c in names]
def std(Xtr, *o): mu, sd = Xtr.mean(0), Xtr.std(0) + 1e-6; return [((a - mu) / sd).astype(np.float32) for a in (Xtr,) + o]
base = np.load(C / "teacher_oof_1+5.npz")["logit"]
res = {"A": {}, "B": {}}
# ---------- A ----------
P_sqrt = np.zeros((n, S), np.float32); P_bd = np.zeros((n, len(TG)))
for k in range(5):
    tr, te = fold != k, fold == k; A, B = std(Xs[tr], Xs[te]); P_sqrt[te] = logits([fit_net(A, Y[tr], s) for s in range(3)], B)
    for c, j in enumerate(TI): P_bd[te, c] = HistGradientBoostingClassifier(**HP, monotonic_cst=cst(GID[c])).fit(X[tr], Y[tr, j]).predict_proba(X[te])[:, 1]
    log("A 겹", k)
for c, (ko, j) in enumerate(zip(KO, TI)):
    y = Y[:, j]; zb = lgt(P_bd[:, c])
    res["A"][ko] = {"방문": int(y.sum()), "부스팅_방향": round(auc(y, P_bd[:, c]), 3), "신경망": round(auc(y, base[:, j]), 3), "신경망_제곱근": round(auc(y, P_sqrt[:, j]), 3),
                    "합침(신경망+부스팅)": round(auc(y, (base[:, j] + zb) / 2), 3), "합침(제곱근+부스팅)": round(auc(y, (P_sqrt[:, j] + zb) / 2), 3)}
    log(ko, res["A"][ko])
res["A"]["평균"] = {m: round(float(np.mean([res["A"][k][m] for k in KO])), 3) for m in res["A"][KO[0]] if m != "방문"}
log("A 평균", res["A"]["평균"]); np.savez_compressed(C / "teacher_oof_sqrt.npz", logit=P_sqrt, boost=P_bd)
json.dump(res, open(ROOT / "model/results/teacher.json", "w"), ensure_ascii=False, indent=1)
# ---------- B ----------
rng = np.random.default_rng(7)
for sp_ko in ["두루미", "황새", "흑두루미"]:
    c = KO.index(sp_ko); j = TI[c]; y = Y[:, j]; res["B"][sp_ko] = {}
    for R in (30, 60, 120):
        pb, pn = np.zeros(n), np.zeros(n)
        for k in range(5):
            tr = np.where(fold != k)[0]; te = fold == k; pos = tr[y[tr] == 1]
            keep_pos = rng.choice(pos, min(R, len(pos)), replace=False); drop = np.setdiff1d(pos, keep_pos); tr2 = np.setdiff1d(tr, drop)
            pb[te] = HistGradientBoostingClassifier(**HP, monotonic_cst=cst(GID[c])).fit(X[tr2], y[tr2]).predict_proba(X[te])[:, 1]
            A, B = std(Xs[tr2], Xs[te]); pn[te] = logits([fit_net(A, Y[tr2], s) for s in range(2)], B)[:, j]
        res["B"][sp_ko][str(R)] = {"부스팅_방향": round(auc(y, pb), 3), "함께_신경망": round(auc(y, pn), 3), "합침": round(auc(y, (pn + lgt(pb)) / 2), 3)}
        log("B", sp_ko, R, res["B"][sp_ko][str(R)])
        json.dump(res, open(ROOT / "model/results/teacher.json", "w"), ensure_ascii=False, indent=1)
log("끝")
