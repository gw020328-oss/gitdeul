"""GD-57 숲과 바닷가에 알맞은 모델 찾기 (2026-12-19)

문은 reports/숲과 바닷가에 알맞은 모델 찾기.md 의 "문"(재기 전에 고정)과 같음. 구역마다 한 방법을 모든 종에 쓰고, 문을 넘는 종의 수를 셈.

후보(설정은 재기 전에 정한 값 하나):
- now_add  : 지금 방법. 종마다 방향 묶은 더하기 꼴 부스팅(앞 글의 "마")
- now_addw : 지금 방법에 장소마다 고른 무게(앞 글의 "바")
- jnn      : 구역 자료의 모든 종을 함께 배우는 신경망(냇가 물고기에서 쓴 꼴: 256-256, 드롭아웃 0.2, 씨앗 둘 평균)을 선생으로,
             종마다 방향 묶은 더하기 꼴 나무 학생에게 증류. 학생은 학습 행 + 판 모음의 판 3,000개에서 선생의 로짓을 따라 배움
             숲은 새와 포유류를 한 몸통에서 함께 배움(행마다 그 무리의 종만 손실에 넣음)
- jnn_wide : jnn 에 판 밖의 고정 조건을 입력으로 더함(숲: 높이, 경사, 기복, 골짜기 / 게: 물기, 유기물, 조간대 높이). 맞힐 때는 고정값
- gam      : 형태를 묶은 가법 로지스틱(구간 선형 스플라인, 문헌 방향이면 단조, L2 벌 0.01)
- shrink   : 수축 섞기. now_add 의 로짓과 문헌 규칙을 표준화해 n/(n+50) 무게로 섞음
- occ      : 점유 모델(바닷가 새만. 장소마다 되풀이 방문으로 발견 확률을 뗌)
- pfn      : TabPFN v2 선생(문 1만. tabpfn_teacher.py 가 낸 값을 읽음)

쓰는 법: python find_models.py <forest|coast> <저장소 맨 위> <후보,후보,...> [--dump]
나오는 것: model/zone_fit/results/find_<zone>.json (후보마다 종마다 문 다섯의 값), --dump 이면 results/pfn_in_<zone>.npz
"""
import sys, json, time, os
from pathlib import Path
import numpy as np, pandas as pd
os.environ.setdefault("OMP_NUM_THREADS", "4")
import torch, torch.nn as nn
from sklearn.ensemble import HistGradientBoostingClassifier as HGC, HistGradientBoostingRegressor as HGR
from scipy.optimize import minimize
torch.set_num_threads(4)

ZONE, ROOT = sys.argv[1], Path(sys.argv[2]); CANDS = sys.argv[3].split(","); DUMP = "--dump" in sys.argv
sys.path.insert(0, str(ROOT / "model/zone_fit")); import zone_fit as zf  # noqa
RES = ROOT / "model/zone_fit/results"; RES.mkdir(parents=True, exist_ok=True)
t0 = time.time()
def log(*a): print(*a, f"[{time.time() - t0:.0f}s]", flush=True)
SEEDS = range(10); K = 5
FOREST_CACHE = Path.home() / "Desktop/dev/깃들/model/forest/cache"
COAST_OUT = Path.home() / "gitdeul_pipeline/model/coast/exp/out"


class Src:
    """한 자료. X: 게임 꼴 땅 입력(행 x 땅 열), E: 조사 조건, Estd_row: 행마다 맞힐 때 쓰는 표준 조사 조건,
    Y: 행 x 모든 종, M: 행 x 종(그 행에서 그 종을 셀 수 있는가), groups: 행마다 무리(접기는 무리마다 따로 셈)"""
    pass


# ------------------------------------------------------------------ 자료
ISDM = "--isdm" in sys.argv   # 통합 모델 국내 몫(12월 20일, `남은 두 안 해 보기 (계획).md`): 조사 조건에 eBird, GBIF 두 열을 더하고 새 행을 배움에만 씀
def bid_of(lat, lon, km=50):   # zf.blocks 와 같은 50km 블록 번호
    x = np.asarray(lon) * np.cos(np.radians(36.5)) * 111.32; y = np.asarray(lat) * 110.57
    return np.floor(x / km).astype(int) * 10000 + np.floor(y / km).astype(int)


def forest():
    LAND = ["숲", "풀덤불", "농경지", "건물", "습지", "물"]
    T2L = {"broadleaf": "숲", "conifer": "숲", "valley": "숲", "clearing": "풀덤불"}
    WU = ["1", "5"]; L12 = [f"{k}_{w}" for w in WU for k in LAND]
    ev = pd.read_parquet(FOREST_CACHE / "events.parquet"); L = pd.read_parquet(FOREST_CACHE / "land.parquet"); d = np.load(FOREST_CACHE / "Y.npz"); sp = pd.read_csv(FOREST_CACHE / "species.csv")
    ev = ev.merge(L, on=["cx", "cy"], how="left")
    LANDK = ["숲", "풀덤불", "농경지", "건물", "맨땅", "습지", "물", "바다"]; LC = [f"{k}_{w}" for w in WU for k in LANDK]
    TOPO = {"높이_1": 1000, "경사_1": 30, "기복_1": 200, "골짜기": 200}
    s = Src(); s.name = "forest"; parts = []
    for grp in ("bird", "mammal"):
        ok = ev[LC].notna().all(1).values & (ev["valid_1"].values > 0.5) & (ev.grp == grp).values
        D = ev[ok].reset_index(drop=True); dd = D.doy.values / 365.0
        E = np.c_[np.log(D.nsp.values), np.log(D.nrec.values), dd, dd ** 2, (D.src == "knps").values, (D.src == "nes4").values, np.full(len(D), grp == "bird")].astype(np.float32)
        md = np.median(dd); Es = np.array([np.log(np.median(D.nsp.values)), np.log(np.median(D.nrec.values)), md, md ** 2, 0, 0, grp == "bird"], np.float32)
        W = 1.0 / D.groupby(["cx", "cy"])["cx"].transform("size").values
        parts.append((grp, D, E, Es, W, np.where(ok)[0]))
    D = pd.concat([p[1] for p in parts], ignore_index=True)
    s.X = D[L12].values.astype(np.float32); s.E = np.r_[parts[0][2], parts[1][2]]
    s.Estd_row = np.r_[np.tile(parts[0][3], (len(parts[0][1]), 1)), np.tile(parts[1][3], (len(parts[1][1]), 1))]
    s.Estd_g = {"bird": parts[0][3], "mammal": parts[1][3]}
    s.W = np.r_[parts[0][4], parts[1][4]]
    s.groups = np.r_[np.full(len(parts[0][1]), "bird"), np.full(len(parts[1][1]), "mammal")]
    s.Y = np.r_[d["Y"][parts[0][5]], d["Y"][parts[1][5]]].astype(np.float32)
    s.M = (sp.grp.values[None, :] == s.groups[:, None])
    s.spnames = sp.sp.tolist(); s.lat, s.lon = D.lat.values, D.lon.values
    s.cx = D.cx.values; s.cy = D.cy.values
    nb = np.zeros(len(D), int)
    for gname in ("bird", "mammal"):
        m_ = s.groups == gname; nb[m_] = pd.qcut(D.nsp.values[m_], 3, labels=False, duplicates="drop")
    s.strata = D.src.astype(str).values + "|" + nb.astype(str)
    # 판 밖 고정 조건(jnn_wide): 숲이 70% 넘는 1km 칸의 가운데 값으로 고정
    s.XO = np.c_[[D[k].values / v for k, v in TOPO.items()]].T.astype(np.float32); s.XO = np.nan_to_num(s.XO, nan=np.nanmedian(s.XO))
    fm = D["숲_1"].values >= 0.7; s.XO_fix = np.median(s.XO[fm], 0); s.XO_names = list(TOPO)
    s.land_cols = {w: [L12.index(f"{k}_{w}") for k in LAND] for w in WU}
    s.rule_cols = [L12.index(f"{k}_5") for k in LAND]   # 검증표와 같음: 문헌 규칙은 5km 몫
    s.WU = WU; s.LAND = LAND; s.T2L = T2L; s.L12 = L12; s.landscape = True
    targets = [("scopsowl", "소쩍새"), ("hawkowl", "솔부엉이"), ("badger", "오소리"), ("roedeer", "노루"), ("chipmunk", "다람쥐"), ("redsquirrel", "청설모"), ("hare", "멧토끼")]
    s.targets = [(g, n, s.spnames.index(n)) for g, n in targets]
    s.bid = bid_of(s.lat, s.lon)
    if ISDM:
        z2 = np.zeros((len(s.E), 2), np.float32); s.E = np.c_[s.E, z2]; s.Estd_row = np.c_[s.Estd_row, z2]
        s.Estd_g = {k: np.r_[v, 0, 0].astype(np.float32) for k, v in s.Estd_g.items()}
        A = pd.read_parquet(FOREST_CACHE / "isdm_rows.parquet"); AY = np.load(FOREST_CACHE / "isdm_Y.npz")["Y"]
        A = A.merge(pd.read_parquet(FOREST_CACHE / "isdm_land.parquet").drop(columns=["lat", "lon"], errors="ignore"), on=["cx", "cy"], how="left")
        ok = A[LC].notna().all(1).values & (A["valid_1"].values > 0.5); A = A[ok].reset_index(drop=True); AY = AY[ok]
        dd = A.doy.values / 365.0
        s.aX = A[L12].values.astype(np.float32); s.aY = AY.astype(np.float32); s.agrp = A.grp.values; s.abid = bid_of(A.lat.values, A.lon.values)
        s.aE = np.c_[np.log(np.maximum(A.nsp.values, 1)), np.log(np.maximum(A.nrec.values, 1)), dd, dd ** 2, np.zeros(len(A)), np.zeros(len(A)), (A.grp == "bird").values, (A.src == "ebird").values, (A.src == "gbif").values].astype(np.float32)
        log("통합 새 행", len(A), A.groupby("src").size().to_dict(), {n: int(AY[:, s.spnames.index(n)].sum()) for _, n in targets})
    return [s], LAND, T2L


