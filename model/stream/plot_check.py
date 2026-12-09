"""GD-32 검증 그림: 지역을 나눠 본 점수 (공간 블록)
쓰는 법: python model/stream/plot_check.py <정리표 폴더> .
  정리표 폴더의 fish_site_feats.csv 에서 조사 지점의 자리만 읽음 (지도용)
나오는 것: model/stream/results/check_spatial.png
필요: pip install matplotlib koreanize-matplotlib (한글 글꼴)"""
import sys, json, math
from pathlib import Path
import numpy as np, pandas as pd
import matplotlib; matplotlib.use("Agg")
import matplotlib.pyplot as plt
import koreanize_matplotlib  # noqa: F401  한글 글꼴

work, ROOT = Path(sys.argv[1]), Path(sys.argv[2])
R = json.load(open(ROOT / "model/stream/results/scores.json"))
S = pd.read_csv(work / "fish_site_feats.csv")

INK, INK2, GRID = "#191919", "#666666", "#e6e6e6"
FOLDC = ["#257de0", "#f47230", "#00b894", "#f2a600", "#ee7fac"]   # 묶음 1~5 (차례 고정)
SETS = [("A", "예전 틀 (땅 + 하천 + 15km)", "#257de0", "o"), ("B", "땅 + 하천", "#f47230", "s"),
        ("B0", "땅 + 하천, 하천을 보통 냇가로 고정", "#00b894", "^"), ("C", "내보낸 것 (땅만)", "#f2a600", "D")]

# 묶음: stream_fish.py 와 같은 방법 (50km 네모, seed 0). 조사 줄이 있는 지점만 쓰므로 블록은 지점에서 다시 셈
KX = math.cos(math.radians(36.5)) * 111.32; KY = 110.57
b = np.floor(S.lon.values * KX / 50).astype(int) * 1000 + np.floor(S.lat.values * KY / 50).astype(int)
ub = np.unique(b)
if len(ub) != R["blocks"]:
    print("주의: 지점 표의 블록 수", len(ub), "가 시험의 블록 수", R["blocks"], "와 다름. 지도의 묶음이 조금 다를 수 있음")
perm = np.random.default_rng(0).permutation(len(ub)); bf = {u: perm[i] % 5 for i, u in enumerate(ub)}
fold = np.array([bf[u] for u in b])

sp = list(R["species"].values()); names = [s["name"] for s in sp]; ny = len(sp)
fig = plt.figure(figsize=(15, 6.4), dpi=150)
gs = fig.add_gridspec(1, 3, width_ratios=[0.9, 1.15, 1.15], wspace=0.32)

# (가) 지도
ax = fig.add_subplot(gs[0])
for k in range(5):
    m = fold == k
    ax.scatter(S.lon[m], S.lat[m], s=5, color=FOLDC[k], linewidths=0, label=f"묶음 {k + 1} ({m.sum():,}곳)")
for u in ub:   # 블록마다 묶음 번호를 적어 색만으로 가르지 않게 함
    m = b == u
    if m.sum() >= 15:
        ax.text(S.lon[m].median(), S.lat[m].median(), str(bf[u] + 1), fontsize=7, color=INK, ha="center", va="center",
                bbox=dict(boxstyle="circle,pad=0.15", fc="white", ec="none", alpha=0.8))
ax.set_aspect(1 / math.cos(math.radians(36.5))); ax.set_xticks([]); ax.set_yticks([])
for s_ in ax.spines.values(): s_.set_visible(False)
ax.legend(loc="lower right", fontsize=8, frameon=False, markerscale=2.5, handletextpad=0.2)
ax.set_title("(가) 지역 묶음: 50km 네모 56개를 다섯 묶음으로\n한 묶음씩 통째로 가리고 나머지로 배워 맞힘", fontsize=10, loc="left", color=INK)

# (나) 종마다 입력에 따른 공간 블록 점수
ax = fig.add_subplot(gs[1]); y = np.arange(ny)[::-1]
for j, (key, lab, col, mk) in enumerate(SETS):
    v = [s[key]["spatial"] for s in sp]
    ax.scatter(v, y + (1.5 - j) * 0.16, s=40 if key == "C" else 28, marker=mk, color=col, edgecolors="white", linewidths=1, zorder=3, label=lab)
