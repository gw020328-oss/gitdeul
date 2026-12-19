"""봄 냇가의 물건

물건마다 함수 하나. 모두 실제 크기(미터), 발밑 가운데가 원점, 앞은 블렌더의 -Y(고도의 +Z).
빛깔은 palette.STREAM 에서만 고른다. 겨울 들녘과 같은 수준의 디테일(늘어진 버드나무 가지, 층진 벚꽃 뭉치,
개나리 가지, 각진 물돌·징검돌, 널빤지·서까래·기와골·초가 지붕의 마을 집, 단단한 보와 어도)로 빚는다.
PROPS 의 차례가 시안표의 차례다. (id, 함수, 한국어 이름, 어디에 쓰는지)
"""
import math
from mathutils import Vector
from kit import Prop
from palette import STREAM as P


def _roots(p, base, n, r, col, col_dark, seed_a=0.3, thick=0.18):
    rng = p.rng
    b = Vector(base)
    for k in range(n):
        a = k / n * math.tau + seed_a + rng.uniform(-0.22, 0.22)
        d = Vector((math.cos(a), math.sin(a), 0.0))
        rr = r * rng.uniform(0.86, 1.14)
        p.tube([
            b + d * 0.08 + Vector((0, 0, 0.48)),
            b + d * (rr * 0.48) + Vector((0, 0, 0.14)),
            b + d * (rr * 0.86) + Vector((0, 0, 0.02)),
        ], [thick, thick * 0.65, thick * 0.24], sides=5, tip=True,
               color=col_dark, color2=col, grad=0.10)


def _willow(name, seed, height=5.22, lean=0.18, budget=2300):
    """버드나무 꼴 하나. 세로 골 진 굵은 줄기와 뿌리 발, 아치를 그리며 퍼지는 굵은 가지 5개,
    연두빛 꼭대기 잎 층과 길게 늘어진 들쭉날쭉 수양 가지 잎 커튼(willow_drape) 24가닥. 키 5.22m."""
    p = Prop(name, seed=seed, ao=(0, 0.85, 0.70))
    rng = p.rng
    hk = height / 5.22
    lx = math.sin(lean) * 0.35
    ly = math.cos(lean) * 0.10 * (1.0 if lean else 0.0)

    # 1) 물가 늙은 버드나무 줄기(밑동 골 + 매끈히 이어지는 굽은 윗줄기) + 뿌리 5개
    p.ribbed_lathe([
        (0.42, 0.0), (0.33, 0.50 * hk), (0.28, 1.25 * hk), (0.25, 1.95 * hk),
    ], sides=10, ridges=6, ridge_amp=0.055, jitter=0.012,
        color=P['bark'], dark=P['bark_deep'], shade=0.22, rng=rng)
    p.tube([
        (0.0, 0.0, 1.40 * hk),
        (0.08 + lx * 0.4, 0.03 + ly * 0.4, 2.25 * hk),
        (0.20 + lx, 0.05 + ly, 2.85 * hk),
    ], [0.27, 0.23, 0.18], sides=9, tip=False, color=P['bark_deep'], color2=P['bark'], grad=0.14)
    _roots(p, (0, 0, 0), 5, 0.68, P['bark'], P['bark_deep'], seed_a=0.3 + seed * 0.1, thick=0.18)

    # 2) 사방으로 아치 그리며 뻗은 굵은 주가지 5개 + 꼭대기 잎 뭉치 + 늘어진 버들 가지 커튼
    top = Vector((0.20 + lx, 0.05 + ly, 2.75 * hk))
    n_limbs = 5
    base_a = rng.uniform(0.0, math.tau)
    for k in range(n_limbs):
        a = base_a + k / n_limbs * math.tau + rng.uniform(-0.20, 0.20)
        d = Vector((math.cos(a), math.sin(a), 0.0))
        sd = Vector((-math.sin(a), math.cos(a), 0.0))
        reach = rng.uniform(1.18, 1.48)
        rise = rng.uniform(1.55, 1.85) * hk
        s1 = top + d * (reach * 0.45) + sd * rng.uniform(-0.10, 0.10) + Vector((0, 0, rise * 0.58))
        s2 = top + d * (reach * 0.85) + Vector((0, 0, rise * 0.96))
        s3 = top + d * (reach * 1.12) + Vector((0, 0, rise * 0.84))
        p.tube([top, s1, s2, s3], [0.145, 0.095, 0.055, 0.024], sides=5, tip=True,
               color=P['bark_deep'], color2=P['bark'], grad=0.12)

        # 가지 위 깃털형 잎 뭉치
        cm = P['willow'] if k % 2 == 0 else P['leaf']
        p.leaf_cluster(s2 + Vector((0, 0, 0.22)), 0.86, scale=(1.15, 1.06, 0.64), tufts=4, tuft_r=0.60,
                       color=cm, color_tip=P['willow_light'], color_dark=P['willow_dark'], rng=rng)

        # 각 가지에서 6가닥의 길고 날렵한 수양버들 잎 커튼이 풍성히 늘어짐
        drape_pts = [
            (s1.lerp(s2, 0.55), a + 0.42, 2.20, 0.15, 0.16),
            (s1.lerp(s2, 0.78), a - 0.40, 2.40, 0.15, 0.19),
            (s2,                a + 0.12, 2.65, 0.16, 0.22),
            (s2.lerp(s3, 0.45), a - 0.22, 2.85, 0.15, 0.25),
            (s2.lerp(s3, 0.80), a + 0.24, 2.60, 0.14, 0.26),
            (s3,                a - 0.06, 2.45, 0.14, 0.28),
        ]
        for di, (dp, da, dlen, dw, sw_o) in enumerate(drape_pts):
            col_d = P['willow'] if (k + di) % 3 else (P['willow_light'] if di % 2 else P['leaf'])
            p.willow_drape(dp + Vector((0, 0, 0.10)), dlen * hk * rng.uniform(0.86, 1.12),
                           width=dw * rng.uniform(0.90, 1.18), sway_out=sw_o, yaw=da + rng.uniform(-0.18, 0.18),
                           segs=4, color=col_d, color_tip=P['willow_light'], color_dark=P['willow_dark'], rng=rng)

    # 3) 수관 중앙 꼭대기 풍성한 잎 뭉치(높이 ~5.22m 맞춤) + 안쪽 늘어진 가닥 6개
    p.leaf_cluster(top + Vector((0, 0, 2.02 * hk)), 1.08, scale=(1.18, 1.12, 0.60), tufts=5, tuft_r=0.60,
                   color=P['willow'], color_tip=P['willow_light'], color_dark=P['willow_dark'], rng=rng)
    for k in range(6):
        a = base_a + k / 6.0 * math.tau + 0.35
        d = Vector((math.cos(a), math.sin(a), 0.0))
        p.willow_drape(top + d * 0.78 + Vector((0, 0, 1.78 * hk)), 2.25 * hk, width=0.14, sway_out=0.22,
                       yaw=a, segs=4, color=P['leaf'], color_tip=P['willow'], color_dark=P['leaf_deep'], rng=rng)

    p.collider((0.7, 0.7, 2.6))
    return p.finish(budget=budget)


