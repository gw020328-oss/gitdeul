"""가을 바닷가의 물건

물건마다 함수 하나. 모두 실제 크기(미터), 발밑 가운데가 원점, 앞은 블렌더의 -Y(고도의 +Z).
빛깔은 palette.COAST 에서만 고른다. 겨울 들녘과 같은 수준의 디테일(바람 맞은 해송, 층진 갯바위·물범 바위,
깃털 갈대 이삭, 통통한 칠면초·퉁퉁마디, 모래 울타리, 갯벌 말뚝·양식장·어구·뻘배·소금 더미·게 구멍)로 빚되,
갯벌에 수백 개 흩뿌리는 작은 식생과 게 구멍은 가볍게 유지한다.
PROPS 의 차례가 시안표의 차례다. (id, 함수, 한국어 이름, 어디에 쓰는지)
"""
import math
from mathutils import Vector
from kit import Prop, mix, smooth
from palette import COAST as P


def sea_rock():
    """갯바위. 파도에 깎인 각진 주 암반과 층진 곁바위, 밑동 젖은 조간대 물때와 작은 돌. 폭 2.1m, 높이 0.9m."""
    p = Prop('sea_rock', seed=801, ao=(0, 0.40, 0.66))
    bm_m = p.faceted_rock(0.68, loc=(-0.05, 0.02, 0.40), scale=(1.18, 0.92, 0.74), subdiv=3, planes=12,
                          wobble=0.18, flat_bottom=-0.38,
                          color=P['rock'], color2=P['rock_light'], dark=P['rock_deep'], grad=0.18, seed=801)
    dl = bm_m.verts.layers.float.new('gd_dirt')
    for v in bm_m.verts:
        v[dl] = max(0.0, min(0.80, (0.28 - v.co.z) / 0.28 * 0.80))
    p.parts[-1]['dirt'] = P['rock_wet']

    bm_r = p.faceted_rock(0.42, loc=(0.68, -0.18, 0.22), scale=(1.22, 0.95, 0.64), rot=(0.06, -0.10, 0.35),
                          subdiv=2, planes=9, wobble=0.17, flat_bottom=-0.20,
                          color=P['rock_dark'], color2=P['rock'], dark=P['rock_deep'], grad=0.16, seed=802)
    dl2 = bm_r.verts.layers.float.new('gd_dirt')
    for v in bm_r.verts:
        v[dl2] = max(0.0, min(0.75, (0.20 - v.co.z) / 0.20 * 0.75))
    p.parts[-1]['dirt'] = P['rock_wet']

    p.faceted_rock(0.32, loc=(-0.64, -0.26, 0.14), scale=(1.18, 0.96, 0.58), rot=(-0.05, 0.12, -0.4),
                   subdiv=2, planes=8, wobble=0.16, flat_bottom=-0.13,
                   color=P['rock_dark'], dark=P['rock_deep'], grad=0.15, seed=803)
    p.faceted_rock(0.16, loc=(0.12, -0.46, 0.06), scale=(1.25, 0.88, 0.52), subdiv=1, planes=6,
                   flat_bottom=-0.05, color=P['rock_wet'], dark=P['rock_deep'], seed=804)
    p.collider((1.8, 1.2, 0.95))
    return p.finish(budget=680)


def _salt_plant(p, at, stems, h, spread, leaf_top, leaf_hi=None, leaves=4, t=0.012):
    """칠면초 한 포기를 p 에 더한다. 밑동은 풀빛·흙빛, 위로 갈수록 자줏빛·붉은빛으로 물드는 통통한 곤봉 잎 떨기.
    Decimate 없이 포기 중심 돔 법선을 그대로 실어 삼각 단면 모서리 음영을 없앤다."""
    rng = p.rng
    at = Vector(at)
    hi = leaf_hi or leaf_top
    salt_dome = dict(center=(at.x, at.y, at.z + 0.03), blend=0.55, up=0.08, z_scale=0.95)
    for i in range(stems):
        a = i / stems * math.tau + rng.uniform(-0.35, 0.35)
        d = Vector((math.cos(a), math.sin(a), 0.0))
        hh = h * rng.uniform(0.80, 1.08)
        L = spread * rng.uniform(0.72, 1.08)
        b0 = at + d * 0.008
        mid = b0 + d * (L * 0.45) + Vector((0, 0, hh * 0.58))
        top = b0 + d * L + Vector((0, 0, hh))
        p.tube([b0, mid, top], [t, t * 0.80, t * 0.52], sides=3, tip=True,
               color=P['stem'], color2=mix(P['stem'], leaf_top, 0.45), grad=0.0, dome=salt_dome)
        for k in range(leaves):
            f = (k + 0.7) / (leaves + 0.3)
            s0 = b0.lerp(mid, f * 2.0) if f < 0.5 else mid.lerp(top, (f - 0.5) * 2.0)
            la = a + (1.05 if k % 2 else -1.05) + rng.uniform(-0.28, 0.28)
            ld = Vector((math.cos(la), math.sin(la), 0.0))
            ln = 0.038 + 0.012 * (1.0 - f)
            tip = s0 + ld * (ln * 0.72) + Vector((0, 0, ln * 0.72))
            col = mix(P['salt_low'], leaf_top, smooth(0.12, 0.78, f))
            col2 = mix(leaf_top, hi, smooth(0.45, 1.0, f))
            p.tube([s0, tip], [t * 0.72, t * 1.15], sides=3, tip=True,
                   color=col, color2=col2, grad=0.0, dome=salt_dome)
        p.tube([top - (top - mid).normalized() * 0.008, top + Vector((0, 0, 0.026))],
               [t * 0.65, t * 1.05], sides=3, tip=True, color=leaf_top, color2=hi, grad=0.0, dome=salt_dome)


