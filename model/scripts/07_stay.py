"""들름과 머묾, 돌아옴을 새 자료로 다시 잰다 (점검 문서 11월 22일의 방법).
- 장소-겨울마다 찾아간 주(V)와 기록된 주(D)
- 머묾: 4주 넘게(4주 이상) 찾아간 장소-겨울 가운데 찾아간 주의 절반 넘게, 2주 이상 기록된 곳. 들름만: 한 주만 기록
- 오는가 점수(그 지역을 못 본 학생, 1월 중순 보통 목록)로 머묾을 가리는가 (AUC)
- 머묾 전용 모델: 땅과 찾아간 주 수로 머묾을 직접 배운 부스팅 (공간 블록)
- 돌아옴: 두 겨울 모두 2주 넘게 찾아간 장소에서, 머문 곳이 다음 겨울에도 기록된 비율
나오는 것: results/stay.json"""
import json, numpy as np, pandas as pd
from sklearn.ensemble import HistGradientBoostingClassifier
from sklearn.metrics import roc_auc_score
from feat import *
v, Y, SP, L = load(); fold = blocks(v.lat.values, v.lon.values)
O = np.load(C / "student_oof.npz", allow_pickle=True); IDS = list(O["ids"])
auc = lambda y, p: float(roc_auc_score(y, p)) if 0 < np.sum(y) < len(y) else float("nan")
LC = cols(["1"]); res = {}
g = v.groupby(["loc", "season"]); V = g.week.nunique().rename("V")
for gid in IDS:
    j = SP.index(FIELD[gid][0]); y = Y[:, j]; vv = v.assign(y=y, come=O[gid], fold=fold)
    D = vv[vv.y == 1].groupby(["loc", "season"]).week.nunique().rename("D")
    come = vv.groupby(["loc", "season"]).come.mean(); fl = vv.groupby(["loc", "season"]).fold.first()
    t = pd.concat([V, D, come, fl], axis=1).fillna({"D": 0}).reset_index()
    p = t[(t.D >= 1) & (t.V >= 4)].copy(); p["stay"] = ((p.D / p.V >= 0.5) & (p.D >= 2)).astype(int)
    r = {"온_장소겨울(4주 이상 찾아감)": int(len(p)), "머묾": int(p.stay.sum()), "들름만(한 주)": int((p.D == 1).sum())}
    if len(p) >= 40 and 8 <= p.stay.sum() <= len(p) - 8:
        r["오는가_점수로_머묾_가리기_AUC"] = round(auc(p.stay.values, p.come.values), 3)
        r["찾아간_주_수로만_AUC"] = round(auc(p.stay.values, -p.V.values), 3)
        Lp = p[["loc"]].merge(L[["loc"] + LC], on="loc", how="left")[LC].values; X = np.c_[Lp, np.log(p.V.values)]; oof = np.full(len(p), np.nan)
        for k in range(5):
            tr, te = (p.fold != k).values, (p.fold == k).values
            if te.sum() and 5 <= p.stay.values[tr].sum() <= tr.sum() - 5:
                oof[te] = HistGradientBoostingClassifier(max_iter=150, learning_rate=0.05, max_leaf_nodes=7, l2_regularization=1.0, random_state=0).fit(X[tr], p.stay.values[tr]).predict_proba(X[te])[:, 1]
        ok = ~np.isnan(oof); r["머묾_전용_모델_AUC"] = round(auc(p.stay.values[ok], oof[ok]), 3) if ok.sum() > 30 else None
    t2 = t.merge(t.assign(season=t.season - 1)[["loc", "season", "V", "D"]], on=["loc", "season"], suffixes=("", "_next"))
    t2 = t2[(t2.V >= 2) & (t2.V_next >= 2)]
    came = t2[t2.D >= 1]; stayed = came[(came.D / came.V >= 0.5) & (came.D >= 2)]; once = came[came.D == 1]; notc = t2[t2.D == 0]
    pct = lambda s: round(float((s.D_next >= 1).mean() * 100), 1) if len(s) >= 5 else None
    r["돌아옴"] = {"머문_곳": int(len(stayed)), "머문_곳이_다음_겨울에도_%": pct(stayed), "한_주만_온_곳": int(len(once)), "한_주만_온_곳이_다음_겨울에도_%": pct(once),
                 "안_온_곳": int(len(notc)), "안_온_곳에_다음_겨울에_옴_%": pct(notc)}
    res[FIELD[gid][1]] = r; print(FIELD[gid][1], r, flush=True)
json.dump(res, open(ROOT / "model/results/stay.json", "w"), ensure_ascii=False, indent=1)
