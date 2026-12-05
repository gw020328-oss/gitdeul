"""가을 바닷가의 물건

물건마다 함수 하나. 모두 실제 크기(미터), 발밑 가운데가 원점, 앞은 블렌더의 -Y(고도의 +Z).
빛깔은 palette.COAST 에서만 고른다. 갯벌은 넓고 낮아서 작은 것을 많이 흩뿌린다. 흩뿌리는 것은 160 세모 아래로 한다.
칸 종류: 펄(mud), 모래(sand), 섞인 바닥(mixed), 갯골(creek), 모래 언덕(dune), 양식장(farmflat), 염전(saltpan).
PROPS 의 차례가 시안표의 차례다. (id, 함수, 한국어 이름, 어디에 쓰는지)
"""
import math
from mathutils import Vector
from kit import Prop
from palette import COAST as P


def sea_rock():
    """갯바위. 층진 잿빛 바위 셋이 겹친 덩이. 바닷가 가장자리와 둑 아래. 폭 1.8m, 높이 1.0m."""
    p = Prop('sea_rock', seed=801, ao=(0, 0.4, 0.72))
    p.blob(0.65, loc=(0, 0, 0.42), scale=(1.1, 0.9, 0.75), subdiv=2, wobble=0.25, flat_bottom=-0.4, color=P['rock'], grad=0.25)
    p.blob(0.42, loc=(0.7, -0.2, 0.24), scale=(1.2, 0.95, 0.65), subdiv=2, wobble=0.25, flat_bottom=-0.22, color=P['rock_dark'], grad=0.2)
    p.blob(0.32, loc=(-0.6, -0.3, 0.16), scale=(1.15, 1, 0.6), subdiv=2, wobble=0.25, flat_bottom=-0.15, color=P['rock_dark'], grad=0.2)
    p.collider((1.8, 1.2, 0.95))
    return p.finish(budget=300)


def saltwort():
    """칠면초 포기. 가을 갯벌을 붉게 물들이는 염생식물. 짧은 줄기 끝에 작은 붉은 덩이가 여럿 달려 둥근 포기를 이룬다. 높이 0.25m."""
    p = Prop('saltwort', seed=811, ao=(0, 0.15, 0.78), tint_noise=0.0)
    rng = p.rng
    for i in range(6):
        a = i / 6 * math.tau + rng.uniform(-0.3, 0.3)
        r = rng.uniform(0.03, 0.09)
        h = rng.uniform(0.12, 0.22)
        p.blob(0.06, loc=(math.cos(a) * r, math.sin(a) * r, h), scale=(1, 1, 0.85), subdiv=1, wobble=0.15, color=P['saltwort'] if i % 3 else P['accent'], grad=0.2)
        p.tube([(0, 0, 0), (math.cos(a) * r * 0.9, math.sin(a) * r * 0.9, h - 0.04)], [0.012, 0.009], sides=3, tip=False, color=P['saltwort'], grad=0)
    return p.finish(budget=160)


def glasswort():
    """퉁퉁마디 포기. 마디진 통통한 줄기가 위로 갈수록 붉어지는 염생식물. 칠면초 사이에 섞는다. 끝이 둥글다. 높이 0.22m."""
    p = Prop('glasswort', seed=821, ao=(0, 0.2, 0.75), tint_noise=0.0)
    rng = p.rng
    for i in range(5):
        a = i / 5 * math.tau + rng.uniform(-0.3, 0.3)
        d = Vector((math.cos(a), math.sin(a), 0))
        h = rng.uniform(0.13, 0.21)
        top = d * 0.06 + Vector((0, 0, h))
        p.tube([d * 0.02, d * 0.035 + Vector((0, 0, h * 0.5)), top], [0.028, 0.026, 0.024], sides=5, tip=False, color=P['glasswort'] if i % 2 else P['saltwort'], grad=0.45)
        p.blob(0.026, loc=top, scale=(1, 1, 0.9), subdiv=1, wobble=0, color=P['saltwort'], ao=False, grad=0)
    return p.finish(budget=160)