def saltwort():
    """칠면초 포기(첫째 꼴). 가을 갯벌의 자줏빛 붉은 한해살이 염생식물. 폭 0.22m, 높이 0.16m."""
    p = Prop('saltwort', seed=811, ao=(0, 0.08, 0.70), tint_noise=0.0)
    _salt_plant(p, (0, 0, 0), 4, 0.125, 0.09, P['salt_purple'], P['salt_bright'], leaves=4)
    return p.finish(budget=300)


def saltwort_b():
    """칠면초 포기(둘째 꼴, 붉어지는 어린 포기). 잎 끝이 따뜻한 적갈빛. 폭 0.20m, 높이 0.13m."""
    p = Prop('saltwort_b', seed=813, ao=(0, 0.08, 0.70), tint_noise=0.0)
    _salt_plant(p, (0, 0, 0), 4, 0.105, 0.08, P['salt_young'], P['salt_bright'], leaves=4)
    return p.finish(budget=300)


def saltwort_c():
    """칠면초 포기(셋째 꼴, 짙은 자줏빛). 줄기 다섯이 넓게 퍼진 포기. 폭 0.26m, 높이 0.14m."""
    p = Prop('saltwort_c', seed=815, ao=(0, 0.08, 0.70), tint_noise=0.0)
    _salt_plant(p, (0, 0, 0), 5, 0.105, 0.115, P['salt_deep'], P['salt_purple'], leaves=3)
    return p.finish(budget=300)


def saltwort_mat():
    """칠면초 무더기. 여러 포기가 뭉쳐 갯벌을 붉게 덮는 낮은 방석 무더기. 폭 0.42m, 높이 0.10m."""
    p = Prop('saltwort_mat', seed=817, ao=(0, 0.05, 0.68), tint_noise=0.0)
    rng = p.rng
    mat_dome = dict(center=(0.0, 0.0, 0.01), blend=0.55, up=0.08, z_scale=0.95)
    spots = [
        (0.0, 0.0, P['salt_purple'], P['salt_bright']),
        (0.12, 0.05, P['salt_deep'], P['salt_purple']),
        (-0.11, 0.07, P['salt_purple'], P['salt_bright']),
        (0.05, -0.11, P['salt_young'], P['salt_bright']),
        (-0.08, -0.08, P['salt_deep'], P['salt_purple']),
    ]
    for (x, y, col, hi) in spots:
        c = Vector((x, y, 0))
        for k in range(5):
            a = k / 5.0 * math.tau + rng.uniform(-0.3, 0.3)
            d = Vector((math.cos(a), math.sin(a), 0.0))
            hh = rng.uniform(0.048, 0.078)
            tip = c + d * rng.uniform(0.055, 0.088) + Vector((0, 0, hh))
            p.tube([c + d * 0.006, tip],
                   [0.010, 0.013], sides=3, tip=True,
                   color=P['salt_low'], color2=hi if k % 2 == 0 else col, grad=0.0, dome=mat_dome)
    return p.finish(budget=300)


def _joint_stems(p, n, h, base, hi, tip):
    """퉁퉁마디(함초) 줄기: 5각 단면의 둥근 구슬형 다육 줄기와 대칭 곁가지. Decimate 없이 부드러운 돔 법선을 굽는다."""
    rng = p.rng
    gw_dome = dict(center=(0.0, 0.0, 0.02), blend=0.62, up=0.22, z_scale=0.80)
    for i in range(n):
        a = i / n * math.tau + rng.uniform(-0.28, 0.28)
        d = Vector((math.cos(a), math.sin(a), 0.0))
        hh = h * rng.uniform(0.86, 1.06)
        b0 = d * 0.020
        pts = [b0 + d * (0.005 * j) + Vector((0, 0, hh * j / 5.0)) for j in range(6)]
        p.tube(pts, [0.015, 0.009, 0.018, 0.009, 0.016, 0.011], sides=5, tip=True,
               color=base, color2=tip, grad=0.05, dome=gw_dome)
        if i < 2:
            mid = pts[2]
            for sgn in (-1, 1):
                sd = Vector((math.cos(a + sgn * 1.35), math.sin(a + sgn * 1.35), 0.0))
                q = [mid, mid + sd * 0.028 + Vector((0, 0, 0.028)), mid + sd * 0.038 + Vector((0, 0, 0.070))]
                p.tube(q, [0.010, 0.014, 0.011], sides=5, tip=True, color=hi, color2=tip, grad=0.05, dome=gw_dome)


def glasswort():
    """퉁퉁마디 포기(첫째 꼴). 마디진 통통한 5각 다육 줄기 셋과 대칭 곁가지. 높이 0.23m."""
    p = Prop('glasswort', seed=821, ao=(0, 0.10, 0.72), tint_noise=0.0)
    _joint_stems(p, 3, 0.22, P['glasswort'], P['glasswort_light'], P['glasswort_tip'])
    return p.finish(budget=300)


def glasswort_b():
    """퉁퉁마디 포기(둘째 꼴). 가을빛이 짙게 물든 줄기 둘. 높이 0.19m."""
    p = Prop('glasswort_b', seed=823, ao=(0, 0.10, 0.72), tint_noise=0.0)
    _joint_stems(p, 2, 0.185, P['glasswort'], P['salt_young'], P['saltwort'])
    return p.finish(budget=235)


