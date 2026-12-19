"""GD-57 여름 숲에 붙일 학생 모델을 기준 다섯으로 고름 (2026-12-19)

기준은 reports/숲과 바닷가에 붙일 모델.md(재기 전에 고정). 넘은 종만 모델로 내보내고 나머지는 문헌 규칙.

자료(읽기만 함): 5차, 4차 전국자연환경조사와 국립공원 조사의 새(4~8월)와 포유류 사건(model/forest/cache. 저장소에는 없음).
입력은 둘레 1km, 5km 땅 몫 + 조사 조건(종 수, 기록 수, 날, 출처). 배울 때는 실제 조사 조건, 맞힐 때는 무리의 표준값.
검증표(12월 12일)의 숲 모델(mammal_mosaic "판 꼴 두 창")과 같은 자료와 같은 가린 지역(50km 블록 다섯 묶음).

옮김 둘(재기 전에 정함):
- F1: 활엽수림, 침엽수림, 계곡 -> 숲, 풀밭·벤 자리 -> 풀덤불. 바위는 땅 짝 없음 (지금 숲 가지와 같음)
- F2: 활엽수림, 침엽수림 -> 숲, 풀밭·벤 자리 -> 풀덤불, 계곡 -> 물, 바위 -> 맨땅 (옮김 표를 넓힘)
후보(바닷가와 같음): 가 묶지 않은 부스팅, 나 문헌, 기획서 방향으로 묶은 부스팅, 마 나의 더하기 꼴, 바 마에 1km 칸마다 고른 무게,
라 방향을 지키는 로지스틱. 문헌 몫은 둘 다 잼: drop(땅에 걸린 좋아함을 뺌, 냇가와 같음), met(땅에 걸린 좋아함은 채운 것으로 셈)
둘 이상이 넘으면 F1 먼저, 후보는 나, 마, 바, 라, 가의 차례, 문헌 몫은 drop 먼저(재기 전에 정한 차례).

쓰는 법: python forest_student2.py <숲 캐시 폴더> <저장소 맨 위 폴더> <F1|F2> [--export]
나오는 것: model/forest/results/forest_pick_<F>.json, --export 이면 model/export/student_forest.json
"""
import sys, json, time
from pathlib import Path
import numpy as np, pandas as pd
from sklearn.ensemble import HistGradientBoostingClassifier as HGC
import sklearn

CACHE, ROOT = Path(sys.argv[1]), Path(sys.argv[2]); FRAME = sys.argv[3] if len(sys.argv) > 3 else "F1"; EXPORT = "--export" in sys.argv
sys.path.insert(0, str(ROOT / "model/zone_fit")); import zone_fit as zf  # noqa
t0 = time.time()
def log(*a): print(*a, f"[{time.time() - t0:.0f}s]", flush=True)

if FRAME == "F1":
    LAND = ["숲", "풀덤불", "농경지", "건물", "습지", "물"]
    T2L = {"broadleaf": "숲", "conifer": "숲", "valley": "숲", "clearing": "풀덤불"}
    TILENOLAND = {"rock": "문헌 규칙으로 남김(바위는 땅 지도에 짝이 없음)"}
else:
    LAND = ["숲", "풀덤불", "농경지", "건물", "맨땅", "습지", "물"]
    T2L = {"broadleaf": "숲", "conifer": "숲", "clearing": "풀덤불", "valley": "물", "rock": "맨땅"}
    TILENOLAND = {}
WU = ["1", "5"]; L12 = [f"{k}_{w}" for w in WU for k in LAND]; NL = len(L12)
HP = dict(max_iter=120, learning_rate=0.1, max_leaf_nodes=6, l2_regularization=1.0, min_samples_leaf=40, random_state=0)   # 검증표의 숲 모델과 같음
SPECIES = [("scopsowl", "소쩍새", "bird"), ("hawkowl", "솔부엉이", "bird"), ("badger", "오소리", "mammal"), ("roedeer", "노루", "mammal"),
           ("chipmunk", "다람쥐", "mammal"), ("redsquirrel", "청설모", "mammal"), ("hare", "멧토끼", "mammal")]
game = zf.Game(ROOT / "godot", "forest")