def willow():
    """버드나무(첫째 꼴). 굽은 줄기와 아치 가지에서 연두빛 수양 잎 가닥들이 물결처럼 길게 늘어진다. 키 5.22m."""
    return _willow('willow', seed=401, height=5.22, lean=0.15, budget=2300)


def willow_b():
    """버드나무(둘째 꼴). 물 쪽으로 더 우아하게 기울어 잎 가닥을 길게 드리운 늙은 버드나무. 키 5.15m."""
    return _willow('willow_b', seed=407, height=5.15, lean=0.95, budget=2300)


def _cherry_tree(name, seed, height=4.87, spread=0.96, lean=0.0, budget=2100):
    """벚나무 꼴 하나. 짙은 갈색 껍질과 굵은 굽은 가지들이 드러나고, 가지 끝마다 층층이 겹친
    들쭉날쭉 연분홍 벚꽃 뭉치와 연초록 새잎 몇 점이 어우러진다. 키 4.87m."""
    p = Prop(name, seed=seed, ao=(0, 0.75, 0.70))
    rng = p.rng
    hk = height / 4.87
    lx = math.sin(lean) * 0.24

    # 1) 벚나무 줄기(매끈한 굽은 줄기 + 밑동 퍼짐) + 뿌리 4개
    p.tube([
        (0.0, 0.0, 0.0),
        (0.02, 0.01, 0.55 * hk),
        (0.05 + lx * 0.4, 0.02, 1.35 * hk),
        (0.10 + lx, 0.03, 2.02 * hk),
    ], [0.32, 0.24, 0.20, 0.16], sides=9, tip=False, color=P['bark_deep'], color2=P['cherry_bark'], grad=0.14)
    _roots(p, (0, 0, 0), 4, 0.56, P['cherry_bark'], P['bark_deep'], seed_a=0.4 + seed * 0.1, thick=0.14)

    # 2) 낮게 넓게 퍼지는 벚나무 주가지 4개 + 곁가지 + 층진 연분홍 꽃 뭉치
    top = Vector((0.10 + lx, 0.03, 1.92 * hk))
    limbs = [
        (0.28, 1.32, 1.38, 0),
        (1.88, 1.24, 1.52, 1),
        (3.45, 1.28, 1.32, 0),
        (5.00, 1.18, 1.44, 1),
    ]
    bloom_cols = [
        (P['flower'], P['flower_light'], P['flower_deep']),
        (P['flower_dark'], P['flower'], P['flower_deep']),
    ]
    for k, (ang0, reach, rise, ci) in enumerate(limbs):
        a = ang0 + rng.uniform(-0.18, 0.18)
        d = Vector((math.cos(a), math.sin(a), 0.0))
        sd = Vector((-math.sin(a), math.cos(a), 0.0))
        sp = reach * spread
        up = rise * hk
        s1 = top + d * (sp * 0.48) + sd * rng.uniform(-0.10, 0.10) + Vector((0, 0, up * 0.48))
        s2 = top + d * (sp * 0.92) + Vector((0, 0, up * 0.90))
        s3 = top + d * (sp * 1.10) + Vector((0, 0, up * 1.02))
        p.tube([top, s1, s2, s3], [0.135, 0.090, 0.052, 0.024], sides=6, tip=True,
               color=P['bark_deep'], color2=P['cherry_bark'], grad=0.12)

        # 곁가지 하나
        sa = a + (0.85 if k % 2 == 0 else -0.85)
        sdir = Vector((math.cos(sa), math.sin(sa), 0.0))
        b0 = s1.lerp(s2, 0.58)
        b1 = b0 + sdir * (0.64 * spread) + Vector((0, 0, 0.42 * hk))
        p.tube([b0, b0.lerp(b1, 0.5) + Vector((0, 0, 0.08)), b1], [0.055, 0.032, 0.016], sides=4, tip=True, color=P['cherry_bark'])
        cm, ct, cd = bloom_cols[(ci + 1) % 2]
        p.leaf_cluster(b1 + Vector((0, 0, 0.18)), 0.80 * spread, scale=(1.14, 1.04, 0.70), tufts=4, tuft_r=0.64,
                       color=cm, color_tip=ct, color_dark=cd, rng=rng)

        # 주가지 끝 벚꽃 뭉치 층
        cm, ct, cd = bloom_cols[ci % 2]
        p.leaf_layer(s2 + Vector((0, 0, 0.14)), a, 0.90 * spread, 0.76 * spread, thickness=0.54,
                     droop=0.06, tufts=5, color=cm, color_tip=ct, color_dark=cd, rng=rng)

        # 봄 새잎 작은 포인트(가지 안쪽에 살짝 비치는 연초록)
        if k % 2 == 0:
            p.leaf_cluster(s1.lerp(s2, 0.45) + Vector((0, 0, 0.14)), 0.30 * spread, scale=(1.0, 1.0, 0.6),
                           tufts=2, tuft_r=0.56, color=P['leaf'], color_tip=P['willow_light'], color_dark=P['leaf_dark'], rng=rng)

    # 3) 상단 벚꽃 수관(3뭉치 — 키 4.87m 맞춤)
    for k, (ang, ro, zt, rad, ci) in enumerate((
        (0.7, 0.36, 3.92 * hk, 0.94, 0),
        (3.8, 0.42, 3.78 * hk, 0.86, 1),
        (2.2, 0.12, 4.34 * hk, 0.84, 0),
    )):
        d = Vector((math.cos(ang), math.sin(ang), 0.0))
        c_pos = top + d * (ro * spread) + Vector((0, 0, zt - top.z))
        if k == 0:
            p.tube([top, top.lerp(c_pos, 0.6), c_pos - Vector((0, 0, 0.30))], [0.11, 0.07, 0.03], sides=5, tip=True, color=P['cherry_bark'])
        cm, ct, cd = bloom_cols[ci % 2]
        p.leaf_cluster(c_pos, rad * spread * 1.06, scale=(1.14, 1.06, 0.70), tufts=5, tuft_r=0.64,
                       color=cm, color_tip=ct, color_dark=cd, rng=rng)

    p.collider((0.55, 0.55, 2.0))
    return p.finish(budget=budget)


