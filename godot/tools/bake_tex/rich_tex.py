#!/usr/bin/env python3
"""촘촘한 질감 시안(GD-0 rich)의 재질 그림을 코드로 구움. 바깥 그림을 쓰지 않음.

한 장 한 장이 이음매 없이 되풀이되는 512x512 그림이고, 층(slice)으로 세로로 이어 붙여 두 장의 PNG로 냄.
고도는 이것을 Texture2DArray(층 묶음)로 들임(`.import`의 slices/vertical).

  rich_alb.png  RGB: 빛깔 곱(0.5가 1배. 셰이더가 2를 곱해 꼭짓점 빛깔에 곱함), A: 거칠기
  rich_nrm.png  RG: 법선(접선 공간, 위가 +), B: 높이(0~1), A: 틈새 그늘(AO)

층 차례(셰이더의 L_* 상수와 같아야 함)
  0 기와 지붕   1 나뭇결 판자   2 회벽   3 볏짚 결   4 돌(화강암)   5 나무껍질   6 눈   7 언 흙   8 솔잎 덩이
  9 마른 풀 포기   10 얼음 결   11 냇돌 자갈   12 잔물결   13 잎 덩이(11~13 은 봄 냇가, GD-46 세 구역)
  14 모래   15 갯벌 펄   16 갯바위(14~16 은 가을 바닷가)   17 낙엽   18 이끼(17~18 은 여름 숲)

쓰는 법(저장소 맨 위에서. numpy, Pillow, scipy가 있어야 함. 같은 씨앗이라 늘 같은 그림)
  python3 godot/tools/bake_tex/rich_tex.py
  godot --headless --path godot --import

바깥 사진 재질(둘째 판. Poly Haven CC0, 12월 20일 규원의 허락으로 총괄이 받음. 이름과 출처는 assets/textures/rich/README.md)
  지금 저장소의 그림은 아래로 구운 것(쓰는 세 재질을 512로 줄인 것이 photo_src 에 있음)
  python3 godot/tools/bake_tex/rich_tex.py --ext godot/tools/bake_tex/photo_src
  python3 godot/tools/bake_tex/rich_tex.py --ext 폴더 [--size 1024] [--keep-hue 0.35] [--out 폴더]

  --ext 폴더  아래 EXT_MAP 의 재질 이름으로 시작하는 그림이 있으면 그 층을 코드로 굽는 대신 사진으로 채움.
              폴더 바로 아래나 재질 이름의 하위 폴더 어디에 있어도 됨. 없는 층은 코드로 구운 그대로
              (예: thatch_roof_angled_diff_1k.jpg, thatch_roof_angled_nor_gl_1k.png, thatch_roof_angled_rough_1k.jpg,
               thatch_roof_angled_disp_1k.png, thatch_roof_angled_ao_1k.jpg 또는 _arm_1k.jpg)
  --size      층 한 장의 크기(바탕 512. 1K 사진을 줄이지 않으려면 1024. 코드로 굽는 층은 512 로 구워 키움.
              .import 의 slices/vertical 은 층 수라 그대로이고, 메모리는 넷 배)
  --keep-hue  사진 빛깔을 얼마나 남길지(0 이면 밝기 무늬만, 1 이면 사진 빛깔 그대로). 빛깔 곱이라 물건의 꼭짓점 빛깔에
              곱해지므로, 사진의 빛깔을 다 남기면 빛깔이 두 번 들어감. 바탕 0.35
  --out       내는 폴더(바탕은 assets/textures/rich. 시험할 때는 다른 곳에)
  --ext-layers 사진으로 채울 층만 쉼표로(예: straw,wood,soil). 없으면 EXT_USE(고른 층), all 이면 사진이 있는 층 모두
  층마다 다듬는 법은 EXT_OPT(빛깔을 남길 몫, 코드 층의 빛깔 입히기, 밝기 무늬의 세기, 돌림)

  사진을 층으로 바꾸는 법
    바탕색(diff)  밝기 평균이 1이 되게 나눔(셰이더가 꼭짓점 빛깔에 곱하므로 밝기가 그대로 남음)
    법선(nor)     _nor_gl(OpenGL, 녹색이 위)은 녹색을 뒤집어 우리 쪽(녹색이 아래로 가는 행 기준, DirectX 와 같음)으로.
                  _nor_dx 는 그대로. 법선이 없으면 높이(disp)에서, 높이도 없으면 바탕색의 밝기에서 만듦
    거칠기(rough) A 로. 없으면 arm 의 G, 그것도 없으면 0.8
    높이(disp)    nrm 의 B 로. 없으면 바탕색의 밝기
    틈새 그늘(ao) nrm 의 A 로. 없으면 arm 의 R, 그것도 없으면 높이에서 셈
  tuft, ice, needle, gravel, ripple, leaf 층은 가림 값이나 코드만의 무늬라 사진을 받지 않음.
  EXR 은 Pillow 가 못 읽어 건너뜀(1K 의 jpg, png 를 씀)
"""
import os
import sys
import numpy as np
from PIL import Image, ImageDraw, ImageFilter
from scipy import ndimage  # 구름 띠의 거리장
import glob

N = 512
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "assets", "textures", "rich")
LAYERS = ["roof", "wood", "plaster", "straw", "stone", "bark", "snow", "soil", "needle", "tuft", "ice", "gravel", "ripple", "leaf", "sand", "mud", "searock", "litter", "moss"]
# tuft, ice 는 빛깔 곱이 아니라 가림 값(셰이더가 따로 읽음. 아래 tuft(), ice() 의 설명)

# 바깥 사진 재질의 자리(--ext): 층 이름 -> 재질 이름(Poly Haven CC0 의 이름. 받을지는 아직 정하지 않음)
EXT_MAP = {
    "roof": "clay_roof_tiles_02",
    "wood": "weathered_brown_planks",
    "plaster": "white_rough_plaster",
    "straw": "thatch_roof_angled",
    "stone": "rock_boulder_dry",
    "bark": "pine_bark",
    "snow": "snow_02",
    "soil": "brown_mud_dry",
}
# 층마다 사진을 다듬는 법. hue: 사진 빛깔을 얼마나 남길지(없으면 --keep-hue), code_hue: 사진의 밝기 무늬에 코드로 구운 층의 평균 빛깔을 입힘,
# contrast: 밝기 무늬의 세기(1 그대로), rot: 시계 반대로 90도 돌림(우리 층과 결의 방향을 맞춤)
EXT_OPT = {
    "roof": {"hue": 0.0},                      # 지붕 빛깔은 셰이더의 roof_color 가 정함
    "straw": {"hue": 0.0, "code_hue": True},   # 잿빛 갈색 짚을 코드 짚의 금빛으로
    "wood": {"rot": 90},                       # 사진은 판자가 가로, 우리 층은 세로
    "plaster": {"contrast": 0.3},              # 벗겨진 자리가 너무 짙어 낡아 보임
    "snow": {"contrast": 0.5},                 # 눈 위의 자국을 옅게
    "soil": {"hue": 0.25},                     # 셰이더가 1.7 제곱으로 세게 곱해 빛깔이 짙어지므로 덜 남김
}
# --ext 를 줄 때 바탕으로 사진을 쓰는 층(둘째 판에서 같은 자리를 찍어 견주고 고름. 그림/rich-claude/둘째/사진_견줌).
# 기와(서양식 잔 기와라 둥근 지붕 모형에 안 맞고 셰이더의 눈 얹기와 결이 어긋남), 볏짚(어둡고 가닥이 흐림), 나무껍질(골이 얕아 둥근 줄기에서 잡음처럼 보임),
# 눈(코드와 거의 같음), 돌(잔돌이 풀에 가려 차이가 안 보임)은 코드 그대로
EXT_USE = ["wood", "plaster", "soil"]


# ---------------------------------------------------------------- 바탕 셈

def rng(seed):
    return np.random.default_rng(seed)


def fft_noise(seed, beta=2.0, lo=1.0, hi=256.0, aniso=(1.0, 1.0)):
    """이음매 없는 잡음(주파수 1/f^beta). aniso로 한 방향으로 늘임(결). 0~1"""
    r = rng(seed)
    w = r.standard_normal((N, N))
    F = np.fft.fft2(w)
    fy = np.fft.fftfreq(N) * N
    fx = np.fft.fftfreq(N) * N
    FX, FY = np.meshgrid(fx * aniso[0], fy * aniso[1])
    f = np.sqrt(FX * FX + FY * FY)
    amp = np.where((f >= lo) & (f <= hi), 1.0 / np.maximum(f, 1e-6) ** (beta / 2.0), 0.0)
    out = np.real(np.fft.ifft2(F * amp))
    out -= out.min()
    return out / max(out.max(), 1e-9)


def voronoi(seed, count, jitter=1.0):
    """이음매 없는 세포 무늬. (가까운 거리 F1, 둘째 F2, 세포 번호) 거리는 그림 한 변이 1"""
    r = rng(seed)
    pts = r.random((count, 2))
    ys, xs = np.mgrid[0:N, 0:N] / N
    f1 = np.full((N, N), 9.0)
    f2 = np.full((N, N), 9.0)
    idx = np.zeros((N, N), dtype=np.int32)
    for i, (px, py) in enumerate(pts):
        dx = np.abs(xs - px)
        dx = np.minimum(dx, 1.0 - dx)
        dy = np.abs(ys - py)
        dy = np.minimum(dy, 1.0 - dy)
        d = np.sqrt(dx * dx + dy * dy)
        closer = d < f1
        f2 = np.where(closer, f1, np.minimum(f2, d))
        idx = np.where(closer, i, idx)
        f1 = np.where(closer, d, f1)
    return f1, f2, idx