def sea_aster():
    """해국 포기. 부드러운 곡면 바닷가 로제트 잎 다섯과 둥근 7잎 연보랏빛 국화 꽃송이, 노란 꽃술 셋. 높이 0.34m."""
    p = Prop('sea_aster', seed=831, ao=(0, 0.18, 0.74), tint_noise=0.0)
    rng = p.rng
    aster_dome = dict(center=(0.0, 0.0, -0.06), blend=0.84, up=0.55, z_scale=0.65)
    for i in range(5):
        a = i / 5.0 * math.tau + 0.3 + rng.uniform(-0.2, 0.2)
        p.fern_frond((0, 0, 0.015), a, 0.15, 0.040, arch=0.06, droop=0.03, segs=2,
                     notch_min=0.72, smooth_shade=True, dome=aster_dome,
                     color=P['pine'], color_tip=P['pine_light'], color_dark=P['pine_deep'], rng=rng)
    for k in range(3):
        a = k / 3.0 * math.tau + 1.0 + rng.uniform(-0.18, 0.18)
        d = Vector((math.cos(a), math.sin(a), 0.0))
        h = 0.23 + 0.045 * k
        m = d * 0.04 + Vector((0, 0, h * 0.56))
        t = d * 0.085 + Vector((0, 0, h))
        p.tube([Vector((0, 0, 0.02)), m, t], [0.009, 0.007, 0.006], sides=3, tip=False, color=P['pine'], grad=0.05, dome=aster_dome)
        p.flower_head(0.062, 0.038, petals=7, cup=0.010, thickness=0.010, rot_z=a,
                      loc=(t.x, t.y, t.z), color=P['aster'], color_tip=P['aster_light'], color_dark=P['aster_deep'], ao=False, rng=rng)
        p.cyl(0.020, 0.012, 0.016, loc=t + Vector((0, 0, 0.006)), sides=6, bevel=0.0,
              color=P['aster_core'], ao=False, grad=0, dome=dict(center=(t.x, t.y, t.z - 0.02), blend=0.85, up=0.25))
    return p.finish(budget=320)


def coast_reed():
    """갈대 포기. 황금빛 아치 줄기 여덟과 부드러운 곡면 아래 잎 여섯, 바람에 흩날리는 둥근 깃털형 갈대 이삭. 높이 2.15m."""
    p = Prop('coast_reed', seed=841, ao=(0, 0.55, 0.72), tint_noise=0.0)
    rng = p.rng
    leaf_dome = dict(center=(0.0, 0.0, -0.05), blend=0.86, up=0.55, z_scale=0.65)
    stem_dome = dict(center=(0.0, 0.0, 0.20), blend=0.38, up=0.18, z_scale=0.80)
    # 아래쪽 마른 갈대 잎 여섯 가닥
    for i in range(6):
        a = i / 6.0 * math.tau + rng.uniform(-0.25, 0.25)
        d = Vector((math.cos(a), math.sin(a), 0.0))
        p.reed_blade(d * 0.07, a, rng.uniform(0.75, 1.15), width=0.028, lean=rng.uniform(0.28, 0.48),
                     droop=0.14, segs=3, smooth_shade=True, dome=leaf_dome, thin=0.14,
                     color=P['reed'], color_tip=P['reed_light'], color_dark=P['reed_dark'], rng=rng)
    # 긴 갈대 줄기 여덟 + 깃털형 황금빛 이삭
    for i in range(8):
        a = i / 8.0 * math.tau + rng.uniform(-0.26, 0.26)
        lean = rng.uniform(0.18, 0.36)
        h = rng.uniform(1.42, 1.92)
        d = Vector((math.cos(a), math.sin(a), 0.0))
        base = d * rng.uniform(0.04, 0.11)
        mid = base + d * (lean * 0.36) + Vector((0, 0, h * 0.56))
        top = base + d * lean + Vector((0, 0, h))
        p.tube([base, mid, top], [0.024, 0.018, 0.011], sides=4, tip=False,
               color=P['reed_dark'], color2=P['reed'], grad=0.12, dome=stem_dome)
        # 깃털 갈대 이삭: 부드러운 돔 법선으로 둥근 깃털 느낌
        tip_dir = (top - mid).normalized()
        pl_base = top + tip_dir * 0.03
        pl_mid = pl_base + tip_dir * 0.14 + d * 0.05
        pl_end = pl_mid + tip_dir * 0.14 + d * 0.08 - Vector((0, 0, 0.04))
        pl_dome = dict(center=(pl_mid.x, pl_mid.y, pl_mid.z - 0.10), blend=0.80, up=0.22, z_scale=0.70)
        col_p = P['plume'] if i % 2 == 0 else P['ground_light']
        p.tube([pl_base, pl_mid, pl_end], [0.022, 0.048, 0.010], sides=5, tip=True,
               color=P['plume_dark'], color2=col_p, grad=0.15, ao=False, dome=pl_dome)
        # 옆으로 흩날리는 잔 이삭 갈래 둘
        sd = Vector((-math.sin(a), math.cos(a), 0.0))
        for sgn in (-1, 1):
            p.tube([pl_base + tip_dir * 0.06, pl_mid + sd * (sgn * 0.055) + d * 0.04],
                   [0.018, 0.008], sides=3, tip=True, color=col_p, ao=False, dome=pl_dome)
    return p.finish(budget=535)


def dune_grass():
    """통보리사초 포기. 바닷바람에 휘어진 부드러운 곡면 모래 언덕 풀 여덟 가닥. 높이 0.43m."""
    p = Prop('dune_grass', seed=851, ao=(0, 0.28, 0.74), tint_noise=0.0)
    rng = p.rng
    dune_dome = dict(center=(0.0, 0.0, -0.06), blend=0.86, up=0.58, z_scale=0.65)
    cols = [(P['dune_grass'], P['dune_light']), (P['reed'], P['reed_light']), (P['glasswort'], P['dune_grass'])]
    for i in range(8):
        a = i / 8.0 * math.tau + rng.uniform(-0.28, 0.28)
        d = Vector((math.cos(a), math.sin(a), 0.0))
        h = rng.uniform(0.28, 0.44)
        lean = rng.uniform(0.18, 0.34)
        cm, ct = cols[i % 3]
        p.reed_blade(d * rng.uniform(0.025, 0.065), a, h, width=rng.uniform(0.019, 0.026),
                     lean=lean, droop=rng.uniform(0.04, 0.09), segs=3,
                     smooth_shade=True, dome=dune_dome, thin=0.14,
                     color=cm, color_tip=ct, color_dark=P['dune_dark'], rng=rng)
    return p.finish(budget=170)


