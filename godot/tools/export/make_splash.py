#!/usr/bin/env python3
"""깃들의 시작 그림(고도 boot splash와 아이폰 launch screen)을 만듦. 새 그림을 내려받지 않고, 저장소에 이미 있는
앱 아이콘(godot/assets/icon/app_icon_1024.png의 잎)과 제목 글꼴(godot/assets/fonts/GowunBatang-Bold.ttf, OFL)만 씀.

  python3 -I godot/tools/export/make_splash.py            (저장소 맨 위에서. Pillow가 있어야 함)
  python3 -I godot/tools/export/make_splash.py --check    (다시 만들지 않고 있는 그림 셋만 검사)

만드는 것(바탕은 투명. 바탕색은 project.godot와 export_presets.cfg가 아이콘의 아이보리 #FCF5EB로 따로 줌)
  godot/assets/splash/gitdeul_splash.png        480x480  고도 boot splash(3배 화면 기준 160pt)
  godot/tools/export/launch/launch_logo@2x.png  320x320  아이폰 launch screen 2배
  godot/tools/export/launch/launch_logo@3x.png  480x480  아이폰 launch screen 3배
같은 그림을 크기만 달리해 그리므로 켜는 순간(launch screen)과 고도가 뜨는 순간(boot splash)이 겹쳐 보임.

잎은 아이콘의 바탕(아이보리)을 걷어 내고 투명 그림으로 옮김. 바탕빛이 아이콘의 모서리 빛깔과 같아 이음매가 없음.

가장자리의 빛깔: 반투명 화소에도 글자는 먹빛, 잎은 잎빛만 넣고 알파로만 옅어지게 함. 완전히 투명한 화소는 바탕빛으로 채움.
RGBA 한 장에 그려 줄이면 투명한 검정이 글자 가장자리에 섞이고, 알파가 작은 화소는 8비트 반올림으로 빛깔이 튐
(알파 2에서 (127,127,0) 같은 것). 그래서 빛깔과 알파를 따로 만들어 마지막에 합침. 만든 뒤에는 늘 check()가 셈.
"""
import os
import sys

from PIL import Image, ImageChops, ImageDraw, ImageFilter, ImageFont

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))  # godot/
FONT = os.path.join(ROOT, "assets", "fonts", "GowunBatang-Bold.ttf")
ICON = os.path.join(ROOT, "assets", "icon", "app_icon_1024.png")
OUT_BOOT = os.path.join(ROOT, "assets", "splash", "gitdeul_splash.png")
OUT_2X = os.path.join(ROOT, "tools", "export", "launch", "launch_logo@2x.png")
OUT_3X = os.path.join(ROOT, "tools", "export", "launch", "launch_logo@3x.png")
OUTS = ((OUT_BOOT, 480), (OUT_2X, 320), (OUT_3X, 480))

BG = (252, 245, 235)   # #FCF5EB 아이콘의 네 모서리 빛깔(바탕색으로 project.godot, export_presets.cfg에도 같은 값)
INK = (44, 40, 35)     # 2c2823
LEAF_W = 228           # 480 그림에서 잎의 너비(픽셀). 옛 아이콘 판의 너비와 같음
LEAF_CY = 170          # 480 그림에서 잎의 가운데 높이. 옛 잎이 있던 자리에서 글자와의 사이가 벌어지지 않게 조금 내림
TEXT_TOP = 322         # 제목 글자의 윗줄
# 바탕과의 빛깔 차이가 LO 아래면 완전히 투명, HI 위면 완전히 불투명(사이는 부드럽게)
LO, HI = 6, 40
EDGE_NEAR = 10         # 잎 가장자리의 빛깔이 둘레 잎빛에서 벗어나도 되는 폭


