"""겨울 들녘의 물건 (첫 묶음)

물건마다 함수 하나. 모두 실제 크기(미터)로, 발밑 가운데가 원점, 앞은 블렌더의 -Y(게임의 +Z)다.
빛깔은 palette.FIELD 에서만 고른다. 한 물건이 쓰는 빛깔은 두세 가지로 한다.
PROPS 의 차례가 시안표의 차례다. 이름(id)은 glb 파일 이름과 게임에서 부르는 이름이 된다.
"""
import math
from mathutils import Vector
from kit import Prop
from palette import FIELD as P, ROOM as R


def _bare_tree(name, seed, height=6.0, spread=1.0, lean=0.0, limbs_cfg=None, snow_patches=3, budget=1900):
    """잎 진 겨울 활엽수 꼴 하나. 뿌리 퍼짐, 굽은 줄기, 주가지 -> 곁가지 -> 잔가지 3단 갈래, 가지 가랑이의 눈."""
    p = Prop(name, seed=seed, ao=(0, 0.9, 0.68))
    rng = p.rng
    hk = height / 6.0

    # 줄기: 밑동에서 살짝 퍼지며 자연스럽게 휘어 오름
    lean_x = math.sin(lean) * 0.30
    lean_y = math.cos(lean) * 0.10 * (1.0 if lean else 0.0)
    t0 = Vector((0.0, 0.0, 0.0))
    t1 = Vector((lean_x * 0.15, lean_y * 0.15, 0.45 * hk))
    t2 = Vector((lean_x * 0.55 + rng.uniform(-0.04, 0.04), lean_y * 0.5 + rng.uniform(-0.04, 0.04), 1.35 * hk))
    t3 = Vector((lean_x + rng.uniform(-0.05, 0.05), lean_y + rng.uniform(-0.05, 0.05), 2.10 * hk))
    p.tube([t0, t1, t2, t3], [0.46, 0.30, 0.24, 0.20], sides=8, tip=False, color=P['bark_dark'], color2=P['bark'], grad=0.14)

    # 뿌리 발 4개(밑동 접지감)
    for k in range(4):
        ra = k / 4.0 * math.tau + rng.uniform(-0.35, 0.35)
        rd = Vector((math.cos(ra), math.sin(ra), 0.0))
        p.tube([Vector((0, 0, 0.26)) + rd * 0.18, rd * 0.36 + Vector((0, 0, 0.09)), rd * 0.50 + Vector((0, 0, 0.0))],
               [0.12, 0.08, 0.035], sides=5, tip=True, color=P['bark_dark'], grad=0.06)

    if limbs_cfg is None:
        limbs_cfg = [(0.25, 0.78, 3.45), (1.85, 0.72, 3.65), (3.45, 0.80, 3.35), (5.05, 0.66, 3.55)]

    snow_spots = []
    for k, (ang0, sp_k, L0) in enumerate(limbs_cfg):
        a = ang0 + rng.uniform(-0.22, 0.22)
        d = Vector((math.cos(a), math.sin(a), 0.0))
        side_v = Vector((-math.sin(a), math.cos(a), 0.0))
        L = L0 * hk * rng.uniform(0.94, 1.06)
        sp = sp_k * spread

        # 1차 주가지 (5점 S자 곡선)
        s0 = t3 + Vector((0, 0, -0.14 + (k % 2) * 0.12))
        s1 = s0 + d * (L * 0.24 * sp) + side_v * rng.uniform(-0.12, 0.12) + Vector((0, 0, L * 0.24))
        s2 = s0 + d * (L * 0.42 * sp) + side_v * rng.uniform(-0.16, 0.16) + Vector((0, 0, L * 0.52))
        s3 = s0 + d * (L * 0.52 * sp) + side_v * rng.uniform(-0.14, 0.14) + Vector((0, 0, L * 0.78))
        s4 = s0 + d * (L * 0.58 * sp) + Vector((0, 0, L * 0.98))
        limb_pts = [s0, s1, s2, s3, s4]
        p.tube(limb_pts, [0.17, 0.125, 0.088, 0.054, 0.026], sides=6, tip=True, color=P['bark'], color2=P['twig'], grad=0.14)

        if k < snow_patches:
            snow_spots.append((s0.lerp(s1, 0.25), s1, s1.lerp(s2, 0.55), 0.11))

        # 2차 곁가지 (주가지마다 4개: 아래쪽은 더 옆으로 넓게 퍼져 빗자루 느낌을 줄임)
        sub_specs = ((0, 1, 0.58, 1, 1.38, 0.72), (1, 2, 0.42, -1, 1.28, 0.78), (2, 3, 0.35, 1, 1.02, 0.88), (2, 3, 0.85, -1, 0.84, 0.96))
        for j, (i0, i1, frac, sgn, sub_l, z_k) in enumerate(sub_specs):
            st = limb_pts[i0].lerp(limb_pts[i1], frac)
            b2 = a + sgn * rng.uniform(0.62, 1.18)
            dd = Vector((math.cos(b2), math.sin(b2), 0.0))
            ll = sub_l * hk * rng.uniform(0.84, 1.14)
            m1 = st + dd * (ll * 0.42 * spread) + Vector((0, 0, ll * 0.32 * z_k))
            m2 = st + dd * (ll * 0.70 * spread) + Vector((0, 0, ll * 0.64 * z_k))
            m3 = st + dd * (ll * 0.84 * spread) + Vector((0, 0, ll * 0.88 * z_k))
            r0 = 0.068 - j * 0.010
            p.tube([st, m1, m2, m3], [r0, r0 * 0.66, r0 * 0.40, 0.016], sides=4, tip=True, color=P['bark'], color2=P['twig'], grad=0.12)

            # 3차 잔가지 (곁가지마다 2~3개: 멀리서도 또렷하게 읽히는 잔가지 굵기)
            n_twigs = 3 if j < 2 else 2
            for tw in range(n_twigs):
                tf = 0.30 + tw * 0.28 + rng.uniform(-0.06, 0.06)
                tp0 = m1.lerp(m2, tf) if tw == 0 else m2.lerp(m3, min(0.9, tf - 0.15))
                ta = b2 + (1 if (tw + j) % 2 == 0 else -1) * rng.uniform(0.48, 1.05)
                td = Vector((math.cos(ta), math.sin(ta), 0.0))
                tl = rng.uniform(0.38, 0.64) * hk
                tp1 = tp0 + td * (tl * 0.52) + Vector((0, 0, tl * 0.40))
                tp2 = tp0 + td * (tl * 0.80) + Vector((0, 0, tl * 0.78))
                p.tube([tp0, tp1, tp2], [0.024, 0.016, 0.011], sides=3, tip=True, color=P['twig'], grad=0.10)

        # 주가지 꼭대기 잔가지 갈래 둘
        for sgn in (-1, 1):
            ta = a + sgn * rng.uniform(0.45, 0.90)
            td = Vector((math.cos(ta), math.sin(ta), 0.0))
            tl = rng.uniform(0.42, 0.64) * hk
            tp0 = s3.lerp(s4, rng.uniform(0.35, 0.75))
            tp1 = tp0 + td * (tl * 0.44) + Vector((0, 0, tl * 0.50))
            tp2 = tp0 + td * (tl * 0.70) + Vector((0, 0, tl * 0.90))
            p.tube([tp0, tp1, tp2], [0.026, 0.017, 0.011], sides=3, tip=True, color=P['twig'], grad=0.10)

    p.collider((0.6, 0.6, 2.5))
    return p.finish(budget=budget)


def bare_tree():
    """잎 진 나무(첫째 꼴). 논둑의 균형 잡힌 겨울 활엽수. 주가지 넷에서 곁가지와 잔가지가 촘촘히 퍼진다. 키 6.0m."""
    return _bare_tree('bare_tree', seed=11, height=5.90, spread=0.92, budget=2000)


def bare_tree_b():
    """잎 진 나무(둘째 꼴). 바람을 맞아 한쪽으로 살짝 굽고 가지가 넓게 퍼진 늙은 들녘 나무. 키 5.8m."""
    limbs = [(0.05, 0.92, 3.45), (1.55, 0.82, 3.55), (3.0, 0.78, 3.25), (4.65, 0.88, 3.45)]
    return _bare_tree('bare_tree_b', seed=13, height=5.85, spread=0.96, lean=0.45, limbs_cfg=limbs, budget=2000)


def bare_tree_c():
    """잎 진 나무(셋째 꼴). 위로 호리호리하게 솟아 잔가지가 하늘로 뻗은 키 큰 겨울나무. 키 6.2m."""
    limbs = [(0.55, 0.62, 3.70), (2.25, 0.65, 3.85), (4.05, 0.60, 3.65), (5.55, 0.58, 3.55)]
    return _bare_tree('bare_tree_c', seed=17, height=6.15, spread=0.80, lean=-0.22, limbs_cfg=limbs, budget=2000)


def _snow_pine(name, seed, height=6.65, width_k=1.0, trunk_bend=0.08, tiers=None, snow_base=0.70,
               tone_dark='pine_dark', tone_main='pine', tone_tip='pine_light', budget=2800):
    """겨울 소나무 꼴 하나. 굽은 줄기에서 10층의 처진 가지와 들쭉날쭉한 복합 바늘잎 뭉치(spray)가 겹겹이 뻗고,
    위쪽은 짧은 바늘잎 가지가 줄기를 포근히 감싸며, 바늘잎 등 위에 포슬한 눈 조각이 자연스레 얹힌다."""
    p = Prop(name, seed=seed, ao=(0, 1.0, 0.70))
    rng = p.rng
    hk = height / 6.65

    # 줄기: 밑동에서 위로 갈수록 자연스레 가늘어져 위쪽 수관 속에 녹아듦
    ba = rng.uniform(0.0, math.tau)
    bx, by = math.cos(ba) * trunk_bend, math.sin(ba) * trunk_bend
    trunk_pts = [
        (0.0, 0.0, 0.0),
        (bx * 0.15, by * 0.15, 0.55 * hk),
        (bx * 0.55, by * 0.55, 1.9 * hk),
        (bx * 0.85, by * 0.85, 3.6 * hk),
        (bx * 0.50, by * 0.50, 5.0 * hk),
        (bx * 0.18, by * 0.18, 6.00 * hk),
    ]
    p.tube(trunk_pts, [0.24, 0.19, 0.15, 0.10, 0.052, 0.018], sides=6, tip=True,
           color=P['bark_dark'], color2=P['pine_bark'], grad=0.14)

    def trunk_at(z):
        t = max(0.0, min(1.0, z / (6.00 * hk)))
        s = math.sin(t * math.pi * 0.92)
        return Vector((bx * s * 0.85, by * s * 0.85, z))

    if tiers is None:
        # (높이 z, 가지 수, 평균 길이, 잎 폭, 두께, 처짐, 눈 비율 배율)
        # 아래~꼭대기까지 층층이 촘촘히 이어지되 가지 사이와 층 사이에 자연스러운 틈과 불규칙 윤곽이 살아남
        tiers = [
            (1.12, 6, 1.56, 0.58, 0.30,  0.34, 0.50),
            (1.74, 6, 1.46, 0.55, 0.29,  0.30, 0.62),
            (2.38, 5, 1.36, 0.52, 0.28,  0.26, 0.72),
            (3.00, 5, 1.24, 0.49, 0.27,  0.22, 0.80),
            (3.58, 5, 1.12, 0.46, 0.26,  0.18, 0.86),
            (4.12, 5, 0.98, 0.44, 0.25,  0.14, 0.92),
            (4.62, 5, 0.86, 0.41, 0.24,  0.10, 0.96),
            (5.08, 5, 0.74, 0.38, 0.24,  0.06, 1.00),
            (5.48, 4, 0.62, 0.34, 0.22,  0.02, 1.00),
            (5.84, 4, 0.48, 0.29, 0.20, -0.04, 1.00),
            (6.16, 4, 0.34, 0.24, 0.18, -0.10, 1.00),
        ]

    base_rot = rng.uniform(0.0, math.tau)
    for ti, (z0, n_br, L0, w0, th0, dr0, sp_m) in enumerate(tiers):
        z_tier = z0 * hk
        tier_ang = base_rot + ti * 2.39996
        col_main = P[tone_main] if ti % 2 == 0 else P[tone_dark]
        col_tip = P[tone_tip] if ti % 2 == 0 else P[tone_main]

        for bi in range(n_br):
            a = tier_ang + (bi / n_br) * math.tau + rng.uniform(-0.24, 0.24)
            dz = rng.uniform(-0.08, 0.10) * hk
            orig = trunk_at(z_tier + dz)
            L = L0 * width_k * rng.uniform(0.86, 1.15)
            W = w0 * width_k * rng.uniform(0.88, 1.14)
            th = th0 * rng.uniform(0.90, 1.12)
            droop = dr0 * rng.uniform(0.82, 1.18)
            tip_lift = (0.08 if ti < 5 else 0.05) * rng.uniform(0.6, 1.3)

            # 아랫층 갈색 가지(위아래 시점에서 줄기와 잎을 이어 줌)
            if ti < 3 and bi % 2 == 0:
                fwd = Vector((math.cos(a), math.sin(a), 0.0))
                b1 = orig + fwd * (L * 0.44) + Vector((0, 0, -droop * 0.44 - th * 0.16))
                b2 = orig + fwd * (L * 0.70) + Vector((0, 0, -droop * 0.70 - th * 0.10))
                br_r = 0.042 - ti * 0.008
                p.tube([orig, b1, b2], [br_r, br_r * 0.62, br_r * 0.28], sides=4, tip=True,
                       color=P['pine_bark'], grad=0.06)

            sn = min(0.95, snow_base * sp_m) if snow_base > 0.0 else 0.0
            p.pine_spray(orig, a, L, W, thickness=th, droop=droop, tip_lift=tip_lift,
                         snow=sn, color=col_main, color_tip=col_tip, color_dark=P['pine_deep'],
                         snow_color=P['snow'], snow_shade=P['snow_shade'], rng=rng)

    # 꼭대기: 줄기 끝(tc) 자리에 정확히 맞춘 새순 층과 포슬한 눈
    tc = trunk_at(6.18 * hk)
    p.star_tier(height, 0.66 * hk, 0.28 * width_k, 0.17 * width_k, points=5, droop=0.05,
                rot_z=base_rot + 0.7, loc=(tc.x, tc.y, 0.0), color=P[tone_main], color_dark=P['pine_deep'], rng=rng)
    if snow_base > 0.35:
        p.star_tier(height + 0.02, 0.32 * hk, 0.16 * width_k, 0.10 * width_k, points=5, droop=0.02,
                    rot_z=base_rot + 0.7, loc=(tc.x, tc.y, 0.0), color=P['snow'], color_dark=P['snow_shade'], ao=False, rng=rng)

    p.collider((0.45, 0.45, 2.0))
    return p.finish(budget=budget)


