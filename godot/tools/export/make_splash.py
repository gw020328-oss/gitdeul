#!/usr/bin/env python3
"""깃들의 시작 그림(고도 boot splash와 아이폰 launch screen)을 만듦. 새 그림을 내려받지 않고, 저장소에 이미 있는
앱 아이콘(godot/icon.svg의 잎과 점)과 제목 글꼴(godot/assets/fonts/GowunBatang-Bold.ttf, OFL)만 씀.

  python3 -I godot/tools/export/make_splash.py            (저장소 맨 위에서. Pillow가 있어야 함)

만드는 것(바탕은 투명. 바탕색은 project.godot와 export_presets.cfg가 따로 줌)
  godot/assets/splash/gitdeul_splash.png        480x480  고도 boot splash(3배 화면 기준 160pt)
  godot/tools/export/launch/launch_logo@2x.png  320x320  아이폰 launch screen 2배
  godot/tools/export/launch/launch_logo@3x.png  480x480  아이폰 launch screen 3배
같은 그림을 크기만 달리해 그리므로 켜는 순간(launch screen)과 고도가 뜨는 순간(boot splash)이 겹쳐 보임.
"""
import os
import re
import sys

from PIL import Image, ImageDraw, ImageFont

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))  # godot/
FONT = os.path.join(ROOT, "assets", "fonts", "GowunBatang-Bold.ttf")
OUT_BOOT = os.path.join(ROOT, "assets", "splash", "gitdeul_splash.png")
OUT_2X = os.path.join(ROOT, "tools", "export", "launch", "launch_logo@2x.png")
OUT_3X = os.path.join(ROOT, "tools", "export", "launch", "launch_logo@3x.png")

# 아이콘(icon.svg)의 빛깔과 모양
CREAM = (247, 241, 227)   # 노트 종이빛 f7f1e3(시작 창 카드와 같음. 바탕색으로 project.godot에도 같은 값)
TILE = (241, 216, 192)    # f1d8c0 아이콘의 둥근 네모 판
LEAF = (63, 107, 90)      # 3f6b5a
DOT = (196, 73, 58)       # c4493a
INK = (44, 40, 35)        # 2c2823
LEAF_PATH = "M28 92c18-4 34-18 44-36 6-11 14-20 28-24-4 14-10 24-20 32-14 12-30 22-52 28z"
VEIN_PATH = "M40 88c14-10 26-22 36-38"
DOT_C = (96, 34, 5)


def cubic(p0, p1, p2, p3, n=24):
    out = []
    for i in range(1, n + 1):
        t = i / n
        u = 1 - t
        out.append((
            u ** 3 * p0[0] + 3 * u * u * t * p1[0] + 3 * u * t * t * p2[0] + t ** 3 * p3[0],
            u ** 3 * p0[1] + 3 * u * u * t * p1[1] + 3 * u * t * t * p2[1] + t ** 3 * p3[1],
        ))
    return out


def flatten(path):
    """M, 상대 c, z만 읽음(icon.svg가 쓰는 것). 점 목록을 돌려줌"""
    toks = re.findall(r"[MmCcZz]|-?\d+\.?\d*", path)
    pts = []
    i = 0
    cmd = None
    cur = (0.0, 0.0)
    while i < len(toks):
        if re.match(r"[A-Za-z]", toks[i]):
            cmd = toks[i]
            i += 1
            if cmd in "Zz":
                continue
        if cmd == "M":
            cur = (float(toks[i]), float(toks[i + 1]))
            pts.append(cur)
            i += 2
            cmd = "L"
        elif cmd == "c":
            v = [float(x) for x in toks[i:i + 6]]
            p1 = (cur[0] + v[0], cur[1] + v[1])
            p2 = (cur[0] + v[2], cur[1] + v[3])
            p3 = (cur[0] + v[4], cur[1] + v[5])
            pts += cubic(cur, p1, p2, p3)
            cur = p3
            i += 6
        else:
            raise SystemExit("읽지 못하는 경로 명령: %s" % cmd)
    return pts


def draw(size):
    """size x size 투명 그림. 480을 기준으로 그리고 size에 맞춰 줄임(4배로 그려 가장자리를 부드럽게)"""
    k = 4
    big = size * k
    unit = big / 480.0
    img = Image.new("RGBA", (big, big), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)

    # 앱 아이콘(icon.svg)을 그대로 그림: 둥근 네모 판(4,4,120,120, 모서리 28) 위에 잎, 잎맥, 점
    s = 1.9 * unit                      # icon.svg의 1이 480 기준 1.9픽셀
    ox = (big - 128 * s) / 2            # 128x128 그림을 가운데에 놓음
    oy = 22 * unit

    def tr(p):
        return (ox + p[0] * s, oy + p[1] * s)

    d.rounded_rectangle([tr((4, 4)), tr((124, 124))], radius=28 * s, fill=TILE + (255,))
    d.polygon([tr(p) for p in flatten(LEAF_PATH)], fill=LEAF + (255,))
    vein = [tr(p) for p in flatten(VEIN_PATH)]
    w = int(3 * s)
    d.line(vein, fill=TILE + (255,), width=w, joint="curve")
    for p in (vein[0], vein[-1]):
        d.ellipse([p[0] - w / 2, p[1] - w / 2, p[0] + w / 2, p[1] + w / 2], fill=TILE + (255,))
    cx, cy = tr((DOT_C[0], DOT_C[1]))
    r = DOT_C[2] * s
    d.ellipse([cx - r, cy - r, cx + r, cy + r], fill=DOT + (255,))

    # 제목 글자
    font = ImageFont.truetype(FONT, int(104 * unit))
    text = "깃들"
    box = d.textbbox((0, 0), text, font=font)
    tw, th = box[2] - box[0], box[3] - box[1]
    tx = (big - tw) / 2 - box[0]
    ty = 322 * unit - box[1]
    d.text((tx, ty), text, font=font, fill=INK + (255,))
    return img.resize((size, size), Image.LANCZOS)


def main():
    if not os.path.exists(FONT):
        sys.exit("글꼴이 없음: " + FONT)
    for path, size in ((OUT_BOOT, 480), (OUT_2X, 320), (OUT_3X, 480)):
        os.makedirs(os.path.dirname(path), exist_ok=True)
        draw(size).save(path, optimize=True)
        print("만듦:", os.path.relpath(path, os.path.dirname(ROOT)), size)


if __name__ == "__main__":
    main()
