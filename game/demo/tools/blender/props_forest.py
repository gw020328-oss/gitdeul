"""여름 숲의 물건

물건마다 함수 하나. 모두 실제 크기(미터), 발밑 가운데가 원점, 앞은 블렌더의 -Y(고도의 +Z).
빛깔은 palette.FOREST 에서만 고른다. 숲은 나무가 많이 서서 세모가 쌓이기 쉬우므로 나무 하나를 1,000 세모 아래로 한다.
칸 종류: 활엽수림(broadleaf), 침엽수림(conifer), 계곡(valley), 바위(rock), 풀밭(meadow), 빈터(clearing, 그루터기).
PROPS 의 차례가 시안표의 차례다. (id, 함수, 한국어 이름, 어디에 쓰는지)
"""
import math
from mathutils import Vector
from kit import Prop
from palette import FOREST as P


def _crown(p, spots, cols, subdiv=3, wobble=0.12, squash=0.85, grad=0.25):
    """잎 덩이 여럿. 매끈한 공(subdiv 3)으로 두툼하게 만들고 물건 전체의 세모 예산으로 줄인다(각진 다면체로 보이지 않게)."""
    for i, (x, y, z, r) in enumerate(spots):
        p.blob(r, loc=(x, y, z), scale=(1.05, 1.05, squash), subdiv=subdiv, wobble=wobble, color=cols[i % len(cols)], grad=grad)


def _roots(p, base, n, r, col, seed_a=0.3):
    """밑동의 퍼짐: 줄기 밑에서 땅으로 뻗는 굵은 뿌리 n 개."""
    for k in range(n):
        a = k / n * math.tau + seed_a
        d = Vector((math.cos(a), math.sin(a), 0))
        p.tube([Vector(base) + d * 0.08 + Vector((0, 0, 0.6)), Vector(base) + d * r * 0.45 + Vector((0, 0, 0.16)), Vector(base) + d * r * 0.8 + Vector((0, 0, 0.06))],
               [0.24, 0.17, 0.07], sides=6, tip=True, color=col)


def _trunk(p, pts, radii, col, sides=10):
    p.tube(pts, radii, sides=sides, tip=False, color=col)


def oak_tree():
    """참나무(활엽수). 활엽수림 칸의 주인공. 밑동이 퍼진 굵은 줄기가 살짝 휘어 오르다 세 갈래로 갈라지고, 둥근 잎 덩이 여덟이 뭉친 넓은 머리. 키 6.9m.
    낮은 가지 하나를 옆으로 길게 내어 소쩍새와 솔부엉이가 앉을 자리로 쓴다(앉을 자리는 첫 판과 같은 자리)."""
    p = Prop('oak_tree', seed=601, ao=(0, 0.9, 0.7))
    rng = p.rng
    _trunk(p, [(0, 0, 0), (0.08, 0.02, 0.9), (0.02, 0.06, 1.8), (0.12, 0.05, 2.6), (0.15, 0.04, 3.1)], [0.46, 0.34, 0.3, 0.27, 0.23], P['bark_warm'])
    _roots(p, (0, 0, 0), 5, 0.75, P['bark_warm'])
    p.tube([(0.08, 0.03, 2.15), (0.7, 0.07, 2.42), (1.2, 0.1, 2.58), (1.75, 0.12, 2.66), (2.05, 0.12, 2.75)], [0.19, 0.15, 0.12, 0.09, 0.06], sides=7, color=P['bark_warm'])     # 앉을 가지
    p.perch((1.45, 0.11, 2.64))
    top = Vector((0.15, 0.04, 3.0))
    for a, up in ((0.6, 1.2), (2.5, 1.0), (4.4, 1.1)):
        d = Vector((math.cos(a), math.sin(a), 0))
        m = top + d * 0.5 + Vector((0, 0, up * 0.6))
        p.tube([top, m, m + d * 0.45 + Vector((0, 0, up * 0.7))], [0.2, 0.14, 0.08], sides=7, color=P['bark_warm'])
    # 잎 머리: 매끈한 구름 덩어리 셋(가운데 큰 것과 양옆). 덩이 사이 오목한 곳은 어둡고 위는 밝다
    p.cloud(1.35, loc=(0.1, 0.05, 5.35), scale=(1.15, 1.1, 0.88), lobes=5, color=P['leaf'], seed=1)
    p.cloud(0.85, loc=(1.3, 0.45, 4.65), scale=(1.1, 1.05, 0.85), lobes=5, color=P['leaf_light'], seed=2)
    p.cloud(0.8, loc=(-1.05, -0.5, 4.75), scale=(1.1, 1.05, 0.85), lobes=5, color=P['leaf_dark'], seed=3)
    p.collider((0.8, 0.8, 3.0))
    return p.finish(budget=1330)


