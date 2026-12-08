"""겨울 들녘의 물건 (첫 묶음)

물건마다 함수 하나. 모두 실제 크기(미터)로, 발밑 가운데가 원점, 앞은 블렌더의 -Y(게임의 +Z)다.
빛깔은 palette.FIELD 에서만 고른다. 한 물건이 쓰는 빛깔은 두세 가지로 한다.
PROPS 의 차례가 시안표의 차례다. 이름(id)은 glb 파일 이름과 게임에서 부르는 이름이 된다.
"""
import math
from mathutils import Vector
from kit import Prop
from palette import FIELD as P, ROOM as R


def bare_tree():
    """잎 진 나무. 논둑에 홀로 선 겨울나무. 굵은 줄기가 세 갈래로 갈라져 휘어 오르고, 끝은 둥글게 맺는다. 키 6.3m."""
    p = Prop('bare_tree', seed=11, ao=(0, 0.8, 0.7))
    rng = p.rng
    p.tube([(0, 0, 0.0), (0, 0, 0.3), (0.05, 0.02, 1.3), (0.1, 0.0, 2.2)], [0.58, 0.36, 0.3, 0.26], sides=12, tip=False, color=P['bark'])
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
    p.collider((0.6, 0.6, 2.5))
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
                sides=16, color=P['pine'] if i % 2 == 0 else P['pine_dark'], wave=(0.07 + 0.02 * R, 7, ph), grad=0.18)
        sr = R * 0.8
        p.lathe([(0, top + 0.06), (sr * 0.4, top - h * 0.22 + 0.06), (sr * 0.78, top - h * 0.52 + 0.04), (sr * 0.86, top - h * 0.6), (sr * 0.55, top - h * 0.48), (0, top - h * 0.4)],
                sides=16, color=P['snow'], wave=(0.06 + 0.025 * R, 5, ph + 0.8), grad=0.05, ao=False)
    p.collider((0.45, 0.45, 2.0))
    return p.finish(budget=1600)


def pine_far():
    """먼 숲의 소나무. 멀리만 보이므로 층 셋, 둘레 여섯 모로 줄였다. 윤곽과 눈 빛깔만 가까운 소나무와 같다. 키 6.6m, 세모 200 남짓."""
    p = Prop('pine_far', seed=23, ao=(0, 1.0, 0.75), tint_noise=0.0)
    p.cyl(0.22, 0.16, 1.4, color=P['bark'], bevel=0.0, sides=5)
    for i, (z0, h, R) in enumerate([(1.0, 2.6, 1.6), (2.6, 2.3, 1.15), (4.1, 2.5, 0.7)]):
        top = z0 + h
        p.lathe([(0, top), (R * 0.55, top - h * 0.5), (R, top - h * 0.95), (0, top - h * 0.8)], sides=6, color=P['pine'], grad=0.2, rot=(0, 0, i * 0.5))
        p.lathe([(0, top + 0.05), (R * 0.42, top - h * 0.38), (R * 0.2, top - h * 0.3), (0, top - h * 0.25)], sides=6, color=P['snow'], grad=0.04, ao=False, rot=(0, 0, i * 0.5))
    return p.finish(budget=300)


