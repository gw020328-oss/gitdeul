"""발표용 그림 (화면 없이 파일로). 색은 기본 범주 색 1~3번(파랑, 주황, 청록), 밝은 바탕.
1) figs/1_구간별_AUC.png: 기록 수 구간마다 세 방법의 평균 AUC (가린 지역)
2) figs/2_종마다_이득.png: 종마다 기록 수와 '공동 신경망 - 종마다 나무'의 AUC 차이. 숲 이웃에 이름
3) figs/3_기록_줄이기.png: 흔한 숲 이웃 넷의 기록을 20, 50, 120개로 줄였을 때 (results/rare.json)"""
import json, numpy as np, pandas as pd, matplotlib
matplotlib.use("Agg"); import matplotlib.pyplot as plt
from pathlib import Path
HERE = Path(__file__).resolve().parent; RES = HERE.parent / "results"; FIG = HERE.parent / "figs"
plt.rcParams.update({"font.family": "AppleGothic", "axes.unicode_minus": False, "font.size": 11, "axes.spines.top": False, "axes.spines.right": False,
                     "axes.edgecolor": "#8a8a8a", "axes.labelcolor": "#333333", "xtick.color": "#555555", "ytick.color": "#555555", "axes.titlesize": 13})
C1, C2, C3, INK, MUTE, GRID = "#257de0", "#f47230", "#00b894", "#222222", "#6b6b6b", "#e6e6e6"
C4 = "#f2a600"
M = [("tree", "종마다 따로 배운 나무", C1), ("net", "함께 배우는 신경망", C2), ("coral", "공동 은닉층 위의 작은 모델", C3), ("glm", "종마다 로지스틱 회귀", C4)]
R = pd.read_csv(RES / "teacher_species.csv"); R["구간"] = pd.cut(R["사건"], [0, 49, 199, 10 ** 9], labels=["50 미만", "50~200", "200 이상"])
G = R.groupby("구간", observed=True)

# ---------- 1 ----------
fig, axs = plt.subplots(1, 2, figsize=(11.5, 4.6), dpi=200, sharey=True); xs = np.arange(3)
for ax, f, ttl in [(axs[0], "teacher_species.csv", "조사 조건(종 수, 출처, 날짜)까지 넣은 것"), (axs[1], "teacher_species_landonly.csv", "땅과 높이만 넣은 것 (게임 판이 주는 것)")]:
    Rx = pd.read_csv(RES / f); Rx["구간"] = pd.cut(Rx["사건"], [0, 49, 199, 10 ** 9], labels=["50 미만", "50~200", "200 이상"]); Gx = Rx.groupby("구간", observed=True)
    for k, lab, col in M:
        y = Gx[k].mean().values; ax.plot(xs, y, color=col, lw=2, marker="o", ms=8, mec="white", mew=2, zorder=3, label=lab)
    ax.set_xticks(xs, [f"{b}\n({n}종)" for b, n in zip(Gx.size().index, Gx.size().values)]); ax.set_xlim(-0.3, 2.3)
    ax.set_xlabel("종마다 있음 사건 수"); ax.grid(axis="y", color=GRID, lw=0.8); ax.set_axisbelow(True); ax.set_title(ttl, loc="left", color=INK, fontsize=11.5)
axs[0].set_ylabel("가린 지역의 평균 AUC")
fig.legend(*axs[0].get_legend_handles_labels(), loc="upper center", ncol=4, frameon=False, bbox_to_anchor=(0.5, 1.0))
fig.tight_layout(rect=(0, 0, 1, 0.92)); fig.savefig(FIG / "1_구간별_AUC.png"); plt.close(fig)

# ---------- 2 ----------
fig, ax = plt.subplots(figsize=(7.2, 4.6), dpi=200); d = R.dropna(subset=["tree", "net"]); gain = d.net - d.tree
ax.axhline(0, color="#9a9a9a", lw=1); ax.scatter(d["사건"], gain, s=28, color=C2, edgecolor="white", linewidth=1, zorder=3, alpha=0.9)
ax.set_xscale("log"); ax.set_xlabel("있음 사건 수 (로그 눈금)"); ax.set_ylabel("AUC 차이 (함께 배우는 신경망 - 종마다 나무)")
FOREST = ["소쩍새", "솔부엉이", "오소리", "노루", "다람쥐", "청설모", "멧토끼", "꽃사슴"]
for _, r in d[d["종"].isin(FOREST)].iterrows():
    ax.scatter(r["사건"], r.net - r.tree, s=60, facecolor="none", edgecolor=INK, linewidth=1.4, zorder=4)
    OFF = {"소쩍새": (6, 6), "솔부엉이": (6, 6), "꽃사슴": (6, 6), "멧토끼": (-30, -22), "노루": (-8, 26), "다람쥐": (-14, -24), "청설모": (10, 22), "오소리": (14, -14)}
    ax.annotate(r["종"], (r["사건"], r.net - r.tree), xytext=OFF[r["종"]], arrowprops=dict(arrowstyle="-", color=MUTE, lw=0.6), textcoords="offset points", fontsize=9.5, color=INK)
for x in [50, 200]: ax.axvline(x, color=GRID, lw=1, zorder=0)
ax.set_title(f"205종 가운데 {int((gain > 0).sum())}종에서 함께 배우기가 나음 (숲 이웃은 동그라미)", loc="left", color=INK)
fig.tight_layout(); fig.savefig(FIG / "2_종마다_이득.png"); plt.close(fig)

# ---------- 3 ----------
rare = json.load(open(RES / "rare.json"))["A"]; sps = list(rare)
fig, axs = plt.subplots(1, len(sps), figsize=(11, 3.8), dpi=200, sharey=True)
for ax, s in zip(axs, sps):
    Rs = list(rare[s]); xs = np.arange(len(Rs))
    for k, lab, col in M:
        ax.plot(xs, [rare[s][r][k] for r in Rs], color=col, lw=2, marker="o", ms=7, mec="white", mew=1.5, label=lab)
    ax.set_xticks(xs, Rs); ax.set_title(s, color=INK); ax.grid(axis="y", color=GRID, lw=0.8); ax.set_axisbelow(True); ax.set_xlabel("남긴 있음 사건")
axs[0].set_ylabel("가린 지역의 AUC")
fig.legend(*axs[0].get_legend_handles_labels(), loc="upper center", ncol=4, frameon=False, bbox_to_anchor=(0.5, 1.0))
fig.tight_layout(rect=(0, 0, 1, 0.9)); fig.savefig(FIG / "3_기록_줄이기.png"); plt.close(fig)
print("그림 셋")
