#!/usr/bin/env python3
"""스토어 화면 그림 위쪽에 짧은 설명 글을 얹음(GD-46). 원본은 읽기만 하고 새 폴더에 씀. 창을 띄우지 않음. PIL이 있어야 함.

  python3 godot/tools/shots/store_caption.py <화면_그림 폴더> <나올 폴더>

두 폴더 아래의 2868x1320, 2622x1206에서 같은 이름의 png를 읽고 씀.
바탕은 게임 창의 종이 빛깔(ui/theme/notebook_theme.gd의 paper)에 옅은 얼룩과 섬유 결. 글 둘레에 따로 상자를 두지 않음.
씨앗을 정해 두어 몇 번을 돌려도 같은 그림이 나옴.
"""
import random
import sys
from pathlib import Path

from PIL import Image, ImageChops, ImageDraw, ImageFilter, ImageFont

FONT = Path(__file__).resolve().parents[2] / "assets/fonts/GowunBatang-Bold.ttf"  # 게임 창의 제목 글꼴
SIZES = [(2868, 1320), (2622, 1206)]
CAPTIONS = {
    "1_겨울들녘_가꾸기": "이웃을 위한 땅을 가꿔요",
    "2_겨울들녘_걷기_두루미": "나만의 보호구역을 걸어요",
    "3_도감": "찾아온 이웃을 기록해요",
    "4_지도": "네 계절, 네 구역을 열어요",
    "5_봄냇가_걷기_원앙": "봄 냇가에는 원앙이 깃들어요",
}
PAPER = (0xF7, 0xF1, 0xE3)
INK = (0x3F, 0x35, 0x2A)     # 게임의 ink와 ink_2 사이의 짙은 갈색
SHADOW = (0x57, 0x4E, 0x41)  # ink_2
BAND = 0.135    # 글이 놓이는 위쪽 띠(높이에 대한 몫)
BOTTOM = 0.035  # 아래 여백
TEXT = 0.064    # 글자 크기
SS = 3          # 모서리를 매끈하게 하려고 크게 그려 줄이는 배수


def paper(size):
    """종이: 큰 얼룩, 잔 알갱이, 짧은 섬유"""
    w, h = size
    rnd = random.Random(46)
    im = Image.new("RGB", size, PAPER)
    for step, amp in ((190, 7), (4, 5)):
        cw, ch = w // step + 2, h // step + 2
        n = Image.frombytes("L", (cw, ch), rnd.randbytes(cw * ch)).resize(size, Image.BICUBIC)
        n = n.point([round(i / 255 * amp) for i in range(256)])
        im = ImageChops.subtract(im, Image.merge("RGB", (n, n, n)))
    fib = Image.new("L", size, 0)
    d = ImageDraw.Draw(fib)
    for _ in range(w * h // 9000):
        x, y, t = rnd.uniform(0, w), rnd.uniform(0, h), rnd.uniform(-0.5, 0.5)
        ln = rnd.uniform(0.008, 0.026) * h
        d.line([(x, y), (x + ln * 0.5, y + ln * t * 0.4), (x + ln, y + ln * t)], fill=rnd.randint(10, 34), width=2)
    im.paste((0xC9, 0xB9, 0x94), mask=fib.filter(ImageFilter.GaussianBlur(0.8)))
    return im


def compose(src, text):
    w, h = src.size
    out = paper(src.size)
    ph = round(h * (1 - BAND - BOTTOM))
    pw = round(ph * w / h)
    x, y = (w - pw) // 2, round(h * BAND)
    big = Image.new("L", (pw * SS, ph * SS), 0)
    ImageDraw.Draw(big).rounded_rectangle((0, 0, pw * SS - 1, ph * SS - 1), round(h * 0.018) * SS, fill=255)
    mask = big.resize((pw, ph), Image.LANCZOS)
    sh = Image.new("L", src.size, 0)
    sh.paste(mask.point(lambda v: v * 80 // 255), (x, y + round(h * 0.005)))
    out.paste(SHADOW, mask=sh.filter(ImageFilter.GaussianBlur(h * 0.008)))
    out.paste(src.resize((pw, ph), Image.LANCZOS), (x, y), mask)
    font = ImageFont.truetype(str(FONT), round(h * TEXT))
    d = ImageDraw.Draw(out)
    l, t, r, b = d.textbbox((0, 0), text, font=font)
    assert r - l < pw and b - t < y, "글이 띠를 넘침: " + text
    d.text(((w - (r - l)) / 2 - l, (y - (b - t)) / 2 - t + h * 0.004), text, font=font, fill=INK)
    return out


def check_glyphs():
    """글꼴 파일은 쓰는 글자만 남긴 것이라, 없는 글자가 있으면 네모로 찍힘. 없는 글자의 그림과 견줌"""
    f = ImageFont.truetype(str(FONT), 64)
    none = bytes(f.getmask("\U0010fffd"))
    bad = sorted({c for s in CAPTIONS.values() for c in s if c != " " and bytes(f.getmask(c)) in (none, b"")})
    if bad:
        sys.exit("글꼴에 없는 글자: " + "".join(bad))


def main():
    if len(sys.argv) != 3:
        sys.exit(__doc__)
    src, dst = Path(sys.argv[1]).expanduser().resolve(), Path(sys.argv[2]).expanduser().resolve()
    if src == dst:
        sys.exit("원본 폴더에는 쓰지 않음")
    check_glyphs()
    for size in SIZES:
        sub = "%dx%d" % size
        (dst / sub).mkdir(parents=True, exist_ok=True)
        for name, text in CAPTIONS.items():
            im = Image.open(src / sub / (name + ".png")).convert("RGB")
            if im.size != size:
                sys.exit("원본의 크기가 다름: %s/%s %s" % (sub, name, im.size))
            path = dst / sub / (name + ".png")
            compose(im, text).save(path, optimize=True)
            c = Image.open(path)
            print(sub, name, c.format, c.mode, c.size, "%.1fMB" % (path.stat().st_size / 1e6))
            if c.size != size or c.mode != "RGB" or "transparency" in c.info:
                sys.exit("크기나 알파가 틀림: %s" % path)


if __name__ == "__main__":
    main()