def cell_rand(idx, seed, count):
    return rng(seed).random(count)[idx]


def normal_from_height(h, strength):
    dx = (np.roll(h, -1, axis=1) - np.roll(h, 1, axis=1)) * 0.5 * strength
    dy = (np.roll(h, -1, axis=0) - np.roll(h, 1, axis=0)) * 0.5 * strength
    # 법선 = (-dh/du, -dh/dv, 1). u 는 그림의 열(오른쪽), v 는 행(아래쪽)이고 셰이더도 같은 쪽으로 읽음(uv.y 가 커지면 행이 커짐)
    nx = -dx
    ny = -dy
    nz = np.ones_like(h)
    l = np.sqrt(nx * nx + ny * ny + nz * nz)
    return nx / l, ny / l, nz / l


def ao_from_height(h, radius=6, k=2.2):
    """높이를 흐린 것보다 낮은 곳을 어둡게(틈새 그늘)"""
    im = Image.fromarray((h * 255).astype(np.uint8))
    big = Image.new("L", (N * 3, N * 3))
    for i in range(3):
        for j in range(3):
            big.paste(im, (i * N, j * N))
    bl = np.asarray(big.filter(ImageFilter.GaussianBlur(radius)), dtype=np.float32)[N:2 * N, N:2 * N] / 255.0
    return np.clip(1.0 - np.maximum(bl - h, 0.0) * k, 0.0, 1.0)


def lines_layer(segs, width_px, supersample=2):
    """이음매 없이 선분을 그림. segs: [(x0,y0,x1,y1,value), ...] 좌표 0~1. 겹치면 뒤의 것이 덮음"""
    S = N * supersample
    im = Image.new("F", (S, S), 0.0)
    mk = Image.new("L", (S, S), 0)
    d = ImageDraw.Draw(im)
    dm = ImageDraw.Draw(mk)
    for (x0, y0, x1, y1, v, w) in segs:
        for ox in (-1, 0, 1):
            for oy in (-1, 0, 1):
                a = ((x0 + ox) * S, (y0 + oy) * S, (x1 + ox) * S, (y1 + oy) * S)
                d.line(a, fill=float(v), width=max(1, int(w * supersample)))
                dm.line(a, fill=255, width=max(1, int(w * supersample)))
    im = im.resize((N, N), Image.BILINEAR)
    mk = mk.resize((N, N), Image.BILINEAR)
    return np.asarray(im, dtype=np.float32), np.asarray(mk, dtype=np.float32) / 255.0


def grid():
    ys, xs = np.mgrid[0:N, 0:N] / N
    return xs, ys


def pack(col, rough, h, nstrength, ao=None):
    """col: (N,N,3) 빛깔 곱(1이 그대로). rough 0~1. h 높이 0~1"""
    # 빛깔 곱의 평균을 1로(꼭짓점 빛깔의 밝기가 그대로 남게)
    col = col / max(float(col.mean()), 1e-3)
    alb = np.clip(col * 0.5, 0, 1)
    nx, ny, _ = normal_from_height(h, nstrength)
    if ao is None:
        ao = ao_from_height(h)
    a = np.dstack([alb, np.clip(rough, 0, 1)])
    n = np.dstack([nx * 0.5 + 0.5, ny * 0.5 + 0.5, np.clip(h, 0, 1), np.clip(ao, 0, 1)])
    return a, n


def tint(base, *mods):
    out = np.ones((N, N, 3), dtype=np.float32) * np.array(base, dtype=np.float32)
    for m in mods:
        out = out * m
    return out


# ---------------------------------------------------------------- 층마다

def roof():
    """기와: 수키와(볼록한 덮개)와 암키와(오목한 바닥)가 세로 줄로 번갈아 놓이고, 한 장씩 아래로 겹침.
    한 장의 그림이 가로 네 줄, 세로 네 장(셰이더가 1.2m에 한 장으로 씀)"""
    xs, ys = grid()
    cols, rows = 4, 4
    u = xs * cols
    v = ys * rows
    cu = np.floor(u)
    fu = u - cu  # 0~1 한 줄 안
    # 줄마다 세로로 조금 어긋나게
    off = (np.sin(cu * 2.3) * 0.5 + 0.5) * 0.35
    vv = v + off
    rv = np.floor(vv)
    fv = vv - rv  # 0~1 한 장 안(0이 위쪽 = 용마루 쪽)
    # 가로 단면: 가운데 0.36 폭이 수키와(반원), 나머지가 암키와(얕은 오목)
    x = (fu - 0.5) / 0.19
    cover = np.where(np.abs(x) < 1.0, np.sqrt(np.clip(1.0 - x * x, 0, 1)), 0.0)
    xt = (np.mod(fu + 0.5, 1.0) - 0.5) / 0.5
    trough = 0.18 + 0.22 * (xt * xt)
    h = np.maximum(cover * 0.62 + 0.22, trough)
    is_cover = (np.abs(x) < 1.0).astype(np.float32)
    # 한 장의 아래 끝이 다음 장 위에 얹힘(아래로 갈수록 조금 올라오고, 끝에 그늘 띠)
    lap = fv * 0.16
    h = h + lap
    edge = np.clip((fv - 0.9) / 0.1, 0, 1)
    h = h - edge * 0.12
    shade_line = 1.0 - np.clip((fv - 0.94) / 0.06, 0, 1) * 0.0 - np.clip((0.06 - fv) / 0.06, 0, 1) * 0.45
    # 한 장마다 빛깔이 조금 다름(구운 정도)
    tile_id = (cu * 7 + rv * 13 + is_cover * 3).astype(np.int64) % 97
    tr = rng(11).random(97)[tile_id]
    grain = fft_noise(12, beta=1.2, lo=8, hi=200)
    blot = fft_noise(13, beta=2.6, lo=1, hi=24)
    val = 0.78 + tr * 0.36 + (grain - 0.5) * 0.18
    # 골(암키와 사이)에 이끼와 때
    dirt = np.clip(1.0 - h * 1.6, 0, 1) * (0.5 + blot * 0.8)
    col = tint((1.0, 1.0, 1.0)) * (val * shade_line)[..., None]
    col = col * (1.0 - dirt[..., None] * np.array([0.35, 0.28, 0.32]))
    # 수키와 볼록한 꼭대기에 밝은 결
    col = col * (1.0 + (cover * 0.22)[..., None])
    h = h + (grain - 0.5) * 0.03
    h = (h - h.min()) / (h.max() - h.min())
    rough = 0.55 + grain * 0.2 + dirt * 0.2
    return pack(col, rough, h, 9.0)


def wood():
    """세로 나뭇결의 판자. 판자 폭 0.16m 쯤(셰이더가 1m에 한 장), 판자 사이 홈, 옹이 몇 개"""
    xs, ys = grid()
    boards = 6
    u = xs * boards
    bi = np.floor(u)
    fu = u - bi
    br = rng(21).random(boards + 1)[bi.astype(int)]
    # 나뭇결: 세로로 길게 늘인 잡음 + 굽이진 나이테 줄
    gn = fft_noise(22, beta=1.6, lo=2, hi=220, aniso=(1.0, 14.0))
    warp = fft_noise(23, beta=2.8, lo=1, hi=12)
    ring = np.sin((xs * 90.0 + warp * 7.0 + bi * 3.1) * np.pi)
    ring = np.abs(ring) ** 0.35
    grainv = gn * 0.6 + ring * 0.4
    # 옹이
    knot = np.zeros((N, N), dtype=np.float32)
    r = rng(24)
    for _ in range(5):
        kx, ky = r.random(), r.random()
        dx = np.minimum(np.abs(xs - kx), 1 - np.abs(xs - kx)) * 9.0
        dy = np.minimum(np.abs(ys - ky), 1 - np.abs(ys - ky)) * 3.2
        d = np.sqrt(dx * dx + dy * dy)
        knot = np.maximum(knot, np.clip(1.0 - d * 9.0, 0, 1))
    seam = np.clip(1.0 - np.minimum(fu, 1 - fu) / 0.035, 0, 1)
    val = 0.8 + br * 0.3 + (grainv - 0.5) * 0.5
    val = val * (1.0 - knot * 0.45) * (1.0 - seam * 0.55)
    weather = fft_noise(25, beta=2.2, lo=2, hi=60)
    col = tint((1.0, 1.0, 1.0)) * val[..., None]
    # 비바람에 바랜 잿빛 몫
    col = col * (1.0 + (weather[..., None] - 0.5) * np.array([0.1, 0.06, 0.0]))
    h = 0.55 + (grainv - 0.5) * 0.35 - seam * 0.5 - knot * 0.1
    h = (h - h.min()) / (h.max() - h.min())
    rough = 0.7 + (1 - grainv) * 0.2
    return pack(col, rough, h, 7.0)


def plaster():
    """회벽: 흙손 자국, 고운 모래알, 가는 금, 얼룩"""
    xs, ys = grid()
    trowel = fft_noise(31, beta=2.4, lo=2, hi=40, aniso=(1.0, 0.6))
    sand = fft_noise(32, beta=0.4, lo=60, hi=256)
    stain = fft_noise(33, beta=3.0, lo=1, hi=10)
    f1, f2, idx = voronoi(34, 22)
    crack = np.clip(1.0 - (f2 - f1) / 0.004, 0, 1)
    keep = cell_rand(idx, 35, 22) < 0.35
    wig = fft_noise(36, beta=1.8, lo=4, hi=80)
    crack = crack * keep * (wig > 0.45)
    val = 0.95 + (trowel - 0.5) * 0.16 + (sand - 0.5) * 0.16 - crack * 0.35
    col = tint((1.0, 1.0, 1.0)) * val[..., None]
    col = col * (1.0 - (stain[..., None] - 0.5) * np.array([0.05, 0.08, 0.14]))
    h = 0.5 + (trowel - 0.5) * 0.5 + (sand - 0.5) * 0.35 - crack * 0.5
    h = (h - h.min()) / (h.max() - h.min())
    rough = 0.85 + sand * 0.1
    return pack(col, rough, h, 5.0)