def bush():
    """마른 덤불(싸리 같은 떨기나무). 밑동에서 가는 가지가 촘촘히 부채처럼 퍼지고, 가지 끝이 둥근 윤곽을 이룬다.
    가지가 보여야 돌로 읽히지 않는다(첫 판은 둥근 덩이라 돌처럼 보였다). 높이 1.1m, 폭 1.5m."""
    p = Prop('bush', seed=31, ao=(0, 0.45, 0.72))
    rng = p.rng
    for i in range(17):
        a = i / 17 * math.tau + rng.uniform(-0.2, 0.2)
        d = Vector((math.cos(a), math.sin(a), 0))
        lean = rng.uniform(0.45, 0.75)
        h = rng.uniform(0.75, 1.1) * (1 - 0.25 * lean)
        b0 = d * 0.05
        m = b0 + d * lean * 0.3 + Vector((0, 0, h * 0.45))
        t = b0 + d * lean * 0.7 + Vector((0, 0, h))
        p.tube([b0, m, t], [0.035, 0.024, 0.012], sides=4, color=P['bark'] if i % 3 else P['shrub'], grad=0.2)
        for side in (-1, 1):           # 잔가지 둘: 둥근 윤곽을 채운다
            b2 = a + side * rng.uniform(0.45, 0.8)
            dd = Vector((math.cos(b2), math.sin(b2), 0))
            s0 = m.lerp(t, rng.uniform(0.1, 0.5))
            p.tube([s0, s0 + dd * 0.2 + Vector((0, 0, 0.16)), s0 + dd * 0.3 + Vector((0, 0, 0.34))], [0.018, 0.012, 0.007], sides=3, color=P['shrub'], grad=0.1)
        if i % 3 == 0:                 # 가지에 남은 마른 잎 몇 장
            p.blob(0.04, loc=m.lerp(t, 0.7), scale=(1.4, 1.0, 0.5), subdiv=1, wobble=0.2, color=P['reed'], grad=0.0, ao=False)
    p.blob(0.3, loc=(0, 0, 0.0), scale=(1.4, 1.2, 0.12), subdiv=2, wobble=0.3, color=P['shrub'], grad=0.0)          # 밑동의 마른 잎 (얕게)
    for k, (x, y, z) in enumerate(((0.25, 0.1, 0.95), (-0.3, -0.15, 0.85))):
        p.blob(0.11, loc=(x, y, z), scale=(1.4, 1.2, 0.35), subdiv=2, wobble=0.25, color=P['snow'], ao=False, grad=0.03)
    return p.finish(budget=1000)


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
    """마른 풀 포기. 땅에 흩뿌리는 작은 것. 넓은 잎 일곱 장이 둥글게 휘어 처진다. 높이 0.36m. 수천 개를 놓으므로 세모를 아낀다.
    첫 판은 잎이 곧고 끝이 뾰족해 눈높이에서 가시처럼 보였다."""
    p = Prop('grass_tuft', seed=51, ao=(0, 0.3, 0.75), tint_noise=0.0)
    rng = p.rng
    cols = [P['reed'], P['straw'], P['straw_dark']]
    for i in range(7):
        a = i / 7 * math.tau + rng.uniform(-0.3, 0.3)
        d = Vector((math.cos(a), math.sin(a), 0))
        h = rng.uniform(0.24, 0.36)
        lean = rng.uniform(0.12, 0.22)
        base = d * 0.03
        p.tube([base, base + d * lean * 0.2 + Vector((0, 0, h * 0.5)), base + d * lean * 0.6 + Vector((0, 0, h * 0.88)), base + d * lean + Vector((0, 0, h))], [0.045, 0.038, 0.03, 0.016], sides=3, flat=0.4, tip=True,
               color=cols[i % 3], grad=0.25)
    return p.finish(budget=160)


def _stack(name, seed, h=1.0, w=1.0, lean=0.0, snow=1, bands=2):
    """볏짚 낟가리 꼴 하나. h, w 는 키와 폭의 배율, lean 은 전체 기울기(라디안), snow 는 눈의 양(0 없음, 1 꼭지, 2 많이), bands 는 새끼줄 수."""
    p = Prop(name, seed=seed, ao=(0, 0.6, 0.72))
    prof = [(0, 0), (0.74, 0.0), (0.84, 0.16), (0.87, 0.55), (0.82, 1.05), (0.68, 1.45), (0.46, 1.78), (0.22, 1.98), (0, 2.04)]
    p.lathe([(r * w, z * h) for r, z in prof], sides=14, color=P['straw'], wave=(0.035, 7, seed * 0.1), grad=0.22)
    for z, r in ((0.62, 0.875), (1.22, 0.765), (0.95, 0.83))[:bands]:          # 새끼줄
        p.lathe([((r - 0.01) * w, (z - 0.035) * h), ((r + 0.03) * w, (z - 0.015) * h), ((r + 0.03) * w, (z + 0.015) * h), ((r - 0.01) * w, (z + 0.035) * h)], sides=14, color=P['straw_dark'], grad=0.0)
    top = 2.04 * h
    p.lathe([(0, top + 0.26), (0.07, top + 0.21), (0.2, top + 0.01), (0.4, top - 0.24), (0.46, top - 0.32), (0.34, top - 0.29), (0, top - 0.09)],
            sides=12, color=P['straw_dark'], wave=(0.035, 5, 0.9), grad=0.15)                                     # 주저리
    p.blob(0.06, loc=(0, 0, top + 0.27), scale=(1, 1, 1.4), subdiv=2, wobble=0.1, color=P['straw_dark'], ao=False)            # 꼭지 매듭
    if snow >= 1:
        k = 1.0 if snow == 1 else 1.45
        p.lathe([(0, top + 0.1), (0.14 * k, top + 0.04), (0.3 * k, top - 0.14 * k), (0.36 * k, top - 0.22 * k), (0.24 * k, top - 0.2 * k), (0, top - 0.06)], sides=12, color=P['snow'], wave=(0.03, 4, 2.0), grad=0.03, ao=False)
    if snow >= 2:                                                                     # 바람 받이 쪽 어깨에 쌓인 눈
        p.blob(0.42, loc=(-0.66 * w, 0.15, 1.38 * h), scale=(0.55, 1.15, 0.28), rot=(0, 0.75, 0.2), subdiv=2, wobble=0.25, color=P['snow'], ao=False, grad=0.03)
    if lean:
        p.tilt_all(ry=lean)
    p.collider((1.6 * w, 1.6 * w, 2.0 * h))
    return p