FRAME5 = "--frame=amount5" in sys.argv   # 곁 시험(12월 20일): 모래 언덕을 맨땅(WorldCover bare)으로 떼어 양식장·염전과 가름
def coast():
    LAND = ["펄", "섞인 바닥", "모래", "갯벌 밖"]
    T2L = {"mud": "펄", "mixed": "섞인 바닥", "sand": "모래", "dune": "갯벌 밖", "farmflat": "갯벌 밖"}
    if FRAME5:
        LAND = ["펄", "섞인 바닥", "모래", "모래 언덕", "갯벌 밖 땅"]
        T2L = {"mud": "펄", "mixed": "섞인 바닥", "sand": "모래", "dune": "모래 언덕", "farmflat": "갯벌 밖 땅"}
    def fx5(df):
        base = np.c_[df[["f_mud", "f_mixed", "f_sand"]].values * df.flat_1.values[:, None]]
        if not FRAME5: return np.c_[base, 1 - df.flat_1.values].astype(np.float32)
        bare = np.clip(df.bare_1.values, 0, 1 - df.flat_1.values)
        return np.c_[base, bare, 1 - df.flat_1.values - bare].astype(np.float32)
    NL = len(LAND)
    # 게: 조사선-해
    u = pd.read_parquet(COAST_OUT / "flat.parquet"); Zc = np.load(COAST_OUT / "flat_Y.npz", allow_pickle=True); SPc = list(Zc["sp"]); Yc = Zc["Y"].astype(np.float32)
    g = u.groupby(["yr", "line"]).indices; ix = list(g.values())
    c = Src(); c.name = "crab"
    c.X = np.array([[float((u.tile.values[i] == t).mean()) for t in ("mud", "mixed", "sand")] + [0.0] * (NL - 3) for i in ix], np.float32)
    c.Y = np.stack([Yc[i].max(0) for i in ix]); keep = c.Y.sum(0) >= 10; c.Y = c.Y[:, keep]; c.spnames = [s_ for s_, k in zip(SPc, keep) if k]
    c.lat = np.array([u.lat.values[i].mean() for i in ix]); c.lon = np.array([u.lon.values[i].mean() for i in ix])
    c.E = np.zeros((len(ix), 0), np.float32); c.Estd_row = c.E.copy(); c.Estd_g = {"crab": np.zeros(0, np.float32)}
    c.W = np.ones(len(ix)); c.groups = np.full(len(ix), "crab"); c.M = np.ones(c.Y.shape, bool)
    c.cx = np.arange(len(ix)); c.cy = np.zeros(len(ix))
    OC = ["moist", "organic", "lv"]
    c.XO = np.array([[np.nanmean(u[k].values[i]) for k in OC] for i in ix], np.float32); c.XO = np.where(np.isnan(c.XO), np.nanmedian(c.XO, 0), c.XO)
    c.XO_fix = np.median(c.XO, 0); c.XO_names = ["물기", "유기물", "조간대 높이"]
    c.land_cols = {"1": list(range(NL))}; c.rule_cols = list(range(NL)); c.WU = ["1"]; c.LAND = LAND; c.T2L = T2L; c.L12 = LAND; c.landscape = False
    c.targets = [(gid, n, c.spnames.index(n)) for gid, n in [("fiddler", "농게"), ("mudcrab", "칠게"), ("sandbubbler", "엽낭게"), ("ghostcrab", "달랑게")]]
    # 새: 둘레 10km 에 갯벌 정점이 있는 가을 방문
    ev = pd.read_parquet(COAST_OUT / "birds_events.parquet"); Zb = np.load(COAST_OUT / "birds_Y.npz", allow_pickle=True); SPb = list(Zb["sp"]); Yb = Zb["Y"].astype(np.float32)
    k_ = (ev.f_has == 1).values; ev = ev[k_].reset_index(drop=True); Yb = Yb[k_]
    b = Src(); b.name = "bird"
    b.X = fx5(ev)
    b.E = ev[["doy", "lognsp"]].values.astype(np.float32); es = np.median(b.E, 0); b.Estd_row = np.tile(es, (len(ev), 1)); b.Estd_g = {"bird": es}
    keep = Yb.sum(0) >= 10; b.Y = Yb[:, keep]; b.spnames = [s_ for s_, k in zip(SPb, keep) if k]
    b.W = 1.0 / ev.groupby("loc")["loc"].transform("size").values; b.groups = np.full(len(ev), "bird"); b.M = np.ones(b.Y.shape, bool)
    b.lat, b.lon = ev.lat.values, ev.lon.values; b.loc = ev["loc"].values
    b.strata = pd.qcut(ev.nsp.values, 3, labels=False, duplicates="drop").astype(str)
    b.XO = np.zeros((len(ev), 0), np.float32); b.XO_fix = np.zeros(0, np.float32); b.XO_names = []
    b.land_cols = {"1": list(range(NL))}; b.rule_cols = list(range(NL)); b.WU = ["1"]; b.LAND = LAND; b.T2L = T2L; b.L12 = LAND; b.landscape = False
    b.targets = [(gid, n, b.spnames.index(sci)) for gid, n, sci in [("spoonbill", "저어새", "Platalea minor"), ("heron", "왜가리", "Ardea cinerea"), ("spoonbillsandpiper", "넓적부리도요", "Calidris pygmaea")]]
    # 풀: 염생식물 정점-해(halophyte_build.py). 입력은 새와 같은 꼴, 조사 조건은 쓰지 않음(게와 같음)
    hu = pd.read_parquet(COAST_OUT / "halophyte_units.parquet"); Zh = np.load(COAST_OUT / "halophyte_Y.npz", allow_pickle=True)
    k_ = (hu.f_has == 1).values & hu.flat_1.notna().values; hu = hu[k_].reset_index(drop=True)
    h = Src(); h.name = "plant"
    h.X = fx5(hu)
    h.Y = Zh["Y"][k_].astype(np.float32); h.spnames = list(Zh["sp"])
    h.E = np.zeros((len(hu), 0), np.float32); h.Estd_row = h.E.copy(); h.Estd_g = {"plant": np.zeros(0, np.float32)}
    h.W = 1.0 / hu.groupby("stnCd")["stnCd"].transform("size").values; h.groups = np.full(len(hu), "plant"); h.M = np.ones(h.Y.shape, bool)
    h.lat, h.lon = hu.lat.values, hu.lon.values; h.cx = np.arange(len(hu)); h.cy = np.zeros(len(hu))
    h.XO = np.zeros((len(hu), 0), np.float32); h.XO_fix = np.zeros(0, np.float32); h.XO_names = []
    h.land_cols = {"1": list(range(NL))}; h.rule_cols = list(range(NL)); h.WU = ["1"]; h.LAND = LAND; h.T2L = T2L; h.L12 = LAND; h.landscape = False
    h.targets = [(gid, n, h.spnames.index(n)) for gid, n in [("rugosa", "해당화"), ("reed", "갈대"), ("suaeda", "칠면초")]]
    return [c, b, h], LAND, T2L

APPHP = {}; APPDIR = {}   # 들녘, 냇가: 앱과 같은 꼴(12월 20일, `판의 입력 늘리기 (계획).md` 덧붙인 계획)
def field():
    sys.path.insert(0, str(Path.home() / "gitdeul_pipeline/model/scripts")); import feat as ft   # noqa
    v, Yf, SP, _ = ft.load(); LAND = list(ft.LAND); WU = ["1", "5"]; L12 = ft.cols(WU)
    tiles = [t for t in ft.TILE2LAND]; T2L = dict(ft.TILE2LAND)
    s = Src(); s.name = "field"; s.X = v[L12].values.astype(np.float32); s.E = ft.effort(v).astype(np.float32)
    nspm = float(np.median(v.nsp.values)); es = ft.std_effort(1, nspm)[0].astype(np.float32)
    s.Estd_row = np.tile(es, (len(v), 1)); s.Estd_g = {"bird": es}; s.W = np.ones(len(v)); s.groups = np.full(len(v), "bird")
    s.Y = Yf.astype(np.float32); s.M = np.ones(s.Y.shape, bool); s.spnames = SP; s.lat, s.lon = v.lat.values, v.lon.values
    s.cx = pd.factorize(v["loc"])[0]; s.cy = np.zeros(len(v))
    s.XO = np.zeros((len(v), 0), np.float32); s.XO_fix = np.zeros(0, np.float32); s.XO_names = []
    s.land_cols = {w: [L12.index(f"{k}_{w}") for k in LAND] for w in WU}; s.rule_cols = [L12.index(f"{k}_5") for k in LAND]
    s.WU = WU; s.LAND = LAND; s.T2L = T2L; s.L12 = L12; s.landscape = True
    s.targets = [(g, n, SP.index(sci)) for g, (sci, n) in ft.FIELD.items()]
    APPHP.update(max_iter=80, learning_rate=0.1, max_leaf_nodes=6, l2_regularization=1.0, min_samples_leaf=40, random_state=0); APPDIR.update(ft.DIRS)
    return [s], LAND, T2L


def stream():
    work = Path.home() / "Desktop/dev/깃들/넘길_자료/나영_자료/냇가/생물측정망_정리표"
    S_ = pd.read_csv(work / "fish_site_feats.csv")
    F = pd.read_csv(work / "biomon_fish.csv.gz", dtype=str); F = F[F.zone == "river"]
    G = pd.read_csv(work / "biomon_fish_grade.csv.gz", dtype=str); G = G[G.zone == "river"]
    for d in (F, G):
        d["code"] = d.code.str.strip(); d["year"] = d.year.astype(float).astype(int); d["round"] = d["round"].astype(float).astype(int)
    F = F[F.kor.fillna("").str.strip() != ""]; F["kor"] = F.kor.str.strip()
    U = G[["code", "year", "round", "basin", "midbasin"]].drop_duplicates(["code", "year", "round"])
    wf = F[["code", "year", "round"]].drop_duplicates(); wf["hasfish"] = 1
    U = U.merge(wf, on=["code", "year", "round"], how="left"); U = U[U.hasfish == 1].drop(columns="hasfish")
    U = U.merge(S_, on="code", how="inner").reset_index(drop=True)   # stream_fish.py 와 같음
    LAND = ["숲", "풀밭", "농경지", "건물", "물", "바다"]; GRP = {"숲": ["숲"], "풀밭": ["풀밭", "관목", "맨땅"], "농경지": ["농경지"], "건물": ["건물"], "물": ["내륙물", "습지"], "바다": ["바다"]}
    WU = ["1", "5"]; L12 = [f"{k}_{w}" for w in WU for k in LAND]
    X = np.c_[[U[[f"{a}_{w}km" for a in GRP[k]]].sum(1).values for w in WU for k in LAND]].T
    T2L = {"bankwood": "숲", "farm": "농경지", "village": "건물", "weir": "물"}
    pres = {k: set(map(tuple, g[["code", "year", "round"]].values)) for k, g in F.groupby("kor")}; keys = list(map(tuple, U[["code", "year", "round"]].values))
    SPC = [("eoreumchi", "어름치", {"건물": -1, "농경지": -1, "숲": 1, "물": -1}), ("gamdol", "감돌고기", {"물": -1}), ("ssogari", "쏘가리", {}), ("ayu", "은어", {"물": -1}),
           ("pirami", "피라미", {}), ("galgyeoni", "참갈겨니", {}), ("beodeulchi", "버들치", {})]   # stream_fish.py 의 SPECIES 와 같음
    s = Src(); s.name = "stream"; s.X = X.astype(np.float32); s.E = U[["round"]].values.astype(np.float32); es = np.array([1.0], np.float32)
    s.Estd_row = np.tile(es, (len(U), 1)); s.Estd_g = {"fish": es}; s.W = np.ones(len(U)); s.groups = np.full(len(U), "fish")
    s.Y = np.array([[k in pres.get(n, set()) for k in keys] for _, n, _ in SPC], np.float32).T; s.M = np.ones(s.Y.shape, bool); s.spnames = [n for _, n, _ in SPC]
    s.lat, s.lon = U.lat.values, U.lon.values; s.cx = pd.factorize(U.code)[0]; s.cy = np.zeros(len(U))
    s.XO = np.zeros((len(U), 0), np.float32); s.XO_fix = np.zeros(0, np.float32); s.XO_names = []
    s.land_cols = {w: [L12.index(f"{k}_{w}") for k in LAND] for w in WU}; s.rule_cols = [L12.index(f"{k}_5") for k in LAND]
    s.WU = WU; s.LAND = LAND; s.T2L = T2L; s.L12 = L12; s.landscape = True
    s.targets = [(g, n, i) for i, (g, n, _) in enumerate(SPC)]
    APPHP.update(max_iter=300, learning_rate=0.05, max_leaf_nodes=15, l2_regularization=1.0, random_state=0); APPDIR.update({g: d for g, _, d in SPC})
    return [s], LAND, T2L


