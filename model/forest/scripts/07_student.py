"""여름 숲의 학생: 선생(공동 신경망과 종마다 부스팅의 로짓 평균)을 따라 배우는 작은 부스팅. 들녘의 06_student.py와 같은 설정.
- 숲 이웃 여덟 종. 문헌이 방향을 준 것만 묶음 (아래 DIRS, 출처는 결과.md)
- 지역을 가린 다섯 겹에서 학생, 방향 안 묶은 학생, 정답으로 바로 배운 같은 크기 부스팅, 선생의 AUC
- 문헌과 반대로 움직인 실제 칸의 비율: 1km 판에서 땅 한 칸어치(약 2.7%)를 숲으로 바꿀 때 점수가 내려가는 칸 (선생 대 학생)
- 게임용 내보내기는 하지 않음
나오는 것: results/student.json"""
import os; os.environ.setdefault("OMP_NUM_THREADS", "4")
import json, numpy as np, pandas as pd
from importlib import import_module
T = import_module("05_teacher")
from sklearn.ensemble import HistGradientBoostingClassifier, HistGradientBoostingRegressor
C, RES, log, auc, lgt, HP = T.C, T.RES, T.log, T.auc, T.lgt, T.HP
FOREST = ["소쩍새", "솔부엉이", "오소리", "노루", "다람쥐", "청설모", "멧토끼", "꽃사슴"]
# 문헌이 준 방향만. '짐작'인 것(게임 자료의 from 이 짐작)은 묶지 않음
DIRS = {"솔부엉이": {"숲": 1}, "오소리": {"숲": 1}, "다람쥐": {"숲": 1}}
SHP = dict(max_iter=120, learning_rate=0.1, max_leaf_nodes=6, l2_regularization=1.0, min_samples_leaf=40, random_state=0)

ev, Y, M, sp = T.load(); n, S = Y.shape; fold = T.blocks(ev.lat.values, ev.lon.values)
X = np.c_[T.land_X(ev), T.effort_X(ev)]; XN = T.net_in(X)
names = T.LC + list(T.TOPO) + ["lognsp", "lognrec", "doy", "doy2", "knps", "nes4", "bird"]
FJ = [int(np.where(sp.sp.values == s)[0][0]) for s in FOREST]
def cst(s): d = DIRS.get(s, {}); return [d.get(c.split("_")[0], 0) if c in T.LC else 0 for c in names]
# 같은 조사 조건으로 맞춘 입력 (5차, 그 무리의 가운데 종 수와 기록 수, 7월 중순)
def std_effort(Z, grp):
    e = ev[ev.grp == grp]; Z = Z.copy(); NLT = len(T.LC) + len(T.TOPO)
    Z[:, NLT:] = [np.log(e.nsp.median()), np.log(e.nrec.median()), 196 / 365, (196 / 365) ** 2, 0, 0, float(grp == "bird")]; return Z
P = {k: np.full((n, len(FOREST)), np.nan) for k in ["teacher", "student", "student_free", "hard_small", "teacher_stdeffort", "student_stdeffort"]}
FLIP = {s: {"teacher": [], "student": []} for s in DIRS}
for f in range(5):
    tr, te = fold != f, fold == f; mu, sd = XN[tr].mean(0), XN[tr].std(0) + 1e-6
    A = ((XN[tr] - mu) / sd).astype(np.float32)
    nets = [T.fit_net(A, Y[tr], M[tr], s) for s in range(3)]
    netf = lambda Z: np.mean([T.run_net(m, ((T.net_in(Z) - mu) / sd).astype(np.float32))[0] for m in nets], 0)
    Ntr, Nte = netf(X[tr]), netf(X[te])
    for c, (s, j) in enumerate(zip(FOREST, FJ)):
        mtr, mte = M[tr, j], M[te, j]; idx = np.where(te)[0][mte]
        bt = HistGradientBoostingClassifier(**HP).fit(X[tr][mtr], Y[tr][mtr, j])
        teach = lambda Z, Nz: (Nz[:, j] + lgt(bt.predict_proba(Z)[:, 1])) / 2
        Ltr = teach(X[tr][mtr], Ntr[mtr]); P["teacher"][idx, c] = teach(X[te][mte], Nte[mte])
        st = HistGradientBoostingRegressor(**SHP, monotonic_cst=cst(s)).fit(X[tr][mtr], np.clip(Ltr, -12, 12)); P["student"][idx, c] = st.predict(X[te][mte])
        P["student_free"][idx, c] = HistGradientBoostingRegressor(**SHP).fit(X[tr][mtr], np.clip(Ltr, -12, 12)).predict(X[te][mte])
        Zs = std_effort(X[te][mte], sp.grp[j]); P["teacher_stdeffort"][idx, c] = teach(Zs, netf(Zs)); P["student_stdeffort"][idx, c] = st.predict(Zs)   # 땅만으로 줄 세운 점수
        P["hard_small"][idx, c] = HistGradientBoostingClassifier(**SHP, monotonic_cst=cst(s)).fit(X[tr][mtr], Y[tr][mtr, j]).predict_proba(X[te][mte])[:, 1]
        if s in DIRS:   # 가린 지역의 실제 칸에서 한 칸어치를 숲으로: 다른 땅 일곱 가지 각각에서
            grp = sp.grp[j]; Z0 = std_effort(X[te][mte], grp); Z0 = Z0[np.unique(ev[te][mte][["cx", "cy"]].values, axis=0, return_index=True)[1]]
            iF = T.LC.index("숲_1"); Nz0 = netf(Z0); t0_ = teach(Z0, Nz0); s0 = st.predict(Z0)
            for k_ in [k for k in T.LANDK if k != "숲"]:
                ik = T.LC.index(f"{k_}_1"); ok = Z0[:, ik] >= 0.027
                if ok.sum() < 20: continue
                Z1 = Z0[ok].copy(); Z1[:, ik] -= 0.027; Z1[:, iF] += 0.027
                FLIP[s]["teacher"].append(float((teach(Z1, netf(Z1)) < t0_[ok] - 1e-6).mean())); FLIP[s]["student"].append(float((st.predict(Z1) < s0[ok] - 1e-6).mean()))
    log("겹", f)
out = {"방향": DIRS, "student_params": SHP, "spatial": {}, "반대로_움직인_칸": {}}
for c, (s, j) in enumerate(zip(FOREST, FJ)):
    m = M[:, j]; y = Y[m, j]; out["spatial"][s] = {"있음": int(y.sum()), **{k: round(auc(y, P[k][m, c]), 4) for k in P}}
    log(s, out["spatial"][s])
out["spatial"]["평균"] = {k: round(float(np.mean([out["spatial"][s][k] for s in FOREST])), 4) for k in P}
for s in FLIP: out["반대로_움직인_칸"][s] = {k: round(float(np.mean(v)), 4) for k, v in FLIP[s].items()}
json.dump(out, open(RES / "student.json", "w"), ensure_ascii=False, indent=1); print(json.dumps(out, ensure_ascii=False, indent=1))