def straw_stack():
    """볏짚 낟가리(첫째 꼴). 볏짚을 둥글고 높게 쌓아 위로 갈수록 좁히고, 꼭대기에 짚으로 엮은 작은 고깔(주저리)을 씌운 것. 꼭지에 눈. 높이 2.3m, 폭 1.7m."""
    return _stack('straw_stack', 61).finish(budget=700)


def straw_stack_b():
    """볏짚 낟가리(둘째 꼴). 낮고 넓게 쌓았고 눈이 많이 얹혔다. 새끼줄 한 줄. 높이 1.8m, 폭 2.0m."""
    return _stack('straw_stack_b', 62, h=0.8, w=1.18, snow=2, bands=1).finish(budget=900)


def straw_stack_c():
    """볏짚 낟가리(셋째 꼴). 높고 좁게 쌓아 한쪽으로 조금 기울었다. 눈 없음, 새끼줄 셋. 높이 2.5m."""
    return _stack('straw_stack_c', 63, h=1.1, w=0.88, lean=0.09, snow=0, bands=3).finish(budget=800)


def _sheaves(name, seed, n=7, tilt=0.32, ring=0.38, h=1.0, lean=0.0, snow=1, mix=0.5):
    """볏단 세움 꼴 하나. 묶은 볏단 n 개를 서로 기대어 고깔처럼 세운 것. tilt 는 볏단의 기울기, ring 은 밑동 둘레의 반지름,
    lean 은 전체가 한쪽으로 기운 정도, snow 는 눈의 양(0 없음, 1 꼭지, 2 꼭지와 어깨), mix 는 볏단 빛깔 섞임."""
    p = Prop(name, seed=seed, ao=(0, 0.5, 0.75))
    rng = p.rng
    for i in range(n):
        a = i / n * math.tau + rng.uniform(-0.15, 0.15)
        tl = tilt + rng.uniform(-0.05, 0.05)
        hk = h * rng.uniform(0.94, 1.06)
        prof = [(0.0, 0.0), (0.15, 0.0), (0.16, 0.08), (0.1, 0.5), (0.085, 0.62), (0.11, 0.72), (0.15, 1.05), (0.1, 1.2), (0, 1.26)]
        loc = (math.cos(a) * ring, math.sin(a) * ring, 0)
        col = P['straw'] if rng.random() < mix else P['reed']
        p.lathe([(r, z * hk) for r, z in prof], sides=8, loc=loc, rot=(0, -tl, a), color=col, grad=0.22, wave=(0.02, 4, i))
        p.lathe([(0.095, 0.56 * hk), (0.11, 0.58 * hk), (0.11, 0.63 * hk), (0.095, 0.65 * hk)], sides=8, loc=loc, rot=(0, -tl, a), color=P['straw_dark'], grad=0.0)   # 묶은 끈
    top = 1.26 * h * math.cos(tilt) - 0.06
    if snow >= 1:
        p.blob(0.15 + 0.07 * (snow - 1), loc=(0, 0, top - 0.02 * (snow - 1)), scale=(1.2, 1.2, 0.42 + 0.08 * (snow - 1)), subdiv=2, wobble=0.25, color=P['snow'], ao=False, grad=0.03)
    if lean:
        p.tilt_all(rx=lean * 0.4, ry=lean)
    p.sit()
    return p


def straw_sheaves():
    """볏단 세움(첫째 꼴). 묶은 볏단 일곱을 서로 기대어 고깔처럼 세운 것. 가을걷이 뒤 논에서 말리는 모습. 꼭지에 눈. 높이 1.3m."""
    return _sheaves('straw_sheaves', 65).finish(budget=700)


