"""GD-32 봄 냇가 물고기 모델 첫 판 (2026-12-09)

exp14b.py(GD-10에서 다시 돌린 어름치 실험)를 바탕으로 종을 넓히고, 겨울 들녘과 같은 꼴의 파일을 낸다.
- 한 줄 = 한 지점, 한 해, 한 차례 조사(하천). 그 조사에서 그 물고기가 잡혔는지가 정답. 잡히지 않은 조사도 그대로 씀
- 시험: 공간 블록(50km 네모를 다섯 묶음에 무작위로 나눔, seed 0. exp14b, model/scripts/feat.py 의 blocks 와 같은 묶음)
        다음 해들(2020년까지로 배워 2021~2025년을 맞힘)
- 입력 세 가지를 견줌
    A 예전 틀: exp14b 와 같음. 땅 9가지 x 1/5/15km + 가장 가까운 하천 7가지 + 조사 차례
    B 땅 6가지 x 1/5km + 하천 7가지 + 조사 차례
    B0 B 와 같은 모델인데, 시험 지점의 하천 7가지를 조사 지점의 가운데 값(보통 냇가)으로 바꿔 맞힘 (견줌)
    C 내보내는 것: 땅 6가지 x 1/5km + 조사 차례. 게임 판(칸 개수)에서 만들 수 있는 것만
  게임은 하천의 크기를 정할 수 없음. B0 와 C 를 견줘 보니 C 가 7종 가운데 6종에서 공간 블록이 높고
  다음 해들은 7종 모두 높아서 C 를 내보낸다 (B0 는 어름치에서만 높음)
- 부스팅 설정은 exp14b 와 같음 (나무 300, 잎 15, 학습률 0.05)
쓰는 법: python stream_fish.py <자료 폴더> <저장소 맨 위 폴더>
  자료 폴더: fish_site_feats.csv, biomon_fish.csv.gz, biomon_fish_grade.csv.gz (드라이브 나영_자료 정리표)
나오는 것: model/export/student_stream.json, model/stream/results/scores.json, model/stream/results/student_check.json, model/export/student_stream_check.json
"""
import sys, os, math, json, time
from pathlib import Path
import numpy as np, pandas as pd
from scipy.spatial import cKDTree
from sklearn.ensemble import HistGradientBoostingClassifier
from sklearn.metrics import roc_auc_score
import sklearn

work, ROOT = sys.argv[1], Path(sys.argv[2]); t0 = time.time()
def log(*a): print(*a, flush=True)

# ---------- 자료 (exp14b 와 같게 읽음) ----------
S = pd.read_csv(os.path.join(work, "fish_site_feats.csv"))
F = pd.read_csv(os.path.join(work, "biomon_fish.csv.gz"), dtype=str); F = F[F.zone == "river"]
G = pd.read_csv(os.path.join(work, "biomon_fish_grade.csv.gz"), dtype=str); G = G[G.zone == "river"]
for d in (F, G):
    d["code"] = d.code.str.strip(); d["year"] = d.year.astype(float).astype(int); d["round"] = d["round"].astype(float).astype(int)
F = F[F.kor.fillna("").str.strip() != ""]; F["kor"] = F.kor.str.strip()
U = G[["code", "year", "round", "basin", "midbasin"]].drop_duplicates(["code", "year", "round"])
withfish = F[["code", "year", "round"]].drop_duplicates(); withfish["hasfish"] = 1
U = U.merge(withfish, on=["code", "year", "round"], how="left"); U = U[U.hasfish == 1].drop(columns="hasfish")
U = U.merge(S, on="code", how="inner").reset_index(drop=True)