def leaf_art():
    """아이콘에서 바탕을 걷어 낸 잎(RGBA). 잎의 범위만 잘라 돌려줌"""
    icon = Image.open(ICON).convert("RGB")
    diff = ImageChops.difference(icon, Image.new("RGB", icon.size, BG)).split()
    far = ImageChops.lighter(ImageChops.lighter(diff[0], diff[1]), diff[2])
    alpha = far.point(lambda v: 0 if v <= LO else (255 if v >= HI else round((v - LO) * 255 / (HI - LO))))
    # 가장자리 화소는 바탕빛이 섞여 있으므로 잎 빛깔만 되살림: C = a*F + (1-a)*BG
    px, ax = icon.load(), alpha.load()
    out = Image.new("RGBA", icon.size, (0, 0, 0, 0))
    ox = out.load()
    for y in range(icon.height):
        for x in range(icon.width):
            a = ax[x, y]
            if a == 0:
                continue
            k = a / 255.0
            f = tuple(max(0, min(255, round((px[x, y][i] - (1 - k) * BG[i]) / k))) for i in range(3))
            ox[x, y] = f + (a,)
    box = alpha.point(lambda v: 255 if v > 40 else 0).getbbox()
    return out.crop(box)


def shrink_alpha(mask, size):
    """4배 알파를 size로 줄임. Lanczos의 울림이 그림 밖에 남긴 옅은 띠(알파 1에서 몇쯤)는 지움"""
    small = mask.resize((size, size), Image.LANCZOS)
    # 그림이 조금이라도 닿은 화소와 그 바로 옆까지만 남김
    near = mask.resize((size, size), Image.BOX).point(lambda v: 255 if v else 0)
    return ImageChops.darker(small, near.filter(ImageFilter.MaxFilter(3)))