def load(grp):
    ev = pd.read_parquet(CACHE / "events.parquet"); L = pd.read_parquet(CACHE / "land.parquet"); d = np.load(CACHE / "Y.npz"); sp = pd.read_csv(CACHE / "species.csv")
    ev = ev.merge(L, on=["cx", "cy"], how="left")
    LANDK = ["숲", "풀덤불", "농경지", "건물", "맨땅", "습지", "물", "바다"]; LC = [f"{k}_{w}" for w in WU for k in LANDK]
    ok = ev[LC].notna().all(1).values & (ev["valid_1"].values > 0.5) & (ev.grp == grp).values
    cols = (sp.grp == grp).values
    D = ev[ok].reset_index(drop=True); Y = d["Y"][ok][:, cols].astype(np.float32); kor = sp.sp[cols].tolist()
    dd = D.doy.values / 365.0
    E = np.c_[np.log(D.nsp.values), np.log(D.nrec.values), dd, dd ** 2, (D.src == "knps").values, (D.src == "nes4").values].astype(np.float32)
    md = np.median(dd); Estd = np.array([np.log(np.median(D.nsp.values)), np.log(np.median(D.nrec.values)), md, md ** 2, 0, 0], np.float32)
    XL = D[L12].values.astype(np.float32)
    W = 1.0 / D.groupby(["cx", "cy"])["cx"].transform("size").values
    return D, XL, E, Estd, Y, kor, W


def mono_of(gid):
    d = {}
    for t, s in game.lit_rows(gid, T2L): d[T2L[t]] = s
    return d


def fit(X, y, E, mono, kind, w=None):
    n = NL + E.shape[1]
    if kind == "lin":
        mj = {}
        for k, v in (mono or {}).items():
            for wi in WU: mj[L12.index(f"{k}_{wi}")] = v
        return zf.LinModel(NL, mj).fit(np.c_[X, E], y)
    hp = dict(HP)
    if kind in ("add", "addw"): hp["interaction_cst"] = [[i] for i in range(n)]
    cst = None
    if mono:
        cst = [0] * n
        for k, v in mono.items():
            for wi in WU: cst[L12.index(f"{k}_{wi}")] = v
    return HGC(monotonic_cst=cst, **hp).fit(np.c_[X, E], y, sample_weight=w if kind == "addw" else None)


def dec(m, X, Estd): return m.decision_function(np.c_[X, np.tile(Estd, (len(X), 1))])


B, st = game.boards(); I, J = zf.neighbours(B)
S, noland = zf.shares(B, game.tiles, T2L, LAND); SB = np.c_[S, S]
log(FRAME, "판 모음", len(B), "이웃 짝", len(I), "처음 판", dict(zip(game.tiles, st.tolist())))
def lit_vec(gid, met):
    # 아이템의 놓을 자리(둥지 상자는 활엽수림, 침엽수림)가 판의 땅 칸에 달려 있어 판마다 셈(아이템은 0개)
    return np.array([game.lit_part(gid, dict(zip(game.tiles, b.tolist())), T2L, met) for b in B])
i0 = int(np.nonzero((B == st).all(1))[0][0])

data = {g: load(g) for g in ("bird", "mammal")}
CELLS = {}
for g, (D, XL, E, Estd, Y, kor, W) in data.items():
    C = D.drop_duplicates(["cx", "cy"]).reset_index(drop=True); CELLS[g] = (C[L12].values.astype(np.float32), zf.blocks(C.lat.values, C.lon.values))
XA = np.unique(np.r_[CELLS["bird"][0], CELLS["mammal"][0]], axis=0)
fmap = {}
for g in CELLS:
    for x, f in zip(*CELLS[g]): fmap[x.tobytes()] = f
afold = np.array([fmap[x.tobytes()] for x in XA])
XW = {w: XA[:, [L12.index(f"{k}_{w}") for k in LAND]].astype(float) for w in WU}

res = {"made": time.strftime("%Y-%m-%d"), "sklearn": sklearn.__version__, "frame": FRAME, "land": LAND, "tile2land": T2L,
       "boards": int(len(B)), "neighbour_pairs": int(len(I)), "start": dict(zip(game.tiles, st.tolist())), "species": {}}
