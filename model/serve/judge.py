"""겨울 들녘 판단 창구 (서버용). 준형의 가짜 판단 창구와 같은 모양으로 주고받는다.
같은 학생 모델 파일(export/student_field.json)을 브라우저(connect/field_model.js 의 GD_FM.judge)와 함께 읽는다.
외부 라이브러리 없이 표준 파이썬만 쓴다. FastAPI 에서는 judge(입력 dict) 를 그대로 부르면 된다.

입력  {"counts": {"P": 4, "Q": 0, "M": 1, "W": 0, "R": 0, "F": 2, "G": 29, "V": 1, "H": 0, "S": 0}, "signs": 0}
      P 논, Q 물 댄 논(물꼬), M 습지, W 물, R 갈대밭, F 숲, G 풀밭, V 집터, H 비닐하우스, S 볏짚 판 논
출력  {"zone": "field", "unknown": false, "distance": 0.76, "species": {"crane": {"name": "두루미", "come": 0.45, "comeLevel": "보통",
       "stay": 0.40, "stayLevel": "보통", "text": "...", "basis": {"come": "모델", "stay": "모델과 문헌 규칙"}}, ...}}
come, stay 는 0~1 이고 확률이 아니다. 실제 들녘 지점 사이의 순위를 늘인 값이라 0.4 아래가 낮음, 0.7 위가 높음이다."""
import json, math
from pathlib import Path
import os
M = json.load(open(os.environ.get("GD_MODEL_JSON") or (Path(__file__).resolve().parents[1] / "export/student_field.json"), encoding="utf-8"))   # 다른 판을 견줄 때만 GD_MODEL_JSON 으로 바꿈
LAND = M["land"]; LI = {k: i for i, k in enumerate(LAND)}
CODE2TILE = {"P": "paddy", "Q": "paddy", "S": "paddy", "M": "marsh", "W": "water", "R": "reedbed", "F": "wood", "G": "grass", "V": "house", "H": "greenhouse"}
TILE2CODE = {"paddy": "P", "marsh": "M", "water": "W", "reedbed": "R", "wood": "F", "grass": "G", "house": "V", "greenhouse": "H"}
NAME = {"paddy": "논", "marsh": "습지", "water": "물", "reedbed": "갈대밭", "grass": "풀밭", "wood": "숲", "house": "집터", "greenhouse": "비닐하우스"}
LV = ["낮음", "보통", "높음"]; PAINT = ["paddy", "marsh", "water", "reedbed", "grass", "wood"]; GAIN = 0.2
WET_ROOST = {"crane": 1, "stork": 1, "beangoose": 1, "wfgoose": 0.5}

def josa(w, pair):
    c = ord(w[-1]) - 0xAC00; has = 0 <= c <= 11171 and c % 28 > 0; a, b = pair.split("/"); return w + (a if has else b)
def to_n(inp):
    """창구의 입력 -> 데모 rules.counts 와 같은 모양"""
    c = {k: int(v) for k, v in (inp.get("counts") or {}).items()}; n = {t: 0 for t in NAME}
    for k, v in c.items():
        if k in CODE2TILE: n[CODE2TILE[k]] += v
    n["@watergate"] = c.get("Q", 0); n["sold"] = c.get("S", 0); n["soldable"] = c.get("P", 0) + c.get("Q", 0) + c.get("S", 0)
    n["@sign"] = int(inp.get("signs", 0)); n["intruder"] = 1 if inp.get("intruder") else 0; n["cells"] = sum(n[t] for t in NAME); return n

mode = M.get("boardMode", "core")
def shares(n):
    s = [0.0] * len(LAND); tot = 0
    for t, land in M["tile2land"].items():
        c = n.get(t, 0)
        if c > 0: s[LI[land]] += c; tot += c
    return [v / tot for v in s] if tot else s
def features(n):
    sh = shares(n); x = []; f5 = M["tileShare"]["5"] * 37 if "5" in M["tileShare"] else 0
    for w in M["windows"]:
        if w == "1" or mode == "landscape": x += sh
        else: x += [b * (1 - f5) + sh[i] * f5 for i, b in enumerate(M["background5"])]
    return x + M["stdEffort"]
def run(mod, x):
    s = mod["base"]
    for tr in mod["trees"]:
        d = tr[0]
        while len(d) > 1: d = tr[d[2]] if x[d[0]] <= d[1] else tr[d[3]]
        s += d[0]
    return s
def logit(sp, x): return run(M["species"][sp]["model"], x)
def rank_score(sp, z):
    c = M["species"][sp]["cuts"]; a = [0, 0.4, 0.7, 1]
    if z <= c[0]: return 0.0
    for k in range(3):
        if z <= c[k + 1]: return a[k] + (a[k + 1] - a[k]) * (z - c[k]) / (c[k + 1] - c[k])
    return 1.0
