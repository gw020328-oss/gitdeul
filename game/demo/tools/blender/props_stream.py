"""봄 냇가의 물건

물건마다 함수 하나. 모두 실제 크기(미터), 발밑 가운데가 원점, 앞은 블렌더의 -Y(고도의 +Z).
빛깔은 palette.STREAM 에서만 고른다. 폰의 걷는 화면 예산(세모 30만)을 생각해 들녘 물건과 같은 수준으로 가볍게 한다.
냇가 디자인(배포_대기/GD40_냇가_화면/모습_먼저/)의 버드나무, 둥근 돌, 덤불, 자갈 여울, 벚나무를 따랐다.
PROPS 의 차례가 시안표의 차례다. (id, 함수, 한국어 이름, 어디에 쓰는지)
"""
import math
from mathutils import Vector
from kit import Prop
from palette import STREAM as P


def willow():
    """버드나무. 강둑과 물가 숲 칸의 주인공. 굵은 줄기에서 가지가 갈라지고, 늘어진 잎 덩이가 길게 처진다. 키 6.0m."""
    p = Prop('willow', seed=401, ao=(0, 0.8, 0.72))
    rng = p.rng
    p.tube([(0, 0, 0), (0.05, 0, 0.9), (0.15, 0.05, 2.0), (0.2, 0.05, 2.7)], [0.42, 0.3, 0.25, 0.2], sides=9, tip=False, color=P['bark'])
    top = Vector((0.2, 0.05, 2.6))
    for k in range(3):
        a = k / 3 * math.tau + 0.4
        d = Vector((math.cos(a), math.sin(a), 0))
        p.tube([top, top + d * 0.7 + Vector((0, 0, 0.9)), top + d * 1.1 + Vector((0, 0, 1.9))], [0.16, 0.1, 0.06], sides=6, color=P['bark'])
    p.blob(0.9, loc=(0.2, 0.05, 4.7), scale=(1.25, 1.25, 0.6), subdiv=2, wobble=0.15, color=P['willow'], grad=0.2)       # 머리
    for i in range(9):                                       # 늘어진 가지 덩이: 위에서 아래로 길게 처진다
        a = i / 9 * math.tau + rng.uniform(-0.15, 0.15)
        r = 1.15 + rng.uniform(-0.15, 0.2)
        z = 3.35 + rng.uniform(-0.25, 0.2)
        p.blob(0.5, loc=(0.2 + math.cos(a) * r, 0.05 + math.sin(a) * r, z), scale=(0.75, 0.75, 2.6), rot=(math.sin(a) * 0.12, -math.cos(a) * 0.12, 0),
               subdiv=2, wobble=0.1, color=P['willow'] if i % 3 else P['leaf'], grad=0.32)
    p.collider((0.7, 0.7, 2.6))
    return p.finish(budget=1000)


def cherry_tree():
    """벚나무. 냇가 둑의 봄꽃. 갈라진 줄기에 둥근 꽃 덩이 다섯, 연분홍. 키 5.0m."""
    p = Prop('cherry_tree', seed=411, ao=(0, 0.7, 0.72))
    p.tube([(0, 0, 0), (0.05, 0, 1.0), (0.1, 0.02, 1.9)], [0.3, 0.22, 0.18], sides=8, tip=False, color=P['bark'])
    top = Vector((0.1, 0.02, 1.8))
    for k, a in enumerate((0.3, 2.4, 4.4)):
        d = Vector((math.cos(a), math.sin(a), 0))
        p.tube([top, top + d * 0.6 + Vector((0, 0, 0.6)), top + d * 1.0 + Vector((0, 0, 1.4))], [0.14, 0.09, 0.05], sides=6, color=P['bark'])
    for i, (x, y, z, r) in enumerate([(0, 0, 3.9, 1.15), (1.1, 0.3, 3.5, 0.9), (-1.0, 0.5, 3.5, 0.9), (0.3, -1.0, 3.4, 0.85), (-0.2, 0.9, 4.2, 0.75)]):
        p.blob(r, loc=(x, y, z), scale=(1.1, 1.1, 0.85), subdiv=2, wobble=0.15, color=P['flower'] if i % 2 == 0 else P['flower_dark'], grad=0.25)
    p.collider((0.55, 0.55, 2.0))
    return p.finish(budget=800)


