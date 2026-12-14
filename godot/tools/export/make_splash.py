#!/usr/bin/env python3
"""깃들의 시작 그림(고도 boot splash와 아이폰 launch screen)을 만듦. 새 그림을 내려받지 않고, 저장소에 이미 있는
앱 아이콘(godot/assets/icon/app_icon_1024.png의 잎)과 제목 글꼴(godot/assets/fonts/GowunBatang-Bold.ttf, OFL)만 씀.

  python3 -I godot/tools/export/make_splash.py            (저장소 맨 위에서. Pillow가 있어야 함)

만드는 것(바탕은 투명. 바탕색은 project.godot와 export_presets.cfg가 아이콘의 아이보리 #FCF5EB로 따로 줌)
  godot/assets/splash/gitdeul_splash.png        480x480  고도 boot splash(3배 화면 기준 160pt)
  godot/tools/export/launch/launch_logo@2x.png  320x320  아이폰 launch screen 2배
  godot/tools/export/launch/launch_logo@3x.png  480x480  아이폰 launch screen 3배
같은 그림을 크기만 달리해 그리므로 켜는 순간(launch screen)과 고도가 뜨는 순간(boot splash)이 겹쳐 보임.

잎은 아이콘의 바탕(아이보리)을 걷어 내고 투명 그림으로 옮김. 바탕빛이 아이콘의 모서리 빛깔과 같아 이음매가 없음.
"""
import os
import sys

from PIL import Image, ImageChops, ImageDraw, ImageFont

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))  # godot/
FONT = os.path.join(ROOT, "assets", "fonts", "GowunBatang-Bold.ttf")
ICON = os.path.join(ROOT, "assets", "icon", "app_icon_1024.png")
OUT_BOOT = os.path.join(ROOT, "assets", "splash", "gitdeul_splash.png")
OUT_2X = os.path.join(ROOT, "tools", "export", "launch", "launch_logo@2x.png")
OUT_3X = os.path.join(ROOT, "tools", "export", "launch", "launch_logo@3x.png")

BG = (252, 245, 235)   # #FCF5EB 아이콘의 네 모서리 빛깔(바탕색으로 project.godot, export_presets.cfg에도 같은 값)
INK = (44, 40, 35)     # 2c2823
LEAF_W = 228           # 480 그림에서 잎의 너비(픽셀). 옛 아이콘 판의 너비와 같음
LEAF_CY = 170          # 480 그림에서 잎의 가운데 높이. 옛 잎이 있던 자리에서 글자와의 사이가 벌어지지 않게 조금 내림
TEXT_TOP = 322         # 제목 글자의 윗줄
# 바탕과의 빛깔 차이가 LO 아래면 완전히 투명, HI 위면 완전히 불투명(사이는 부드럽게)
LO, HI = 6, 40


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


def draw(size, leaf):
    """size x size 투명 그림. 480을 기준으로 그리고 size에 맞춰 줄임(글자 가장자리를 부드럽게 4배로 그림)"""
    k = 4
    big = size * k
    unit = big / 480.0
    img = Image.new("RGBA", (big, big), (0, 0, 0, 0))

    w = round(LEAF_W * unit)
    h = round(leaf.height * w / leaf.width)
    scaled = leaf.resize((w, h), Image.LANCZOS)
    img.alpha_composite(scaled, (round((big - w) / 2), round(LEAF_CY * unit - h / 2)))

    d = ImageDraw.Draw(img)
    font = ImageFont.truetype(FONT, int(104 * unit))
    text = "깃들"
    box = d.textbbox((0, 0), text, font=font)
    tw = box[2] - box[0]
    d.text(((big - tw) / 2 - box[0], TEXT_TOP * unit - box[1]), text, font=font, fill=INK + (255,))
    return img.resize((size, size), Image.LANCZOS)


def main():
    for need in (FONT, ICON):
        if not os.path.exists(need):
            sys.exit("파일이 없음: " + need)
    leaf = leaf_art()
    for path, size in ((OUT_BOOT, 480), (OUT_2X, 320), (OUT_3X, 480)):
        os.makedirs(os.path.dirname(path), exist_ok=True)
        draw(size, leaf).save(path, optimize=True)
        print("만듦:", os.path.relpath(path, os.path.dirname(ROOT)), size)


if __name__ == "__main__":
    main()
