"""GD-14 겨울 새 기준 모델: 팀 문서(1차 회의의 작업 순서)의 방법을 그대로 재현한다.
- 단위: 3km 칸과 날짜가 같은 방문을 하나로 묶은 칸-날. 그 단위에 적힌 종은 1, 안 적힌 종은 0
- 기간: 11월~3월. 5종 이상 적힌 방문만
- 칸: x = 경도 x cos(36.5도) x 111.32, y = 위도 x 110.57 (km) 를 3km 로 나눈 칸 (예전 실험 common.py 와 같은 칸)
- 땅: 칸(3km 네모)과 둘레 9km 네모의 WorldCover 비율. 농경지, 습지, 내륙물, 풀밭, 숲, 건물, 바다. 관목과 맨땅은 풀밭에 더함
- 그 밖의 입력: 겨울의 며칠째(11월 1일=0), 그 칸-날의 방문 수, 적힌 종 수
- 시험: 50km 블록 5겹 공간 교차검증. 문헌 방향을 묶은 그래디언트 부스팅(HistGradientBoosting)
나오는 것: cache/train_cellday.parquet (학습 표 1판의 모양), results/baseline.json"""
import json, math, time, zlib, glob, numpy as np, pandas as pd, tifffile
from sklearn.ensemble import HistGradientBoostingClassifier
from sklearn.metrics import roc_auc_score
from pathlib import Path
ROOT = Path(__file__).resolve().parents[2]; C = ROOT / "model/cache"; t0 = time.time()
def log(*a): print(*a, round(time.time() - t0), "s", flush=True)
KX = math.cos(math.radians(36.5)) * 111.32; KY = 110.57; KM = 3
TARGETS = {"큰고니": "Cygnus cygnus", "재두루미": "Antigone vipio", "두루미": "Grus japonensis", "흑두루미": "Grus monacha", "황새": "Ciconia boyciana",
           "흰꼬리수리": "Haliaeetus albicilla", "노랑부리저어새": "Platalea leucorodia", "검은머리물떼새": "Haematopus ostralegus", "황조롱이": "Falco tinnunculus",
           "큰기러기": "Anser fabalis/serrirostris", "쇠기러기": "Anser albifrons", "청둥오리": "Anas platyrhynchos"}
# 예전 실험(common.py RULES)의 방향. 기러기와 청둥오리는 이번 계획의 방향을 같은 땅 이름으로 옮김
RULES = {"큰고니": {"내륙물": 1, "습지": 1, "건물": -1}, "황새": {"습지": 1, "농경지": 1, "내륙물": 1, "건물": -1},
         "흰꼬리수리": {"내륙물": 1, "습지": 1, "바다": 1, "건물": -1}, "노랑부리저어새": {"습지": 1, "내륙물": 1, "건물": -1},
         "검은머리물떼새": {"바다": 1, "습지": 1, "건물": -1}, "황조롱이": {"농경지": 1, "풀밭": 1},
         "재두루미": {"농경지": 1, "풀밭": 1, "습지": 1, "건물": -1}, "흑두루미": {"농경지": 1, "풀밭": 1, "습지": 1, "건물": -1},
         "두루미": {"농경지": 1, "습지": 1, "건물": -1}, "큰기러기": {"농경지": 1, "내륙물": 1, "건물": -1}, "쇠기러기": {"농경지": 1, "건물": -1}, "청둥오리": {"내륙물": 1}}
LANDS = ["농경지", "습지", "내륙물", "풀밭", "숲", "건물", "바다"]
OLD = {"큰고니": 0.811, "재두루미": 0.919, "황새": 0.924}   # 예전(11월 18일) 다시 만든 모델의 점수. 나머지 종은 그때 0.81~0.92