def straw():
    """볏짚: 세로로 선 지푸라기 수천 가닥(조금씩 기울고, 밝고 어두운 금빛이 섞임). 셰이더가 0.6m에 한 장"""
    r = rng(41)
    segs = []
    # 바탕의 그늘진 짚
    for _ in range(2600):
        x = r.random()
        y = r.random()
        L = 0.08 + r.random() * 0.22
        a = (r.random() - 0.5) * 0.28
        w = 1.0 + r.random() * 1.6
        v = 0.25 + r.random() * 0.25
        segs.append((x, y, x + np.sin(a) * L, y + np.cos(a) * L, v, w))
    # 위의 밝은 짚
    for _ in range(3800):
        x = r.random()
        y = r.random()
        L = 0.06 + r.random() * 0.2
        a = (r.random() - 0.5) * 0.36
        w = 1.0 + r.random() * 1.4
        v = 0.55 + r.random() * 0.45
        segs.append((x, y, x + np.sin(a) * L, y + np.cos(a) * L, v, w))
    val, mk = lines_layer(segs, 1.5)
    base = 0.18
    val = np.where(mk > 0.01, val / np.maximum(mk, 1e-3), base) * np.clip(mk * 1.4, 0, 1) + base * (1 - np.clip(mk * 1.4, 0, 1))
    # 짚 가닥 위아래 그늘(가닥 하나가 둥근 줄기)
    tone = fft_noise(42, beta=1.0, lo=6, hi=200, aniso=(1.0, 8.0))
    h = np.clip(val, 0, 1) * 0.85 + tone * 0.15
    # 빛깔: 밝은 짚은 연한 금빛, 어두운 바탕은 갈색
    gold = np.array([1.08, 1.0, 0.78])
    brown = np.array([0.62, 0.5, 0.36])
    m = np.clip((val - 0.2) / 0.8, 0, 1)[..., None]
    col = (brown * (1 - m) + gold * m) * (0.55 + 0.75 * val[..., None])
    col = col * (0.92 + tone[..., None] * 0.16)
    rough = 0.7 - m[..., 0] * 0.15
    return pack(col, rough, h, 10.0, ao=ao_from_height(h, 3, 2.6))


def stone():
    """화강암: 넓은 면의 굴곡, 검고 흰 알갱이, 금, 군데군데 지의류"""
    xs, ys = grid()
    f1, f2, idx = voronoi(51, 14)
    facet = f1 * 3.0
    lump = fft_noise(52, beta=2.6, lo=1, hi=30)
    speck = fft_noise(53, beta=0.0, lo=90, hi=256)
    speck_d = (speck > 0.72).astype(np.float32)
    speck_l = (speck < 0.2).astype(np.float32)
    crack = np.clip(1.0 - (f2 - f1) / 0.006, 0, 1) * (cell_rand(idx, 54, 14) < 0.6)
    lich = fft_noise(55, beta=2.0, lo=3, hi=60)
    lichen = np.clip((lich - 0.68) / 0.08, 0, 1)
    val = 0.95 + (lump - 0.5) * 0.3 - speck_d * 0.28 + speck_l * 0.18 - crack * 0.5
    col = tint((1.0, 1.0, 1.0)) * val[..., None]
    col = col * (1 - lichen[..., None]) + lichen[..., None] * np.array([1.18, 1.22, 0.92]) * (0.95 + speck[..., None] * 0.2)
    h = 0.6 + (lump - 0.5) * 0.7 - facet * 0.2 - crack * 0.4 + (speck - 0.5) * 0.08 + lichen * 0.05
    h = (h - h.min()) / (h.max() - h.min())
    rough = 0.75 + speck * 0.15 - lichen * 0.05
    return pack(col, rough, h, 8.0)


def bark():
    """나무껍질: 세로 골이 깊고, 판처럼 갈라진 겉"""
    xs, ys = grid()
    warp = fft_noise(61, beta=2.4, lo=1, hi=16)
    ridge = fft_noise(62, beta=1.8, lo=2, hi=60, aniso=(1.0, 6.0))
    f1, f2, idx = voronoi(63, 40)
    # 세로로 길쭉한 판(세포를 세로로 늘인 셈 대신 골과 섞음)
    plates = np.clip((f2 - f1) / 0.05, 0, 1)
    furrow = np.abs(np.sin((xs * 9.0 + warp * 1.4) * np.pi))
    h = furrow ** 0.6 * 0.55 + ridge * 0.35 + plates * 0.15
    h = (h - h.min()) / (h.max() - h.min())
    val = 0.55 + h * 0.75
    moss = np.clip((fft_noise(64, beta=2.2, lo=2, hi=40) - 0.66) / 0.1, 0, 1) * (1 - h)
    col = tint((1.0, 1.0, 1.0)) * val[..., None]
    col = col * (1 - moss[..., None] * 0.5) + moss[..., None] * np.array([0.7, 0.85, 0.55])
    rough = 0.8 + (1 - h) * 0.15
    return pack(col, rough, h, 9.0)


def snow():
    """눈: 바람에 다져진 너울, 고운 알갱이, 결정 반짝임 자리(높이 위쪽의 작은 점)"""
    drift = fft_noise(71, beta=3.0, lo=1, hi=14, aniso=(1.0, 1.8))
    lumps = fft_noise(72, beta=2.2, lo=6, hi=70)
    grain = fft_noise(73, beta=0.3, lo=100, hi=256)
    h = drift * 0.55 + lumps * 0.35 + grain * 0.1
    h = (h - h.min()) / (h.max() - h.min())
    # 오목한 곳은 푸른빛, 볼록한 곳은 희고 따뜻하게
    hollow = np.clip(0.55 - h, 0, 1)[..., None]
    col = np.ones((N, N, 3)) * (1.0 + (grain[..., None] - 0.5) * 0.06)
    col = col * (1 - hollow * np.array([0.22, 0.14, 0.02]))
    rough = 0.55 + lumps * 0.2
    return pack(col, rough, h, 3.2, ao=ao_from_height(h, 10, 1.2))


def soil():
    """언 흙: 흙덩이, 잔돌, 금, 짚 부스러기"""
    r = rng(81)
    f1, f2, idx = voronoi(82, 70)
    clod = np.clip(1.0 - f1 * 13.0, 0, 1) ** 0.7
    crn = cell_rand(idx, 83, 70)
    fine = fft_noise(84, beta=0.8, lo=40, hi=256)
    big = fft_noise(85, beta=2.6, lo=1, hi=16)
    # 잔돌
    xs, ys = grid()
    peb = np.zeros((N, N), dtype=np.float32)
    pcol = np.zeros((N, N), dtype=np.float32)
    for _ in range(90):
        px, py = r.random(), r.random()
        rad = 0.006 + r.random() ** 2 * 0.02
        dx = np.minimum(np.abs(xs - px), 1 - np.abs(xs - px))
        dy = np.minimum(np.abs(ys - py), 1 - np.abs(ys - py))
        d = np.sqrt(dx * dx + dy * dy * 1.3) / rad
        bump = np.sqrt(np.clip(1 - d * d, 0, 1))
        sel = bump > peb
        pcol = np.where(sel, 0.75 + r.random() * 0.6, pcol)
        peb = np.maximum(peb, bump)
    # 짚 부스러기
    segs = []
    for _ in range(420):
        x, y = r.random(), r.random()
        a = r.random() * np.pi
        L = 0.01 + r.random() * 0.035
        segs.append((x, y, x + np.cos(a) * L, y + np.sin(a) * L, 0.6 + r.random() * 0.4, 1.2))
    bits, bm = lines_layer(segs, 1.2)
    crack = np.clip(1.0 - (f2 - f1) / 0.003, 0, 1) * (cell_rand(idx, 86, 70) < 0.25)
    h = clod * (0.5 + crn * 0.5) * 0.5 + fine * 0.2 + big * 0.2 + peb * 0.45 + bm * 0.08 - crack * 0.3
    h = (h - h.min()) / (h.max() - h.min())
    val = 0.8 + (crn - 0.5) * 0.25 + (fine - 0.5) * 0.25 + clod * 0.12 - crack * 0.4
    col = tint((1.0, 1.0, 1.0)) * val[..., None]
    pm = (peb > 0.05)[..., None]
    col = np.where(pm, np.array([1.03, 0.98, 0.9]) * pcol[..., None] * (0.7 + 0.3 * peb[..., None]), col)
    strawc = np.array([1.5, 1.3, 0.85]) * bits[..., None]
    col = col * (1 - bm[..., None] * 0.85) + strawc * bm[..., None] * 0.85
    rough = 0.9 - peb * 0.2
    return pack(col, rough, h, 7.0)


def needle():
    """솔잎 덩이: 짧은 바늘잎이 가지에서 사방으로 뻗은 다발이 겹침"""
    r = rng(91)
    segs = []
    for _ in range(320):
        cx, cy = r.random(), r.random()
        base_a = r.random() * np.pi * 2
        for k in range(16):
            a = base_a + (r.random() - 0.5) * 2.4
            L = 0.02 + r.random() * 0.03
            segs.append((cx, cy, cx + np.cos(a) * L, cy + np.sin(a) * L, 0.35 + r.random() * 0.65, 1.0))
    val, mk = lines_layer(segs, 1.0)
    m = np.clip(mk * 1.3, 0, 1)
    v = np.where(mk > 0.01, val / np.maximum(mk, 1e-3), 0.0) * m
    h = v * 0.8 + fft_noise(92, beta=2.4, lo=2, hi=40) * 0.2
    col = tint((1.0, 1.0, 1.0)) * (0.35 + v[..., None] * 1.05)
    col = col * np.array([0.95, 1.04, 0.96])
    rough = 0.7 + (1 - v) * 0.2
    return pack(col, rough, h, 8.0, ao=ao_from_height(h, 4, 2.4))


