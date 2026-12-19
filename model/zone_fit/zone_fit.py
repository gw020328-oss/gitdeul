"""GD-57 구역에 붙일 모델을 같은 기준으로 재는 공통 셈 (2026-12-19)

기준은 reports/숲과 바닷가에 붙일 모델.md 의 "기준"(재기 전에 고정)과 같음.
- 판 모음: 처음 판에서 칸을 K(20)번 안쪽으로 바꿔 닿는 모든 판(칸 개수의 짝, 37칸). 아이템과 꾸밈은 0개
- 점수: 게임이 내는 값. 모델 종은 모델 점수(rank_score) x 문헌 몫(lit_part), 나머지는 generic_score (godot/core/rules.gd 와 같은 셈)
- 기준 1 가린 지역(블록 나눔 열 번), 2 한 칸에 두 단계 튐 없음, 3 높음에 닿음, 4 판에 따라 움직임, 5 문헌과 거꾸로 가지 않음

게임 자료(species.json, zones.json, base.json, config.json)는 읽기만 함.
"""
import json, itertools
from pathlib import Path
import numpy as np
from scipy.spatial import cKDTree
from sklearn.metrics import roc_auc_score

NEED = {"strong": 5.0, "some": 3.0, "item": 2.0}
WGT = {"strong": 2.0, "some": 1.0, "item": 0.6}
PEN = {"strong": (0.85, 1.0, 5.0), "some": (0.5, 2.0, 6.0)}
LIT_VAL = {"strong": 2.0, "some": 1.0}          # 검증표의 문헌 규칙 값(강함 2, 약함 1, 꺼림은 음수)
NCELL = 37
K_CHANGES = 20


def blocks(lat, lon, km=50, k=5, seed=0):   # model/scripts/feat.py 의 blocks 와 같음(seed 만 바꿔 씀)
    x = np.asarray(lon) * np.cos(np.radians(36.5)) * 111.32; y = np.asarray(lat) * 110.57
    b = np.floor(x / km).astype(int) * 10000 + np.floor(y / km).astype(int)
    ub = np.unique(b); perm = np.random.default_rng(seed).permutation(len(ub)); m = {u: perm[i] % k for i, u in enumerate(ub)}
    return np.array([m[u] for u in b])


def auc(y, p):
    return float(roc_auc_score(y, p)) if 0 < y.sum() < len(y) else float("nan")


def src_kind(frm):
    f = str(frm or "")
    if f.startswith("문헌"): return "문헌"
    if f.startswith("짐작"): return "짐작"
    if "예전 모델" in f: return "예전 모델"
    return "기획서"