def sea_aster():
    """해국 포기. 가을 바닷가 바위틈과 모래 언덕에 피는 연보랏빛 꽃. 잎 넷과 꽃 셋. 높이 0.3m."""
    p = Prop('sea_aster', seed=831, ao=(0, 0.2, 0.75), tint_noise=0.0)
    for i in range(4):
        a = i / 4 * math.tau + 0.3
        d = Vector((math.cos(a), math.sin(a), 0))
        p.blob(0.07, loc=d * 0.08 + Vector((0, 0, 0.06)), scale=(1.4, 0.8, 0.4), rot=(0, 0, a), subdiv=1, wobble=0.1, color=P['pine'], grad=0.1)
    for k in range(3):
        a = k / 3 * math.tau + 1.0
        d = Vector((math.cos(a), math.sin(a), 0))
        t = d * 0.07 + Vector((0, 0, 0.24 + 0.04 * k))
        p.tube([Vector((0, 0, 0.04)), t], [0.009, 0.008], sides=3, tip=False, color=P['pine'], grad=0)
        p.blob(0.05, loc=t + Vector((0, 0, 0.012)), scale=(1, 1, 0.45), subdiv=1, wobble=0.05, color=P['aster'], ao=False, grad=0)
        p.blob(0.018, loc=t + Vector((0, 0, 0.03)), subdiv=1, wobble=0, color=P['reed'], ao=False, grad=0)
    return p.finish(budget=200)


def coast_reed():
    """갈대 포기. 바닷가 둑과 간척지의 가을 갈대. 황금빛 줄기와 처진 이삭. 높이 2.0m."""
    p = Prop('coast_reed', seed=841, ao=(0, 0.6, 0.72))
    rng = p.rng
    for i in range(8):
        a = i / 8 * math.tau + rng.uniform(-0.3, 0.3)
        lean = rng.uniform(0.12, 0.3)
        h = rng.uniform(1.4, 1.9)
        d = Vector((math.cos(a), math.sin(a), 0))
        base = d * 0.08
        mid = base + d * lean * 0.4 + Vector((0, 0, h * 0.55))
        top = base + d * lean + Vector((0, 0, h))
        p.tube([base, mid, top], [0.03, 0.024, 0.018], sides=4, tip=False, color=P['reed'], grad=0.15)
        p.blob(0.08, loc=top + (top - mid).normalized() * 0.16 + d * 0.06, scale=(0.85, 0.85, 2.3), rot=(0, lean * 1.6 + 0.35, a), subdiv=1, wobble=0.15,
               color=P['ground_light'] if i % 2 else P['wood'], grad=0.1, ao=False)
    return p.finish(budget=420)


def dune_grass():
    """통보리사초 포기. 모래 언덕(dune)에 흩뿌리는 마른 풀. 높이 0.4m."""
    p = Prop('dune_grass', seed=851, ao=(0, 0.3, 0.75), tint_noise=0.0)
    rng = p.rng
    cols = [P['dune_grass'], P['reed'], P['glasswort']]
    for i in range(7):
        a = i / 7 * math.tau + rng.uniform(-0.3, 0.3)
        d = Vector((math.cos(a), math.sin(a), 0))
        h = rng.uniform(0.28, 0.42)
        lean = rng.uniform(0.15, 0.3)
        b = d * 0.03
        p.tube([b, b + d * lean * 0.2 + Vector((0, 0, h * 0.5)), b + d * lean * 0.6 + Vector((0, 0, h * 0.88)), b + d * lean + Vector((0, 0, h))],
               [0.04, 0.034, 0.026, 0.014], sides=3, flat=0.4, tip=True, color=cols[i % 3], grad=0.25)
    return p.finish(budget=160)