def straw_sheaves_b():
    """볏단 세움(둘째 꼴). 볏단 다섯, 가파르게 세웠고 눈이 없다. 빛깔이 옅다. 높이 1.25m."""
    return _sheaves('straw_sheaves_b', 66, n=5, tilt=0.24, ring=0.3, h=0.96, snow=0, mix=0.25).finish(budget=600)


def straw_sheaves_c():
    """볏단 세움(셋째 꼴). 볏단 아홉을 넓게 둘러 세웠고 눈이 꼭지와 어깨에 많이 얹혔다. 높이 1.2m, 폭 1.3m."""
    return _sheaves('straw_sheaves_c', 67, n=9, tilt=0.4, ring=0.48, snow=2, mix=0.7).finish(budget=1000)


def straw_sheaves_d():
    """볏단 세움(넷째 꼴). 볏단 여섯이 바람에 한쪽으로 기울었다. 꼭지에 눈 조금. 높이 1.2m."""
    return _sheaves('straw_sheaves_d', 68, n=6, tilt=0.3, ring=0.34, lean=0.26, snow=1, mix=0.4).finish(budget=700)


def bale_wrap():
    """곤포 사일리지. 비닐로 싼 둥근 볏짚 뭉치. 지름 1.2m, 길이 1.2m. 모서리를 크게 죽여 베개처럼 보인다."""
    p = Prop('bale_wrap', seed=71, ao=(0, 0.5, 0.78))
    p.cyl(0.6, 0.6, 1.2, loc=(0, 0.6, 0.6), rot=(math.pi / 2, 0, 0), sides=18, bevel=0.22, seg=4, color=P['wrap'], grad=0.06)
    p.collider((1.2, 1.2, 1.2), loc=(0, 0, 0))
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
    p.collider((1.3, 0.95, 0.65))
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
    p.collider((0.3, 0.3, 7.4))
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
    p.collider((W, 0.14, 2.2), loc=(0, fy + 0.07, 0))                    # 앞벽
    for sx in (-1, 1):
        p.collider((0.14, D, 2.2), loc=(sx * (W / 2 - 0.07), 0, 0))      # 옆벽. 뒤는 트여 있어 들어간다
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



# ---------------- 지은 것 (웹 판에서 코드로 짓던 것을 같은 느낌의 glb 로) ----------------
def _t(p, w, h, d, x, y, z, color, rad=0.06, rx=0.0, ry=0.0, rz=0.0, **kw):
    """집 세션(objects3d.js)의 자리 적기를 그대로 옮긴다. three.js 의 (x, 가운데 높이 y, 앞이 +z) 를 블렌더의 (x, -z, 바닥 높이) 로."""
    return p.box((w, d, h), loc=(x, -z, y - h / 2), rot=(rx, rz, -ry), bevel=rad, seg=2, color=color, **kw)