# ---------- 칸-날 ----------
d = pd.read_parquet(C / "obs_all.parquet", columns=["eventID", "species", "decimalLatitude", "decimalLongitude", "year", "month", "day"])
d = d.dropna(subset=["eventID", "species", "decimalLatitude", "decimalLongitude", "year", "month", "day"])
d = d[d.month.isin([11, 12, 1, 2, 3]) & d.decimalLatitude.between(32.8, 38.7) & d.decimalLongitude.between(124.5, 131.9)]
d.loc[d.species.isin(["Anser fabalis", "Anser serrirostris"]), "species"] = "Anser fabalis/serrirostris"
per = d.groupby("eventID").species.nunique(); d = d[d.eventID.isin(per[per >= 5].index)]
d["x"] = d.decimalLongitude * KX; d["y"] = d.decimalLatitude * KY; d["cx"] = np.floor(d.x / KM).astype(int); d["cy"] = np.floor(d.y / KM).astype(int)
d["date"] = pd.to_datetime(dict(year=d.year.astype(int), month=d.month.astype(int), day=d.day.astype(int)), errors="coerce"); d = d.dropna(subset=["date"])
key = ["cx", "cy", "date"]
U = d.groupby(key).agg(x=("x", "mean"), y=("y", "mean"), nsp=("species", "nunique"), nlists=("eventID", "nunique")).reset_index()
U["uid"] = np.arange(len(U)); m = d.merge(U[key + ["uid"]], on=key)
U["season"] = np.where(U.date.dt.month >= 11, U.date.dt.year, U.date.dt.year - 1)
U["dw"] = (U.date - pd.to_datetime(U.season.astype(str) + "-11-01")).dt.days
for ko, sci in TARGETS.items():
    y = np.zeros(len(U), np.int8); y[m.loc[m.species == sci, "uid"].unique()] = 1; U["y_" + ko] = y
log("칸-날", len(U), "칸", U[["cx", "cy"]].drop_duplicates().shape[0], "방문", d.eventID.nunique())

# ---------- 칸마다 땅 (WorldCover) ----------
FILES = {}
for f in glob.glob(str(ROOT / "data_raw/worldcover/*_Map.tif")):
    tf = tifffile.TiffFile(f); p = tf.pages[0]; tags = {t.name: t.value for t in p.tags.values()}
    FILES[(round(tags["ModelTiepointTag"][3]), round(tags["ModelTiepointTag"][4]))] = (tf, p)
