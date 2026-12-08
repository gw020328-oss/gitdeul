"""가을 바닷가의 물건

물건마다 함수 하나. 모두 실제 크기(미터), 발밑 가운데가 원점, 앞은 블렌더의 -Y(고도의 +Z).
빛깔은 palette.COAST 에서만 고른다. 갯벌은 넓고 낮아서 작은 것을 많이 흩뿌린다. 흩뿌리는 것은 160 세모 아래로 한다.
칸 종류: 펄(mud), 모래(sand), 섞인 바닥(mixed), 갯골(creek), 모래 언덕(dune), 양식장(farmflat), 염전(saltpan).
PROPS 의 차례가 시안표의 차례다. (id, 함수, 한국어 이름, 어디에 쓰는지)
"""
import math
from mathutils import Vector
from kit import Prop, mix, smooth
from palette import COAST as P


def sea_rock():
    """갯바위. 층진 잿빛 바위 셋이 겹친 덩이. 바닷가 가장자리와 둑 아래. 폭 1.8m, 높이 1.0m."""
    p = Prop('sea_rock', seed=801, ao=(0, 0.4, 0.72))
    p.blob(0.65, loc=(0, 0, 0.42), scale=(1.1, 0.9, 0.75), subdiv=2, wobble=0.25, flat_bottom=-0.4, color=P['rock'], grad=0.25)
    p.blob(0.42, loc=(0.7, -0.2, 0.24), scale=(1.2, 0.95, 0.65), subdiv=2, wobble=0.25, flat_bottom=-0.22, color=P['rock_dark'], grad=0.2)
    p.blob(0.32, loc=(-0.6, -0.3, 0.16), scale=(1.15, 1, 0.6), subdiv=2, wobble=0.25, flat_bottom=-0.15, color=P['rock_dark'], grad=0.2)
    p.collider((1.8, 1.2, 0.95))
    return p.finish(budget=300)


def _salt_plant(p, at, stems, h, spread, leaf_top, leaves=6, t=0.013):
    """칠면초 한 포기를 p 에 더한다. 짧은 줄기가 비스듬히 서고, 줄기를 따라 통통한 곤봉 꼴 잎이 촘촘히 붙는다.
    잎은 밑은 풀빛과 흙빛, 위로 갈수록 자줏빛 붉은빛(leaf_top)."""
    rng = p.rng
    at = Vector(at)
    for i in range(stems):
        a = i / stems * math.tau + rng.uniform(-0.4, 0.4)
        d = Vector((math.cos(a), math.sin(a), 0))
        hh = h * rng.uniform(0.8, 1.05)
        L = spread * rng.uniform(0.7, 1.05)
        b0 = at + d * 0.01
        top = b0 + d * L + Vector((0, 0, hh))
        p.tube([b0, b0.lerp(top, 0.5) + Vector((0, 0, hh * 0.08)), top], [t, t * 0.85, t * 0.6], sides=3, tip=True, color=P['stem'], grad=0.0)
        for k in range(leaves):
            f = (k + 1) / (leaves + 0.5)
            s0 = b0.lerp(top, f)
            la = a + (1.1 if k % 2 else -1.1) + rng.uniform(-0.3, 0.3)
            ld = Vector((math.cos(la), math.sin(la), 0))
            ln = 0.035 + 0.01 * (1 - f)
            tip = s0 + ld * ln * 0.75 + Vector((0, 0, ln * 0.65))
            col = mix(P['salt_low'], leaf_top, smooth(0.15, 0.8, f))
            p.tube([s0, tip], [t * 0.6, t * 1.15], sides=3, tip=True, color=col, grad=0.0)       # 곤봉 꼴 잎: 끝이 통통하다
        p.tube([top - (top - b0).normalized() * 0.01, top + Vector((0, 0, 0.025))], [t * 0.7, t * 1.1], sides=3, tip=True, color=leaf_top, grad=0.0)


def saltwort():
    """칠면초 포기(첫째 꼴). 무릎 아래의 낮은 한해살이풀. 짧은 줄기 넷에 통통한 곤봉 꼴 잎이 촘촘히 붙은 떨기.
    가을빛인 자줏빛 붉은색, 밑은 풀빛과 흙빛. 폭 0.24m, 높이 0.13m. (첫 판은 원기둥 묶음, 둘째 판은 주황 산호처럼 보였다)"""
    p = Prop('saltwort', seed=811, ao=(0, 0.08, 0.72), tint_noise=0.0)
    _salt_plant(p, (0, 0, 0), 4, 0.12, 0.09, P['salt_purple'])
    return p.finish(budget=310)


