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


def _crown(p, spots, cols, subdiv=2, wobble=0.15, squash=0.85, grad=0.25):
    for i, (x, y, z, r) in enumerate(spots):
        p.blob(r, loc=(x, y, z), scale=(1.05, 1.05, squash), subdiv=subdiv, wobble=wobble, color=cols[i % len(cols)], grad=grad)


def oak_tree():
    """참나무(활엽수). 활엽수림 칸의 주인공. 굵은 줄기와 둥근 잎 덩이 여섯이 뭉친 넓은 머리. 키 7.0m.
    낮은 가지 하나를 옆으로 내어 소쩍새와 솔부엉이가 앉을 자리로 쓴다(웹 판과 같음)."""
    p = Prop('oak_tree', seed=601, ao=(0, 0.9, 0.7))
    p.tube([(0, 0, 0), (0.05, 0, 1.2), (0.1, 0.05, 2.6), (0.12, 0.05, 3.4)], [0.5, 0.36, 0.3, 0.25], sides=9, tip=False, color=P['bark'])
    p.tube([(0.08, 0.02, 2.2), (0.8, 0.08, 2.45), (1.7, 0.12, 2.55), (2.0, 0.12, 2.62)], [0.2, 0.15, 0.11, 0.08], sides=7, color=P['bark'])     # 앉을 가지: 옆으로 길고 굵게
    p.perch((1.45, 0.11, 2.64))
    top = Vector((0.12, 0.05, 3.2))
    for a in (0.6, 2.6, 4.5):
        d = Vector((math.cos(a), math.sin(a), 0))
        p.tube([top, top + d * 0.8 + Vector((0, 0, 0.9))], [0.2, 0.12], sides=6, color=P['bark'])
    _crown(p, [(0.1, 0.05, 5.4, 1.45), (1.3, 0.3, 4.7, 1.05), (-1.1, 0.4, 4.8, 1.1), (0.3, -1.2, 4.6, 1.0), (-0.2, 1.2, 4.9, 1.0), (0.4, 0.1, 6.2, 0.9)],
           (P['leaf'], P['leaf_dark'], P['leaf_light']))
    p.collider((0.8, 0.8, 3.0))
    return p.finish(budget=1000)


def hornbeam_tree():
    """서어나무(키 큰 활엽수). 참나무보다 가늘고 높은 머리. 숲의 깊이를 만드는 둘째 활엽수. 키 8.0m."""
    p = Prop('hornbeam_tree', seed=611, ao=(0, 0.9, 0.7))
    p.tube([(0, 0, 0), (0.05, 0.02, 2.0), (0.0, 0.05, 3.8)], [0.32, 0.24, 0.18], sides=8, tip=False, color=P['rock_dark'])        # 잿빛 줄기
    _crown(p, [(0, 0.05, 6.1, 1.15), (0.6, 0.2, 5.0, 0.9), (-0.55, 0.3, 5.1, 0.9), (0.15, -0.6, 4.6, 0.85), (0.05, 0.1, 7.1, 0.75)],
           (P['leaf_light'], P['leaf'], P['leaf_dark']), squash=1.15)
    p.collider((0.55, 0.55, 3.0))
    return p.finish(budget=800)


def red_pine():
    """소나무(적송). 붉은 줄기가 휘어 오르고 위에 납작한 솔잎 덩이가 층층이 얹힌다. 침엽수림 칸. 키 8.0m."""
    p = Prop('red_pine', seed=621, ao=(0, 0.9, 0.72))
    p.tube([(0, 0, 0), (0.15, 0.05, 2.0), (0.4, 0.1, 4.0), (0.35, 0.15, 5.6)], [0.34, 0.26, 0.21, 0.16], sides=8, tip=False, color=P['pine_bark'])
    tiers = [((0.35, 0.15, 7.2), 1.2), ((1.2, 0.2, 6.2), 0.95), ((-0.4, 0.3, 6.0), 0.9), ((0.6, -0.8, 5.4), 0.75)]
    for i, (c, r) in enumerate(tiers):
        base = Vector((0.35, 0.15, 5.4))
        p.tube([base, base.lerp(Vector(c), 0.6), Vector(c) - Vector((0, 0, 0.15))], [0.1, 0.07, 0.05], sides=5, color=P['pine_bark'])
        p.blob(r, loc=c, scale=(1.3, 1.2, 0.42), subdiv=2, wobble=0.18, color=P['pine'] if i % 2 == 0 else P['pine_dark'], grad=0.3)
    p.collider((0.6, 0.6, 3.0))
    return p.finish(budget=900)