def _black_pine(name, seed, height=6.75, lean=0.72, lean_dir=0.05, asymmetric=False, budget=1700):
    """해송(곰솔) 꼴 하나. 바닷바람에 뭍 쪽(+X)으로 굽은 거친 검은 갈색 줄기와 뿌리 발,
    바람 반대쪽으로 길게 뻗은 굵은 가지와 들쭉날쭉한 검푸른 솔잎 층(pine_spray). 키 6.75m."""
    p = Prop(name, seed=seed, ao=(0, 0.90, 0.68))
    rng = p.rng
    hk = height / 6.75
    bd = Vector((math.cos(lean_dir), math.sin(lean_dir), 0.0))
    bs = Vector((-math.sin(lean_dir), math.cos(lean_dir), 0.0))

    # 1) 거친 껍질 밑동 + 뿌리 발 4개 + 바람에 휘어 오른 해송 줄기
    p.ribbed_lathe([
        (0.36, 0.0), (0.28, 0.55 * hk), (0.24, 1.30 * hk),
    ], sides=8, ridges=6, ridge_amp=0.06, jitter=0.014,
        color=P['bark'], dark=P['bark_deep'], shade=0.22, rng=rng)
    for k in range(4):
        ra = k / 4.0 * math.tau + 0.35 + rng.uniform(-0.2, 0.2)
        rd = Vector((math.cos(ra), math.sin(ra), 0.0))
        p.tube([rd * 0.08 + Vector((0, 0, 0.46)), rd * 0.34 + Vector((0, 0, 0.14)), rd * 0.56 + Vector((0, 0, 0.02))],
               [0.16, 0.10, 0.04], sides=5, tip=True, color=P['bark_deep'], color2=P['bark'])

    trunk_pts = [
        Vector((0.0, 0.0, 1.10 * hk)),
        bd * (lean * 0.32) + bs * 0.03 + Vector((0, 0, 2.25 * hk)),
        bd * (lean * 0.78) + bs * 0.06 + Vector((0, 0, 3.60 * hk)),
        bd * (lean * 1.05) + bs * 0.08 + Vector((0, 0, 4.85 * hk)),
        bd * (lean * (0.98 if asymmetric else 0.85)) + bs * 0.06 + Vector((0, 0, 5.85 * hk)),
    ]
    p.tube(trunk_pts, [0.24, 0.21, 0.175, 0.135, 0.065], sides=7, tip=True,
           color=P['bark_deep'], color2=P['bark_warm'], grad=0.14)

    # 2) 바닷바람을 피하며 뻗은 굵은 가지 넷 + 들쭉날쭉 솔잎 구름 층(pine_spray 3개씩)
    boughs = (
        [
            (trunk_pts[2], lean_dir + 0.15, 1.35, 0.36, 0.92, 0.62),
            (trunk_pts[3], lean_dir - 0.65, 1.25, 0.45, 0.88, 0.58),
            (trunk_pts[3], lean_dir + 1.45, 1.05, 0.52, 0.84, 0.56),
            (trunk_pts[3], lean_dir - 2.35, 0.95, 0.62, 0.82, 0.54),
        ] if asymmetric else [
            (trunk_pts[3], lean_dir + 0.12, 1.28, 0.38, 0.92, 0.62),
            (trunk_pts[3], lean_dir + 2.45, 1.08, 0.50, 0.86, 0.58),
            (trunk_pts[3], lean_dir - 1.60, 1.02, 0.30, 0.84, 0.56),
            (trunk_pts[4], lean_dir + 1.05, 0.85, 0.45, 0.80, 0.54),
        ]
    )
    for bi, (orig, ang, L, dz, sl, sw) in enumerate(boughs):
        a = ang + rng.uniform(-0.16, 0.16)
        d = Vector((math.cos(a), math.sin(a), 0.0))
        m1 = orig + d * (L * 0.48) + Vector((0, 0, dz * 0.35 - 0.06))
        m2 = orig + d * L + Vector((0, 0, dz))
        p.tube([orig, m1, m2], [0.095, 0.062, 0.026], sides=5, tip=True,
               color=P['bark_deep'], color2=P['bark_warm'], grad=0.12)
        cm = P['pine'] if bi % 2 == 0 else P['pine_dark']
        ct = P['pine_light'] if bi % 2 == 0 else P['pine']
        for a_off, lk, dz_s in ((0.0, 1.04, 0.08), (0.74, 0.88, 0.04), (-0.74, 0.88, 0.04), (math.pi, 0.65, 0.07)):
            p.pine_spray(m2 + Vector((0, 0, dz_s)), a + a_off, sl * lk, sw * lk * 1.12,
                         thickness=0.38, droop=0.12, tip_lift=0.10, snow=0.0,
                         color=cm, color_tip=ct, color_dark=P['pine_deep'], rng=rng)

    # 3) 꼭대기 풍성하고 들쭉날쭉한 해송 수관(6방 spray + 별층)
    crown = trunk_pts[-1]
    for k in range(6):
        a = lean_dir + k / 6.0 * math.tau + rng.uniform(-0.18, 0.18)
        p.pine_spray(crown + Vector((0, 0, 0.04)), a, 1.04 * rng.uniform(0.88, 1.12), 0.64,
                     thickness=0.40, droop=0.10, tip_lift=0.09, snow=0.0,
                     color=P['pine'] if k % 2 == 0 else P['pine_dark'],
                     color_tip=P['pine_light'], color_dark=P['pine_deep'], rng=rng)
    p.star_tier(height, 0.70 * hk, 0.96, 0.60, points=7, droop=0.06,
                rot_z=lean_dir + 0.4, loc=(crown.x, crown.y, 0.0),
                color=P['pine'], color_dark=P['pine_deep'], rng=rng)

    p.collider((0.6, 0.6, 2.5))
    return p.finish(budget=budget)