def snow_pine():
    """눈 얹힌 소나무(첫째 꼴). 층층이 처진 가지와 들쭉날쭉한 바늘잎 뭉치, 가지 위에 포슬하게 얹힌 눈. 키 6.65m."""
    return _snow_pine('snow_pine', seed=21, height=6.65, width_k=0.96, trunk_bend=0.08, snow_base=0.72, budget=3200)


def snow_pine_b():
    """눈 얹힌 소나무(둘째 꼴). 아래 줄기가 조금 더 드러나고 가지가 넓고 처지며 눈이 넉넉히 얹힌 늙은 소나무. 키 6.45m."""
    tiers = [
        (1.38, 5, 1.62, 0.60, 0.30,  0.40, 0.68),
        (2.02, 6, 1.50, 0.57, 0.29,  0.34, 0.78),
        (2.64, 5, 1.38, 0.54, 0.28,  0.29, 0.85),
        (3.22, 5, 1.24, 0.50, 0.27,  0.24, 0.90),
        (3.78, 5, 1.10, 0.46, 0.26,  0.19, 0.95),
        (4.30, 5, 0.96, 0.44, 0.25,  0.14, 0.98),
        (4.78, 5, 0.82, 0.40, 0.24,  0.09, 1.00),
        (5.20, 4, 0.68, 0.35, 0.22,  0.04, 1.00),
        (5.58, 4, 0.52, 0.30, 0.20, -0.02, 1.00),
        (5.94, 4, 0.38, 0.25, 0.18, -0.08, 1.00),
    ]
    return _snow_pine('snow_pine_b', seed=25, height=6.45, width_k=0.94, trunk_bend=0.14, tiers=tiers,
                      snow_base=0.86, tone_dark='pine_dark', tone_main='pine', tone_tip='pine_light', budget=3200)


def snow_pine_c():
    """눈 얹힌 소나무(셋째 꼴). 호리호리하게 솟고 잎 뭉치가 촘촘하며 눈이 살짝 덜 얹힌 젊은 소나무. 키 6.70m."""
    tiers = [
        (0.95, 6, 1.38, 0.52, 0.27,  0.24, 0.38),
        (1.56, 6, 1.30, 0.50, 0.26,  0.22, 0.48),
        (2.18, 5, 1.22, 0.48, 0.25,  0.19, 0.58),
        (2.78, 5, 1.12, 0.45, 0.24,  0.16, 0.66),
        (3.38, 5, 1.02, 0.43, 0.24,  0.13, 0.74),
        (3.94, 5, 0.90, 0.40, 0.23,  0.10, 0.80),
        (4.46, 5, 0.80, 0.38, 0.23,  0.06, 0.86),
        (4.96, 5, 0.68, 0.35, 0.21,  0.02, 0.92),
        (5.40, 4, 0.56, 0.31, 0.20, -0.02, 0.96),
        (5.80, 4, 0.44, 0.27, 0.18, -0.06, 1.00),
        (6.14, 4, 0.32, 0.22, 0.16, -0.10, 1.00),
    ]
    return _snow_pine('snow_pine_c', seed=29, height=6.70, width_k=0.90, trunk_bend=0.05, tiers=tiers,
                      snow_base=0.52, tone_dark='pine_deep', tone_main='pine_dark', tone_tip='pine', budget=3200)


def pine_far():
    """먼 숲의 소나무. 가볍게 두되 원뿔 대신 처진 별 모양 가지 층 다섯으로 새 소나무와 윤곽을 잇는다. 키 6.65m, 세모 280 남짓."""
    p = Prop('pine_far', seed=23, ao=(0, 1.0, 0.74), tint_noise=0.0)
    rng = p.rng
    p.cyl(0.24, 0.14, 1.6, color=P['bark_dark'], bevel=0.0, sides=5)
    # 5개 어긋난 들쭉날쭉 별 가지 층 (안쪽 골을 적당히 채워 불가사리 느낌을 줄이고 풍성하게)
    specs = [
        (2.55, 1.52, 1.62, 1.08, 7, 0.24, False),
        (3.58, 1.45, 1.38, 0.90, 7, 0.21, True),
        (4.55, 1.35, 1.12, 0.72, 6, 0.18, True),
        (5.48, 1.25, 0.82, 0.52, 6, 0.14, True),
        (6.62, 1.35, 0.48, 0.30, 5, 0.09, True),
    ]
    for i, (z_top, h, ro, ri, pts, dr, has_snow) in enumerate(specs):
        rz = i * 1.35 + rng.uniform(-0.2, 0.2)
        col = P['pine'] if i % 2 == 0 else P['pine_dark']
        p.star_tier(z_top, h, ro, ri, points=pts, droop=dr, rot_z=rz, color=col, color_dark=P['pine_deep'], rng=rng)
        if has_snow:
            p.star_tier(z_top + 0.04, h * 0.42, ro * 0.62, ri * 0.52, points=pts, droop=dr * 0.35, rot_z=rz,
                        color=P['snow'], color_dark=P['snow_shade'], ao=False, rng=rng)
    return p.finish(budget=380)


def _bush(name, seed, height=1.02, spread=1.0, n_stems=13, has_snow=True, budget=1600):
    """마른 겨울 덤불(싸리/찔레 떨기나무). 밑동 판이나 뜬 눈 없이, 호를 그리며 휘어 얽힌 잔가지 덩어리."""
    p = Prop(name, seed=seed, ao=(0, 0.36, 0.68))
    rng = p.rng

    bush_dome = dict(center=(0.0, 0.0, 0.28 * height), blend=0.36, up=0.14, z_scale=0.90)
    leaf_dome = dict(center=(0.0, 0.0, 0.28 * height), blend=0.84, up=0.35, z_scale=0.85)

    # 1차 줄기: 밑동에서 바깥으로 아치를 그리며 휘어 끝이 부드럽게 처짐(가시 느낌 제거)
    for i in range(n_stems):
        a = i / n_stems * math.tau + rng.uniform(-0.25, 0.25)
        d = Vector((math.cos(a), math.sin(a), 0.0))
        side = Vector((-math.sin(a), math.cos(a), 0.0))
        is_inner = (i % 3 == 0)
        reach = (rng.uniform(0.22, 0.38) if is_inner else rng.uniform(0.46, 0.66)) * spread
        h = (rng.uniform(0.84, 1.02) if is_inner else rng.uniform(0.62, 0.88)) * height
        b0 = d * rng.uniform(0.02, 0.10)
        m1 = b0 + d * (reach * 0.30) + side * rng.uniform(-0.06, 0.06) + Vector((0, 0, h * 0.48))
        m2 = b0 + d * (reach * 0.68) + side * rng.uniform(-0.09, 0.09) + Vector((0, 0, h * 0.92))
        t = b0 + d * (reach * 1.02) + side * rng.uniform(-0.10, 0.10) + Vector((0, 0, h * (0.86 if not is_inner else 0.98)))
        p.tube([b0, m1, m2, t], [0.026, 0.019, 0.013, 0.007], sides=4, tip=True,
               color=P['bark_dark'] if i % 2 == 0 else P['shrub_dark'], color2=P['shrub'], grad=0.18, dome=bush_dome)

        # 2차 곁가지(줄기마다 2~3개, 옆과 안팎으로 구불구불 얽힘)
        for j, sgn in enumerate((-1, 1, -1 if i % 2 == 0 else 1)):
            if j == 2 and i % 2 == 1:
                continue
            s0 = m1.lerp(m2, rng.uniform(0.15, 0.85)) if j < 2 else m2.lerp(t, rng.uniform(0.1, 0.45))
            b2 = a + sgn * rng.uniform(0.55, 1.15)
            dd = Vector((math.cos(b2), math.sin(b2), 0.0))
            sl = rng.uniform(0.20, 0.36) * spread
            sh = rng.uniform(0.16, 0.30) * height
            sm = s0 + dd * (sl * 0.55) + Vector((0, 0, sh * 0.72))
            st = s0 + dd * sl + Vector((0, 0, sh * 0.82))
            p.tube([s0, sm, st], [0.012, 0.009, 0.006], sides=3, tip=True, color=P['shrub'], color2=P['twig'], grad=0.12, dome=bush_dome)

            # 3차 잔가지 끝(얽힘과 둥근 떨기 윤곽을 채움)
            if (i + j) % 2 == 0:
                b3 = b2 - sgn * rng.uniform(0.45, 0.95)
                d3 = Vector((math.cos(b3), math.sin(b3), 0.0))
                p.tube([sm, sm + d3 * 0.12 + Vector((0, 0, 0.10)), sm + d3 * 0.22 + Vector((0, 0, 0.12))],
                       [0.008, 0.006, 0.004], sides=3, tip=True, color=P['twig'], grad=0.08, dome=bush_dome)

        # 가지 끝에 남은 마른 겨울 잎(작고 납작하게, 부드러운 돔 법선)
        if i % 2 == 0:
            lf_loc = m2.lerp(t, rng.uniform(0.25, 0.75))
            p.blob(0.030, loc=lf_loc, scale=(1.5, 0.85, 0.22),
                   rot=(rng.uniform(-0.5, 0.5), rng.uniform(-0.5, 0.5), a),
                   subdiv=1, wobble=0.14, color=P['dry_leaf'], grad=0.0, ao=False, dome=leaf_dome)

    # 밑동 한가운데 줄기 사이에 아주 낮고 얇게 쌓인 눈(공중 뜬 버섯 덩어리 제거)
    if has_snow:
        p.blob(0.17 * spread, loc=(rng.uniform(-0.04, 0.04), rng.uniform(-0.04, 0.04), 0.04),
               scale=(1.25, 1.05, 0.36), subdiv=2, wobble=0.30, flat_bottom=-0.04,
               color=P['snow'], ao=False, grad=0.03)

    return p.finish(budget=budget)


def bush():
    """마른 덤불(첫째 꼴). 밑동에서 휘어 퍼진 줄기와 2~3차 잔가지가 촘촘히 얽힌 겨울 떨기나무. 높이 1.0m, 폭 1.3m."""
    return _bush('bush', seed=31, height=1.00, spread=0.92, n_stems=13, has_snow=False, budget=1600)


def bush_b():
    """마른 덤불(둘째 꼴). 낮고 넓게 퍼져 가지가 옆으로 얽힌 겨울 덤불. 높이 0.85m, 폭 1.4m."""
    return _bush('bush_b', seed=37, height=0.84, spread=1.04, n_stems=14, has_snow=False, budget=1600)


def reed_clump():
    """갈대 포기. 물길 가의 마른 갈대 아홉 줄기와 둥근 깃털 이삭, 부드러운 곡면 잎. 높이 1.9m."""
    p = Prop('reed_clump', seed=41, ao=(0, 0.6, 0.72))
    rng = p.rng
    leaf_dome = dict(center=(0.0, 0.0, 0.15), blend=0.84, up=0.50, z_scale=0.65)
    for i in range(9):
        a = i / 9 * math.tau + rng.uniform(-0.3, 0.3)
        lean = rng.uniform(0.12, 0.32)
        h = rng.uniform(1.45, 1.85)
        base = Vector((math.cos(a) * 0.08, math.sin(a) * 0.08, 0))
        d = Vector((math.cos(a), math.sin(a), 0))
        mid = base + d * lean * 0.4 + Vector((0, 0, h * 0.55))
        top = base + d * lean + Vector((0, 0, h))
        p.tube([base, mid, top], [0.028, 0.022, 0.015], sides=5, tip=False, color=P['reed'], grad=0.15)
        nod = (top - mid).normalized()
        pl_loc = top + nod * 0.16 + d * 0.06
        pl_dome = dict(center=(pl_loc.x, pl_loc.y, pl_loc.z - 0.12), blend=0.82, up=0.18, z_scale=0.65)
        p.round_tuft(0.08, loc=pl_loc, scale=(0.85, 0.85, 2.3), rot=(0, lean * 1.6 + 0.35, a),
                     sides=6, rings=2, wobble=0.12,
                     color=P['plume'], color_tip=P['snow'], color_dark=P['reed'],
                     shade=0.16, ao=False, dome=pl_dome)
        if i % 2 == 0:              # 잎 하나: 줄기에서 부드럽게 휘어 처진다
            s = base.lerp(mid, 0.55)
            p.reed_blade(s, a, 0.36, width=0.028, lean=0.46, droop=0.22, segs=3,
                         smooth_shade=True, dome=leaf_dome, thin=0.14,
                         color=P['straw_dark'], color_tip=P['reed'], color_dark=P['straw_deep'], rng=rng)
    return p.finish(budget=570)