SRCS, LAND, T2L = {"forest": forest, "coast": coast, "field": field, "stream": stream}[ZONE]()
AEF = "--aef" in sys.argv   # 위성 임베딩 선생(12월 20일, `남은 두 안 해 보기 (계획).md`의 "허락 뒤 못 박은 것")
if AEF:
    Z = np.load(Path.home() / f"Desktop/dev/깃들/data_raw/aef/aef_2023_l128_{ZONE}.npz"); pos = {k: i for i, k in enumerate(Z["key"])}; EM = Z["emb"]
    if ZONE == "forest":   # 숲(12월 20일 받음): 점은 행의 자리(위경도)마다 하나
        posll = {(round(float(a), 6), round(float(b), 6)): i for i, (a, b) in enumerate(zip(Z["lat"], Z["lon"]))}
    for s_ in SRCS:
        if ZONE == "forest": s_.AE = np.array([EM[posll[(round(float(a), 6), round(float(b), 6))]] for a, b in zip(s_.lat, s_.lon)], np.float32)
        else: s_.AE = np.array([EM[pos[f"K|{s_.name}|{r}"]] for r in range(len(s_.X))], np.float32)
        log("임베딩", s_.name, "빈 행", int(np.isnan(s_.AE[:, 0]).sum()), "/", len(s_.X))
    OV = {}; BG = next((a.split("=", 1)[1] for a in sys.argv if a.startswith("--bg=")), "random")   # random: 있음 20km 안 뿌린 점, group: 같은 무리 기록
    if BG == "group":
        Zg = np.load(Path.home() / "Desktop/dev/깃들/data_raw/aef/aef_2023_l128_bg.npz"); posg = {k: i for i, k in enumerate(Zg["key"])}; EMg = Zg["emb"]
    for ko in (("넓적부리도요", "달랑게") if ZONE == "coast" else ()):
        pk = [k for k in Z["key"] if k.startswith(f"O|{ko}|")]
        if BG == "group":
            gk = [k for k in Zg["key"] if k.startswith(f"G|{ko}|")]
            A_ = np.r_[np.array([EM[pos[k]] for k in pk]), np.array([EMg[posg[k]] for k in gk])]; bk = gk
        else:
            bk = [k for k in Z["key"] if k.startswith(f"B|{ko}|")]; A_ = np.array([EM[pos[k]] for k in pk + bk])
        y_ = np.r_[np.ones(len(pk)), np.zeros(len(bk))]; ok_ = ~np.isnan(A_[:, 0])
        OV[ko] = (A_[ok_].astype(np.float32), y_[ok_].astype(np.float32)); log("해외", ko, "배경", BG, "있음", int(y_[ok_].sum()), "배경", int((1 - y_[ok_]).sum()))
def tag_fit(s_, rows, nd=4):
    """터 꼬리표(12월 20일, `선생을 학생으로 옮기기 (계획).md` 나): 임베딩 64띠를 땅 입력으로 리지(알파 1)해 남은 것의 주성분 nd개. rows 로만 맞춤"""
    from sklearn.linear_model import Ridge
    from sklearn.decomposition import PCA
    L_ = s_.X[:, :len(s_.LAND) * len(s_.WU)].astype(float); A_ = s_.AE.astype(float); mu_ = np.nanmean(A_[rows], 0); A_ = np.where(np.isnan(A_), mu_, A_)
    rg = Ridge(alpha=1.0).fit(L_[rows], A_[rows]); pc = PCA(nd, random_state=0).fit(A_[rows] - rg.predict(L_[rows]))
    return lambda Lx, Ax: pc.transform(np.where(np.isnan(Ax), mu_, Ax) - rg.predict(Lx)).astype(np.float32)
TAGS = "--tag4" in sys.argv; SITE = next((a.split("=", 1)[1] for a in sys.argv if a.startswith("--site=")), None)
SITES = {"강화": (37.59, 126.45), "유부도": (36.00, 126.62), "순천만": (34.86, 127.49), "지리산": (35.33, 127.73), "속리산": (36.54, 127.87), "설악산": (38.12, 128.45)}
if TAGS:
    for s_ in SRCS:
        s_.X = np.c_[s_.X, np.zeros((len(s_.X), 4), np.float32)]; s_.L12 = list(s_.L12) + ["터1", "터2", "터3", "터4"]
CEIL = "--ceiling" in sys.argv
if CEIL:   # 가: 칸 몫으로 선생의 점수를 얼마나 맞히나(판정 없음)
    from scipy.stats import spearmanr
    LF = pd.read_parquet(next(a.split("=", 1)[1] for a in sys.argv if a.startswith("--layfile=")))
    HPC0 = dict(max_iter=120, learning_rate=0.1 if ZONE == "forest" else 0.08, max_leaf_nodes=6, l2_regularization=1.0, min_samples_leaf=40 if ZONE == "forest" else 20, random_state=0)
    out = {}
    for s_ in SRCS:
        q = LF[LF.src == s_.name].set_index("row").reindex(np.arange(len(s_.X))); LAY = q[["edge_1", "cp_1"]].values.astype(float)
        for gid, name, j in s_.targets:
            m = np.where(s_.M[:, j])[0]; y = s_.Y[m, j]; E = s_.E[m]; es = s_.Estd_g[s_.groups[m][0]]; res_ = {k: {"rho": [], "r2": []} for k in ("land", "land+lay", "land+lay+tag")}
            for sd in range(3):
                f = zf.blocks(s_.lat[m], s_.lon[m], seed=sd)
                for k in range(K):
                    tr, te = np.where(f != k)[0], np.where(f == k)[0]
                    if y[tr].sum() == 0 or len(te) < 5: continue
                    T = HGC(**HPC0).fit(np.c_[s_.AE[m][tr], E[tr]], y[tr]); z = T.decision_function(np.c_[s_.AE[m], np.tile(es, (len(m), 1))])
                    tg = tag_fit(s_, m[tr]); TG = tg(s_.X[m, :len(s_.LAND) * len(s_.WU)].astype(float), s_.AE[m].astype(float))
                    L_ = s_.X[m, :len(s_.LAND) * len(s_.WU)]
                    for key, X_ in (("land", L_), ("land+lay", np.c_[L_, LAY[m]]), ("land+lay+tag", np.c_[L_, LAY[m], TG])):
                        st = HGR(max_iter=200, learning_rate=0.05, max_leaf_nodes=15, random_state=0).fit(X_[tr], z[tr]); p_ = st.predict(X_[te])
                        res_[key]["rho"].append(float(spearmanr(p_, z[te])[0])); res_[key]["r2"].append(float(1 - ((p_ - z[te]) ** 2).sum() / (((z[te] - z[te].mean()) ** 2).sum() + 1e-12)))
            out[name] = {k: {"rho": round(float(np.nanmean(v["rho"])), 3), "r2": round(float(np.nanmean(v["r2"])), 3)} for k, v in res_.items()}
            log("천장", name, out[name])
    json.dump(out, open(RES / f"teacher_ceiling_{ZONE}.json", "w"), ensure_ascii=False, indent=1); sys.exit()
if "--sees" in sys.argv:   # 다: 선생과 터 꼬리표를 풀이 가능한 값과 견줌(재기만)
    from scipy.stats import spearmanr
    HPC0 = dict(max_iter=120, learning_rate=0.1 if ZONE == "forest" else 0.08, max_leaf_nodes=6, l2_regularization=1.0, min_samples_leaf=40 if ZONE == "forest" else 20, random_state=0)
    WC = [f"{k}_{w}" for w in ("p", "1", "5") for k in ("forest", "shrub", "grass", "crop", "built", "bare", "wet", "water", "sea")] + ["flat_1", "flat_5", "f_mud", "f_mixed", "f_sand"]
    def vars_of(s_):
        if s_.name == "forest":
            L = pd.read_parquet(FOREST_CACHE / "land.parquet"); ll = L.groupby(["lat", "lon"]).first()   # 행의 자리는 땅 칸의 가운데(land.parquet 의 lat, lon)
            cols = [c for c in L.columns if c not in ("cx", "cy", "lat", "lon", "valid_1", "valid_5") and np.issubdtype(L[c].dtype, np.number)]
            V = {c: ll.reindex(pd.MultiIndex.from_arrays([s_.lat, s_.lon]))[c].values.astype(float) for c in cols}
        elif s_.name == "crab":
            u = pd.read_parquet(COAST_OUT / "flat.parquet"); ix = list(u.groupby(["yr", "line"]).indices.values())
            V = {k: np.array([np.nanmean(u[k].values[i]) for i in ix]) for k in ("moist", "organic", "lv", "dshore", "sand", "silt", "clay", "grain")}
            for t_, nm in zip(range(3), ("mud", "mixed", "sand")): V[f"칸_{nm}"] = s_.X[:, t_]
        else:
            d = pd.read_parquet(COAST_OUT / ("birds_events.parquet" if s_.name == "bird" else "halophyte_units.parquet"))
            d = d[(d.f_has == 1).values & (d.flat_1.notna().values if s_.name == "plant" else True)].reset_index(drop=True)
            V = {k: d[k].values.astype(float) for k in WC if k in d.columns}
        V["위도"] = s_.lat; V["경도"] = s_.lon; return V
    def top(z, V, n=5):
        r = {k: spearmanr(z, v, nan_policy="omit")[0] for k, v in V.items() if np.nanstd(v) > 0}
        return [(k, round(float(x), 2)) for k, x in sorted(r.items(), key=lambda kv: -abs(kv[1]))[:n]]
    out = {}
    for s_ in SRCS:
        V = vars_of(s_); nl_ = len(s_.LAND) * len(s_.WU)
        TG = tag_fit(s_, np.arange(len(s_.X)))(s_.X[:, :nl_].astype(float), s_.AE.astype(float))
        out[s_.name] = {"tags": {f"터{d + 1}": top(TG[:, d], V) for d in range(4)}, "teacher": {}}
        for gid, name, j in s_.targets:
            if ZONE == "coast" and name not in ("농게", "칠면초", "해당화", "갈대"): continue
            m = np.where(s_.M[:, j])[0]; y = s_.Y[m, j]; E = s_.E[m]; es = s_.Estd_g[s_.groups[m][0]]; z = np.full(len(m), np.nan)
            f = zf.blocks(s_.lat[m], s_.lon[m], seed=0)
            for k in range(K):
                tr, te = np.where(f != k)[0], np.where(f == k)[0]
                if y[tr].sum() == 0 or len(te) == 0: continue
                T = HGC(**HPC0).fit(np.c_[s_.AE[m][tr], E[tr]], y[tr]); z[te] = T.decision_function(np.c_[s_.AE[m][te], np.tile(es, (len(te), 1))])
            Vm = {k: v[m] for k, v in V.items()}
            out[s_.name]["teacher"][name] = {"vars": top(z, Vm, 6), "tags": [(f"터{d + 1}", round(float(spearmanr(z, TG[m, d], nan_policy="omit")[0]), 2)) for d in range(4)]}
        log("견줌", s_.name, json.dumps(out[s_.name], ensure_ascii=False)[:1500])
    json.dump(out, open(RES / f"teacher_sees_{ZONE}.json", "w"), ensure_ascii=False, indent=1); sys.exit()