# 땅 6가지: WorldCover 9가지를 게임 칸에 맞게 묶음. 관목은 자료에 거의 없음(평균 0.000)
LAND = ["숲", "풀밭", "농경지", "건물", "물", "바다"]
GROUP = {"숲": ["숲"], "풀밭": ["풀밭", "관목", "맨땅"], "농경지": ["농경지"], "건물": ["건물"], "물": ["내륙물", "습지"], "바다": ["바다"]}
WU = ["1", "5"]
def land_table(D):
    out = {}
    for w in WU:
        for k, src in GROUP.items(): out[f"{k}_{w}"] = D[[f"{s}_{w}km" for s in src]].sum(axis=1).values
    return pd.DataFrame(out, index=D.index)
LT = land_table(U); U = pd.concat([U, LT], axis=1)
LC9 = [c for c in S.columns if c.endswith(("_1km", "_5km", "_15km"))]
RV = ["r_dist_km", "r_dis_log", "r_ord", "r_upl_log", "r_dist_dn", "r_dist_up", "r_maxdis1km_log"]
L6 = list(LT.columns)
TILE2LAND = {"bankwood": "숲", "farm": "농경지", "village": "건물", "weir": "물"}
TILE2LAND_BANK = dict(TILE2LAND, bank="풀밭")   # 견줌: 둔치를 풀밭으로 셀 때
FEATS = {"A": LC9 + RV + ["round"], "B": L6 + RV + ["round"], "C": L6 + ["round"]}
ROUND_FIXED = 1   # 게임은 봄. 내보낸 모델은 조사 차례를 1(상반기)로 고정
RIVER_FIXED = S[RV].median()   # 보통 냇가: 조사 지점 하천 값의 가운데

KX = math.cos(math.radians(36.5)) * 111.32; KY = 110.57
def blockfold(lat, lon, ub=None):
    b = np.floor(lon * KX / 50).astype(int) * 1000 + np.floor(lat * KY / 50).astype(int)
    return b
blocks = blockfold(U.lat.values, U.lon.values)
ub = np.unique(blocks); perm = np.random.default_rng(0).permutation(len(ub)); bf = {b: perm[i] % 5 for i, b in enumerate(ub)}
fold = np.array([bf[b] for b in blocks])
log("sklearn", sklearn.__version__, "| 조사 줄", len(U), "| 지점", U.code.nunique(), "| 블록", len(ub))

pres = {k: set(map(tuple, v[["code", "year", "round"]].values)) for k, v in F.groupby("kor")}
keys = list(map(tuple, U[["code", "year", "round"]].values))
def Y(sp): s = pres.get(sp, set()); return np.array([k in s for k in keys], dtype=int)

# ---------- 종과 문헌의 방향 ----------
# dirs 는 게임 땅 이름(LAND)으로 적음. 1 = 늘수록 좋음, -1 = 늘수록 나쁨. 적지 않은 땅은 안 묶음
# A(예전 틀)에서는 같은 방향을 WorldCover 이름에 걸어 줌 (물 -> 내륙물)
SPECIES = [
    # id, 이름, 학명, dirs, 근거
    ("eoreumchi", "어름치", "Hemibarbus mylodon", {"건물": -1, "농경지": -1, "숲": 1, "물": -1},
     "exp14b(예전 어름치 실험)과 같음: 맑은 중상류 자갈 여울, 하천 공사와 개발에 약함(2024 무주남대천 산란탑 연구, 2026 멸종위기종 소개). 물 -1은 고인 물(댐, 보)"),
    ("gamdol", "감돌고기", "Pseudopungtungia nigra", {"물": -1},
     "물 -1: 보와 댐 공사로 물이 고이면 나쁨(species.json 꺼리는 칸 보, https://jinan.grandculture.net/jinan/toc/GC05800006). 마을(건물)은 species.json 에서 짐작이라 안 묶음"),
    ("ssogari", "쏘가리", "Siniperca scherzeri", {}, "species.json 의 좋아하는 칸(깊은 물, 여울)은 땅 지도에 없음. 안 묶음"),
    ("ayu", "은어", "Plecoglossus altivelis", {"물": -1},
     "물 -1: 보가 있으면 오르내리기 어려움(species.json, http://www.grandculture.net/seongju/toc/GC08400258)"),
    ("pirami", "피라미", "Zacco platypus", {}, "여울만 좋아함(땅 지도에 없음). 안 묶음"),
    ("galgyeoni", "참갈겨니", "Zacco koreanus", {}, "물가 숲은 species.json 에서 짐작이라 안 묶음"),
    ("beodeulchi", "버들치", "Rhynchocypris oxycephalus", {}, "물가 숲, 깊은 물 모두 species.json 에서 짐작이라 안 묶음"),
]
A_NAME = {"숲": ["숲"], "풀밭": ["풀밭", "관목", "맨땅"], "농경지": ["농경지"], "건물": ["건물"], "물": ["내륙물"], "바다": ["바다"]}
def cst_for(flist, dirs, setname):
    c = np.zeros(len(flist), dtype=int)
    for k, d in dirs.items():
        if setname == "A":
            for s in A_NAME[k]:
                for t in ("1km", "5km", "15km"): c[flist.index(f"{s}_{t}")] = d
        else:
            for w in WU: c[flist.index(f"{k}_{w}")] = d
    return c

