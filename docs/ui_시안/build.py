"""UI 시안 묶기: src/ 의 틀과 방향마다의 CSS, 바탕/ 의 그림을 합쳐 방향마다 한 파일짜리 HTML 을 만든다.

    python3 docs/ui_시안/build.py      (Pillow 가 있어야 함: pip install pillow)

바탕 그림은 HTML 안에 넣는다. 글꼴만 밖(Google Fonts, jsDelivr)에서 부른다.
"""
import base64, io, os, re
from PIL import Image

HERE = os.path.dirname(os.path.abspath(__file__))
SRC = os.path.join(HERE, 'src')
BG = os.path.join(HERE, '바탕')


def read(p):
    with open(os.path.join(SRC, p), encoding='utf-8') as f:
        return f.read()


def jpeg_uri(name, size=None, q=84):
    im = Image.open(os.path.join(BG, name)).convert('RGB')
    if size:
        im = im.resize(size)
    b = io.BytesIO()
    im.save(b, 'JPEG', quality=q, optimize=True)
    return 'data:image/jpeg;base64,' + base64.b64encode(b.getvalue()).decode()


def lum(h):
    h = h.lstrip('#')
    c = [int(h[i:i + 2], 16) / 255 for i in (0, 2, 4)]
    c = [x / 12.92 if x <= .03928 else ((x + .055) / 1.055) ** 2.4 for x in c]
    return .2126 * c[0] + .7152 * c[1] + .0722 * c[2]


def ratio(a, b):
    la, lb = sorted([lum(a), lum(b)], reverse=True)
    return (la + .05) / (lb + .05)


def gf(*fams):
    q = '&'.join('family=' + f for f in fams)
    return '<link rel="preconnect" href="https://fonts.googleapis.com"><link rel="preconnect" href="https://fonts.gstatic.com" crossorigin>' \
           '<link rel="stylesheet" href="https://fonts.googleapis.com/css2?' + q + '&display=swap">'


PRETENDARD = '<link rel="stylesheet" href="https://cdn.jsdelivr.net/gh/orioncactus/pretendard@v1.3.9/dist/web/static/pretendard.min.css">'