def cherry_tree():
    """벚나무(첫째 꼴). 짙은 갈색 굽은 가지 위로 연분홍 벚꽃 뭉치가 층층이 피어난다. 키 4.87m."""
    return _cherry_tree('cherry_tree', seed=411, height=4.87, spread=0.96, lean=0.0, budget=2100)


def cherry_tree_b():
    """벚나무(둘째 꼴). 냇가 쪽으로 기울어 넓게 꽃 가지를 뻗은 만개한 벚나무. 키 4.78m."""
    return _cherry_tree('cherry_tree_b', seed=417, height=4.78, spread=1.04, lean=0.95, budget=2100)


def _spring_bush(name, seed, height=0.93, spread=0.98, more_bloom=False, budget=680):
    """봄 덤불(개나리) 꼴 하나. 아치를 그리며 뻗은 가는 가지들과 둥근 초록 잎 뭉치, 가지를 따라 무리 지어 피어난 둥근 노란 개나리 꽃."""
    from kit import mix
    p = Prop(name, seed=seed, ao=(0, 0.42, 0.70))
    rng = p.rng
    bush_dome = dict(center=(0.0, 0.0, 0.24 * height), blend=0.76, up=0.16, z_scale=0.88)
    n_st = 6
    base_a = rng.uniform(0.0, math.tau)
    bloom_pts = []
    for i in range(n_st):
        a = base_a + i / n_st * math.tau + rng.uniform(-0.22, 0.22)
        d = Vector((math.cos(a), math.sin(a), 0.0))
        reach = rng.uniform(0.45, 0.70) * spread
        hh = rng.uniform(0.48, 0.80) * height
        b0 = d * rng.uniform(0.02, 0.08)
        b1 = b0 + d * (reach * 0.48) + Vector((0, 0, hh * 0.58))
        b2 = b0 + d * reach + Vector((0, 0, hh * 0.76))
        p.tube([b0, b1, b2], [0.025, 0.016, 0.008], sides=3, tip=True,
               color=P['bark_deep'], color2=P['bark'], grad=0.12)
        # 바깥 초록 잎 뭉치 6개
        col_lo = mix(P['leaf_dark'], P['leaf'], 0.40 + 0.25 * (i % 2))
        col_hi = mix(P['leaf'], P['willow'], 0.45)
        p.round_tuft(rng.uniform(0.32, 0.39) * spread, loc=b1.lerp(b2, 0.55) + Vector((0, 0, 0.04)),
                     scale=(1.12, 1.02, 0.74), rot=(rng.uniform(-0.18, 0.18), rng.uniform(-0.18, 0.18), a),
                     sides=6, rings=3, wobble=0.11,
                     color=col_lo, color_tip=col_hi, color_dark=P['leaf_deep'],
                     shade=0.18, dome=bush_dome)
        bloom_pts.append((a, b1.lerp(b2, 0.90) + d * (0.09 * spread) + Vector((0, 0, 0.08 * height))))

    # 중간~위 초록 잎 뭉치 4개
    for k in range(3):
        a2 = base_a + k / 3.0 * math.tau + 0.55 + rng.uniform(-0.20, 0.20)
        d2 = Vector((math.cos(a2), math.sin(a2), 0.0))
        p.round_tuft(rng.uniform(0.29, 0.35) * spread,
                     loc=d2 * (0.28 * spread) + Vector((0, 0, rng.uniform(0.50, 0.62) * height)),
                     scale=(1.10, 1.02, 0.74), rot=(rng.uniform(-0.15, 0.15), rng.uniform(-0.15, 0.15), a2),
                     sides=6, rings=3, wobble=0.11,
                     color=P['leaf'], color_tip=P['willow'], color_dark=P['leaf_deep'],
                     shade=0.18, dome=bush_dome)
    p.round_tuft(0.38 * spread, loc=(0.0, 0.0, 0.62 * height),
                 scale=(1.10, 1.04, 0.74), sides=6, rings=3, wobble=0.10,
                 color=P['leaf'], color_tip=P['willow'], color_dark=P['leaf_dark'],
                 shade=0.18, dome=bush_dome)

    # 노란 개나리 꽃 뭉치: 첫째 꼴 6개(바깥 5 + 꼭대기 1), 둘째 꼴 7개(바깥 6 + 꼭대기 1)
    n_outer_bloom = 6 if more_bloom else 5
    for idx in range(n_outer_bloom):
        a, bp = bloom_pts[idx]
        r_bl = (0.24 if more_bloom else 0.20) * spread * rng.uniform(0.90, 1.12)
        p.round_tuft(r_bl, loc=bp, scale=(1.14, 0.96, 0.66),
                     rot=(rng.uniform(-0.20, 0.20), rng.uniform(-0.20, 0.20), a),
                     sides=6, rings=3, wobble=0.10,
                     color=P['flower2'], color_tip=P['flower2_hi'], color_dark=P['flower2_dark'],
                     ao=False, shade=0.16, dome=bush_dome)
    p.round_tuft((0.28 if more_bloom else 0.24) * spread, loc=(0.06, -0.05, 0.79 * height),
                 scale=(1.12, 1.00, 0.66), sides=6, rings=3, wobble=0.10,
                 color=P['flower2'], color_tip=P['flower2_hi'], color_dark=P['flower2_dark'],
                 ao=False, shade=0.16, dome=bush_dome)
    return p.finish(budget=budget)


def spring_bush():
    """봄 덤불(첫째 꼴). 아치 가지에 둥근 새잎과 노란 개나리 꽃이 어우러진 둑 덤불. 높이 0.93m, 폭 1.6m."""
    return _spring_bush('spring_bush', seed=421, height=0.93, spread=0.96, more_bloom=False, budget=695)


def spring_bush_b():
    """봄 덤불(둘째 꼴). 노란 개나리 꽃이 활짝 덮인 둑 비탈 덤불. 높이 0.88m, 폭 1.7m."""
    return _spring_bush('spring_bush_b', seed=427, height=0.88, spread=1.02, more_bloom=True, budget=730)


def river_grass():
    """물가 풀 포기. 부드러운 곡면의 새 풀잎 여덟 가닥이 부채처럼 휘어진다. 높이 0.38m."""
    p = Prop('river_grass', seed=431, ao=(0, 0.26, 0.74), tint_noise=0.0)
    rng = p.rng
    grass_dome = dict(center=(0.0, 0.0, -0.06), blend=0.86, up=0.58, z_scale=0.65)
    cols = [(P['grass'], P['ground_light']), (P['leaf'], P['willow_light']), (P['willow'], P['ground_light'])]
    for i in range(8):
        a = i / 8.0 * math.tau + rng.uniform(-0.28, 0.28)
        d = Vector((math.cos(a), math.sin(a), 0.0))
        h = rng.uniform(0.24, 0.38)
        lean = rng.uniform(0.15, 0.25)
        cm, ct = cols[i % 3]
        p.reed_blade(d * rng.uniform(0.025, 0.065), a, h, width=rng.uniform(0.020, 0.028),
                     lean=lean, droop=rng.uniform(0.03, 0.07), segs=3,
                     smooth_shade=True, dome=grass_dome, thin=0.14,
                     color=cm, color_tip=ct, color_dark=P['leaf_dark'], rng=rng)
    return p.finish(budget=210)


