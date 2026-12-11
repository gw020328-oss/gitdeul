"""단계 문턱을 들녘 지점 기준으로 다시 잡는다 (06_student.py 가 만든 학생을 그대로 씀).
- 들녘 지점: 둘레 5km에 논이 15% 넘고 바다가 2% 아래인 탐조 장소
- 낮음: 들녘 지점 순위 하위 50%, 높음: 상위 10% (점검 문서의 방법을 들녘 지점에 적용)
- 가린 지역에서 단계마다 실제로 기록된 비율을 센다. 문턱은 그 학생이 배운 지역의 들녘 지점으로 정한다
- 판의 둘레 바탕(5km)은 들녘 지점의 가운데 값 (게임 규칙)
나오는 것: cache/student_06b.json (cache/student_06.json 에 cuts, aoa5, boardMode 를 넣은 것), results/bands.json
12월 7일: 읽는 파일과 쓰는 파일을 갈랐음 (GD-48)"""
import json, pickle, numpy as np, pandas as pd
from sklearn.metrics import roc_auc_score
from feat import *
P = pickle.load(open(C / "students.pkl", "rb")); ST, FS = P["students"], P["folds"]
v, Y, SP, L = load(); fold = blocks(v.lat.values, v.lon.values); n = len(v)
M = json.load(open(C / "student_06.json")); se = np.array(M["stdEffort"])
LC = cols(["1", "5"]); Ls = L[L[LC].notna().all(1)].reset_index(drop=True); XS = np.c_[Ls[LC].values, np.tile(se, (len(Ls), 1))]
lf = pd.Series(fold, index=v["loc"].values); lf = lf[~lf.index.duplicated()]; sfold = lf.reindex(Ls["loc"].values).fillna(-1).astype(int).values
farm = ((Ls["논_5"] >= 0.15) & (Ls["바다_5"] < 0.02)).values
vfarm = pd.Series(farm, index=Ls["loc"].values).reindex(v["loc"].values).fillna(False).values.astype(bool)
Xv = np.c_[v[LC].values, np.tile(se, (n, 1))]
res = {"들녘_지점": int(farm.sum()), "들녘_방문": int(vfarm.sum()), "bands": {}}
for gid in FIELD:
    j = SP.index(FIELD[gid][0]); y = Y[:, j]; sv = np.zeros(n); band = np.zeros(n, int)
    for k in range(5):
        te = fold == k; sv[te] = FS[gid][k].predict(Xv[te])
        qk = np.quantile(FS[gid][k].predict(XS[(sfold != k) & farm]), [0.5, 0.9]); band[te] = np.where(sv[te] >= qk[1], 2, np.where(sv[te] >= qk[0], 1, 0))
    q4 = np.quantile(ST[gid].predict(XS[farm]), [0.01, 0.5, 0.9, 0.995]); M["species"][gid]["cuts"] = [round(float(x), 5) for x in q4]
    r = {}
    for nm, m in [("모든_방문", np.ones(n, bool)), ("들녘_방문", vfarm)]:
        r[nm] = {"방문_비율": [round(float((band[m] == b).mean()), 3) for b in range(3)],
                 "실제_기록률_%": [round(float(100 * y[m & (band == b)].mean()), 2) if (m & (band == b)).any() else None for b in range(3)],
                 "땅만으로_AUC": round(float(roc_auc_score(y[m], sv[m])), 3)}
    res["bands"][FIELD[gid][1]] = r; print(FIELD[gid][1], r, flush=True)
bg = np.median(Ls.loc[farm, [f"{k}_5" for k in LAND]].values, 0); bg = bg / bg.sum(); M["background5"] = np.round(bg, 5).tolist()
M["cutRef"] = f"둘레 5km에 논이 15% 넘고 바다가 2% 아래인 탐조 장소 {int(farm.sum())}곳의 학생 점수 순위 (1%, 50%, 90%, 99.5%)"
res["background5"] = dict(zip(LAND, np.round(bg, 3).tolist()))
# 판을 둘레까지 줄여 그린 것으로 볼 때(boardMode "landscape")를 위한 둘레 창의 아직 모름 기준
from scipy.spatial import cKDTree
C5 = cols(["5"]); i5 = [LC.index(c) for c in C5]; imp = np.zeros(len(C5)); rng = np.random.default_rng(0)
for gid in FIELD:
    b0 = ST[gid].predict(XS)
    for j, i in enumerate(i5): Z = XS.copy(); Z[:, i] = rng.permutation(Z[:, i]); imp[j] += np.abs(ST[gid].predict(Z) - b0).mean()
imp = imp / imp.sum(); R5 = Ls[C5].values; mu5, sd5 = R5.mean(0), R5.std(0) + 1e-9; Z5 = (R5 - mu5) / sd5 * imp
sub = np.random.default_rng(1).choice(len(Z5), 3000, replace=False); Zs = Z5[sub]; fs = sfold[sub]
dbar = float(np.mean([np.sqrt(((Zs[i] - Zs) ** 2).sum(1)).sum() / (len(Zs) - 1) for i in range(0, len(Zs), 7)])); di = np.zeros(len(Zs))
for k in range(5): a_, b_ = fs != k, fs == k; di[b_] = cKDTree(Zs[a_]).query(Zs[b_])[0] / dbar
q1, q3 = np.quantile(di, [.25, .75]); thr5 = float(q3 + 1.5 * (q3 - q1))
M["aoa5"] = {"cols": LAND, "mu": np.round(mu5, 5).tolist(), "sd": np.round(sd5, 5).tolist(), "w": np.round(imp, 5).tolist(), "dbar": round(dbar, 5), "threshold": round(thr5, 4), "ref": np.round(Zs, 4).tolist()}
M["boardMode"] = "landscape"   # 규원이 정함 (11월 30일): 판은 둘레 5km 풍경을 줄여 그린 것
res["aoa5"] = {"importance": dict(zip(LAND, np.round(imp, 3).tolist())), "threshold": thr5}
json.dump(M, open(C / "student_06b.json", "w"), ensure_ascii=False, separators=(",", ":"))
json.dump(res, open(ROOT / "model/results/bands.json", "w"), ensure_ascii=False, indent=1)