def black_pine():
    """해송(첫째 꼴). 바닷바람에 뭍 쪽(+X)으로 휘어 오른 검푸른 소나무. 방풍림과 먼 해송 숲. 키 6.75m."""
    return _black_pine('black_pine', seed=861, height=6.75, lean=0.44, lean_dir=0.05, asymmetric=False, budget=1850)


def black_pine_b():
    """해송(둘째 꼴). 거센 해풍을 맞아 한쪽으로 더 깊게 굽고 낮은 가지가 뻗은 늙은 곰솔. 키 6.50m."""
    return _black_pine('black_pine_b', seed=867, height=6.50, lean=0.56, lean_dir=0.22, asymmetric=True, budget=1850)


def black_pine_far():
    """먼 해송(낮은 판). 동쪽 먼 방풍림용. 굽은 줄기와 들쭉날쭉한 별 모양 우산 솔잎 층 셋. 키 6.7m."""
    p = Prop('black_pine_far', seed=869, ao=(0, 0.9, 0.72), tint_noise=0.0)
    rng = p.rng
    p.tube([(0, 0, 0), (0.28, 0.02, 2.2), (0.58, 0.05, 4.6)], [0.30, 0.22, 0.14], sides=5, tip=False, color=P['bark_deep'], color2=P['bark'])
    for i, (cx, cy, zt, h, ro, ri, pts) in enumerate((
        (0.62, 0.05, 6.70, 1.25, 1.55, 0.95, 7),
        (1.25, 0.22, 5.65, 1.15, 1.25, 0.76, 6),
        (-0.08, -0.25, 5.45, 1.10, 1.18, 0.72, 6),
    )):
        p.star_tier(zt, h, ro, ri, points=pts, droop=0.14, rot_z=i * 1.4, loc=(cx, cy, 0.0),
                    color=P['pine'] if i % 2 == 0 else P['pine_dark'], color_dark=P['pine_deep'], rng=rng)
    return p.finish(budget=220)


def mud_stakes():
    """갯벌 말뚝. 세로 결이 낡고 밑동이 갯벌에 젖은 나무 말뚝 셋, 감긴 밧줄 매듭과 자연스레 처진 굵은 동아줄. 높이 1.2m."""
    p = Prop('mud_stakes', seed=871, ao=(0, 0.28, 0.68))
    rng = p.rng
    pts = [(-0.70, 0.0, 1.16, 0.05, -0.04), (0.0, 0.07, 0.96, -0.04, 0.03), (0.70, -0.04, 1.20, 0.04, 0.05)]
    rope_anchors = []
    for i, (x, y, h, rx, ry) in enumerate(pts):
        bm = p.ribbed_lathe([(0.082, 0.0), (0.075, h * 0.5), (0.068, h - 0.03), (0.050, h), (0.0, h + 0.01)],
                            sides=9, ridges=6, ridge_amp=0.06, jitter=0.012, loc=(x, y, 0), rot=(rx, ry, 0),
                            color=P['wood_dark'] if i % 2 else P['wood'], dark=P['wood_wet'], shade=0.20, rng=rng)
        dl = bm.verts.layers.float.new('gd_dirt')
        for v in bm.verts:
            v[dl] = max(0.0, min(0.85, (0.42 - v.co.z) / 0.42 * 0.85))
        p.parts[-1]['dirt'] = P['mud_dark']
        # 말뚝 위 감긴 밧줄 고리
        rz = h - 0.20
        p.rope_band(0.0, 0.082, thickness=0.018, sides=10, twists=7, sag=0.005,
                    loc=(x, y, rz), color=P['rope'], dark=P['rope_dark'], rng=rng)
        p.rope_band(0.0, 0.082, thickness=0.016, sides=10, twists=7, sag=0.005,
                    loc=(x, y, rz - 0.042), color=P['rope'], dark=P['rope_dark'], rng=rng)
        rope_anchors.append(Vector((x, y, rz - 0.01)))
    # 자연스러운 현수선으로 처진 굵은 밧줄
    for a0, a1 in ((rope_anchors[0], rope_anchors[1]), (rope_anchors[1], rope_anchors[2])):
        c_pts = []
        for s in range(6):
            t = s / 5.0
            sag = math.sin(t * math.pi) * 0.22
            c_pts.append(a0.lerp(a1, t) - Vector((0, 0, sag)))
        p.tube(c_pts, [0.020] * 6, sides=5, tip=False, color=P['rope_dark'], color2=P['rope'], grad=0.06)
    p.collider((1.6, 0.2, 1.1))
    return p.finish(budget=640)


