"""여름 숲의 선생과 드문 종 견주기. 지역을 가린 평가(50km 네모 다섯 묶음, 들녘과 같은 blocks).
견주는 것 (모두 같은 접기에서 가린 지역의 점수, 종마다 AUC)
- tree: 종마다 따로 배운 부스팅 (들녘 선생의 부스팅과 같은 설정, 방향은 묶지 않음)
- glm: 종마다 따로 배운 로지스틱 회귀 (입력은 신경망과 같음)
- net: 205종을 함께 배우는 신경망 (새와 포유류를 한 망에서. 다른 무리의 칸은 가림)
- ens: net과 tree의 로짓 평균 (들녘 선생과 같은 합치기)
- coral: 기록 200 사건 이상인 종만으로 배운 공동 신경망의 은닉층(256) 위에 종마다 로지스틱 회귀를 얹음.
         드문 종은 은닉층을 배울 때 쓰이지 않음 (Ovaskainen 외 2025의 방식을 옮김)
- coral_all: 모든 종으로 배운 공동 신경망(net)의 은닉층 위에 종마다 로지스틱 회귀
나오는 것: cache/oof.npz, results/teacher.json"""
import os; os.environ.setdefault("OMP_NUM_THREADS", "4")
import sys, json, time, numpy as np, pandas as pd, torch, torch.nn as nn
from pathlib import Path
from sklearn.ensemble import HistGradientBoostingClassifier
from sklearn.linear_model import LogisticRegression
from sklearn.metrics import roc_auc_score
HERE = Path(__file__).resolve().parent; ROOT = HERE.parents[2]; C = HERE.parent / "cache"; RES = HERE.parent / "results"
sys.path.insert(0, str(ROOT / "model/scripts")); from feat import blocks
torch.set_num_threads(4); t0 = time.time()
def log(*a): print(*a, round(time.time() - t0), "s", flush=True)

LANDK = ["숲", "풀덤불", "농경지", "건물", "맨땅", "습지", "물", "바다"]
TOPO = {"높이_1": 1000, "경사_1": 30, "기복_1": 200, "높이_5": 1000, "경사_5": 30, "기복_5": 200, "골짜기": 200}
LC = [f"{k}_{w}" for w in ["1", "5"] for k in LANDK]
def load():
    ev = pd.read_parquet(C / "events.parquet"); L = pd.read_parquet(C / "land.parquet"); z = np.load(C / "Y.npz"); sp = pd.read_csv(C / "species.csv")
    ev = ev.merge(L, on=["cx", "cy"], how="left"); ok = ev[LC].notna().all(1).values & (ev[[c + "" for c in ["valid_1"]]].values[:, 0] > 0.5)
    return ev[ok].reset_index(drop=True), z["Y"][ok], z["M"][ok], sp
def land_X(D):
    return np.c_[D[LC].values, np.c_[[D[k].values / s for k, s in TOPO.items()]].T]
LANDONLY = os.environ.get("LANDONLY") == "1"   # 1이면 조사 조건을 빼고 땅과 높이(와 무리 표시)만 넣음
SUF = "_landonly" if LANDONLY else ""
def effort_X(D):
    if LANDONLY: return (D.grp == "bird").values[:, None].astype(float)
    d = D.doy.values / 365.0
    return np.c_[np.log(D.nsp.values), np.log(D.nrec.values), d, d ** 2, (D.src == "knps").values, (D.src == "nes4").values, (D.grp == "bird").values].astype(float)
NL = len(LC)
def net_in(X): return np.c_[np.sqrt(np.clip(X[:, :NL], 0, None)), X[:, NL:]]

class MLP(nn.Module):
    def __init__(s, i, o, h=256):
        super().__init__(); s.body = nn.Sequential(nn.Linear(i, h), nn.ReLU(), nn.Dropout(0.2), nn.Linear(h, h), nn.ReLU(), nn.Dropout(0.2)); s.head = nn.Linear(h, o)
    def forward(s, x): return s.head(s.body(x))
def fit_net(A, Yt, Mt, seed, epochs=40):
    torch.manual_seed(seed); net = MLP(A.shape[1], Yt.shape[1]); opt = torch.optim.AdamW(net.parameters(), lr=2e-3, weight_decay=1e-4)
    a = torch.tensor(A); y = torch.tensor(Yt.astype(np.float32)); m = torch.tensor(Mt.astype(np.float32)); lf = nn.BCEWithLogitsLoss(reduction="none")
    for ep in range(epochs):
        net.train(); pm = torch.randperm(len(a))
        for i in range(0, len(a), 256):
            j = pm[i:i + 256]; opt.zero_grad(); l = (lf(net(a[j]), y[j]) * m[j]).sum() / m[j].sum().clamp(min=1); l.backward(); opt.step()
    net.eval(); return net
def run_net(net, B):
    with torch.no_grad(): x = torch.tensor(B); h = net.body(x); return net.head(h).numpy(), h.numpy()