def model(cst=None):
    kw = dict(max_iter=300, learning_rate=0.05, max_leaf_nodes=15, l2_regularization=1.0, random_state=0)
    if cst is not None: kw["monotonic_cst"] = cst
    return HistGradientBoostingClassifier(**kw)

FOLD_LAST = {}   # 마지막으로 돈 공간 블록 시험의 묶음마다 AUC (그림용)
def spatial(X, y, cst, fix=None):
    p = np.full(len(y), np.nan); fa = []; fms = []
    for k in range(5):
        tr, te = np.where(fold != k)[0], np.where(fold == k)[0]
        if y[tr].sum() < 5 or len(te) == 0: fms.append(None); continue
        m = model(cst).fit(X[tr], y[tr]); fms.append(m)
        Xt = X[te].copy()
        if fix is not None:
            for j, v in fix.items(): Xt[:, j] = v
        p[te] = m.decision_function(Xt)
        if y[te].sum() >= 10 and y[te].sum() < len(te): fa.append(roc_auc_score(y[te], p[te]))
        FOLD_LAST[k] = {"auc": round(float(roc_auc_score(y[te], p[te])), 3) if 0 < y[te].sum() < len(te) else None, "det": int(y[te].sum()), "units": int(len(te))}
    ok = ~np.isnan(p)
    return p, round(roc_auc_score(y[ok], p[ok]), 3), (round(float(np.mean(fa)), 3) if fa else None), fms

def site_auc(p, y):
    d = pd.DataFrame({"code": U.code.values, "p": p, "y": y}).dropna()
    g = d.groupby("code").agg(p=("p", "mean"), y=("y", "max"))
    return round(roc_auc_score(g.y, g.p), 3)

# ---------- 나무 내보내기 (model/scripts/06_student.py 의 export_tree 와 같음) ----------
def export_tree(est, ntree=None):
    trees = []
    for it in est._predictors[:ntree]:
        nd = it[0].nodes; tr = []
        for r in nd:
            # 문턱은 반올림하지 않음: 땅 비율에는 1e-9 만큼만 다른 값이 있어 8자리로 줄이면 갈림이 바뀜 (들녘의 export_tree 와 다른 점)
            tr.append([int(r["feature_idx"]), float(r["num_threshold"]), int(r["left"]), int(r["right"])] if not r["is_leaf"] else [round(float(r["value"]), 6)])
        trees.append(tr)
    return {"base": round(float(np.ravel(est._baseline_prediction)[0]), 6), "trees": trees}
def run_trees(mod, x):
    s = mod["base"]
    for tr in mod["trees"]:
        d = tr[0]
        while len(d) > 1: d = tr[d[2] if x[d[0]] <= d[1] else d[3]]
        s += d[0]
    return s

