"""가 안 시험 (12월 8일): 문헌 방향을 더 묶으면 점수와 귀띔이 어떻게 바뀌는가.
같은 차례(선생 = 함께 배우는 신경망 + 방향 묶은 부스팅, 학생 = 방향 묶은 작은 부스팅, 단계 문턱, 종마다의 아직 모름)를
판(variant)마다 새로 돌려 model/variants/<판>/student_field.json 에 씀. 게임이 쓰는 model/export 는 건드리지 않음.
들녘 7종에 재두루미, 흑두루미를 더해 9종을 봄(두 종은 게임에 없음).
판:
  base   지금의 방향 (재두루미, 흑두루미는 11월 실험의 방향: 논 +, 마른들 +, 습지 +, 건물 -)
  forest base 에 두루미, 재두루미, 흑두루미의 숲 - 를 더함 (시험. 문헌이 한쪽으로 정해 주지 않음: README 16장)
쓰는 법: python 14_variant.py <판>
나오는 것: variants/<판>/student_field.json, variants/<판>/scores.json"""
import json, sys, time, pickle, numpy as np, pandas as pd, torch, torch.nn as nn
from sklearn.ensemble import HistGradientBoostingClassifier, HistGradientBoostingRegressor
from sklearn.metrics import roc_auc_score
from scipy.spatial import cKDTree
from feat import *
torch.set_num_threads(8); t0 = time.time()
def log(*a): print(*a, round(time.time() - t0), "s", flush=True)
VAR = sys.argv[1]
SPX = dict(FIELD); SPX["whitenaped"] = ("Antigone vipio", "재두루미"); SPX["hooded"] = ("Grus monacha", "흑두루미")
DX = {k: dict(v) for k, v in DIRS.items()}
DX["whitenaped"] = {"논": 1, "마른들": 1, "습지": 1, "건물": -1}; DX["hooded"] = {"논": 1, "마른들": 1, "습지": 1, "건물": -1}
if VAR == "forest":
    for g in ["crane", "whitenaped", "hooded"]: DX[g]["숲"] = -1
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
SHP = dict(max_iter=120, learning_rate=0.1, max_leaf_nodes=6, l2_regularization=1.0, min_samples_leaf=40, random_state=0)
BHP = dict(max_iter=300, learning_rate=0.05, max_leaf_nodes=15, l2_regularization=1.0, random_state=0)
v, Y, SP, L = load(); fold = blocks(v.lat.values, v.lon.values); n = len(v)
WU = ["1", "5"]; LC = cols(WU); names = LC + ["dw", "dw2", "lognsp"]; X = np.c_[v[LC].values, effort(v)].astype(np.float64)
IDS = list(SPX); TI = [SP.index(SPX[k][0]) for k in IDS]; NSP = float(np.median(v.nsp.values)); NL_ = len(LC)
def cst(gid): d = DX[gid]; return [d.get(c.split("_")[0], 0) if c in LC else 0 for c in names]
sq = lambda Z: np.c_[np.sqrt(np.clip(Z[:, :NL_], 0, None)), Z[:, NL_:]]
def teacher(Xtr, Ytr):
    Q = sq(Xtr); mu, sd = Q.mean(0), Q.std(0) + 1e-6; nets = [fit_net(((Q - mu) / sd).astype(np.float32), Ytr, s) for s in range(3)]
    bs = [HistGradientBoostingClassifier(**BHP, monotonic_cst=cst(g)).fit(Xtr, Ytr[:, TI[c]]) for c, g in enumerate(IDS)]
    return lambda Z: (logits(nets, ((sq(Z) - mu) / sd).astype(np.float32))[:, TI] + np.c_[[lgt(b.predict_proba(Z)[:, 1]) for b in bs]].T) / 2
def student_fit(Xtr, target, gid): return HistGradientBoostingRegressor(**SHP, monotonic_cst=cst(gid)).fit(Xtr, np.clip(target, -12, 12))
# ---------- 공간 블록 ----------
PT, PS = np.zeros((n, len(IDS))), np.zeros((n, len(IDS))); FS = {g: [] for g in IDS}
for k in range(5):
    tr, te = fold != k, fold == k; T = teacher(X[tr], Y[tr]); Ltr = T(X[tr]); PT[te] = T(X[te])
    for c, g in enumerate(IDS):
        sm = student_fit(X[tr], Ltr[:, c], g); FS[g].append(sm); PS[te, c] = sm.predict(X[te])
    log("겹", k)