def saltwort_b():
    """칠면초 포기(둘째 꼴, 아직 붉어지는 중인 포기). 잎 끝이 붉은 밤빛. 폭 0.2m, 높이 0.11m."""
    p = Prop('saltwort_b', seed=813, ao=(0, 0.08, 0.72), tint_noise=0.0)
    _salt_plant(p, (0, 0, 0), 4, 0.1, 0.08, P['salt_young'])
    return p.finish(budget=310)


def saltwort_c():
    """칠면초 포기(셋째 꼴, 짙은 자줏빛). 줄기 다섯이 넓게 퍼진 포기. 폭 0.3m, 높이 0.11m."""
    p = Prop('saltwort_c', seed=815, ao=(0, 0.08, 0.72), tint_noise=0.0)
    _salt_plant(p, (0, 0, 0), 5, 0.1, 0.12, P['salt_deep'], leaves=5)
    return p.finish(budget=310)


def saltwort_mat():
    """칠면초 무더기. 여러 포기가 뭉쳐 갯벌을 덮는 낮은 무더기(폭이 키의 네 배). 곤봉 꼴 잎이 촘촘히 모인 낮은 포기 다섯이 붙어 있다.
    갯벌에 넓게 깔 때 쓴다. 폭 0.5m, 높이 0.1m."""
    p = Prop('saltwort_mat', seed=817, ao=(0, 0.05, 0.7), tint_noise=0.0)
    rng = p.rng
    spots = [(0.0, 0.0, P['salt_purple']), (0.12, 0.05, P['salt_deep']), (-0.11, 0.07, P['salt_purple']), (0.05, -0.11, P['salt_young']), (-0.08, -0.08, P['salt_deep'])]
    for (x, y, col) in spots:
        c = Vector((x, y, 0))
        for k in range(6):                                  # 한 포기: 곤봉 꼴 잎 여섯이 밑동에서 둥글게 솟는다
            a = k / 6 * math.tau + rng.uniform(-0.3, 0.3)
            d = Vector((math.cos(a), math.sin(a), 0))
            hh = rng.uniform(0.045, 0.075)
            tip = c + d * rng.uniform(0.055, 0.085) + Vector((0, 0, hh))
            p.tube([c + d * 0.005, c + d * 0.02 + Vector((0, 0, hh * 0.45)), tip], [0.008, 0.011, 0.016], sides=3, tip=True,
                   color=P['salt_low'], color2=col, grad=0.0)
    return p.finish(budget=310)


def glasswort():
    """퉁퉁마디 포기(첫째 꼴). 마디진 통통한 줄기가 곧게 서고 마주 난 짧은 곁가지가 붙은 풀. 풀빛이 많고 끝만 붉다.
    칠면초(낮게 퍼진 자줏빛 떨기)와 꼴과 빛깔로 구별된다. 높이 0.22m."""
    p = Prop('glasswort', seed=821, ao=(0, 0.1, 0.72), tint_noise=0.0)
    _joint_stems(p, 3, 0.22, P['glasswort'], P['accent'])
    return p.finish(budget=310)


def glasswort_b():
    """퉁퉁마디 포기(둘째 꼴). 줄기 둘, 더 붉어진 끝. 높이 0.18m."""
    p = Prop('glasswort_b', seed=823, ao=(0, 0.1, 0.72), tint_noise=0.0)
    _joint_stems(p, 2, 0.18, P['glasswort'], P['saltwort'])
    return p.finish(budget=310)


def _joint_stems(p, n, h, base, tip):
    """퉁퉁마디의 줄기: 곧게 서고 마디마다 잘록하다(통통한 마디가 구슬처럼 이어진다). 가운데 마디에서 짧은 곁가지가 마주 난다.
    풀빛이 대부분이고 위 마디만 붉어진다."""
    rng = p.rng
    top_col = mix(base, tip, 0.7)
    for i in range(n):
        a = i / n * math.tau + rng.uniform(-0.3, 0.3)
        d = Vector((math.cos(a), math.sin(a), 0))
        hh = h * rng.uniform(0.85, 1.05)
        b0 = d * 0.022
        pts = [b0 + d * 0.004 * j + Vector((0, 0, hh * j / 6)) for j in range(7)]
        p.tube(pts, [0.019, 0.011, 0.02, 0.011, 0.019, 0.011, 0.014], sides=4, tip=True, color=base, color2=top_col, grad=0.0)
        if i < 2:
            mid = pts[3]
            for sgn in (-1, 1):
                sd = Vector((math.cos(a + sgn * 1.4), math.sin(a + sgn * 1.4), 0))
                q = [mid, mid + sd * 0.03 + Vector((0, 0, 0.025)), mid + sd * 0.04 + Vector((0, 0, 0.055)), mid + sd * 0.045 + Vector((0, 0, 0.08))]
                p.tube(q, [0.011, 0.016, 0.01, 0.014], sides=4, tip=True, color=base, color2=top_col, grad=0.0)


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