# 지점 표 (단계 문턱과 아직 모름의 기준점). 게임과 같게 조사 차례는 1로 둠
SL = land_table(S); SS = pd.concat([S[["code", "lat", "lon"]], SL], axis=1)
STD = [ROUND_FIXED]
XS = np.c_[SS[L6].values, np.tile(STD, (len(SS), 1))]
sb = blockfold(SS.lat.values, SS.lon.values); sfold = np.array([bf.get(b, -1) for b in sb])   # 조사 줄이 없는 블록은 -1

res = {"made": time.strftime("%Y-%m-%d"), "sklearn": sklearn.__version__, "units": int(len(U)), "sites": int(U.code.nunique()), "blocks": int(len(ub)),
       "test": {"spatial": "50km 네모 블록을 다섯 묶음에 무작위로(seed 0), 한 묶음씩 가리고 맞힘. 조사 줄 단위 AUC",
                "fold_mean": "묶음마다 잰 AUC의 평균(잡힌 줄 10개 넘는 묶음만)", "next_years": "2020년까지로 배워 2021~2025년을 맞힌 AUC",
                "site": "공간 블록 예측을 지점마다 평균내 지점 단위로 잰 AUC"}, "species": {}}
out = {"zone": "stream", "version": time.strftime("%Y-%m-%d"), "draft": "첫 판 (GD-32). 다듬기는 GD-45",
       "source": "물환경 생물측정망 하천 어류 조사 2011~2025 (나영_자료/냇가 정리표 fish_site_feats.csv, biomon_fish.csv.gz)",
       "features": L6 + ["round"], "land": LAND, "windows": WU, "tileShare": None, "stdEffort": STD,
       "stdEffortNote": "땅 12개 뒤의 고정 입력. 조사 차례 1(상반기). 게임은 봄",
       "tile2land": TILE2LAND,
       "tileNoLand": {"riffle": "문헌 규칙으로 남김 (여울은 땅 지도에 없음)", "pool": "문헌 규칙으로 남김 (깊은 물은 땅 지도에 없음)", "bank": "세지 않음 (아무것도 아닌 빈 땅. 땅 지도의 어느 것으로 볼지 정하지 않음)"},
       "background5": None, "species": {}, "cutRef": f"하천 조사 지점 {len(SS)}곳의 모델 점수(로짓) 순위 (1%, 50%, 90%, 99.5%). 조사 차례는 1로 둠",
       "boardMode": "landscape", "hintRule": "literature"}
chk = {"X": XS[:50].tolist(), "logit": {}}   # 반올림하지 않음 (문턱 가까운 값이 있어서)
FOLD_TREES = 50
models_C = {}