def roost(n): return min(1.0, (n.get("@watergate", 0) + n.get("marsh", 0) + 0.5 * n.get("reedbed", 0) + 0.5 * n.get("water", 0)) / 2)
# 두루미 잠자리 규칙 (field_model.js 와 같음). 방향은 문헌(문화재청 고시 제2022-53호, 유승화 외 2011), 0.6배와 칸 수, 물꼬를 잠자리로 세는 것은 게임 규칙
def literature(sp, n): return 0.6 + 0.4 * roost(n) if sp == "crane" else 1.0
def score(sp, n): return rank_score(sp, logit(sp, features(n))) * literature(sp, n)
def basis(sp): return {"come": "모델과 문헌 규칙", "stay": "모델과 문헌 규칙", "note": "잠자리가 필요하다는 방향은 문헌, 0.6배라는 크기와 물꼬를 잠자리로 세는 것은 게임 규칙"} if sp == "crane" else {"come": "모델", "stay": "모델과 문헌 규칙"}
def level(s): return 2 if s >= 0.7 else 1 if s >= 0.4 else 0
# 아직 모름은 종마다 (12월 1일, field_model.js 와 같음). r <= 1 범위 안, 1 < r <= H 덜 확실, r > H 모름
AS = M["aoaSp"]; H = AS["hard"]
def _distw(ref, mu, sd, e, sh):
    z = [(sh[j] - mu[j]) / sd[j] * e["w"][j] for j in range(len(LAND))]
    return math.sqrt(min(sum((z[j] - r[j] * e["w"][j]) ** 2 for j in range(len(z))) for r in ref)) / e["dbar"] / e["T"]
def ratio(sp, n):
    sh = shares(n); e = AS["species"][sp]; r = _distw(AS["ref1"], AS["mu1"], AS["sd1"], e["1"], sh)
    if mode == "landscape": r = max(r, _distw(AS["ref5"], AS["mu5"], AS["sd5"], e["5"], sh))
    return r
def unknown_sp(sp, n): return ratio(sp, n) > H
def uncertain_sp(sp, n): r = ratio(sp, n); return 1 < r <= H
def dissimilarity(n): return max(ratio(sp, n) for sp in M["species"])
def unknown(n): return all(unknown_sp(sp, n) for sp in M["species"])
def likes(sp, t): return M["species"][sp]["dirs"].get(M["tile2land"][t], 0) > 0
def add_tiles(sp, n, T, k):
    m = dict(n); m[T] = m.get(T, 0) + k; left = k
    order = ["grass"] + sorted([d for d in PAINT if d != "grass"], key=lambda d: -m.get(d, 0))
    for D in order:
        if D == T or likes(sp, D) or M["tile2land"][D] == M["tile2land"][T]: continue
        t = min(left, m.get(D, 0)); m[D] -= t; left -= t
        if not left: break
    return None if left else m
def remove_tiles(n, T, k):
    if n.get(T, 0) < k: return None
    m = dict(n); m[T] -= k; m["grass"] = m.get("grass", 0) + k; return m
def add_targets(sp): return [t for t in PAINT if t != "grass" or likes(sp, t)]
# 귀띔은 문헌 방향이 있는 땅만 권함 (12월 8일, hintRule "literature". field_model.js 와 같음). 판단 숫자는 그대로
def lit_only(): return M.get("hintRule") == "literature"
def dir_of(sp, t): return M["species"][sp]["dirs"].get(M["tile2land"][t], 0)
def ok_add(sp, t): return not lit_only() or dir_of(sp, t) > 0
def ok_rm(sp, t): return not lit_only() or dir_of(sp, t) < 0
def hint(sp, n):
    L = level(score(sp, n))
    if L == 2: return None
    best = None; tries = [(T, k, False) for T in add_targets(sp) if ok_add(sp, T) for k in range(1, 11)]
    tries += [(T, k, True) for T in ("greenhouse", "wood") if ok_rm(sp, T) for k in range(1, min(10, n.get(T, 0)) + 1)]
    for T, k, less in tries:     # JS 와 같은 차례로 본다
        if best and k >= best["k"]: continue
        m = remove_tiles(n, T, k) if less else add_tiles(sp, n, T, k)
        if m is None: continue
        if level(score(sp, m)) > L and not unknown_sp(sp, m) and not uncertain_sp(sp, m): best = {"T": T, "k": k, "L": L, "less": less, "m": m}
    if not best: return None
    x0, x1 = features(n), features(best["m"]); f = M["species"][sp]["folds"]; l0, l1 = literature(sp, n), literature(sp, best["m"])
    best["agree"] = sum(1 for mod in f if rank_score(sp, run(mod, x1)) * l1 > rank_score(sp, run(mod, x0)) * l0); best["stable"] = best["agree"] >= 4; return best