class Game:
    """한 구역의 게임 자료(종의 좋아함과 꺼림, 아이템, 처음 판)를 읽어 rules.gd 와 같은 셈을 함"""

    def __init__(self, godot: Path, zone: str):
        G = Path(godot)
        raw = json.load(open(G / "data/content/species.json"))
        allsp = raw if isinstance(raw, list) else raw.get("species", raw)
        self.sp = {s["id"]: s for s in allsp if s.get("zone") == zone}
        zz = json.load(open(G / "data/content/zones.json")); zl = zz if isinstance(zz, list) else zz.get("zones", zz)
        self.z = next(z for z in zl if z["id"] == zone)
        self.items = {it["id"]: it for it in self.z.get("items", [])}
        base = json.load(open(G / "data/base.json"))["zoneCfg"][zone]
        self.tiles = [t["id"] for t in self.z["tiles"]]
        if base["base"] not in self.tiles: self.tiles.append(base["base"])   # 냇가의 둔치처럼 칠할 수 없는 바탕 칸
        self.start = {t: 0 for t in self.tiles}
        for t in base["start"].values(): self.start[t] += 1
        self.start[base["base"]] = NCELL - sum(v for k, v in self.start.items() if k != base["base"])
        self.cfg = json.load(open(G / "data/config.json"))
        self.cut = [float(v) for v in self.cfg["levelCut"]]

    # ---- rules.gd 의 셈 (판 n: 칸 id -> 개수. 아이템은 '@id') ----
    @staticmethod
    def cnt(n, t): return n.get("@" + t, n.get(t, 0))

    def like_list(self, sp):
        out = list(sp["likes"])
        for l in sp.get("itemLikes") or []:
            if l["item"] in self.items and l["item"] != "sign": out.append({"tile": l["item"], "weight": "item"})
        return out

    def usable(self, l, n):
        if l["weight"] != "item": return True
        pl = self.items[l["tile"]].get("placeOn", ["*"])
        return "*" in pl or any(n.get(t, 0) > 0 for t in pl)

    def like_parts(self, sp, n):
        return [(WGT[l["weight"]], 1.0 if l.get("met") else min(1.0, max(0.0, self.cnt(n, l["tile"]) / NEED[l["weight"]])))
                for l in self.like_list(sp) if self.usable(l, n)]

    @staticmethod
    def pen(sp, n, s):
        for d in sp.get("dislikes", []):
            p, free, span = PEN.get(d["weight"], PEN["some"])
            s *= 1 - p * min(1.0, max(0.0, (Game.cnt(n, d["tile"]) - free) / span))
        return s

    def generic(self, sp, n):
        ps = self.like_parts(sp, n); s = 0.5
        if ps: s = sum(w * p for w, p in ps) / sum(w for w, p in ps)
        return self.pen(sp, n, s)

    def lit_sp(self, id, t2l, met=False):
        sp = dict(self.sp[id])
        if met:
            sp["likes"] = [dict(l, met=True) for l in sp["likes"] if l["tile"] in t2l] + [l for l in sp["likes"] if l["tile"] not in t2l]
        else:
            sp["likes"] = [l for l in sp["likes"] if l["tile"] not in t2l]
        sp["dislikes"] = [d for d in sp.get("dislikes", []) if d["tile"] not in t2l]
        return sp

    def lit_part(self, id, n, t2l, met=False):
        sp = self.lit_sp(id, t2l, met)
        s = self.generic(sp, n) if self.like_parts(sp, n) else self.pen(sp, n, 1.0)
        return min(1.0, max(0.0, s))

    def rule_score(self, id, n):
        return min(1.0, max(0.0, self.generic(self.sp[id], n)))

    def level(self, s):
        return np.where(s >= self.cut[1], 2, np.where(s >= self.cut[0], 1, 0))

    # ---- 판 모음 ----
    def boards(self, k=K_CHANGES):
        T = len(self.tiles); st = np.array([self.start[t] for t in self.tiles])
        comps = np.array([c for c in _compositions(NCELL, T)], dtype=np.int16)
        dist = np.abs(comps - st).sum(1) // 2
        return comps[dist <= k], st

    def lit_rows(self, id, t2l):
        """기준 5에 쓸 줄: 모델의 땅에 짝이 있는 칸의 문헌, 기획서 줄(짐작과 예전 모델은 뺌). (칸, 방향)"""
        out = []
        for l in self.sp[id]["likes"]:
            if l["tile"] in t2l and src_kind(l.get("from")) in ("문헌", "기획서"): out.append((l["tile"], 1))
        for d in self.sp[id].get("dislikes", []):
            if d["tile"] in t2l and src_kind(d.get("from")) in ("문헌", "기획서"): out.append((d["tile"], -1))
        return out

    def rule_lines(self, id, t2l):
        """검증표의 문헌 규칙: 모델의 땅마다 값(같은 땅에 칸이 둘이면 절댓값이 큰 것)"""
        v = {}
        for l in self.sp[id]["likes"]:
            if l["tile"] in t2l:
                k = t2l[l["tile"]]; v[k] = max(v.get(k, 0), LIT_VAL[l["weight"]], key=abs)
        for d in self.sp[id].get("dislikes", []):
            if d["tile"] in t2l:
                k = t2l[d["tile"]]; v[k] = max(v.get(k, 0), -LIT_VAL[d["weight"]], key=abs)
        return v


def _compositions(n, k):
    for c in itertools.combinations(range(n + k - 1), k - 1):
        prev = -1; out = []
        for x in c: out.append(x - prev - 1); prev = x
        out.append(n + k - 2 - prev); yield out