def farm_hut():
    """농막(바깥). 집 세션이 둥글고 매끈하게 다시 지은 모습(gitdeul_house 19783b0 의 objects3d.js 의 house)을 따랐다.
    벽 2.4 x 1.8m, 처마 2.25m, 용마루 3.2m. 앞(문)은 게임의 +Z. 창과 문 옆 등은 gd_glow 재질이라 밤에 불빛을 켤 수 있다.
    빼거나 줄인 것: 연기(움직이는 것이라 게임 쪽에서), 장작 잘린 면의 결, 박공의 얇은 판(두툼한 덩어리로)."""
    p = Prop('farm_hut', seed=141, ao=(0, 0.5, 0.78), grad=0.1)
    T = lambda *a, **k: _t(p, *a, **k)
    T(2.7, .22, 2.1, 0, .11, 0, R['stone'], .09)                                          # 바닥 돌
    T(2.42, .8, 1.82, 0, .6, 0, R['board'], .07)                                           # 아래 널판 벽
    T(2.36, 1.32, 1.76, 0, 1.6, 0, R['plaster'], .08)                                      # 위 회벽
    for sx in (-1, 1):
        for z in (.9, -.9):
            T(.16, 2.16, .16, sx * 1.2, 1.18, z, R['post'], .06)                           # 모서리 기둥
    for z in (.9, -.9):
        T(2.56, .16, .17, 0, 2.2, z, R['post'], .06)                                       # 도리
        T(2.5, .07, .07, 0, 1.0, z * 1.01, R['trim'], .03)                                 # 널판과 회벽 사이 띠
    for sx in (-1, 1):
        T(.17, .16, 1.96, sx * 1.2, 2.2, 0, R['post'], .06)
    for sx in (-1, 1):                                                                      # 박공: 회벽 세모(두툼하게)
        p.box((.12, 1.72, .55), loc=(sx * 1.16, 0, 2.28), rot=(0, 0, 0), bevel=.04, seg=1, color=R['plaster'])
    run, rise = 1.3, .88
    L, sl = math.hypot(run, rise), math.atan2(rise, run)
    for s in (-1, 1):                                                                       # 지붕 두 장과 눈 방석
        T(3.0, .2, L + .1, 0, 2.3 + rise / 2 + .04, s * run / 2, R['roof'], .09, rx=s * sl)
        T(2.92, .14, L - .02, 0, 2.3 + rise / 2 + .17, s * (run / 2 - .01), P['snow'], .07, rx=s * sl, ao=False, grad=.03)
        p.cyl(.075, .075, 2.86, loc=(-1.43, s * -(run + .02), 2.27), rot=(0, math.pi / 2, 0), sides=10, bevel=.03, color=P['snow'], ao=False)    # 처마 끝 눈
    T(3.06, .14, .26, 0, 2.3 + rise + .1, 0, P['snow'], .07, ao=False)                       # 용마루
    def win(x, z, f):
        T(.56, .5, .05, x, 1.45, z + f * .005, R['glass'], .02, glow=True)
        T(.72, .09, .1, x, 1.74, z + f * .04, R['trim'], .04)
        T(.8, .08, .18, x, 1.17, z + f * .07, R['trim'], .04)
        for sx in (-1, 1):
            T(.09, .62, .1, x + sx * .32, 1.45, z + f * .04, R['trim'], .04)
        T(.05, .5, .06, x, 1.45, z + f * .03, R['trim'], .02)
        T(.56, .05, .06, x, 1.45, z + f * .03, R['trim'], .02)
    win(-.75, .9, 1); win(.75, .9, 1); win(-.15, -.9, -1)
    for i in range(3):                                                                      # 문
        T(.25, 1.76, .07, (i - 1) * .255, 1.03, .93, R['door2'] if i == 1 else R['door'], .03)
    for y in (.42, 1.62):
        T(.74, .1, .05, 0, y, .975, R['door2'], .025)
    for sx in (-1, 1):
        T(.11, 1.96, .12, sx * .44, 1.06, .94, R['trim'], .045)
    T(1.04, .12, .12, 0, 2.02, .94, R['trim'], .05)
    T(1.2, .08, .52, 0, 2.17, 1.12, R['trim'], .04, rx=.3)                                  # 차양
    T(1.12, .06, .44, 0, 2.23, 1.11, P['snow'], .03, rx=.3, ao=False)
    p.blob(.04, loc=(.26, -.99, 1.05), subdiv=2, wobble=0, color=R['brass'], ao=False)      # 손잡이
    T(.13, .19, .13, .66, 1.8, 1.02, R['fire'], .05, glow=True)                             # 문 옆 등
    T(.17, .05, .17, .66, 1.92, 1.02, R['iron'], .025)
    T(1.0, .12, .44, 0, .06, 1.22, R['stone'], .06); T(.66, .09, .3, .06, .045, 1.58, R['stone'], .045)      # 디딤돌
    p.cyl(.09, .09, 1.0, loc=(-.78, .44, 2.75), sides=10, bevel=.02, color=R['iron'])     # 연통
    T(.26, .07, .26, -.78, 3.78, -.44, R['iron'], .035)
    rr = p.rng                                                                              # 문 오른쪽 장작더미
    for row, (n, r0) in enumerate(((4, .075), (3, .075), (2, .07))):
        for i in range(n):
            x, y, q = .7 + (i - (n - 1) / 2) * .155, .24 + r0 + row * .13, r0 * (.92 + rr.random() * .16)
            ln = .32 + rr.random() * .04
            p.cyl(q, q, ln, loc=(x, -(1.14 - ln / 2), y), rot=(math.pi / 2, 0, 0), sides=9, bevel=.02, color=R['log'])
            p.cyl(q * .8, q * .8, .012, loc=(x, -(1.14 + ln / 2) + .002, y), rot=(math.pi / 2, 0, 0), sides=9, bevel=0, color=R['log_end'], ao=False)
    T(.72, .06, .38, .7, .2, 1.14, R['trim'], .03)
    T(.66, .14, .54, -1.62, .07, .5, R['stone'], .07)                                       # 장독대
    for (x, z, k) in ((-1.75, .4, 1.1), (-1.5, .6, .86), (-1.72, .67, .72)):
        prof = [(0, 0), (.11, 0), (.16, .03), (.2, .12), (.215, .2), (.2, .29), (.15, .35), (.11, .37), (.11, .39), (0, .39)]
        p.lathe([(r * k, z0 * k + .14) for r, z0 in prof], sides=14, loc=(x, -z, 0), color=R['jar'], grad=.2)
        p.lathe([(r * k, z0 * k + .14 + .39 * k) for r, z0 in [(0, .07), (.07, .065), (.12, .04), (.135, .01), (.13, 0), (0, 0)]], sides=14, loc=(x, -z, 0), color=P['snow'], ao=False, grad=.03)
    p.collider((2.5, 1.9, 2.3))
    p.collider((.76, .44, .7), loc=(.7, -1.14, 0))
    p.collider((.68, .6, .6), loc=(-1.62, -.5, 0))
    return p.finish(budget=4500)