def spring_bush():
    """봄 덤불(개나리). 둥근 초록 덩이에 노란 꽃 몇 점. 둑과 빈 땅을 채운다. 높이 0.9m, 폭 1.4m."""
    p = Prop('spring_bush', seed=421, ao=(0, 0.45, 0.72))
    rng = p.rng
    for i, (x, y, z, r) in enumerate([(0, 0, 0.45, 0.55), (0.45, 0.15, 0.32, 0.4), (-0.42, 0.18, 0.3, 0.38), (0.1, -0.38, 0.3, 0.36)]):
        p.blob(r, loc=(x, y, z), scale=(1.05, 1.0, 0.85), subdiv=2, wobble=0.16, flat_bottom=-z + 0.02, color=P['leaf'] if i % 2 == 0 else P['leaf_dark'], grad=0.25)
    blobs = [(0, 0, 0.45, 0.55), (0.45, 0.15, 0.32, 0.4), (-0.42, 0.18, 0.3, 0.38), (0.1, -0.38, 0.3, 0.36)]
    for k in range(16):                                      # 노란 꽃: 덩이의 겉에 붙인다
        cx, cy, cz, r = blobs[k % 4]
        a = rng.uniform(0, math.tau)
        e = rng.uniform(0.15, 1.2)
        d = Vector((math.cos(a) * math.cos(e), math.sin(a) * math.cos(e), math.sin(e) * 0.85))
        p.blob(0.065, loc=Vector((cx, cy, cz)) + d * r * 1.02, scale=(1, 1, 0.7), subdiv=1, wobble=0.1, color=P['flower2'], ao=False, grad=0)
    return p.finish(budget=660)


def river_grass():
    """물가 풀 포기. 새 풀빛의 넓은 잎 일곱 장. 땅에 흩뿌리는 작은 것. 높이 0.35m."""
    p = Prop('river_grass', seed=431, ao=(0, 0.3, 0.75), tint_noise=0.0)
    rng = p.rng
    cols = [P['grass'], P['leaf'], P['ground_light']]
    for i in range(7):
        a = i / 7 * math.tau + rng.uniform(-0.3, 0.3)
        d = Vector((math.cos(a), math.sin(a), 0))
        h = rng.uniform(0.24, 0.36)
        lean = rng.uniform(0.12, 0.22)
        b = d * 0.03
        p.tube([b, b + d * lean * 0.2 + Vector((0, 0, h * 0.5)), b + d * lean * 0.6 + Vector((0, 0, h * 0.88)), b + d * lean + Vector((0, 0, h))],
               [0.045, 0.038, 0.03, 0.016], sides=3, flat=0.4, tip=True, color=cols[i % 3], grad=0.25)
    return p.finish(budget=160)


def wildflower():
    """들꽃 포기. 풀잎 넷과 꽃대 셋, 꽃은 연분홍과 노랑. 봄 둑에 흩뿌린다. 높이 0.4m."""
    p = Prop('wildflower', seed=441, ao=(0, 0.3, 0.75), tint_noise=0.0)
    rng = p.rng
    for i in range(4):
        a = i / 4 * math.tau + 0.3
        d = Vector((math.cos(a), math.sin(a), 0))
        p.tube([d * 0.02, d * 0.06 + Vector((0, 0, 0.12)), d * 0.14 + Vector((0, 0, 0.2))], [0.03, 0.022, 0.012], sides=3, flat=0.4, tip=True, color=P['grass'], grad=0.2)
    for k in range(3):
        a = k / 3 * math.tau + 1.0
        d = Vector((math.cos(a), math.sin(a), 0))
        h = rng.uniform(0.28, 0.4)
        t = d * 0.08 + Vector((0, 0, h))
        p.tube([Vector((0, 0, 0)), d * 0.04 + Vector((0, 0, h * 0.6)), t], [0.01, 0.009, 0.008], sides=3, tip=False, color=P['leaf_dark'], grad=0.1)
        p.blob(0.045, loc=t + Vector((0, 0, 0.02)), scale=(1, 1, 0.6), subdiv=1, wobble=0.1, color=P['flower'] if k != 1 else P['flower2'], ao=False, grad=0)
    return p.finish(budget=200)


