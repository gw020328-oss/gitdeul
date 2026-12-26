"""한 가지를 바꿨을 때 모델이 얼마나 달라지는지 잼. 흐름의 캐시는 건드리지 않고 따로 떼어 둔 폴더에서 돌림.

바꿀 것 (하나씩)
- sqlfarm : 04 의 필지 격자 쌓기를 DuckDB SQL 판(pipeline/farm_grid.grid_sql)으로
- sea     : 땅 자료가 하나도 없는 장소(바다 위, tot_raw 가 0)를 학습과 장소 목록에서 뺌
- seafix  : sea 와 같되, 50km 지역 나누기는 그대로 둠. 바다 장소 하나를 빼면 지역 목록이 하나 줄어 방문의 66%가
           다른 지역 묶음으로 옮겨 가므로, sea 의 점수 차이는 대부분 나누기가 섞인 탓임. 이 판이 고친 것만의 효과
- none    : 아무것도 안 바꿈. 학습이 돌릴 때마다 같은지 보는 바닥
- overlap : 팜맵과 WorldCover 를 더한 땅이 1을 넘을 때, 넘친 만큼 WorldCover 쪽에서 뺌 (팜맵을 먼저 믿음)
           지금은 넘친 장소도 합으로 나눠 1로 맞춤. 그러면 팜맵의 논과 시설까지 같이 줄어듦
돌리는 것: (sqlfarm 만 04) 06 학생, 06b 단계 문턱, 13 아직 모름, 13b 내보내기
견주는 것: 흐름이 낸 지금 결과(model/)와. 땅 표, 가린 지역 점수(AUC), 장소마다 단계(낮음, 보통, 높음), 내보낸 JSON
    python -m pipeline.variant sea|overlap|sqlfarm
나오는 것: pipeline/결과/바꾸면_<이름>.json, ~/gitdeul_dvc/scratch/variants/<이름>/ (작업 폴더)"""
import json
import pickle
import re
import shutil
import subprocess
import sys
import time
from pathlib import Path

import numpy as np
import pandas as pd

from .common import MODEL, OUT, ROOT
from .compare_ref import walk

SCR = Path.home() / "gitdeul_dvc" / "scratch" / "variants"
NEED = ["visits.parquet", "Y.npz", "species.csv", "sites.parquet", "seamask.npz", "wetland_cells.npy"]


def patch(path, old, new, regex=False):
    s = path.read_text(encoding="utf-8")
    s2 = re.sub(old, lambda m: new, s, count=1, flags=re.S) if regex else s.replace(old, new, 1)
    assert s2 != s, f"고칠 곳을 못 찾음: {path.name}"
    path.write_text(s2, encoding="utf-8")


PATCH_SEA = ('L = land_table(S); v = v.merge(L',
             'L = land_table(S); L = L[(L["tot_raw_1"] > 0) & (L["tot_raw_5"] > 0)]   # 바꿔 보기: 땅 자료 없는 장소 뺌\n'
             '    v = v.merge(L')
PATCH_OVERLAP = (
    '        for k in LAND: out[f"{k}_{w}"] = out[f"{k}_{w}"].values / np.maximum(tot, 1e-9)',
    '''        # 바꿔 보기: 합이 1을 넘으면 넘친 만큼 WorldCover 쪽에서 뺌 (팜맵을 먼저 믿음)
        fd = g("farm_dry"); dry_wc = np.clip(out[f"마른들_{w}"].values - fd, 0, None)
        farm = out[f"논_{w}"].values + out[f"시설_{w}"].values + fd
        WCK = ["숲", "물", "건물", "바다", "습지"]
        wcs = dry_wc + sum(out[f"{k}_{w}"].values for k in WCK)
        over = tot > 1
        sw = np.where(over, np.clip(1 - farm, 0, None) / np.maximum(wcs, 1e-9), 1.0)
        sf = np.where(over & (farm > 1), 1 / np.maximum(farm, 1e-9), 1.0)
        out[f"논_{w}"] = out[f"논_{w}"].values * sf; out[f"시설_{w}"] = out[f"시설_{w}"].values * sf
        out[f"마른들_{w}"] = fd * sf + dry_wc * sw
        for k in WCK: out[f"{k}_{w}"] = out[f"{k}_{w}"].values * sw
        tot2 = out[[f"{k}_{w}" for k in LAND]].sum(1).values
        for k in LAND: out[f"{k}_{w}"] = out[f"{k}_{w}"].values / np.maximum(tot2, 1e-9)''')