def greenhouse():
    """작은 비닐하우스(단동). 폭 2.6m, 높이 2.0m, 길이 2.8m. 반달 모양 비닐 지붕에 갈빗대 다섯, 앞에 문틀. 비닐은 젖빛 흰색 무광(속이 비치지 않음).
    지붕에 눈이 조금. 웹 판 objects3d.js 의 greenhouse 와 크기가 같다."""
    p = Prop('greenhouse', seed=151, ao=(0, 0.5, 0.8), grad=0.06)
    W, H, Lg = 2.6, 2.0, 2.8
    prof = []
    for i in range(13):
        a = math.pi * i / 12
        prof.append((math.cos(a) * W / 2, math.sin(a) * (H - .35) + .35))
    # 비닐: 반달 단면을 길이 방향으로 밀어낸 덩어리(앞뒤 막힘)
    import bmesh
    bm = bmesh.new()
    rings = []
    for yy in (-Lg / 2, Lg / 2):
        ring = [bm.verts.new((x, yy, z)) for x, z in [(W / 2, 0)] + prof + [(-W / 2, 0)]]
        rings.append(ring)
    nn = len(rings[0])
    for k in range(nn - 1):
        bm.faces.new((rings[0][k], rings[0][k + 1], rings[1][k + 1], rings[1][k]))
    bm.faces.new(list(reversed(rings[0])))
    bm.faces.new(rings[1])
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
    bmesh.ops.bevel(bm, geom=[e for e in bm.edges if abs(abs(e.verts[0].co.y) - Lg / 2) < 1e-4 and abs(abs(e.verts[1].co.y) - Lg / 2) < 1e-4], offset=.06, segments=2, profile=.5, affect='EDGES', clamp_overlap=True)
    p.add(bm, R['vinyl'], grad=.08)
    for yy in (-1.38, -.69, 0, .69, 1.38):                                                # 갈빗대
        pts = [(x * 1.012, yy, z * 1.01 + .005) for x, z in [(W / 2, 0)] + prof + [(-W / 2, 0)]]
        p.tube(pts, .035, sides=5, tip=False, color=R['rib'], grad=.05)
    fy = -Lg / 2 - .02                                                                     # 앞 문틀과 문
    for sx in (-1, 1):
        p.box((.08, .08, 1.75), loc=(sx * .45, fy, 0), bevel=.025, seg=1, color=R['trim'])
    p.box((.98, .08, .08), loc=(0, fy, 1.72), bevel=.025, seg=1, color=R['trim'])
    p.box((.82, .03, 1.66), loc=(0, fy + .01, .03), bevel=.012, seg=1, color=R['vinyl'])
    p.blob(.5, loc=(0, 0, H - .06), scale=(1.1, 2.75, .16), subdiv=2, wobble=.2, color=P['snow'], ao=False, grad=.02)       # 지붕 꼭대기의 눈
    p.collider((W, Lg, H))
    return p.finish(budget=1200)


