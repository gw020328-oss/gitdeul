"""겨울 들녘의 물건 (첫 묶음)

물건마다 함수 하나. 모두 실제 크기(미터)로, 발밑 가운데가 원점, 앞은 블렌더의 -Y(게임의 +Z)다.
빛깔은 palette.FIELD 에서만 고른다. 한 물건이 쓰는 빛깔은 두세 가지로 한다.
PROPS 의 차례가 시안표의 차례다. 이름(id)은 glb 파일 이름과 게임에서 부르는 이름이 된다.
"""
import math
from mathutils import Vector
from kit import Prop
from palette import FIELD as P


def bare_tree():
    """잎 진 나무. 논둑에 홀로 선 겨울나무. 굵은 줄기가 세 갈래로 갈라져 휘어 오르고, 끝은 둥글게 맺는다. 키 6.3m."""
    p = Prop('bare_tree', seed=11, ao=(0, 0.8, 0.7))
    rng = p.rng
    p.tube([(0, 0, -0.1), (0, 0, 0.3), (0.05, 0.02, 1.3), (0.1, 0.0, 2.2)], [0.58, 0.36, 0.3, 0.26], sides=12, tip=False, color=P['bark'])
    fork = Vector((0.1, 0.0, 2.1))
    limbs = [(0.3, 0.95, 3.6), (2.4, 0.75, 3.9), (4.3, 0.85, 3.3)]
    for k, (a, spread, L) in enumerate(limbs):
        a += rng.uniform(-0.2, 0.2)
        d = Vector((math.cos(a), math.sin(a), 0))
        s0 = fork + Vector((0, 0, k * 0.12))
        s1 = s0 + d * L * 0.28 * spread + Vector((0, 0, L * 0.22))
        s2 = s0 + d * L * 0.5 * spread + Vector((0, 0, L * 0.55))
        s3 = s0 + d * L * 0.6 * spread + Vector((0, 0, L * 0.95))
        p.tube([s0, s1, s2, s3], [0.24, 0.17, 0.12, 0.07], sides=9, color=P['bark'])
        for j, (f0, f1, side) in enumerate(((0, 1, 1), (1, 2, -1), (2, 3, 1))):     # 잔가지 셋: 바깥으로 휘어 오른다
            st = [s0, s1, s2, s3][f0].lerp([s0, s1, s2, s3][f1], 0.5)
            b2 = a + side * rng.uniform(0.7, 1.1)
            dd = Vector((math.cos(b2), math.sin(b2), 0))
            l = (1.3 - j * 0.3) * rng.uniform(0.85, 1.1)
            p.tube([st, st + dd * l * 0.45 + Vector((0, 0, l * 0.25)), st + dd * l * 0.7 + Vector((0, 0, l * 0.75))], [0.1 - j * 0.015, 0.07 - j * 0.01, 0.045], sides=7, color=P['bark'])
    return p.finish(budget=2000)


def snow_pine():
    """눈 얹힌 소나무. 처진 가지 층 넷과 그 위의 눈. 키 6.6m."""
    p = Prop('snow_pine', seed=21, ao=(0, 1.2, 0.7))
    p.cyl(0.24, 0.16, 1.6, color=P['bark'], bevel=0.05, sides=9)
    tiers = [(1.0, 2.0, 1.7), (2.1, 1.9, 1.35), (3.2, 1.8, 1.0), (4.2, 1.7, 0.66), (5.2, 1.4, 0.36)]
    for i, (z0, h, R) in enumerate(tiers):
        top = z0 + h
        ph = i * 1.7
        p.lathe([(0, top), (R * 0.3, top - h * 0.22), (R * 0.72, top - h * 0.62), (R * 0.98, top - h * 0.94), (R * 0.86, top - h * 1.0), (R * 0.35, top - h * 0.86), (0, top - h * 0.8)],
                sides=22, color=P['pine'] if i % 2 == 0 else P['pine_dark'], wave=(0.07 + 0.02 * R, 7, ph), grad=0.18)
        sr = R * 0.8
        p.lathe([(0, top + 0.06), (sr * 0.4, top - h * 0.22 + 0.06), (sr * 0.78, top - h * 0.52 + 0.04), (sr * 0.86, top - h * 0.6), (sr * 0.55, top - h * 0.48), (0, top - h * 0.4)],
                sides=22, color=P['snow'], wave=(0.06 + 0.025 * R, 5, ph + 0.8), grad=0.05, ao=False)
    return p.finish(budget=2600)