def grass_tuft():
    """마른 풀 포기. 땅에 흩뿌리는 작은 것. 부드러운 4단 곡면 잎 일곱 가닥이 아치를 그리며 퍼진다. 높이 0.36m."""
    p = Prop('grass_tuft', seed=51, ao=(0, 0.28, 0.74), tint_noise=0.0)
    rng = p.rng
    grass_dome = dict(center=(0.0, 0.0, -0.06), blend=0.86, up=0.58, z_scale=0.65)
    cols = [
        (P['reed'], P['straw_light']),
        (P['straw'], P['straw_light']),
        (P['straw_dark'], P['reed']),
    ]
    for i in range(7):
        a = i / 7 * math.tau + rng.uniform(-0.3, 0.3)
        d = Vector((math.cos(a), math.sin(a), 0))
        h = rng.uniform(0.26, 0.38)
        lean = rng.uniform(0.14, 0.24)
        cm, ct = cols[i % 3]
        p.reed_blade(d * rng.uniform(0.02, 0.05), a, h, width=rng.uniform(0.019, 0.026),
                     lean=lean, droop=rng.uniform(0.04, 0.08), segs=4,
                     smooth_shade=True, dome=grass_dome, thin=0.13,
                     color=cm, color_tip=ct, color_dark=P['straw_deep'], rng=rng)
    return p.finish(budget=160)


def _stack(name, seed, h=1.0, w=1.0, lean=0.0, snow=1, bands=2, budget=1500):
    """볏짚 낟가리 꼴 하나. 12줄 세로 짚 결(sides=24, ridges=12로 마루-골 완벽 교대), 3단 짚단 층과 삐죽한 짚 끝,
    끊김 없이 감긴 꼬인 새끼줄, 층진 주저리와 꼭지 묶음, 곡면에 밀착된 눈. Decimate 없이 깨끗하게 만든다."""
    from mathutils import noise as _noise
    p = Prop(name, seed=seed, ao=(0, 0.58, 0.66))
    rng = p.rng

    # 3단으로 쌓아 올려 새끼줄 자리에서 조여들고 단마다 짚단 턱이 지는 몸체 (sides=24, ridges=12 -> 480 tris)
    prof = [
        (0.0,  0.00),
        (0.76, 0.00),
        (0.86, 0.16),
        (0.87, 0.42),
        (0.81, 0.59),   # 아래 새끼줄 조임
        (0.88, 0.70),   # 2단 짚단 턱
        (0.83, 0.98),
        (0.75, 1.19),   # 위 새끼줄 조임
        (0.80, 1.30),   # 3단 짚단 턱
        (0.68, 1.56),
        (0.48, 1.82),
        (0.22, 2.00),
        (0.0,  2.04),
    ]
    bm_body = p.ribbed_lathe(
        [(r * w, z * h) for r, z in prof],
        sides=24, ridges=12, ridge_amp=0.048, jitter=0.012, twist=0.22,
        color=P['straw'], color2=P['straw_light'], dark=P['straw_deep'], grad=0.14, shade=0.24, rng=rng,
    )
    dl = bm_body.verts.layers.float.new('gd_dirt')
    for v in bm_body.verts:
        nz = _noise.noise(v.co * 2.4 + Vector((seed, 0.0, 0.0)))
        v[dl] = max(0.0, min(0.75, (0.36 * h - v.co.z) / max(0.36 * h, 0.01) * (0.65 + 0.35 * nz)))
    p.parts[-1]['dirt'] = P['straw_deep']

    # 단 턱과 주저리 아래에서 아래로 자연스레 늘어지는 짚단 다발(가시처럼 찌르지 않고 몸체 안에 깊이 박힘)
    p.frayed_ring(0.70 * h, 0.72 * w, count=12, length=(0.16, 0.22), width=0.11 * w, droop=0.18,
                  color=P['straw'], color2=P['straw_light'], dark=P['straw_deep'], rng=rng)
    p.frayed_ring(1.30 * h, 0.66 * w, count=10, length=(0.14, 0.20), width=0.10 * w, droop=0.16,
                  color=P['straw'], color2=P['straw_light'], dark=P['straw_deep'], rng=rng)

    # 꼬인 새끼줄(몸체 조임 반지름보다 충분히 바깥에 둘러 끊김 없이 선명하게)
    band_specs = ((0.59, 0.865), (1.19, 0.805), (0.91, 0.895))[:bands]
    for bi, (z, r) in enumerate(band_specs):
        p.rope_band(z * h, r * w, thickness=0.028, sides=18, twists=12, sag=0.014,
                    color=P['rope'], dark=P['straw_deep'], knot=(bi == 0), rng=rng)

    # 주저리(꼭대기 짚 고깔 지붕): 몸체 바깥으로 시원히 덮어 겹침 제거 + 10줄 깊은 짚 골 + 처마 짚 끝 + 꼭지 묶음
    top = 2.04 * h
    cap_prof = [
        (0.0,      top + 0.26),
        (0.09 * w, top + 0.20),
        (0.25 * w, top + 0.04),
        (0.49 * w, top - 0.16),
        (0.64 * w, top - 0.34),
        (0.48 * w, top - 0.30),
        (0.0,      top - 0.10),
    ]
    p.ribbed_lathe(cap_prof, sides=20, ridges=10, ridge_amp=0.068, jitter=0.014, twist=-0.15,
                   color=P['straw_dark'], color2=P['straw'], dark=P['straw_deep'], grad=0.14, shade=0.25, rng=rng)
    p.frayed_ring(top - 0.28, 0.48 * w, count=12, length=(0.14, 0.20), width=0.095 * w, droop=0.18,
                  color=P['straw_dark'], color2=P['straw'], dark=P['straw_deep'], rng=rng)
    p.rope_band(top + 0.18, 0.098 * w, thickness=0.020, sides=10, twists=6, sag=0.004,
                color=P['rope'], dark=P['straw_deep'], rng=rng)
    # 꼭지 묶음 안에서 솟아 펼쳐지는 짚 끝 부채(주저리 꼭지 안에 깊이 박음)
    p.frayed_ring(top + 0.16, 0.01 * w, count=7, length=(0.09, 0.15), width=0.060, droop=-0.02, lift=0.14,
                  color=P['straw'], color2=P['straw_light'], dark=P['straw_deep'], ao=False, rng=rng)

    # 눈: 주저리 곡면 바깥(+0.05)에 확실히 얹어 겹침(z-fighting) 제거 + (snow>=2) 어깨에 둥글게 녹아내린 눈
    if snow >= 1:
        k = 1.0 if snow == 1 else 1.22
        sn_prof = [
            (0.0,                 top + 0.21),
            (0.15 * k * w + 0.03, top + 0.15),
            (0.32 * k * w + 0.05, top + 0.00),
            (0.50 * k * w + 0.05, top - 0.15 * k),
            (0.52 * k * w + 0.03, top - 0.21 * k),
            (0.36 * k * w,        top - 0.18 * k),
            (0.0,                 top - 0.04),
        ]
        p.ribbed_lathe(sn_prof, sides=16, ridges=8, ridge_amp=0.045, jitter=0.018,
                       color=P['snow'], dark=P['snow_shade'], grad=0.02, shade=0.14, ao=False, rng=rng)
    if snow >= 2:
        # 바람 받이 쪽 어깨 곡면에 둥글게 붙어 내려앉은 눈 패치(네 모서리 모두 0으로 수렴해 둥글게 녹아내림)
        import bmesh
        sbm = bmesh.new()
        skl = sbm.verts.layers.float.new('gd_k')
        na, nz = 9, 5
        s_rings, in_rings = [], []
        ang0, ang1 = -3.20, -1.65
        z_levels = [(0.62, 0.83), (0.70, 0.80), (0.78, 0.74), (0.86, 0.64), (0.93, 0.50)]
        for iz, (zf, rf) in enumerate(z_levels):
            vz = iz / (nz - 1)
            zv_arch = math.sin(vz * math.pi) ** 0.7
            ring, iring = [], []
            for ia in range(na):
                u = ia / (na - 1)
                a = ang0 + (ang1 - ang0) * u
                uv_arch = (math.sin(u * math.pi) ** 0.75) * zv_arch
                n = _noise.noise(Vector((u * 3.0 + seed, vz * 2.5, 0.5)))
                rr = (rf + 0.075 * uv_arch + 0.016 * n * uv_arch - 0.015 * (1.0 - uv_arch)) * w
                zz = (zf * 2.0 + 0.025 * n * uv_arch) * h
                v = sbm.verts.new((math.cos(a) * rr, math.sin(a) * rr, zz))
                v[skl] = 0.52 + 0.48 * uv_arch
                ring.append(v)
                iv = sbm.verts.new((math.cos(a) * (rf - 0.04) * w, math.sin(a) * (rf - 0.04) * w, zf * 2.0 * h))
                iv[skl] = 0.25
                iring.append(iv)
            s_rings.append(ring)
            in_rings.append(iring)
        for iz in range(nz - 1):
            for ia in range(na - 1):
                sbm.faces.new((s_rings[iz][ia], s_rings[iz][ia + 1], s_rings[iz + 1][ia + 1], s_rings[iz + 1][ia]))
                sbm.faces.new((in_rings[iz][ia], in_rings[iz + 1][ia], in_rings[iz + 1][ia + 1], in_rings[iz][ia + 1]))
        for ia in range(na - 1):
            sbm.faces.new((in_rings[0][ia], in_rings[0][ia + 1], s_rings[0][ia + 1], s_rings[0][ia]))
            sbm.faces.new((s_rings[-1][ia], s_rings[-1][ia + 1], in_rings[-1][ia + 1], in_rings[-1][ia]))
        for iz in range(nz - 1):
            sbm.faces.new((s_rings[iz][0], s_rings[iz + 1][0], in_rings[iz + 1][0], in_rings[iz][0]))
            sbm.faces.new((in_rings[iz][-1], in_rings[iz + 1][-1], s_rings[iz + 1][-1], s_rings[iz][-1]))
        bmesh.ops.recalc_face_normals(sbm, faces=sbm.faces[:])
        p.add(sbm, P['snow'], ao=False, grad=0.02, shade=0.14)
        p.parts[-1]['dark'] = P['snow_shade']

    if lean:
        p.tilt_all(ry=lean)
    p.sit()
    p.collider((1.6 * w, 1.6 * w, 2.0 * h))
    return p.finish(budget=budget)


def straw_stack():
    """볏짚 낟가리(첫째 꼴). 12줄 세로 짚단 결, 3단 층과 삐져나온 짚 끝, 꼬인 새끼줄 둘, 주저리와 꼭지 눈. 높이 2.4m, 폭 1.8m."""
    return _stack('straw_stack', 61, budget=1500)


def straw_stack_b():
    """볏짚 낟가리(둘째 꼴). 낮고 넓게 쌓았고 꼭지와 어깨에 눈이 많이 얹혔다. 새끼줄 한 줄. 높이 2.0m, 폭 2.1m."""
    return _stack('straw_stack_b', 62, h=0.8, w=1.18, snow=2, bands=1, budget=1600)


def straw_stack_c():
    """볏짚 낟가리(셋째 꼴). 높고 좁게 쌓아 한쪽으로 조금 기울었다. 눈 없음, 새끼줄 셋. 높이 2.6m."""
    return _stack('straw_stack_c', 63, h=1.1, w=0.88, lean=0.09, snow=0, bands=3, budget=1500)


def _sheaves(name, seed, n=7, tilt=0.32, ring=0.38, h=1.0, lean=0.0, snow=1, mix=0.5, budget=1650):
    """볏단 세움 꼴 하나. 5줄 세로 짚 결(sides=10, ridges=5)이 또렷한 개별 볏단 n 개, 끊김 없는 허리 새끼줄,
    꼭대기 부채꼴로 흩어진 짚 이삭과 포슬한 눈 쿠션. Decimate 없이 깨끗하게 만든다."""
    p = Prop(name, seed=seed, ao=(0, 0.48, 0.66))
    rng = p.rng
    for i in range(n):
        a = i / n * math.tau + rng.uniform(-0.14, 0.14)
        tl = tilt + rng.uniform(-0.04, 0.05)
        hk = h * rng.uniform(0.93, 1.07)
        # 허리가 확 잘록하고 밑동·윗동이 짚단처럼 퍼진 프로파일 (sides=10, ridges=5 -> 마루-골 완벽 교대, 120 tris/단)
        prof = [
            (0.0,   0.00),
            (0.155, 0.00),
            (0.172, 0.14),
            (0.125, 0.40),
            (0.072, 0.58),   # 새끼줄로 단단히 조인 허리
            (0.105, 0.82),
            (0.148, 1.10),   # 윗동 이삭 벌어짐
            (0.095, 1.25),
            (0.0,   1.30),
        ]
        loc = (math.cos(a) * ring, math.sin(a) * ring, 0.0)
        rot = (0.0, -tl, a)
        roll = rng.random()
        col = P['straw'] if roll < mix else (P['reed'] if roll < 0.84 else P['straw_light'])
        p.ribbed_lathe(
            [(r, z * hk) for r, z in prof],
            sides=10, ridges=5, ridge_amp=0.11, jitter=0.018, twist=0.14,
            loc=loc, rot=rot, color=col, color2=P['straw_light'], dark=P['straw_deep'],
            grad=0.18, shade=0.24, rng=rng,
        )
        # 허리 묶은 새끼줄: 조임 반지름(0.072)보다 확실히 바깥(0.092)에 감겨 끊김 없이 또렷함
        p.rope_band(0.58 * hk, 0.092, thickness=0.016, sides=8, twists=6, sag=0.004,
                    loc=loc, rot=rot, color=P['rope'], dark=P['straw_deep'], rng=rng)

    # 꼭대기 엇갈려 솟은 짚 이삭 가닥(볏단 꼭대기 안쪽에서 비스듬히 퍼짐)
    top_z = 1.24 * h * math.cos(tilt) - 0.03
    p.frayed_ring(top_z - 0.14, 0.04, count=min(10, n + 3), length=(0.14, 0.22), width=0.062, droop=-0.03, lift=0.16,
                  color=P['straw'], color2=P['straw_light'], dark=P['straw_deep'], ao=False, rng=rng)

    # 꼭지·어깨 눈: 둥글고 포슬한 눈 덩이가 짚단 꼭대기 틈새에 밀착해 얹히고 이삭 끝이 사이로 드러남
    if snow >= 1:
        k = 1.0 if snow == 1 else 1.28
        p.blob(0.15 * k, loc=(0.0, 0.0, top_z - 0.01), scale=(1.22, 1.16, 0.50),
               subdiv=2, wobble=0.26, color=P['snow'], ao=False, grad=0.03, shade=0.12)
        p.parts[-1]['dark'] = P['snow_shade']
        if snow >= 2:
            for j in range(3):
                sa = j / 3.0 * math.tau + rng.uniform(-0.3, 0.3)
                p.blob(0.11, loc=(math.cos(sa) * 0.13, math.sin(sa) * 0.13, top_z - 0.09),
                       scale=(1.15, 0.95, 0.45), rot=(0.0, 0.30, sa), subdiv=1, wobble=0.22,
                       color=P['snow'], ao=False, grad=0.03, shade=0.12)
    if lean:
        p.tilt_all(rx=lean * 0.4, ry=lean)
    p.sit()
    return p.finish(budget=budget)