def net_floats():
    """어구 더미. 접어 쌓은 주름진 어망 더미와 꼬인 동아줄 사리, 띠가 둘러진 주황·흰 부표 다섯. 폭 1.3m."""
    p = Prop('net_floats', seed=881, ao=(0, 0.28, 0.68))
    rng = p.rng
    # 주름지게 겹쳐 쌓인 어망 뭉치 3겹(단순 초록 팬케이크 대신 접힌 그물 결)
    p.ribbed_lathe([
        (0.0, 0.0), (0.56, 0.0), (0.58, 0.08), (0.48, 0.18), (0.30, 0.25), (0.0, 0.27),
    ], sides=14, ridges=9, ridge_amp=0.075, jitter=0.025, loc=(-0.05, 0.04, 0.0),
        color=P['net'], dark=P['net_dark'], shade=0.22, rng=rng)
    p.ribbed_lathe([
        (0.0, 0.0), (0.38, 0.0), (0.36, 0.12), (0.20, 0.22), (0.0, 0.24),
    ], sides=12, ridges=8, ridge_amp=0.08, jitter=0.022, loc=(0.24, -0.10, 0.06),
        color=P['net_dark'], dark=P['net_dark'], shade=0.20, rng=rng)
    # 어망 위에 말아 올려둔 동아줄 2겹
    p.rope_band(0.24, 0.22, thickness=0.024, sides=14, twists=10, sag=0.012, loc=(-0.10, 0.05, 0),
                color=P['rope'], dark=P['rope_dark'], knot=True, rng=rng)
    p.rope_band(0.28, 0.16, thickness=0.020, sides=12, twists=8, sag=0.008, loc=(-0.12, 0.04, 0),
                color=P['rope'], dark=P['rope_dark'], rng=rng)
    # 띠와 고리가 있는 주황·흰 어구 부표 다섯(어망 겉과 옆 바닥에 깔끔히 안착)
    buoys = [
        (0.46, -0.34, 0.14, 0.13, P['float'], P['float_hi'], (0.15, 0.2, 0.3)),
        (-0.48, -0.28, 0.125, 0.12, P['float'], P['float_hi'], (-0.2, 0.1, 1.1)),
        (0.06, -0.44, 0.24, 0.115, P['salt'], P['shell'], (0.3, -0.2, 0.6)),
        (0.60, 0.18, 0.13, 0.125, P['float'], P['float_dark'], (0.1, -0.3, 2.0)),
        (-0.24, -0.44, 0.105, 0.095, P['float_hi'], P['float'], (0.2, 0.1, 0.8)),
    ]
    for bx, by, bz, br, col, col2, rot in buoys:
        prof = [
            (0.0, -br * 0.95), (br * 0.62, -br * 0.78), (br * 0.96, -br * 0.22),
            (br * 1.04, 0.0), (br * 0.96, br * 0.22), (br * 0.62, br * 0.78), (0.0, br * 0.95),
        ]
        p.lathe(prof, sides=10, loc=(bx, by, bz), rot=rot, color=col, color2=col2, ao=False, grad=0.14)
        p.rope_band(0.0, br * 1.02, thickness=0.012, sides=10, twists=6, sag=0.002,
                    loc=(bx, by, bz), rot=rot, color=P['rope_dark'], dark=P['wood_wet'], rng=rng)
    return p.finish(budget=820)


def farm_frame():
    """양식장 틀. 조간대 젖은 말뚝 여섯, 대나무 가로대·세로대, 새끼줄 매듭, 김·굴 양식 발과 모서리 부표. 길이 2.4m, 높이 0.9m."""
    p = Prop('farm_frame', seed=891, ao=(0, 0.32, 0.70), grad=0.08)
    rng = p.rng
    # 1) 말뚝 여섯(밑동 갯벌 젖은 물때 + 묶음 매듭)
    for x in (-1.10, 0.0, 1.10):
        for y in (-0.50, 0.50):
            bm = p.cyl(0.052, 0.044, 0.92, loc=(x, y, 0.0), sides=7, bevel=0.010, seg=1,
                       color=P['wood'], color2=P['wood_light'])
            dl = bm.verts.layers.float.new('gd_dirt')
            for v in bm.verts:
                v[dl] = max(0.0, min(0.85, (0.36 - v.co.z) / 0.36 * 0.85))
            p.parts[-1]['dirt'] = P['mud_dark']
            p.rope_band(0.0, 0.062, thickness=0.013, sides=8, twists=5, sag=0.003,
                        loc=(x, y, 0.70), color=P['rope'], dark=P['rope_dark'], rng=rng)
    # 2) 가로·세로 대나무 틀
    for y in (-0.50, 0.50):
        p.cyl(0.032, 0.030, 2.42, loc=(-1.21, y, 0.71), rot=(0, math.pi / 2, 0), sides=7, bevel=0.006, seg=1, color=P['wood_dark'])
    for x in (-1.10, 0.0, 1.10):
        p.cyl(0.026, 0.026, 1.12, loc=(x, -0.56, 0.66), rot=(-math.pi / 2, 0, 0), sides=6, bevel=0.005, seg=1, color=P['wood'])
    # 3) 걸어 둔 김·굴 양식 발(촘촘한 발 막대 + 그물 띠)
    for cx in (-0.55, 0.55):
        # 얇은 그물 발판 + 가로 대나무 살 5개씩
        p.plank((0.94, 0.98, 0.020), loc=(cx, 0.0, 0.66), bevel=0.004, color=P['net'], color2=P['net_dark'])
        for k in range(5):
            sy = -0.40 + k * 0.20
            p.plank((0.96, 0.026, 0.024), loc=(cx, sy, 0.678), bevel=0.004, color=P['reed_dark'])
    # 4) 양쪽 끝 작은 주황 표시 부표 둘
    for sx, sy in ((-1.10, -0.50), (1.10, 0.50)):
        p.blob(0.075, loc=(sx, sy, 0.94), scale=(1.0, 1.0, 0.85), subdiv=1, wobble=0.02,
               color=P['float'], color2=P['float_hi'], ao=False, grad=0.10)
    p.collider((2.4, 1.1, 0.9))
    return p.finish(budget=920)