def black_pine():
    """해송(곰솔). 바닷바람에 한쪽으로 기운 검푸른 소나무. 둑 너머 방풍림. 키 7.0m. 기운 쪽은 바다 반대쪽(+X)."""
    p = Prop('black_pine', seed=861, ao=(0, 0.9, 0.72))
    p.tube([(0, 0, 0), (0.25, 0, 1.8), (0.8, 0.05, 3.6), (1.2, 0.1, 5.0)], [0.34, 0.26, 0.2, 0.16], sides=8, tip=False, color=P['bark'])
    for i, (c, r) in enumerate((((1.4, 0.1, 6.1), 1.15), ((2.1, 0.2, 5.3), 0.85), ((0.6, 0.3, 5.4), 0.8), ((1.3, -0.7, 4.9), 0.7))):
        base = Vector((1.15, 0.1, 4.8))
        p.tube([base, Vector(c) - Vector((0, 0, 0.15))], [0.09, 0.05], sides=5, color=P['bark'])
        p.blob(r, loc=c, scale=(1.35, 1.2, 0.42), subdiv=2, wobble=0.2, color=P['pine'] if i % 2 == 0 else P['pine_dark'], grad=0.3)
    p.collider((0.6, 0.6, 2.5))
    return p.finish(budget=700)


def mud_stakes():
    """갯벌 말뚝. 펄에 박힌 낡은 나무 말뚝 셋과 걸쳐진 밧줄. 바닷가의 눈길이 머무는 곳. 높이 1.2m."""
    p = Prop('mud_stakes', seed=871, ao=(0, 0.25, 0.75))
    pts = [(-0.7, 0.0, 1.15), (0.0, 0.08, 0.95), (0.7, -0.05, 1.2)]
    for i, (x, y, h) in enumerate(pts):
        p.cyl(0.08, 0.07, h, loc=(x, y, 0), rot=((i - 1) * 0.06, (1 - i) * 0.05, 0), sides=7, bevel=0.03, color=P['wood_dark'] if i % 2 else P['wood'])
    rope = [Vector((pts[0][0], pts[0][1], 0.95)), Vector((-0.35, 0.04, 0.72)), Vector((pts[1][0], pts[1][1], 0.85)), Vector((0.35, 0.0, 0.68)), Vector((pts[2][0], pts[2][1], 1.0))]
    p.tube(rope, 0.018, sides=4, tip=False, color=P['reed'], grad=0)
    p.collider((1.6, 0.2, 1.1))
    return p.finish(budget=300)


def net_floats():
    """어구 더미. 접어 쌓은 그물과 주황 부표 넷. 갯벌 체험장과 양식장 둘레. 폭 1.2m."""
    p = Prop('net_floats', seed=881, ao=(0, 0.3, 0.75))
    p.blob(0.5, loc=(0, 0, 0.2), scale=(1.2, 0.9, 0.45), subdiv=2, wobble=0.3, flat_bottom=-0.18, color=P['net'], grad=0.2)
    for i, (x, y, z) in enumerate(((0.35, -0.3, 0.16), (-0.4, -0.25, 0.14), (0.05, -0.4, 0.3), (0.55, 0.2, 0.15))):
        p.blob(0.13, loc=(x, y, z), scale=(1, 1, 0.9), subdiv=2, wobble=0.02, color=P['float'] if i % 3 else P['salt'], ao=False, grad=0.15)
    return p.finish(budget=500)


def farm_frame():
    """양식장 틀. 갯벌에 말뚝을 줄지어 박고 가로대를 건 김, 굴 양식장 한 칸. 큰 벌이 "양식장"의 모습. 길이 2.4m, 높이 0.9m."""
    p = Prop('farm_frame', seed=891, ao=(0, 0.3, 0.78))
    for x in (-1.1, 0, 1.1):
        for y in (-0.5, 0.5):
            p.cyl(0.05, 0.045, 0.9, loc=(x, y, 0), sides=6, bevel=0.02, color=P['wood'])
    for y in (-0.5, 0.5):
        p.box((2.4, 0.06, 0.06), loc=(0, y, 0.7), bevel=0.02, seg=1, color=P['wood_dark'])
    for x in (-0.6, 0.6):
        p.box((0.9, 1.05, 0.03), loc=(x, 0, 0.66), bevel=0.012, seg=1, color=P['net'])           # 걸어 둔 발
    p.collider((2.4, 1.1, 0.9))
    return p.finish(budget=500)