def hornbeam_tree():
    """서어나무(키 큰 활엽수). 참나무보다 가늘고 높은 머리. 따뜻한 잿빛 밤색 줄기가 완만하게 굽고 두 갈래로 갈라진다(첫 판의 푸른 잿빛을 고침).
    옆으로 낸 가지 하나가 앉을 자리. 키 7.9m."""
    p = Prop('hornbeam_tree', seed=611, ao=(0, 0.9, 0.7))
    _trunk(p, [(0, 0, 0), (0.1, 0.02, 1.2), (0.0, 0.05, 2.5), (0.12, 0.06, 3.6), (0.05, 0.08, 4.3)], [0.32, 0.24, 0.21, 0.18, 0.15], P['bark_grey'], sides=9)
    _roots(p, (0, 0, 0), 4, 0.55, P['bark_grey'], 0.8)
    p.tube([(0.05, 0.04, 2.2), (0.55, 0.02, 2.35), (0.95, 0.0, 2.42), (1.25, 0.0, 2.55)], [0.12, 0.09, 0.07, 0.05], sides=6, color=P['bark_grey'])      # 앉을 가지
    p.perch((0.9, 0.0, 2.4))
    for a in (0.9, 3.8):
        d = Vector((math.cos(a), math.sin(a), 0))
        s0 = Vector((0.05, 0.08, 4.1))
        p.tube([s0, s0 + d * 0.35 + Vector((0, 0, 0.8))], [0.12, 0.07], sides=6, color=P['bark_grey'])
    p.cloud(1.0, loc=(0.02, 0.06, 6.15), scale=(1.0, 1.0, 1.4), lobes=5, color=P['leaf_light'], seed=11)
    p.cloud(0.7, loc=(0.2, -0.45, 4.75), scale=(1.1, 1.05, 0.9), lobes=4, color=P['leaf'], seed=12)
    p.collider((0.55, 0.55, 3.0))
    return p.finish(budget=880)


def red_pine():
    """소나무(적송). 밑동이 퍼진 붉은 줄기가 크게 휘어 오르고, 갈라진 가지 끝마다 둥글고 납작한 솔잎 덩이가 층층이 얹힌다. 침엽수림 칸. 키 7.7m."""
    p = Prop('red_pine', seed=621, ao=(0, 0.9, 0.72))
    _trunk(p, [(0, 0, 0), (0.2, 0.05, 1.4), (0.55, 0.1, 2.8), (0.5, 0.15, 4.2), (0.3, 0.15, 5.5)], [0.33, 0.25, 0.21, 0.18, 0.14], P['pine_bark'], sides=9)
    _roots(p, (0, 0, 0), 4, 0.55, P['pine_bark'], 0.2)
    pads = [((0.3, 0.15, 7.15), 1.15), ((1.3, 0.25, 6.25), 0.95), ((-0.55, 0.35, 6.05), 0.9), ((0.75, -0.85, 5.45), 0.75), ((-0.2, -0.6, 6.7), 0.7)]
    for i, (c, r) in enumerate(pads):
        base = Vector((0.35, 0.15, 5.3))
        mid = base.lerp(Vector(c), 0.55) + Vector((0, 0, 0.25))
        p.tube([base, mid, Vector(c) - Vector((0, 0, 0.18))], [0.11, 0.08, 0.05], sides=6, color=P['pine_bark'])
        p.cloud(r, loc=c, scale=(1.3, 1.2, 0.45), lobes=4, bulge=0.25, subdiv=2 if i > 1 else 3, color=P['pine'] if i % 2 == 0 else P['pine_dark'], seed=20 + i, grad=0.15)
    p.collider((0.6, 0.6, 3.0))
    return p.finish(budget=980)