def pavilion():
    """정자. 바닥 2.4m 네모, 마루 높이 0.45m, 둥근 기둥 넷, 처마가 살짝 들린 지붕(끝 3.5m), 지붕에 눈. 안으로 걸어 들어간다(충돌은 기둥만)."""
    p = Prop('pavilion', seed=161, ao=(0, 0.5, 0.78))
    S = 2.4
    p.box((S, S, .3), loc=(0, 0, 0), bevel=.06, seg=2, color=P['stone'])                 # 기단
    p.box((S - .2, S - .2, .12), loc=(0, 0, .3), bevel=.04, seg=2, color=P['wood'])      # 마루
    p.box((.9, .35, .15), loc=(0, -S / 2 - .1, 0), bevel=.04, seg=2, color=P['stone'])   # 디딤돌
    for sx in (-1, 1):
        for sy in (-1, 1):
            p.cyl(.1, .085, 2.1, loc=(sx * .95, sy * .95, .4), sides=10, bevel=.03, color=P['wood_dark'])
    for sy in (-1, 1):                                                                      # 창방
        p.box((2.1, .14, .16), loc=(0, sy * .95, 2.36), bevel=.04, seg=2, color=P['wood_dark'])
        p.box((.14, 2.1, .16), loc=(sy * .95, 0, 2.36), bevel=.04, seg=2, color=P['wood_dark'])
    # 지붕: 네 귀가 들린 둥근 고깔. 옆모습을 돌리고 네 귀만 올린다
    import bmesh
    prof = [(0, 3.5), (.35, 3.32), (.95, 2.95), (1.55, 2.62), (1.95, 2.52), (2.02, 2.47), (1.9, 2.42), (1.3, 2.52), (0, 2.75)]
    for (prf, col, off, ao) in ((prof, P['roof'], 0, True), ([(0, 3.57), (.35, 3.39), (.85, 3.05), (1.2, 2.86), (1.0, 2.86), (0, 3.1)], P['snow'], 0, False)):
        bm = bmesh.new()
        rings = []
        for r, z in prf:
            if r < 1e-4:
                rings.append([bm.verts.new((0, 0, z))])
                continue
            ring = []
            for k in range(24):
                a = k / 24 * math.tau + math.pi / 4
                sq = 1 / max(abs(math.cos(a)), abs(math.sin(a))) ** .6          # 네모에 가깝게
                corner = abs(math.cos(2 * (a - math.pi / 4)))                      # 귀(대각선)에서 1
                lift = (r / 2.02) ** 3 * .22 * corner ** 4
                ring.append(bm.verts.new((math.cos(a) * r * sq * .92, math.sin(a) * r * sq * .92, z + lift)))
            rings.append(ring)
        for i in range(len(rings) - 1):
            A, B = rings[i], rings[i + 1]
            for k in range(24):
                if len(A) == 1:
                    bm.faces.new((A[0], B[k], B[(k + 1) % 24]))
                elif len(B) == 1:
                    bm.faces.new((A[k], A[(k + 1) % 24], B[0]))
                else:
                    bm.faces.new((A[k], A[(k + 1) % 24], B[(k + 1) % 24], B[k]))
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
        p.add(bm, col, ao=ao, grad=.12 if ao else .03)
    for sx in (-1, 1):
        for sy in (-1, 1):
            p.collider((.22, .22, 2.6), loc=(sx * .95, sy * .95, 0))
    return p.finish(budget=1600)


def stone_wall():
    """돌담 한 칸. 둥근 돌을 두 켜로 쌓고 위에 눈. 길이 1.7m(칸의 한 변), 높이 0.65m, 두께 0.45m. 이어서 놓을 수 있게 양 끝이 원점에서 ±0.85m."""
    p = Prop('stone_wall', seed=171, ao=(0, 0.3, 0.72))
    rng = p.rng
    for row in range(2):
        n = 6 if row == 0 else 5
        for i in range(n):
            x = -.85 + (i + .5 + (.0 if row == 0 else .5)) * 1.7 / 6
            r = rng.uniform(.15, .19) * (1 if row == 0 else .9)
            p.blob(r, loc=(x, rng.uniform(-.03, .03), r * .72 + row * .27), scale=(1.15, 1.25, .78), subdiv=2, wobble=.22, color=P['stone'] if rng.random() < .6 else P['stone_dark'], grad=.2)
    p.blob(.42, loc=(0, 0, .5), scale=(1.9, .5, .16), subdiv=2, wobble=.3, color=P['snow'], ao=False, grad=.02)
    p.collider((1.7, .45, .65))
    return p.finish(budget=1100)


def water_gate():
    """물꼬. 논둑을 터서 물을 대는 작은 나무 수문. 말뚝 둘, 위 가로대, 가운데 널빤지, 둘레에 돌 몇 개. 폭 0.5m, 높이 0.4m."""
    p = Prop('water_gate', seed=181, ao=(0, 0.2, 0.75))
    for sx in (-1, 1):
        p.cyl(.04, .035, .38, loc=(sx * .17, 0, 0), sides=8, bevel=.02, color=P['wood_dark'])
    p.box((.46, .06, .05), loc=(0, 0, .35), bevel=.02, seg=2, color=P['wood'])
    p.box((.28, .04, .2), loc=(0, 0, .08), bevel=.015, seg=2, color=P['wood'])
    for (x, y, r) in ((-.27, .05, .07), (.28, -.03, .06), (.1, .12, .05)):
        p.blob(r, loc=(x, y, r * .4), scale=(1.2, 1, .7), subdiv=2, wobble=.2, color=P['stone'])
    return p.finish(budget=500)