for gid, kor, sci, dirs, why in SPECIES:
    y = Y(kor); r = {"name": kor, "sci": sci, "detections": int(y.sum()), "det_sites": int(U.code[y == 1].nunique()),
                     "dirs": dirs, "dirs_note": why, "unbound": [k for k in LAND if k not in dirs and k != "바다"]}
    tr = U.year.values <= 2020; te = ~tr
    for name, flist in FEATS.items():
        X = U[flist].values.astype(float); c = cst_for(flist, dirs, name)
        p, auc_s, fm, fms = spatial(X, y, c)
        pt = model(c).fit(X[tr], y[tr]).decision_function(X[te])
        r[name] = {"spatial": auc_s, "fold_mean": fm, "next_years": round(roc_auc_score(y[te], pt), 3), "site": site_auc(p, y),
                   "folds": [FOLD_LAST.get(k) for k in range(5)]}
        if name == "A" and kor == "어름치":   # exp14b 와 같은지 (방향 묶음 없는 판도)
            p0, a0, f0, _ = spatial(X, y, None); pt0 = model(None).fit(X[tr], y[tr]).decision_function(X[te])
            r["A_unbound"] = {"spatial": a0, "fold_mean": f0, "next_years": round(roc_auc_score(y[te], pt0), 3)}
        if name == "B":
            fix = {flist.index(rv): RIVER_FIXED[rv] for rv in RV} | {flist.index("round"): ROUND_FIXED}
            p0, a0, f0, _ = spatial(X, y, c, fix)
            Xte = X[te].copy()
            for j, v in fix.items(): Xte[:, j] = v
            pt0 = model(c).fit(X[tr], y[tr]).decision_function(Xte)
            r["B0"] = {"spatial": a0, "fold_mean": f0, "next_years": round(roc_auc_score(y[te], pt0), 3), "site": site_auc(p0, y)}
            log(f"{kor} [B0] {r['B0']}")
        if name == "C":
            full = model(c).fit(X, y); models_C[gid] = full
            oof = p   # 공간 블록 예측(로짓)
            fold_models = fms
        log(f"{kor} [{name}] spatial {r[name]['spatial']} fold {r[name]['fold_mean']} next-years {r[name]['next_years']} site {r[name]['site']}")
    # 단계 문턱: 지점들 사이 순위
    zs = full.decision_function(XS); cuts = [round(float(v), 5) for v in np.quantile(zs, [0.01, 0.5, 0.9, 0.995])]
    # 단계마다 실제로 잡힌 비율 (공간 블록 예측을 같은 문턱으로 가름)
    lv = np.digitize(oof, [cuts[1], cuts[2]])   # 낮음 / 보통 / 높음
    r["bands"] = {"cut_logits": cuts, "detection_rate_low_mid_high": [round(float(y[lv == i].mean()), 4) if (lv == i).any() else None for i in range(3)],
                  "share_of_units": [round(float((lv == i).mean()), 3) for i in range(3)]}
    mod = export_tree(full)
    # 내보낸 나무가 같은 값을 내는지
    diff = max(abs(run_trees(mod, XS[i]) - zs[i]) for i in range(0, len(XS), 7)); r["export_max_diff"] = float("%.2g" % diff)
    out["species"][gid] = {"name": kor, "sci": sci, "dirs": dirs, "cuts": cuts, "model": mod,
                           "folds": [export_tree(m, FOLD_TREES) for m in fold_models if m is not None]}
    chk["logit"][gid] = np.round(zs[:50], 6).tolist()
    res["species"][gid] = r

# ---------- 아직 모름: 종마다 무게를 둔 거리 (model/scripts/13_aoa_species.py 와 같은 방법) ----------
R = {w: SS[[f"{k}_{w}" for k in LAND]].values for w in WU}; MU = {w: R[w].mean(0) for w in R}; SD = {w: R[w].std(0) + 1e-9 for w in R}
Z = {w: (R[w] - MU[w]) / SD[w] for w in R}
EX = {"cols": LAND, "mu1": np.round(MU["1"], 5).tolist(), "sd1": np.round(SD["1"], 5).tolist(), "mu5": np.round(MU["5"], 5).tolist(), "sd5": np.round(SD["5"], 5).tolist(),
      "ref1": np.round(Z["1"], 4).tolist(), "ref5": np.round(Z["5"], 4).tolist(), "hard": 3.0, "species": {}}