keep = {}
for gid, name, grp in SPECIES:
    D, XL, E, Estd, Y, kor, W = data[grp]; y = Y[:, kor.index(name)]
    lines = game.rule_lines(gid, T2L)
    rule = sum(XL[:, L12.index(f"{k}_5")] * v for k, v in lines.items()) if lines else np.zeros(len(y))   # 검증표와 같음: 5km 몫
    r = {"name": name, "grp": grp, "records": int(y.sum()), "rule_lines": lines, "candidates": {}}
    mono = mono_of(gid) or None
    for cand, kind, mn in (("가", "hgb", None), ("나", "hgb", mono), ("마", "add", mono), ("바", "addw", mono), ("라", "lin", mono)):
        if cand != "가" and mn is None:
            r["candidates"][cand] = {"skip": "묶을 문헌, 기획서 줄이 없음"}; continue
        def cvp(fold, kind=kind, mn=mn):
            p = np.zeros(len(y))
            for k in range(5):
                tr, te = fold != k, fold == k
                m = fit(XL[tr], y[tr], E[tr], mn, kind, W[tr]); p[te] = dec(m, XL[te], Estd)
            return p
        c1 = zf.crit1(y, rule, cvp, D.lat.values, D.lon.values)
        full = fit(XL, y, E, mn, kind, W)
        C = CELLS[grp][0]; zc = dec(full, C, Estd)
        cuts = np.quantile(zc, [0.01, 0.5, 0.9, 0.995])
        for k in range(1, 4):
            if cuts[k] <= cuts[k - 1]: cuts[k] = cuts[k - 1] + 1e-6
        ms = zf.rank_score(cuts, dec(full, SB, Estd))
        EX = zf.aoa_block(XW, {gid: (lambda Xp, full=full: dec(full, Xp, Estd), XA.astype(float), {w: [L12.index(f"{k}_{w}") for k in LAND] for w in WU})}, afold, WU, LAND)
        ratio = zf.aoa_ratio(EX, gid, S, WU, landscape=True); known = noland | (ratio <= EX["hard"])
        rv = np.array([game.rule_score(gid, dict(zip(game.tiles, B[i].tolist()))) if noland[i] else 0.0 for i in range(len(B))]) if noland.any() else np.zeros(len(B))
        for lm in ("drop", "met"):
            lit = lit_vec(gid, lm == "met"); score = np.where(noland, rv, ms * lit)
            jd = zf.judge(game, gid, score, ms, known, B, I, J, T2L, c1)
            d = np.abs(B - st).sum(1) // 2; lv = game.level(score)
            jd["start"] = {"model": round(float(ms[i0]), 3), "lit": round(float(lit[i0]), 3), "score": round(float(score[i0]), 3), "level": int(lv[i0]), "r": round(float(ratio[i0]), 2)}
            jd["cells_to"] = {str(L): (int(d[(lv >= L) & known].min()) if ((lv >= L) & known).any() else None) for L in (1, 2)}
            jd["cuts"] = cuts.tolist(); jd["mono"] = mn or {}
            if jd["2"]["two_level_jumps"]:
                bad = (np.abs(lv[I] - lv[J]) >= 2) & known[I] & known[J]
                jd["2"]["examples"] = [[dict(zip(game.tiles, B[a].tolist())), round(float(score[a]), 3), dict(zip(game.tiles, B[b].tolist())), round(float(score[b]), 3)] for a, b in zip(I[bad][:2], J[bad][:2])]
            r["candidates"][f"{cand}/{lm}"] = jd
            keep[(gid, cand, lm)] = (full, cuts, EX, mn, kind)
            log(name, cand, lm, "통과" if jd["pass"] else "못 넘음", {k: jd[k]["pass"] for k in "12345"}, "AUC", c1["model_auc_mean"], "규칙", c1["rule_auc"], c1["wins"],
                "튐", jd["2"]["two_level_jumps"], "처음", jd["start"], "칸", jd["cells_to"])
    order = [f"{c}/{l}" for l in ("drop", "met") for c in ("나", "마", "바", "라", "가")]
    passed = [k for k in order if r["candidates"].get(k, {}).get("pass")]
    r["pick"] = passed[0] if passed else None; r["verdict"] = ("모델(" + passed[0] + ")") if passed else "규칙"
    res["species"][gid] = r

