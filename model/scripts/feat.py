"""모델이 보는 것을 한 곳에서 정한다. 게임 칸과 이어지는 땅 여덟 가지와 조사 조건."""
import numpy as np, pandas as pd
from pathlib import Path
ROOT = Path(__file__).resolve().parents[2]; C = ROOT / "model/cache"
LAND = ["논", "마른들", "숲", "물", "습지", "건물", "시설", "바다"]
LAND_EN = {"논": "paddy", "마른들": "dry", "숲": "forest", "물": "water", "습지": "wetland", "건물": "built", "시설": "greenhouse", "바다": "sea"}
# 게임 칸 -> 모델의 땅 (들녘)
TILE2LAND = {"paddy": "논", "grass": "마른들", "wood": "숲", "water": "물", "marsh": "습지", "reedbed": "습지",
             "house": "건물", "path": "건물", "pavilion": "건물", "greenhouse": "시설"}
FIELD = {  # 게임 id: (eBird 학명, 국명)
    "crane": ("Grus japonensis", "두루미"), "stork": ("Ciconia boyciana", "황새"), "swan": ("Cygnus cygnus", "큰고니"),
    "kestrel": ("Falco tinnunculus", "황조롱이"), "beangoose": ("Anser fabalis/serrirostris", "큰기러기"),
    "wfgoose": ("Anser albifrons", "쇠기러기"), "mallard": ("Anas platyrhynchos", "청둥오리")}
EXTRA = {"Antigone vipio": "재두루미", "Grus monacha": "흑두루미", "Haliaeetus albicilla": "흰꼬리수리", "Platalea leucorodia": "노랑부리저어새", "Aix galericulata": "원앙"}
# 문헌의 방향 (+ 늘수록 좋음, - 늘수록 나쁨). 근거는 README 에 적는다.
DIRS = {
    "crane": {"논": 1, "습지": 1, "건물": -1, "시설": -1},
    "stork": {"습지": 1, "논": 1, "물": 1, "건물": -1},
    "swan": {"물": 1, "습지": 1, "건물": -1},
    "kestrel": {"마른들": 1, "논": 1},
    "beangoose": {"논": 1, "물": 1, "건물": -1},
    "wfgoose": {"논": 1, "건물": -1},
    "mallard": {"물": 1},
}
WINS = ["1", "5"]

def land_table(S):
    """sites 표 -> 창마다 땅 여덟 가지의 비율 (열 이름: 논_1, 논_5, ...)"""
    out = pd.DataFrame({"loc": S["loc"].values})
    for w in WINS:
        g = lambda k: S[f"{k}_{w}"].fillna(0).values
        out[f"논_{w}"] = g("farm_paddy")
        out[f"시설_{w}"] = g("farm_gh")
        out[f"습지_{w}"] = g("wc_wet") + g("inv_wet")
        out[f"마른들_{w}"] = np.clip(g("farm_dry") + g("wc_grass") + g("wc_shrub") + g("wc_bare") - g("inv_wet"), 0, None)
        out[f"숲_{w}"] = g("wc_forest"); out[f"물_{w}"] = g("wc_water"); out[f"건물_{w}"] = g("wc_built"); out[f"바다_{w}"] = g("wc_sea")
        tot = out[[f"{k}_{w}" for k in LAND]].sum(1).values
        for k in LAND: out[f"{k}_{w}"] = out[f"{k}_{w}"].values / np.maximum(tot, 1e-9)   # 합이 1이 되게 (팜맵과 WorldCover 가 조금 겹침)
        out[f"tot_raw_{w}"] = tot
    return out

def cols(wins=WINS): return [f"{k}_{w}" for w in wins for k in LAND]

def effort(v):
    dw = v.dw.values / 120.0
    return np.c_[dw, dw ** 2, np.log(v.nsp.values)]
STD_DW = 75 / 120.0    # 1월 15일
def std_effort(n, nsp_med):
    return np.c_[np.full(n, STD_DW), np.full(n, STD_DW ** 2), np.full(n, np.log(nsp_med))]

def blocks(lat, lon, km=50, k=5, seed=0):
    x = lon * np.cos(np.radians(36.5)) * 111.32; y = lat * 110.57
    b = np.floor(x / km).astype(int) * 10000 + np.floor(y / km).astype(int)
    ub = np.unique(b); perm = np.random.default_rng(seed).permutation(len(ub)); m = {u: perm[i] % k for i, u in enumerate(ub)}
    return np.array([m[u] for u in b])

def load():
    v = pd.read_parquet(C / "visits.parquet"); S = pd.read_parquet(C / "sites.parquet")
    Y = np.load(C / "Y.npz")["Y"]; sp = pd.read_csv(C / "species.csv").species.tolist()
    L = land_table(S); v = v.merge(L, on="loc", how="left").merge(S[["loc", "lat", "lon"]], on="loc", how="left")
    ok = v[cols()].notna().all(1).values
    return v[ok].reset_index(drop=True), Y[ok], sp, L.merge(S[["loc", "lat", "lon"]], on="loc")