def wildflower():
    """들꽃 포기. 부드러운 아치형 풀잎 넷과 가녀린 꽃대 셋, 둥근 5잎 봄 들꽃(분홍·노랑·연분홍)과 수술. 높이 0.42m."""
    p = Prop('wildflower', seed=441, ao=(0, 0.25, 0.74), tint_noise=0.0)
    rng = p.rng
    wf_dome = dict(center=(0.0, 0.0, -0.05), blend=0.86, up=0.55, z_scale=0.65)
    for i in range(4):
        a = i / 4.0 * math.tau + rng.uniform(-0.25, 0.25)
        d = Vector((math.cos(a), math.sin(a), 0.0))
        p.reed_blade(d * 0.03, a, rng.uniform(0.18, 0.26), width=0.020, lean=rng.uniform(0.11, 0.17),
                     droop=0.03, segs=2, smooth_shade=True, dome=wf_dome, thin=0.14,
                     color=P['grass'], color_tip=P['ground_light'], color_dark=P['leaf_dark'], rng=rng)
    f_cols = [
        (P['flower'], P['flower_light'], P['flower_deep'], P['flower2']),
        (P['flower2'], P['flower2_hi'], P['flower2_dark'], P['accent']),
        (P['flower_light'], P['flower'], P['flower_deep'], P['flower2']),
    ]
    for k in range(3):
        a = k / 3.0 * math.tau + 0.8 + rng.uniform(-0.2, 0.2)
        d = Vector((math.cos(a), math.sin(a), 0.0))
        h = rng.uniform(0.28, 0.41)
        m = d * 0.045 + Vector((0, 0, h * 0.58))
        t = d * 0.095 + Vector((0, 0, h))
        p.tube([Vector((0, 0, 0)), m, t], [0.008, 0.006, 0.005], sides=3, tip=False, color=P['leaf_dark'], grad=0.1, dome=wf_dome)
        fc, ft, fd, center_c = f_cols[k]
        p.flower_head(0.052, 0.032, petals=5, cup=0.010, thickness=0.010, rot_z=a,
                      loc=(t.x, t.y, t.z), color=fc, color_tip=ft, color_dark=fd, ao=False, rng=rng)
        p.cyl(0.016, 0.008, 0.014, loc=t + Vector((0, 0, 0.006)), sides=4, bevel=0.0,
              color=center_c, ao=False, grad=0, dome=dict(center=(t.x, t.y, t.z - 0.02), blend=0.85, up=0.2))
    return p.finish(budget=178)


def pebbles():
    """자갈 무더기. 물에 닳은 납작하고 다채로운 냇가 자갈 일곱. 폭 0.46m, 높이 0.09m."""
    p = Prop('pebbles', seed=451, ao=(0, 0.09, 0.78))
    rng = p.rng
    cols = [P['pebble'], P['pebble_dark'], P['stone'], P['pebble_light'], P['stone_dark']]
    specs = [
        (0.00, 0.00, 0.095, 0.46),
        (0.14, 0.06, 0.082, 0.44),
        (-0.13, 0.08, 0.075, 0.48),
        (0.05, -0.14, 0.085, 0.42),
        (-0.15, -0.09, 0.068, 0.50),
        (0.18, -0.08, 0.058, 0.46),
        (-0.04, 0.16, 0.062, 0.44),
    ]
    for i, (x, y, r, hk) in enumerate(specs):
        p.faceted_rock(r, loc=(x, y, r * hk * 0.65), scale=(1.28, 0.94, hk),
                       rot=(rng.uniform(-0.1, 0.1), rng.uniform(-0.1, 0.1), rng.uniform(0, math.tau)),
                       subdiv=1, planes=6, wobble=0.10, flat_bottom=-r * hk * 0.6,
                       color=cols[i % len(cols)], color2=P['pebble_light'], dark=P['pebble_deep'],
                       grad=0.14, seed=451 + i)
    return p.finish(budget=220)


def river_rock():
    """둥근 바위. 물에 깎인 화강암 냇가 바위와 옆 끼임돌 둘, 밑동 젖은 물때. 폭 1.0m, 높이 0.45m."""
    p = Prop('river_rock', seed=461, ao=(0, 0.30, 0.70))
    bm_m = p.faceted_rock(0.42, loc=(-0.05, 0.02, 0.21), scale=(1.18, 0.92, 0.62), subdiv=3, planes=11,
                          wobble=0.12, flat_bottom=-0.19,
                          color=P['stone'], color2=P['stone_light'], dark=P['stone_deep'], grad=0.16, seed=461)
    dl = bm_m.verts.layers.float.new('gd_dirt')
    for v in bm_m.verts:
        v[dl] = max(0.0, min(0.75, (0.14 - v.co.z) / 0.14 * 0.75))
    p.parts[-1]['dirt'] = P['stone_wet']

    p.faceted_rock(0.22, loc=(0.38, -0.15, 0.10), scale=(1.18, 0.92, 0.56), rot=(0.05, -0.08, 0.6),
                   subdiv=2, planes=8, wobble=0.12, flat_bottom=-0.09,
                   color=P['stone_dark'], color2=P['stone'], dark=P['stone_deep'], grad=0.14, seed=462)
    p.faceted_rock(0.11, loc=(-0.42, -0.18, 0.05), scale=(1.2, 0.9, 0.55), subdiv=1, planes=6, wobble=0.12,
                   flat_bottom=-0.04, color=P['pebble_dark'], dark=P['stone_deep'], seed=463)
    p.collider((0.9, 0.75, 0.5))
    return p.finish(budget=540)