def tuft():
    """마른 풀 포기(땅 셰이더가 2.4m에 한 장). 빛깔 곱이 아니라 가림 값을 담음.
    alb: R 포기가 덮음(잎), G 잎의 밝기, B 밑동 그늘(포기 가운데와 발치), A 포기 사이에 누운 검불
    nrm: RG 법선, B 높이, A 틈새 그늘"""
    r = rng(101)
    xs, ys = grid()
    n_cl = 26
    pts = []
    # 포기 자리: 서로 너무 붙지 않게(가까우면 다시 뽑음)
    while len(pts) < n_cl:
        px, py = r.random(), r.random()
        ok = True
        for (qx, qy, _) in pts:
            dx = min(abs(px - qx), 1 - abs(px - qx))
            dy = min(abs(py - qy), 1 - abs(py - qy))
            if dx * dx + dy * dy < 0.11 ** 2:
                ok = False
                break
        if ok:
            pts.append((px, py, 0.045 + r.random() ** 1.5 * 0.06))
    segs = []
    foot = np.zeros((N, N), dtype=np.float32)
    dome = np.zeros((N, N), dtype=np.float32)
    for (cx, cy, rad) in pts:
        dx = xs - cx
        dx = dx - np.round(dx)
        dy = ys - cy
        dy = dy - np.round(dy)
        d = np.sqrt(dx * dx + dy * dy) / rad
        dome = np.maximum(dome, np.clip(1 - d * d, 0, 1) ** 0.6)
        # 발치: 포기 가장자리 바깥쪽의 짙은 고리와 가운데
        foot = np.maximum(foot, np.exp(-((d - 1.05) ** 2) / 0.05) * 0.8 + np.clip(1 - d / 0.35, 0, 1))
        nb = int(70 + rad * 1500)
        lean = r.random() * np.pi * 2
        for _ in range(nb):
            a = r.random() * np.pi * 2
            a = a + np.sin(a - lean) * 0.25
            r0 = rad * r.random() * 0.3
            L = rad * (0.75 + r.random() * 0.75)
            x0, y0 = cx + np.cos(a) * r0, cy + np.sin(a) * r0
            # 잎은 조금 휘어 바깥으로 눕음(두 마디)
            bend = (r.random() - 0.5) * 0.5
            x1, y1 = x0 + np.cos(a) * L * 0.55, y0 + np.sin(a) * L * 0.55
            x2, y2 = x1 + np.cos(a + bend) * L * 0.5, y1 + np.sin(a + bend) * L * 0.5
            v = 0.35 + r.random() * 0.65
            w = 1.0 + r.random() * 1.2
            segs.append((x0, y0, x1, y1, v * 0.8, w))
            segs.append((x1, y1, x2, y2, v, w * 0.85))
    val, mk = lines_layer(segs, 1.2)
    cover = np.clip(mk * 1.6, 0, 1)
    bright = np.where(mk > 0.01, val / np.maximum(mk, 1e-3), 0.0)
    # 포기 사이에 누운 검불(짧은 가닥, 성김)
    lsegs = []
    for _ in range(700):
        x, y = r.random(), r.random()
        a = r.random() * np.pi * 2
        L = 0.015 + r.random() * 0.05
        lsegs.append((x, y, x + np.cos(a) * L, y + np.sin(a) * L, 0.4 + r.random() * 0.6, 1.0))
    lval, lmk = lines_layer(lsegs, 1.0)
    litter = np.clip(lmk * 1.2, 0, 1) * (1 - cover)
    h = dome * 0.55 + cover * bright * 0.35 + litter * 0.1
    h = np.clip(h, 0, 1)
    ao = ao_from_height(h, 5, 2.0) * (1 - np.clip(foot, 0, 1) * 0.35 * (1 - cover * 0.6))
    a = np.dstack([cover, np.clip(bright, 0, 1), np.clip(foot, 0, 1), litter])
    nx, ny, _ = normal_from_height(h, 9.0)
    n = np.dstack([nx * 0.5 + 0.5, ny * 0.5 + 0.5, h, np.clip(ao, 0, 1)])
    return a, n


def ice():
    """얼음 결(눈 녹은 자리와 물가의 살얼음. 땅 셰이더가 1.6m에 한 장). 가림 값.
    alb: R 얼음 두께(얼룩), G 금(갈라진 선), B 갇힌 기포와 서리 꽃, A 거칠기
    nrm: RG 법선(얼음 판이 조금씩 기움), B 높이, A 틈새 그늘"""
    r = rng(111)
    f1, f2, idx = voronoi(112, 46)
    crack = np.clip(1.0 - (f2 - f1) / 0.004, 0, 1)
    fa, fb, idx2 = voronoi(113, 180)
    crack2 = np.clip(1.0 - (fb - fa) / 0.0025, 0, 1) * (cell_rand(idx2, 114, 180) < 0.5)
    cr = np.maximum(crack, crack2 * 0.6)
    thick = fft_noise(115, beta=2.4, lo=1, hi=24)
    tilt = cell_rand(idx, 116, 46)
    # 기포: 작은 점
    xs, ys = grid()
    bub = np.zeros((N, N), dtype=np.float32)
    for _ in range(260):
        px, py = r.random(), r.random()
        rad = 0.002 + r.random() ** 2 * 0.007
        dx = xs - px
        dx = dx - np.round(dx)
        dy = ys - py
        dy = dy - np.round(dy)
        d = np.sqrt(dx * dx + dy * dy) / rad
        bub = np.maximum(bub, np.clip(1 - d, 0, 1))
    # 서리 꽃: 금을 따라 가는 깃털 결
    feather = fft_noise(117, beta=0.8, lo=30, hi=200, aniso=(1.0, 3.0)) * np.clip(1.0 - (f2 - f1) / 0.03, 0, 1)
    frost = np.clip(bub + np.clip(feather - 0.45, 0, 1) * 1.6, 0, 1)
    h = thick * 0.3 + (tilt - 0.5) * 0.2 * (1 - f1 * 4) - cr * 0.25 + frost * 0.08
    h = (h - h.min()) / (h.max() - h.min())
    rough = 0.08 + cr * 0.5 + frost * 0.4
    a = np.dstack([thick, cr, frost, np.clip(rough, 0, 1)])
    nx, ny, _ = normal_from_height(h, 5.0)
    n = np.dstack([nx * 0.5 + 0.5, ny * 0.5 + 0.5, h, ao_from_height(h, 4, 1.5)])
    return a, n


# ---------------------------------------------------------------- 봄 냇가(GD-46 세 구역, 12월 20일). 들녘의 열한 층 뒤에 붙임(앞 층은 그대로)

def gravel():
    """냇돌 자갈(냇가의 물가와 냇바닥. 땅 셰이더가 0.9m에 한 장). 물에 닳아 둥근 자갈이 빽빽하고 사이에 모래.
    돌마다 잿빛, 누런빛, 붉은 밤빛, 짙은 점판암, 흰 차돌이 섞임. 빛깔 곱(평균 1)"""
    r = rng(121)
    xs, ys = grid()
    n_st = 520
    pts = []
    tries = 0
    while len(pts) < n_st and tries < 80000:
        tries += 1
        px, py = r.random(), r.random()
        rad = 0.013 + r.random() ** 1.8 * 0.05
        ok = True
        for (qx, qy, qr, _, _) in pts:
            dx = min(abs(px - qx), 1 - abs(px - qx))
            dy = min(abs(py - qy), 1 - abs(py - qy))
            if dx * dx + dy * dy < ((rad + qr) * 0.74) ** 2:
                ok = False
                break
        if ok:
            pts.append((px, py, rad, r.random() * np.pi, 0.62 + r.random() * 0.38))
    h = np.zeros((N, N), dtype=np.float32)
    col = np.zeros((N, N, 3), dtype=np.float32)
    rock = np.zeros((N, N), dtype=np.float32)
    tones = [np.array(t) for t in ([1.0, 1.0, 1.0], [1.12, 1.03, 0.86], [1.1, 0.88, 0.76], [0.62, 0.64, 0.68], [1.32, 1.3, 1.24], [0.9, 0.92, 0.88])]
    tw = np.array([0.3, 0.22, 0.14, 0.16, 0.06, 0.12])
    for (cx, cy, rad, ang, sq) in pts:
        dx = xs - cx
        dx = dx - np.round(dx)
        dy = ys - cy
        dy = dy - np.round(dy)
        ca, sa = np.cos(ang), np.sin(ang)
        u = (dx * ca + dy * sa) / rad
        v = (-dx * sa + dy * ca) / (rad * sq)
        d2 = u * u + v * v
        dome = np.sqrt(np.clip(1 - d2, 0, 1)) * (0.6 + rad * 8.0)
        sel = dome > h
        t = tones[r.choice(len(tones), p=tw)] * (0.88 + r.random() * 0.24)
        h = np.where(sel, dome, h)
        col = np.where(sel[..., None], t, col)
        rock = np.maximum(rock, (d2 < 1.0).astype(np.float32))
    sand_n = fft_noise(122, beta=0.6, lo=60, hi=256)
    speck = fft_noise(123, beta=0.0, lo=120, hi=256)
    big = fft_noise(124, beta=2.4, lo=1, hi=12)
    h = h / max(h.max(), 1e-6)
    sand = 1 - rock
    hh = h * 0.85 + sand * (sand_n * 0.08) + big * 0.1
    # 돌 겉의 잔 알갱이와 가장자리의 그늘
    col = col * (0.94 + (speck[..., None] - 0.5) * 0.18)
    col = col * (0.82 + 0.18 * np.clip(h, 0, 1) ** 0.5)[..., None]
    sandc = np.array([0.95, 0.88, 0.74]) * (0.78 + sand_n[..., None] * 0.3)
    col = col * rock[..., None] + sandc * sand[..., None] * 0.8
    rough = 0.5 + sand * 0.4 + (1 - h) * 0.08
    ao = ao_from_height(hh, 5, 2.6)
    return pack(col, rough, hh, 9.0, ao=ao)