def lack_excess(sp, n):
    if sp == "crane" and roost(n) < 1:   # 잠잘 물가가 모자라면 그것부터 (문헌 규칙). 습지를 더하면 범위 밖이면 물
        mm = add_tiles(sp, n, "marsh", 1); return ("marsh" if mm is not None and not unknown_sp(sp, mm) and not uncertain_sp(sp, mm) else "water", 1.0), None
    x0 = logit(sp, features(n)); lack = excess = None
    for T in [t for t in add_targets(sp) if ok_add(sp, t)]:
        m = add_tiles(sp, n, T, 2)
        if m is None or unknown_sp(sp, m): continue   # 그 종에게 모름이 되는 칸은 권하지 않는다
        g = logit(sp, features(m)) - x0
        if g > GAIN and (lack is None or g > lack[1]): lack = (T, g)
    for T in [t for t in ("greenhouse", "wood", "grass", "paddy", "water", "marsh", "reedbed") if ok_rm(sp, t)]:
        m = remove_tiles(n, T, 2)
        if m is None: continue
        g = logit(sp, features(m)) - x0
        if g > GAIN and (excess is None or g > excess[1]): excess = (T, g)
    return lack, excess
def care(n):
    c = (1 if n.get("@sign", 0) > 0 else 0); left = 1 - n["sold"] / n["soldable"] if n["soldable"] else 0
    if n["soldable"] >= 2 and left >= 0.7: c += 1
    return min(1, c / 3)
def stay(sp, n):
    wg = min(2, n.get("@watergate", 0)) * 0.05 * WET_ROOST.get(sp, 0); sold = n["sold"] / n["soldable"] if n["soldable"] else 0
    food = 1 - 0.3 * sold if sp in ("crane", "beangoose", "wfgoose") else 1
    return max(0.0, min(1.0, score(sp, n) * food * (0.74 + 0.26 * care(n)) * (0.8 if n.get("intruder") else 1) + wg))
UNC = " 다만 이런 땅은 기록이 드물어 덜 확실해요."
def text(sp, n, unk):
    if unk or unknown_sp(sp, n): return "이런 땅은 관찰 기록에 거의 없어요. 그래서 AI는 짐작하지 않고 모른다고 말해요."
    return text0(sp, n) + (UNC if uncertain_sp(sp, n) else "")
def text0(sp, n):
    nm = M["species"][sp]["name"]
    s = score(sp, n)
    if level(s) == 2: return josa(nm, "이/가") + " 올 가능성이 높아요. 그래도 매번 오는 건 아니에요. 머물게 하려면 조용히 지켜보고 돌봄 아이템을 놓아 보세요."
    h = hint(sp, n)
    if h and h["stable"]:
        return josa(NAME[h["T"]], "을/를") + " " + str(h["k"]) + ("칸 줄이면 " if h["less"] else "칸 더 두면 ") + josa(nm, "이/가") + " 올 가능성이 '" + LV[h["L"] + 1] + "'으로 올라가요."
    lack, excess = lack_excess(sp, n)
    r = josa(nm, "은/는") + " 칸 몇 개로는 부족해요."
    if lack: r += " " + josa(NAME[lack[0]], "이/가") + " 더 있으면 좋아요."
    if excess: r += " " + josa(NAME[excess[0]], "이/가") + " 많아 꺼려요."
    return r
def judge(inp):
    n = to_n(inp); d = dissimilarity(n); unk = unknown(n); out = {"zone": "field", "mode": mode, "unknown": unk, "distance": round(d, 3), "species": {}}
    for sp in M["species"]:
        c, st = score(sp, n), stay(sp, n)
        r = ratio(sp, n)
        out["species"][sp] = {"name": M["species"][sp]["name"], "come": round(c, 3), "comeLevel": LV[level(c)], "stay": round(st, 3), "stayLevel": LV[level(st)],
                              "unknown": r > H, "uncertain": 1 < r <= H, "distance": round(r, 3), "text": text(sp, n, unk), "basis": basis(sp)}
    return out

if __name__ == "__main__":
    import sys
    inp = json.loads(sys.argv[1]) if len(sys.argv) > 1 else {"counts": {"P": 4, "M": 1, "F": 2, "G": 29, "V": 1}, "signs": 0}
    print(json.dumps(judge(inp), ensure_ascii=False, indent=1))