def straw_sheaves():
    """볏단 세움(첫째 꼴). 세로 짚 결이 깊은 볏단 일곱을 묶어 기대어 세우고 흐트러진 이삭과 눈을 얹음. 높이 1.3m."""
    return _sheaves('straw_sheaves', 65, budget=1450)


def straw_sheaves_b():
    """볏단 세움(둘째 꼴). 볏단 다섯, 가파르게 세웠고 눈이 없다. 빛깔이 옅다. 높이 1.25m."""
    return _sheaves('straw_sheaves_b', 66, n=5, tilt=0.24, ring=0.3, h=0.96, snow=0, mix=0.25, budget=1100)


def straw_sheaves_c():
    """볏단 세움(셋째 꼴). 볏단 아홉을 넓게 둘러 세웠고 눈이 꼭지와 어깨에 많이 얹혔다. 높이 1.2m, 폭 1.3m."""
    return _sheaves('straw_sheaves_c', 67, n=9, tilt=0.4, ring=0.48, snow=2, mix=0.7, budget=1850)


def straw_sheaves_d():
    """볏단 세움(넷째 꼴). 볏단 여섯이 바람에 한쪽으로 기울었다. 꼭지에 눈 조금. 높이 1.2m."""
    return _sheaves('straw_sheaves_d', 68, n=6, tilt=0.3, ring=0.34, lean=0.26, snow=1, mix=0.4, budget=1300)


def _bale_wrap(name, seed, squash=0.085, bands=5, dirt_amt=0.82, tint_hi='wrap_hi', budget=1150):
    """곤포 사일리지 꼴 하나. 촘촘한 축 고리로 선명한 비닐 감김 띠 단차와 사선 주름, 끝면 방사형 접힘과 배꼽,
    무게로 확실히 눌린 바닥, 아래쪽 흙·짚 얼룩을 빚는다."""
    import bmesh
    from mathutils import noise as _noise

    p = Prop(name, seed=seed, ao=(0.0, 0.48, 0.72), grad=0.03, tint_noise=0.02)
    rng = p.rng
    R = 0.60
    L = 1.20
    half_L = L * 0.5
    sides = 24
    ph = rng.uniform(0.0, math.tau)
    ph2 = rng.uniform(0.0, math.tau)

    # 축 방향(y) 21개 고리: 겹쳐 감긴 비닐 띠 4~5줄이 앨리어싱 없이 선명하게 계단·주름 골을 형성 (~960 tris)
    axial = [
        (-half_L + 0.032, 0.0,   'center',   0.0),
        (-half_L + 0.012, 0.22,  'cap',      0.0),
        (-half_L + 0.000, 0.44,  'cap',      0.0),
        (-half_L + 0.028, 0.555, 'shoulder', 0.0),
        (-half_L + 0.095, 0.598, 'shoulder', 0.2),
    ]
    # 몸통 11개 고리: 비닐 띠 겹침 경계(seam)와 봉긋한 띠 가운데를 교대 배치
    n_body = 11
    for bi in range(n_body):
        u = bi / (n_body - 1)
        yy = -0.45 + 0.90 * u
        axial.append((yy, 0.602, 'body', u))
    axial += [
        ( half_L - 0.095, 0.598, 'shoulder', 0.8),
        ( half_L - 0.028, 0.555, 'shoulder', 1.0),
        ( half_L - 0.000, 0.44,  'cap',      1.0),
        ( half_L - 0.012, 0.22,  'cap',      1.0),
        ( half_L - 0.032, 0.0,   'center',   1.0),
    ]

    bm = bmesh.new()
    kl = bm.verts.layers.float.new('gd_k')
    dl = bm.verts.layers.float.new('gd_dirt')
    rings = []

    for ri, (y0, rad0, kind, u_ax) in enumerate(axial):
        if kind == 'center':
            v = bm.verts.new((0.0, y0, R))
            v[kl] = 0.14   # 끝면 배꼽 중심 깊은 접힘 그늘
            v[dl] = 0.14
            rings.append([v])
            continue

        ring = []
        for k in range(sides):
            a = k / sides * math.tau
            ca, sa = math.cos(a), math.sin(a)

            # 1) 몸통에 감긴 비닐 띠: 고리 번호 기반 톱니 단차 + 비스듬한 기울기(y 오프셋)
            # bi 짝수/홀수 조합으로 4~5줄의 뚜렷한 비닐 랩 겹침 턱 생성
            band_phase = u_ax * bands * math.tau + 0.55 * math.sin(a + ph)
            band_wave = math.sin(band_phase)
            # 띠 경계 골(band_wave < -0.5)은 안쪽으로 파이고 그늘짐
            seam = max(0.0, -band_wave) ** 1.8
            band_step = 0.015 * band_wave - 0.012 * seam

            # 2) 장력 사선 주름(wrinkles)
            wr1 = math.sin(a * 8.0 + y0 * 11.0 + ph2) * 0.55
            wr2 = math.sin(a * 5.0 - y0 * 9.0 + ph) * 0.45
            n_val = _noise.noise(Vector((ca * 2.0 + ph, y0 * 2.4, sa * 2.0)))
            wrinkle = 0.011 * (wr1 + wr2) + 0.013 * n_val

            # 3) 끝면 방사형 비닐 겹침 주름(6갈래 접힘)
            if kind == 'cap':
                fold = math.sin(a * 6.0 + ph) * 0.65 + math.sin(a * 3.0 + ph2) * 0.35
                dy_fold = math.copysign(0.022 * fold + 0.010 * n_val, y0)
                rr = rad0 * (1.0 + 0.032 * fold + 0.022 * n_val)
                yy = y0 + dy_fold
                kv = max(0.10, min(1.0, 0.72 + 0.34 * fold - 0.18 * abs(n_val)))
            elif kind == 'shoulder':
                fold = math.sin(a * 6.0 + ph) * 0.55 + math.sin(a * 9.0 + y0 * 9.0) * 0.45
                rr = rad0 + band_step * 0.6 + wrinkle * 1.2 + 0.011 * fold
                yy = y0 + math.copysign(0.012 * fold, y0)
                kv = max(0.12, min(1.0, 0.74 - 0.40 * seam + 0.22 * fold))
            else:
                rr = rad0 + band_step + wrinkle
                # 비스듬히 감긴 띠가 실제 y 방향으로도 살짝 물결침
                yy = y0 + 0.022 * math.sin(a + ph)
                kv = max(0.12, min(1.0, 0.88 - 0.58 * seam + 0.16 * wr1 + 0.08 * n_val))

            x = ca * rr
            z = R + sa * rr

            # 4) 무게로 확실히 눌린 바닥(아래가 평평하게 눌리고 아래 옆구리가 살짝 퍼짐)
            if z < 0.32:
                t_flat = (0.32 - z) / 0.32
                z = z + squash * (t_flat ** 1.6) * 1.05
                x *= 1.0 + squash * 0.85 * (t_flat ** 1.15)
            if z < 0.0:
                z = 0.0

            v = bm.verts.new((x, yy, z))
            v[kl] = kv

            # 5) 바닥 흙·마른 짚 묻은 아래쪽 얼룩 (눈에 또렷이 읽히게 z < 0.46 영역까지 얼룩 튀김)
            dirt_n = _noise.noise(Vector((x * 2.6 + seed, yy * 2.6, z * 3.2)))
            h_dirt = max(0.0, (0.46 - z) / 0.46)
            cap_dirt = max(0.0, (0.22 - (half_L - abs(yy))) / 0.22) * 0.32 * max(0.0, dirt_n + 0.45)
            v[dl] = max(0.0, min(0.95, (h_dirt ** 1.15) * dirt_amt * (0.78 + 0.55 * dirt_n) + cap_dirt))
            ring.append(v)
        rings.append(ring)

    for i in range(len(rings) - 1):
        A, B = rings[i], rings[i + 1]
        for k in range(sides):
            if len(A) == 1:
                bm.faces.new((A[0], B[k], B[(k + 1) % sides]))
            elif len(B) == 1:
                bm.faces.new((A[k], A[(k + 1) % sides], B[0]))
            else:
                bm.faces.new((A[k], A[(k + 1) % sides], B[(k + 1) % sides], B[k]))

    bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
    p.add(bm, P[tint_hi], shade=0.18, grad=0.04)
    p.parts[-1]['dark'] = P['wrap_crease']
    p.parts[-1]['dirt'] = P['soil']
    p.sit()
    p.collider((1.2, 1.2, 1.2), loc=(0, 0, 0))
    return p.finish(budget=budget)


def bale_wrap():
    """곤포 사일리지(첫째 꼴). 겹쳐 감긴 흰 비닐 띠, 장력 주름, 끝면 방사형 접힘, 눌린 바닥과 흙 묻은 아래쪽. 지름 1.2m, 길이 1.2m."""
    return _bale_wrap('bale_wrap', seed=71, squash=0.085, bands=4.5, dirt_amt=0.85, budget=1150)


def bale_wrap_b():
    """곤포 사일리지(둘째 꼴). 비닐 감김과 주름 결이 다르고 조금 더 묵직하게 눌려 흙이 덜 묻은 꼴. 지름 1.2m, 길이 1.2m."""
    return _bale_wrap('bale_wrap_b', seed=74, squash=0.105, bands=5.5, dirt_amt=0.58, tint_hi='wrap', budget=1150)

def stone_small():
    """작은 돌. 땅에 흩뿌리는 각진 자연석. 폭 0.40m. subdiv=2(80세모)로 기존(156세모)보다 가볍고 각진 암석 질감을 살림."""
    p = Prop('stone_small', seed=81, ao=(0, 0.18, 0.70))
    p.faceted_rock(0.20, loc=(0, 0, 0.065), scale=(1.22, 0.94, 0.58), subdiv=2, planes=8, wobble=0.16,
                   flat_bottom=-0.055, color=P['stone'], color2=P['stone_light'], dark=P['stone_deep'], grad=0.18, seed=81)
    return p.finish(budget=140)


def stone_big():
    """큰 돌. 둑이나 물가에 두는 각진 바위 무더기(Bellwater 스타일). 주 바위 + 곁바위 + 밑동 끼임돌 둘 + 밀착된 눈. 폭 1.35m."""
    p = Prop('stone_big', seed=91, ao=(0, 0.46, 0.66))
    # 주 바위: subdiv=3으로 자연스런 깎인 암반 면과 능선(320 tris)
    bm_m = p.faceted_rock(0.52, loc=(-0.06, 0.02, 0.28), scale=(1.18, 0.96, 0.74), subdiv=3, planes=11, wobble=0.15,
                          flat_bottom=-0.26, color=P['stone'], color2=P['stone_light'], dark=P['stone_deep'], grad=0.16, seed=91)
    dl = bm_m.verts.layers.float.new('gd_dirt')
    for v in bm_m.verts:
        v[dl] = max(0.0, min(0.65, (0.20 - v.co.z) / 0.20 * 0.65))
    p.parts[-1]['dirt'] = P['moss_dry']
    # 옆에 기대어 박힌 곁바위
    p.faceted_rock(0.29, loc=(0.50, -0.20, 0.14), scale=(1.12, 0.98, 0.72), rot=(0.08, -0.12, 0.5),
                   subdiv=2, planes=9, wobble=0.15, flat_bottom=-0.12,
                   color=P['stone_dark'], color2=P['stone'], dark=P['stone_deep'], grad=0.16, seed=92)
    # 밑동 작은 끼임돌 둘(자연스런 암석 군집 접지)
    p.faceted_rock(0.14, loc=(-0.54, -0.26, 0.06), scale=(1.2, 0.9, 0.62), subdiv=2, planes=7, wobble=0.16,
                   flat_bottom=-0.05, color=P['stone_dark'], dark=P['stone_deep'], grad=0.14, seed=93)
    p.faceted_rock(0.12, loc=(0.18, -0.40, 0.05), scale=(1.15, 0.85, 0.58), subdiv=2, planes=7, wobble=0.16,
                   flat_bottom=-0.04, color=P['stone'], dark=P['stone_deep'], grad=0.14, seed=94)
    # 주 바위 윗면에 둥글게 밀착해 녹아내린 눈(모서리가 뜨지 않음)
    p.blob(0.32, loc=(-0.08, 0.02, 0.52), scale=(1.12, 0.94, 0.28), rot=(0.04, -0.05, 0.2),
           subdiv=2, wobble=0.22, color=P['snow'], ao=False, grad=0.03, shade=0.12)
    p.parts[-1]['dark'] = P['snow_shade']
    p.collider((1.3, 0.95, 0.65))
    return p.finish(budget=950)