for gid in models_C:
    rng = np.random.default_rng(0); est = models_C[gid]; b0 = est.decision_function(XS); EX["species"][gid] = {}
    for w in WU:
        idx = [L6.index(f"{k}_{w}") for k in LAND]; imp = np.zeros(len(idx))
        for j, i in enumerate(idx):
            Xp = XS.copy(); Xp[:, i] = rng.permutation(Xp[:, i]); imp[j] = np.abs(est.decision_function(Xp) - b0).mean()
        wv = imp / imp.sum() if imp.sum() > 0 else np.full(len(idx), 1 / len(idx)); Zw = Z[w] * wv
        dbar = float(np.mean([np.sqrt(((Zw[i] - Zw) ** 2).sum(1)).sum() / (len(Zw) - 1) for i in range(0, len(Zw), 7)]))
        di = np.zeros(len(Zw))
        for k in range(5):
            a, b = sfold != k, sfold == k
            if b.any(): di[b] = cKDTree(Zw[a]).query(Zw[b])[0] / dbar
        q1, q3 = np.quantile(di[sfold >= 0], [.25, .75]); T = float(q3 + 1.5 * (q3 - q1))
        EX["species"][gid][w] = {"w": np.round(wv, 5).tolist(), "dbar": round(dbar, 5), "T": round(T, 4)}
out["aoaSp"] = EX

# ---------- 데모 처음 땅으로 한 번 셈 (참고) ----------
def board_x(n, t2l):
    s = np.zeros(len(LAND)); tot = 0
    for t, k in t2l.items():
        c = n.get(t, 0); s[LAND.index(k)] += c; tot += c
    sh = s / tot if tot else s
    return np.r_[sh, sh, STD], sh
def rank(cuts, z):
    a = [0, 0.4, 0.7, 1]
    if z <= cuts[0]: return 0.0
    for k in range(3):
        if z <= cuts[k + 1]: return a[k] + (a[k + 1] - a[k]) * (z - cuts[k]) / (cuts[k + 1] - cuts[k])
    return 1.0
def ratio(gid, sh):
    rr = 0
    for w in WU:
        e = EX["species"][gid][w]; wv = np.array(e["w"]); z = (sh - MU[w]) / SD[w] * wv
        rr = max(rr, np.sqrt(((Z[w] * wv - z) ** 2).sum(1)).min() / e["dbar"] / e["T"])
    return rr
BOARDS = {"데모 처음 땅 (둔치 27)": {"riffle": 2, "pool": 1, "bankwood": 2, "farm": 2, "village": 3, "bank": 27},
          "물가 숲 10, 마을 1": {"riffle": 4, "pool": 2, "bankwood": 10, "farm": 2, "village": 1, "bank": 18},
          "논밭 10, 마을 6, 보 2": {"riffle": 1, "pool": 1, "bankwood": 1, "farm": 10, "village": 6, "weir": 2, "bank": 16}}
res["boards"] = {}
for nm0, n in BOARDS.items():
  for tag, t2l in [("둔치 안 셈", TILE2LAND), ("둔치=풀밭", TILE2LAND_BANK)]:
    nm = f"{nm0} / {tag}"
    x, sh = board_x(n, t2l); res["boards"][nm] = {"counts": n, "shares": dict(zip(LAND, np.round(sh, 3).tolist())), "species": {}}
    for gid in models_C:
        sp = out["species"][gid]; z = run_trees(sp["model"], x)
        res["boards"][nm]["species"][sp["name"]] = {"score": round(rank(sp["cuts"], z), 3), "r": round(float(ratio(gid, sh)), 2)}
    log(nm, json.dumps(res["boards"][nm]["species"], ensure_ascii=False))

EXP = ROOT / "model/export"; EXP.mkdir(exist_ok=True)
json.dump(out, open(EXP / "student_stream.json", "w"), ensure_ascii=False, separators=(",", ":"))
RES = ROOT / "model/stream/results"; RES.mkdir(parents=True, exist_ok=True)
json.dump(res, open(RES / "scores.json", "w"), ensure_ascii=False, indent=1)
json.dump(chk, open(RES / "student_check.json", "w"))
# 들녘(model/export/student_check.json)과 같은 자리와 열쇠 이름(pred = 로짓)으로도 냄 (GD-45)
json.dump({"X": chk["X"], "pred": chk["logit"]}, open(EXP / "student_stream_check.json", "w"))
log("끝", round(time.time() - t0), "s | student_stream.json KB", round((EXP / "student_stream.json").stat().st_size / 1024))