ONLY = next((a.split("=", 1)[1] for a in sys.argv if a.startswith("--src=")), None)   # 한 자료만 잴 때(풀을 나중에 더함)
PTS = next((a.split("=", 1)[1] for a in sys.argv if a.startswith("--points=")), None)   # 위성 임베딩을 붙일 행의 자리를 적고 멈춤
if PTS:
    pd.concat([pd.DataFrame({"src": s_.name, "row": np.arange(len(s_.X)), "lat": s_.lat, "lon": s_.lon}) for s_ in SRCS]).to_csv(PTS, index=False); print("자리", PTS); sys.exit()
game = zf.Game(ROOT / "godot", ZONE)
# 판의 입력 늘리기(12월 20일, `reports/판의 입력 늘리기 (계획).md`): --walk 는 놓임이 있는 판 모음, --layout=<축척> 은 놓임 변수 셋을 입력에 더함
WALK = "--walk" in sys.argv or any(a.startswith("--layout=") for a in sys.argv)
LAYOUT = next((a.split("=", 1)[1] for a in sys.argv if a.startswith("--layout=")), None)
LAYN = ["가장자리", "큰 덩어리", "가운데-둘레"]
LAY2 = "--lay2" in sys.argv   # 둘째 시도(12월 20일, `판의 입력 늘리기 (계획).md` "둘째 시도"): 큰 덩어리를 빼고, 둘을 자료 1~99%로 자르고, GAM 에서는 곧은 줄
if LAYOUT:
    LF = pd.read_parquet(next(a.split("=", 1)[1] for a in sys.argv if a.startswith("--layfile=")))
    if LAY2:
        LAYN = ["가장자리", "가운데-둘레"]; CLIP = np.quantile(LF[[f"edge_{LAYOUT}", f"cp_{LAYOUT}"]].values, [0.01, 0.99], axis=0)
    for s_ in SRCS:
        q = LF[LF.src == s_.name].set_index("row").reindex(np.arange(len(s_.X)))
        A_ = q[[f"edge_{LAYOUT}", f"big_{LAYOUT}", f"cp_{LAYOUT}"]].values.astype(np.float32)
        if LAY2: A_ = np.clip(A_[:, [0, 2]], CLIP[0], CLIP[1]).astype(np.float32)
        assert not np.isnan(A_).any(), s_.name
        s_.X = np.c_[s_.X, A_]; s_.L12 = list(s_.L12) + LAYN
        log("놓임", s_.name, "축척", LAYOUT, "km", "평균", np.round(A_.mean(0), 3).tolist())
for s in SRCS:
    s.folds = {}
    for sd in SEEDS:
        f = np.zeros(len(s.X), int)
        for gname in np.unique(s.groups):
            m = s.groups == gname; f[m] = zf.blocks(s.lat[m], s.lon[m], seed=sd)
        s.folds[sd] = f
    log(s.name, "행", len(s.X), "종", s.Y.shape[1], "대상", [t[1] for t in s.targets])


def strat_auc(s, m, y, p):
    """곁 값(제미나이 안 2의 확인): 같은 조사 출처와 종 수 구간 안에서만 있음과 없음을 견준 AUC 의 평균(행 수 무게)"""
    st_ = getattr(s, "strata", None)
    if st_ is None: return None
    st_ = st_[m]; a = []; w = []
    for k in np.unique(st_):
        q = st_ == k
        if 5 <= y[q].sum() <= q.sum() - 5: a.append(zf.auc(y[q], p[q])); w.append(q.sum())
    return round(float(np.average(a, weights=w)), 4) if a else None


def mono_of(gid):
    d = {}
    for t, sg in game.lit_rows(gid, T2L): d[T2L[t]] = sg
    return d


def cst_land(s, mono):
    c = [0] * len(s.L12)
    for k, v in (mono or {}).items():
        for w in s.WU: c[s.land_cols[w][LAND.index(k)]] = v
    return c


def rule_of(s, gid, X):
    lines = game.rule_lines(gid, T2L)
    return sum(X[:, s.rule_cols[LAND.index(k)]] * v for k, v in lines.items()) if lines else np.zeros(len(X))


# ------------------------------------------------------------------ 판 모음
if WALK:
    import layout_feats as lf
    _bc = json.load(open(ROOT / "godot/data/base.json"))["zoneCfg"][ZONE]
    L0 = lf.board_layout(_bc["start"], game.tiles, _bc["base"]); LB_, I, J, WD = lf.walks(L0, len(game.tiles))
    B = np.stack([(LB_ == t).sum(1) for t in range(len(game.tiles))], 1).astype(np.int16); st = B[0]
    LBF = lf.feats(np.isin(LB_, [game.tiles.index(t) for t in lf.GROUP[ZONE] if t in game.tiles])).astype(np.float32)
else:
    B, st = game.boards(); I, J = zf.neighbours(B)
SH, noland = zf.shares(B, game.tiles, T2L, LAND)
# 기록 범위의 기준점(앞 글과 같음): 숲은 두 무리의 1km 칸을 합침, 바닷가는 게 판과 새 방문을 합침
if ZONE in ("forest", "field", "stream"):
    s_ = SRCS[0]; cdf = pd.DataFrame({"cx": s_.cx, "cy": s_.cy}).drop_duplicates(); REF = s_.X[cdf.index.values].astype(float)
    REF, ui = np.unique(REF, axis=0, return_index=True); RFOLD = zf.blocks(s_.lat[cdf.index.values][ui], s_.lon[cdf.index.values][ui])
else:
    REF = np.r_[SRCS[0].X, SRCS[1].X].astype(float); RFOLD = np.r_[zf.blocks(SRCS[0].lat, SRCS[0].lon), zf.blocks(SRCS[1].lat, SRCS[1].lon)]
if WALK: i0 = 0; dist = WD
else: i0 = int(np.nonzero((B == st).all(1))[0][0]); dist = np.abs(B - st).sum(1) // 2
log("판 모음", len(B), "이웃 짝", len(I))
def board_X(s):
    X_ = np.c_[SH, SH].astype(np.float32) if s.landscape else SH.astype(np.float32)
    if LAYOUT and LAY2: return np.c_[X_, np.clip(LBF[:, [0, 2]], CLIP[0], CLIP[1])].astype(np.float32)
    return np.c_[X_, LBF] if LAYOUT else X_
LITV = {}
ITEMS = {a.split("=", 1)[1].split(":")[0]: int(a.split(":")[1]) for a in sys.argv if a.startswith("--items=")}   # 곁 셈: 모든 판에 아이템을 놓았다고 봄(문은 그대로)
def lit_vec(gid):
    if gid not in LITV: LITV[gid] = np.array([game.lit_part(gid, {**dict(zip(game.tiles, b.tolist())), **{"@" + k: v for k, v in ITEMS.items()}}, T2L) for b in B])
    return LITV[gid]
BSUB = np.random.default_rng(0).choice(len(B), min(3000, len(B)), replace=False)


# ------------------------------------------------------------------ 방법: fit(s, tr) -> dec(j, X) (땅 입력만, 조사 조건은 표준값)
HPC = dict(max_iter=120, learning_rate=0.1 if ZONE == "forest" else 0.08, max_leaf_nodes=6, l2_regularization=1.0, min_samples_leaf=40 if ZONE == "forest" else 20, random_state=0)
HPS = dict(max_iter=200, learning_rate=0.05, max_leaf_nodes=6, l2_regularization=1.0, min_samples_leaf=40, random_state=0)


def estd_of(s, j):
    g = s.groups[s.M[:, j]][0]; return s.Estd_g[g]


class PerSpecies:  # noqa
    """now_add, now_addw, shrink, gam, occ: 종마다 따로 배움"""
    def __init__(self, cand): self.cand = cand
    def fit(self, s, tr, targets):
        self.m = {}
        for gid, name, j in targets:
            r = tr[s.M[tr, j]]; mono = mono_of(gid) or None; es = estd_of(s, j)
            X, E, y = s.X[r], s.E[r], s.Y[r, j]
            if self.cand == "isdm_add":   # 가린 블록(이 접기의 tr 밖 조사 행 블록, 같은 무리)의 새 행은 뺌
                g = s.groups[s.M[:, j]][0]; out_b = set(s.bid[np.setdiff1d(np.where(s.groups == g)[0], tr)].tolist())
                ka = (s.agrp == g) & ~np.isin(s.abid, list(out_b))
                X, E, y = np.r_[X, s.aX[ka]], np.r_[E, s.aE[ka]], np.r_[y, s.aY[ka, j]]
            if self.cand in ("now_add", "now_addw", "shrink", "isdm_add"):
                n = X.shape[1] + E.shape[1]; cst = None if mono is None else cst_land(s, mono) + [0] * E.shape[1]
                m = HGC(monotonic_cst=cst, interaction_cst=[[i] for i in range(n)], **HPC).fit(np.c_[X, E], y, sample_weight=s.W[r] if self.cand == "now_addw" else None)
                f = (lambda Xp, m=m, es=es: m.decision_function(np.c_[Xp, np.tile(es, (len(Xp), 1))]))
                if self.cand == "shrink":
                    zm = f(X); rr = rule_of(s, gid, X); w = y.sum() / (y.sum() + 50.0)
                    mm, sm, mr, sr = zm.mean(), zm.std() + 1e-9, rr.mean(), rr.std() + 1e-9
                    self.parts = getattr(self, "parts", {}); self.parts[j] = (m, es, w, mm, sm, mr, sr)
                    f = (lambda Xp, f=f, gid=gid, w=w, a=(mm, sm, mr, sr): w * (f(Xp) - a[0]) / a[1] + (1 - w) * (rule_of(s, gid, Xp) - a[2]) / a[3])
            elif self.cand == "app":   # 들녘, 냇가의 앱과 같은 꼴. 방향은 앱의 것(땅 이름이 같은 모든 창), 놓임 변수와 조사 조건은 묶지 않음
                d_ = APPDIR.get(gid, {}); cst = [d_.get(c.split("_")[0], 0) if c.split("_")[0] in LAND else 0 for c in s.L12] + [0] * E.shape[1]
                m = HGC(monotonic_cst=cst, **APPHP).fit(np.c_[X, E], y)
                f = (lambda Xp, m=m, es=es: m.decision_function(np.c_[Xp, np.tile(es, (len(Xp), 1))]))
            elif self.cand == "gam":
                f = Gam(s, mono).fit(X, E, y).dec_fn(es)
            elif self.cand == "occ":
                f = Occ(s, mono).fit(X, E, y, s.loc[r]).dec_fn()
            self.m[j] = f
        return self
    def dec(self, j, X): return self.m[j](X)