def power_pole():
    """콘크리트 전봇대. 둑길 가에 줄지어 선다. 높이 8m, 지름 0.3m.
    철제 완금, V자 사선 버팀대(암타이), 다층 도자기 애자 셋, 하단 통신선 지지대, 발판 볼트, 클램프 밴드를 갖춘 한국 농촌 전주."""
    p = Prop('power_pole', seed=101, ao=(0, 1.1, 0.66), grad=0.05)
    # 콘크리트 전주 본체(아래 젖은 회색 -> 위 밝은 콘크리트)
    p.cyl(0.16, 0.105, 8.0, sides=10, bevel=0.025, seg=1, color=P['concrete_dark'], color2=P['concrete'])
    # 밑동 콘크리트 접지 턱 + 하부 보호 밴드
    p.cyl(0.185, 0.165, 0.18, loc=(0, 0, 0.0), sides=10, bevel=0.015, seg=1, color=P['concrete_dark'])
    # 전주 고정 철제 밴드(클램프) 4곳
    for z_band, rb in ((7.39, 0.118), (6.72, 0.125), (5.54, 0.132), (2.20, 0.152)):
        p.cyl(rb, rb, 0.055, loc=(0, 0, z_band), sides=10, bevel=0.005, seg=1, color=P['iron_dark'])
    # 발판 볼트(스텝볼트): 높이 2.5~6.4m 사이 좌우 교대 10개
    for idx in range(10):
        z_st = 2.55 + idx * 0.42
        sx = 1.0 if idx % 2 == 0 else -1.0
        p.plank((0.16, 0.024, 0.024), loc=(sx * 0.18, 0.0, z_st), bevel=0.004, color=P['iron_dark'])
    # 주 완금(철제 앵글 가로대, z=7.35) + 양쪽 사선 버팀대(암타이)
    p.plank((1.72, 0.085, 0.095), loc=(0, -0.05, 7.35), bevel=0.008, color=P['iron_dark'], color2=P['iron_rust'])
    for sx in (-1, 1):
        p.tube([(sx * 0.09, -0.04, 6.75), (sx * 0.64, -0.05, 7.36)], [0.018, 0.018], sides=4, tip=False, color=P['iron_dark'])
    # 다층 도자기 애자 셋(주름진 갓) + 철제 핀
    for x in (-0.70, 0.0, 0.70):
        z = 7.445
        p.cyl(0.016, 0.016, 0.06, loc=(x, -0.05, z), sides=6, bevel=0.0, color=P['iron_dark'], ao=False)
        p.lathe([
            (0.0, z + 0.04), (0.042, z + 0.04), (0.068, z + 0.075), (0.042, z + 0.105),
            (0.066, z + 0.14), (0.038, z + 0.175), (0.026, z + 0.21), (0.0, z + 0.22),
        ], sides=8, loc=(x, -0.05, 0), color=P['ceramic'], grad=0.05, ao=False)
    # 하단 통신선 지지 완금(z=5.52) + 작은 애자 둘
    p.plank((0.92, 0.065, 0.065), loc=(0, -0.06, 5.52), bevel=0.006, color=P['iron_dark'])
    for sx in (-1, 1):
        p.cyl(0.032, 0.026, 0.08, loc=(sx * 0.36, -0.06, 5.585), sides=6, bevel=0.008, seg=1, color=P['ceramic'], ao=False)
    # 주 완금 위 포슬한 눈
    p.snow_drift((1.56, 0.095, 0.045), loc=(0, -0.05, 7.445), seg_x=5, seg_y=2, wobble=0.01,
                 color=P['snow'], shade_col=P['snow_shade'])
    p.collider((0.3, 0.3, 7.4))
    return p.finish(budget=1250)


def bird_hide():
    """탐조대. 판을 바라보는 나무 오두막. 폭 2.4m, 깊이 2.0m, 높이 2.3m. 앞벽 1.0~1.67m 에 보는 틈. 뒤는 트여 있어 들어간다.
    벽과 창 틈의 위치, 충돌체 3개는 시험(test_walk_walls.gd)에 맞춰 그대로 두고, 판자 결·서까래·골판 지붕·관찰 선반·포슬 눈으로 다듬음."""
    p = Prop('bird_hide', seed=111, ao=(0, 0.72, 0.70), grad=0.08)
    rng = p.rng
    W, D, H = 2.4, 2.0, 2.3
    fy = -D / 2                         # 앞(블렌더 -Y)

    # 기초 각목(앞·뒤·좌·우) + 바닥 마루 널빤지(결이 보이게 6장)
    p.plank((W, D, 0.07), loc=(0, 0, 0.0), bevel=0.008, color=P['wood_dark'])
    n_fl = 6
    for i in range(n_fl):
        y = fy + 0.06 + (i + 0.5) * (D - 0.12) / n_fl
        col = P['wood_weathered'] if i % 2 == 0 else P['wood_dark']
        p.plank((W - 0.10, (D - 0.12) / n_fl - 0.015, 0.055), loc=(0, y, 0.068), bevel=0.006, color=col)

    # 앞벽: 틈 아래(0.12~0.98) 겹침 가로 판자 4단 + 틈 위(1.68~2.16) 2단(1.0~1.67m 창 틈 엄격 유지!)
    for (z0, z1, cnt) in ((0.12, 0.96, 4), (1.69, 2.15, 2)):
        bh = (z1 - z0) / cnt
        for i in range(cnt):
            col = P['wood'] if rng.random() < 0.55 else (P['wood_weathered'] if rng.random() < 0.6 else P['wood_dark'])
            p.plank((W - 0.14, 0.055, bh - 0.010), loc=(0, fy + 0.055, z0 + i * bh),
                    rot=(0.06, 0, 0), bevel=0.006, color=col)

    # 양 옆벽: 날렵한 세로 판자 8장씩 + 외벽 가로 보강 띠목(하방·중방·상방)
    for sx in (-1, 1):
        n = 8
        bw = (D - 0.24) / n
        for i in range(n):
            y = fy + 0.12 + (i + 0.5) * bw
            col = P['wood'] if rng.random() < 0.5 else (P['wood_weathered'] if rng.random() < 0.55 else P['wood_dark'])
            p.plank((0.055, bw - 0.012, 2.04), loc=(sx * (W / 2 - 0.055), y, 0.12), bevel=0.006, color=col)
        # 옆벽 바깥쪽 가로 띠목 2줄 + 중간 샛기둥
        for zr in (0.96, 2.08):
            p.plank((0.045, D - 0.16, 0.08), loc=(sx * (W / 2 - 0.018), 0.0, zr), bevel=0.006, color=P['wood_dark'])
        p.plank((0.075, 0.09, 2.08), loc=(sx * (W / 2 - 0.05), 0.0, 0.12), bevel=0.008, color=P['wood_dark'])

    # 네 모서리 기둥 + 뒤 들머리 상인방
    for sx in (-1, 1):
        for y in (fy + 0.07, D / 2 - 0.07):
            p.plank((0.14, 0.14, 2.22), loc=(sx * (W / 2 - 0.07), y, 0.0), bevel=0.010, color=P['wood_dark'])
    p.plank((W - 0.14, 0.10, 0.11), loc=(0, D / 2 - 0.07, 2.08), bevel=0.008, color=P['wood_dark'])

    # 관찰 틈의 넓은 나무 선반(팔걸이 턱) + 틈 위 차광 처마(빗물막이)
    p.plank((W - 0.16, 0.22, 0.055), loc=(0, fy + 0.12, 0.955), bevel=0.008, color=P['wood_light'])
    p.plank((W - 0.14, 0.24, 0.045), loc=(0, fy - 0.06, 1.665), rot=(0.24, 0, 0), bevel=0.006, color=P['wood_dark'])
    # 앞벽 중간 버팀 쫄대 둘(창 틈 아래만)
    for sx in (-0.52, 0.52):
        p.plank((0.06, 0.045, 0.84), loc=(sx, fy + 0.015, 0.12), bevel=0.005, color=P['wood_dark'])

    # 충돌체 3개 (test_walk_walls.gd 그대로 유지!)
    p.collider((W, 0.14, 2.2), loc=(0, fy + 0.07, 0))
    for sx in (-1, 1):
        p.collider((0.14, D, 2.2), loc=(sx * (W / 2 - 0.07), 0, 0))

    # 경사 지붕: 처마 서까래 7개 + 날렵한 지붕 판 + 세로 골판 리브 9줄 + 자연스런 포슬 눈
    tilt = math.atan2(0.25, D + 0.5)
    for i in range(7):
        rx = -W / 2 - 0.05 + i * (W + 0.10) / 6
        p.plank((0.065, D + 0.52, 0.08), loc=(rx, 0.0, 2.135), rot=(-tilt, 0, 0), bevel=0.006, color=P['wood_dark'])
    p.plank((W + 0.40, D + 0.60, 0.085), loc=(0, 0.0, 2.21), rot=(-tilt, 0, 0), bevel=0.012, color=P['roof'])
    for i in range(9):
        gx = -(W + 0.28) / 2 + i * (W + 0.28) / 8
        p.plank((0.055, D + 0.62, 0.035), loc=(gx, 0.0, 2.285), rot=(-tilt, 0, 0), bevel=0.005,
                color=P['roof_dark'] if i % 2 else P['roof_light'])
    # 지붕 위 포슬한 눈(처마와 골 끝이 살짝 드러나게)
    p.snow_drift((W + 0.28, D + 0.44, 0.115), loc=(0, 0.02, 2.31), rot=(-tilt, 0, 0),
                 seg_x=6, seg_y=5, wobble=0.022, color=P['snow'], shade_col=P['snow_shade'], rng=rng)
    return p.finish(budget=2300)


def sotdae():
    """솟대. 옹이가 남은 자연 나뭇가지 장대 끝에 손칼로 깎은 날렵한 나무 기러기 한 마리. 높이 4.0m. 새는 앞(+Z 게임 = 블렌더 -Y)을 본다."""
    p = Prop('sotdae', seed=121, ao=(0, 0.55, 0.68))
    # 자연스럽게 살짝 굽은 장대 + 잔가지 옹이 그루터기 둘
    p.tube([(0, 0, 0), (0.035, 0.01, 1.15), (-0.015, 0.03, 2.30), (0.015, 0.0, 3.34)],
           [0.088, 0.076, 0.066, 0.054], sides=8, tip=False, color=P['bark_dark'], color2=P['wood'], grad=0.14)
    p.tube([(0.02, 0.01, 1.45), (0.11, -0.02, 1.56)], [0.028, 0.014], sides=5, tip=True, color=P['wood_dark'])
    p.tube([(-0.01, 0.025, 2.45), (-0.10, 0.04, 2.55)], [0.024, 0.012], sides=5, tip=True, color=P['wood_dark'])
    # 밑동 고정 작은 돌 셋(접지감)
    for (dx, dy, sr, sd) in ((-0.12, -0.08, 0.09, 122), (0.12, -0.05, 0.08, 123), (0.0, 0.12, 0.085, 124)):
        p.faceted_rock(sr, loc=(dx, dy, sr * 0.45), scale=(1.2, 1.0, 0.65), subdiv=1, planes=6,
                       flat_bottom=-sr * 0.4, color=P['stone_dark'], dark=P['stone_deep'], seed=sd)
    # 장대 위 새를 묶은 새끼줄 + 촉
    p.rope_band(3.26, 0.064, thickness=0.014, sides=10, twists=7, sag=0.004, color=P['rope'], dark=P['straw_deep'])
    p.cyl(0.032, 0.028, 0.16, loc=(0, 0, 3.28), sides=6, bevel=0.0, color=P['wood_dark'], ao=False)

    # 손칼로 깎은 나무 기러기(유선형 몸통 + 양옆 날개 능선 + 우아한 S자 목 + 깎인 머리·부리 + 부채꼴 꼬리)
    z, k = 3.44, 1.65
    # 유선형 몸통(앞 -Y -> 뒤 +Y)
    body_prof = [
        (0.0,    -0.25 * k),
        (0.065 * k, -0.19 * k),
        (0.112 * k, -0.08 * k),
        (0.116 * k,  0.04 * k),
        (0.082 * k,  0.17 * k),
        (0.035 * k,  0.26 * k),
        (0.0,     0.30 * k),
    ]
    p.lathe(body_prof, sides=10, loc=(0, 0, z), rot=(-math.pi / 2, 0, 0),
            color=P['wood'], color2=P['wood_light'], grad=0.14, ao=False)
    # 양옆 깎은 날개 조각(약간 접힌 유선형)
    for sx in (-1, 1):
        p.plank((0.045 * k, 0.34 * k, 0.105 * k), loc=(sx * 0.088 * k, 0.05 * k, z - 0.02 * k),
                rot=(0.14, sx * -0.18, sx * 0.10), bevel=0.015, color=P['wood_dark'], ao=False)
    # 우아하게 솟은 목 + 머리 + 깎인 부리
    p.tube([
        (0, -0.15 * k, z + 0.02 * k),
        (0, -0.20 * k, z + 0.12 * k),
        (0, -0.22 * k, z + 0.22 * k),
        (0, -0.24 * k, z + 0.27 * k),
    ], [0.056 * k, 0.044 * k, 0.038 * k, 0.044 * k], sides=8, tip=False, color=P['wood'], ao=False)
    p.lathe([
        (0.0, -0.095 * k), (0.048 * k, -0.05 * k), (0.062 * k, 0.0), (0.054 * k, 0.06 * k), (0.0, 0.095 * k)
    ], sides=8, loc=(0, -0.25 * k, z + 0.28 * k), rot=(-math.pi / 2, 0, 0), color=P['wood_light'], ao=False)
    p.tube([(0, -0.32 * k, z + 0.28 * k), (0, -0.45 * k, z + 0.25 * k)],
           [0.028 * k, 0.007 * k], sides=6, tip=True, color=P['wood_dark'], ao=False)
    # 부채꼴 꼬리 깃(중앙 + 좌우 살짝 펼침)
    for ang_z, dy_t in ((0.0, 0.0), (-0.22, -0.02), (0.22, -0.02)):
        p.plank((0.085 * k, 0.24 * k, 0.024 * k), loc=(math.sin(ang_z) * 0.09 * k, (0.27 + dy_t) * k, z + 0.02 * k),
                rot=(-0.28, 0, ang_z), bevel=0.006, color=P['wood_dark'], ao=False)
    return p.finish(budget=1150)