def stepping_stone():
    """징검돌. 윗면이 넓고 평평하게 깎여 밟고 건너기 좋은 자연 냇가 돌, 밑동 젖은 물때. 폭 0.66m, 높이 0.29m."""
    p = Prop('stepping_stone', seed=473, ao=(0, 0.16, 0.74))
    bm = p.faceted_rock(0.32, loc=(0, 0, 0.15), scale=(1.14, 0.94, 0.58), subdiv=2, planes=10,
                        wobble=0.06, flat_bottom=-0.14,
                        color=P['stone_dark'], color2=P['stone_light'], dark=P['stone_deep'], grad=0.18, seed=473)
    for v in bm.verts:
        if v.co.z > 0.265:
            v.co.z = 0.265 + (v.co.z - 0.265) * 0.16
    dl = bm.verts.layers.float.new('gd_dirt')
    for v in bm.verts:
        v[dl] = max(0.0, min(0.75, (0.11 - v.co.z) / 0.11 * 0.75))
    p.parts[-1]['dirt'] = P['stone_wet']
    return p.finish(budget=220)


def bank_sedge():
    """물가 풀숲(사초). 부드럽게 휘어진 곡면 잎 열 가닥과 씨앗 이삭 둘. 물고기가 숨는 무성한 물가 풀. 높이 0.90m."""
    p = Prop('bank_sedge', seed=481, ao=(0, 0.38, 0.72), tint_noise=0.0)
    rng = p.rng
    sedge_dome = dict(center=(0.0, 0.0, -0.05), blend=0.84, up=0.50, z_scale=0.65)
    cols = [(P['leaf'], P['willow_light']), (P['grass'], P['ground_light']), (P['leaf_dark'], P['leaf'])]
    for i in range(10):
        inner = (i < 4)
        a = (i / 4.0 if inner else (i - 4) / 6.0) * math.tau + rng.uniform(-0.22, 0.22)
        d = Vector((math.cos(a), math.sin(a), 0.0))
        h = rng.uniform(0.72, 0.92) if inner else rng.uniform(0.50, 0.76)
        lean = rng.uniform(0.16, 0.28) if inner else rng.uniform(0.28, 0.44)
        cm, ct = cols[i % 3]
        p.reed_blade(d * rng.uniform(0.03, 0.11), a, h, width=rng.uniform(0.025, 0.035),
                     lean=lean, droop=rng.uniform(0.06, 0.14), segs=3,
                     smooth_shade=True, dome=sedge_dome, thin=0.14,
                     color=cm, color_tip=ct, color_dark=P['leaf_deep'], rng=rng)
    for k in range(2):
        a = k * 3.1 + 0.5
        d = Vector((math.cos(a), math.sin(a), 0.0))
        h = rng.uniform(0.78, 0.92)
        top = d * 0.18 + Vector((0, 0, h))
        p.tube([d * 0.03, d * 0.09 + Vector((0, 0, h * 0.55)), top], [0.010, 0.008, 0.006], sides=3, tip=False, color=P['leaf_dark'], dome=sedge_dome)
        p.cyl(0.016, 0.005, 0.11, loc=top, rot=(0.25, 0.0, a), sides=5, bevel=0.0, color=P['thatch'], ao=False, dome=sedge_dome)
    return p.finish(budget=220)


def weir():
    """보. 논밭에 물을 대는 낮은 콘크리트 보. 줄눈이 나뉜 본체, 경사 물넘이, 감세 블록(치석), 양옆 날개벽,
    하류 쪽 젖은 이끼 물때와 각진 호안 바위 무더기. 길이 2.6m, 높이 0.57m."""
    p = Prop('weir', seed=491, ao=(0, 0.30, 0.70), grad=0.08)
    rng = p.rng
    # 1) 콘크리트 주 보 본체(3구간 줄눈 분할로 단단한 타설 콘크리트 표현)
    for i, x in enumerate((-0.86, 0.0, 0.86)):
        w_seg = 0.85 if i != 1 else 0.86
        bm = p.plank((w_seg, 0.58, 0.54), loc=(x, 0.24, 0.0), bevel=0.025, seg=2,
                     color=P['concrete'] if i % 2 == 0 else P['concrete_dark'], color2=P['concrete'])
        dl = bm.verts.layers.float.new('gd_dirt')
        for v in bm.verts:
            v[dl] = max(0.0, min(0.70, (0.24 - v.co.z) / 0.24 * 0.70))
        p.parts[-1]['dirt'] = P['concrete_wet']
    # 경사 물넘이 앞턱(바닥 z>=0 유지) + 바닥 물받이 에이프런
    bm_sp = p.plank((2.58, 0.42, 0.34), loc=(0.0, -0.06, 0.08), rot=(-0.42, 0, 0), bevel=0.020, color=P['concrete_wet'], color2=P['concrete'])
    for v in bm_sp.verts:
        if v.co.z < 0.0:
            v.co.z = 0.0
    p.plank((2.60, 0.58, 0.16), loc=(0.0, -0.34, 0.0), bevel=0.018, color=P['concrete_dark'])
    # 감세 블록(치석 5개) + 양옆 낮은 날개벽
    for i in range(5):
        bx = -0.96 + i * 0.48
        p.plank((0.18, 0.16, 0.14), loc=(bx, -0.38, 0.14), bevel=0.012, color=P['concrete'])
    for sx in (-1, 1):
        p.plank((0.20, 1.05, 0.56), loc=(sx * 1.24, 0.02, 0.0), bevel=0.018, color=P['concrete_dark'], color2=P['concrete'])
    # 하류 물받이 앞 자연석 호안 바위 7개
    for i in range(7):
        x = -1.12 + i * 0.37 + rng.uniform(-0.06, 0.06)
        r = rng.uniform(0.11, 0.17)
        p.faceted_rock(r, loc=(x, -0.68 + rng.uniform(-0.06, 0.06), r * 0.38), scale=(1.25, 0.95, 0.58),
                       subdiv=2, planes=7, wobble=0.14, flat_bottom=-r * 0.35,
                       color=P['stone'] if i % 2 == 0 else P['stone_dark'], dark=P['stone_deep'], seed=491 + i)
    p.collider((2.6, 1.0, 0.55), loc=(0, -0.1, 0))
    return p.finish(budget=920)