for i, s in enumerate(sp):
    ax.text(s["C"]["spatial"] - 0.012, y[i] - 0.24, f'{s["C"]["spatial"]:.3f}', fontsize=7.5, color=INK, ha="right", va="center")
ax.axvline(0.5, color=INK2, lw=1, ls=(0, (3, 3))); ax.text(0.505, -0.75, "찍기 (0.5)", fontsize=7.5, color=INK2)
ax.set_yticks(y); ax.set_yticklabels(names, fontsize=9.5); ax.set_xlim(0.45, 0.97); ax.set_ylim(-0.9, ny - 0.4)
ax.grid(axis="x", color=GRID, lw=0.8); ax.set_axisbelow(True); ax.tick_params(colors=INK2, labelsize=8.5)
for s_ in ["top", "right", "left"]: ax.spines[s_].set_visible(False)
ax.spines["bottom"].set_color(GRID); ax.set_xlabel("가린 지역에서 맞힌 점수 (AUC)", fontsize=9, color=INK2)
ax.legend(loc="upper center", bbox_to_anchor=(0.5, -0.12), fontsize=8, frameon=False, ncol=2)
ax.set_title("(나) 입력마다 가린 지역의 점수\n숫자는 내보낸 것(땅만)", fontsize=10, loc="left", color=INK)

# (다) 내보낸 것의 묶음마다 점수
ax = fig.add_subplot(gs[2])
for i, s in enumerate(sp):
    vals = [(k, f) for k, f in enumerate(s["C"]["folds"]) if f and f["auc"] is not None]
    for j, (k, f) in enumerate(sorted(vals, key=lambda t: t[1]["auc"])):
        few = f["det"] < 10
        ax.scatter(f["auc"], y[i], s=34, marker="o", color="white" if few else FOLDC[k], edgecolors=FOLDC[k], linewidths=1.4, zorder=3)
        up = j % 2 == 0   # 번호를 위아래로 번갈아 적어 겹치지 않게 함
        ax.text(f["auc"], y[i] + (0.17 if up else -0.17), str(k + 1), fontsize=7, color=INK, ha="center", va="bottom" if up else "top")
    ax.plot([s["C"]["spatial"]] * 2, [y[i] - 0.3, y[i] + 0.3], color=INK, lw=2, solid_capstyle="round", zorder=4)
    miss = [str(k + 1) for k, f in enumerate(s["C"]["folds"]) if not f or f["auc"] is None]
    if miss: ax.text(0.27, y[i] - 0.3, f"묶음 {','.join(miss)}: 잡힌 줄 0이라 못 잼", fontsize=7, color=INK2, ha="left", va="center")
ax.axvline(0.5, color=INK2, lw=1, ls=(0, (3, 3)))
ax.set_yticks(y); ax.set_yticklabels(names, fontsize=9.5); ax.set_xlim(0.25, 0.98); ax.set_ylim(-0.9, ny - 0.4)
ax.grid(axis="x", color=GRID, lw=0.8); ax.set_axisbelow(True); ax.tick_params(colors=INK2, labelsize=8.5)
for s_ in ["top", "right", "left"]: ax.spines[s_].set_visible(False)
ax.spines["bottom"].set_color(GRID); ax.set_xlabel("가린 묶음 안에서의 점수 (AUC)", fontsize=9, color=INK2)
ax.text(0.0, -0.2, "점 = 묶음(번호, 색은 (가)와 같음). 속 빈 점 = 그 묶음에 잡힌 줄이 10개 아래\n검은 막대 = 다섯 묶음을 합친 점수((나)의 숫자)", fontsize=8, color=INK2, transform=ax.transAxes, va="top")
ax.set_title("(다) 내보낸 것(땅만)을 묶음마다 본 점수\n지역에 따라 얼마나 흔들리는가", fontsize=10, loc="left", color=INK)

fig.suptitle(f"봄 냇가 물고기 모델 첫 판 검증: 지역을 나눠 본 점수 (하천 어류 조사 {R['units']:,}줄, 지점 {R['sites']:,}곳, 2011~2025)",
             fontsize=12, x=0.01, ha="left", color=INK, y=1.0)
out = ROOT / "model/stream/results/check_spatial.png"
fig.savefig(out, bbox_inches="tight", facecolor="white"); print("저장", out)