def sign_post():
    """푯말. 말뚝 하나에 둥근 모서리의 널빤지. 글은 쓰지 않는다(게임에서 따로 얹는다). 높이 0.75m, 판 0.4 x 0.24m. 판은 앞(+Z 게임)을 본다."""
    p = Prop('sign_post', seed=191, ao=(0, 0.3, 0.75))
    p.cyl(.04, .035, .62, sides=8, bevel=.02, color=P['wood_dark'])
    p.box((.42, .045, .25), loc=(0, -.035, .46), bevel=.03, seg=2, color=P['wood'])
    p.box((.4, .05, .03), loc=(0, -.035, .715), bevel=.012, seg=2, color=P['snow'], ao=False, grad=.02)
    return p.finish(budget=300)


def reed_blind():
    """가림막. 말뚝 셋에 갈대 발을 엮어 세운 것. 사람이 숨어 이웃을 본다. 길이 1.2m, 높이 0.85m."""
    p = Prop('reed_blind', seed=201, ao=(0, 0.4, 0.75))
    rng = p.rng
    for x in (-.55, 0, .55):
        p.cyl(.035, .03, .85, loc=(x, .04, 0), sides=7, bevel=.02, color=P['wood_dark'])
    n = 16
    for i in range(n):                                                                      # 갈대 다발(세로)
        x = -.56 + (i + .5) * 1.12 / n
        h = .72 + rng.uniform(-.04, .05)
        p.cyl(.036, .03, h, loc=(x, 0, .08), sides=5, bevel=.015, color=P['reed'] if i % 3 else P['straw'], grad=.18)
    for z in (.28, .62):                                                                    # 엮은 줄
        p.box((1.16, .1, .035), loc=(0, 0, z), bevel=.015, seg=1, color=P['straw_dark'])
    p.box((1.12, .1, .035), loc=(0, 0, .82), bevel=.015, seg=2, color=P['snow'], ao=False, grad=.02)
    p.collider((1.2, .14, .85))
    return p.finish(budget=900)


# 시안표의 차례. (id, 함수, 한국어 이름)
PROPS = [
    ('bare_tree', bare_tree, '잎 진 나무'),
    ('snow_pine', snow_pine, '눈 얹힌 소나무'),
    ('pine_far', pine_far, '먼 숲 소나무'),
    ('bush', bush, '마른 덤불'),
    ('reed_clump', reed_clump, '갈대 포기'),
    ('grass_tuft', grass_tuft, '마른 풀 포기'),
    ('straw_stack', straw_stack, '볏짚 낟가리'),
    ('straw_stack_b', straw_stack_b, '볏짚 낟가리 (낮고 눈 많은 꼴)', '낟가리와 섞어 놓음'),
    ('straw_stack_c', straw_stack_c, '볏짚 낟가리 (높고 기운 꼴)', '낟가리와 섞어 놓음'),
    ('straw_sheaves', straw_sheaves, '볏단 세움'),
    ('straw_sheaves_b', straw_sheaves_b, '볏단 세움 (다섯 단, 눈 없음)', '볏단과 섞어 놓음'),
    ('straw_sheaves_c', straw_sheaves_c, '볏단 세움 (아홉 단, 눈 많음)', '볏단과 섞어 놓음'),
    ('straw_sheaves_d', straw_sheaves_d, '볏단 세움 (기운 꼴)', '볏단과 섞어 놓음'),
    ('bale_wrap', bale_wrap, '곤포 사일리지'),
    ('stone_small', stone_small, '작은 돌'),
    ('stone_big', stone_big, '큰 돌'),
    ('power_pole', power_pole, '전봇대'),
    ('bird_hide', bird_hide, '탐조대'),
    ('sotdae', sotdae, '솟대'),
    ('fence', fence, '나무 울타리'),
    ('farm_hut', farm_hut, '농막'),
    ('greenhouse', greenhouse, '비닐하우스'),
    ('pavilion', pavilion, '정자'),
    ('stone_wall', stone_wall, '돌담'),
    ('water_gate', water_gate, '물꼬'),
    ('sign_post', sign_post, '푯말'),
    ('reed_blind', reed_blind, '가림막'),
]