def pebbles():
    """자갈 무더기. 여울과 냇가 바닥에 흩뿌리는 둥근 자갈 다섯. 폭 0.5m."""
    p = Prop('pebbles', seed=451, ao=(0, 0.1, 0.8))
    rng = p.rng
    for i in range(5):
        a = i / 5 * math.tau + rng.uniform(-0.3, 0.3)
        r = rng.uniform(0.06, 0.1)
        d = 0.1 + rng.uniform(0, 0.12) if i else 0
        p.blob(r, loc=(math.cos(a) * d, math.sin(a) * d, r * 0.4), scale=(1.25, 1.0, 0.6), subdiv=2, wobble=0.12, color=P['pebble'] if i % 2 else P['pebble_dark'], grad=0.15)
    return p.finish(budget=200)


def river_rock():
    """둥근 바위. 물에 닳아 매끈한 연보랏빛 돌. 물가와 여울에 둔다. 폭 0.9m."""
    p = Prop('river_rock', seed=461, ao=(0, 0.3, 0.75))
    p.blob(0.42, loc=(0, 0, 0.2), scale=(1.15, 0.9, 0.62), subdiv=3, wobble=0.12, flat_bottom=-0.18, color=P['stone'], grad=0.22)
    p.collider((0.9, 0.75, 0.5))
    return p.finish(budget=260)


def stepping_stone():
    """징검돌. 냇물을 건너는 넓적한 돌. 위가 평평해 밟고 선다. 폭 0.6m."""
    p = Prop('stepping_stone', seed=471, ao=(0, 0.15, 0.78))
    p.blob(0.3, loc=(0, 0, 0.14), scale=(1.1, 0.9, 0.55), subdiv=3, wobble=0.08, flat_bottom=-0.12, color=P['stone_dark'], grad=0.25)
    return p.finish(budget=180)


def bank_sedge():
    """물가 풀숲. 물가에 키 큰 풀(사초)이 무리 진 것. 물고기가 숨는 곳이자 아이템(물가 풀숲)의 모습. 높이 0.9m."""
    p = Prop('bank_sedge', seed=481, ao=(0, 0.4, 0.72), tint_noise=0.0)
    rng = p.rng
    for i in range(11):
        a = i / 11 * math.tau + rng.uniform(-0.2, 0.2)
        d = Vector((math.cos(a), math.sin(a), 0))
        h = rng.uniform(0.6, 0.95)
        lean = rng.uniform(0.18, 0.35)
        b = d * rng.uniform(0.02, 0.12)
        p.tube([b, b + d * lean * 0.2 + Vector((0, 0, h * 0.55)), b + d * lean * 0.65 + Vector((0, 0, h * 0.9)), b + d * lean + Vector((0, 0, h))],
               [0.035, 0.03, 0.022, 0.01], sides=3, flat=0.45, tip=True, color=(P['leaf'], P['grass'], P['leaf_dark'])[i % 3], grad=0.3)
    return p.finish(budget=420)


def weir():
    """보. 냇물을 막아 논밭에 물을 대는 낮은 콘크리트 둑 한 칸. 위는 둥글고, 아래로 계단처럼 물받이가 있다. 길이 2.6m, 높이 0.55m.
    앞(고도의 +Z)이 물이 떨어지는 아래쪽이다."""
    p = Prop('weir', seed=491, ao=(0, 0.3, 0.75), grad=0.1)
    p.box((2.6, 0.7, 0.55), loc=(0, 0.05, 0), bevel=0.12, seg=2, color=P['concrete'])
    p.box((2.6, 0.5, 0.22), loc=(0, -0.5, 0), bevel=0.08, seg=2, color=P['concrete'])
    rng = p.rng
    for i in range(6):                                        # 물받이 아래의 돌
        x = -1.1 + i * 0.44 + rng.uniform(-0.08, 0.08)
        p.blob(0.11, loc=(x, -0.9 + rng.uniform(-0.05, 0.05), 0.05), scale=(1.2, 1, 0.6), subdiv=2, wobble=0.15, color=P['stone'] if i % 2 else P['stone_dark'], grad=0.15)
    p.collider((2.6, 1.0, 0.55), loc=(0, -0.1, 0))
    return p.finish(budget=700)