DIRS = {
    'A': dict(
        file='A_관찰수첩.html', title='관찰 수첩',
        line='지킴이가 들고 다니는 관찰 수첩. 종이와 먹 글씨, 인주 도장. 바라보고 적는 게임이라는 것을 화면이 먼저 말함.',
        fonts=gf('Gowun+Batang:wght@400;700', 'Gowun+Dodum', 'Nanum+Pen+Script'),
        fontrows=[('Gowun Batang', '제목, 이웃 이름, 장면 글', 'var(--font-title)', '두루미가 깃들었어요'),
                  ('Gowun Dodum', '본문, 단추, 숫자', 'var(--font-body)', '물이 더 있으면 좋아요. 한 칸에 돈 3.'),
                  ('Nanum Pen Script', '날짜와 여백 메모만. 20px 넘게', 'var(--font-note)', '1해째 6일째')],
        colors=[('--paper', '#f7f1e3', '틀 바탕 (종이)'), ('--paper-2', '#ede3cc', '안쪽 칸, 보조 단추'), ('--ink', '#2c2823', '글 (먹)'),
                ('--ink-2', '#574e41', '보조 글'), ('--line', '#c9b994', '테두리, 점선'), ('--accent', '#3b6a4b', '주 단추, 고른 것'),
                ('--stamp', '#a23f29', '도장, 지금 와 있음, 손님')],
        zones=[('--zone-field', '#46678a', '겨울 들녘'), ('--zone-stream', '#2c7670', '봄 냇가'), ('--zone-forest', '#477131', '여름 숲'), ('--zone-coast', '#a45a26', '가을 바닷가')],
        frame='모서리 5px. 1px 테두리와 짧고 단단한 그림자. 종이 결은 SVG 잡음 필터를 CSS 안에 넣어 그림 파일 없이 냄. AI 패널과 도감 사진에 종이 테이프, 근거는 살짝 기운 도장.',
        icon='가는 펜 선(1.6px), 끝과 꺾임이 둥금. 속을 채우지 않음.',
        motion='짧고 조용함(0.18초). 단추는 1px 떠오름. 도감에 적힐 때 도장이 한 번 눌렸다 놓임. 창은 종이가 넘어가듯 옆으로 살짝 밀려 들어옴.',
        pairs=[('#2c2823', '#f7f1e3', '글과 종이'), ('#574e41', '#f7f1e3', '보조 글과 종이'), ('#fffdf6', '#3b6a4b', '주 단추'), ('#a23f29', '#f7f1e3', '도장'),
               ('#5a430e', '#f2e0a6', '보통'), ('#2a5032', '#cfe1c4', '높음'), ('#3f4a5a', '#f7f1e3', '아직 모름')]),
    'B': dict(
        file='B_들머리팻말.html', title='들머리 팻말',
        line='보호구역 들머리의 나무 팻말과 한지. 게임 속 팻말, 솟대, 초가와 같은 재료로 틀을 짬.',
        fonts=gf('Song+Myung', 'Nanum+Gothic:wght@400;700;800'),
        fontrows=[('Song Myung', '제목, 구역 이름, 이웃 이름', 'var(--font-title)', '두루미가 깃들었어요'),
                  ('Nanum Gothic', '본문, 단추, 숫자', 'var(--font-body)', '물이 더 있으면 좋아요. 한 칸에 돈 3.')],
        colors=[('--paper', '#f3ead6', '틀 바탕 (한지)'), ('--paper-2', '#e7dbbf', '안쪽 칸'), ('--wood', '#6e4b2e', '나무 테, 위 띠'),
                ('--ink', '#2a221a', '글'), ('--ink-2', '#5a4a38', '보조 글'), ('--accent', '#2c5270', '주 단추 (쪽빛)'), ('--stamp', '#9b3a2a', '도장, 지금 와 있음')],
        zones=[('--zone-field', '#4f7196', '겨울 들녘'), ('--zone-stream', '#2f7d72', '봄 냇가'), ('--zone-forest', '#4f7a2e', '여름 숲'), ('--zone-coast', '#b4692c', '가을 바닷가')],
        frame='모서리 8px. 나무결 그러데이션의 두꺼운 테(5px)와 네 귀퉁이의 못. 위 띠와 도구는 나무판, 글이 많은 창은 한지. 그림자가 깊음.',
        icon='나무에 새긴 듯 굵은 선(2.2px), 꺾임이 각짐.',
        motion='무게가 있음(0.28초). 팻말이 줄에 매달린 듯 한 번 흔들리고 멈춤. 창은 아래에서 올라옴.',
        pairs=[('#2a221a', '#f3ead6', '글과 한지'), ('#5a4a38', '#f3ead6', '보조 글과 한지'), ('#fbf3e2', '#6e4b2e', '나무판 위 글'), ('#ffffff', '#2c5270', '주 단추'),
               ('#9b3a2a', '#f3ead6', '도장'), ('#5a430e', '#efdca0', '보통'), ('#244a2c', '#cde0c0', '높음')]),
    'C': dict(
        file='C_포근한조약돌.html', title='포근한 조약돌',
        line='물가의 조약돌처럼 둥글고 두툼한 틀과 계절 색. 손에 잡힐 듯한 힐링 게임의 결.',
        fonts=gf('Jua') + PRETENDARD,
        fontrows=[('Jua', '제목, 이웃 이름, 단추의 큰 글', 'var(--font-title)', '두루미가 깃들었어요'),
                  ('Pretendard', '본문, 숫자', 'var(--font-body)', '물이 더 있으면 좋아요. 한 칸에 돈 3.')],
        colors=[('--paper', '#fffaf0', '틀 바탕 (크림)'), ('--paper-2', '#f2eadb', '안쪽 칸'), ('--ink', '#253229', '글'),
                ('--ink-2', '#4c5a50', '보조 글'), ('--line', '#e0d5c1', '테두리'), ('--accent', '#2f6e58', '주 단추'), ('--stamp', '#b34a26', '도장, 지금 와 있음')],
        zones=[('--zone-field', '#3f6f9e', '겨울 들녘'), ('--zone-stream', '#2a8a7b', '봄 냇가'), ('--zone-forest', '#4b8a33', '여름 숲'), ('--zone-coast', '#cc6f2f', '가을 바닷가')],
        frame='모서리 20px. 테두리 없이 불투명한 크림 바탕. 아래쪽 4px 두께 그림자로 눌러질 듯한 단추. 구역 색이 위 띠와 탭을 넓게 칠함.',
        icon='굵은 선(2.4px)을 둥근 바탕 안에 넣은 배지 꼴.',
        motion='통통 튐(0.22초, 살짝 넘쳤다 돌아옴). 단추는 눌리면 2px 가라앉음. 알림은 말풍선처럼 퐁 하고 나타남.',
        pairs=[('#253229', '#fffaf0', '글과 크림'), ('#4c5a50', '#fffaf0', '보조 글과 크림'), ('#ffffff', '#2f6e58', '주 단추'), ('#ffffff', '#3f6f9e', '구역 띠 위 글'),
               ('#b34a26', '#fffaf0', '도장'), ('#5a430e', '#f6e3a4', '보통'), ('#24502e', '#d2e8c6', '높음')]),
}