def fence():
    """나무 울타리 한 칸. 깎은 말뚝 셋, 날렵한 가로 널빤지 둘, 사선 버팀목, 이음 꺾쇠/끈, 밀착된 포슬 눈. 길이 2.0m, 높이 1.05m."""
    p = Prop('fence', seed=131, ao=(0, 0.42, 0.70))
    rng = p.rng
    # 말뚝 셋: 각진 7각 통나무, 높이를 기억해 눈이 절대 공중에 뜨지 않게 정확히 밀착
    post_hs = []
    for idx, x in enumerate((-0.95, 0.0, 0.95)):
        h = 1.04 + rng.uniform(-0.04, 0.04)
        post_hs.append(h)
        tl = (rng.uniform(-0.03, 0.03), rng.uniform(-0.03, 0.03), rng.uniform(0, 1.0))
        col_p = P['wood_dark'] if idx != 1 else P['wood_weathered']
        p.cyl(0.056, 0.048, h, loc=(x, 0, 0), rot=tl, sides=7, bevel=0.012, seg=1,
              color=P['bark_dark'], color2=col_p, grad=0.14)
        # 말뚝 꼭대기에 딱 붙은 작은 포슬 눈 모자
        p.blob(0.055, loc=(x, 0, h - 0.005), scale=(1.1, 1.05, 0.42), subdiv=1, wobble=0.18,
               color=P['snow'], ao=False, grad=0.02, shade=0.10)
    # 가로 널빤지 둘(날렵한 plank)
    for zi, z in enumerate((0.39, 0.80)):
        ry = rng.uniform(-0.018, 0.018)
        col_r = P['wood'] if zi == 0 else P['wood_light']
        p.plank((2.06, 0.042, 0.095), loc=(0, -0.055, z), rot=(0, ry, 0), bevel=0.007, color=col_r)
        # 말뚝과 가로대 이음새의 철제 못/꺾쇠 띠
        for x in (-0.95, 0.0, 0.95):
            p.plank((0.032, 0.065, 0.105), loc=(x, -0.052, z - 0.005), bevel=0.004, color=P['iron_dark'])
    # 왼쪽 칸 사선 버팀목(시골 목조 울타리의 구조감)
    p.plank((0.92, 0.032, 0.065), loc=(-0.48, -0.022, 0.58), rot=(0, 0.38, 0), bevel=0.006, color=P['wood_weathered'])
    # 윗 가로대 위 울퉁불퉁 포슬한 눈 띠 두 조각(틈이 있어 자연스러움)
    p.snow_drift((0.88, 0.062, 0.038), loc=(-0.48, -0.055, 0.892), seg_x=4, seg_y=2, wobble=0.010,
                 color=P['snow'], shade_col=P['snow_shade'], rng=rng)
    p.snow_drift((0.86, 0.060, 0.036), loc=(0.48, -0.055, 0.892), seg_x=4, seg_y=2, wobble=0.010,
                 color=P['snow'], shade_col=P['snow_shade'], rng=rng)
    return p.finish(budget=950)


# ---------------- 지은 것 (웹 판에서 코드로 짓던 것을 같은 느낌의 glb 로) ----------------
def _t(p, w, h, d, x, y, z, color, rad=0.012, rx=0.0, ry=0.0, rz=0.0, seg=1, **kw):
    """집 세션(objects3d.js)의 자리 적기를 옮긴다. three.js 의 (x, 가운데 높이 y, 앞이 +z) 를 블렌더의 (x, -z, 바닥 높이) 로."""
    return p.plank((w, d, h), loc=(x, -z, y - h / 2), rot=(rx, rz, -ry), bevel=rad, seg=seg, color=color, **kw)


def farm_hut():
    """농막(바깥). Bellwater 3번 그림처럼 날렵한 목조 가구, 세로 널빤지 틈, 서까래, 기와 골 지붕, 포슬 눈,
    디딤돌과 장작더미, 장독대를 갖춘 한국 시골 농막. 크기·앞(+Z)·gd_glow·충돌체 3개는 그대로 유지."""
    p = Prop('farm_hut', seed=141, ao=(0, 0.55, 0.72), grad=0.08)
    rng = p.rng
    T = lambda *a, **k: _t(p, *a, **k)

    # 1) 돌 기단(기초석): 매끈한 통판 대신 돌 축대와 모서리 주춧돌
    T(2.68, 0.22, 2.08, 0, 0.11, 0, P['stone_dark'], 0.025)
    for sx in (-1, 1):
        for sz in (-1, 1):
            T(0.36, 0.24, 0.34, sx * 1.18, 0.12, sz * 0.90, P['stone'], 0.022)
    for x in (-0.65, 0.0, 0.65):
        T(0.56, 0.19, 0.14, x, 0.11, 1.00, P['stone'] if x == 0.0 else P['stone_light'], 0.018)

    # 2) 아래 널빤지 벽(하방) + 위 회벽 + 박공 삼각 벽(빈틈 없이 지붕 경사에 딱 맞춤)
    T(2.38, 0.78, 1.78, 0, 0.60, 0, R['post'], 0.010)          # 널빤지 사이 짙은 속벽
    T(2.34, 1.30, 1.74, 0, 1.60, 0, R['plaster'], 0.014, color2=P['plaster_shade'])
    # 앞·뒤 세로 널빤지(결이 또렷함)
    for sz in (1, -1):
        n_b = 9
        for i in range(n_b):
            bx = -1.12 + (i + 0.5) * 2.24 / n_b
            if sz == 1 and abs(bx) < 0.42:
                continue
            col = R['board'] if (i + sz) % 3 else (P['wood'] if i % 2 else P['wood_weathered'])
            T(2.24 / n_b - 0.016, 0.78, 0.045, bx, 0.60, sz * 0.905, col, 0.005)
    # 좌·우 세로 널빤지
    for sx in (-1, 1):
        n_s = 7
        for i in range(n_s):
            bz = -0.82 + (i + 0.5) * 1.64 / n_s
            col = R['board'] if i % 2 == 0 else P['wood']
            T(0.045, 0.78, 1.64 / n_s - 0.016, sx * 1.205, 0.60, bz, col, 0.005)

    # 3) 목조 기둥·도리·인방·박공 보(날렵한 각재)
    for sx in (-1, 1):
        for z in (0.90, -0.90):
            T(0.15, 2.18, 0.15, sx * 1.20, 1.19, z, R['post'], 0.012)
        T(0.16, 0.15, 1.98, sx * 1.20, 2.21, 0, R['post'], 0.012)
        T(0.08, 0.08, 1.88, sx * 1.21, 1.00, 0, R['trim'], 0.008)
        # 박공 삼각 벽(prism) + 박공 대공(세로 기둥)
        p.prism([(-0.92, 0.0), (0.92, 0.0), (0.0, 0.88)], 0.12, loc=(sx * 1.16, 0.0, 2.25), bevel=0.008, color=R['plaster'])
        T(0.10, 0.84, 0.10, sx * 1.20, 2.67, 0.0, R['post'], 0.008)
    for z in (0.90, -0.90):
        T(2.58, 0.15, 0.16, 0, 2.21, z, R['post'], 0.012)
        T(2.50, 0.08, 0.08, 0, 1.00, z * 1.015, R['trim'], 0.008)

    # 4) 맞배 기와/골판 지붕 + 처마 서까래 + 세로 기와골 + 용마루 + 포슬 눈
    run, rise = 1.32, 0.90
    L, sl = math.hypot(run, rise), math.atan2(rise, run)
    # 앞뒤 처마 서까래 9개씩
    for s in (-1, 1):
        for i in range(9):
            rx_p = -1.36 + i * 2.72 / 8
            T(0.06, 0.075, L + 0.06, rx_p, 2.26 + rise / 2, s * run / 2, R['post'], 0.006, rx=s * sl)
        # 지붕 바탕판
        T(3.04, 0.10, L + 0.12, 0, 2.33 + rise / 2, s * run / 2, P['roof_dark'], 0.012, rx=s * sl)
        # 세로 기와 등줄기(골 11줄)
        for i in range(11):
            gx = -1.42 + i * 2.84 / 10
            T(0.065, 0.048, L + 0.14, gx, 2.39 + rise / 2, s * run / 2, P['roof_light'] if i % 2 == 0 else P['roof'], 0.008, rx=s * sl)
        # 처마 앞 박공판(풍판)
        T(3.08, 0.11, 0.045, 0, 2.28, s * (run + 0.04), R['post'], 0.008)
        # 지붕 위 포슬 눈(처마 끝과 기와골 끝이 살짝 드러나게)
        p.snow_drift((2.92, L - 0.16, 0.11), loc=(0, -s * (run / 2 - 0.02), 2.45 + rise / 2),
                     rot=(s * sl, 0, 0), seg_x=7, seg_y=4, wobble=0.020, color=P['snow'], shade_col=P['snow_shade'], rng=rng)
    # 용마루 기와 + 용마루 위 눈
    T(3.10, 0.14, 0.20, 0, 2.34 + rise + 0.06, 0, P['roof_dark'], 0.016)
    p.snow_drift((3.04, 0.24, 0.095), loc=(0, 0, 2.34 + rise + 0.14), seg_x=6, seg_y=2, wobble=0.014,
                 color=P['snow'], shade_col=P['snow_shade'], rng=rng)

    # 5) 창문 셋 (gd_glow 유지!) + 창틀·격자살·창턱 눈
    def win(x, z, f):
        T(0.56, 0.50, 0.04, x, 1.45, z + f * 0.008, R['glass'], 0.006, glow=True)
        T(0.74, 0.085, 0.11, x, 1.74, z + f * 0.04, R['trim'], 0.010)
        T(0.80, 0.075, 0.18, x, 1.17, z + f * 0.07, R['trim'], 0.010)
        for sx in (-1, 1):
            T(0.08, 0.62, 0.095, x + sx * 0.32, 1.45, z + f * 0.04, R['trim'], 0.008)
        T(0.042, 0.50, 0.055, x, 1.45, z + f * 0.032, R['trim'], 0.005)
        T(0.56, 0.042, 0.055, x, 1.45, z + f * 0.032, R['trim'], 0.005)
        p.snow_drift((0.72, 0.12, 0.035), loc=(x, -(z + f * 0.10), 1.21), seg_x=3, seg_y=2, wobble=0.008,
                     color=P['snow'], shade_col=P['snow_shade'], rng=rng)
    win(-0.76, 0.90, 1)
    win(0.76, 0.90, 1)
    win(-0.15, -0.90, -1)

    # 6) 나무 대문 + 경첩 + 차양(까치발 포함) + 문 옆 등(gd_glow 유지!)
    for i in range(4):
        T(0.182, 1.76, 0.06, -0.285 + i * 0.19, 1.03, 0.93, R['door2'] if i % 2 else R['door'], 0.006)
    for y in (0.40, 1.64):
        T(0.76, 0.09, 0.045, 0, y, 0.97, R['post'], 0.006)
    # 문 경첩 둘 + 놋쇠 손잡이
    for y in (0.48, 1.56):
        T(0.16, 0.045, 0.03, -0.28, y, 0.985, P['iron_dark'], 0.004)
    for sx in (-1, 1):
        T(0.10, 1.96, 0.12, sx * 0.44, 1.06, 0.94, R['trim'], 0.010)
    T(1.04, 0.11, 0.12, 0, 2.02, 0.94, R['trim'], 0.010)
    # 문 차양 + 양쪽 사선 까치발 + 포슬 눈
    T(1.22, 0.065, 0.54, 0, 2.17, 1.13, P['roof'], 0.008, rx=0.30)
    for sx in (-1, 1):
        p.tube([(sx * 0.50, -0.94, 1.88), (sx * 0.50, -1.26, 2.09)], [0.028, 0.026], sides=4, tip=False, color=R['post'])
    p.snow_drift((1.14, 0.44, 0.055), loc=(0, -1.12, 2.22), rot=(0.30, 0, 0), seg_x=4, seg_y=2, wobble=0.012,
                 color=P['snow'], shade_col=P['snow_shade'], rng=rng)
    p.blob(0.038, loc=(0.27, -0.99, 1.05), subdiv=1, wobble=0.0, color=R['brass'], ao=False)
    # 문 옆 등(gd_glow) + 쇠 갓 + 벽 브래킷
    T(0.12, 0.18, 0.12, 0.66, 1.80, 1.02, R['fire'], 0.015, glow=True)
    p.cyl(0.11, 0.04, 0.06, loc=(0.66, -1.02, 1.89), sides=8, bevel=0.006, seg=1, color=P['iron_dark'])
    T(0.04, 0.04, 0.12, 0.66, 1.90, 0.96, P['iron_dark'], 0.004)

    # 7) 각진 돌 디딤돌 2단 + 연통(삿갓 갓 포함)
    p.faceted_rock(0.50, loc=(0.0, -1.22, 0.06), scale=(1.15, 0.50, 0.18), subdiv=2, planes=7, wobble=0.08,
                   flat_bottom=-0.06, color=P['stone'], dark=P['stone_deep'], seed=142)
    p.faceted_rock(0.36, loc=(0.06, -1.58, 0.045), scale=(1.05, 0.48, 0.16), subdiv=2, planes=7, wobble=0.08,
                   flat_bottom=-0.045, color=P['stone_light'], dark=P['stone_deep'], seed=143)
    p.cyl(0.085, 0.085, 1.02, loc=(-0.78, 0.44, 2.74), sides=10, bevel=0.008, seg=1, color=P['iron_dark'])
    p.cyl(0.105, 0.105, 0.04, loc=(-0.78, 0.44, 3.45), sides=10, bevel=0.004, seg=1, color=P['iron_rust'])
    p.cyl(0.18, 0.03, 0.08, loc=(-0.78, 0.44, 3.77), sides=8, bevel=0.005, seg=1, color=P['iron_dark'])

    # 8) 문 오른쪽 장작더미(지붕/받침 + 장작)
    T(0.74, 0.05, 0.38, 0.70, 0.20, 1.14, R['trim'], 0.008)
    for sx in (-0.30, 0.30):
        T(0.06, 0.18, 0.34, 0.70 + sx, 0.09, 1.14, R['post'], 0.006)
    for row, (n, r0) in enumerate(((4, 0.075), (3, 0.074), (2, 0.068))):
        for i in range(n):
            x = 0.70 + (i - (n - 1) / 2) * 0.155
            y = 0.23 + r0 + row * 0.128
            q = r0 * (0.90 + rng.random() * 0.18)
            ln = 0.32 + rng.random() * 0.05
            p.cyl(q, q, ln, loc=(x, -(1.14 - ln / 2), y), rot=(math.pi / 2, 0, rng.uniform(-0.06, 0.06)),
                  sides=7, bevel=0.008, seg=1, color=R['log'])
            p.cyl(q * 0.80, q * 0.80, 0.012, loc=(x, -(1.14 + ln / 2) + 0.002, y), rot=(math.pi / 2, 0, 0),
                  sides=7, bevel=0, color=R['log_end'], ao=False)

    # 9) 왼쪽 장독대(돌 받침 + 옹기 3개 + 테두리 뚜껑 + 포슬 눈)
    T(0.68, 0.14, 0.56, -1.62, 0.07, 0.50, P['stone'], 0.018)
    for (x, z, k) in ((-1.75, 0.40, 1.1), (-1.50, 0.60, 0.86), (-1.72, 0.67, 0.72)):
        prof = [(0, 0), (0.11, 0), (0.16, 0.03), (0.205, 0.12), (0.218, 0.21), (0.195, 0.30),
                (0.145, 0.36), (0.125, 0.375), (0.135, 0.395), (0.12, 0.405), (0, 0.405)]
        p.lathe([(r * k, z0 * k + 0.14) for r, z0 in prof], sides=12, loc=(x, -z, 0), color=R['jar'], grad=0.22)
        p.lathe([(r * k, z0 * k + 0.14 + 0.405 * k) for r, z0 in
                 [(0, 0.068), (0.075, 0.062), (0.125, 0.036), (0.138, 0.008), (0.12, 0), (0, 0)]],
                sides=12, loc=(x, -z, 0), color=P['snow'], ao=False, grad=0.02)

    p.collider((2.5, 1.9, 2.3))
    p.collider((0.76, 0.44, 0.7), loc=(0.7, -1.14, 0))
    p.collider((0.68, 0.6, 0.6), loc=(-1.62, -0.5, 0))
    return p.finish(budget=4600)