def ripple():
    """잔물결(냇물. 물 셰이더가 흐르는 쪽으로 흘려 0.7m, 2.3m 두 크기로 읽음). 가림 값.
    alb: R 물살 거품(흰 거품 줄과 방울), G 잔결 높이, B 쓰지 않음(0.5), A 0.5
    nrm: RG 법선(바람과 물살의 잔물결. 0.8~6cm 결이 여러 쪽으로 겹침), B 높이, A 1"""
    r = rng(131)
    # 잔물결: 여러 크기의 결이 고르게 섞인 잡음(쪽이 없음. 사인 결을 겹치면 멀리서 천 무늬처럼 되풀이가 보였음).
    # 마루를 조금 뾰족하게(물결은 골이 넓고 마루가 좁음)
    h = fft_noise(131, beta=1.2, lo=8, hi=30) * 0.78 + fft_noise(136, beta=0.8, lo=30, hi=80) * 0.22
    h = (h - h.min()) / (h.max() - h.min())
    h = h ** 1.35
    fine = fft_noise(132, beta=1.2, lo=40, hi=200)
    hh = h * 0.92 + fine * 0.08
    hh = (hh - hh.min()) / (hh.max() - hh.min())
    # 거품: 성긴 방울 무리와 흐름 쪽(세로)으로 늘인 줄
    f1, f2, idx = voronoi(133, 90)
    bub = np.clip(1.0 - f1 / 0.02, 0, 1) * (cell_rand(idx, 134, 90) < 0.55)
    streak = fft_noise(135, beta=1.6, lo=2, hi=60, aniso=(1.0, 5.0))
    foam = np.clip((streak - 0.55) / 0.2, 0, 1) * 0.7 + bub * 0.5
    foam = np.clip(foam * (0.6 + fine * 0.8), 0, 1)
    nx, ny, _ = normal_from_height(hh, 14.0)
    a = np.dstack([foam, hh, np.full((N, N), 0.5), np.full((N, N), 0.5)])
    n = np.dstack([nx * 0.5 + 0.5, ny * 0.5 + 0.5, hh, np.ones((N, N))])
    return a.astype(np.float32), n.astype(np.float32)


def leaf():
    """잎 덩이(버드나무, 벚나무, 봄 덤불. 물건 셰이더가 0.7m에 한 장). 가늘고 긴 잎이 가지에서 아래로 늘어진 다발이 겹침.
    잎마다 밝기와 연두, 짙은 풀빛이 갈리고 가운데 잎맥이 밝음. 빛깔 곱(평균 1)"""
    r = rng(141)
    S = 2
    M = N * S
    im = Image.new("RGB", (M, M), (0, 0, 0))
    hm = Image.new("L", (M, M), 0)
    d = ImageDraw.Draw(im)
    dh = ImageDraw.Draw(hm)
    for _ in range(1500):
        cx, cy = r.random(), r.random()
        a = np.pi * 0.5 + (r.random() - 0.5) * 1.4
        L = 0.035 + r.random() * 0.04
        W = L * (0.16 + r.random() * 0.08)
        v = 0.45 + r.random() * 0.55
        hue = r.random()
        cr = np.array([0.88, 1.08, 0.7]) if hue < 0.45 else (np.array([1.08, 1.06, 0.72]) if hue < 0.8 else np.array([0.8, 0.98, 0.82]))
        rgb = tuple(int(np.clip(x * v * 150, 0, 255)) for x in cr)
        hv = int(80 + v * 175)
        ux, uy = np.cos(a), np.sin(a)
        px, py = -uy, ux
        poly = []
        for t in np.linspace(0, 1, 9):
            w = W * np.sin(np.pi * t) ** 0.8
            poly.append((cx + ux * L * t + px * w, cy + uy * L * t + py * w))
        for t in np.linspace(1, 0, 9):
            w = W * np.sin(np.pi * t) ** 0.8
            poly.append((cx + ux * L * t - px * w, cy + uy * L * t - py * w))
        for ox in (-1, 0, 1):
            for oy in (-1, 0, 1):
                pp = [((x + ox) * M, (y + oy) * M) for (x, y) in poly]
                d.polygon(pp, fill=rgb)
                dh.polygon(pp, fill=hv)
                vein = [((cx + ox) * M, (cy + oy) * M), ((cx + ux * L * 0.9 + ox) * M, (cy + uy * L * 0.9 + oy) * M)]
                d.line(vein, fill=tuple(min(255, int(c * 1.25)) for c in rgb), width=1)
    im = im.resize((N, N), Image.BILINEAR)
    hm = hm.resize((N, N), Image.BILINEAR)
    c = np.asarray(im, dtype=np.float32) / 150.0
    h = np.asarray(hm, dtype=np.float32) / 255.0
    gap = (h < 0.05)[..., None]
    c = np.where(gap, np.array([0.3, 0.34, 0.26]), c)
    h = h * 0.8 + fft_noise(142, beta=2.4, lo=2, hi=40) * 0.2
    rough = 0.62 + (1 - h) * 0.25
    return pack(c, rough, h, 7.0, ao=ao_from_height(h, 4, 2.6))


# ---------------------------------------------------------------- 가을 바닷가(GD-46 세 구역, 12월 20일). 냇가의 세 층 뒤에 붙임

def _dots(r, n, rmin, rmax, sq=1.0):
    """이음매 없이 둥근 점 n 개를 찍음. (높이 돔, 점 번호 마스크)"""
    xs, ys = grid()
    h = np.zeros((N, N), dtype=np.float32)
    idx = np.full((N, N), -1, dtype=np.int32)
    for i in range(n):
        cx, cy = r.random(), r.random()
        rad = rmin + r.random() ** 2 * (rmax - rmin)
        dx = xs - cx
        dx = dx - np.round(dx)
        dy = ys - cy
        dy = dy - np.round(dy)
        d2 = (dx * dx + dy * dy * sq) / (rad * rad)
        dome = np.sqrt(np.clip(1 - d2, 0, 1))
        sel = dome > h
        h = np.where(sel, dome, h)
        idx = np.where(sel & (dome > 0), i, idx)
    return h, idx


def sand():
    """모래(바닷가의 마른 모래와 젖은 모래. 땅 셰이더가 0.8m에 한 장). 고운 알갱이, 검은 광물 알, 조개껍데기 부스러기, 잔자갈. 빛깔 곱(평균 1)"""
    r = rng(151)
    grain = fft_noise(152, beta=0.2, lo=120, hi=256)
    mid = fft_noise(153, beta=1.4, lo=8, hi=80)
    big = fft_noise(154, beta=2.6, lo=1, hi=10)
    speck = (fft_noise(155, beta=0.0, lo=160, hi=256) > 0.82).astype(np.float32)
    shell_h, shell_i = _dots(r, 70, 0.004, 0.012, sq=2.2)
    shell = (shell_h > 0.05).astype(np.float32)
    shell_c = rng(156).random(70)
    peb_h, peb_i = _dots(r, 30, 0.004, 0.01)
    peb = (peb_h > 0.05).astype(np.float32)
    val = 0.95 + (grain - 0.5) * 0.45 + (mid - 0.5) * 0.16 + (big - 0.5) * 0.1 - speck * 0.45
    col = np.ones((N, N, 3), dtype=np.float32) * val[..., None]
    sc = np.where(shell_i >= 0, shell_c[np.clip(shell_i, 0, 69)], 0.0)[..., None]
    shell_col = np.where(sc > 0.6, np.array([1.32, 1.22, 1.14]), np.where(sc > 0.3, np.array([1.25, 1.1, 1.05]), np.array([0.7, 0.68, 0.72])))
    col = col * (1 - shell[..., None]) + shell_col * (0.85 + shell_h[..., None] * 0.25) * shell[..., None]
    col = col * (1 - peb[..., None]) + np.array([0.72, 0.7, 0.68]) * (0.8 + peb_h[..., None] * 0.4) * peb[..., None]
    h = mid * 0.45 + grain * 0.25 + big * 0.15 + shell_h * 0.3 + peb_h * 0.4
    h = (h - h.min()) / (h.max() - h.min())
    rough = 0.85 - shell * 0.25
    return pack(col, rough, h, 6.0, ao=ao_from_height(h, 3, 1.6))