def fir_tree():
    """전나무(원뿔 침엽수). 층 넷이 처진 짙은 원뿔. 침엽수림 칸과 먼 숲. 키 7.5m."""
    p = Prop('fir_tree', seed=631, ao=(0, 1.0, 0.72))
    p.cyl(0.24, 0.16, 1.6, color=P['bark'], bevel=0.04, sides=8)
    for i, (z0, h, R) in enumerate([(1.0, 2.2, 1.8), (2.4, 2.0, 1.4), (3.7, 1.9, 1.0), (4.9, 2.6, 0.62)]):
        top = z0 + h
        p.lathe([(0, top), (R * 0.3, top - h * 0.22), (R * 0.72, top - h * 0.62), (R * 0.98, top - h * 0.94), (R * 0.86, top - h * 1.0), (R * 0.35, top - h * 0.86), (0, top - h * 0.8)],
                sides=12, color=P['pine'] if i % 2 == 0 else P['pine_dark'], wave=(0.07 + 0.02 * R, 7, i * 1.7), grad=0.22)
    p.collider((0.45, 0.45, 2.0))
    return p.finish(budget=800)


def dead_tree():
    """고사목. 꼭대기가 부러진 잿빛 줄기와 짧은 가지 둘, 줄기에 구멍. 딱따구리와 올빼미류가 쓰는 자리. 키 4.5m."""
    p = Prop('dead_tree', seed=641, ao=(0, 0.7, 0.72))
    p.tube([(0, 0, 0), (0.05, 0, 1.6), (0.1, 0.05, 3.2), (0.08, 0.05, 4.3)], [0.42, 0.32, 0.27, 0.22], sides=9, tip=False, color=P['dead'])
    p.lathe([(0.0, 4.25), (0.22, 4.25), (0.2, 4.45), (0.1, 4.38), (0.05, 4.55), (0, 4.4)], sides=9, loc=(0.08, 0.05, 0), color=P['dead'], grad=0.1)   # 부러진 끝
    for a, z, L in ((0.5, 2.6, 1.1), (3.4, 3.4, 0.8)):
        d = Vector((math.cos(a), math.sin(a), 0))
        s = Vector((0.08, 0.05, z))
        p.tube([s, s + d * L * 0.6 + Vector((0, 0, L * 0.35)), s + d * L + Vector((0, 0, L * 0.5))], [0.12, 0.08, 0.05], sides=6, color=P['dead'])
    p.perch((0.66, 0.37, 2.98))          # 아래 가지의 가운데
    p.blob(0.11, loc=(0.06, -0.3, 2.3), scale=(0.8, 0.5, 1.2), subdiv=2, wobble=0.05, color=P['bark'], ao=False, grad=0)          # 구멍
    p.blob(0.2, loc=(0.25, 0.1, 0.9), scale=(1, 0.6, 0.35), subdiv=2, wobble=0.2, color=P['moss'], ao=False, grad=0.1)            # 이끼
    p.collider((0.8, 0.8, 3.0))
    return p.finish(budget=700)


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
    ('dead_tree', dead_tree, '고사목', '숲 속에 드문드문. 손대지 않은 숲의 표시'),
    ('stump', stump, '그루터기', '빈터 칸(clearing)과 "나무 베어 팔기" 뒤'),
    ('forest_bush', forest_bush, '숲 덤불', '숲 가장자리와 아래층'),
    ('fern', fern, '고사리 포기', '숲 바닥에 흩뿌리는 작은 것'),
    ('mossy_rock', mossy_rock, '이끼 바위', '바위 칸(rock)과 계곡(valley). 걸어서 막힘'),
    ('stone_cairn', stone_cairn, '돌탑', '숲 샛길의 표지'),
    ('nest_box', nest_box, '둥지 상자', '아이템 "둥지 상자"'),
    ('path_block', path_block, '샛길 막이', '아이템 "샛길 막이"'),
]