def greenhouse():
    """작은 비닐하우스(단동). 폭 2.6m, 높이 2.0m, 길이 2.8m.
    갈빗대 사이로 장력이 잡혀 살짝 패인 비닐 곡면, 강관 갈빗대 6개와 가로 도리대, 측창 말아올린 비닐 띠,
    흙덮기 밑단, 출입문 틀과 가로살·사선대, 자연스런 지붕 눈."""
    import bmesh
    from mathutils import noise as _noise
    p = Prop('greenhouse', seed=151, ao=(0, 0.52, 0.72), grad=0.05)
    rng = p.rng
    W, H, Lg = 2.6, 2.0, 2.8
    arch_pts = []
    n_arc = 14
    for i in range(n_arc + 1):
        a = math.pi * i / n_arc
        arch_pts.append((math.cos(a) * W / 2, math.sin(a) * (H - 0.38) + 0.38))
    prof = [(W / 2, 0.0)] + arch_pts + [(-W / 2, 0.0)]

    # 1) 장력 패임(scalloping)과 바닥 흙덮기가 표현된 비닐 본체
    rib_ys = [-Lg / 2 + i * Lg / 5 for i in range(6)]     # 6개 갈빗대 자리
    y_slices = []
    for i in range(5):
        y_slices.append((rib_ys[i], 1.0))                 # 갈빗대 위(볼록)
        y_slices.append(((rib_ys[i] + rib_ys[i + 1]) * 0.5, 0.968))   # 갈빗대 사이(장력 패임)
    y_slices.append((rib_ys[-1], 1.0))

    bm = bmesh.new()
    kl = bm.verts.layers.float.new('gd_k')
    dl = bm.verts.layers.float.new('gd_dirt')
    rings = []
    for yy, sc_r in y_slices:
        ring = []
        for idx, (x0, z0) in enumerate(prof):
            is_base = (z0 < 0.01)
            k_sc = 1.0 if is_base else sc_r
            n = _noise.noise(Vector((x0 * 1.8, yy * 1.8, z0 * 1.8)))
            xx = x0 * k_sc + (0.0 if is_base else 0.010 * n)
            zz = z0 * (1.0 if is_base else (0.985 + 0.015 * k_sc)) + (0.0 if is_base else 0.008 * n)
            v = bm.verts.new((xx, yy, zz))
            # 갈빗대 사이는 살짝 그늘지고, 갈빗대 근처 주름 표현
            v[kl] = 0.88 if sc_r > 0.99 else 0.56
            v[dl] = max(0.0, min(0.85, (0.28 - zz) / 0.28 * (0.72 + 0.35 * n)))
            ring.append(v)
        rings.append(ring)
    nn = len(prof)
    for j in range(len(rings) - 1):
        for k in range(nn - 1):
            bm.faces.new((rings[j][k], rings[j][k + 1], rings[j + 1][k + 1], rings[j + 1][k]))
    # 앞뒤 막음
    bm.faces.new(list(reversed(rings[0])))
    bm.faces.new(rings[-1])
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
    # 약간 서늘한 연녹회빛 비닐(prop.gdshader에서 지붕 눈과 자동 분기되어 비닐 광택 유지!)
    p.add(bm, '#C9D5D2', grad=0.06, shade=0.14)
    p.parts[-1]['dark'] = P['vinyl_crease']
    p.parts[-1]['dirt'] = P['wrap_dirty']

    # 2) 아치형 강관 파이프 갈빗대 6개 + 길이 방향 가로 도리대 5줄
    for yy in rib_ys:
        pts = [(x * 1.014, yy, z * 1.010 + 0.006) for x, z in prof]
        p.tube(pts, 0.028, sides=5, tip=False, color=P['vinyl_frame'], grad=0.04)
    for p_idx in (2, 5, 8, 11, 14):
        x0, z0 = prof[p_idx]
        p.tube([(x0 * 1.008, -Lg / 2, z0 * 1.006), (x0 * 1.008, Lg / 2, z0 * 1.006)],
               0.020, sides=4, tip=False, color=P['vinyl_frame'], grad=0.04)
    # 양옆 측창 말아올린 비닐 띠(환기 롤)
    for sx in (-1, 1):
        p.cyl(0.055, 0.055, Lg - 0.06, loc=(sx * (W / 2 + 0.02), -Lg / 2 + 0.03, 0.44),
              rot=(-math.pi / 2, 0, 0), sides=7, bevel=0.01, seg=1, color=P['vinyl_crease'])

    # 3) 앞 출입문(목재/강관 문틀 + 가로살 + 사선 버팀대 + 손잡이) + 뒷면 작은 환기창
    fy = -Lg / 2 - 0.025
    for sx in (-1, 1):
        p.plank((0.075, 0.075, 1.74), loc=(sx * 0.45, fy, 0.0), bevel=0.008, color=R['trim'])
    p.plank((0.98, 0.075, 0.075), loc=(0, fy, 1.71), bevel=0.008, color=R['trim'])
    p.plank((0.84, 0.045, 0.06), loc=(0, fy - 0.01, 0.88), bevel=0.006, color=R['trim'])
    p.plank((0.84, 0.045, 0.05), loc=(0, fy - 0.01, 0.10), bevel=0.006, color=R['trim'])
    p.tube([(-0.40, fy - 0.015, 0.86), (0.40, fy - 0.015, 0.14)], [0.022, 0.022], sides=4, tip=False, color=R['trim'])
    p.plank((0.035, 0.05, 0.14), loc=(0.34, fy - 0.035, 0.90), bevel=0.005, color=P['iron_dark'])
    # 뒷면 환기창 틀
    by = Lg / 2 + 0.022
    for sx in (-1, 1):
        p.plank((0.05, 0.05, 0.56), loc=(sx * 0.36, by, 1.05), bevel=0.006, color=R['trim'])
    for sz in (1.05, 1.56):
        p.plank((0.78, 0.05, 0.05), loc=(0, by, sz), bevel=0.006, color=R['trim'])

    # 4) 지붕 아치 곡면에 착 밀착해 흘러내린 포슬 눈(좌우 가장자리가 아치에 따라 아래로 휘어 뜸 없음)
    bm_sn = p.snow_drift((1.24, Lg - 0.18, 0.095), loc=(0, 0, H - 0.005), seg_x=6, seg_y=6, wobble=0.020,
                         color=P['snow'], shade_col=P['snow_shade'], rng=rng)
    for v in bm_sn.verts:
        # 아치 곡률(반지름 1.3m, 높이 1.62m)에 맞춰 x^2 만큼 아래로 구부림
        v.co.z -= 0.44 * (v.co.x * v.co.x)
    bmesh.ops.recalc_face_normals(bm_sn, faces=bm_sn.faces[:])
    p.collider((W, Lg, H))
    return p.finish(budget=1950)


def pavilion():
    """정자. 바닥 2.4m 네모, 마루 높이 0.42m, 둥근 기둥 넷과 주춧돌, 마루 널빤지와 세 면 난간(앞은 트임),
    처마 서까래와 기와골·추녀마루가 있는 팔작/사모 지붕(끝 3.55m), 자연스런 눈. 기둥 충돌체 4개와 마루 높이는 시험에 맞춰 엄격 유지."""
    import bmesh
    p = Prop('pavilion', seed=161, ao=(0, 0.55, 0.72))
    rng = p.rng
    S = 2.4

    # 1) 돌 기단 + 모서리 초석(주춧돌) + 2단 디딤돌
    p.plank((S, S, 0.30), loc=(0, 0, 0.0), bevel=0.025, color=P['stone_dark'], color2=P['stone'])
    for sx in (-1, 1):
        for sy in (-1, 1):
            p.cyl(0.16, 0.13, 0.12, loc=(sx * 0.95, sy * 0.95, 0.30), sides=8, bevel=0.012, seg=1, color=P['stone_light'])
    p.plank((0.92, 0.36, 0.15), loc=(0, -S / 2 - 0.10, 0.0), bevel=0.018, color=P['stone'])
    p.plank((0.84, 0.24, 0.14), loc=(0, -S / 2 + 0.06, 0.15), bevel=0.014, color=P['stone_light'])

    # 2) 마루 널빤지(총 높이 0.42m 유지!) + 귀틀 테두리
    p.plank((S - 0.16, S - 0.16, 0.06), loc=(0, 0, 0.30), bevel=0.010, color=P['wood_dark'])
    n_pl = 7
    for i in range(n_pl):
        py = -(S - 0.26) / 2 + (i + 0.5) * (S - 0.26) / n_pl
        p.plank((S - 0.24, (S - 0.26) / n_pl - 0.014, 0.06), loc=(0, py, 0.36), bevel=0.006,
                color=P['wood'] if i % 2 == 0 else P['wood_light'])

    # 3) 낮은 세 면 나무 난간(앞 -Y 들머리는 열어두어 걸어 들어가게!)
    rail_h = 0.78
    # 뒤(+Y)와 좌우(±X) 난간 손잡이와 살대
    p.plank((1.84, 0.075, 0.055), loc=(0, 0.95, rail_h), bevel=0.008, color=P['wood_dark'])
    p.plank((1.84, 0.045, 0.040), loc=(0, 0.95, 0.56), bevel=0.006, color=P['wood'])
    for rx in (-0.56, 0.0, 0.56):
        p.plank((0.055, 0.055, 0.38), loc=(rx, 0.95, 0.41), bevel=0.006, color=P['wood_dark'])
    for sx in (-1, 1):
        p.plank((0.075, 1.84, 0.055), loc=(sx * 0.95, 0, rail_h), bevel=0.008, color=P['wood_dark'])
        p.plank((0.045, 1.84, 0.040), loc=(sx * 0.95, 0, 0.56), bevel=0.006, color=P['wood'])
        for ry in (-0.56, 0.0, 0.56):
            p.plank((0.055, 0.055, 0.38), loc=(sx * 0.95, ry, 0.41), bevel=0.006, color=P['wood_dark'])

    # 4) 둥근 기둥 넷 + 창방 + 보 + 화반(공포 간략)
    for sx in (-1, 1):
        for sy in (-1, 1):
            p.cyl(0.098, 0.082, 2.08, loc=(sx * 0.95, sy * 0.95, 0.40), sides=10, bevel=0.010, seg=1,
                  color=P['wood_dark'], color2=P['wood'])
            # 기둥 머리 주두(받침목)
            p.plank((0.24, 0.24, 0.08), loc=(sx * 0.95, sy * 0.95, 2.40), bevel=0.008, color=P['wood_dark'])
    for sy in (-1, 1):
        p.plank((2.18, 0.12, 0.14), loc=(0, sy * 0.95, 2.34), bevel=0.010, color=P['wood_dark'])
        p.plank((0.12, 2.18, 0.14), loc=(sy * 0.95, 0, 2.34), bevel=0.010, color=P['wood_dark'])
        # 처마 서까래(네 면 각 5개씩, 지붕 아래에서 처마를 받쳐 위를 뚫지 않음)
        for i in range(5):
            off = -0.78 + i * 1.56 / 4
            p.plank((0.055, 0.68, 0.055), loc=(off, sy * 1.18, 2.38), rot=(sy * 0.18, 0, 0), bevel=0.005, color=P['wood'])
            p.plank((0.68, 0.055, 0.055), loc=(sy * 1.18, off, 2.38), rot=(0, -sy * 0.18, 0), bevel=0.005, color=P['wood'])

    # 5) 사모 기와 지붕: 기와 골 굴곡 + 네 귀 들림 + 추녀마루 능선 4줄 + 꼭대기 절병통 + 자연스런 눈
    prof = [(0, 3.50), (0.35, 3.32), (0.95, 2.95), (1.55, 2.62), (1.95, 2.52), (2.02, 2.47), (1.90, 2.42), (1.30, 2.52), (0, 2.75)]
    sn_prof = [(0, 3.55), (0.38, 3.37), (0.90, 3.04), (1.36, 2.78), (1.28, 2.74), (0, 3.02)]
    for (prf, col, dark_c, ao, is_roof) in (
        (prof, P['roof'], P['roof_dark'], True, True),
        (sn_prof, P['snow'], P['snow_shade'], False, False),
    ):
        bm = bmesh.new()
        kl = bm.verts.layers.float.new('gd_k')
        rings = []
        N_SIDES = 32 if is_roof else 24
        for r, z in prf:
            if r < 1e-4:
                v = bm.verts.new((0, 0, z))
                v[kl] = 0.90
                rings.append([v])
                continue
            ring = []
            for k in range(N_SIDES):
                a = k / N_SIDES * math.tau + math.pi / 4
                sq = 1.0 / max(abs(math.cos(a)), abs(math.sin(a))) ** 0.62
                corner = abs(math.cos(2 * (a - math.pi / 4)))
                lift = (r / 2.02) ** 3 * 0.24 * corner ** 4
                # 기와 골(기와 등줄기)과 네 귀 추녀마루 강조
                ridge = (0.018 * math.cos(k * math.pi) * (r / 2.02)) if is_roof else (0.014 * math.sin(a * 8.0 + 1.2))
                hip = (0.032 * (corner ** 8) * (r / 2.02)) if is_roof else 0.0
                v = bm.verts.new((math.cos(a) * r * sq * 0.92, math.sin(a) * r * sq * 0.92, z + lift + ridge + hip))
                v[kl] = (0.78 + 0.22 * math.cos(k * math.pi)) if is_roof else (0.70 + 0.25 * math.sin(a * 6.0))
                ring.append(v)
            rings.append(ring)
        for i in range(len(rings) - 1):
            A, B = rings[i], rings[i + 1]
            for k in range(N_SIDES):
                if len(A) == 1:
                    bm.faces.new((A[0], B[k], B[(k + 1) % N_SIDES]))
                elif len(B) == 1:
                    bm.faces.new((A[k], A[(k + 1) % N_SIDES], B[0]))
                else:
                    bm.faces.new((A[k], A[(k + 1) % N_SIDES], B[(k + 1) % N_SIDES], B[k]))
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
        p.add(bm, col, ao=ao, grad=0.10 if ao else 0.02, shade=0.18 if is_roof else 0.12)
        p.parts[-1]['dark'] = dark_c

    # 지붕 꼭대기 절병통(상투 기와)
    p.lathe([(0, 3.50), (0.11, 3.50), (0.08, 3.57), (0.10, 3.63), (0.04, 3.69), (0, 3.71)],
            sides=8, color=P['roof_dark'], ao=False)

    # 기둥 충돌체 넷 (test_walk_walls.gd 엄격 유지!)
    for sx in (-1, 1):
        for sy in (-1, 1):
            p.collider((0.22, 0.22, 2.6), loc=(sx * 0.95, sy * 0.95, 0))
    return p.finish(budget=2300)