class Gam:
    """구간 선형 스플라인 가법 로지스틱. 땅 입력마다 사분위 매듭의 오름 경사 조각(0에서 1). 문헌 방향이면 계수 부호를 묶어 단조"""
    def __init__(self, s, mono): self.s = s; self.mono = mono or {}
    def basis(self, X):
        cols = []
        for i, kn in enumerate(self.kn):
            for a, b in zip(kn[:-1], kn[1:]): cols.append(np.clip((X[:, i] - a) / (b - a), 0, 1))
        return np.array(cols).T if cols else np.zeros((len(X), 0))
    def fit(self, X, E, y):
        s = self.s; self.kn = []; sign = []
        dirs = cst_land(s, self.mono)
        for i in range(X.shape[1]):
            kn = np.unique(np.quantile(X[:, i], [0, .25, .5, .75, 1]))
            if LAY2 and LAYOUT and s.L12[i] in LAYN: kn = np.unique([X[:, i].min(), X[:, i].max()])   # 둘째 시도: 놓임은 곧은 줄 하나
            if len(kn) < 2: kn = np.array([0.0, 1.0])
            self.kn.append(kn); sign += [dirs[i]] * (len(kn) - 1)
        Bm = self.basis(X); self.emu = E.mean(0) if E.shape[1] else np.zeros(0); self.esd = E.std(0) + 1e-9 if E.shape[1] else np.zeros(0)
        Z = np.c_[np.ones(len(X)), Bm, (E - self.emu) / self.esd] if E.shape[1] else np.c_[np.ones(len(X)), Bm]
        nb = Bm.shape[1]; lam = 0.01
        def obj(b):
            z = Z @ b; p = 1 / (1 + np.exp(-z))
            l = np.mean(np.logaddexp(0, z) - y * z) + lam * (b[1:] ** 2).sum()
            g = Z.T @ (p - y) / len(y); g[1:] += 2 * lam * b[1:]
            return l, g
        bounds = [(None, None)] + [((0, None) if sg > 0 else (None, 0) if sg < 0 else (None, None)) for sg in sign] + [(None, None)] * (Z.shape[1] - 1 - nb)
        self.b = minimize(obj, np.zeros(Z.shape[1]), jac=True, method="L-BFGS-B", bounds=bounds, options={"maxiter": 2000}).x
        self.nb = nb; return self
    def dec_fn(self, es):
        def f(Xp):
            z = self.b[0] + self.basis(Xp) @ self.b[1:1 + self.nb]
            if len(es): z = z + ((es - self.emu) / self.esd) @ self.b[1 + self.nb:]
            return z
        return f


class Occ:
    """한 종 점유 모델. 있을 확률 = 땅의 선형(문헌 방향이면 부호 묶음), 발견 확률 = 조사 조건의 선형. 묶음 = 장소"""
    def __init__(self, s, mono): self.s = s; self.mono = mono or {}
    def fit(self, X, E, y, loc):
        self.mu, self.sd = X.mean(0), X.std(0) + 1e-9; self.emu, self.esd = E.mean(0), E.std(0) + 1e-9
        L = torch.tensor((X - self.mu) / self.sd, dtype=torch.float32); Ee = torch.tensor((E - self.emu) / self.esd, dtype=torch.float32); yt = torch.tensor(y, dtype=torch.float32)
        ul, gi = np.unique(loc, return_inverse=True); G = len(ul); git = torch.tensor(gi)
        first = np.zeros(G, int); first[gi[::-1]] = np.arange(len(gi))[::-1]; Lg = L[torch.tensor(first)]
        sg = torch.tensor(cst_land(self.s, self.mono), dtype=torch.float32)
        torch.manual_seed(0); raw = torch.zeros(L.shape[1], requires_grad=True); ba = torch.zeros(1, requires_grad=True)
        wp = torch.zeros(Ee.shape[1], requires_grad=True); bp = torch.zeros(1, requires_grad=True)
        opt = torch.optim.Adam([raw, ba, wp, bp], lr=0.03)
        def coef(): return torch.where(sg != 0, sg * torch.nn.functional.softplus(raw), raw)
        for _ in range(500):
            opt.zero_grad(); a = Lg @ coef() + ba; pl = Ee @ wp + bp
            lp, l1p = torch.nn.functional.logsigmoid(pl), torch.nn.functional.logsigmoid(-pl)
            Sy = torch.zeros(G).index_add_(0, git, yt * lp + (1 - yt) * l1p); S0 = torch.zeros(G).index_add_(0, git, l1p)
            det = torch.zeros(G).index_add_(0, git, yt) > 0
            ll = torch.where(det, torch.nn.functional.logsigmoid(a) + Sy, torch.logaddexp(torch.nn.functional.logsigmoid(a) + S0, torch.nn.functional.logsigmoid(-a))).sum()
            loss = -ll / G + 1e-3 * (raw ** 2).sum(); loss.backward(); opt.step()
        self.c = coef().detach().numpy(); self.b0 = float(ba.item()); return self
    def dec_fn(self):
        return lambda Xp: self.b0 + ((Xp - self.mu) / self.sd) @ self.c


H = 256
class MLP(nn.Module):
    def __init__(s_, i, o):
        super().__init__(); s_.trunk = nn.Sequential(nn.Linear(i, H), nn.ReLU(), nn.Dropout(0.2), nn.Linear(H, H), nn.ReLU(), nn.Dropout(0.2)); s_.head = nn.Linear(H, o)
    def forward(s_, x): return s_.head(s_.trunk(x))


class Joint:
    """jnn, jnn_wide: 공동 신경망 선생 -> 종마다 방향 묶은 더하기 꼴 학생"""
    def __init__(self, wide): self.wide = wide
    def inp(self, s, X, E, XO):
        A = np.c_[np.sqrt(np.clip(X, 0, None)), E] if not self.wide else np.c_[np.sqrt(np.clip(X, 0, None)), E, XO]
        return ((A - self.mu) / self.sd).astype(np.float32)
    def fit(self, s, tr, targets):
        A = np.c_[np.sqrt(np.clip(s.X[tr], 0, None)), s.E[tr]] if not self.wide else np.c_[np.sqrt(np.clip(s.X[tr], 0, None)), s.E[tr], s.XO[tr]]
        self.mu, self.sd = A.mean(0), A.std(0) + 1e-6
        At = torch.tensor(((A - self.mu) / self.sd).astype(np.float32)); Yt = torch.tensor(s.Y[tr]); Mt = torch.tensor(s.M[tr].astype(np.float32))
        steps = int(np.ceil(len(tr) / 256)); ep = max(40, int(np.ceil(2000 / steps)))
        self.nets = []
        for seed in range(2):
            torch.manual_seed(seed); net = MLP(A.shape[1], s.Y.shape[1]); opt = torch.optim.AdamW(net.parameters(), lr=2e-3, weight_decay=1e-4)
            for _ in range(ep):
                net.train(); pm = torch.randperm(len(At))
                for i in range(0, len(At), 256):
                    jx = pm[i:i + 256]; opt.zero_grad()
                    l = (nn.functional.binary_cross_entropy_with_logits(net(At[jx]), Yt[jx], reduction="none") * Mt[jx]).sum() / Mt[jx].sum()
                    l.backward(); opt.step()
            self.nets.append(net.eval())
        self.s = s; self.st = {}
        XB_ = board_X(s)[BSUB]
        for gid, name, j in targets:
            es = estd_of(s, j); r = tr[s.M[tr, j]]
            Xd = np.r_[s.X[r], XB_]; zt = self.teacher(j, Xd, es)
            mono = mono_of(gid) or None; nl = Xd.shape[1]
            self.st[j] = HGR(monotonic_cst=None if mono is None else cst_land(s, mono), interaction_cst=[[i] for i in range(nl)], **HPS).fit(Xd, zt)
        return self
    def teacher(self, j, X, es):
        XO = np.tile(self.s.XO_fix, (len(X), 1)); Z = torch.tensor(self.inp(self.s, X, np.tile(es, (len(X), 1)), XO))
        with torch.no_grad(): return np.mean([n(Z)[:, j].numpy() for n in self.nets], 0)
    def dec(self, j, X): return self.st[j].predict(X)
    def dec_teacher(self, j, X): return self.teacher(j, X, estd_of(self.s, j))


class ShrinkCV:
    """shrinkcv_add, shrinkcv_gam (제미나이 안 4, 12월 20일 더함): 섞는 무게를 고정 n/(n+50) 대신 종마다 학습 접기 안의 가린 지역(블록 넷)으로 고름.
    무게 후보 0, 0.25, 0.5, 0.75, 0.9, 1. 1 은 바탕 모델만, 0 은 문헌 규칙만"""
    GRID = [0.0, 0.25, 0.5, 0.75, 0.9, 1.0]
    def __init__(self, base): self.base = base
    def fit(self, s, tr, targets):
        self.s = s; self.a = {}
        fi = zf.blocks(s.lat[tr], s.lon[tr], k=4, seed=99)
        inner = {j: np.zeros(len(tr)) for _, _, j in targets}
        for k in range(4):
            a, b = tr[fi != k], np.where(fi == k)[0]
            mdl = make(self.base).fit(s, a, targets)
            for gid, name, j in targets: inner[j][b] = mdl.dec(j, s.X[tr[b]])
        self.b = make(self.base).fit(s, tr, targets)
        for gid, name, j in targets:
            mk = s.M[tr, j]; y = s.Y[tr[mk], j]; zi = inner[j][mk]; rr = rule_of(s, gid, s.X[tr[mk]])
            zf_ = self.b.dec(j, s.X[tr[mk]])
            mm, sm, mr, sr = zf_.mean(), zf_.std() + 1e-9, rr.mean(), rr.std() + 1e-9
            zi_s = (zi - zi.mean()) / (zi.std() + 1e-9); rr_s = (rr - mr) / sr
            sc = []
            for w in self.GRID:
                ok_ = [k for k in range(4) if 0 < y[fi[mk] == k].sum() < (fi[mk] == k).sum()]
                sc.append(np.mean([zf.auc(y[fi[mk] == k], (w * zi_s + (1 - w) * rr_s)[fi[mk] == k]) for k in ok_]) if ok_ else 0)
            w = self.GRID[int(np.argmax(sc))]
            self.a[j] = (gid, w, mm, sm, mr, sr)
        return self
    def dec(self, j, X):
        gid, w, mm, sm, mr, sr = self.a[j]
        return w * (self.b.dec(j, X) - mm) / sm + (1 - w) * (rule_of(self.s, gid, X) - mr) / sr