def shares(B, tiles, t2l, land):
    """판 개수(N x 칸) -> 모델의 땅 몫(N x 땅). field_model.gd 의 shares 와 같음(모델의 땅으로 셀 칸끼리 나눔)"""
    S = np.zeros((len(B), len(land)))
    for i, t in enumerate(tiles):
        if t in t2l: S[:, land.index(t2l[t])] += B[:, i]
    tot = S.sum(1, keepdims=True)
    return np.divide(S, tot, out=np.zeros_like(S), where=tot > 0), tot[:, 0] == 0


def rank_score(cuts, z):
    c = np.asarray(cuts); a = np.array([0, .4, .7, 1.0]); out = np.ones_like(z)
    out[z <= c[0]] = 0.0
    for k in range(3):
        m = (z > c[k]) & (z <= c[k + 1]); out[m] = a[k] + (a[k + 1] - a[k]) * (z[m] - c[k]) / (c[k + 1] - c[k])
    return out


def aoa_ratio(EX, gid, S, windows, landscape=True):
    """field_model.gd 의 ratio(종마다 무게를 둔 가장 가까운 기준점 거리 / dbar / T). 창이 여럿이면 큰 쪽"""
    r = np.zeros(len(S))
    for w in (windows if landscape else windows[:1]):
        e = EX["species"][gid][w]; wv = np.array(e["w"]); ref = np.array(EX["ref" + w]) * wv
        z = (S - np.array(EX["mu" + w])) / np.array(EX["sd" + w]) * wv
        d = cKDTree(ref).query(z)[0]
        r = np.maximum(r, d / e["dbar"] / e["T"])
    return r


def neighbours(B):
    """칸 하나를 다른 칸으로 바꾼 이웃 짝(i, j). 둘 다 B 안에 있을 때만"""
    T = B.shape[1]; base = NCELL + 1
    key = (B.astype(np.int64) * (base ** np.arange(T))).sum(1); order = np.argsort(key); ks = key[order]
    I, J = [], []
    for a in range(T):
        for b in range(T):
            if a == b: continue
            m = B[:, a] > 0
            nk = key[m] - base ** a + base ** b
            pos = np.searchsorted(ks, nk); pos[pos >= len(ks)] = 0
            hit = ks[pos] == nk
            I.append(np.nonzero(m)[0][hit]); J.append(order[pos[hit]])
    I = np.concatenate(I); J = np.concatenate(J); keep = I < J
    return I[keep], J[keep]


def judge(game, gid, score, model_score, known, B, I, J, t2l, crit1):
    """기준 2~5. score: 게임 점수(판 모음), model_score: 모델 점수만(기준 5), known: 모름이 아닌 판"""
    lv = game.level(score); st_i = None
    kn = known
    jumps = int(((np.abs(lv[I] - lv[J]) >= 2) & kn[I] & kn[J]).sum())
    pairs = int((kn[I] & kn[J]).sum())
    hi = bool(((lv == 2) & kn).any()); levels = sorted(set(lv[kn].tolist()))
    # 기준 5: 줄의 칸을 한 칸 늘림(다른 칸 하나를 줄인 이웃 판 모두의 평균)
    dirs = {}
    tiles = game.tiles
    for t, sgn in game.lit_rows(gid, t2l):
        a = tiles.index(t); d = []
        # I->J 또는 J->I 가 a 칸 하나를 늘린 것인 짝
        up = (B[J, a] - B[I, a]) == 1
        dn = (B[I, a] - B[J, a]) == 1
        ok = kn[I] & kn[J]
        d = np.r_[model_score[J[up & ok]] - model_score[I[up & ok]], model_score[I[dn & ok]] - model_score[J[dn & ok]]]
        mean = float(d.mean()) if len(d) else float("nan")
        dirs[f"{t}{'+' if sgn > 0 else '-'}"] = {"mean": round(mean, 4), "n": int(len(d)), "ok": bool(not (mean * sgn < 0))}
    c2 = jumps == 0; c3 = hi; c4 = len(levels) > 1; c5 = all(v["ok"] for v in dirs.values())
    return {"1": crit1, "2": {"pass": c2, "two_level_jumps": jumps, "pairs": pairs},
            "3": {"pass": c3, "high_boards": int(((lv == 2) & kn).sum())},
            "4": {"pass": c4, "levels": levels, "share": [round(float(((lv == k) & kn).sum() / max(1, kn.sum())), 4) for k in range(3)]},
            "5": {"pass": c5, "dirs": dirs}, "known_boards": int(kn.sum()), "boards": int(len(B)),
            "pass": bool(crit1["pass"] and c2 and c3 and c4 and c5)}