def fir_tree():
    """전나무(원뿔 침엽수). 밑동이 퍼진 줄기에 처진 층 넷이 둥글게 얹힌 짙은 원뿔. 침엽수림 칸과 먼 숲. 키 7.5m."""
    p = Prop('fir_tree', seed=631, ao=(0, 1.0, 0.72))
    p.cyl(0.26, 0.17, 1.6, color=P['bark_warm'], bevel=0.04, sides=9)
    _roots(p, (0, 0, 0), 4, 0.5, P['bark_warm'], 0.5)
    for i, (z0, h, R) in enumerate([(1.0, 2.2, 1.8), (2.4, 2.0, 1.4), (3.7, 1.9, 1.0), (4.9, 2.6, 0.62)]):
        top = z0 + h
        p.lathe([(0, top), (R * 0.3, top - h * 0.22), (R * 0.72, top - h * 0.6), (R * 0.95, top - h * 0.88), (R * 0.98, top - h * 0.97), (R * 0.82, top - h * 1.02), (R * 0.35, top - h * 0.88), (0, top - h * 0.8)],
                sides=16, color=P['pine'] if i % 2 == 0 else P['pine_dark'], wave=(0.06 + 0.02 * R, 7, i * 1.7), grad=0.22, shade=0.45)
    p.collider((0.45, 0.45, 2.0))
    return p.finish(budget=1140)


def oak_mid():
    """먼 줄의 활엽수(낮은 판). 숲 둘레의 먼 숲에 수백 그루 놓인다. 가까운 참나무와 같은 결(따뜻한 줄기, 둥근 구름 잎 머리, 덩이 사이 짙은 빛,
    위는 밝고 아래는 그늘)을 세모 100 안에서. forest_props.gd 의 SPECS(키 8.0m, 세모 100)에 맞춤."""
    p = Prop('oak_mid', seed=605, ao=(0, 1.2, 0.72))
    p.cyl(0.38, 0.22, 3.6, sides=5, bevel=0.0, color=P['bark_warm'])
    p.cloud(2.35, loc=(0.05, 0.0, 5.84), scale=(1.15, 1.1, 0.95), lobes=5, bulge=0.45, subdiv=2, color=P['leaf'], seed=7)
    return p.finish(budget=100)


def fir_mid():
    """먼 줄의 침엽수(낮은 판). 가까운 전나무와 같은 짙은 층(위는 밝고 아래는 그늘)을 여섯 모 층 셋으로. forest_props.gd 의 SPECS(키 10.0m, 세모 120)에 맞춤."""
    p = Prop('fir_mid', seed=635, ao=(0, 1.2, 0.72), tint_noise=0.0)
    p.cyl(0.3, 0.16, 2.2, sides=5, bevel=0.0, color=P['bark_warm'])
    for i, (z0, h, R) in enumerate([(1.4, 3.6, 2.4), (3.9, 3.3, 1.75), (6.3, 3.7, 1.1)]):
        top = z0 + h
        p.lathe([(0, top), (R * 0.55, top - h * 0.5), (R, top - h * 0.95), (0, top - h * 0.8)], sides=6, rot=(0, 0, i * 0.5),
                color=P['pine'] if i % 2 == 0 else P['pine_dark'], grad=0.22, shade=0.45)
    return p.finish(budget=120)


def dead_tree():
    """고사목. 밑동이 퍼진 따뜻한 잿빛 줄기가 휘어 오르다 두 갈래로 갈라져 끝이 부러졌다. 짧은 가지 둘, 줄기에 구멍, 밑동에 이끼.
    딱따구리와 올빼미류가 쓰는 자리(앉을 자리는 첫 판과 같은 아래 가지). 키 4.6m."""
    p = Prop('dead_tree', seed=641, ao=(0, 0.7, 0.72))
    _trunk(p, [(0, 0, 0), (0.1, 0.0, 1.2), (0.02, 0.04, 2.3), (0.08, 0.05, 3.2)], [0.42, 0.32, 0.28, 0.24], P['dead_warm'], sides=9)
    _roots(p, (0, 0, 0), 4, 0.6, P['dead_warm'], 0.6)
    top = Vector((0.08, 0.05, 3.1))
    for a, L in ((1.0, 1.25), (4.1, 1.05)):                    # 두 갈래, 끝이 부러짐
        d = Vector((math.cos(a), math.sin(a), 0))
        e = top + d * 0.35 + Vector((0, 0, L))
        p.tube([top, top + d * 0.18 + Vector((0, 0, L * 0.55)), e], [0.2, 0.16, 0.13], sides=8, tip=False, color=P['dead_warm'])
        p.lathe([(0.0, 0.0), (0.13, 0.0), (0.11, 0.12), (0.05, 0.06), (0.02, 0.18), (0, 0.05)], sides=7, loc=e, color=P['dead_warm'], grad=0.1)
    for a, z, L in ((0.5, 2.6, 1.1), (3.4, 3.4, 0.8)):
        d = Vector((math.cos(a), math.sin(a), 0))
        s0 = Vector((0.08, 0.05, z))
        p.tube([s0, s0 + d * L * 0.6 + Vector((0, 0, L * 0.35)), s0 + d * L + Vector((0, 0, L * 0.5))], [0.12, 0.08, 0.05], sides=6, color=P['dead_warm'])
    p.perch((0.66, 0.37, 2.98))          # 아래 가지의 가운데
    p.blob(0.11, loc=(0.06, -0.3, 2.0), scale=(0.8, 0.5, 1.2), subdiv=2, wobble=0.05, color=P['bark'], ao=False, grad=0)          # 구멍
    p.blob(0.26, loc=(0.3, 0.1, 0.35), scale=(1, 0.7, 0.4), subdiv=2, wobble=0.2, color=P['moss'], ao=False, grad=0.1)            # 이끼
    p.collider((0.8, 0.8, 3.0))
    return p.finish(budget=730)