def bush():
    """마른 덤불. 잎 진 떨기나무가 둥글게 뭉친 모양. 위에 눈이 조금. 높이 1.1m, 폭 1.7m."""
    p = Prop('bush', seed=31, ao=(0, 0.5, 0.7))
    rng = p.rng
    spots = [(0, 0, 0.5, 0.62), (0.55, 0.15, 0.36, 0.48), (-0.5, 0.2, 0.34, 0.45), (0.15, -0.45, 0.32, 0.42), (-0.2, 0.5, 0.3, 0.4)]
    for i, (x, y, z, r) in enumerate(spots):
        p.blob(r, loc=(x, y, z), scale=(1.05, 1.0, 0.82), subdiv=3, wobble=0.18, flat_bottom=-z + 0.02, color=P['shrub'] if i % 2 == 0 else P['shrub_dark'], grad=0.2)
    p.blob(0.3, loc=(0.02, 0.0, 0.98), scale=(1.2, 1.1, 0.32), subdiv=2, wobble=0.25, color=P['snow'], ao=False, grad=0.04)
    p.blob(0.18, loc=(0.6, 0.15, 0.78), scale=(1.2, 1.1, 0.35), subdiv=2, wobble=0.25, color=P['snow'], ao=False, grad=0.04)
    return p.finish(budget=1400)


def reed_clump():
    """갈대 포기. 물길 가의 마른 갈대 아홉 줄기와 둥근 이삭. 높이 1.9m."""
    p = Prop('reed_clump', seed=41, ao=(0, 0.6, 0.72))
    rng = p.rng
    for i in range(9):
        a = i / 9 * math.tau + rng.uniform(-0.3, 0.3)
        lean = rng.uniform(0.12, 0.32)
        h = rng.uniform(1.45, 1.85)
        base = Vector((math.cos(a) * 0.08, math.sin(a) * 0.08, 0))
        d = Vector((math.cos(a), math.sin(a), 0))
        mid = base + d * lean * 0.4 + Vector((0, 0, h * 0.55))
        top = base + d * lean + Vector((0, 0, h))
        p.tube([base, mid, top], [0.03, 0.024, 0.018], sides=5, tip=False, color=P['reed'], grad=0.15)
        nod = (top - mid).normalized()
        p.blob(0.08, loc=top + nod * 0.16 + d * 0.06, scale=(0.85, 0.85, 2.4), rot=(0, lean * 1.6 + 0.35, a), subdiv=1, wobble=0.15, color=P['plume'], grad=0.1, ao=False)
        if i % 2 == 0:              # 잎 하나: 줄기에서 휘어 처진다
            s = base.lerp(mid, 0.6)
            p.tube([s, s + d * 0.25 + Vector((0, 0, 0.18)), s + d * 0.5 + Vector((0, 0, 0.05))], [0.04, 0.03, 0.012], sides=4, flat=0.25, color=P['straw_dark'], grad=0.1)
    return p.finish(budget=1000)


def grass_tuft():
    """마른 풀 포기. 땅에 흩뿌리는 작은 것. 칼날 일곱 개. 높이 0.45m. 수천 개를 놓으므로 세모를 아낀다."""
    p = Prop('grass_tuft', seed=51, ao=(0, 0.3, 0.75), tint_noise=0.0)
    rng = p.rng
    cols = [P['reed'], P['straw'], P['straw_dark']]
    for i in range(7):
        a = i / 7 * math.tau + rng.uniform(-0.3, 0.3)
        d = Vector((math.cos(a), math.sin(a), 0))
        h = rng.uniform(0.3, 0.48)
        lean = rng.uniform(0.08, 0.22)
        base = d * 0.03
        p.tube([base, base + d * lean * 0.35 + Vector((0, 0, h * 0.55)), base + d * lean + Vector((0, 0, h))], [0.032, 0.024, 0.01], sides=3, flat=0.45, tip=False,
               color=cols[i % 3], grad=0.25)
    return p.finish(budget=120)