auc = lambda y, p: float(roc_auc_score(y, p)) if 0 < y.sum() < len(y) else float("nan")
lgt = lambda p: np.log(np.clip(p, 1e-6, 1 - 1e-6) / (1 - np.clip(p, 1e-6, 1 - 1e-6)))
HP = dict(max_iter=300, learning_rate=0.05, max_leaf_nodes=15, l2_regularization=1.0, random_state=0)

if __name__ == "__main__":
    ev, Y, M, sp = load(); n, S = Y.shape
    fold = blocks(ev.lat.values, ev.lon.values); X = np.c_[land_X(ev), effort_X(ev)]; XN = net_in(X)
    common = (sp.events.values >= 200)
    log("사건", n, "종", S, "흔한 종", int(common.sum()), "겹마다 사건", np.bincount(fold).tolist())
    P = {k: np.full((n, S), np.nan, np.float32) for k in ["tree", "glm", "net", "ens", "coral", "coral_all"]}
    for k in range(5):
        tr, te = fold != k, fold == k; mu, sd = XN[tr].mean(0), XN[tr].std(0) + 1e-6
        A = ((XN[tr] - mu) / sd).astype(np.float32); B = ((XN[te] - mu) / sd).astype(np.float32)
        nets = [fit_net(A, Y[tr], M[tr], s) for s in range(3)]; outs = [run_net(m, A) for m in nets]; outt = [run_net(m, B) for m in nets]
        P["net"][te] = np.mean([o[0] for o in outt], 0)
        cn = [fit_net(A, Y[tr][:, common], M[tr][:, common], 10 + s) for s in range(3)]; cs = [run_net(m, A)[1] for m in cn]; ct = [run_net(m, B)[1] for m in cn]
        log("겹", k, "신경망")
        for j in range(S):
            mtr, mte = M[tr, j], M[te, j]
            if Y[tr][mtr, j].sum() < 2 or mte.sum() == 0: continue
            ytr = Y[tr][mtr, j]
            P["tree"][np.where(te)[0][mte], j] = lgt(HistGradientBoostingClassifier(**HP).fit(X[tr][mtr], ytr).predict_proba(X[te][mte])[:, 1])
            P["glm"][np.where(te)[0][mte], j] = LogisticRegression(C=0.1, max_iter=2000).fit(A[mtr], ytr).decision_function(B[mte])
            for key, Hs, Ht in [("coral", cs, ct), ("coral_all", [o[1] for o in outs], [o[1] for o in outt])]:
                zz = []
                for hs, ht in zip(Hs, Ht):
                    hm, hsd = hs[mtr].mean(0), hs[mtr].std(0) + 1e-6
                    zz.append(LogisticRegression(C=0.05, max_iter=2000).fit((hs[mtr] - hm) / hsd, ytr).decision_function((ht[mte] - hm) / hsd))
                P[key][np.where(te)[0][mte], j] = np.mean(zz, 0)
        P["ens"][te] = (P["net"][te] + P["tree"][te]) / 2
        log("겹", k, "끝")
        np.savez_compressed(C / f"oof{SUF}.npz", **P, fold=fold)
    rows = []
    for j in range(S):
        m = M[:, j] & ~np.isnan(P["tree"][:, j]); y = Y[m, j]
        r = {"종": sp.sp[j], "무리": sp.grp[j], "사건": int(sp.events[j]), "있음_평가": int(y.sum()), "흔한종": bool(common[j])}
        for key in P: r[key] = round(auc(y, P[key][m, j]), 4)
        rows.append(r)
    R = pd.DataFrame(rows); R.to_csv(RES / f"teacher_species{SUF}.csv", index=False)
    R["구간"] = pd.cut(R["사건"], [0, 49, 199, 10 ** 9], labels=["50 미만", "50~200", "200 이상"])
    out = {"사건": n, "종": S, "흔한_종": int(common.sum()), "구간": {}}
    from scipy.stats import wilcoxon
    for b, g in R.groupby("구간", observed=True):
        d = {"종수": len(g)}
        for key in P: d[key] = round(float(g[key].mean()), 4)
        for a_, b_ in [("coral", "tree"), ("net", "tree"), ("ens", "tree"), ("coral", "glm"), ("coral", "net")]:
            dd = (g[a_] - g[b_]).dropna(); d[f"{a_}-{b_}"] = {"평균차": round(float(dd.mean()), 4), "이긴_종": int((dd > 0).sum()), "종": len(dd),
                                                             "p(윌콕슨)": round(float(wilcoxon(dd).pvalue), 4) if len(dd) > 5 else None}
        out["구간"][str(b)] = d
    json.dump(out, open(RES / f"teacher{SUF}.json", "w"), ensure_ascii=False, indent=1)
    print(json.dumps(out, ensure_ascii=False, indent=1))
    FOREST = ["소쩍새", "솔부엉이", "오소리", "노루", "다람쥐", "청설모", "멧토끼", "꽃사슴"]
    print(R[R["종"].isin(FOREST)].to_string())
    log("끝")