def stump():
    """그루터기. 빈터 칸(clearing)과 큰 벌이 "나무 베어 팔기"의 흔적. 밝은 나이테 없는 잘린 면, 뿌리 넷. 높이 0.5m."""
    p = Prop('stump', seed=651, ao=(0, 0.25, 0.75))
    p.cyl(0.42, 0.35, 0.45, sides=12, bevel=0.05, color=P['bark'])
    p.cyl(0.33, 0.33, 0.03, loc=(0, 0, 0.445), sides=12, bevel=0.01, color=P['cut'], ao=False, grad=0)
    for k in range(4):
        a = k / 4 * math.tau + 0.4
        d = Vector((math.cos(a), math.sin(a), 0))
        p.tube([d * 0.25 + Vector((0, 0, 0.18)), d * 0.5 + Vector((0, 0, 0.06)), d * 0.65 + Vector((0, 0, 0.0))], [0.11, 0.07, 0.04], sides=6, color=P['bark'])
    p.collider((0.9, 0.9, 0.45))
    return p.finish(budget=360)


def forest_bush():
    """숲 덤불. 짙은 초록 덩이 넷이 뭉친 떨기나무. 숲 가장자리와 아래층. 높이 1.2m, 폭 1.8m."""
    p = Prop('forest_bush', seed=661, ao=(0, 0.5, 0.7))
    for i, (x, y, z, r) in enumerate([(0, 0, 0.6, 0.62), (0.55, 0.2, 0.42, 0.45), (-0.5, 0.2, 0.4, 0.44), (0.1, -0.45, 0.38, 0.42)]):
        p.blob(r, loc=(x, y, z), scale=(1.05, 1.0, 0.85), subdiv=2, wobble=0.18, flat_bottom=-z + 0.02, color=P['leaf_dark'] if i % 2 == 0 else P['leaf'], grad=0.3)
    return p.finish(budget=360)


def fern():
    """고사리 포기. 숲 바닥에 흩뿌리는 것. 길쭉한 잎 여섯 장이 둥글게 펼쳐져 끝이 처진다. 높이 0.4m."""
    p = Prop('fern', seed=671, ao=(0, 0.3, 0.72), tint_noise=0.0)
    rng = p.rng
    for i in range(6):
        a = i / 6 * math.tau + rng.uniform(-0.2, 0.2)
        d = Vector((math.cos(a), math.sin(a), 0))
        L = rng.uniform(0.28, 0.36)
        p.blob(L, loc=d * L * 0.85 + Vector((0, 0, 0.14)), scale=(0.95, 0.24, 0.07), rot=(0, -0.3, a), subdiv=1, wobble=0.08,
               color=P['fern'] if i % 2 else P['leaf_light'], grad=0.0)
        p.tube([Vector((0, 0, 0)), d * 0.08 + Vector((0, 0, 0.2))], [0.015, 0.012], sides=3, tip=False, color=P['leaf_dark'], grad=0)
    return p.finish(budget=200)


def mossy_rock():
    """이끼 바위. 바위 칸과 계곡의 큰 돌. 잿빛 바위 둘에 이끼가 덮였다. 폭 1.5m."""
    p = Prop('mossy_rock', seed=681, ao=(0, 0.45, 0.72))
    p.blob(0.6, loc=(0, 0, 0.32), scale=(1.15, 0.95, 0.75), subdiv=2, wobble=0.22, flat_bottom=-0.3, color=P['rock'], grad=0.22)
    p.blob(0.32, loc=(0.62, -0.25, 0.16), scale=(1.1, 1, 0.75), subdiv=2, wobble=0.22, flat_bottom=-0.14, color=P['rock_dark'], grad=0.2)
    p.blob(0.48, loc=(-0.05, 0.02, 0.7), scale=(1.15, 0.95, 0.28), subdiv=2, wobble=0.28, color=P['moss'], ao=False, grad=0.1)
    p.collider((1.4, 1.1, 0.8))
    return p.finish(budget=360)