sc = {SPX[g][1]: {"선생": round(auc(Y[:, TI[c]], PT[:, c]), 3), "학생": round(auc(Y[:, TI[c]], PS[:, c]), 3)} for c, g in enumerate(IDS)}
log(json.dumps(sc, ensure_ascii=False))
# ---------- 모든 자료로 ----------
T_all = teacher(X, Y); L_all = T_all(X); ST = {g: student_fit(X, L_all[:, c], g) for c, g in enumerate(IDS)}
Ls = L[L[LC].notna().all(1)].reset_index(drop=True); XS = np.c_[Ls[LC].values, std_effort(len(Ls), NSP)]
lf = pd.Series(fold, index=v["loc"].values); lf = lf[~lf.index.duplicated()]; sfold = lf.reindex(Ls["loc"].values).fillna(-1).astype(int).values
farm = ((Ls["논_5"] >= 0.15) & (Ls["바다_5"] < 0.02)).values
bg = np.median(Ls.loc[farm, [f"{k}_5" for k in LAND]].values, 0); bg = bg / bg.sum()
# 종마다의 아직 모름 (13_aoa_species.py 와 같은 방법)
R = {w: Ls[cols([w])].values for w in WU}; MU = {w: R[w].mean(0) for w in R}; SD = {w: R[w].std(0) + 1e-9 for w in R}; Z = {w: (R[w] - MU[w]) / SD[w] for w in R}
sub = np.random.default_rng(1).choice(len(Ls), 3000, replace=False)
AS = {"cols": LAND, "mu1": np.round(MU["1"], 5).tolist(), "sd1": np.round(SD["1"], 5).tolist(), "mu5": np.round(MU["5"], 5).tolist(), "sd5": np.round(SD["5"], 5).tolist(),
      "ref1": np.round(Z["1"][sub], 4).tolist(), "ref5": np.round(Z["5"][sub], 4).tolist(), "species": {}, "hard": 3.0}
for g in IDS:
    rng = np.random.default_rng(0); b0 = ST[g].predict(XS); AS["species"][g] = {}
    for w in WU:
        idx = [LC.index(c) for c in cols([w])]; imp = np.zeros(len(idx))
        for j, i in enumerate(idx):
            Zp = XS.copy(); Zp[:, i] = rng.permutation(Zp[:, i]); imp[j] = np.abs(ST[g].predict(Zp) - b0).mean()
        wv = imp / imp.sum(); Zs = (Z[w] * wv)[sub]; fs = sfold[sub]
        dbar = float(np.mean([np.sqrt(((Zs[i] - Zs) ** 2).sum(1)).sum() / (len(Zs) - 1) for i in range(0, len(Zs), 7)])); di = np.zeros(len(Zs))
        for k in range(5): a, b = fs != k, fs == k; di[b] = cKDTree(Zs[a]).query(Zs[b])[0] / dbar
        q1, q3 = np.quantile(di, [.25, .75]); AS["species"][g][w] = {"w": np.round(wv, 5).tolist(), "dbar": round(dbar, 5), "T": round(float(q3 + 1.5 * (q3 - q1)), 4)}
log("아직 모름 기준")
def export_tree(est, ntree=None):
    trees = []
    for it in est._predictors[:ntree]:
        tr = []
        for r in it[0].nodes:
            tr.append([int(r["feature_idx"]), float("%.8g" % r["num_threshold"]), int(r["left"]), int(r["right"])] if not r["is_leaf"] else [round(float(r["value"]), 5)])
        trees.append(tr)
    return {"base": round(float(np.ravel(est._baseline_prediction)[0]), 6), "trees": trees}
out = {"zone": "field", "version": "variant-" + VAR, "source": "GBIF.org (23 November 2026) GBIF Occurrence Download https://doi.org/10.15468/dl.mkjcs3",
       "features": names, "land": LAND, "windows": WU, "tileShare": {"1": 1 / 37, "5": 1 / (37 * 25)}, "stdEffort": std_effort(1, NSP)[0].round(6).tolist(),
       "tile2land": TILE2LAND, "background5": np.round(bg, 5).tolist(), "boardMode": "landscape", "aoaSp": AS, "species": {}}
for g in IDS:
    q4 = np.quantile(ST[g].predict(XS[farm]), [0.01, 0.5, 0.9, 0.995])
    out["species"][g] = {"name": SPX[g][1], "sci": SPX[g][0], "dirs": DX[g], "cuts": [round(float(x), 5) for x in q4], "model": export_tree(ST[g]), "folds": [export_tree(m, 50) for m in FS[g]]}
D = ROOT / "model/variants" / VAR; D.mkdir(parents=True, exist_ok=True)
json.dump(out, open(D / "student_field.json", "w"), ensure_ascii=False, separators=(",", ":"))
json.dump({"variant": VAR, "dirs": DX, "spatial_auc": sc}, open(D / "scores.json", "w"), ensure_ascii=False, indent=1)
log("끝", D)