class AefStudent:
    """shrink_aefs, shrink_aefxs: 선생(HGC, 임베딩 64띠 + 조사 조건 [+ 해외 절편])의 교차 맞춤 로짓을 판 입력 학생(방향 묶은 더하기 꼴 HGR)이 배우고, 그 위에 수축 섞기 n/(n+50)"""
    def __init__(self, abroad): self.abroad = abroad
    def _tx(self, s, rows, j):
        g = s.groups[s.M[:, j]][0]; E = s.E[rows]
        return np.c_[s.AE[rows], E, np.zeros(len(rows))]
    def _teacher(self, s, rows, j, name):
        X = self._tx(s, rows, j); y = s.Y[rows, j]
        if self.abroad and name in OV:
            A_, y_ = OV[name]; es = estd_of(s, j)
            X = np.r_[X, np.c_[A_, np.tile(es, (len(A_), 1)), np.ones(len(A_))]]; y = np.r_[y, y_]
        return HGC(**HPC).fit(X, y)
    def fit(self, s, tr, targets):
        self.s = s; self.t = {}; self.st = {}; self.a = {}
        for gid, name, j in targets:
            r = tr[s.M[tr, j]]; y = s.Y[r, j]
            self.t[j] = self._teacher(s, r, j, name)
            fi = zf.blocks(s.lat[r], s.lon[r], k=4, seed=99); z = np.zeros(len(r))
            for k in range(4):
                a, b = r[fi != k], r[fi == k]
                if len(b) == 0: continue
                if s.Y[a, j].sum() == 0: z[fi == k] = -10; continue
                z[fi == k] = self._teacher(s, a, j, name).decision_function(self._tx(s, b, j))
            mono = mono_of(gid) or None; n = s.X.shape[1] + s.E.shape[1]
            cst = None if mono is None else cst_land(s, mono) + [0] * s.E.shape[1]
            st = HGR(monotonic_cst=cst, interaction_cst=[[i] for i in range(n)], **HPS).fit(np.c_[s.X[r], s.E[r]], z)
            es = estd_of(s, j); f = (lambda Xp, st=st, es=es: st.predict(np.c_[Xp, np.tile(es, (len(Xp), 1))]))
            zm = f(s.X[r]); rr = rule_of(s, gid, s.X[r])
            self.st[j] = f; self.a[j] = (gid, y.sum() / (y.sum() + 50.0), zm.mean(), zm.std() + 1e-9, rr.mean(), rr.std() + 1e-9)
        return self
    def dec(self, j, X):
        gid, w, mm, sm, mr, sr = self.a[j]
        return w * (self.st[j](X) - mm) / sm + (1 - w) * (rule_of(self.s, gid, X) - mr) / sr
    def dec_teacher_rows(self, j, rows):
        X = self._tx(self.s, rows, j); X[:, self.s.AE.shape[1]:self.s.AE.shape[1] + self.s.E.shape[1]] = estd_of(self.s, j)
        return self.t[j].decision_function(X)


class Shrink:
    """shrink_gam, shrink_jnn (첫 차례를 본 뒤 더한 것: 벗어난 것에 적음): 매끈한 바탕(gam 또는 jnn 학생)의 로짓을 문헌 규칙과 n/(n+50)으로 섞음"""
    def __init__(self, base): self.base = base
    def fit(self, s, tr, targets):
        self.b = make(self.base).fit(s, tr, targets); self.a = {}; self.s = s
        for gid, name, j in targets:
            r = tr[s.M[tr, j]]; y = s.Y[r, j]; zm = self.b.dec(j, s.X[r]); rr = rule_of(s, gid, s.X[r])
            self.a[j] = (gid, y.sum() / (y.sum() + 50.0), zm.mean(), zm.std() + 1e-9, rr.mean(), rr.std() + 1e-9)
        return self
    def dec(self, j, X):
        gid, w, mm, sm, mr, sr = self.a[j]
        return w * (self.b.dec(j, X) - mm) / sm + (1 - w) * (rule_of(self.s, gid, X) - mr) / sr


def make(cand):
    if cand in ("jnn", "jnn_wide"): return Joint(cand == "jnn_wide")
    if cand == "isdm": return PerSpecies("isdm_add")
    if cand in ("shrink_aefs", "shrink_aefxs"): return AefStudent(cand == "shrink_aefxs")
    if cand.startswith("shrink_"): return Shrink(cand.split("_", 1)[1])
    if cand.startswith("shrinkcv_"): return ShrinkCV({"add": "now_add", "gam": "gam"}[cand.split("_", 1)[1]])
    return PerSpecies(cand)


# ------------------------------------------------------------------ 덤프(TabPFN 선생용)
if DUMP:
    pack = {}
    for s in SRCS:
        for gid, name, j in s.targets:
            m = s.M[:, j]
            pack[f"{gid}_X"] = s.X[m]; pack[f"{gid}_E"] = s.E[m]; pack[f"{gid}_Es"] = estd_of(s, j); pack[f"{gid}_y"] = s.Y[m, j]
            pack[f"{gid}_folds"] = np.array([s.folds[sd][m] for sd in SEEDS])
    np.savez_compressed(RES / f"pfn_in_{ZONE}.npz", **pack); log("덤프", RES / f"pfn_in_{ZONE}.npz")
    sys.exit()


# ------------------------------------------------------------------ 재기
TAG = next((a.split("=", 1)[1] for a in sys.argv if a.startswith("--tag=")), "")
OUTF = RES / f"find_{ZONE}{TAG}.json"   # 여러 줄을 함께 돌릴 때 파일을 나눔(나중에 합침)
if "--teacher1" in sys.argv:   # 숲 몫의 "먼저 볼 것": 선생만으로 문 1(가린 지역 AUC가 규칙보다 높고 씨앗 열 가운데 일곱 이상). 판정 없음
    out = {}
    for s in SRCS:
        for gid, name, j in s.targets:
            m = np.where(s.M[:, j])[0]; y = s.Y[m, j]; ra = zf.auc(y, rule_of(s, gid, s.X[m])); es = estd_of(s, j); ts = []
            for sd in SEEDS:
                f = s.folds[sd][m]; z = np.zeros(len(m))
                for k in range(K):
                    tr, te = np.where(f != k)[0], np.where(f == k)[0]
                    if len(te) == 0: continue
                    T = HGC(**HPC).fit(np.c_[s.AE[m[tr]], s.E[m[tr]]], y[tr]); z[te] = T.decision_function(np.c_[s.AE[m[te]], np.tile(es, (len(te), 1))])
                ts.append(zf.auc(y, z))
            ts = np.array(ts); out[gid] = {"name": name, "teacher_auc_mean": round(float(ts.mean()), 4), "teacher_auc_min": round(float(ts.min()), 4), "rule_auc": round(float(ra), 4), "wins": int((ts > ra).sum()), "pass": bool(ts.mean() > ra and (ts > ra).sum() >= 7), "n_pos": int(y.sum())}
            log("선생 문 1", name, out[gid])
    json.dump(out, open(RES / f"teacher_gate1_{ZONE}.json", "w"), ensure_ascii=False, indent=1); sys.exit()