PATCH_SQLFARM = (r'fp = pd\.read_parquet\(C / "farm_parcels\.parquet"\).*?\ndel fp\n',
                 'sys.path.insert(0, str(ROOT / "model")); from pipeline.farm_grid import grid_sql   # 바꿔 보기: SQL 판\n'
                 'FARM, FX0, FY0 = grid_sql(C / "farm_parcels.parquet"); FNX, FNY = FARM.shape[1:]\n'
                 'log("팜맵 격자 (SQL)", FARM.shape)\n')


def setup(name):
    W = SCR / name
    if W.exists():
        shutil.rmtree(W)
    (W / "model" / "cache").mkdir(parents=True); (W / "model" / "export").mkdir(); (W / "model" / "results").mkdir()
    (W / "data_raw").symlink_to(ROOT / "data_raw")
    shutil.copytree(MODEL / "scripts", W / "model" / "scripts", ignore=shutil.ignore_patterns("__pycache__"))
    shutil.copytree(MODEL / "pipeline", W / "model" / "pipeline", ignore=shutil.ignore_patterns("__pycache__", "결과"))
    for f in NEED + (["farm_parcels.parquet"] if name == "sqlfarm" else []):
        subprocess.run(["cp", "-c", str(MODEL / "cache" / f), str(W / "model" / "cache" / f)], check=True)
    S = W / "model" / "scripts"
    if name in ("sea", "seafix"):
        patch(S / "feat.py", *PATCH_SEA)
    if name == "seafix":
        import pandas as pd
        st = pd.read_parquet(MODEL / "cache" / "sites.parquet"); sea = st[st["loc"] == "L56606306"].iloc[0]
        patch(S / "feat.py", "ub = np.unique(b)",
              f"b0 = np.floor({float(sea.lon)!r} * np.cos(np.radians(36.5)) * 111.32 / km).astype(int) * 10000 + np.floor({float(sea.lat)!r} * 110.57 / km).astype(int)"
              "   # 바꿔 보기: 바다 장소의 지역도 목록에 남겨 나누기를 전과 같게\n    ub = np.unique(np.r_[b, b0])")
    elif name == "overlap":
        patch(S / "feat.py", *PATCH_OVERLAP)
    elif name == "sqlfarm":
        patch(S / "04_land.py", "import glob, math", "import sys, glob, math")
        patch(S / "04_land.py", *PATCH_SQLFARM, regex=True)
    return W


def run(W, name):
    steps = (["04_land.py"] if name == "sqlfarm" else []) + ["06_student.py 1+5 120 ens", "06b_bands.py", "13_aoa_species.py", "13b_export_aoa.py"]
    secs = {}
    for st in steps:
        t = time.time(); a = st.split()
        r = subprocess.run([sys.executable, f"scripts/{a[0]}", *a[1:]], cwd=W / "model", capture_output=True, text=True)
        (W / f"{a[0]}.log").write_text(r.stdout + r.stderr, encoding="utf-8")
        if r.returncode:
            raise RuntimeError(f"{a[0]} 실패: {r.stderr[-800:]}")
        secs[a[0]] = round(time.time() - t, 1)
    return secs


def levels(model_dir):
    """장소마다 종마다 단계(0 낮음, 1 보통, 2 높음). 학생 점수를 그 판의 들녘 기준 문턱(cuts 의 50%, 90%)으로 가름"""
    P = pickle.load(open(model_dir / "cache" / "students.pkl", "rb"))["students"]
    Z = np.load(model_dir / "cache" / "student_sites.npz", allow_pickle=True)
    M = json.loads((model_dir / "cache" / "student_06b.json").read_text(encoding="utf-8"))
    out = {}
    for gid, st in P.items():
        s = st.predict(Z["XS"]); c = M["species"][gid]["cuts"]
        out[M["species"][gid]["name"]] = pd.Series(np.where(s >= c[2], 2, np.where(s >= c[1], 1, 0)), index=Z["loc"])
    return out