def fishway():
    """물고기 길(자연형 계단식 어도). 보 옆에 각진 돌보와 어긋난 저수로 홈, 양옆 호안 바위를 쌓아 물고기가 거슬러 오르게 함. 길이 1.62m."""
    p = Prop('fishway', seed=501, ao=(0, 0.22, 0.72))
    rng = p.rng
    # 바닥 암석 경사로 받침(z>=0 유지)
    bm_fl = p.plank((0.86, 1.56, 0.14), loc=(0, 0, 0.08), rot=(0.14, 0, 0), bevel=0.02, color=P['stone_wet'])
    for v in bm_fl.verts:
        if v.co.z < 0.0:
            v.co.z = 0.0
    # 4단 계단식 돌 둑(좌우로 어긋난 물고기 통로 노치 형성!) + 양옆 호안 바위
    for i in range(4):
        y = 0.58 - i * 0.39
        z = 0.09 + i * 0.088
        # 물이 흐르는 어긋난 홈: i 가 짝수면 왼쪽, 홀수면 오른쪽을 낮게 비움
        notch_side = -1 if i % 2 == 0 else 1
        # 주 돌 턱(넓은 쪽) + 낮은 물넘이 돌(홈 쪽)
        p.faceted_rock(0.24, loc=(-notch_side * 0.14, -y, z * 0.65), scale=(1.25, 0.68, max(0.32, z / 0.24 * 0.65)),
                       subdiv=2, planes=8, wobble=0.10, flat_bottom=-z * 0.6,
                       color=P['stone'] if i % 2 == 0 else P['stone_dark'], color2=P['stone_light'], dark=P['stone_deep'], seed=501 + i)
        p.faceted_rock(0.14, loc=(notch_side * 0.18, -y, z * 0.42), scale=(1.1, 0.72, 0.48),
                       subdiv=1, planes=6, wobble=0.10, flat_bottom=-z * 0.35,
                       color=P['stone_wet'], dark=P['stone_deep'], seed=510 + i)
        # 양옆 둑 안내 바위
        for sx in (-1, 1):
            p.faceted_rock(0.14 + rng.uniform(-0.02, 0.03), loc=(sx * 0.42, -y + rng.uniform(-0.04, 0.04), z + 0.03),
                           scale=(1.05, 1.35, 0.78), subdiv=2, planes=7, wobble=0.14, flat_bottom=-z,
                           color=P['stone_dark'] if sx < 0 else P['pebble_dark'], dark=P['stone_deep'], seed=520 + i * 2 + (1 if sx > 0 else 0))
    return p.finish(budget=780)


