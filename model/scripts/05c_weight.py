"""곁가지 시험: 탐조객이 몰리는 장소가 학습을 끌고 가는가.
장소마다 방문 수가 크게 다르다(한 장소에 수백 번). 방문 하나하나에 1/sqrt(그 장소의 방문 수) 무게를 주고
방향 묶은 부스팅으로 공간 블록 점수를 견준다. 판과 둘레(1km+5km).
나오는 것: results/weight.json"""
import json, numpy as np
from sklearn.ensemble import HistGradientBoostingClassifier
from sklearn.metrics import roc_auc_score
from feat import *
v, Y, SP, _ = load(); fold = blocks(v.lat.values, v.lon.values); n = len(v)
WU = ["1", "5"]; names = cols(WU) + ["dw", "dw2", "lognsp"]; X = np.c_[v[cols(WU)].values, effort(v)]
HP = dict(max_iter=300, learning_rate=0.05, max_leaf_nodes=15, l2_regularization=1.0, random_state=0)
cnt = v.groupby("loc")["loc"].transform("size").values; W = {"고르게 1": np.ones(n), "1/sqrt(장소 방문 수)": 1 / np.sqrt(cnt), "1/(장소 방문 수)": 1 / cnt}
print("장소의 방문 수: 가운데", int(np.median(v.groupby('loc').size())), "가장 많은 곳", int(v.groupby('loc').size().max()))
res = {}
for gid, (sci, ko) in FIELD.items():
    j = SP.index(sci); y = Y[:, j]; c = [DIRS[gid].get(nm.split("_")[0], 0) if "_" in nm else 0 for nm in names]; r = {}
    for wn, w in W.items():
        p = np.zeros(n)
        for k in range(5):
            tr, te = fold != k, fold == k
            p[te] = HistGradientBoostingClassifier(**HP, monotonic_cst=c).fit(X[tr], y[tr], sample_weight=w[tr] / w[tr].mean()).predict_proba(X[te])[:, 1]
        r[wn] = round(float(roc_auc_score(y, p)), 3)
    res[ko] = r; print(ko, r, flush=True)
json.dump(res, open(ROOT / "model/results/weight.json", "w"), ensure_ascii=False, indent=1)