EXPORT = "--export" in sys.argv   # 숲 네 종을 앱에 붙임(12월 20일): 넘은 shrink 종을 앱의 학생 파일 꼴로
EXP_IDS = next((a.split("=", 1)[1].split(",") for a in sys.argv if a.startswith("--export=")), [])   # 바닷가 두 종을 앱에 붙임(12월 20일, 유부도 바탕)
KEEP = {}
res = json.load(open(OUTF)) if OUTF.exists() else {"zone": ZONE, "boards": int(len(B)), "neighbour_pairs": int(len(I)), "cands": {}}
for cand in CANDS:
    tc = time.time(); out = {}
    for s in SRCS:
        if ONLY and s.name not in ONLY.split(","): continue
        tg = [t for t in s.targets if not (cand == "occ" and s.name != "bird")]
        if cand == "occ" and s.name != "bird":
            for gid, name, j in s.targets: out[gid] = {"name": name, "skip": "되풀이 조사가 없음(한 해에 한 번)"}
            continue
        if cand == "pfn":
            P = np.load(RES / f"pfn_out_{ZONE}.npz")
            for gid, name, j in tg:
                if gid not in P.files: out[gid] = {"name": name, "skip": "선생을 다 돌리지 못함(GPU 메모리, CPU 시간)"}; continue
                m = s.M[:, j]; y = s.Y[m, j]; rr = rule_of(s, gid, s.X[m]); ra = zf.auc(y, rr)
                ms = np.array([zf.auc(y, P[f"{gid}"][sd]) for sd in SEEDS]); w = int((ms > ra).sum())
                c1 = {"pass": bool(ms.mean() > ra and w >= 7), "model_auc_mean": round(float(ms.mean()), 4), "model_auc_min": round(float(ms.min()), 4), "rule_auc": round(ra, 4), "wins": w}
                out[gid] = {"name": name, "records": int(y.sum()), "1": c1, "pass": False, "teacher_only": True}
                log(cand, name, "선생만 문 1", c1)
            continue
        # 문 1: 접기마다 배움
        oof = {j: np.zeros((len(SEEDS), len(s.X))) for _, _, j in tg}; oof_t = {j: np.zeros((len(SEEDS), len(s.X))) for _, _, j in tg}
        for sd in SEEDS:
            f = s.folds[sd]
            for k in range(K):
                tr, te = np.where(f != k)[0], np.where(f == k)[0]
                if TAGS: s.X[:, -4:] = tag_fit(s, tr)(s.X[:, :len(s.LAND) * len(s.WU)].astype(float), s.AE.astype(float))
                mdl = make(cand).fit(s, tr, tg)
                for gid, name, j in tg:
                    oof[j][sd, te] = mdl.dec(j, s.X[te])
                    if hasattr(mdl, "dec_teacher"): oof_t[j][sd, te] = mdl.dec_teacher(j, s.X[te])
                    if hasattr(mdl, "dec_teacher_rows"): oof_t[j][sd, te] = mdl.dec_teacher_rows(j, te)
            log(cand, s.name, "씨앗", sd)
        if TAGS:
            tgf = tag_fit(s, np.arange(len(s.X))); s.X[:, -4:] = tgf(s.X[:, :len(s.LAND) * len(s.WU)].astype(float), s.AE.astype(float))
            bs_ = next((x for x in SRCS if x.name == "bird"), SRCS[0]); la0, lo0 = SITES[SITE]; ib = int(np.argmin((bs_.lat - la0) ** 2 + ((bs_.lon - lo0) * np.cos(np.radians(la0))) ** 2))
            SITE_TAG = tgf(bs_.X[[ib], :len(bs_.LAND) * len(bs_.WU)].astype(float), bs_.AE[[ib]].astype(float))[0]; log("장소", SITE, "가장 가까운 행", bs_.name, ib, round(float(bs_.lat[ib]), 3), round(float(bs_.lon[ib]), 3), "거리 km", round(float(np.hypot(bs_.lat[ib] - la0, (bs_.lon[ib] - lo0) * np.cos(np.radians(la0))) * 111.0), 1), "꼬리표", np.round(SITE_TAG, 3).tolist())
        full = make(cand).fit(s, np.arange(len(s.X)), tg)
        XBd = board_X(s)
        if TAGS: XBd = np.c_[XBd, np.tile(SITE_TAG, (len(XBd), 1))].astype(np.float32)
        for gid, name, j in tg:
            m = s.M[:, j]; y = s.Y[m, j]; rr = rule_of(s, gid, s.X[m]); ra = zf.auc(y, rr)
            ms = np.array([zf.auc(y, oof[j][sd, m]) for sd in SEEDS]); w = int((ms > ra).sum())
            c1 = {"pass": bool(ms.mean() > ra and w >= 7), "model_auc_mean": round(float(ms.mean()), 4), "model_auc_min": round(float(ms.min()), 4), "rule_auc": round(ra, 4), "wins": w}
            if getattr(s, "strata", None) is not None:
                c1["strat_rule"] = strat_auc(s, m, y, rr); c1["strat_model"] = round(float(np.mean([strat_auc(s, m, y, oof[j][sd, m]) for sd in SEEDS])), 4)
            if hasattr(full, "dec_teacher") or hasattr(full, "dec_teacher_rows"):
                ts_ = np.array([zf.auc(y, oof_t[j][sd, m]) for sd in SEEDS]); c1["teacher_auc_mean"] = round(float(ts_.mean()), 4); c1["teacher_wins"] = int((ts_ > ra).sum())
                c1["teacher_pass"] = bool(ts_.mean() > ra and c1["teacher_wins"] >= 7)
            # 판: 순위 자름은 그 종의 학습 행(숲은 1km 칸마다 하나)
            if s.landscape:
                cells = pd.DataFrame({"cx": s.cx[m], "cy": s.cy[m]}).drop_duplicates().index.values; Xref = s.X[m][cells]
            else:
                Xref = s.X[m]
            cuts = np.quantile(full.dec(j, Xref), [0.01, 0.5, 0.9, 0.995])
            for q in range(1, 4):
                if cuts[q] <= cuts[q - 1]: cuts[q] = cuts[q - 1] + 1e-6
            zb = full.dec(j, XBd); msc = zf.rank_score(cuts, zb)
            EX = zf.aoa_block({w_: REF[:, s.land_cols[w_]] for w_ in s.WU}, {gid: (lambda Xp, j=j: full.dec(j, Xp), REF.copy(), s.land_cols)}, RFOLD, s.WU, LAND)
            ratio = zf.aoa_ratio(EX, gid, SH, s.WU, landscape=s.landscape); known = noland | (ratio <= EX["hard"])
            lit = lit_vec(gid)
            rv = np.array([game.rule_score(gid, dict(zip(game.tiles, B[i].tolist()))) if noland[i] else 0.0 for i in range(len(B))]) if noland.any() else np.zeros(len(B))
            score = np.where(noland, rv, msc * lit)
            jd = zf.judge(game, gid, score, msc, known, B, I, J, T2L, c1)
            lv = game.level(score)
            jd["start"] = {"model": round(float(msc[i0]), 3), "lit": round(float(lit[i0]), 3), "score": round(float(score[i0]), 3), "level": int(lv[i0]), "r": round(float(ratio[i0]), 2)}
            jd["cells_to"] = {str(L): (int(dist[(lv >= L) & known].min()) if ((lv >= L) & known).any() else None) for L in (1, 2)}
            jd["name"] = name; jd["records"] = int(y.sum())
            if hasattr(full, "a") and j in full.a: jd["anchor_w"] = float(full.a[j][1])
            if WALK and "--why" in sys.argv:   # 까닭 캐기(12월 20일, 판정 없음): 문마다 얼마나 모자랐고 튄 짝이 어떤 바꿈이었는지
                why = {"1_margin": round(c1["model_auc_mean"] - c1["rule_auc"], 4), "1_wins": c1["wins"]}
                kk = known[I] & known[J]; jp = (np.abs(lv[I] - lv[J]) >= 2) & kk
                ii, jj = I[jp], J[jp]; dB = B[jj].astype(int) - B[ii].astype(int)
                kinds = pd.Series([f"{game.tiles[int(np.argmin(r))]}>{game.tiles[int(np.argmax(r))]}" for r in dB]).value_counts().head(4).to_dict() if len(ii) else {}
                dl = np.abs(LBF[jj] - LBF[ii])
                why["2"] = {"jumps": int(jp.sum()), "tile_change": kinds, "layout_moved": int((dl[:, [0, 2]].max(1) > 0).sum()), "big_moved": int((dl[:, 1] > 0).sum())}
                if LAYOUT and len(ii):
                    XL = s.X[:, -3:] if not LAY2 else np.c_[s.X[:, -2], np.zeros(len(s.X)), s.X[:, -1]]; lo_, hi_ = np.quantile(XL, 0.01, axis=0), np.quantile(XL, 0.99, axis=0)
                    outb = lambda q: ((LBF[q][:, [0, 2]] < lo_[[0, 2]]) | (LBF[q][:, [0, 2]] > hi_[[0, 2]])).any(1)
                    why["2"]["outside_range"] = int((outb(ii) | outb(jj)).sum())
                    why["2"]["big_jump_0.5_1"] = int(((np.minimum(LBF[ii, 1], LBF[jj, 1]) <= 0.6) & (np.maximum(LBF[ii, 1], LBF[jj, 1]) >= 0.9)).sum())
                why["3"] = {"max_score": round(float(score[known].max()), 3), "cut_high": float(game.cut[1])}
                for dkey, dv in jd["5"]["dirs"].items():
                    t_ = dkey[:-1]; a_ = game.tiles.index(t_); up = (B[J, a_] - B[I, a_]) == 1; dn = (B[I, a_] - B[J, a_]) == 1; ok_ = kk
                    dd_ = np.r_[msc[J[up & ok_]] - msc[I[up & ok_]], msc[I[dn & ok_]] - msc[J[dn & ok_]]]; cnt_ = np.r_[B[I[up & ok_], a_], B[J[dn & ok_], a_]]
                    why.setdefault("5", {})[dkey] = {f"{lo}-{lo + 9}": (round(float(dd_[(cnt_ >= lo) & (cnt_ < lo + 10)].mean()), 4), int(((cnt_ >= lo) & (cnt_ < lo + 10)).sum())) for lo in (0, 10, 20, 30) if ((cnt_ >= lo) & (cnt_ < lo + 10)).any()}
                jd["why"] = why
            if LAYOUT and not LAY2:   # 놓는 자리의 효과(곁 값): 처음 판의 칸 개수는 그대로 두고 놓임 변수 하나만 판 모음의 10%에서 90%로 옮길 때 게임 점수의 바뀜
                eff = {}
                for k_, nm_ in enumerate(LAYN):
                    lo_, hi_ = np.quantile(LBF[:, k_], [0.1, 0.9]); xa = XBd[[i0]].copy(); xb = xa.copy(); xa[0, -3 + k_] = lo_; xb[0, -3 + k_] = hi_
                    sa, sb = zf.rank_score(cuts, full.dec(j, xa))[0] * lit[i0], zf.rank_score(cuts, full.dec(j, xb))[0] * lit[i0]
                    eff[nm_] = {"from": round(float(lo_), 3), "to": round(float(hi_), 3), "score": [round(float(sa), 3), round(float(sb), 3)]}
                jd["layout_effect"] = eff
            out[gid] = jd
            if EXPORT and cand == "shrink" and jd["pass"]: KEEP[gid] = dict(s=s, j=j, name=name, full=full, cuts=cuts, EX=EX, jd=jd, XBd=XBd, mono=mono_of(gid) or {})
            if gid in EXP_IDS: KEEP[gid] = dict(s=s, j=j, name=name, full=full, cuts=cuts, EX=EX, XBd=XBd, jd=jd, mono=mono_of(gid) or {}, cand=cand, tag=(SITE_TAG.copy() if TAGS else None))
            log(cand, name, "통과" if jd["pass"] else "못 넘음", {q: jd[q]["pass"] for q in "12345"}, "AUC", c1["model_auc_mean"], "선생", c1.get("teacher_auc_mean"), "규칙", c1["rule_auc"], c1["wins"],
                "튐", jd["2"]["two_level_jumps"], "처음", jd["start"], "칸", jd["cells_to"])
    npass = sum(1 for v in out.values() if v.get("pass"))
    res["cands"][cand] = {"species": out, "pass": npass, "of": sum(len(s.targets) for s in SRCS if not ONLY or s.name in ONLY.split(",")), "seconds": round(time.time() - tc)}
    json.dump(res, open(OUTF, "w"), ensure_ascii=False, indent=1, default=float)
    log("후보 끝", cand, "넘은 종", npass)