def fishway():
    """물고기 길. 보 옆에 돌을 계단처럼 쌓아 물고기가 거슬러 오르게 한 것(아이템). 넓적한 돌 넷이 층을 이룬다. 길이 1.6m."""
    p = Prop('fishway', seed=501, ao=(0, 0.2, 0.78))
    for i in range(4):
        y = 0.6 - i * 0.4
        z = 0.08 + i * 0.09
        p.box((0.7, 0.42, z), loc=(0, -y, 0), bevel=0.06, seg=2, color=P['stone'] if i % 2 else P['stone_dark'])
        for sx in (-1, 1):
            p.blob(0.09, loc=(sx * 0.4, -y, z + 0.02), scale=(1, 1.4, 0.8), subdiv=2, wobble=0.15, color=P['pebble_dark'], grad=0.1)
    return p.finish(budget=500)


def _house(name, seed, roof, chimney, extra, w=2.0, d=1.5, wall_h=1.85):
    """마을 집 꼴 하나. 들녘 농막과 같은 결: 돌 바닥, 아래 널판 벽, 위 회벽, 모서리 기둥, 처마가 나온 지붕, 틀을 두른 문과 창.
    roof: 'slate'(푸른 잿빛 슬레이트), 'tile'(붉은 밤빛 기와), 'thatch'(둥근 초가). 앞(문)은 고도의 +Z(블렌더 -Y)."""
    p = Prop(name, seed=seed, ao=(0, 0.4, 0.8), grad=0.1)
    rng = p.rng
    fy = -d / 2
    p.box((w + 0.3, d + 0.3, 0.2), loc=(0, 0, 0), bevel=0.07, seg=2, color=P['pebble_dark'])               # 돌 바닥
    p.box((w, d, 0.75), loc=(0, 0, 0.18), bevel=0.06, seg=1, color=P['board'])                                 # 아래 널판 벽
    p.box((w - 0.04, d - 0.04, wall_h - 0.9), loc=(0, 0, 0.92), bevel=0.07, seg=2, color=P['plaster'])         # 위 회벽
    p.box((w + 0.03, d + 0.03, 0.06), loc=(0, 0, 0.9), bevel=0.02, seg=1, color=P['post'])                     # 띠
    for sx in (-1, 1):
        for sy in (-1, 1):
            p.box((0.13, 0.13, wall_h - (0.45 if roof == 'thatch' else 0.05)), loc=(sx * (w / 2 - 0.03), sy * (d / 2 - 0.03), 0.18), bevel=0.04, seg=1, color=P['post'])     # 초가는 둥근 지붕이 귀를 덮지 못해 기둥을 낮춤
    p.box((0.62, 0.07, 1.3), loc=(0.42, fy - 0.02, 0.2), bevel=0.03, seg=1, color=P['wood'])                  # 문
    p.box((0.74, 0.09, 0.08), loc=(0.42, fy - 0.03, 1.5), bevel=0.03, seg=1, color=P['post'])                  # 문틀 위
    for sx in (-1, 1):
        p.box((0.07, 0.09, 1.32), loc=(0.42 + sx * 0.34, fy - 0.03, 0.2), bevel=0.02, seg=1, color=P['post'])
    p.blob(0.03, loc=(0.6, fy - 0.07, 0.85), subdiv=1, wobble=0, color=P['concrete'], ao=False, grad=0)       # 손잡이
    def win(x, y, face):                                                                                         # 창: 유리(밤에 빛남)와 틀, 창턱
        o = -0.03 if face < 0 else 0.03
        p.box((0.46, 0.04, 0.42), loc=(x, y + o, 1.08), bevel=0.01, seg=1, color=P['glass'], glow=True, ao=False)
        p.box((0.56, 0.07, 0.06), loc=(x, y + o * 1.3, 1.5), bevel=0.02, seg=1, color=P['post'])
        p.box((0.62, 0.12, 0.05), loc=(x, y + o * 1.8, 1.03), bevel=0.02, seg=1, color=P['post'])
        p.box((0.04, 0.05, 0.42), loc=(x, y + o * 1.3, 1.08), bevel=0.01, seg=1, color=P['post'])
    win(-0.48, fy, -1)
    win(0.1, d / 2, 1)
    run, rise = d / 2 + 0.32, 0.85
    L, sl = math.hypot(run, rise), math.atan2(rise, run)
    top = wall_h + 0.12
    if roof == 'thatch':                                                                                         # 초가: 둥글고 두툼한 짚 지붕
        p.blob(1.0, loc=(0, 0, top - 0.28), scale=(w / 2 * 1.55, (d / 2 + 0.6), 0.85), subdiv=2, wobble=0.06, flat_bottom=-0.05, color=P['thatch'], grad=0.22)
        p.tube([(-0.7, 0, top + 0.47), (0, 0, top + 0.58), (0.7, 0, top + 0.47)], 0.08, sides=6, tip=True, color=P['thatch_dark'])     # 용마름: 지붕 꼭대기를 따라 짧게
    else:
        col = P['roof'] if roof == 'slate' else P['roof2']
        for s2 in (-1, 1):
            p.box((w + 0.55, L + 0.08, 0.14), loc=(0, s2 * -run / 2, top + rise / 2 - 0.08), rot=(s2 * sl, 0, 0), bevel=0.06, seg=2, color=col)
            if roof == 'tile':                                                                                   # 기와 끝의 둥근 막새 줄
                p.tube([(-(w + 0.5) / 2, s2 * -(run + 0.02), top - 0.12), ((w + 0.5) / 2, s2 * -(run + 0.02), top - 0.12)], 0.05, sides=6, tip=False, color=P['roof2'])
        p.box((w + 0.6, 0.2, 0.15), loc=(0, 0, top + rise - 0.06), bevel=0.06, seg=2, color=col)              # 용마루
        for sx in (-1, 1):                                                                                       # 박공
            p.prism([(-d / 2 + 0.02, top - 0.02), (d / 2 - 0.02, top - 0.02), (0, top + (d / 2) * rise / run)], 0.1, loc=(sx * (w / 2 - 0.05), 0, 0), bevel=0.02, color=P['plaster'])
    if chimney == 'pipe':                                                                                        # 연통
        p.cyl(0.07, 0.07, 1.2, loc=(-w / 2 + 0.45, 0.25, top + 0.15), sides=8, bevel=0.0, color=P['post'])
        p.cyl(0.1, 0.1, 0.06, loc=(-w / 2 + 0.45, 0.25, top + 1.33), sides=8, bevel=0.02, color=P['post'])
    elif chimney == 'stone':                                                                                     # 돌 굴뚝
        p.box((0.36, 0.36, 1.25), loc=(-w / 2 + 0.45, 0.25, top + 0.1), bevel=0.06, seg=2, color=P['stone_dark'])
        p.box((0.42, 0.42, 0.08), loc=(-w / 2 + 0.45, 0.25, top + 1.35), bevel=0.03, seg=1, color=P['stone'])
    if 'jars' in extra:                                                                                          # 장독대
        p.box((0.75, 0.6, 0.14), loc=(-w / 2 - 0.55, -0.1, 0), bevel=0.06, seg=2, color=P['stone'])
        for (x, y, k) in ((-w / 2 - 0.7, -0.25, 1.0), (-w / 2 - 0.42, 0.05, 0.8), (-w / 2 - 0.68, 0.12, 0.65)):
            prof = [(0, 0), (0.1, 0), (0.15, 0.03), (0.19, 0.12), (0.2, 0.2), (0.19, 0.29), (0.14, 0.35), (0.1, 0.37), (0.1, 0.39), (0, 0.39)]
            p.lathe([(r * k, z * k + 0.14) for r, z in prof], sides=10, loc=(x, y, 0), color=P['jar'], grad=0.2)
    if 'wood' in extra:                                                                                          # 장작더미
        for row, n in enumerate((4, 3)):
            for i in range(n):
                p.cyl(0.07, 0.07, 0.5, loc=(w / 2 + 0.25, -0.35 + (i - (n - 1) / 2) * 0.15, 0.25 + 0.07 + row * 0.13), rot=(0, math.pi / 2, 0), sides=7, bevel=0.015, color=P['wood'])
    if 'bench' in extra:                                                                                         # 툇마루
        p.box((1.0, 0.4, 0.08), loc=(-0.35, fy - 0.25, 0.38), bevel=0.03, seg=1, color=P['wood'])
        for sx in (-1, 1):
            p.box((0.07, 0.07, 0.38), loc=(-0.35 + sx * 0.42, fy - 0.35, 0.0), bevel=0.02, seg=1, color=P['post'])
    p.box((0.7, 0.35, 0.1), loc=(0.42, fy - 0.32, 0), bevel=0.04, seg=1, color=P['stone'])                    # 디딤돌
    p.collider((w, d, 2.0))
    return p