def _crab_hole(name, seed, hole, mound, h, pellets):
    """게 구멍 꼴 하나. 펄이 조금 솟은 낮은 둔덕 가운데에 어두운 구멍, 둘레에 게가 굴려 낸 모래 경단 몇 알.
    hole 은 구멍 지름, mound 는 둔덕 지름, h 는 둔덕 높이(미터). 구멍 바닥은 땅보다 조금 낮다."""
    p = Prop(name, seed=seed, ao=(-0.03, 0.02, 0.6), tint_noise=0.0)
    rng = p.rng
    r0, R = hole / 2, mound / 2
    # 땅 위에 솟은 둔덕 안쪽으로 구멍이 파였다. 구멍 바닥도 땅(높이 0)보다 위에 두어야 땅에 가려지지 않는다
    p.lathe([(0.0, 0.004), (r0 * 0.8, 0.004), (r0 * 0.95, h * 0.3), (r0 * 1.25, h), (R * 0.55, h * 0.85), (R * 0.8, h * 0.35), (R, 0.0), (0.0, 0.0)],
            sides=14, color=P['wood_dark'], color2=P['mud'], wave=(h * 0.25, 3, seed * 0.3), grad=0.0)          # 구멍 속은 어둡고 둔덕 위는 펄빛
    p.cyl(r0 * 0.9, r0 * 0.9, 0.004, loc=(0, 0, 0.004), sides=12, bevel=0.0, color=P['hole'], grad=0, ao=False)      # 구멍 바닥(어두운 그늘)
    for k in range(pellets):
        a = rng.uniform(0, math.tau)
        d = rng.uniform(R * 0.75, R * 1.35)
        s = rng.uniform(0.010, 0.016)
        p.blob(s, loc=(math.cos(a) * d, math.sin(a) * d, s * 0.6), scale=(1, 1, 0.8), subdiv=1, wobble=0.1, color=P['sand'] if k % 3 else P['ground_light'], grad=0)
    return p


def crab_hole():
    """게 구멍(첫째 꼴). 지름 0.12m 의 구멍이 지름 0.24m, 높이 3cm 의 낮은 펄 둔덕 가운데에. 둘레에 모래 경단 여섯.
    첫 판은 크고 똑같은 도넛 꼴이라 튀었다."""
    return _crab_hole('crab_hole', 931, 0.12, 0.24, 0.03, 6).finish(budget=300)


def crab_hole_b():
    """게 구멍(둘째 꼴, 작은 것). 구멍 0.08m, 둔덕 0.16m, 높이 2cm. 경단 넷."""
    return _crab_hole('crab_hole_b', 933, 0.08, 0.16, 0.02, 4).finish(budget=240)


def crab_hole_c():
    """게 구멍(셋째 꼴, 경단이 많이 쌓인 것). 구멍 0.1m, 둔덕 0.2m, 높이 2.5cm. 경단 열."""
    return _crab_hole('crab_hole_c', 935, 0.1, 0.2, 0.025, 10).finish(budget=310)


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
    ('saltwort_b', saltwort_b, '칠면초 포기 (어린 꼴)', '칠면초와 섞어 흩뿌림. 풀빛이 많아 무더기에 빛깔 차이를 줌'),
    ('saltwort_c', saltwort_c, '칠면초 포기 (짙은 꼴)', '칠면초와 섞어 흩뿌림. 짙은 자줏빛으로 넓게 누움'),
    ('saltwort_mat', saltwort_mat, '칠면초 무더기', '갯벌을 넓게 덮을 때. 여러 포기가 뭉친 낮은 무더기'),
    ('glasswort', glasswort, '퉁퉁마디 포기', '칠면초 사이에 섞어 흩뿌림'),
    ('glasswort_b', glasswort_b, '퉁퉁마디 포기 (붉은 꼴)', '퉁퉁마디와 섞어 흩뿌림'),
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
    ('crab_hole_b', crab_hole_b, '게 구멍 (작은 꼴)', '게 구멍과 섞어 흩뿌림'),
    ('crab_hole_c', crab_hole_c, '게 구멍 (경단 많은 꼴)', '게 구멍과 섞어 흩뿌림'),
    ('seal_rock', seal_rock, '물범 바위', '바다 가장자리. 점박이물범이 누워 쉬는 자리(perches)'),
]
