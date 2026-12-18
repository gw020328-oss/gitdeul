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
               color=P['bark_dark'] if i % 2 == 0 else P['shrub_dark'], color2=P['shrub'], grad=0.18)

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
            p.tube([s0, sm, st], [0.012, 0.009, 0.006], sides=3, tip=True, color=P['shrub'], color2=P['twig'], grad=0.12)

            # 3차 잔가지 끝(얽힘과 둥근 떨기 윤곽을 채움)
            if (i + j) % 2 == 0:
                b3 = b2 - sgn * rng.uniform(0.45, 0.95)
                d3 = Vector((math.cos(b3), math.sin(b3), 0.0))
                p.tube([sm, sm + d3 * 0.12 + Vector((0, 0, 0.10)), sm + d3 * 0.22 + Vector((0, 0, 0.12))],
                       [0.008, 0.006, 0.004], sides=3, tip=True, color=P['twig'], grad=0.08)

        # 가지 끝에 남은 마른 겨울 잎(작고 납작하게)
        if i % 2 == 0:
            lf_loc = m2.lerp(t, rng.uniform(0.25, 0.75))
            p.blob(0.030, loc=lf_loc, scale=(1.5, 0.85, 0.22),
                   rot=(rng.uniform(-0.5, 0.5), rng.uniform(-0.5, 0.5), a),
                   subdiv=1, wobble=0.18, color=P['dry_leaf'], grad=0.0, ao=False)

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
