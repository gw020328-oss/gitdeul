"""선생 값 파일 (GD-22 견줌 표용, 12월 9일).
판단 서버는 학생(export/student_field.json)으로 답함. 선생은 저장소 밖 model/cache 로만 다시 만들 수 있어서,
들녘 판마다 선생의 답을 미리 셈해 작은 파일로 둠. 준형이 서버의 답과 견줌.

판: results/site_boards.json 의 실제 내륙 장소 400곳(08_site_boards.py가 반지름 1km의 땅 비율을 37칸으로 옮긴 것)
선생: 06_student.py 의 선생(겨울 새 208종을 함께 배우는 신경망 셋 + 문헌 방향을 묶은 부스팅, 로짓 평균)을
      같은 씨앗으로 모든 자료에 다시 학습. 읽는 것: model/cache/visits.parquet, Y.npz, species.csv, sites.parquet
선생에게 주는 입력 둘
  board: 서버에 줄 요청과 같은 판(칸 수에서 만든 땅 비율을 판과 둘레 두 창에 똑같이, 1월 중순 보통 목록). 학생이 받는 입력과 같음
  site:  그 장소의 실제 땅 비율(반지름 1km와 5km, 같은 조사 조건). 판으로 옮기기 전의 값
단계: 학생과 같은 법. 들녘 장소(둘레 5km 논 15% 넘고 바다 2% 아래)의 선생 점수 순위로 1%, 50%, 90%, 99.5% 문턱을 잡아
      0~1로 늘리고(0.4 아래 낮음, 0.7 넘으면 높음), 두루미에는 같은 잠자리 규칙(문헌 규칙)을 곱함
쓰는 법: model/cache 에 위 파일을 둔 저장소 맨 위에서
    python model/scripts/15_teacher_values.py
나오는 것: model/results/teacher_values_field.json"""
import hashlib, json, time, datetime, numpy as np, pandas as pd, torch, torch.nn as nn
from sklearn.ensemble import HistGradientBoostingClassifier
from feat import *
torch.set_num_threads(8); t0 = time.time()
def log(*a): print(*a, round(time.time() - t0), "s", flush=True)
class MLP(nn.Module):   # 06_student.py 와 같음
    def __init__(s, i, o, h=256):
        super().__init__(); s.net = nn.Sequential(nn.Linear(i, h), nn.ReLU(), nn.Dropout(0.2), nn.Linear(h, h), nn.ReLU(), nn.Dropout(0.2), nn.Linear(h, o))
    def forward(s, x): return s.net(x)
def fit_net(A, Yt, seed, epochs=40):
    torch.manual_seed(seed); net = MLP(A.shape[1], Yt.shape[1]); opt = torch.optim.AdamW(net.parameters(), lr=2e-3, weight_decay=1e-4)
    a = torch.tensor(A); y = torch.tensor(Yt.astype(np.float32)); lf = nn.BCEWithLogitsLoss()
    for ep in range(epochs):
        net.train(); pm = torch.randperm(len(a))
        for i in range(0, len(a), 256):
            j = pm[i:i + 256]; opt.zero_grad(); lf(net(a[j]), y[j]).backward(); opt.step()
    net.eval(); return net
def logits(nets, B):
    with torch.no_grad(): return np.mean([m(torch.tensor(B)).numpy() for m in nets], 0)
lgt = lambda p: np.log(np.clip(p, 1e-6, 1 - 1e-6) / (1 - np.clip(p, 1e-6, 1 - 1e-6)))
BHP = dict(max_iter=300, learning_rate=0.05, max_leaf_nodes=15, l2_regularization=1.0, random_state=0)
v, Y, SP, L = load()
WU = ["1", "5"]; LC = cols(WU); names = LC + ["dw", "dw2", "lognsp"]; X = np.c_[v[LC].values, effort(v)].astype(np.float64)
IDS = list(FIELD); TI = [SP.index(FIELD[k][0]) for k in IDS]; NSP = float(np.median(v.nsp.values)); NL_ = len(LC)
def cst(g): d = DIRS[g]; return [d.get(c.split("_")[0], 0) if c in LC else 0 for c in names]
sq = lambda Z: np.c_[np.sqrt(np.clip(Z[:, :NL_], 0, None)), Z[:, NL_:]]
Q = sq(X); mu, sd = Q.mean(0), Q.std(0) + 1e-6; nets = [fit_net(((Q - mu) / sd).astype(np.float32), Y, s) for s in range(3)]
bs = [HistGradientBoostingClassifier(**BHP, monotonic_cst=cst(g)).fit(X, Y[:, TI[c]]) for c, g in enumerate(IDS)]
T = lambda Z: (logits(nets, ((sq(Z) - mu) / sd).astype(np.float32))[:, TI] + np.c_[[lgt(b.predict_proba(Z)[:, 1]) for b in bs]].T) / 2
log("선생 학습")
se = std_effort(1, NSP)[0]
Ls = L[L[LC].notna().all(1)].reset_index(drop=True); XS = np.c_[Ls[LC].values, np.tile(se, (len(Ls), 1))]
farm = ((Ls["논_5"] >= 0.15) & (Ls["바다_5"] < 0.02)).values
CUT = {g: np.quantile(T(XS[farm])[:, c], [0.01, 0.5, 0.9, 0.995]) for c, g in enumerate(IDS)}
def rank(g, z):
    c, a = CUT[g], [0, 0.4, 0.7, 1]
    if z <= c[0]: return 0.0
    for k in range(3):
        if z <= c[k + 1]: return a[k] + (a[k + 1] - a[k]) * (z - c[k]) / (c[k + 1] - c[k])
    return 1.0