ICONS = ['i-book', 'i-map', 'i-coin', 'i-sun', 'i-moon', 'i-walk', 'i-hex', 'i-sprout', 'i-flower', 'i-eye', 'i-bird', 'i-pen', 'i-snow', 'i-drop', 'i-leaf', 'i-wave', 'i-track', 'i-nest', 'i-feather']


STG = {'visit': ('i-track', '들름'), 'stay': ('i-nest', '머묾'), 'settle': ('i-feather', '깃듦')}
STATE = {'rec': '적었어요', 'due': '다다랐어요. 바라보면 적혀요', 'off': '아직이에요'}


def stg(m):
    # {{stg:단계:상태[:sm]}} 를 세 단계 표시 하나로 바꾼다. 단계 visit, stay, settle. 상태 rec(적음), due(다다랐지만 안 적음), off(아직)
    k, st, sm = m.group(1), m.group(2), m.group(3)
    icon, name = STG[k]
    cls = {'rec': 'done', 'due': 'due', 'off': 'off'}[st]      # 'rec' 는 도감 기록 칸의 클래스와 겹쳐서 done 으로 씀
    return '<i class="stg %s %s%s" title="%s: %s"><svg class="ic"><use href="#%s"/></svg></i>' % (k, cls, ' sm' if sm else '', name, STATE[st], icon)


def sheet(d):
    sw = ''.join('<div class="swc"><i style="background:%s"></i><b>%s</b>%s<br>%s</div>' % (h, h, v, r) for v, h, r in d['colors'])
    zw = ''.join('<div class="swc"><i style="background:%s"></i><b>%s</b>%s<br>%s</div>' % (h, h, v, r) for v, h, r in d['zones'])
    fr = ''.join('<div class="fontrow"><span class="sample" style="font-family:%s">%s</span><small>%s · %s · OFL(무료, 상업 이용 가능)</small></div>' % (css, s, n, use) for n, use, css, s in d['fontrows'])
    ic = ''.join('<svg class="ic"><use href="#%s"/></svg>' % i for i in ICONS)
    ct = ''.join('<tr><td>%s</td><td>%.1f : 1</td><td>%s</td></tr>' % (n, ratio(a, b), '본문 통과' if ratio(a, b) >= 4.5 else ('큰 글만' if ratio(a, b) >= 3 else '부족')) for a, b, n in d['pairs'])
    return ('<div class="sheet panel"><h1>%s</h1><p class="lead">%s</p><div class="sheet-grid">'
            '<div><h5>색</h5><div class="sws">%s</div></div>'
            '<div><h5>구역별 강조</h5><div class="sws">%s</div><h5 style="margin-top:14px">대비 (WCAG)</h5><table class="contrast">%s</table></div>'
            '<div><h5>글꼴</h5>%s</div>'
            '<div><h5>틀</h5><p>%s</p></div><div><h5>아이콘</h5><div class="icrow">%s</div><p style="margin-top:8px">%s</p></div><div><h5>움직임</h5><p>%s</p></div>'
            '</div></div>') % (d['title'], d['line'], sw, zw, ct, fr, d['frame'], ic, d['icon'], d['motion'])


def main():
    tpl, base, icons = read('markup.html'), read('base.css'), read('icons.svg')
    tpl = re.sub(r'\{\{stg:(\w+):(\w+)(?::(\w+))?\}\}', stg, tpl)
    icons = re.sub(r'<!--.*?-->', '', icons, flags=re.S)
    bg_tend, bg_walk = jpeg_uri('field_tend.jpg'), jpeg_uri('field_walk.jpg')
    crane = jpeg_uri('crane_cover.jpg', q=82)
    for k, d in DIRS.items():
        css_path = os.path.join(SRC, k + '.css')
        if not os.path.exists(css_path):
            continue
        html = tpl
        for a, b in [('{{TITLE}}', d['title']), ('{{FONTS}}', d['fonts']), ('{{BASE_CSS}}', base), ('{{CSS}}', read(k + '.css')),
                     ('{{ICONS}}', icons), ('{{SHEET}}', sheet(d)), ('{{BG_TEND}}', bg_tend), ('{{BG_WALK}}', bg_walk), ('{{CRANE}}', crane)]:
            html = html.replace(a, b)
        with open(os.path.join(HERE, d['file']), 'w', encoding='utf-8') as f:
            f.write(html)
        print(d['file'], len(html) // 1024, 'KB')
        for a, b, n in d['pairs']:
            r = ratio(a, b)
            if r < 4.5:
                print('  대비 낮음:', n, round(r, 2))


if __name__ == '__main__':
    main()
