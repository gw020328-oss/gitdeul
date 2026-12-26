"""출처(5차, 4차, 국립공원)마다 따로 잰 AUC를 있음 수로 무게 둔 평균. 출처의 차이가 점수를 부풀리는지 봄.
05_teacher.py 의 cache/oof.npz 를 씀. 나오는 것: results/teacher_species_within_source.csv"""
import numpy as np, pandas as pd
from importlib import import_module
from sklearn.metrics import roc_auc_score
T = import_module("05_teacher"); ev, Y, M, sp = T.load(); P = np.load(T.C / "oof.npz"); keys = ["tree", "glm", "net", "ens", "coral"]
rows = []
for j in range(len(sp)):
    m = M[:, j] & ~np.isnan(P["tree"][:, j]); r = {"sp": sp.sp[j], "ev": sp.events[j]}
    for k in keys:
        a, w = [], []
        for s in ev.src.unique():
            mm = m & (ev.src.values == s); y = Y[mm, j]
            if 5 <= y.sum() < len(y): a.append(roc_auc_score(y, P[k][mm, j])); w.append(y.sum())
        r[k] = np.average(a, weights=w) if a else np.nan
    rows.append(r)
R = pd.DataFrame(rows); R.to_csv(T.RES / "teacher_species_within_source.csv", index=False)
R["bin"] = pd.cut(R.ev, [0, 49, 199, 1e9], labels=["50 미만", "50~200", "200 이상"]); print(R.groupby("bin", observed=True)[keys].mean().round(4))