def _house(name, seed, roof, chimney, extra, w=2.0, d=1.5, wall_h=1.85):
    """마을 집 꼴 하나. 겨울 들녘 농막(farm_hut)과 같은 날렵한 목조·세로 널빤지·서까래·기와골/초가 디테일!
    roof: 'slate'(골판 슬레이트), 'tile'(기와골과 막새), 'thatch'(세로 결 초가와 짚 처마·용마름).
    앞(문)은 고도의 +Z(블렌더 -Y). 유리창은 glow=True(gd_glow) 유지."""
    p = Prop(name, seed=seed, ao=(0, 0.45, 0.74), grad=0.08)
    rng = p.rng
    fy = -d / 2

    # 1) 돌 기단 + 모서리 주춧돌 + 각진 디딤돌
    p.plank((w + 0.28, d + 0.28, 0.20), loc=(0, 0, 0.0), bevel=0.022, color=P['pebble_dark'], color2=P['stone'])
    for sx in (-1, 1):
        for sy in (-1, 1):
            p.plank((0.28, 0.28, 0.22), loc=(sx * (w / 2 + 0.02), sy * (d / 2 + 0.02), 0.0), bevel=0.018, color=P['stone_light'])
    p.faceted_rock(0.36, loc=(0.42, fy - 0.32, 0.045), scale=(1.10, 0.56, 0.22), subdiv=2, planes=7,
                   wobble=0.08, flat_bottom=-0.045, color=P['stone'], dark=P['stone_deep'], seed=seed + 1)

    # 2) 아래 세로 널빤지 벽(짙은 속벽 + 개별 널빤지 결) + 위 회벽
    p.plank((w - 0.02, d - 0.02, 0.76), loc=(0, 0, 0.19), bevel=0.008, color=P['post'])
    p.plank((w - 0.05, d - 0.05, wall_h - 0.90), loc=(0, 0, 0.92), bevel=0.012, color=P['plaster'], color2=P['plaster_shade'])
    # 앞·뒤 세로 널빤지
    n_fb = 8
    bw_f = (w - 0.18) / n_fb
    for sy_s in (-1, 1):
        for i in range(n_fb):
            bx = -(w - 0.18) / 2 + (i + 0.5) * bw_f
            if sy_s == -1 and 0.08 < bx < 0.76:
                continue  # 문 자리 비움
            col = P['board'] if (i + sy_s) % 3 else (P['board_alt'] if i % 2 else P['wood'])
            p.plank((bw_f - 0.014, 0.042, 0.75), loc=(bx, sy_s * (d / 2 + 0.006), 0.19), bevel=0.005, color=col)
    # 좌·우 세로 널빤지
    n_sb = 6
    bw_s = (d - 0.18) / n_sb
    for sx_s in (-1, 1):
        for i in range(n_sb):
            by = -(d - 0.18) / 2 + (i + 0.5) * bw_s
            col = P['board'] if i % 2 == 0 else P['board_alt']
            p.plank((0.042, bw_s - 0.014, 0.75), loc=(sx_s * (w / 2 + 0.006), by, 0.19), bevel=0.005, color=col)

    # 3) 날렵한 목조 기둥·중방(허리띠)·상방(도리)
    post_h = wall_h - (0.38 if roof == 'thatch' else 0.04)
    for sx in (-1, 1):
        for sy in (-1, 1):
            p.plank((0.13, 0.13, post_h), loc=(sx * (w / 2 - 0.01), sy * (d / 2 - 0.01), 0.19), bevel=0.010, color=P['post'])
        p.plank((0.08, d + 0.08, 0.07), loc=(sx * (w / 2 + 0.01), 0, 0.92), bevel=0.007, color=P['post'])
        if roof != 'thatch':
            p.plank((0.12, d + 0.14, 0.12), loc=(sx * (w / 2), 0, wall_h + 0.04), bevel=0.008, color=P['post'])
    for sy in (-1, 1):
        p.plank((w + 0.08, 0.08, 0.07), loc=(0, sy * (d / 2 + 0.01), 0.92), bevel=0.007, color=P['post'])
        if roof != 'thatch':
            p.plank((w + 0.14, 0.12, 0.12), loc=(0, sy * (d / 2), wall_h + 0.04), bevel=0.008, color=P['post'])

    # 4) 나무 대문(세로 판자 3장 + 가로 띠목 + 경첩 + 손잡이) + 문틀
    for i in range(3):
        p.plank((0.19, 0.052, 1.30), loc=(0.42 + (i - 1) * 0.20, fy - 0.015, 0.20), bevel=0.005,
                color=P['wood'] if i % 2 == 0 else P['wood_dark'])
    for zd in (0.42, 1.28):
        p.plank((0.60, 0.036, 0.065), loc=(0.42, fy - 0.042, zd), bevel=0.005, color=P['post'])
    p.plank((0.76, 0.095, 0.085), loc=(0.42, fy - 0.03, 1.50), bevel=0.008, color=P['post'])
    for sx in (-1, 1):
        p.plank((0.075, 0.095, 1.32), loc=(0.42 + sx * 0.34, fy - 0.03, 0.20), bevel=0.007, color=P['post'])
    p.blob(0.028, loc=(0.62, fy - 0.068, 0.85), subdiv=1, wobble=0.0, color=P['iron_dark'], ao=False, grad=0)

    # 5) 창문 둘 (gd_glow 유지! + 창틀·격자살·창턱)
    def win(x, y, face):
        o = -0.025 if face < 0 else 0.025
        p.plank((0.46, 0.035, 0.42), loc=(x, y + o, 1.08), bevel=0.004, color=P['glass'], glow=True, ao=False)
        p.plank((0.58, 0.075, 0.065), loc=(x, y + o * 1.4, 1.50), bevel=0.006, color=P['post'])
        p.plank((0.64, 0.12, 0.055), loc=(x, y + o * 2.0, 1.03), bevel=0.006, color=P['post'])
        for sx in (-1, 1):
            p.plank((0.058, 0.070, 0.48), loc=(x + sx * 0.25, y + o * 1.4, 1.06), bevel=0.005, color=P['post'])
        p.plank((0.036, 0.045, 0.42), loc=(x, y + o * 1.5, 1.08), bevel=0.004, color=P['post'])
        p.plank((0.46, 0.045, 0.036), loc=(x, y + o * 1.5, 1.27), bevel=0.004, color=P['post'])
    win(-0.48, fy, -1)
    win(0.10, d / 2, 1)

    # 6) 지붕(슬레이트 골판 / 붉은 기와골+막새 / 두툼한 세로 결 초가지붕+용마름)
    run, rise = d / 2 + 0.34, 0.85
    L, sl = math.hypot(run, rise), math.atan2(rise, run)
    top = wall_h + 0.12
    if roof == 'thatch':
        # 둥글고 세로 짚결이 살아있는 초가 지붕(ribbed_lathe 타원 변형 + 삐죽 처마 frayed_ring + 꼰 용마름)
        import bmesh
        prof = [
            (0.0, top + 0.62), (0.35, top + 0.55), (0.78, top + 0.35),
            (1.02, top + 0.04), (1.06, top - 0.18), (0.96, top - 0.28), (0.0, top - 0.22),
        ]
        bm_th = p.ribbed_lathe(prof, sides=18, ridges=12, ridge_amp=0.035, jitter=0.014,
                               color=P['thatch'], dark=P['thatch_deep'], shade=0.22, rng=rng)
        sx_t, sy_t = w / 2 * 1.52, (d / 2 + 0.56)
        for v in bm_th.verts:
            v.co.x *= sx_t
            v.co.y *= sy_t
        bmesh.ops.recalc_face_normals(bm_th, faces=bm_th.faces[:])
        # 초가 처마 끝 삐죽한 짚단 둘레
        bm_fr = p.frayed_ring(top - 0.24, 1.00, count=16, length=(0.10, 0.18), width=0.058, droop=0.09,
                              color=P['thatch'], color2=P['thatch_light'], dark=P['thatch_deep'], rng=rng)
        for v in bm_fr.verts:
            v.co.x *= sx_t
            v.co.y *= sy_t
        bmesh.ops.recalc_face_normals(bm_fr, faces=bm_fr.faces[:])
        # 용마름(지붕 마루 위 짚 엮음 + 고정 새끼줄 띠 셋)
        p.tube([(-0.92, 0, top + 0.50), (-0.45, 0, top + 0.61), (0.0, 0, top + 0.64), (0.45, 0, top + 0.61), (0.92, 0, top + 0.50)],
               [0.08, 0.10, 0.105, 0.10, 0.08], sides=7, tip=True, color=P['thatch_dark'], color2=P['thatch'])
        for rx in (-0.52, 0.0, 0.52):
            p.rope_band(0.0, 0.115, thickness=0.016, sides=8, twists=5, sag=0.004,
                        loc=(rx, 0.0, top + 0.60), rot=(0, math.pi / 2, 0), color=P['rope'], dark=P['thatch_deep'])
    else:
        col_base = P['roof_dark'] if roof == 'slate' else P['roof2_dark']
        col_rib1 = P['roof'] if roof == 'slate' else P['roof2']
        col_rib2 = P['roof_light'] if roof == 'slate' else P['roof2_light']
        rw = w + 0.56
        for s2 in (-1, 1):
            # 처마 서까래 7개씩
            for i in range(7):
                rx_p = -(w + 0.22) / 2 + i * (w + 0.22) / 6
                p.plank((0.052, L + 0.04, 0.068), loc=(rx_p, s2 * -run / 2, top + rise / 2 - 0.14),
                        rot=(s2 * sl, 0, 0), bevel=0.005, color=P['post'])
            # 지붕 바탕판
            p.plank((rw, L + 0.10, 0.085), loc=(0, s2 * -run / 2, top + rise / 2 - 0.06),
                    rot=(s2 * sl, 0, 0), bevel=0.010, color=col_base)
            # 세로 골판 / 기와골 등줄기 9줄
            n_rib = 9
            for i in range(n_rib):
                gx = -(rw - 0.16) / 2 + i * (rw - 0.16) / (n_rib - 1)
                p.plank((0.062 if roof == 'tile' else 0.048, L + 0.12, 0.046 if roof == 'tile' else 0.030),
                        loc=(gx, s2 * -run / 2, top + rise / 2 + 0.005), rot=(s2 * sl, 0, 0),
                        bevel=0.008, color=col_rib1 if i % 2 == 0 else col_rib2)
                if roof == 'tile':
                    # 수막새 둥근 기와 끝
                    p.cyl(0.042, 0.042, 0.045, loc=(gx, s2 * -(run + 0.04), top - 0.09),
                          rot=(math.pi / 2, 0, 0), sides=6, bevel=0.006, seg=1, color=col_rib2, ao=False)
        # 용마루 기와 + 박공 삼각 벽 + 박공 대공 기둥
        p.plank((rw + 0.06, 0.18, 0.13), loc=(0, 0, top + rise - 0.04), bevel=0.016, color=col_base)
        for sx in (-1, 1):
            p.prism([(-d / 2 + 0.02, top - 0.02), (d / 2 - 0.02, top - 0.02), (0, top + (d / 2) * rise / run)],
                    0.10, loc=(sx * (w / 2 - 0.04), 0, 0), bevel=0.008, color=P['plaster'])
            p.plank((0.08, 0.08, (d / 2) * rise / run), loc=(sx * (w / 2 - 0.01), 0, top - 0.02), bevel=0.006, color=P['post'])

    # 7) 굴뚝(쇠 연통+삿갓 갓 / 쌓은 돌 굴뚝)
    if chimney == 'pipe':
        p.cyl(0.068, 0.068, 1.15, loc=(-w / 2 + 0.45, 0.25, top + 0.15), sides=8, bevel=0.006, seg=1, color=P['iron_dark'])
        p.cyl(0.14, 0.025, 0.07, loc=(-w / 2 + 0.45, 0.25, top + 1.32), sides=8, bevel=0.004, seg=1, color=P['iron_dark'])
    elif chimney == 'stone':
        p.plank((0.36, 0.36, 1.24), loc=(-w / 2 + 0.45, 0.25, top + 0.08), bevel=0.018, color=P['stone_dark'], color2=P['stone'])
        p.plank((0.44, 0.44, 0.075), loc=(-w / 2 + 0.45, 0.25, top + 1.32), bevel=0.012, color=P['stone_light'])

    # 8) 부속 소품(장독대 / 장작더미 / 툇마루)
    if 'jars' in extra:
        p.plank((0.72, 0.58, 0.14), loc=(-w / 2 - 0.54, -0.10, 0.0), bevel=0.015, color=P['stone'])
        for (x, y, k) in ((-w / 2 - 0.68, -0.24, 1.0), (-w / 2 - 0.40, 0.04, 0.82), (-w / 2 - 0.66, 0.11, 0.66)):
            prof = [(0, 0), (0.10, 0), (0.15, 0.03), (0.195, 0.12), (0.205, 0.20), (0.185, 0.29),
                    (0.135, 0.35), (0.115, 0.365), (0.125, 0.385), (0.11, 0.395), (0, 0.395)]
            p.lathe([(r * k, z0 * k + 0.14) for r, z0 in prof], sides=10, loc=(x, y, 0), color=P['jar'], grad=0.20)
            p.lathe([(r * k, z0 * k + 0.14 + 0.395 * k) for r, z0 in [(0, 0.045), (0.07, 0.04), (0.125, 0.015), (0.115, 0), (0, 0)]],
                    sides=10, loc=(x, y, 0), color=P['jar_lid'], ao=False)
    if 'wood' in extra:
        p.plank((0.52, 0.66, 0.04), loc=(w / 2 + 0.28, -0.35, 0.16), bevel=0.006, color=P['post'])
        for row, n in enumerate((4, 3)):
            for i in range(n):
                lx_p = w / 2 + 0.08
                ly_p = -0.35 + (i - (n - 1) / 2) * 0.15
                lz_p = 0.24 + row * 0.125
                p.cyl(0.068, 0.068, 0.46, loc=(lx_p, ly_p, lz_p), rot=(0, math.pi / 2, 0), sides=7, bevel=0.008, seg=1, color=P['wood'])
                p.cyl(0.056, 0.056, 0.010, loc=(lx_p + 0.462, ly_p, lz_p), rot=(0, math.pi / 2, 0), sides=7, bevel=0, color=P['log_end'], ao=False)
    if 'bench' in extra:
        # 마루 널빤지 3장 + 다리 기둥 넷
        for bi in range(3):
            p.plank((1.02, 0.12, 0.055), loc=(-0.36, fy - 0.14 - bi * 0.132, 0.36), bevel=0.006,
                    color=P['wood'] if bi % 2 == 0 else P['wood_light'])
        for sx in (-0.42, 0.42):
            for sy in (-0.16, -0.38):
                p.plank((0.065, 0.065, 0.36), loc=(-0.36 + sx, fy + sy, 0.0), bevel=0.006, color=P['post'])

    p.collider((w, d, 2.0))
    return p