def salt_pile():
    """소금 더미. 염전 칸(saltpan)에 긁어모은 흰 소금 고깔과 나무 고무래. 높이 0.6m."""
    p = Prop('salt_pile', seed=901, ao=(0, 0.2, 0.85))
    p.lathe([(0, 0), (0.55, 0), (0.5, 0.08), (0.3, 0.35), (0.12, 0.55), (0, 0.6)], sides=12, color=P['salt'], wave=(0.03, 5, 0.4), grad=0.12)
    p.cyl(0.02, 0.02, 0.8, loc=(0.4, 0.45, 0.06), rot=(0, math.pi / 2 - 0.12, 0.6), sides=5, bevel=0, color=P['wood'])
    p.box((0.4, 0.05, 0.1), loc=(0.42, 0.42, 0.0), rot=(0, 0, 0.6), bevel=0.015, seg=1, color=P['wood_dark'])
    return p.finish(budget=260)


def sand_fence():
    """모래 울타리. 아이템 "모래 울타리". 대나무 발을 말뚝에 엮어 모래가 날리지 않게 한 것. 길이 1.8m, 높이 0.8m."""
    p = Prop('sand_fence', seed=911, ao=(0, 0.3, 0.75))
    rng = p.rng
    for x in (-0.85, 0, 0.85):
        p.cyl(0.04, 0.035, 0.85, loc=(x, 0.05, 0), sides=6, bevel=0.02, color=P['wood_dark'])
    n = 16
    for i in range(n):
        x = -0.85 + (i + 0.5) * 1.7 / n
        p.cyl(0.028, 0.024, 0.72 + rng.uniform(-0.05, 0.04), loc=(x, 0, 0.03), sides=4, bevel=0.01, color=P['reed'] if i % 3 else P['dune_grass'], grad=0.15)
    for z in (0.25, 0.55):
        p.box((1.76, 0.08, 0.03), loc=(0, 0, z), bevel=0.012, seg=1, color=P['wood_dark'])
    p.collider((1.8, 0.14, 0.8))
    return p.finish(budget=500)


def mud_sled():
    """뻘배. 갯벌에서 한쪽 무릎을 얹고 밀고 다니는 널배. 바닷가의 손일을 보여 주는 소품. 길이 2.0m."""
    p = Prop('mud_sled', seed=921, ao=(0, 0.15, 0.8))
    p.box((0.45, 1.9, 0.05), loc=(0, 0, 0), bevel=0.02, seg=2, color=P['wood'])
    p.prism([(-0.95, 0.03), (-1.05, 0.25), (-0.85, 0.05)], 0.45, loc=(0, 0, 0), bevel=0.01, color=P['wood'])       # 들린 앞코
    p.box((0.35, 0.5, 0.18), loc=(0, 0.45, 0.04), bevel=0.03, seg=2, color=P['wood_dark'])                       # 무릎 받침
    p.cyl(0.02, 0.02, 0.5, loc=(-0.2, 0.25, 0.22), rot=(0, math.pi / 2, 0), sides=5, bevel=0, color=P['wood_dark'])   # 손잡이
    return p.finish(budget=260)


