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


def _cushion(name, seed, n, h, radius, base_col, tip_col, lean=0.35, thick=0.028):
    """염생식물 무더기 하나. 짧고 통통한 다육질 줄기 n 개가 촘촘히 모여 낮은 둥근 방석(돔)을 이룬다.
    가운데 줄기가 가장 높고 가장자리로 갈수록 낮게 바깥으로 눕는다. 밑은 풀빛과 흙빛, 끝은 붉다. 마디는 굵기를 번갈아 준다."""
    p = Prop(name, seed=seed, ao=(0, 0.1, 0.7), tint_noise=0.0)
    rng = p.rng
    for i in range(n):
        f = (i + 0.5) / n
        rr = radius * math.sqrt(f) * rng.uniform(0.85, 1.05)                 # 해바라기 씨 배열로 고르게
        a = i * 2.39996 + rng.uniform(-0.2, 0.2)
        d = Vector((math.cos(a), math.sin(a), 0))
        c = d * rr * 0.55
        hh = h * (1 - 0.55 * (rr / radius) ** 2) * rng.uniform(0.85, 1.1)   # 가운데가 높은 둥근 방석
        out = d * (lean * rr + 0.01)
        top = c + out + Vector((0, 0, hh))
        mid = c + out * 0.45 + Vector((0, 0, hh * 0.55))
        t = thick * rng.uniform(0.85, 1.15)
        cap = top + (top - mid).normalized() * t * 0.6
        bend = Vector((rng.uniform(-1, 1), rng.uniform(-1, 1), 0)) * t * 0.6
        q1, q2 = c.lerp(mid, 0.5) + bend, mid.lerp(top, 0.5) - bend
        p.tube([c, q1, mid, q2, top, cap], [t * 0.9, t * 1.15, t * 0.8, t * 1.1, t * 0.8, t * 0.5], sides=5, tip=True, color=base_col, color2=tip_col, grad=0.0)     # 마디: 굵기를 번갈아, 끝은 둥글게
    return p


def _salt_shrub(name, seed, n, h, spread, base_col, tip_col, twigs=4, t=0.014):
    """칠면초 꼴 하나. 짧은 줄기 n 개가 밑동에서 비스듬히 퍼지고, 줄기마다 잔가지가 붙어 성긴 작은 떨기를 이룬다.
    줄기 밑은 풀빛과 흙빛, 끝으로 갈수록 붉다. 멀리서는 붉은 방석, 가까이서는 가지가 보이는 풀로 읽힌다."""
    p = Prop(name, seed=seed, ao=(0, 0.08, 0.72), tint_noise=0.0)
    rng = p.rng
    for i in range(n):
        a = i / n * math.tau + rng.uniform(-0.3, 0.3)
        d = Vector((math.cos(a), math.sin(a), 0))
        L = spread * rng.uniform(0.75, 1.05)
        hh = h * rng.uniform(0.8, 1.05)
        b0 = d * 0.01
        m = b0 + d * L * 0.45 + Vector((0, 0, hh * 0.55))
        top = b0 + d * L + Vector((0, 0, hh))
        p.tube([b0, m, top], [t * 1.3, t, t * 0.7], sides=3, tip=True, color=base_col, color2=tip_col, grad=0.0)
        for k in range(twigs):
            f = 0.3 + 0.6 * k / max(1, twigs - 1)
            s0 = b0.lerp(m, f * 2) if f < 0.5 else m.lerp(top, (f - 0.5) * 2)
            sa = a + (0.8 if k % 2 else -0.8) + rng.uniform(-0.25, 0.25)
            sd = Vector((math.cos(sa), math.sin(sa), 0))
            ln = (L * 0.5 + hh * 0.3) * rng.uniform(0.5, 0.7) * (1.1 - 0.4 * f)        # 잔가지 길이는 줄기의 퍼짐과 키를 함께 따름
            p.tube([s0, s0 + sd * ln * 0.6 + Vector((0, 0, ln * 0.5)), s0 + sd * ln + Vector((0, 0, ln * 0.75))], [t * 0.85, t * 0.7, t * 0.5], sides=3, tip=True,
                   color=base_col, color2=tip_col, grad=0.0)
    return p


def saltwort():
    """칠면초 포기(첫째 꼴, 붉은 가을빛). 가을 갯벌을 붉게 물들이는 염생식물. 짧은 줄기 넷이 비스듬히 퍼지고 잔가지가 붙은 성긴 떨기.
    밑은 풀빛, 끝은 붉다. 폭 0.3m, 높이 0.17m(첫 판은 원기둥을 세운 꼴이라 장난감처럼 보였다)."""
    return _salt_shrub('saltwort', 811, 5, 0.19, 0.11, P['stem'], P['saltwort'], twigs=3).finish(budget=300)


def saltwort_b():
    """칠면초 포기(둘째 꼴, 아직 풀빛이 많은 어린 포기). 작고 낮다. 폭 0.24m, 높이 0.13m."""
    return _salt_shrub('saltwort_b', 813, 4, 0.15, 0.09, P['glasswort'], P['accent'], twigs=3).finish(budget=280)


def saltwort_c():
    """칠면초 포기(셋째 꼴, 짙은 붉은 자줏빛). 줄기 다섯이 넓게 누운 포기. 폭 0.4m, 높이 0.14m."""
    return _salt_shrub('saltwort_c', 815, 5, 0.15, 0.17, P['stem'], P['saltwort_dark'], twigs=3).finish(budget=300)


def glasswort():
    """퉁퉁마디(나문재 자리) 포기(첫째 꼴). 통통한 줄기 넷이 곧게 서고 마주 난 짧은 곁가지 둘씩이 촛대처럼 붙는다. 밑은 풀빛, 위는 주홍빛. 높이 0.22m."""
    return _salt_shrub('glasswort', 821, 4, 0.22, 0.06, P['glasswort'], P['accent'], twigs=2, t=0.024).finish(budget=300)


def glasswort_b():
    """퉁퉁마디 포기(둘째 꼴). 더 붉고 낮게 퍼진 촛대 셋. 높이 0.16m."""
    return _salt_shrub('glasswort_b', 823, 3, 0.16, 0.08, P['stem'], P['saltwort'], twigs=2, t=0.024).finish(budget=260)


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
