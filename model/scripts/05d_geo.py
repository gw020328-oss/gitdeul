"""곁가지 시험: 들녘 지점끼리 가를 때 자리(위도, 경도)가 얼마나 더하는가.
들녘 방문(둘레 5km 논 15% 넘고 바다 2% 아래)만 써서, 방향 묶은 부스팅을 공간 블록 5겹으로 잰다.
견주는 것: 땅만 / 땅과 자리 / 자리만. 나오는 것: results/geo.json"""
import json, numpy as np
from sklearn.ensemble import HistGradientBoostingClassifier
from sklearn.metrics import roc_auc_score
from feat import *
v, Y, SP, _ = load(); fold = blocks(v.lat.values, v.lon.values)
farm = ((v["논_5"] >= 0.15) & (v["바다_5"] < 0.02)).values; v, Y, fold = v[farm].reset_index(drop=True), Y[farm], fold[farm]
LC = cols(["1", "5"]); E = effort(v); G = np.c_[v.lat.values, v.lon.values]
HP = dict(max_iter=300, learning_rate=0.05, max_leaf_nodes=15, l2_regularization=1.0, random_state=0)
res = {"들녘_방문": int(len(v))}
for gid, (sci, ko) in FIELD.items():
    y = Y[:, SP.index(sci)]; r = {"기록": int(y.sum())}
    for nm, X, c in [("땅만", np.c_[v[LC].values, E], [DIRS[gid].get(x.split("_")[0], 0) for x in LC] + [0, 0, 0]),
                     ("땅과_자리", np.c_[v[LC].values, E, G], [DIRS[gid].get(x.split("_")[0], 0) for x in LC] + [0] * 5), ("자리만", np.c_[E, G], [0] * 5)]:
        p = np.zeros(len(v))
        for k in range(5):
            tr, te = fold != k, fold == k; p[te] = HistGradientBoostingClassifier(**HP, monotonic_cst=c).fit(X[tr], y[tr]).predict_proba(X[te])[:, 1]
        r[nm] = round(float(roc_auc_score(y, p)), 3)
    res[ko] = r; print(ko, r, flush=True)
json.dump(res, open(ROOT / "model/results/geo.json", "w"), ensure_ascii=False, indent=1)
