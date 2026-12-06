"""시안표와 빛깔표 그림을 만든다(보여 주기용). 물건을 만드는 데는 필요 없다.
python3 의 Pillow 가 있어야 한다. 한글 글꼴은 macOS 의 Apple SD 산돌고딕 Neo 를 쓰고, 없으면 FONT 환경 변수의 글꼴을 쓴다.

  python3 game/demo/tools/blender/sheet.py props <시안 그림 폴더> <남길 파일.png> [구역] [제목]     build_props.py --render 로 그린 그림을 한 장에 늘어놓는다
  python3 game/demo/tools/blender/sheet.py palette <남길 파일.png>                    네 구역의 빛깔표
  python3 game/demo/tools/blender/sheet.py compare <남길 파일.png> <제목> <그림 1> <이름 1> <그림 2> <이름 2> ...   같은 자리의 그림을 나란히
"""
import json, os, sys
from PIL import Image, ImageDraw, ImageFont

HERE = os.path.dirname(os.path.abspath(__file__))
GAME = os.path.dirname(os.path.dirname(os.path.dirname(HERE)))
PROPS = os.path.join(os.path.dirname(GAME), 'godot', 'assets', 'props')
sys.path.insert(0, HERE)
FONT = os.environ.get('FONT') or '/System/Library/Fonts/AppleSDGothicNeo.ttc'
PAPER, INK, INK2 = (233, 222, 203), (44, 40, 35), (110, 98, 82)


def font(size, bold=False):
    try:
        return ImageFont.truetype(FONT, size, index=6 if bold else 2)
    except Exception:
        return ImageFont.truetype(FONT, size)


def props_sheet(src, out, zone='field', cols=5, cell=420, title=None):
    man = json.load(open(os.path.join(PROPS, zone, 'manifest.json'), encoding='utf-8'))['props']
    rows = (len(man) + cols - 1) // cols
    W, H = cols * cell, rows * (cell + 70) + 90
    im = Image.new('RGB', (W, H), PAPER)
    d = ImageDraw.Draw(im)
    d.text((28, 24), title or '겨울 들녘 물건', font=font(36, True), fill=INK)
    d.text((W - 28, 34), '블렌더, 무광, 꼭짓점 빛깔만. 크기는 실제 미터', font=font(22), fill=INK2, anchor='ra')
    for i, m in enumerate(man):
        x, y = (i % cols) * cell, 90 + (i // cols) * (cell + 70)
        p = Image.open(os.path.join(src, m['id'] + '.png')).convert('RGB').resize((cell, cell), Image.LANCZOS)
        im.paste(p, (x, y))
        s = m['size']
        d.text((x + 16, y + cell + 6), m['name'], font=font(26, True), fill=INK)
        d.text((x + 16, y + cell + 40), '%.1f x %.1f x %.1f m   세모 %d' % (s[0], s[1], s[2], m['tris']), font=font(19), fill=INK2)
    im.save(out)


def palette_sheet(out):
    from palette import ZONES as ALL
    ZONES = {z: ALL[z] for z in ('field', 'stream', 'forest', 'coast')}
    names = {'field': '겨울 들녘', 'stream': '봄 냇가', 'forest': '여름 숲', 'coast': '가을 바닷가'}
    keys = [('땅', ['ground', 'ground_dark', 'ground_light']), ('물건', None), ('하늘과 빛', ['sky_top', 'sky_low', 'sun_day', 'sun_dusk', 'fog_day', 'fog_dusk', 'shade']), ('먼 산', ['far1', 'far2', 'far3'])]
    sw, gap = 58, 6
    W = max(210 + sum(len(ks or [k for k in P if k not in set(x for _, y in keys if y for x in y)]) * (sw + gap) + 34 for _, ks in keys) for P in ZONES.values()) + 20
    im = Image.new('RGB', (W, 120 + 4 * 190), PAPER)
    d = ImageDraw.Draw(im)
    d.text((28, 24), '네 구역의 빛깔표', font=font(36, True), fill=INK)
    for zi, (z, P) in enumerate(ZONES.items()):
        y0 = 100 + zi * 190
        d.text((28, y0 + 52), names[z], font=font(28, True), fill=INK)
        x = 210
        used = set(k for _, ks in keys if ks for k in ks)
        for label, ks in keys:
            ks = ks or [k for k in P if k not in used]
            ks = [k for k in ks if k in P]
            d.text((x, y0), label, font=font(19), fill=INK2)
            for j, k in enumerate(ks):
                c = tuple(int(P[k][i:i + 2], 16) for i in (1, 3, 5))
                xx = x + j * (sw + gap)
                d.rounded_rectangle((xx, y0 + 30, xx + sw, y0 + 30 + sw), 8, fill=c)
                d.text((xx + sw / 2, y0 + 96), k.replace('_', ' '), font=font(12), fill=INK2, anchor='ma')
                d.text((xx + sw / 2, y0 + 114), P[k].upper(), font=font(12), fill=INK2, anchor='ma')
            x += len(ks) * (sw + gap) + 34
    im.save(out)


def compare(out, title, pairs, w=760):
    ims = [(Image.open(p).convert('RGB'), n) for p, n in pairs]
    h = int(ims[0][0].height * w / ims[0][0].width)
    W, H = w * len(ims) + 12 * (len(ims) + 1), h + 110
    im = Image.new('RGB', (W, H), PAPER)
    d = ImageDraw.Draw(im)
    d.text((14, 16), title, font=font(30, True), fill=INK)
    for i, (p, n) in enumerate(ims):
        x = 12 + i * (w + 12)
        im.paste(p.resize((w, h), Image.LANCZOS), (x, 70))
        d.text((x + 4, 70 + h + 6), n, font=font(22), fill=INK2)
    im.save(out)


if __name__ == '__main__':
    a = sys.argv[1:]
    if not a:
        sys.exit(__doc__)
    if a[0] == 'props':          # props <그림 폴더> <남길 파일> [구역] [제목]
        props_sheet(a[1], a[2], zone=a[3] if len(a) > 3 else 'field', title=a[4] if len(a) > 4 else None)
    elif a[0] == 'palette':
        palette_sheet(a[1])
    elif a[0] == 'compare':
        compare(a[1], a[2], list(zip(a[3::2], a[4::2])))