def straw_stack():
    """볏짚 낟가리(볏가리). 둥글게 쌓은 볏짚 몸통에 짚으로 엮은 고깔(용마름)을 씌운 모양. 새끼줄 한 줄, 꼭지에 눈. 높이 2.1m."""
    p = Prop('straw_stack', seed=61, ao=(0, 0.6, 0.72))
    p.lathe([(0, 0), (0.6, 0.0), (0.68, 0.1), (0.72, 0.45), (0.7, 0.95), (0.64, 1.12), (0, 1.12)],
            sides=16, color=P['straw'], wave=(0.02, 9, 0.3), grad=0.16)
    p.lathe([(0, 2.02), (0.1, 1.98), (0.32, 1.66), (0.6, 1.28), (0.8, 1.02), (0.82, 0.96), (0.7, 0.98), (0.4, 1.2), (0, 1.3)],
            sides=16, color=P['straw_dark'], wave=(0.035, 7, 1.1), grad=0.2)          # 고깔
    p.lathe([(0.71, 0.5), (0.755, 0.52), (0.755, 0.58), (0.71, 0.6)], sides=16, color=P['straw_dark'], grad=0.05)      # 새끼줄
    p.lathe([(0, 2.1), (0.16, 2.03), (0.3, 1.86), (0.38, 1.74), (0.26, 1.74), (0, 1.85)], sides=14, color=P['snow'], wave=(0.05, 4, 1.0), grad=0.04, ao=False)
    return p.finish(budget=900)


def bale_wrap():
    """곤포 사일리지. 비닐로 싼 둥근 볏짚 뭉치. 지름 1.2m, 길이 1.2m. 모서리를 크게 죽여 베개처럼 보인다."""
    p = Prop('bale_wrap', seed=71, ao=(0, 0.5, 0.78))
    p.cyl(0.6, 0.6, 1.2, loc=(0, 0.6, 0.6), rot=(math.pi / 2, 0, 0), sides=18, bevel=0.22, seg=4, color=P['wrap'], grad=0.06)
    return p.finish(budget=700)


def stone_small():
    """작은 돌. 땅에 흩뿌리는 것. 폭 0.38m."""
    p = Prop('stone_small', seed=81, ao=(0, 0.2, 0.75))
    p.blob(0.18, loc=(0, 0, 0.07), scale=(1.15, 0.95, 0.62), subdiv=3, wobble=0.22, flat_bottom=-0.06, color=P['stone'], grad=0.2)
    return p.finish(budget=160)


def stone_big():
    """큰 돌. 둑이나 물가에 두는 것. 큰 덩이와 작은 덩이, 위에 눈. 폭 1.2m."""
    p = Prop('stone_big', seed=91, ao=(0, 0.45, 0.72))
    p.blob(0.5, loc=(0, 0, 0.28), scale=(1.15, 0.95, 0.75), subdiv=3, wobble=0.2, flat_bottom=-0.26, color=P['stone'], grad=0.2)
    p.blob(0.26, loc=(0.52, -0.22, 0.14), scale=(1.1, 1.0, 0.75), subdiv=3, wobble=0.22, flat_bottom=-0.12, color=P['stone_dark'], grad=0.2)
    p.blob(0.34, loc=(-0.05, 0.02, 0.6), scale=(1.15, 0.95, 0.22), subdiv=2, wobble=0.25, color=P['snow'], ao=False, grad=0.04)
    return p.finish(budget=700)