if EXPORT and KEEP:
    def rule_tree(col, c):
        """곧은 줄 c*x 를 판에서 나올 수 있는 몫(a/t, t<=37)마다 같은 값이 나오는 나무 하나로(가운데로 나눠 깊이 9쯤)"""
        U = sorted({a / t for t in range(1, zf.NCELL + 1) for a in range(t + 1)}); nodes = []
        def build(lo, hi):
            k = len(nodes); nodes.append(None)
            if lo == hi: nodes[k] = [c * U[lo]]
            else:
                mid = (lo + hi) // 2; l = build(lo, mid); r = build(mid + 1, hi); nodes[k] = [col, (U[mid] + U[mid + 1]) / 2, l, r]
            return k
        build(0, len(U) - 1); return nodes
    def shrink_export(sh, j, gid, ntree=None):
        m, es, w, mm, sm, mr, sr = sh.parts[j]; s0 = sh_src
        t = zf.export_tree(m, s0.X.shape[1], es, ntree); a = w / sm
        trees = [[[n[0] * a] if len(n) == 1 else n for n in tr] for tr in t["trees"]]
        base = w * (t["base"] - mm) / sm - (1 - w) * mr / sr
        for k, v in game.rule_lines(gid, T2L).items(): trees.append(rule_tree(s0.rule_cols[LAND.index(k)], (1 - w) * v / sr))
        return {"base": base, "trees": trees}
    sh_src = SRCS[0]; out = {"zone": "forest", "version": time.strftime("%Y-%m-%d"),
        "draft": "셋째 판 (GD-57). 수축 섞기(바탕 부스팅): 부스팅의 로짓과 문헌 규칙을 표준화해 n/(n+50)으로 섞음. 문헌 규칙의 곧은 줄은 판에서 나올 수 있는 몫마다 같은 값을 내는 나무로 넣음. 기준 다섯을 넘은 종만(reports/숲과 바닷가에 알맞은 모델 찾기.md)",
        "source": "5차, 4차 전국자연환경조사와 국립공원 조사의 새(4~8월)와 포유류 (model/forest/cache)",
        "features": sh_src.L12, "land": LAND, "windows": sh_src.WU, "tileShare": None, "stdEffort": [],
        "stdEffortNote": "조사 조건은 무리(새, 포유류)마다의 표준값으로 나무 안에 접어 넣었음", "tile2land": T2L,
        "tileNoLand": {"rock": "문헌 규칙으로 남김 (바위는 땅 지도에 없음)"}, "background5": None, "species": {}, "boardMode": "landscape", "hintRule": "literature", "litMode": "drop"}
    pick = {"species": {}, "check": {}}; aoa = None
    for gid, K_ in KEEP.items():
        s_, j = K_["s"], K_["j"]; allr = np.arange(len(s_.X)); fullm = make("shrink").fit(s_, allr, [(gid, K_["name"], j)])
        mod = shrink_export(fullm, j, gid)
        fo = zf.blocks(s_.lat, s_.lon); folds = []
        for k in range(5):
            fm_ = make("shrink").fit(s_, allr[fo != k], [(gid, K_["name"], j)]); folds.append(shrink_export(fm_, j, gid, 50))
        Bi = np.random.default_rng(1).choice(len(K_["XBd"]), 500, replace=False); Xb = K_["XBd"][Bi].astype(float)
        diff = float(np.abs(zf.run_tree(mod, Xb) - fullm.dec(j, Xb)).max())
        out["species"][gid] = {"name": K_["name"], "grp": s_.groups[s_.M[:, j]][0], "dirs": K_["mono"], "cuts": [float(c) for c in K_["cuts"]], "model": mod, "folds": folds}
        if aoa is None: aoa = {k: v for k, v in K_["EX"].items() if k != "species"}; aoa["species"] = {}
        aoa["species"][gid] = K_["EX"]["species"][gid]
        pick["species"][gid] = {"name": K_["name"], "pick": "shrink", "candidates": {"shrink": {"start": K_["jd"]["start"], "pass": True}}, "export_max_diff_500_boards": float("%.2g" % diff)}
        log("내보냄", gid, K_["name"], "판 500개 로짓 차이(파이썬 대 내보낸 나무)", "%.2g" % diff, "나무", len(mod["trees"]))
    out["aoaSp"] = aoa
    out["cutRef"] = "숲 조사 1km 칸(그 무리의 사건이 있는 칸)의 모델 점수(로짓) 순위 (1%, 50%, 90%, 99.5%). 조사 조건은 그 무리의 표준값"
    Xc = KEEP[next(iter(KEEP))]["XBd"][::max(1, len(KEEP[next(iter(KEEP))]["XBd"]) // 40)][:40].astype(float)
    pick["check"] = {"X": Xc.tolist(), "logit": {gid: make("shrink").fit(K_["s"], np.arange(len(K_["s"].X)), [(gid, K_["name"], K_["j"])]).dec(K_["j"], Xc).tolist() for gid, K_ in KEEP.items()},
                     "note": "판 모음의 판 40개. 로짓은 파이썬의 수축 섞기(문헌 규칙은 곧은 줄)"}
    (ROOT / "model/export").mkdir(exist_ok=True); (ROOT / "model/forest/results").mkdir(parents=True, exist_ok=True)
    json.dump(out, open(ROOT / "model/export/student_forest.json", "w"), ensure_ascii=False, separators=(",", ":"), default=float)
    json.dump(pick, open(ROOT / "model/forest/results/forest_pick_shrink.json", "w"), ensure_ascii=False, indent=1, default=float)
    log("내보냄 끝", list(KEEP))
if EXP_IDS and KEEP:
    NL_ = len(LAND); U_ = np.array(sorted({a / t for t in range(1, zf.NCELL + 1) for a in range(t + 1)}))
    def step_tree(col, vals):
        """판에서 나올 수 있는 몫(U_)마다 vals 를 내는 나무 하나(가운데로 나눔)"""
        nodes = []
        def build(lo, hi):
            k = len(nodes); nodes.append(None)
            if lo == hi: nodes[k] = [float(vals[lo])]
            else:
                mid = (lo + hi) // 2; l = build(lo, mid); r = build(mid + 1, hi); nodes[k] = [col, float((U_[mid] + U_[mid + 1]) / 2), l, r]
            return k
        build(0, len(U_) - 1); return nodes
    def gam_export(mdl, j, tag):
        """수축 섞기(gam 바탕 + 문헌 규칙 곧은 줄)는 땅 입력마다 따로 더하는 꼴이라, 몫마다의 값을 계단 나무로 옮김. 터 꼬리표와 조사 조건은 상수라 바탕에 접음"""
        F = lambda XL: mdl.dec(j, np.c_[XL, np.tile(tag, (len(XL), 1))] if tag is not None else XL)
        base = float(F(np.zeros((1, NL_)))[0]); trees = []
        for i in range(NL_):
            XL = np.zeros((len(U_), NL_)); XL[:, i] = U_; trees.append(step_tree(i, F(XL) - base))
        return {"base": base, "trees": trees}
    sp_out = {}; pick = {"species": {}, "check": {}}; aoa = None
    for gid, K_ in KEEP.items():
        s_, j = K_["s"], K_["j"]; mod = gam_export(K_["full"], j, K_["tag"])
        fo = zf.blocks(s_.lat, s_.lon); folds = []
        for k in range(5):
            fm_ = make(K_["cand"]).fit(s_, np.where(fo != k)[0], [(gid, K_["name"], j)]); folds.append(gam_export(fm_, j, K_["tag"]))
        Bi = np.random.default_rng(1).choice(len(K_["XBd"]), 500, replace=False); Xb = K_["XBd"][Bi].astype(float)
        diff = float(np.abs(zf.run_tree(mod, Xb[:, :NL_]) - K_["full"].dec(j, Xb)).max())
        sp_out[gid] = {"name": K_["name"], "grp": s_.groups[0], "dirs": K_["mono"], "cuts": [float(c) for c in K_["cuts"]], "model": mod, "folds": folds}
        E_ = K_["EX"]
        if aoa is None: aoa = {k: v for k, v in E_.items() if k != "species"}; aoa["species"] = {}
        assert all(aoa[k] == E_[k] for k in ("mu1", "sd1", "ref1")), "기록 범위의 기준점이 종마다 다름"
        aoa["species"][gid] = E_["species"][gid]
        pick["species"][gid] = {"name": K_["name"], "pick": K_["cand"], "candidates": {K_["cand"]: {"start": K_["jd"]["start"], "pass": bool(K_["jd"]["pass"]), "cells_to": K_["jd"]["cells_to"]}}, "export_max_diff_500_boards": float("%.2g" % diff)}
        log("내보냄", gid, K_["name"], "판 500개 로짓 차이(파이썬 대 내보낸 나무)", "%.2g" % diff, "나무", len(mod["trees"]))
    la0, lo0 = SITES[SITE]; bs_ = next(x for x in SRCS if x.name == "bird"); ib = int(np.argmin((bs_.lat - la0) ** 2 + ((bs_.lon - lo0) * np.cos(np.radians(la0))) ** 2))
    out = {"zone": "coast", "version": time.strftime("%Y-%m-%d"),
        "draft": "첫 판 (GD-57). 터 꼬리표를 더한 수축 섞기(shrink_gam): 땅 몫의 매끈한 조각 선형 바탕과 문헌 규칙을 n/(n+50)으로 섞음. 땅 입력마다 따로 더하는 꼴이라 판에서 나올 수 있는 몫마다 같은 값을 내는 나무로 옮김. 바탕 장소의 터 꼬리표와 조사 조건(표준값)은 상수라 base 에 접었음. 기준 다섯을 칸 개수 짝과 걸음 두 판 모음에서 모두 넘은 종만(reports/선생을 학생으로 옮기기 (계획).md)",
        "source": "국가해양생태계종합조사 갯벌생태조사 2015~2023(해양수산부)의 퇴적환경과 갯벌 염생식물 정점(칠면초), 가을(9~11월) eBird 바닷가 방문(GBIF 내려받기 10.15468/dl.mkjcs3, 저어새)",
        "site": {"name": "서천 유부도 둘레", "lat": la0, "lon": lo0, "nearestRow": {"src": "bird", "lat": round(float(bs_.lat[ib]), 4), "lon": round(float(bs_.lon[ib]), 4), "km": round(float(np.hypot(bs_.lat[ib] - la0, (bs_.lon[ib] - lo0) * np.cos(np.radians(la0))) * 111.0), 1)},
                 "tag": {gid: [round(float(v), 6) for v in K_["tag"]] for gid, K_ in KEEP.items()}, "tagNote": "종마다 터 꼬리표 네 값(임베딩 64띠에서 땅 몫으로 설명되는 몫을 뺀 나머지의 주성분 넷). 꼬리표는 자료 무리(새, 풀)마다 그 무리의 학습 행으로 따로 맞춰 무리마다 값이 다름. 값은 장소에서 가장 가까운 새 방문 행 자리의 것. 학생 나무의 base 에 이미 접었으므로 앱은 이 값을 읽지 않음"},
        "embedding": {"name": "AlphaEarth Foundations Satellite Embedding", "year": 2023, "level": "줄인 층 128x128(약 640 m)", "from": "Source Cooperative tge-labs/aef", "license": "CC-BY 4.0", "credit": "The AlphaEarth Foundations Satellite Embedding dataset is produced by Google and Google DeepMind."},
        "features": [l + "_1" for l in LAND], "land": LAND, "windows": ["1"], "tileShare": None, "stdEffort": [],
        "stdEffortNote": "새의 조사 조건(날, 종 수)은 표준값으로 base 에 접었음. 풀은 조사 조건을 쓰지 않음", "tile2land": T2L,
        "tileNoLand": {t: "문헌 규칙으로 남김(갯골은 조사 자료에 없음. 판의 몫을 셀 때 빠짐)" if t == "channel" else "문헌 규칙으로 남김(땅 짝 없음)" for t in game.tiles if t not in T2L}, "background5": None, "species": sp_out, "boardMode": "core", "hintRule": "literature", "litMode": "drop",
        "aoaSp": aoa, "cutRef": "그 종의 학습 행(새는 둘레에 갯벌 정점이 있는 가을 방문, 풀은 염생식물 정점-해)의 모델 점수(로짓) 순위 (1%, 50%, 90%, 99.5%). 행의 터 꼬리표는 그 행의 것, 새의 조사 조건은 표준값"}
    Ci = np.random.default_rng(2).choice(len(B), 40, replace=False); Xc = SH[Ci]
    pick["check"] = {"X": Xc.tolist(), "logit": {gid: K_["full"].dec(K_["j"], np.c_[Xc, np.tile(K_["tag"], (len(Xc), 1))]).tolist() for gid, K_ in KEEP.items()},
                     "note": "칸 개수 짝 판 모음의 판 40개(땅 몫). 로짓은 파이썬의 수축 섞기에 유부도의 터 꼬리표를 넣은 것", "site": SITE}
    (ROOT / "model/export").mkdir(exist_ok=True); (ROOT / "model/coast/results").mkdir(parents=True, exist_ok=True)
    json.dump(out, open(ROOT / "model/export/student_coast.json", "w"), ensure_ascii=False, separators=(",", ":"), default=float)
    json.dump(pick, open(ROOT / "model/coast/results/coast_pick_tag.json", "w"), ensure_ascii=False, indent=1, default=float)
    log("내보냄 끝", list(KEEP), ROOT / "model/export/student_coast.json")
log("끝")