def salt_pile():
    """소금 더미. 염전 바닥에 쌓인 결정질 흰 소금 고깔(세로 흘러내림 결)과 빗살 버팀대가 달린 나무 고무래. 높이 0.62m."""
    p = Prop('salt_pile', seed=901, ao=(0, 0.20, 0.82))
    rng = p.rng
    # 결정질 소금 더미(매끈한 원뿔 대신 자연스레 흘러내린 골과 각진 능선)
    bm_s = p.ribbed_lathe([
        (0.0, 0.0), (0.58, 0.0), (0.54, 0.07), (0.42, 0.22), (0.28, 0.38), (0.14, 0.53), (0.04, 0.60), (0.0, 0.62),
    ], sides=16, ridges=7, ridge_amp=0.055, jitter=0.022,
        color=P['salt'], dark=P['salt_shade'], shade=0.16, rng=rng)
    dl = bm_s.verts.layers.float.new('gd_dirt')
    for v in bm_s.verts:
        v[dl] = max(0.0, min(0.55, (0.08 - v.co.z) / 0.08 * 0.55))
    p.parts[-1]['dirt'] = P['salt_shade']
    # 옆에 소복이 흘러내린 작은 소금 무더기
    p.faceted_rock(0.18, loc=(-0.44, -0.26, 0.06), scale=(1.3, 1.0, 0.42), subdiv=1, planes=6,
                   flat_bottom=-0.05, color=P['salt'], dark=P['salt_shade'], seed=902)
    # 전통 염전 나무 고무래(긴 자루 + 비스듬한 밀대 판자 + 삼각 버팀대 둘)
    ang = 0.62
    ca, sa = math.cos(ang), math.sin(ang)
    bx, by = 0.46, 0.44
    # 밀대 판자(날렵한 plank)
    p.plank((0.46, 0.042, 0.11), loc=(bx, by, 0.0), rot=(0.14, 0, ang), bevel=0.006, color=P['wood_dark'], color2=P['wood'])
    # 비스듬히 뻗은 자루 + 삼각 버팀대
    h0 = Vector((bx, by, 0.055))
    h1 = h0 + Vector((ca * 0.92, sa * 0.92, 0.16))
    p.tube([h0, h1], [0.022, 0.018], sides=6, tip=True, color=P['wood'], color2=P['wood_light'])
    side_v = Vector((-sa, ca, 0.0))
    for sgn in (-1, 1):
        p.tube([h0 + side_v * (sgn * 0.14), h0.lerp(h1, 0.28)], [0.012, 0.011], sides=4, tip=False, color=P['wood_dark'])
    return p.finish(budget=540)


def sand_fence():
    """모래 울타리. 깎은 말뚝 셋에 굵기·키가 살짝씩 다른 대나무·갈대 발을 가로대와 새끼줄로 엮고, 밑동에 모래가 쌓였다. 길이 1.8m."""
    p = Prop('sand_fence', seed=911, ao=(0, 0.28, 0.72))
    rng = p.rng
    # 말뚝 셋 + 새끼줄 묶음
    for x in (-0.85, 0.0, 0.85):
        p.cyl(0.044, 0.036, 0.86, loc=(x, 0.04, 0.0), sides=7, bevel=0.008, seg=1, color=P['wood_dark'], color2=P['wood'])
        for zr in (0.26, 0.56):
            p.rope_band(0.0, 0.055, thickness=0.011, sides=8, twists=5, sag=0.002,
                        loc=(x, 0.02, zr), color=P['rope'], dark=P['rope_dark'], rng=rng)
    # 자연 대나무/갈대 발 16개(미세 기울기와 높이 변화)
    n = 16
    for i in range(n):
        x = -0.84 + (i + 0.5) * 1.68 / n
        hh = 0.72 + rng.uniform(-0.06, 0.05)
        col = P['reed'] if i % 3 == 0 else (P['reed_light'] if i % 3 == 1 else P['dune_grass'])
        p.cyl(0.024, 0.020, hh, loc=(x, rng.uniform(-0.006, 0.006), 0.02),
              rot=(rng.uniform(-0.03, 0.03), rng.uniform(-0.025, 0.025), 0),
              sides=5, bevel=0.005, seg=1, color=col, color2=P['reed_light'], grad=0.14)
    # 앞뒤 가로 띠목 둘
    for z in (0.26, 0.56):
        p.plank((1.78, 0.055, 0.032), loc=(0, 0.01, z), bevel=0.005, color=P['wood_dark'], color2=P['wood'])
    # 발 밑동에 바람에 날려 쌓인 낮은 모래 둔덕
    p.snow_drift((1.74, 0.34, 0.095), loc=(0, -0.02, 0.01), seg_x=6, seg_y=2, wobble=0.016,
                 color=P['sand'], shade_col=P['ground'], rng=rng)
    p.collider((1.8, 0.14, 0.8))
    return p.finish(budget=760)


def mud_sled():
    """뻘배. 갯벌에서 한쪽 무릎을 얹고 밀고 다니는 전통 나무 널배. 여러 장의 바닥 널빤지, 휜 앞코, 뱃전 턱, 무릎 받침, 손잡이. 길이 2.0m."""
    p = Prop('mud_sled', seed=921, ao=(0, 0.14, 0.78), grad=0.08)
    # 1) 바닥 널빤지 3장(결 틈 표현) + 밑바닥 젖은 갯벌 색
    for i in range(3):
        bx = (i - 1) * 0.148
        bm = p.plank((0.140, 1.68, 0.040), loc=(bx, 0.10, 0.0), bevel=0.005,
                     color=P['wood'] if i % 2 == 0 else P['wood_light'])
        dl = bm.verts.layers.float.new('gd_dirt')
        for v in bm.verts:
            v[dl] = max(0.0, min(0.70, (0.025 - v.co.z) / 0.025 * 0.70))
        p.parts[-1]['dirt'] = P['mud_dark']
    # 2) 완만하게 휘어 오른 전통 앞코(2단 경사 널빤지)
    p.plank((0.43, 0.24, 0.036), loc=(0, -0.82, 0.040), rot=(-0.38, 0, 0), bevel=0.005, color=P['wood_light'])
    p.plank((0.40, 0.20, 0.032), loc=(0, -0.97, 0.135), rot=(-0.78, 0, 0), bevel=0.005, color=P['wood'])
    # 3) 좌우 뱃전(옆 턱) + 가로 보강 늑재 넷
    for sx in (-1, 1):
        p.plank((0.036, 1.70, 0.085), loc=(sx * 0.215, 0.10, 0.025), bevel=0.005, color=P['wood_dark'])
    for ry in (-0.60, -0.15, 0.30, 0.80):
        p.plank((0.40, 0.055, 0.028), loc=(0, ry, 0.040), bevel=0.004, color=P['wood_dark'])
    # 4) 무릎 받침 상자(옆판 + 윗판 널빤지 둘)
    p.plank((0.36, 0.46, 0.14), loc=(0, 0.44, 0.040), bevel=0.008, color=P['wood_dark'])
    for i in range(2):
        p.plank((0.175, 0.48, 0.032), loc=((i - 0.5) * 0.185, 0.44, 0.178), bevel=0.005, color=P['wood'])
    # 5) 앞 손잡이 기둥 둘 + 가로 손잡이 막대 + 밧줄 감기
    for sx in (-0.17, 0.17):
        p.plank((0.036, 0.036, 0.22), loc=(sx, 0.18, 0.04), rot=(-0.15, 0, 0), bevel=0.005, color=P['wood_dark'])
    p.cyl(0.020, 0.020, 0.44, loc=(-0.22, 0.16, 0.24), rot=(0, math.pi / 2, 0), sides=7, bevel=0.004, seg=1, color=P['wood_light'])
    return p.finish(budget=640)