def leaf_edge(rgb, alpha):
    """잎의 가장자리 화소를 (잎빛, 알파)로 다시 나눔. 바탕에 섞은 결과는 rgb 그대로이고 바탕빛만 알파로 옮겨 감.
    rgb는 바탕 위에 놓인 잎, alpha는 그 잎의 알파. 돌려주는 것은 RGBA"""
    size = alpha.width
    out = rgb.convert("RGBA")
    out.putalpha(alpha)
    # 가장자리: 반투명 화소와 그 바로 안쪽 한 줄(불투명이어도 바탕빛이 섞여 희끗함)
    soft = alpha.point(lambda v: 0 if v == 255 else 255).filter(ImageFilter.MaxFilter(3))
    cx, ax, sx, ox = rgb.load(), alpha.load(), soft.load(), out.load()
    inner = [cx[x, y] for y in range(size) for x in range(size) if ax[x, y] == 255 and sx[x, y] == 0]
    # 둘레 잎빛에 더해, 잎 전체의 빛깔에서 양 끝 1%씩 뺀 범위도 넘지 않게 함
    span = [(c[len(c) // 100], c[-1 - len(c) // 100]) for c in (sorted(p[i] for p in inner) for i in range(3))]
    for y in range(size):
        for x in range(size):
            if ax[x, y] == 0 or sx[x, y] == 0:
                continue
            solid = []
            r = 2
            while len(solid) < 4 and r < 24:
                solid = [cx[i, j] for j in range(max(0, y - r), min(size, y + r + 1))
                         for i in range(max(0, x - r), min(size, x + r + 1)) if ax[i, j] == 255 and sx[i, j] == 0]
                r += 1
            solid = solid or inner
            f = [sum(c[i] for c in solid) / len(solid) for i in range(3)]
            v = [f[i] - BG[i] for i in range(3)]
            a = sum((cx[x, y][i] - BG[i]) * v[i] for i in range(3)) / sum(c * c for c in v)
            if a < 1:  # 1 이상이면 잎빛만큼 짙은 화소라 지금 빛깔 그대로 불투명
                # 섞은 결과가 그대로이게 빛깔을 되짚되, 둘레의 잎빛에서 EDGE_NEAR 넘게는 벗어나지 않게 함
                n = max(0, round(a * 255))
                back = [BG[i] + (cx[x, y][i] - BG[i]) * 255 / n if n else f[i] for i in range(3)]
                near = [min(f[i] + EDGE_NEAR, max(f[i] - EDGE_NEAR, back[i])) for i in range(3)]
                ox[x, y] = tuple(round(min(span[i][1], max(span[i][0], near[i]))) for i in range(3)) + (n,)
            else:
                ox[x, y] = cx[x, y] + (255,)
    return out


def draw(size, leaf):
    """size x size 투명 그림. 480을 기준으로 그리고 size에 맞춰 줄임(글자 가장자리를 부드럽게 4배로 그림)"""
    k = 4
    big = size * k
    unit = big / 480.0

    w = round(LEAF_W * unit)
    h = round(leaf.height * w / leaf.width)
    layer = Image.new("RGBA", (big, big), (0, 0, 0, 0))
    layer.alpha_composite(leaf.resize((w, h), Image.LANCZOS), (round((big - w) / 2), round(LEAF_CY * unit - h / 2)))
    on_bg = Image.new("RGBA", (size, size), BG + (255,))
    on_bg.alpha_composite(layer.resize((size, size), Image.LANCZOS))
    img = leaf_edge(on_bg.convert("RGB"), shrink_alpha(layer.getchannel("A"), size))

    # 글자는 알파만 그리고 빛깔은 먹빛 한 가지로 채움
    mask = Image.new("L", (big, big), 0)
    d = ImageDraw.Draw(mask)
    font = ImageFont.truetype(FONT, int(104 * unit))
    text = "깃들"
    box = d.textbbox((0, 0), text, font=font)
    tw = box[2] - box[0]
    d.text(((big - tw) / 2 - box[0], TEXT_TOP * unit - box[1]), text, font=font, fill=255)
    ink = shrink_alpha(mask, size)
    word = Image.new("RGBA", (size, size), INK + (0,))
    word.putalpha(ink)
    img.paste(word, (0, 0), ink.point(lambda v: 255 if v else 0))  # 잎과 글자는 겹치지 않으므로 섞지 않고 옮김

    clear = img.getchannel("A").point(lambda v: 0 if v else 255)
    img.paste(BG + (0,), (0, 0, size, size), clear)
    return img


def count(img):
    """그림의 가장자리에서 어긋난 화소를 셈. {이름: (어긋난 수, 본 수)}"""
    img = img.convert("RGBA")
    size = img.width
    split = round(size * (TEXT_TOP - 20) / 480)  # 이 위는 잎, 아래는 글자
    px = img.load()
    leaf, text, clear = [], [], []
    for y in range(size):
        for x in range(size):
            p = px[x, y]
            (clear if p[3] == 0 else leaf if y < split else text).append(p)
    # 잎빛의 범위: 불투명한 잎 화소의 빛깔에서 채널마다 양 끝 0.5%씩 뺀 것
    solid = [sorted(p[i] for p in leaf if p[3] == 255) for i in range(3)]
    cut = [len(c) // 200 for c in solid]
    span = [(c[n], c[-1 - n]) if c else (0, -1) for c, n in zip(solid, cut)]
    edge = [p for p in leaf if p[3] < 255]
    return {
        "글자 화소가 먹빛에서 1 넘게 벗어남": (sum(any(abs(p[i] - INK[i]) > 1 for i in range(3)) for p in text), len(text)),
        "잎의 반투명 화소가 잎빛의 범위를 벗어남": (sum(any(not span[i][0] <= p[i] <= span[i][1] for i in range(3)) for p in edge), len(edge)),
        "투명한 화소가 바탕빛이 아님": (sum(p[:3] != BG for p in clear), len(clear)),
    }


def check():
    """저장된 그림 셋을 다시 읽어 봄. 어긋난 화소가 하나라도 있거나 볼 것이 없으면 거짓"""
    good = True
    for path, size in OUTS:
        img = Image.open(path)
        if img.mode != "RGBA" or img.size != (size, size):
            print("걸림:", os.path.basename(path), img.mode, img.size)
            good = False
            continue
        for name, (bad, seen) in count(img).items():
            ok = bad == 0 and seen > 0
            good = good and ok
            print("맞음:" if ok else "걸림:", os.path.basename(path), name, "%d / %d" % (bad, seen))
    return good


def main():
    if "--check" not in sys.argv[1:]:
        for need in (FONT, ICON):
            if not os.path.exists(need):
                sys.exit("파일이 없음: " + need)
        leaf = leaf_art()
        for path, size in OUTS:
            os.makedirs(os.path.dirname(path), exist_ok=True)
            draw(size, leaf).save(path, optimize=True)
            print("만듦:", os.path.relpath(path, os.path.dirname(ROOT)), size)
    if not check():
        sys.exit("그림의 가장자리 검사에 걸림")


if __name__ == "__main__":
    main()