def village_house():
    """마을 집(첫째 꼴). 푸른 잿빛 슬레이트 지붕, 연통, 왼쪽에 장독대. 냇가 마을 칸에 둘씩 선다. 벽 2.0 x 1.5m, 지붕 끝 3.0m.
    들녘 농막과 같은 결(돌 바닥, 널판 벽, 회벽, 기둥, 처마, 틀 두른 문과 창). 첫 판은 흰 상자에 파란 지붕뿐이라 덜 만든 듯 보였다."""
    return _house('village_house', 511, 'slate', 'pipe', ('jars',)).finish(budget=1370)


def village_house_b():
    """마을 집(둘째 꼴). 붉은 밤빛 기와 지붕과 둥근 막새 줄, 돌 굴뚝, 오른쪽에 장작더미. 벽 2.2 x 1.5m."""
    return _house('village_house_b', 513, 'tile', 'stone', ('wood',), w=2.2).finish(budget=1370)


def village_house_c():
    """마을 집(셋째 꼴). 둥글고 두툼한 초가 지붕과 용마름, 앞에 툇마루. 벽 2.0 x 1.6m, 지붕 끝 2.7m."""
    return _house('village_house_c', 515, 'thatch', None, ('bench', 'jars'), d=1.6, wall_h=1.75).finish(budget=1370)