def crit1(y, rule, cv_pred, lat, lon, seeds=range(10)):
    """기준 1: 블록 나눔을 열 번 바꿔 모델 AUC 와 문헌 규칙 AUC 를 견줌. cv_pred(fold) -> 접기 밖 예측"""
    ra = auc(y, rule); ms = []
    for s in seeds:
        ms.append(auc(y, cv_pred(blocks(lat, lon, seed=s))))
    ms = np.array(ms); wins = int((ms > ra).sum())
    return {"pass": bool(ms.mean() > ra and wins >= 7), "model_auc_mean": round(float(ms.mean()), 4), "model_auc_min": round(float(ms.min()), 4),
            "model_auc_seed0": round(float(ms[0]), 4), "rule_auc": round(ra, 4), "wins": wins}


def export_tree(est, nfeat, estd=None, ntree=None):
    """sklearn 부스팅을 게임 꼴의 나무로. nfeat 이상의 입력(조사 조건)은 표준값 estd 로 따라가 접음"""
    trees = []
    for it in est._predictors[:ntree]:
        nd = it[0].nodes; out = []
        def walk(i):
            while not nd[i]["is_leaf"] and int(nd[i]["feature_idx"]) >= nfeat:
                f = int(nd[i]["feature_idx"]) - nfeat
                i = int(nd[i]["left"]) if float(estd[f]) <= float(nd[i]["num_threshold"]) else int(nd[i]["right"])
            k = len(out); out.append(None)
            if nd[i]["is_leaf"]:
                out[k] = [round(float(nd[i]["value"]), 6)]
            else:
                l = walk(int(nd[i]["left"])); r = walk(int(nd[i]["right"]))
                out[k] = [int(nd[i]["feature_idx"]), float(nd[i]["num_threshold"]), l, r]
            return k
        walk(0); trees.append(out)
    return {"base": round(float(np.ravel(est._baseline_prediction)[0]), 6), "trees": trees}


def run_tree(mod, X):
    """게임 꼴 나무를 판 여럿에 (field_model.gd 의 _run 과 같음)"""
    z = np.full(len(X), mod["base"])
    for tr in mod["trees"]:
        idx = np.zeros(len(X), int); nodes = tr
        for _ in range(64):
            isl = np.array([len(nodes[i]) == 1 for i in idx])
            if isl.all(): break
            for i in np.unique(idx[~isl]):
                m = (idx == i) & ~isl; f, thr, l, r = nodes[i]
                idx[m] = np.where(X[m, f] <= thr, l, r)
        z += np.array([nodes[i][0] for i in idx])
    return z