def _crab_hole(name, seed, hole, mound, h, pellets):
    """게 구멍 꼴 하나. 울퉁불퉁하게 솟은 젖은 펄 굴뚝과 깊은 검은 구멍, 주변에 게가 파낸 각진 모래 경단 알갱이들."""
    p = Prop(name, seed=seed, ao=(-0.02, 0.02, 0.62), tint_noise=0.0)
    rng = p.rng
    r0, R = hole / 2.0, mound / 2.0
    p.ribbed_lathe([
        (0.0, 0.004), (r0 * 0.78, 0.004), (r0 * 0.92, h * 0.35), (r0 * 1.24, h),
        (R * 0.58, h * 0.86), (R * 0.84, h * 0.36), (R, 0.0), (0.0, 0.0),
    ], sides=12, ridges=5, ridge_amp=0.09, jitter=0.025,
        color=P['mud_dark'], dark=P['hole'], shade=0.18, rng=rng)
    p.cyl(r0 * 0.88, r0 * 0.88, 0.005, loc=(0, 0, 0.004), sides=10, bevel=0.0, color=P['hole'], grad=0, ao=False)
    for k in range(pellets):
        a = rng.uniform(0, math.tau)
        d = rng.uniform(R * 0.72, R * 1.38)
        s = rng.uniform(0.010, 0.017)
        col = P['sand'] if k % 3 == 0 else (P['mud_light'] if k % 3 == 1 else P['ground_light'])
        p.faceted_rock(s, loc=(math.cos(a) * d, math.sin(a) * d, s * 0.55), scale=(1.1, 0.95, 0.78),
                       subdiv=1, planes=5, wobble=0.12, flat_bottom=-s * 0.5,
                       color=col, dark=P['mud_dark'], seed=seed + 10 + k)
    return p


def crab_hole():
    """게 구멍(첫째 꼴). 지름 0.12m 구멍과 울퉁불퉁한 펄 둔덕, 모래 경단 여섯."""
    return _crab_hole('crab_hole', 931, 0.12, 0.24, 0.032, 6).finish(budget=280)


def crab_hole_b():
    """게 구멍(둘째 꼴, 작은 것). 지름 0.08m 구멍, 모래 경단 넷."""
    return _crab_hole('crab_hole_b', 933, 0.08, 0.16, 0.022, 4).finish(budget=220)


def crab_hole_c():
    """게 구멍(셋째 꼴, 경단이 많이 쌓인 것). 지름 0.10m 구멍, 모래 경단 여덟."""
    return _crab_hole('crab_hole_c', 935, 0.10, 0.20, 0.026, 8).finish(budget=290)


def seal_rock():
    """물범 바위. 점박이물범이 올라와 누워 쉬는 넓고 평탄한 파식대 갯바위, 젖은 조간대 띠와 옆 바위. 길이 2.8m, 높이 0.6m.
    눕는 자리는 manifest 의 perches 에 (0.0, 0.0, 0.6) 으로 엄격 유지."""
    p = Prop('seal_rock', seed=941, ao=(0, 0.30, 0.68))
    bm_m = p.faceted_rock(1.02, loc=(0.0, 0.0, 0.30), scale=(1.12, 0.62, 0.38), subdiv=3, planes=11,
                          wobble=0.10, flat_bottom=-0.28,
                          color=P['rock'], color2=P['rock_light'], dark=P['rock_deep'], grad=0.18, seed=941)
    # 물범이 편히 눕는 평평한 윗면(z ~ 0.59m 맞춤)
    for v in bm_m.verts:
        if v.co.z > 0.56:
            v.co.z = 0.56 + (v.co.z - 0.56) * 0.22
    dl = bm_m.verts.layers.float.new('gd_dirt')
    for v in bm_m.verts:
        v[dl] = max(0.0, min(0.80, (0.24 - v.co.z) / 0.24 * 0.80))
    p.parts[-1]['dirt'] = P['rock_wet']

    # 양쪽 옆으로 이어진 낮은 조간대 암반
    p.faceted_rock(0.44, loc=(1.05, -0.32, 0.14), scale=(1.15, 0.88, 0.48), rot=(0.04, -0.06, 0.25),
                   subdiv=2, planes=8, wobble=0.14, flat_bottom=-0.13,
                   color=P['rock_dark'], color2=P['rock'], dark=P['rock_deep'], grad=0.16, seed=942)
    p.faceted_rock(0.36, loc=(-1.08, 0.28, 0.11), scale=(1.18, 0.92, 0.46), rot=(-0.03, 0.08, -0.3),
                   subdiv=2, planes=8, wobble=0.14, flat_bottom=-0.10,
                   color=P['rock_wet'], color2=P['rock_dark'], dark=P['rock_deep'], grad=0.15, seed=943)
    p.perch((0.0, 0.0, 0.6))
    p.collider((2.5, 1.25, 0.55))
    return p.finish(budget=760)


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
    ('black_pine_b', black_pine_b, '해송 (둘째 꼴)', '해송과 섞어 놓을 거센 바람 맞은 늙은 곰솔'),
    ('black_pine_far', black_pine_far, '먼 해송 (낮은 판)', '동쪽 먼 방풍림용 가벼운 꼴'),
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