def mud():
    """갯벌 펄(땅 셰이더가 1.4m에 한 장). 물이 빠진 매끈한 펄에 갯지렁이 똥 무더기, 게 구멍, 가는 물길, 얕은 고임. 빛깔 곱(평균 1).
    A(거칠기)는 낮은 곳(물이 고인 곳)이 매끈함"""
    r = rng(161)
    xs, ys = grid()
    swell = fft_noise(162, beta=2.8, lo=1, hi=14)
    fine = fft_noise(163, beta=1.0, lo=30, hi=200)
    # 가는 물길: 잡음의 등고선(가지 친 물길처럼 휘어짐)
    rv = fft_noise(164, beta=2.2, lo=2, hi=30)
    rill = np.clip(1.0 - np.abs(rv - 0.5) / 0.018, 0, 1) * (fft_noise(165, beta=2.0, lo=1, hi=12) > 0.45)
    # 갯지렁이 똥 무더기: 작은 둥근 무더기에 가는 고리 결
    cast_h, cast_i = _dots(r, 55, 0.006, 0.014)
    coil = 0.75 + 0.25 * np.sin(np.arctan2(ys, xs) * 0 + cast_h * 18.0)
    # 게 구멍: 작고 짙은 점과 둘레의 흙 알갱이
    hole_h, hole_i = _dots(r, 90, 0.0025, 0.005)
    hole = (hole_h > 0.05).astype(np.float32)
    ring_h, _ = _dots(rng(166), 90, 0.005, 0.009)
    h = swell * 0.6 + fine * 0.08 + cast_h * coil * 0.25 - rill * 0.12 - hole * 0.35
    h = (h - h.min()) / (h.max() - h.min())
    pool = np.clip((0.32 - swell) / 0.1, 0, 1)
    val = 0.96 + (fine - 0.5) * 0.12 + (swell - 0.5) * 0.12 - pool * 0.15 + cast_h * 0.12 - hole * 0.6 - rill * 0.18
    col = np.ones((N, N, 3), dtype=np.float32) * val[..., None]
    col = col * (1 - (cast_h > 0.05)[..., None] * 0.0) * np.array([1.0, 1.0, 1.0])
    rough = np.clip(0.55 - pool * 0.35 + (cast_h > 0.05) * 0.3 + fine * 0.1, 0.1, 1.0)
    return pack(col, rough, h, 7.0, ao=ao_from_height(h, 4, 2.0))


def searock():
    """갯바위(물범 바위, 바닷가 바위. 물건 셰이더가 0.9m에 한 장). 층이 진 퇴적암의 결과 금, 따개비 무리, 바위 굴 껍데기, 짙은 해조 얼룩.
    빛깔 곱(평균 1). nrm 의 B(높이)로 셰이더가 따개비와 해조를 아래쪽에 모음"""
    r = rng(171)
    xs, ys = grid()
    warp = fft_noise(172, beta=2.4, lo=1, hi=10)
    strata = np.sin((ys * 14.0 + warp * 2.2) * np.pi * 2) * 0.5 + 0.5
    lump = fft_noise(173, beta=2.4, lo=2, hi=40)
    f1, f2, idx = voronoi(174, 26)
    crack = np.clip(1.0 - (f2 - f1) / 0.003, 0, 1) * (cell_rand(idx, 175, 26) < 0.45) * (fft_noise(178, beta=2.0, lo=2, hi=20) > 0.4)
    bar_h, bar_i = _dots(r, 1300, 0.003, 0.009)
    cluster = fft_noise(176, beta=2.2, lo=2, hi=20)
    bar = (bar_h > 0.05) * (cluster > 0.46)
    barnacle = bar_h * bar
    algae = np.clip((fft_noise(177, beta=2.0, lo=2, hi=30) - 0.6) / 0.12, 0, 1) * (1 - bar)
    val = 0.92 + (lump - 0.5) * 0.25 + (strata - 0.5) * 0.12 - crack * 0.45
    col = np.ones((N, N, 3), dtype=np.float32) * val[..., None]
    col = col * (1 - algae[..., None] * 0.6) + algae[..., None] * np.array([0.42, 0.4, 0.3]) * 0.6
    bcol = np.array([1.3, 1.26, 1.18]) * (0.75 + barnacle[..., None] * 0.35)
    # 따개비 가운데의 짙은 입
    mouth = (bar_h > 0.94) * bar
    bcol = bcol * (1 - mouth[..., None] * 0.6)
    col = col * (1 - bar[..., None]) + bcol * bar[..., None]
    h = lump * 0.45 + strata * 0.15 - crack * 0.3 + barnacle * 0.35 - mouth * 0.15
    h = (h - h.min()) / (h.max() - h.min())
    rough = 0.78 - algae * 0.3 + bar * 0.1
    return pack(col, rough, h, 9.0)


# ---------------------------------------------------------------- 여름 숲(GD-46 세 구역, 12월 20일). 바닷가의 세 층 뒤에 붙임

def _leaf_poly(cx, cy, a, L, W, k=0.8, lobes=0):
    """잎 한 장의 꼴(가운데 줄을 따라 너비가 sin 으로 부풂. lobes 가 있으면 가장자리가 물결짐(참나무 잎))"""
    ux, uy = np.cos(a), np.sin(a)
    px, py = -uy, ux
    pts = []
    ts = np.linspace(0, 1, 13)
    for t in ts:
        w = W * np.sin(np.pi * t) ** k * (1.0 + (0.28 * np.sin(t * np.pi * 2 * lobes) if lobes else 0.0))
        pts.append((cx + ux * L * t + px * w, cy + uy * L * t + py * w))
    for t in ts[::-1]:
        w = W * np.sin(np.pi * t) ** k * (1.0 + (0.28 * np.sin(t * np.pi * 2 * lobes) if lobes else 0.0))
        pts.append((cx + ux * L * t - px * w, cy + uy * L * t - py * w))
    return pts


def litter():
    """숲 바닥의 낙엽(땅 셰이더가 1.1m에 한 장). 지난해의 갈잎(참나무, 서어나무)이 겹겹이 쌓이고 사이로 짙은 흙, 잔가지, 솔잎이 비침.
    여름이라 맨 위에는 갓 떨어진 푸른 잎이 드문드문. 빛깔 곱(평균 1)"""
    r = rng(181)
    S = 2
    M = N * S
    im = Image.new("RGB", (M, M), (0, 0, 0))
    hm = Image.new("L", (M, M), 0)
    d = ImageDraw.Draw(im)
    dh = ImageDraw.Draw(hm)
    n_leaf = 1250
    for i in range(n_leaf):
        cx, cy = r.random(), r.random()
        a = r.random() * np.pi * 2
        L = 0.05 + r.random() * 0.06
        W = L * (0.26 + r.random() * 0.12)
        lobes = 4 if r.random() < 0.5 else 0
        layer_t = i / n_leaf
        v = 0.55 + r.random() * 0.4 + layer_t * 0.15
        q = r.random()
        if layer_t > 0.92 and q < 0.3:
            cr = np.array([0.86, 0.98, 0.64])     # 갓 떨어진 푸른 잎
        elif q < 0.45:
            cr = np.array([1.12, 0.92, 0.66])    # 누런 갈잎
        elif q < 0.8:
            cr = np.array([1.0, 0.8, 0.6])       # 밤빛 갈잎
        else:
            cr = np.array([0.86, 0.72, 0.6])     # 삭은 잿빛 갈잎
        rgb = tuple(int(np.clip(x * v * 150, 0, 255)) for x in cr)
        hv = int(40 + layer_t * 170 + r.random() * 40)
        poly = _leaf_poly(cx, cy, a, L, W, 0.75, lobes)
        for ox in (-1, 0, 1):
            for oy in (-1, 0, 1):
                pp = [((x + ox) * M, (y + oy) * M) for (x, y) in poly]
                d.polygon(pp, fill=rgb)
                dh.polygon(pp, fill=hv)
                vein = [((cx + ox) * M, (cy + oy) * M), ((cx + np.cos(a) * L * 0.92 + ox) * M, (cy + np.sin(a) * L * 0.92 + oy) * M)]
                d.line(vein, fill=tuple(int(c * 0.78) for c in rgb), width=2)
    # 잔가지와 솔잎(가늘고 짙은 줄)
    for _ in range(90):
        cx, cy = r.random(), r.random()
        a = r.random() * np.pi * 2
        L = 0.02 + r.random() * (0.1 if r.random() < 0.3 else 0.03)
        wpx = 3 if L > 0.05 else 1
        col = (int(150 * 0.55), int(150 * 0.42), int(150 * 0.32))
        for ox in (-1, 0, 1):
            for oy in (-1, 0, 1):
                seg = [((cx + ox) * M, (cy + oy) * M), ((cx + np.cos(a) * L + ox) * M, (cy + np.sin(a) * L + oy) * M)]
                d.line(seg, fill=col, width=wpx)
                dh.line(seg, fill=235, width=wpx)
    im = im.resize((N, N), Image.BILINEAR)
    hm = hm.resize((N, N), Image.BILINEAR)
    c = np.asarray(im, dtype=np.float32) / 150.0
    h = np.asarray(hm, dtype=np.float32) / 255.0
    gap = (h < 0.03)[..., None]
    c = np.where(gap, np.array([0.42, 0.34, 0.27]), c)
    h = h * 0.75 + fft_noise(182, beta=2.2, lo=2, hi=40) * 0.25
    # 겹친 잎 아래는 그늘
    ao = ao_from_height(h, 5, 2.8)
    rough = 0.78 + (1 - h) * 0.15
    return pack(c, rough, h, 8.0, ao=ao)


def moss():
    """이끼 방석(바위 윗면과 숲 바닥의 이끼 덩이. 0.6m에 한 장). 작은 둥근 방석이 빽빽이 붙고, 방석마다 끝이 밝은 잔 포자체 털.
    짙은 풀빛과 새 연두가 섞임. 빛깔 곱(평균 1)"""
    r = rng(191)
    cush, ci = _dots(r, 1400, 0.008, 0.03)
    cc = rng(192).random(1400)
    fine = fft_noise(193, beta=0.4, lo=90, hi=256)
    mid = fft_noise(194, beta=1.6, lo=10, hi=60)
    tips = (fft_noise(195, beta=0.0, lo=150, hi=256) > 0.78).astype(np.float32)
    tone = np.where(ci >= 0, cc[np.clip(ci, 0, 1399)], 0.5)[..., None]
    base = np.where(tone > 0.6, np.array([0.92, 1.12, 0.66]), np.where(tone > 0.25, np.array([0.8, 1.0, 0.62]), np.array([0.98, 1.02, 0.62])))
    val = (0.8 + cush[..., None] * 0.3 + (fine[..., None] - 0.5) * 0.4 + (mid[..., None] - 0.5) * 0.15)
    col = base * val + tips[..., None] * np.array([0.25, 0.3, 0.1]) * cush[..., None]
    gap = (cush < 0.04)[..., None]
    col = np.where(gap, col * 0.72, col)
    h = cush * 0.6 + fine * 0.25 + mid * 0.15
    h = (h - h.min()) / (h.max() - h.min())
    rough = 0.9 - tips * 0.1
    return pack(col, rough, h, 7.0, ao=ao_from_height(h, 4, 2.4))