def aoa_block(XW, models_x, fold, windows, land, seed=0):
    """기록 범위(model/stream/stream_fish.py 와 같은 방법). XW: 창마다 땅 몫의 기준점, models_x: gid -> (예측 함수, 창별 입력 열)"""
    MU = {w: XW[w].mean(0) for w in windows}; SD = {w: XW[w].std(0) + 1e-9 for w in windows}; Z = {w: (XW[w] - MU[w]) / SD[w] for w in windows}
    EX = {"cols": land, "hard": 3.0, "species": {}}
    for w in ("1", "5"):
        ww = w if w in windows else windows[0]
        EX["mu" + w] = np.round(MU[ww], 5).tolist(); EX["sd" + w] = np.round(SD[ww], 5).tolist(); EX["ref" + w] = np.round(Z[ww], 4).tolist()
    for gid, (pred, Xfull, cols) in models_x.items():
        rng = np.random.default_rng(seed); b0 = pred(Xfull); EX["species"][gid] = {}
        for w in ("1", "5"):
            ww = w if w in windows else windows[0]
            imp = np.zeros(len(land))
            for jj, i in enumerate(cols[ww]):
                Xp = Xfull.copy(); Xp[:, i] = rng.permutation(Xp[:, i]); imp[jj] = np.abs(pred(Xp) - b0).mean()
            wv = imp / imp.sum() if imp.sum() > 0 else np.full(len(land), 1 / len(land)); Zw = Z[ww] * wv
            dbar = float(np.mean([np.sqrt(((Zw[i] - Zw) ** 2).sum(1)).sum() / (len(Zw) - 1) for i in range(0, len(Zw), 7)]))
            di = np.zeros(len(Zw))
            for k in range(5):
                a, b = fold != k, fold == k
                if b.any() and a.any(): di[b] = cKDTree(Zw[a]).query(Zw[b])[0] / dbar
            q1, q3 = np.quantile(di, [.25, .75]); T = float(q3 + 1.5 * (q3 - q1))
            EX["species"][gid][w] = {"w": np.round(wv, 5).tolist(), "dbar": round(dbar, 5), "T": round(T, 4)}
    return EX


class LinModel:
    """라: 문헌 방향을 지키는 로지스틱(매끈함). 땅 입력의 계수가 문헌, 기획서 줄과 반대면 그 입력을 빼고 다시 맞춤.
    게임 꼴로는 땅 입력마다 나무 하나(판이 낼 수 있는 몫마다 잎 하나)로 옮김: 37칸 판의 몫에서는 값이 같음"""

    def __init__(self, nland, mono=None, C=1.0):
        self.nland = nland; self.mono = mono or {}; self.C = C

    def fit(self, X, y):
        from sklearn.linear_model import LogisticRegression
        self.mu = X.mean(0); self.sd = X.std(0) + 1e-9; Z = (X - self.mu) / self.sd
        use = np.ones(X.shape[1], bool); use[:self.nland] = X[:, :self.nland].std(0) > 1e-9
        for _ in range(X.shape[1]):
            m = LogisticRegression(C=self.C, max_iter=5000).fit(Z[:, use], y)
            coef = np.zeros(X.shape[1]); coef[use] = m.coef_[0]
            bad = [j for j, s in self.mono.items() if j < self.nland and use[j] and coef[j] * s < 0]
            if not bad: break
            use[bad[0]] = False
        self.coef = coef; self.b = float(m.intercept_[0]); self.dropped = [int(j) for j in np.nonzero(~use[:self.nland])[0]]
        return self

    def decision_function(self, X):
        return self.b + ((X - self.mu) / self.sd) @ self.coef

    def export(self, estd=None, grid=None):
        """게임 꼴. 조사 조건(nland 뒤)은 표준값으로 base 에 접음. grid: 땅 몫이 가질 수 있는 값(정렬)"""
        base = self.b - float(((self.mu[:self.nland]) / self.sd[:self.nland]) @ self.coef[:self.nland])
        if estd is not None and len(self.coef) > self.nland:
            base += float(((np.asarray(estd) - self.mu[self.nland:]) / self.sd[self.nland:]) @ self.coef[self.nland:])
        trees = []
        for j in range(self.nland):
            if self.coef[j] == 0: continue
            k = self.coef[j] / self.sd[j]; vals = np.asarray(grid)
            nodes = []
            def build(lo, hi):
                i = len(nodes); nodes.append(None)
                if lo == hi:
                    nodes[i] = [round(float(k * vals[lo]), 8)]
                else:
                    mid = (lo + hi) // 2
                    l = build(lo, mid); r = build(mid + 1, hi)
                    nodes[i] = [j, float((vals[mid] + vals[mid + 1]) / 2), l, r]
                return i
            build(0, len(vals) - 1); trees.append(nodes)
        return {"base": round(float(base), 8), "trees": trees}


def board_grid(ncell=NCELL):
    """판의 땅 몫이 가질 수 있는 값(c/m, 1 <= m <= 37)"""
    return np.array(sorted({c / m for m in range(1, ncell + 1) for c in range(m + 1)}))