def stone_wall():
    """돌담 한 칸. 크고 작은 각진 자연석(subdiv=2)을 두 켜로 단단히 맞물려 쌓고 둥글게 녹아내린 포슬 눈을 얹음. 길이 1.7m, 높이 0.60m."""
    p = Prop('stone_wall', seed=171, ao=(0, 0.34, 0.66))
    rng = p.rng
    # 아래 켜: 굵은 기단석 6개(subdiv=2 -> 80 tris/개)
    for i in range(6):
        x = -0.84 + (i + 0.5) * 1.68 / 6
        r = rng.uniform(0.165, 0.198)
        col = P['stone'] if rng.random() < 0.55 else P['stone_dark']
        p.faceted_rock(r, loc=(x, rng.uniform(-0.025, 0.025), r * 0.72),
                       scale=(1.22, 1.28, 0.82), rot=(rng.uniform(-0.08, 0.08), rng.uniform(-0.08, 0.08), rng.uniform(0, 3.14)),
                       subdiv=2, planes=8, wobble=0.14, flat_bottom=-r * 0.62,
                       color=col, color2=P['stone_light'], dark=P['stone_deep'], grad=0.16, seed=171 + i)
    # 윗 켜: 아래 켜 돌 위에 빈틈 없이 단단히 맞물려 포개지는 돌 5개
    for i in range(5):
        x = -0.84 + (i + 1.0) * 1.68 / 6 + rng.uniform(-0.02, 0.02)
        r = rng.uniform(0.145, 0.175)
        col = P['stone_light'] if rng.random() < 0.45 else (P['stone'] if rng.random() < 0.7 else P['stone_dark'])
        p.faceted_rock(r, loc=(x, rng.uniform(-0.02, 0.02), 0.25 + r * 0.42),
                       scale=(1.28, 1.22, 0.74), rot=(rng.uniform(-0.07, 0.07), rng.uniform(-0.07, 0.07), rng.uniform(0, 3.14)),
                       subdiv=2, planes=8, wobble=0.14,
                       color=col, color2=P['stone_light'], dark=P['stone_deep'], grad=0.16, seed=181 + i)
    # 돌담 꼭대기에 둥글게 밀착해 얹힌 포슬 눈 3덩이(사각 판자 느낌 제거)
    for (sx, sr, scx) in ((-0.48, 0.24, 1.55), (0.04, 0.25, 1.65), (0.50, 0.22, 1.45)):
        p.blob(sr, loc=(sx, rng.uniform(-0.02, 0.02), 0.44), scale=(scx, 0.82, 0.34),
               subdiv=2, wobble=0.22, color=P['snow'], ao=False, grad=0.02, shade=0.12)
        p.parts[-1]['dark'] = P['snow_shade']
    p.collider((1.7, 0.45, 0.65))
    return p.finish(budget=1250)


def water_gate():
    """물꼬. 논둑을 터서 물을 대는 나무 수문. 홈 파인 문틀 말뚝, 멍에 가로대, 3단 겹침 수문 판자와 손잡이 막대, 물막이 각진 돌 무더기."""
    p = Prop('water_gate', seed=181, ao=(0, 0.24, 0.68))
    # 양쪽 각진 나무 문틀 기둥 + 위 멍에 가로대
    for sx in (-1, 1):
        p.plank((0.07, 0.075, 0.40), loc=(sx * 0.18, 0, 0.0), bevel=0.008, color=P['wood_dark'], color2=P['wood_weathered'])
        # 안쪽 문틀 가이드 홈 쫄대
        p.plank((0.022, 0.022, 0.34), loc=(sx * 0.145, -0.028, 0.02), bevel=0.003, color=P['wood_dark'])
        p.plank((0.022, 0.022, 0.34), loc=(sx * 0.145,  0.028, 0.02), bevel=0.003, color=P['wood_dark'])
    p.plank((0.48, 0.075, 0.055), loc=(0, 0, 0.365), bevel=0.008, color=P['wood'])
    # 3단 겹침 수문 널빤지 + 가운데 손잡이 막대와 걸쇠 핀
    for i in range(3):
        p.plank((0.29, 0.028, 0.072), loc=(0, 0, 0.03 + i * 0.074), bevel=0.004,
                color=P['wood_weathered'] if i == 0 else P['wood'])
    p.plank((0.036, 0.036, 0.38), loc=(0, -0.02, 0.06), bevel=0.005, color=P['wood_light'])
    p.plank((0.12, 0.028, 0.028), loc=(0, -0.02, 0.42), bevel=0.004, color=P['wood_dark'])
    # 양쪽 물막이 각진 자연석 4개
    for idx, (x, y, r) in enumerate(((-0.27, 0.04, 0.085), (0.28, -0.03, 0.075), (-0.24, -0.07, 0.06), (0.14, 0.10, 0.06))):
        p.faceted_rock(r, loc=(x, y, r * 0.42), scale=(1.25, 1.0, 0.65), subdiv=1, planes=6, wobble=0.16,
                       flat_bottom=-r * 0.38, color=P['stone'] if idx % 2 == 0 else P['stone_dark'],
                       dark=P['stone_deep'], seed=185 + idx)
    return p.finish(budget=650)


def sign_post():
    """푯말. 깎은 말뚝과 뒷면 버팀대, 가로 널빤지 셋을 이은 푯말 판, 작은 맞배 비가림 지붕과 밀착된 눈. 높이 0.78m, 판 앞은 +Z 게임."""
    p = Prop('sign_post', seed=191, ao=(0, 0.32, 0.70))
    rng = p.rng
    # 말뚝 + 뒷면 사선 버팀목(뒤 땅에서 말뚝 중간으로 정확히 기대어 받침) + 뒷면 가로 받침 쫄대
    p.cyl(0.042, 0.036, 0.66, sides=7, bevel=0.008, seg=1, color=P['bark_dark'], color2=P['wood_dark'])
    p.tube([(0.0, 0.19, 0.0), (0.0, 0.02, 0.34)], [0.022, 0.020], sides=5, tip=False, color=P['wood_dark'])
    for bz in (0.48, 0.62):
        p.plank((0.36, 0.024, 0.032), loc=(0, -0.012, bz), bevel=0.004, color=P['wood_dark'])
    # 앞면 푯말 판(3장 가로 판자 이어붙임, 글자 자리는 평탄하게)
    for i in range(3):
        p.plank((0.42, 0.028, 0.076), loc=(0, -0.038, 0.445 + i * 0.080), bevel=0.005,
                color=P['wood_light'] if i == 1 else P['wood'])
    # 작은 맞배 비가림 지붕 처마 + 밀착된 포슬 눈
    for s in (-1, 1):
        p.plank((0.48, 0.095, 0.022), loc=(0, -0.032 + s * 0.036, 0.705), rot=(-s * 0.35, 0, 0), bevel=0.004, color=P['wood_dark'])
    p.blob(0.06, loc=(0, -0.032, 0.735), scale=(3.5, 1.15, 0.50), subdiv=2, wobble=0.16,
           color=P['snow'], ao=False, grad=0.02, shade=0.12)
    p.parts[-1]['dark'] = P['snow_shade']
    return p.finish(budget=520)


def reed_blind():
    """갈대 가림막. 말뚝 셋과 뒤 버팀목, 가늘고 들쭉날쭉한 갈대 다발 22묶음, 엮은 새끼줄 둘, 밀착된 눈. 길이 1.2m, 높이 0.85m."""
    p = Prop('reed_blind', seed=201, ao=(0, 0.42, 0.68))
    rng = p.rng
    # 말뚝 셋 + 뒤 사선 버팀 말뚝(뒤 땅에서 가운데 말뚝으로 기대어 받침) + 뒷면 가로 대나무 막대 둘
    for x in (-0.56, 0.0, 0.56):
        p.cyl(0.032, 0.026, 0.84, loc=(x, 0.045, 0), sides=6, bevel=0.008, seg=1, color=P['bark_dark'], color2=P['wood_dark'])
        # 말뚝 꼭대기에 딱 밀착된 작은 눈 모자
        p.blob(0.035, loc=(x, 0.045, 0.84), scale=(1.1, 1.1, 0.55), subdiv=1, wobble=0.15,
               color=P['snow'], ao=False, grad=0.02, shade=0.10)
    p.tube([(0.0, 0.30, 0.0), (0.0, 0.05, 0.58)], [0.024, 0.020], sides=6, tip=False, color=P['wood_dark'])
    for z in (0.26, 0.60):
        p.cyl(0.018, 0.018, 1.18, loc=(-0.59, 0.035, z), rot=(0, math.pi / 2, 0), sides=6, bevel=0.004, seg=1, color=P['wood_dark'])
    # 가늘고 높이·기울기가 들쭉날쭉한 갈대 다발 22묶음(틈새와 자연스런 끝)
    n = 22
    for i in range(n):
        x = -0.56 + (i + 0.5) * 1.12 / n + rng.uniform(-0.008, 0.008)
        h = 0.72 + rng.uniform(-0.07, 0.09)
        tl = (rng.uniform(-0.04, 0.04), rng.uniform(-0.04, 0.04), 0)
        col = P['reed'] if i % 3 == 0 else (P['straw'] if i % 3 == 1 else P['straw_dark'])
        p.cyl(0.024, 0.014, h, loc=(x, rng.uniform(-0.012, 0.012), 0.05), rot=tl, sides=5, bevel=0.004, seg=1,
              color=P['straw_deep'], color2=col, grad=0.20)
    # 앞뒤 엮은 꼬인 새끼줄 둘 + 윗 가로대에 얇게 얹힌 포슬 눈 띠
    for z in (0.26, 0.60):
        p.plank((1.16, 0.068, 0.022), loc=(0, 0.002, z), bevel=0.006, color=P['rope'])
    for (sx, sw) in ((-0.28, 0.44), (0.28, 0.44)):
        p.snow_drift((sw, 0.065, 0.028), loc=(sx, 0.002, 0.622), seg_x=3, seg_y=2, wobble=0.007,
                     color=P['snow'], shade_col=P['snow_shade'], rng=rng)
    p.collider((1.2, 0.14, 0.85))
    return p.finish(budget=1250)


# 시안표의 차례. (id, 함수, 한국어 이름)
PROPS = [
    ('bare_tree', bare_tree, '잎 진 나무'),
    ('bare_tree_b', bare_tree_b, '잎 진 나무 (넓고 굽은 꼴)', '잎 진 나무와 섞어 놓음'),
    ('bare_tree_c', bare_tree_c, '잎 진 나무 (높고 곧은 꼴)', '잎 진 나무와 섞어 놓음'),
    ('snow_pine', snow_pine, '눈 얹힌 소나무'),
    ('snow_pine_b', snow_pine_b, '눈 얹힌 소나무 (넓고 눈 많은 꼴)', '눈 얹힌 소나무와 섞어 놓음'),
    ('snow_pine_c', snow_pine_c, '눈 얹힌 소나무 (날씬하고 눈 적은 꼴)', '눈 얹힌 소나무와 섞어 놓음'),
    ('pine_far', pine_far, '먼 숲 소나무'),
    ('bush', bush, '마른 덤불'),
    ('bush_b', bush_b, '마른 덤불 (낮고 넓은 꼴)', '마른 덤불과 섞어 놓음'),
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
    ('bale_wrap_b', bale_wrap_b, '곤포 사일리지 (둘째 꼴)', '곤포와 섞어 놓음'),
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