# ---------------------------------------------------------------- 뭉게구름 띠

CW, CH = 4096, 384
E_MAX_DEG = 30.0  # 그림 맨 위가 지평선에서 몇 도(셰이더의 cloud_top 과 같게)


def _blur_wrap_u(a, radius):
    """가로로만 이어지는 그림을 흐림(가로는 감고, 세로는 가장자리 그대로). 가우스 흐림을 가로, 세로로 나눠 셈"""
    k = int(radius * 3) + 1
    xs = np.arange(-k, k + 1)
    g = np.exp(-(xs * xs) / (2 * radius * radius))
    g /= g.sum()
    out = np.zeros_like(a, dtype=np.float32)
    for i, w in zip(xs, g):
        out += np.roll(a, i, axis=1) * w
    pad = np.pad(out, ((k, k), (0, 0)), mode="edge")
    res = np.zeros_like(a, dtype=np.float32)
    for i, w in zip(xs, g):
        res += pad[k + i:k + i + a.shape[0]] * w
    return res


def cloud_bank(seed=7):
    """지평선 둘레를 한 바퀴 도는 뭉게구름 띠(가로 360도가 이음매 없이 이어짐, 세로는 지평선 0도에서 위 30도).
    구름 한 덩이는 덩이를 세 층으로 쌓음: 큰 덩이(봉우리) 위에 중간 덩이, 그 위에 잔 덩이가 윗면을 따라 얹힘(꽃양배추).
    덩이끼리는 거의 딱딱하게 합쳐 골이 또렷하고, 밑은 평평함.
    R: 덮음의 거리장(0.5 가 가장자리, 안쪽으로 커짐. 셰이더가 화면 해상도로 또렷하게 자름)
    G: 골의 틈새 그늘(1 이 밝음), B, A: 법선(가로, 세로. 0.5가 0)"""
    r = rng(seed)
    pu = CW / 360.0
    pv = CH / E_MAX_DEG
    SK = 3.0  # 부드러운 최댓값의 날카로움(1/도). 클수록 덩이 사이 골이 또렷함
    esum = np.zeros((CH, CW), dtype=np.float64)
    hmax = np.full((CH, CW), -1e3, dtype=np.float64)
    above = np.full((CH, CW), 99.0, dtype=np.float32)  # 그 구름의 밑에서 몇 도 위인가(밑동 그늘)

    def puff(cx, cy, rad, z, base):
        x0 = int((cx - rad) * pu) - 2
        x1 = int((cx + rad) * pu) + 3
        y_top = CH - 1 - int((cy + rad) * pv) - 2
        y_bot = CH - 1 - int((cy - rad) * pv) + 3
        y0, y1 = max(0, y_top), min(CH, y_bot)
        if y1 <= y0:
            return
        xi = np.arange(x0, x1)
        xw = np.mod(xi, CW)
        yy = np.arange(y0, y1)
        X, Y = np.meshgrid(xi, yy)
        dx = (X / pu - cx) / rad
        dy = ((CH - 1 - Y) / pv - cy) / rad
        d2 = dx * dx + dy * dy
        vd = (CH - 1 - Y) / pv
        inside = (d2 < 1.0) & (vd >= base)
        h = np.sqrt(np.clip(1.0 - d2, 0, 1)) * rad + z
        sa = above[y0:y1][:, xw]
        above[y0:y1, xw] = np.where(inside, np.minimum(sa, vd - base), sa)
        sub = esum[y0:y1][:, xw]
        esum[y0:y1, xw] = sub + np.where(inside, np.exp(np.clip(h * SK, -60, 60)), 0.0)
        sh = hmax[y0:y1][:, xw]
        hmax[y0:y1, xw] = np.where(inside, np.maximum(sh, h), sh)

    spheres = []

    def grow(cx, cy, rad, z, depth, base):
        spheres.append((cx, cy, rad, z, base))
        if depth == 0:
            return
        n = int((7 if depth == 2 else 6) + r.random() * 6)
        for _ in range(n):
            # 윗면을 따라(옆으로 -95~95도), 위쪽에 더 많이
            ang = (r.random() * 2 - 1) * np.radians(98)
            ang = ang * (0.55 + 0.45 * r.random())
            kr = (0.34 + r.random() * 0.24) if depth == 2 else (0.3 + r.random() * 0.22)
            cr = rad * kr
            dist = rad * (0.78 + r.random() * 0.18)
            ccx = cx + np.sin(ang) * dist
            ccy = cy + np.cos(ang) * dist
            if ccy < base + cr * 0.2 or cr < 0.32:
                continue
            grow(ccx, ccy, cr, z + (rad - cr) * 0.35 + r.random() * cr * 0.3, depth - 1, base)
        # 앞면에도 덩이를 얹음(큰 덩이의 매끈한 앞면이 드러나지 않게)
        for _ in range(int((5 if depth == 2 else 3) + r.random() * 4)):
            fr_ = np.sqrt(r.random()) * 0.72
            fa = r.random() * np.pi * 2
            fx, fy = cx + np.cos(fa) * fr_ * rad, cy + np.sin(fa) * fr_ * rad * 0.9 + rad * 0.08
            cr = rad * (0.26 + r.random() * 0.16)
            if fy < base + cr * 0.4 or cr < 0.32:
                continue
            fz = z + np.sqrt(max(1 - fr_ * fr_, 0)) * rad * 0.82 - cr * 0.55
            grow(fx, fy, cr, fz, depth - 1, base)

    a = 0.0
    while a < 360.0:
        w = 10 + r.random() * 26
        hgt = 4.5 + r.random() ** 1.2 * 15
        base = 0.5 + r.random() * 2.6
        cx0 = a + w * 0.5
        # 큰 덩이: 밑을 따라 나란히, 가운데가 높게(둔덕 꼴)
        nl = max(2, int(w / (hgt * 0.55)) + 1)
        for i in range(nl):
            t = (i + 0.5) / nl * 2 - 1 + (r.random() - 0.5) * 0.25
            env = np.sqrt(max(1 - t * t, 0.05))
            rad = hgt * (0.3 + 0.18 * env) * (0.8 + r.random() * 0.35)
            cy = base + rad * 0.25 + hgt * 0.3 * env * r.random()
            grow(cx0 + t * w * 0.42, cy, rad, r.random() * rad * 0.3, 2, base)
        a += w * (0.62 + r.random() * 0.75)
    for (cx, cy, rad, z, base) in spheres:
        puff(cx, cy, rad, z, base)
    inside = esum > 0
    height = np.where(inside, np.log(np.maximum(esum, 1e-30)) / SK, 0.0)
    ys = np.arange(CH)[:, None]
    vdeg = (CH - 1 - ys) / pv
    # 밑을 평평하게: 구름마다 다른 밑을 정하기 어려워, 띠 전체에서 아래 0.5도 안은 자름(밑이 낮은 구름은 지평선이 자름)
    # 덩이 사이의 작은 틈과 구멍을 메움(속에 생긴 가장자리가 빛 테로 초승달처럼 보이지 않게)
    padw = CW // 8
    cl = np.pad(inside, ((6, 6), (padw, padw)), mode="wrap")
    yy, xx = np.mgrid[-4:5, -4:5]
    disk = (xx * xx + yy * yy) <= 16
    cl = ndimage.binary_closing(cl, structure=disk, iterations=2)
    cl = ndimage.binary_fill_holes(cl)
    inside_f = cl[6:-6, padw:padw + CW]
    cover = inside_f.astype(np.float32)
    # 거리장: 가장자리에서 안팎으로 몇 화소(가로 세로 같은 도 단위로)
    din = ndimage.distance_transform_edt(np.pad(cover, ((0, 0), (CW // 4, CW // 4)), mode="wrap"))[:, CW // 4:CW // 4 + CW]
    dout = ndimage.distance_transform_edt(np.pad(1 - cover, ((0, 0), (CW // 4, CW // 4)), mode="wrap"))[:, CW // 4:CW // 4 + CW]
    sd = np.where(cover > 0.5, din - 0.5, -(dout - 0.5))
    # 가장자리를 잔 잡음으로 갉음(화소 단위 거리에 더함)
    nz = np.zeros((CH, CW), dtype=np.float32)
    for k, (f, amp) in enumerate([(50, 1.4), (120, 0.8)]):
        g = rng(seed + 10 + k).standard_normal((CH, CW))
        F = np.fft.fft2(g)
        fy = np.fft.fftfreq(CH) * CH
        fx = np.fft.fftfreq(CW) * CW / (CW / CH)
        FX, FY = np.meshgrid(fx, fy)
        ff = np.sqrt(FX * FX + FY * FY)
        band = np.exp(-((ff - f) ** 2) / (2 * (f * 0.5) ** 2))
        o = np.real(np.fft.ifft2(F * band))
        nz += (o / (np.abs(o).max() + 1e-9) * amp).astype(np.float32)
    sd = sd + nz
    R = np.clip(0.5 + sd / 24.0, 0, 1)  # 안쪽 12 화소에서 1(셰이더가 가장자리의 얇은 곳을 이 폭으로 앎)
    # 밑동: 지평선 가까이 덮음을 줄임
    R = R * np.clip((vdeg - 0.2) / 0.5, 0, 1)
    height = np.where(inside, height, 0.0).astype(np.float32)
    filled = inside_f & ~inside
    if filled.any():
        hb0 = _blur_wrap_u(height, 3.0)
        wb0 = _blur_wrap_u(inside.astype(np.float32), 3.0)
        height = np.where(filled, hb0 / np.maximum(wb0, 1e-3), height).astype(np.float32)
    # 틈새 그늘: 둘레를 흐린 높이보다 낮은 골
    hb = _blur_wrap_u(height, 6.0)
    crease = np.clip(1.0 - np.maximum(hb - height, 0) * 0.55, 0.35, 1.0)
    # 밑동(밑에서 3도 안)은 짙음
    crease = crease * (0.55 + 0.45 * np.clip(above / 3.0, 0, 1))
    hs = _blur_wrap_u(height, 0.9)
    hx = (np.roll(hs, -1, axis=1) - np.roll(hs, 1, axis=1)) * 0.5 * pu
    hy = (np.roll(hs, -1, axis=0) - np.roll(hs, 1, axis=0)) * 0.5 * pv
    hy[0, :] = 0
    hy[-1, :] = 0
    nx = -hx
    ny = hy
    ln = np.sqrt(nx * nx + ny * ny + 1.0)
    nx, ny = nx / ln, ny / ln
    # 가장자리 밖(덮음 0)은 법선을 바깥으로 이어 줌(거른 그림에서 테두리가 까맣게 되지 않게)
    img = np.dstack([R, crease, nx * 0.5 + 0.5, ny * 0.5 + 0.5])
    return (np.clip(img, 0, 1) * 255 + 0.5).astype(np.uint8)


# ---------------------------------------------------------------- 바깥 사진 재질(--ext)

def _arg(name, default=None):
    if name in sys.argv:
        i = sys.argv.index(name)
        if i + 1 < len(sys.argv):
            return sys.argv[i + 1]
    return default


def _find(folder, mat, keys):
    """folder 아래(하위 폴더 포함)에서 mat 로 시작하고 keys 가운데 하나가 이름에 든 jpg, png. 없으면 None"""
    for k in keys:
        for ext in ("png", "jpg", "jpeg"):
            hits = sorted(glob.glob(os.path.join(folder, "**", "%s*%s*.%s" % (mat, k, ext)), recursive=True))
            if hits:
                return hits[0]
    return None


def _load(path, mode):
    im = Image.open(path).convert(mode)
    if im.size != (N, N):
        im = im.resize((N, N), Image.LANCZOS)
    return np.asarray(im, dtype=np.float32) / 255.0


def ext_layer(folder, nm, keep_hue, code_a=None, code_n=None):
    """사진 재질 한 벌을 우리 층(빛깔 곱 + 거칠기, 법선 + 높이 + 틈새 그늘)으로. 바탕색이 없으면 None.
    code_a, code_n: 같은 층을 코드로 구운 것. code_hue 일 때 평균 빛깔을 빌리고, 높이(disp) 그림이 없으면 nrm 의 B(높이)를 빌림.
    셰이더가 B 를 낮은 잡음으로도 읽음(지붕의 눈 얼룩은 눈 층의 B, 볏단의 흔들림은 흙 층의 B). 사진 밝기로 대신하면 그 무늬가 깨짐"""
    mat = EXT_MAP.get(nm)
    if mat is None:
        return None
    diff = _find(folder, mat, ["_diff", "_diffuse", "_albedo", "_col"])
    if diff is None:
        return None
    opt = EXT_OPT.get(nm, {})
    rot = int(opt.get("rot", 0)) // 90 % 4
    rt = (lambda x: np.rot90(x, rot).copy()) if rot else (lambda x: x)
    col = rt(_load(diff, "RGB"))
    w3 = np.array([0.2126, 0.7152, 0.0722], dtype=np.float32)
    lum = col @ w3
    lm = float(lum.mean())
    k = float(opt.get("contrast", 1.0))
    if k != 1.0:
        lum2 = np.maximum(lm + (lum - lm) * k, 1e-3)
        col = col * (lum2 / np.maximum(lum, 1e-3))[..., None]
        lum = lum2
    hue = float(opt.get("hue", keep_hue))
    col = lum[..., None] + (col - lum[..., None]) * hue
    if opt.get("code_hue") and code_a is not None:
        cm = code_a[..., :3].reshape(-1, 3).mean(0)
        col = col * (cm / max(float(cm @ w3), 1e-3))
    col = col / max(float(lum.mean()), 1e-3)
    arm_p = _find(folder, mat, ["_arm"])
    arm = rt(_load(arm_p, "RGB")) if arm_p else None
    rough_p = _find(folder, mat, ["_rough"])
    rough = rt(_load(rough_p, "L")) if rough_p else (arm[..., 1] if arm is not None else np.full((N, N), 0.8, np.float32))
    disp_p = _find(folder, mat, ["_disp", "_height"])
    h_lum = lum / max(float(lum.max()), 1e-3)
    h = rt(_load(disp_p, "L")) if disp_p else h_lum
    ao_p = _find(folder, mat, ["_ao"])
    ao = rt(_load(ao_p, "L")) if ao_p else (arm[..., 0] if arm is not None else ao_from_height(h))
    if not disp_p and code_n is not None:
        h = _up(code_n[..., 2:3], N)[..., 0]
    gl = _find(folder, mat, ["_nor_gl", "_normal_gl"])
    dx = _find(folder, mat, ["_nor_dx", "_normal_dx"])
    a = np.dstack([np.clip(col * 0.5, 0, 1), np.clip(rough, 0, 1)])
    if gl or dx:
        nm_img = rt(_load(gl or dx, "RGB")) * 2.0 - 1.0
        nx, ny = nm_img[..., 0], nm_img[..., 1]
        if gl:
            ny = -ny  # OpenGL(녹색이 위)을 우리 쪽(행이 아래로)으로
        for _ in range(rot):
            nx, ny = ny, -nx  # 그림을 시계 반대로 돌리면 기울기도 같이 돎(오른쪽이 위로)
        n = np.dstack([nx * 0.5 + 0.5, ny * 0.5 + 0.5, np.clip(h, 0, 1), np.clip(ao, 0, 1)])
    else:
        _, n = pack(col, rough, h, 4.0, ao)
    print("사진", nm, "<-", os.path.basename(diff), "법선" if (gl or dx) else "법선은 높이에서",
          "거칠기" if (rough_p or arm is not None) else "거칠기 0.8")
    return a, n


def _up(x, size):
    """코드로 구운 층(512)을 size 로 키움(무늬의 굵기가 화소 단위라 크게 굽지 않고 키움)"""
    if x.shape[0] == size:
        return x
    return np.dstack([np.asarray(Image.fromarray(x[..., i].astype(np.float32), "F").resize((size, size), Image.BICUBIC))
                      for i in range(x.shape[2])])


def main():
    global N
    base_n = N
    size = int(_arg("--size", N))
    out = _arg("--out", OUT)
    ext = _arg("--ext")
    keep_hue = float(_arg("--keep-hue", 0.35))
    only = _arg("--ext-layers")
    only = None if only == "all" else (set(only.split(",")) if only else set(EXT_USE))
    if ext is not None and not os.path.isdir(ext):
        sys.exit("--ext 폴더가 없음: %s" % ext)
    os.makedirs(out, exist_ok=True)
    makers = {"roof": roof, "wood": wood, "plaster": plaster, "straw": straw, "stone": stone,
              "bark": bark, "snow": snow, "soil": soil, "needle": needle, "tuft": tuft, "ice": ice,
              "gravel": gravel, "ripple": ripple, "leaf": leaf,
              "sand": sand, "mud": mud, "searock": searock,
              "litter": litter, "moss": moss}
    albs, nrms = [], []
    for nm in LAYERS:
        got = None
        if ext and (only is None or nm in only) and nm in EXT_MAP:
            code_a, code_n = makers[nm]()
            N = size
            got = ext_layer(ext, nm, keep_hue, code_a, code_n)
            N = base_n
        if got is not None:
            a, n = got
        else:
            a, n = makers[nm]()
            a, n = _up(a, size), _up(n, size)
        albs.append((np.clip(a, 0, 1) * 255 + 0.5).astype(np.uint8))
        nrms.append((np.clip(n, 0, 1) * 255 + 0.5).astype(np.uint8))
        print("구움", nm, "빛깔 곱 평균 %.3f" % (a[..., :3].mean() * 2.0))
    Image.fromarray(np.concatenate(albs, axis=0), "RGBA").save(os.path.join(out, "rich_alb.png"), optimize=True)
    Image.fromarray(np.concatenate(nrms, axis=0), "RGBA").save(os.path.join(out, "rich_nrm.png"), optimize=True)
    if "--preview" in sys.argv:
        prev = [Image.fromarray(x[..., :3]) for x in albs]
        sheet = Image.new("RGB", (N * len(prev), N * 2))
        for i, p in enumerate(prev):
            sheet.paste(p, (i * N, 0))
            sheet.paste(Image.fromarray(nrms[i][..., :3]), (i * N, N))
        sheet.save(sys.argv[sys.argv.index("--preview") + 1])
    if "--no-cloud" not in sys.argv:
        Image.fromarray(cloud_bank(), "RGBA").save(os.path.join(out, "rich_cloud.png"), optimize=True)
        print("구움 뭉게구름 띠", CW, CH)
    print("냄", out)


if __name__ == "__main__":
    main()