json.dump(res, open(ROOT / f"model/forest/results/forest_pick_{FRAME}.json", "w"), ensure_ascii=False, indent=1, default=float)
log("끝", {g: r["pick"] for g, r in res["species"].items()})

if EXPORT:
    picked = {g: r["pick"] for g, r in res["species"].items() if r["pick"]}
    lms = {p.split("/")[1] for p in picked.values()}
    assert len(lms) <= 1, "문헌 몫의 꼴이 종마다 다름: 구역에 하나만 둘 수 있음"
    out = {"zone": "forest", "version": time.strftime("%Y-%m-%d"), "draft": "둘째 판 (GD-57). 기준을 넘은 종만 담음(reports/숲과 바닷가에 붙일 모델.md)",
           "source": "5차, 4차 전국자연환경조사와 국립공원 조사의 새(4~8월)와 포유류 (model/forest/cache)",
           "features": L12, "land": LAND, "windows": WU, "tileShare": None, "stdEffort": [],
           "stdEffortNote": "조사 조건은 무리(새, 포유류)마다의 표준값으로 나무 안에 접어 넣었음",
           "tile2land": T2L, "tileNoLand": TILENOLAND, "background5": None, "species": {}, "boardMode": "landscape", "hintRule": "literature",
           "litMode": (lms.pop() if lms else "drop")}
    aoa = None; GRID = zf.board_grid()
    for gid, key in picked.items():
        cand, lm = key.split("/"); full, cuts, EX, mn, kind = keep[(gid, cand, lm)]
        D, XL, E, Estd, Y, kor, W = data[dict((s[0], s[2]) for s in SPECIES)[gid]]
        y = Y[:, kor.index(res["species"][gid]["name"])]
        ex = (lambda m, nt=None: m.export(Estd, GRID)) if kind == "lin" else (lambda m, nt=None: zf.export_tree(m, NL, Estd, nt))
        mod = ex(full); fold = zf.blocks(D.lat.values, D.lon.values)
        folds = [ex(fit(XL[fold != k], y[fold != k], E[fold != k], mn, kind, W[fold != k]), 50) for k in range(5)]
        Sb = SB[::17]; diff = float(np.abs(zf.run_tree(mod, Sb) - dec(full, Sb, Estd)).max())
        dirs = {k: v for k, v in (mn or {}).items()}
        out["species"][gid] = {"name": res["species"][gid]["name"], "grp": res["species"][gid]["grp"], "dirs": dirs, "cuts": [float(c) for c in cuts], "model": mod, "folds": folds}
        res["species"][gid]["export_max_diff"] = float("%.2g" % diff)
        if aoa is None: aoa = {k: v for k, v in EX.items() if k != "species"}; aoa["species"] = {}
        aoa["species"][gid] = EX["species"][gid]
        log("내보냄", gid, key, "접은 나무 차이", "%.2g" % diff)
    out["aoaSp"] = aoa
    out["cutRef"] = "숲 조사 1km 칸(그 무리의 사건이 있는 칸)의 모델 점수(로짓) 순위 (1%, 50%, 90%, 99.5%). 조사 조건은 그 무리의 표준값"
    chk = {"X": XA[::max(1, len(XA) // 40)][:40].astype(float).tolist(), "logit": {}}
    for gid, key in picked.items():
        cand, lm = key.split("/"); full = keep[(gid, cand, lm)][0]; Estd = data[dict((s[0], s[2]) for s in SPECIES)[gid]][3]
        chk["logit"][gid] = dec(full, np.array(chk["X"]), Estd).tolist()
    res["check"] = chk
    json.dump(out, open(ROOT / "model/export/student_forest.json", "w"), ensure_ascii=False, separators=(",", ":"))
    json.dump(res, open(ROOT / f"model/forest/results/forest_pick_{FRAME}.json", "w"), ensure_ascii=False, indent=1, default=float)
    log("내보냄 끝", picked)