def stone_cairn():
    """돌탑. 산길에 넓적한 돌을 쌓은 것. 숲 샛길의 표지. 높이 0.9m."""
    p = Prop('stone_cairn', seed=691, ao=(0, 0.2, 0.75))
    z = 0.0
    for i, r in enumerate((0.36, 0.3, 0.25, 0.2, 0.15, 0.1)):
        h = r * 0.5                                           # 납작하게 누른 돌의 반 높이
        p.blob(r, loc=(0.02 * (i % 2), -0.015 * (i % 3), z + h), scale=(1.15, 1.0, 0.5), subdiv=2, wobble=0.1, flat_bottom=-h * 0.8 if i == 0 else None,
               color=P['rock'] if i % 2 else P['rock_dark'], grad=0.2)
        z += h * 1.7
    return p.finish(budget=500)


def nest_box():
    """둥지 상자. 아이템 "둥지 상자". 말뚝 위의 나무 상자와 둥근 구멍, 비스듬한 지붕. 높이 1.6m."""
    p = Prop('nest_box', seed=701, ao=(0, 0.3, 0.75))
    p.cyl(0.06, 0.05, 1.3, sides=7, bevel=0.02, color=P['bark'])
    p.box((0.24, 0.22, 0.3), loc=(0, 0, 1.25), bevel=0.03, seg=2, color=P['wood'])
    p.box((0.32, 0.3, 0.05), loc=(0, 0.02, 1.56), rot=(-0.25, 0, 0), bevel=0.02, seg=2, color=P['bark'])
    p.blob(0.04, loc=(0, -0.11, 1.44), scale=(1, 0.4, 1), subdiv=1, wobble=0, color=P['leaf_dark'], ao=False, grad=0)       # 구멍
    return p.finish(budget=260)


def path_block():
    """샛길 막이. 아이템 "샛길 막이". 사람이 숲 깊이 들어오지 않게 말뚝 둘에 통나무를 가로질렀다. 길이 1.8m."""
    p = Prop('path_block', seed=711, ao=(0, 0.3, 0.75))
    for x in (-0.8, 0.8):
        p.cyl(0.07, 0.06, 0.75, loc=(x, 0, 0), sides=7, bevel=0.03, color=P['bark'])
    p.cyl(0.08, 0.08, 1.8, loc=(-0.9, 0, 0.55), rot=(0, math.pi / 2, 0), sides=8, bevel=0.03, color=P['wood'])
    p.box((0.3, 0.04, 0.2), loc=(0, -0.09, 0.32), bevel=0.02, seg=2, color=P['flower'])           # 작은 알림판
    p.collider((1.8, 0.2, 0.75))
    return p.finish(budget=360)


PROPS = [
    ('oak_tree', oak_tree, '참나무', '활엽수림 칸(broadleaf)의 주인공. 낮은 가지에 올빼미류가 앉음'),
    ('hornbeam_tree', hornbeam_tree, '서어나무', '활엽수림 칸과 둘레 숲의 둘째 나무. 높이를 섞음'),
    ('red_pine', red_pine, '소나무', '침엽수림 칸(conifer)과 숲 가장자리'),
    ('fir_tree', fir_tree, '전나무', '침엽수림 칸과 먼 숲'),
    ('oak_mid', oak_mid, '먼 숲 활엽수 (낮은 판)', '숲 둘레의 먼 줄. forest_props.gd 의 대역을 바꿈'),
    ('fir_mid', fir_mid, '먼 숲 침엽수 (낮은 판)', '숲 둘레의 먼 줄. forest_props.gd 의 대역을 바꿈'),
    ('dead_tree', dead_tree, '고사목', '숲 속에 드문드문. 손대지 않은 숲의 표시'),
    ('stump', stump, '그루터기', '빈터 칸(clearing)과 "나무 베어 팔기" 뒤'),
    ('forest_bush', forest_bush, '숲 덤불', '숲 가장자리와 아래층'),
    ('fern', fern, '고사리 포기', '숲 바닥에 흩뿌리는 작은 것'),
    ('mossy_rock', mossy_rock, '이끼 바위', '바위 칸(rock)과 계곡(valley). 걸어서 막힘'),
    ('stone_cairn', stone_cairn, '돌탑', '숲 샛길의 표지'),
    ('nest_box', nest_box, '둥지 상자', '아이템 "둥지 상자"'),
    ('path_block', path_block, '샛길 막이', '아이템 "샛길 막이"'),
]