def village_house():
    """마을 집(첫째 꼴). 세로 널빤지·회벽·서까래·푸른 잿빛 골판 슬레이트 지붕, 쇠 연통, 장독대. 키 3.3m."""
    return _house('village_house', 511, 'slate', 'pipe', ('jars',)).finish(budget=2300)


def village_house_b():
    """마을 집(둘째 꼴). 세로 널빤지·서까래·붉은 기와골과 수막새 줄, 돌 굴뚝, 장작더미. 키 3.4m."""
    return _house('village_house_b', 513, 'tile', 'stone', ('wood',), w=2.2).finish(budget=2500)


def village_house_c():
    """마을 집(셋째 꼴). 세로 짚결 초가지붕·삐죽 처마·꼰 용마름, 널빤지 툇마루, 장독대. 키 2.6m."""
    return _house('village_house_c', 515, 'thatch', None, ('bench', 'jars'), d=1.6, wall_h=1.75).finish(budget=2600)


PROPS = [
    ('willow', willow, '버드나무', '강둑과 물가 숲 칸(riparian, bankwood)의 나무. 둘레 강둑에 줄지어'),
    ('willow_b', willow_b, '버드나무 (둘째 꼴)', '물 쪽으로 더 기운 늙은 수양버들'),
    ('cherry_tree', cherry_tree, '벚나무', '둑과 마을 둘레에 드문드문. 봄의 눈길이 머무는 곳'),
    ('cherry_tree_b', cherry_tree_b, '벚나무 (둘째 꼴)', '넓게 꽃 가지를 드리운 벚나무'),
    ('spring_bush', spring_bush, '봄 덤불', '둑과 빈 땅, 물가 숲 칸의 아래층'),
    ('spring_bush_b', spring_bush_b, '봄 덤불 (둘째 꼴)', '노란 개나리가 풍성히 핀 둑 비탈 덤불'),
    ('river_grass', river_grass, '물가 풀 포기', '땅에 흩뿌리는 작은 것(둔치, 둑, 논밭 가)'),
    ('wildflower', wildflower, '들꽃 포기', '둑과 풀밭에 풀 포기 사이로 조금씩'),
    ('pebbles', pebbles, '자갈 무더기', '여울 칸(riffle)과 자갈 여울에 흩뿌림'),
    ('river_rock', river_rock, '둥근 바위', '물가와 여울의 큰 돌. 걸어서 막힘'),
    ('stepping_stone', stepping_stone, '징검돌', '냇물을 건너는 자리에 줄지어'),
    ('bank_sedge', bank_sedge, '물가 풀숲', '물가 가장자리. 아이템 "물가 풀숲"의 모습'),
    ('weir', weir, '보', '보 칸(weir). 큰 벌이 "보를 막아 논밭에 물 대기"'),
    ('fishway', fishway, '물고기 길', '아이템 "물고기 길". 보 옆에'),
    ('village_house', village_house, '마을 집', '마을 칸(village)에 둘씩, 둘레의 먼 마을'),
    ('village_house_b', village_house_b, '마을 집 (기와 꼴)', '마을 집과 섞어 놓음'),
    ('village_house_c', village_house_c, '마을 집 (초가 꼴)', '마을 집과 섞어 놓음'),
]