RES = 1 / 12000; cache = {}; SEA = np.load(C / "seamask.npz")["sea"]; G = 750
def wc(LA, LO):
    fx = (3 * np.floor(LO / 3)).astype(int); fy = (3 * np.floor(LA / 3) + 3).astype(int)
    row = ((fy - LA) / RES).astype(int); col = ((LO - fx) / RES).astype(int); ti = (row // 1024) * 36 + col // 1024; out = np.zeros(len(LA), np.uint8)
    key_ = fx.astype(np.int64) * 10 ** 7 + fy * 10 ** 4 + ti; o = np.argsort(key_, kind="stable"); ks = key_[o]; br = np.r_[0, np.where(np.diff(ks))[0] + 1, len(ks)]
    for a, b in zip(br[:-1], br[1:]):
        idx = o[a:b]; fk = (int(fx[idx[0]]), int(fy[idx[0]])); t = int(ti[idx[0]])
        if fk not in FILES: continue
        if (fk, t) not in cache:
            if len(cache) > 1500: cache.clear()
            tf, p = FILES[fk]; fh = tf.filehandle; fh.seek(p.dataoffsets[t]); cache[(fk, t)] = np.frombuffer(zlib.decompress(fh.read(p.databytecounts[t])), np.uint8).reshape(1024, 1024)
        out[idx] = cache[(fk, t)][row[idx] % 1024, col[idx] % 1024]
    return out
def shares(cx, cy, half_cells, n=60):
    """칸 (cx, cy) 를 가운데에 둔 (2*half+1) 칸 네모의 땅 비율. n x n 점을 고르게 찍는다"""
    x0, x1 = (cx - half_cells) * KM, (cx + half_cells + 1) * KM; y0, y1 = (cy - half_cells) * KM, (cy + half_cells + 1) * KM
    gx, gy = np.meshgrid(np.linspace(x0, x1, n, endpoint=False) + (x1 - x0) / n / 2, np.linspace(y0, y1, n, endpoint=False) + (y1 - y0) / n / 2)
    LO, LA = gx.ravel() / KX, gy.ravel() / KY; c = wc(LA, LO); ok = c > 0; nn = max(1, ok.sum())
    isea = SEA[np.clip(((39 - LA) * G).astype(int), 0, SEA.shape[0] - 1), np.clip(((LO - 123) * G).astype(int), 0, SEA.shape[1] - 1)] & (c == 80)
    return {"농경지": (c == 40).sum() / nn, "습지": (c == 90).sum() / nn, "내륙물": ((c == 80) & ~isea).sum() / nn, "풀밭": np.isin(c, [20, 30, 60]).sum() / nn,
            "숲": (c == 10).sum() / nn, "건물": (c == 50).sum() / nn, "바다": isea.sum() / nn}, ok.mean()
cells = U[["cx", "cy"]].drop_duplicates().reset_index(drop=True); rows = []
for i, (a, b) in enumerate(zip(cells.cx, cells.cy)):
    s3, v3 = shares(a, b, 0); s9, v9 = shares(a, b, 1); rows.append({"cx": a, "cy": b, **{k + "_3km": v for k, v in s3.items()}, **{k + "_9km": v for k, v in s9.items()}, "valid_3km": v3})
    if i % 1000 == 0: log("칸 땅", i, "/", len(cells))
F = pd.DataFrame(rows); U = U.merge(F, on=["cx", "cy"], how="left"); U = U[U.valid_3km > 0.5].reset_index(drop=True)
U.to_parquet(C / "train_cellday.parquet", index=False); log("학습 표", U.shape)

# ---------- 시험 ----------
LC = [k + "_3km" for k in LANDS] + [k + "_9km" for k in LANDS]; dw = U.dw.values / 120.0
X = np.c_[U[LC].values, dw, dw ** 2, np.log1p(U.nsp.values), np.log1p(U.nlists.values)]; names = LC + ["dw", "dw2", "lognsp", "lognlists"]
blocks = np.floor(U.x.values / 50).astype(int) * 1000 + np.floor(U.y.values / 50).astype(int); ub = np.unique(blocks)
perm = np.random.default_rng(0).permutation(len(ub)); bf = {b: perm[i] % 5 for i, b in enumerate(ub)}; fold = np.array([bf[b] for b in blocks])
HP = dict(max_iter=300, learning_rate=0.05, max_leaf_nodes=15, l2_regularization=1.0, random_state=0)
res = {"칸날": int(len(U)), "칸": int(U[["cx", "cy"]].drop_duplicates().shape[0]), "기간": "11~3월", "목록": "5종 이상", "species": {}}
for ko in TARGETS:
    y = U["y_" + ko].values; cst = [RULES[ko].get(nm.split("_")[0], 0) if nm.endswith("km") else 0 for nm in names]; p = np.zeros(len(U)); pf = np.zeros(len(U))
    for k in range(5):
        tr, te = fold != k, fold == k
        p[te] = HistGradientBoostingClassifier(**HP, monotonic_cst=cst).fit(X[tr], y[tr]).predict_proba(X[te])[:, 1]
        pf[te] = HistGradientBoostingClassifier(**HP).fit(X[tr], y[tr]).predict_proba(X[te])[:, 1]
    r = {"칸날_기록": int(y.sum()), "칸_기록": int(U.loc[y == 1, ["cx", "cy"]].drop_duplicates().shape[0]),
         "방향_묶음_AUC": round(float(roc_auc_score(y, p)), 3), "방향_안_묶음_AUC": round(float(roc_auc_score(y, pf)), 3)}
    if ko in OLD: r["예전"] = OLD[ko]
    res["species"][ko] = r; log(ko, r)
json.dump(res, open(ROOT / "model/results/baseline.json", "w"), ensure_ascii=False, indent=1)