def crab_hole():
    """게 구멍. 펄에 난 작은 구멍과 둘레에 둥글게 쌓인 펄 알갱이. 지름 0.12m(둘레까지 0.3m). 게가 드나드는 자리, 흔적으로도 씀.
    구멍 바닥은 땅보다 조금 낮고(-0.03m), 둘레 턱은 0.04m 높이다."""
    p = Prop('crab_hole', seed=931, ao=(-0.05, 0.03, 0.55), tint_noise=0.0)
    p.lathe([(0.0, -0.03), (0.055, -0.03), (0.062, 0.02), (0.09, 0.04), (0.13, 0.03), (0.16, 0.005), (0.17, 0.0), (0.0, 0.0)], sides=12, color=P['ground_dark'], grad=0.3)
    rng = p.rng
    for k in range(7):                                          # 둘레의 펄 알갱이
        a = k / 7 * math.tau + rng.uniform(-0.2, 0.2)
        r = rng.uniform(0.15, 0.2)
        p.blob(0.018, loc=(math.cos(a) * r, math.sin(a) * r, 0.008), scale=(1, 1, 0.7), subdiv=1, wobble=0.1, color=P['mud'], grad=0)
    return p.finish(budget=160)


def seal_rock():
    """물범 바위. 점박이물범이 올라와 누워 쉬는 넓적한 갯바위. 위가 완만하고 넓어 몸을 뉠 수 있다. 길이 2.5m, 높이 0.6m.
    눕는 자리는 manifest 의 perches 에 적는다(가운데 윗면)."""
    p = Prop('seal_rock', seed=941, ao=(0, 0.3, 0.72))
    p.blob(1.0, loc=(0, 0, 0.26), scale=(1.08, 0.6, 0.34), subdiv=3, wobble=0.1, flat_bottom=-0.22, color=P['rock'], grad=0.25)
    p.blob(0.42, loc=(1.05, -0.35, 0.14), scale=(1.1, 0.9, 0.5), subdiv=2, wobble=0.2, flat_bottom=-0.12, color=P['rock_dark'], grad=0.2)
    p.blob(0.32, loc=(-1.1, 0.3, 0.1), scale=(1.15, 1, 0.5), subdiv=2, wobble=0.2, flat_bottom=-0.09, color=P['rock_dark'], grad=0.2)
    p.perch((0.0, 0.0, 0.6))
    p.collider((2.5, 1.25, 0.55))
    return p.finish(budget=500)


PROPS = [
    ('sea_rock', sea_rock, '갯바위', '바닷가 가장자리와 둑 아래. 걸어서 막힘'),
    ('saltwort', saltwort, '칠면초 포기', '펄과 섞인 바닥에 많이 흩뿌림. 가을 갯벌의 붉은빛'),
    ('glasswort', glasswort, '퉁퉁마디 포기', '칠면초 사이에 섞어 흩뿌림'),
    ('sea_aster', sea_aster, '해국 포기', '바위틈과 모래 언덕에 조금씩'),
    ('coast_reed', coast_reed, '갈대 포기', '둑과 간척지(reclaim)'),
    ('dune_grass', dune_grass, '통보리사초 포기', '모래와 모래 언덕(dune)에 흩뿌림'),
    ('black_pine', black_pine, '해송', '둑 너머 방풍림'),
    ('mud_stakes', mud_stakes, '갯벌 말뚝', '펄 가장자리에 드문드문'),
    ('net_floats', net_floats, '어구 더미', '양식장과 갯벌 체험장 둘레'),
    ('farm_frame', farm_frame, '양식장 틀', '양식장 칸(farmflat). 큰 벌이 "양식장"'),
    ('salt_pile', salt_pile, '소금 더미', '염전 칸(saltpan). 큰 벌이 "염전"'),
    ('sand_fence', sand_fence, '모래 울타리', '아이템 "모래 울타리"'),
    ('mud_sled', mud_sled, '뻘배', '펄 가장자리의 소품. 손님(갯벌 체험객) 둘레'),
    ('crab_hole', crab_hole, '게 구멍', '펄과 모래에 흩뿌림. 게가 드나드는 자리, 흔적'),
    ('seal_rock', seal_rock, '물범 바위', '바다 가장자리. 점박이물범이 누워 쉬는 자리(perches)'),
]