def power_pole():
    """콘크리트 전봇대. 둑길 가에 줄지어 선다. 높이 8m, 지름 0.3m. 흰빛이 튀지 않게 따뜻한 회색으로."""
    p = Prop('power_pole', seed=101, ao=(0, 1.0, 0.72), grad=0.06)
    p.cyl(0.16, 0.11, 8.0, sides=10, bevel=0.05, color=P['concrete'])
    p.box((1.7, 0.11, 0.12), loc=(0, 0, 7.35), bevel=0.035, seg=2, color=P['wood_dark'])
    for x in (-0.7, 0.0, 0.7):          # 애자
        z = 7.47
        p.lathe([(0, z), (0.05, z), (0.07, z + 0.05), (0.05, z + 0.09), (0.07, z + 0.13), (0.04, z + 0.18), (0, z + 0.19)], sides=8, loc=(x, 0, 0), color=P['wrap'], grad=0.05, ao=False)
    p.box((1.6, 0.13, 0.05), loc=(0, 0, 7.47), bevel=0.02, seg=2, color=P['snow'], ao=False, grad=0.02)
    return p.finish(budget=700)


def bird_hide():
    """탐조대. 판을 바라보는 작은 나무 오두막. 폭 2.4m, 깊이 2.0m, 높이 2.3m. 앞벽 1.0~1.67m 에 보는 틈. 뒤는 트여 있어 들어간다.
    지금 게임의 탐조대(world3d.js 의 hideModel)와 크기와 틈의 높이가 같다."""
    p = Prop('bird_hide', seed=111, ao=(0, 0.7, 0.75), grad=0.08)
    rng = p.rng
    W, D, H = 2.4, 2.0, 2.3
    fy = -D / 2                         # 앞(블렌더 -Y)
    p.box((W, D, 0.12), loc=(0, 0, 0), bevel=0.04, seg=2, color=P['wood_dark'])
    boards = lambda z0, z1: [(z0 + i * (z1 - z0) / max(1, round((z1 - z0) / 0.3)), (z1 - z0) / max(1, round((z1 - z0) / 0.3))) for i in range(max(1, round((z1 - z0) / 0.3)))]
    for (z, h) in boards(0.12, 1.0) + boards(1.67, 2.15):      # 앞벽: 틈 아래와 위
        p.box((W - 0.1, 0.09, h - 0.03), loc=(0, fy + 0.05, z), bevel=0.03, seg=1, color=P['wood'] if rng.random() < 0.6 else P['wood_dark'])
    for sx in (-1, 1):                                          # 옆벽: 세로 널
        n = 6
        for i in range(n):
            y = fy + 0.18 + i * (D - 0.3) / n
            p.box((0.09, (D - 0.3) / n - 0.025, 2.05), loc=(sx * (W / 2 - 0.05), y + (D - 0.3) / n / 2, 0.12), bevel=0.03, seg=1, color=P['wood'] if rng.random() < 0.6 else P['wood_dark'])
    for sx in (-1, 1):                                          # 기둥
        for y in (fy + 0.08, D / 2 - 0.08):
            p.box((0.16, 0.16, 2.2), loc=(sx * (W / 2 - 0.06), y, 0.0), bevel=0.04, seg=2, color=P['wood_dark'])
    p.box((W - 0.2, 0.1, 0.08), loc=(0, fy + 0.06, 0.96), bevel=0.03, seg=1, color=P['wood_dark'])        # 틈의 턱
    roof = (0.0, 0.0, 0.0)
    tilt = math.atan2(0.25, D + 0.5)
    p.box((W + 0.4, D + 0.6, 0.14), loc=(0, 0.0, 2.2), rot=(-tilt, 0, 0), bevel=0.05, seg=2, color=P['roof'])
    p.box((W + 0.3, D + 0.45, 0.12), loc=(0, 0.02, 2.33), rot=(-tilt, 0, 0), bevel=0.06, seg=3, color=P['snow'], ao=False, grad=0.03)
    return p.finish(budget=2200)