lvl = lambda s: "높음" if s >= 0.7 else "보통" if s >= 0.4 else "낮음"
# 판
B = json.load(open(ROOT / "model/results/site_boards.json"))
CODE = {"paddy": "P", "marsh": "M", "water": "W", "grass": "G", "wood": "F", "house": "V", "greenhouse": "H"}
LI = {k: i for i, k in enumerate(LAND)}
def sh(b):
    s = np.zeros(len(LAND))
    for t in CODE: s[LI[TILE2LAND[t]]] += b.get(t, 0)
    return s / s.sum()
XB = np.array([np.r_[sh(b), sh(b), se] for b in B])                     # 학생과 같은 입력 (landscape)
loc2row = {l: i for i, l in enumerate(Ls["loc"].values)}
XR = np.array([XS[loc2row[b["loc"]]] for b in B])                       # 그 장소의 실제 땅
roost = lambda b: min(1.0, (b.get("marsh", 0) + 0.5 * b.get("water", 0)) / 2)   # 물꼬, 갈대밭은 이 판들에 없음 (0칸)
LB, LR = T(XB), T(XR)
STU = ROOT / "model/export/student_field.json"; SM = json.load(open(STU))
out = {"설명": "GD-22 견줌 표용 선생 값. 판마다 서버 POST /judge 에 줄 요청과, 게임 일곱 종의 선생 점수와 단계. 자세한 것은 docs/주고받는_값.md 의 '선생 값 파일'",
       "만든_날": datetime.date.today().isoformat(),
       "선생": "06_student.py 의 선생(208종 함께 배우는 신경망 셋 + 문헌 방향 묶은 부스팅의 로짓 평균)을 같은 씨앗으로 다시 학습. 읽은 것: model/cache 의 visits.parquet, Y.npz, species.csv, sites.parquet",
       "견준_학생": {"파일": "model/export/student_field.json", "md5": hashlib.md5(open(STU, "rb").read()).hexdigest(), "version": SM["version"]},
       "판을_고른_기준": "results/site_boards.json 의 실제 내륙 장소 400곳(둘레 1km 바다 2% 아래 장소에서 씨앗 3으로 무작위). 1km 땅 비율 x 37을 가장 큰 나머지 순으로 반올림한 37칸 판. README 7장의 396판은 11월 30일의 판 전체 기준으로 400판에서 고른 것이라 지금 기준으로 다시 고를 수 없어, 400판을 모두 넣음",
       "다시_만드는_명령": "python model/scripts/15_teacher_values.py (model/cache 에 visits.parquet, Y.npz, species.csv, sites.parquet 를 두고)",
       "단계": "학생과 같은 법: 들녘 장소(둘레 5km 논 15% 넘고 바다 2% 아래)의 선생 점수 순위로 1, 50, 90, 99.5% 문턱을 잡아 0~1로 늘림. 0.4 아래 낮음, 0.7 넘으면 높음. 두루미에는 학생과 같은 잠자리 규칙(0.6+0.4 x 잠잘 곳)을 곱함. 문턱은 선생 자신의 점수로 잡음(학생의 문턱과 숫자는 다름)",
       "열쇠": {"id": "판 이름표(b001~b400)", "request": "서버 POST /judge 에 그대로 줄 요청", "teacher": "선생에게 서버와 같은 판을 준 답(학생과 같은 입력). score 는 0~1, level 은 낮음, 보통, 높음",
               "teacher_site": "선생에게 그 장소의 실제 땅 비율(반지름 1km와 5km)을 준 답. 판으로 옮기기 전의 값"},
       "종": {g: FIELD[g][1] for g in IDS}, "판": []}
for i, b in enumerate(B):
    req = {"counts": {CODE[t]: int(b.get(t, 0)) for t in CODE if int(b.get(t, 0)) > 0}, "signs": 0}
    lit = 0.6 + 0.4 * roost(b)
    tb, tr = {}, {}
    for c, g in enumerate(IDS):
        f = lit if g == "crane" else 1.0
        s1, s2 = rank(g, LB[i, c]) * f, rank(g, LR[i, c]) * f
        tb[g] = {"score": round(s1, 3), "level": lvl(s1)}; tr[g] = {"score": round(s2, 3), "level": lvl(s2)}
    out["판"].append({"id": f"b{i + 1:03d}", "request": req, "teacher": tb, "teacher_site": tr})
P = ROOT / "model/results/teacher_values_field.json"
json.dump(out, open(P, "w"), ensure_ascii=False, separators=(",", ":"))
tot = [sum(b["request"]["counts"].values()) for b in out["판"]]
log("판", len(out["판"]), "칸 수 가장 작은/큰", min(tot), max(tot), "크기 KB", round(P.stat().st_size / 1024))