def land_diff(base, new):
    sys.path.insert(0, str(MODEL / "scripts"))
    from feat import LAND
    import importlib.util
    spec = importlib.util.spec_from_file_location("featv", new / "scripts" / "feat.py"); fv = importlib.util.module_from_spec(spec); spec.loader.exec_module(fv)
    spec = importlib.util.spec_from_file_location("featb", base / "scripts" / "feat.py"); fb = importlib.util.module_from_spec(spec); spec.loader.exec_module(fb)
    Sb = pd.read_parquet(base / "cache" / "sites.parquet"); Sn = pd.read_parquet(new / "cache" / "sites.parquet")
    Lb, Ln = fb.land_table(Sb).set_index("loc"), fv.land_table(Sn).set_index("loc")
    common = Lb.index.intersection(Ln.index); r = {"장소_전": int(len(Lb)), "장소_후": int(len(Ln))}
    for w in ("1", "5"):
        c = [f"{k}_{w}" for k in LAND]; d = (Ln.loc[common, c] - Lb.loc[common, c]).abs()
        l1 = d.sum(1)
        r[f"{w}km"] = {"땅이_바뀐_장소": int((l1 > 1e-12).sum()), "바뀐_장소의_L1_가운데": round(float(l1[l1 > 1e-12].median()), 4) if (l1 > 1e-12).any() else 0.0,
                       "L1_가장큰": round(float(l1.max()), 4),
                       "땅마다_평균_변화": {k: round(float((Ln.loc[common, f"{k}_{w}"] - Lb.loc[common, f"{k}_{w}"]).mean()), 5) for k in LAND}}
    return r


def compare(name, W):
    new = W / "model"; base = MODEL
    res = {"바꾼_것": name}
    res["땅"] = land_diff(base, new)
    a = json.loads((base / "results" / "student_1+5.json").read_text(encoding="utf-8"))["spatial"]
    b = json.loads((new / "results" / "student_1+5.json").read_text(encoding="utf-8"))["spatial"]
    res["가린_지역_학생_AUC"] = {sp: {"전": a[sp]["student"], "후": b[sp]["student"], "차": round(b[sp]["student"] - a[sp]["student"], 3)} for sp in a}
    res["가린_지역_선생_AUC"] = {sp: {"전": a[sp]["teacher"], "후": b[sp]["teacher"], "차": round(b[sp]["teacher"] - a[sp]["teacher"], 3)} for sp in a}
    la, lb = levels(base), levels(new)
    res["장소_단계"] = {}
    for sp in la:
        common = la[sp].index.intersection(lb[sp].index)
        x, y = la[sp].loc[common], lb[sp].loc[common]
        res["장소_단계"][sp] = {"장소": int(len(common)), "단계가_바뀐_장소": int((x != y).sum()), "오른_곳": int((y > x).sum()), "내린_곳": int((y < x).sum())}
    ea = json.loads((base / "export" / "student_field.json").read_text(encoding="utf-8"))
    eb = json.loads((new / "export" / "student_field.json").read_text(encoding="utf-8"))
    acc = walk(eb, ea)
    res["내보낸_JSON"] = {"숫자": acc["숫자"], "다른_숫자": acc["다른_숫자"], "가장큰차": acc["가장큰차"], "가장큰차_곳": acc["가장큰차_곳"][:80], "모양_차이": acc["모양_차이"][:3]}
    ca = {g: v["cuts"] for g, v in ea["species"].items()}; cb = {g: v["cuts"] for g, v in eb["species"].items()}
    res["단계_문턱"] = {ea["species"][g]["name"]: {"전": ca[g], "후": cb[g]} for g in ca}
    return res


def main(name):
    t = time.time(); W = setup(name); secs = run(W, name); res = compare(name, W)
    res["초"] = secs; res["전체_초"] = round(time.time() - t, 1)
    OUT.mkdir(parents=True, exist_ok=True)
    (OUT / f"바꾸면_{name}.json").write_text(json.dumps(res, ensure_ascii=False, indent=1), encoding="utf-8")
    print(json.dumps(res, ensure_ascii=False, indent=1))


if __name__ == "__main__":
    main(sys.argv[1])