def sotdae():
    """솟대. 긴 장대 끝에 깎은 새 한 마리. 구역을 완성하면 서는 것. 높이 3.9m. 새는 앞(+Z 게임)을 본다.
    멀리서도 새로 읽히도록 새를 실제보다 조금 크게 깎았다(몸길이 0.75m)."""
    p = Prop('sotdae', seed=121, ao=(0, 0.5, 0.75))
    p.tube([(0, 0, 0), (0.03, 0.01, 1.2), (-0.01, 0.03, 2.4), (0.02, 0.0, 3.3)], [0.09, 0.08, 0.07, 0.06], sides=8, tip=False, color=P['wood'])
    z, k = 3.42, 1.7
    p.blob(0.14 * k, loc=(0, 0, z), scale=(0.58, 1.5, 0.62), subdiv=3, wobble=0.05, color=P['wood'], grad=0.12, ao=False)         # 몸통
    p.tube([(0, -0.13 * k, z + 0.04 * k), (0, -0.19 * k, z + 0.15 * k), (0, -0.23 * k, z + 0.24 * k)], [0.055 * k, 0.048 * k, 0.046 * k], sides=8, color=P['wood'], ao=False)      # 목
    p.blob(0.075 * k, loc=(0, -0.25 * k, z + 0.27 * k), scale=(0.9, 1.15, 0.95), subdiv=3, wobble=0.04, color=P['wood'], ao=False)       # 머리
    p.tube([(0, -0.31 * k, z + 0.27 * k), (0, -0.43 * k, z + 0.25 * k)], [0.026 * k, 0.008 * k], sides=6, color=P['wood_dark'], ao=False)         # 부리
    p.box((0.2 * k, 0.22 * k, 0.035 * k), loc=(0, 0.24 * k, z + 0.02 * k), rot=(-0.35, 0, 0), bevel=0.015, seg=2, color=P['wood_dark'], ao=False)        # 꽁지
    p.cyl(0.035, 0.035, 0.16, loc=(0, 0, 3.28), color=P['wood_dark'], bevel=0.0, ao=False)        # 장대와 새를 잇는 촉
    return p.finish(budget=1100)


def fence():
    """나무 울타리 한 칸. 말뚝 셋, 가로대 둘, 위에 눈. 길이 2.0m, 높이 1.05m. 이어서 놓을 수 있게 양 끝이 원점에서 ±1.0m."""
    p = Prop('fence', seed=131, ao=(0, 0.4, 0.75))
    rng = p.rng
    for x in (-0.95, 0.0, 0.95):
        tl = (rng.uniform(-0.04, 0.04), rng.uniform(-0.04, 0.04), 0)
        p.cyl(0.065, 0.058, 1.05 + rng.uniform(-0.05, 0.05), loc=(x, 0, 0), rot=tl, sides=8, bevel=0.04, seg=2, color=P['wood_dark'])
        p.blob(0.07, loc=(x, 0, 1.08), scale=(1, 1, 0.45), subdiv=1, wobble=0.15, color=P['snow'], ao=False, grad=0.03)
    for z in (0.42, 0.82):
        p.box((2.05, 0.06, 0.1), loc=(0, -0.07, z), rot=(0, rng.uniform(-0.03, 0.03), 0), bevel=0.025, seg=2, color=P['wood'])
    p.box((1.9, 0.07, 0.035), loc=(0, -0.07, 0.92), bevel=0.015, seg=2, color=P['snow'], ao=False, grad=0.02)
    return p.finish(budget=900)


# 시안표의 차례. (id, 함수, 한국어 이름)
PROPS = [
    ('bare_tree', bare_tree, '잎 진 나무'),
    ('snow_pine', snow_pine, '눈 얹힌 소나무'),
    ('bush', bush, '마른 덤불'),
    ('reed_clump', reed_clump, '갈대 포기'),
    ('grass_tuft', grass_tuft, '마른 풀 포기'),
    ('straw_stack', straw_stack, '볏짚 낟가리'),
    ('bale_wrap', bale_wrap, '곤포 사일리지'),
    ('stone_small', stone_small, '작은 돌'),
    ('stone_big', stone_big, '큰 돌'),
    ('power_pole', power_pole, '전봇대'),
    ('bird_hide', bird_hide, '탐조대'),
    ('sotdae', sotdae, '솟대'),
    ('fence', fence, '나무 울타리'),
]