PROPS = [
    ('willow', willow, '버드나무', '강둑과 물가 숲 칸(riparian, bankwood)의 나무. 둘레 강둑에 줄지어'),
    ('cherry_tree', cherry_tree, '벚나무', '둑과 마을 둘레에 드문드문. 봄의 눈길이 머무는 곳'),
    ('spring_bush', spring_bush, '봄 덤불', '둑과 빈 땅, 물가 숲 칸의 아래층'),
    ('river_grass', river_grass, '물가 풀 포기', '땅에 흩뿌리는 작은 것(둔치, 둑, 논밭 가)'),
    ('wildflower', wildflower, '들꽃 포기', '둑과 풀밭에 풀 포기 사이로 조금씩'),
    ('pebbles', pebbles, '자갈 무더기', '여울 칸(riffle)과 자갈 여울에 흩뿌림'),
    ('river_rock', river_rock, '둥근 바위', '물가와 여울의 큰 돌. 걸어서 막힘'),
    ('stepping_stone', stepping_stone, '징검돌', '냇물을 건너는 자리에 줄지어'),
    ('bank_sedge', bank_sedge, '물가 풀숲', '물가 가장자리. 아이템 "물가 풀숲"의 모습'),
    ('weir', weir, '보', '보 칸(weir). 큰 벌이 "보를 막아 논밭에 물 대기"'),
    ('fishway', fishway, '물고기 길', '아이템 "물고기 길". 보 옆에'),
    ('village_house', village_house, '마을 집', '마을 칸(village)에 둘씩, 둘레의 먼 마을'),
    ('village_house_b', village_house_b, '마을 집 (기와 꼴)', '마을 집과 섞어 놓음'),
    ('village_house_c', village_house_c, '마을 집 (초가 꼴)', '마을 집과 섞어 놓음'),
]
