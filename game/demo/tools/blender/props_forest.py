"""여름 숲의 물건

물건마다 함수 하나. 모두 실제 크기(미터), 발밑 가운데가 원점, 앞은 블렌더의 -Y(고도의 +Z).
빛깔은 palette.FOREST 에서만 고른다. 나무 하나는 겨울 소나무(3,100 세모)보다 가볍게 두되
줄기와 굵은 가지가 드러나고 잎 뭉치가 층과 틈을 이루며 들쭉날쭉한 윤곽을 갖게 빚는다.
칸 종류: 활엽수림(broadleaf), 침엽수림(conifer), 계곡(valley), 바위(rock), 풀밭(meadow), 빈터(clearing, 그루터기).
PROPS 의 차례가 시안표의 차례다. (id, 함수, 한국어 이름, 어디에 쓰는지)
"""
import math
from mathutils import Vector
from kit import Prop
from palette import FOREST as P


def _roots(p, base, n, r, col, col_dark, seed_a=0.3, thick=0.20, start_z=0.52):
    """밑동의 퍼짐: 줄기 밑에서 땅으로 뻗는 굵은 뿌리 n 개."""
    rng = p.rng
    b = Vector(base)
    for k in range(n):
        a = k / n * math.tau + seed_a + rng.uniform(-0.22, 0.22)
        d = Vector((math.cos(a), math.sin(a), 0.0))
        rr = r * rng.uniform(0.86, 1.14)
        p.tube([
            b + d * 0.08 + Vector((0, 0, start_z)),
            b + d * (rr * 0.48) + Vector((0, 0, min(0.15, start_z * 0.45))),
            b + d * (rr * 0.86) + Vector((0, 0, 0.02)),
        ], [thick, thick * 0.65, thick * 0.24], sides=5, tip=True,
               color=col_dark, color2=col, grad=0.10)


def _oak_tree(name, seed, height=6.85, spread=0.92, lean=0.0, split_trunk=False, limbs_cfg=None, budget=2700):
    """참나무 꼴 하나. 굵은 뿌리와 굽은 줄기, 소쩍새·솔부엉이 앉을 낮은 가지, 4갈래 주가지와 곁가지가
    드러나고 그 위로 풍성하면서도 층과 틈이 살아있는 들쭉날쭉 잎 수관이 얹힌다."""
    p = Prop(name, seed=seed, ao=(0, 0.95, 0.68))
    rng = p.rng
    hk = height / 6.85

    # 1) 줄기(밑동 골 + 굽이치는 굵은 줄기) + 뿌리 발 5개
    lx = math.sin(lean) * 0.22
    ly = math.cos(lean) * 0.10 * (1.0 if lean else 0.0)
    p.ribbed_lathe([
        (0.42, 0.0), (0.35, 0.45 * hk), (0.30, 1.15 * hk), (0.28, 1.95 * hk),
    ], sides=10, ridges=5, ridge_amp=0.055, jitter=0.014,
        color=P['bark_warm'], dark=P['bark_deep'], shade=0.22, rng=rng)
    if split_trunk:
        # 둘째 꼴: 2.0m 부근에서 굵은 두 갈래로 크게 벌어지는 늙은 참나무
        p.tube([(0.0, 0.0, 1.70 * hk), (-0.28 + lx, -0.08 + ly, 2.55 * hk), (-0.52 + lx, -0.14 + ly, 3.35 * hk)],
               [0.25, 0.20, 0.15], sides=7, tip=False, color=P['bark_deep'], color2=P['bark_warm'], grad=0.14)
        p.tube([(0.0, 0.0, 1.70 * hk), (0.32 + lx, 0.12 + ly, 2.48 * hk), (0.50 + lx, 0.16 + ly, 3.18 * hk)],
               [0.24, 0.19, 0.14], sides=7, tip=False, color=P['bark_deep'], color2=P['bark_warm'], grad=0.14)
    else:
        p.tube([
            (0.0, 0.0, 1.70 * hk),
            (0.08 + lx * 0.5, 0.04 + ly * 0.5, 2.45 * hk),
            (0.14 + lx, 0.05 + ly, 3.15 * hk),
        ], [0.29, 0.25, 0.21], sides=8, tip=False, color=P['bark_deep'], color2=P['bark_warm'], grad=0.14)
    _roots(p, (0, 0, 0), 5, 0.58, P['bark_warm'], P['bark_deep'], seed_a=0.25 + seed * 0.1, thick=0.17)

    # 2) 올빼미류가 앉는 낮은 가지 (기존 앉을 자리 (1.45, 0.11, 2.64) 엄격 유지!)
    p.tube([
        (0.08, 0.03, 2.15), (0.68, 0.07, 2.42), (1.20, 0.10, 2.58),
        (1.75, 0.12, 2.66), (2.10, 0.13, 2.78),
    ], [0.18, 0.14, 0.11, 0.08, 0.042], sides=6, tip=True, color=P['bark_deep'], color2=P['bark_warm'], grad=0.12)
    p.tube([(1.85, 0.12, 2.68), (2.15, 0.30, 2.92)], [0.05, 0.02], sides=4, tip=True, color=P['bark_warm'])
    p.perch((1.45, 0.11, 2.64))

    # 3) 주가지 4갈래 + 곁가지 + 풍성하고 들쭉날쭉한 층진 잎 수관
    top = Vector((0.14 + lx, 0.05 + ly, 3.05 * hk))
    if limbs_cfg is None:
        limbs_cfg = [
            (0.45, 1.15, 1.48, 0.90, 0),
            (2.02, 1.08, 1.72, 0.88, 1),
            (3.52, 1.18, 1.44, 0.92, 2),
            (5.05, 1.06, 1.60, 0.86, 0),
        ]

    leaf_cols = [
        (P['leaf'], P['leaf_tip'], P['leaf_deep']),
        (P['leaf_light'], P['leaf_tip'], P['leaf_dark']),
        (P['leaf_dark'], P['leaf'], P['leaf_deep']),
    ]

    for k, (ang0, reach, rise, cr, ci) in enumerate(limbs_cfg):
        a = ang0 + rng.uniform(-0.14, 0.14)
        d = Vector((math.cos(a), math.sin(a), 0.0))
        side = Vector((-math.sin(a), math.cos(a), 0.0))
        sp = reach * spread
        up = rise * hk
        s0 = (Vector((-0.45 + lx, -0.12 + ly, 3.25 * hk)) if (split_trunk and k in (1, 2))
              else (Vector((0.45 + lx, 0.14 + ly, 3.10 * hk)) if split_trunk else top + Vector((0, 0, -0.08 + (k % 2) * 0.14))))
        s1 = s0 + d * (sp * 0.45) + side * rng.uniform(-0.10, 0.10) + Vector((0, 0, up * 0.46))
        s2 = s0 + d * (sp * 0.85) + side * rng.uniform(-0.12, 0.12) + Vector((0, 0, up * 0.86))
        s3 = s0 + d * (sp * 1.04) + Vector((0, 0, up * 1.04))
        p.tube([s0, s1, s2, s3], [0.16, 0.115, 0.072, 0.032], sides=6, tip=True,
               color=P['bark_deep'], color2=P['bark_warm'], grad=0.14)

        # 곁가지 하나 (잎 층을 받치며 아래서 보임)
        sgn = -1 if k % 2 == 0 else 1
        sa = a + sgn * rng.uniform(0.68, 1.02)
        sd = Vector((math.cos(sa), math.sin(sa), 0.0))
        b0 = s1.lerp(s2, 0.62)
        b1 = b0 + sd * (0.68 * spread) + Vector((0, 0, 0.48 * hk))
        p.tube([b0, b0.lerp(b1, 0.5) + Vector((0, 0, 0.12)), b1], [0.065, 0.040, 0.020], sides=4, tip=True, color=P['bark_warm'])
        c_m, c_t, c_d = leaf_cols[(ci + 1) % 3]
        p.leaf_cluster(b1 + Vector((0, 0, 0.22)), 0.74 * spread, scale=(1.12, 1.02, 0.68), tufts=4, tuft_r=0.62,
                       color=c_m, color_tip=c_t, color_dark=c_d, rng=rng)

        # 주가지 끝 바깥쪽 풍성한 층진 잎 뭉치
        c_m, c_t, c_d = leaf_cols[ci % 3]
        p.leaf_layer(s2 + Vector((0, 0, 0.14)), a, 0.84 * spread, 0.68 * spread, thickness=0.52,
                     droop=0.06, tufts=4, color=c_m, color_tip=c_t, color_dark=c_d, rng=rng)

    # 4) 상단 수관층(높은 중앙 가지 둘 + 풍성한 3단 수관 뭉치 — 기존 폭 ~4.1m, 키 ~6.85m 유지)
    crown_specs = [
        (0.8, 0.32, 5.55 * hk, 1.02, 0),
        (3.7, 0.45, 5.35 * hk, 0.96, 2),
        (2.1, 0.14, 6.18 * hk, 0.92, 1),
    ]
    if split_trunk:
        crown_specs = [
            (2.8, 0.58, 5.75 * hk, 1.02, 0),
            (0.2, 0.52, 5.20 * hk, 0.94, 2),
            (2.4, 0.34, 6.22 * hk, 0.88, 1),
        ]
    for k, (ang, r_off, z_top, rad, ci) in enumerate(crown_specs):
        d = Vector((math.cos(ang), math.sin(ang), 0.0))
        c_pos = top + d * (r_off * spread) + Vector((0, 0, z_top - top.z))
        if k < 2:
            p.tube([top, top.lerp(c_pos, 0.55) + d * 0.10, c_pos - Vector((0, 0, 0.35))],
                   [0.13, 0.085, 0.04], sides=5, tip=True, color=P['bark_warm'])
        c_m, c_t, c_d = leaf_cols[ci % 3]
        p.leaf_cluster(c_pos, rad * spread, scale=(1.08, 1.02, 0.72), tufts=5, tuft_r=0.60,
                       color=c_m, color_tip=c_t, color_dark=c_d, rng=rng)

    p.collider((0.8, 0.8, 3.0))
    return p.finish(budget=budget)


def oak_tree():
    """참나무(첫째 꼴). 굵은 뿌리와 굽은 줄기, 낮은 앉을 가지, 풍성하고 들쭉날쭉한 층진 잎 수관. 키 6.85m."""
    return _oak_tree('oak_tree', seed=601, height=6.85, spread=0.92, lean=0.0, split_trunk=False, budget=2700)


def oak_tree_b():
    """참나무(둘째 꼴). 2m 위에서 굵은 두 갈래로 벌어져 비대칭 수관을 이룬 늙은 참나무. 키 6.75m."""
    limbs = [
        (0.15, 1.12, 1.35, 0.88, 2),
        (1.95, 1.08, 1.65, 0.88, 0),
        (3.35, 1.15, 1.55, 0.92, 1),
        (4.95, 1.05, 1.42, 0.84, 0),
    ]
    return _oak_tree('oak_tree_b', seed=607, height=6.75, spread=0.92, lean=0.28, split_trunk=True, limbs_cfg=limbs, budget=2700)


def _hornbeam_tree(name, seed, height=7.80, spread=0.92, twin=False, budget=2300):
    """서어나무 꼴 하나. 근육질 세로 골이 진 회갈색 줄기가 곧게 올라가며 층층이 뻗는 가지 위로
    풍성하고 울퉁불퉁한 밝은 여름 잎 수관이 빈틈 없이 이어진다. 키 7.8m, 폭 2.6m 안쪽."""
    p = Prop(name, seed=seed, ao=(0, 0.95, 0.70))
    rng = p.rng
    hk = height / 7.80

    # 1) 근육질 세로 골(fluted) 서어나무 줄기 + 뿌리 4개
    p.ribbed_lathe([
        (0.34, 0.0), (0.25, 0.70 * hk), (0.22, 1.85 * hk), (0.19, 3.10 * hk),
    ], sides=10, ridges=6, ridge_amp=0.075, jitter=0.012,
        color=P['hornbeam_bark'], dark=P['bark_deep'], shade=0.22, rng=rng)
    if twin:
        # 둘째 꼴: 3.1m 에서 두 줄기로 나란히 솟는 쌍줄기 서어나무
        p.tube([(0.0, 0.0, 2.85 * hk), (-0.24, 0.06, 4.40 * hk), (-0.32, 0.08, 5.95 * hk), (-0.22, 0.04, 7.05 * hk)],
               [0.18, 0.14, 0.09, 0.035], sides=6, tip=True, color=P['bark_grey'], color2=P['hornbeam_bark'], grad=0.14)
        p.tube([(0.0, 0.0, 2.85 * hk), (0.28, -0.06, 4.30 * hk), (0.38, -0.08, 5.70 * hk), (0.30, -0.05, 6.75 * hk)],
               [0.17, 0.13, 0.08, 0.032], sides=6, tip=True, color=P['bark_grey'], color2=P['hornbeam_bark'], grad=0.14)
    else:
        p.tube([
            (0.0, 0.0, 2.85 * hk), (0.08, 0.05, 4.10 * hk),
            (0.04, 0.07, 5.55 * hk), (0.02, 0.05, 6.95 * hk),
        ], [0.20, 0.155, 0.105, 0.04], sides=7, tip=True,
               color=P['bark_grey'], color2=P['hornbeam_bark'], grad=0.14)
    _roots(p, (0, 0, 0), 4, 0.44, P['hornbeam_bark'], P['bark_deep'], seed_a=0.75 + seed * 0.1, thick=0.13)

    # 2) 올빼미류가 앉는 옆가지 (기존 앉을 자리 (0.9, 0.0, 2.4) 엄격 유지!)
    p.tube([
        (0.05, 0.03, 2.20), (0.55, 0.01, 2.35), (0.95, 0.0, 2.42), (1.30, 0.0, 2.58),
    ], [0.115, 0.085, 0.062, 0.032], sides=6, tip=True, color=P['bark_grey'], color2=P['hornbeam_bark'])
    p.perch((0.9, 0.0, 2.4))

    # 3) 아래~꼭대기까지 자연스레 포개어지는 4단 가지와 풍성한 들쭉날쭉 잎 층(끊김 없이 연결!)
    tiers = [
        # (줄기 높이, 가지 수, 가지 길이, 올라감, 잎 반지름, 잎 두께)
        (3.85, 3, 0.76, 0.65, 0.66, 0.54),
        (4.75, 4, 0.74, 0.72, 0.68, 0.56),
        (5.65, 4, 0.64, 0.68, 0.64, 0.54),
        (6.45, 3, 0.46, 0.58, 0.58, 0.52),
    ]
    leaf_cols = [
        (P['leaf_light'], P['leaf_tip'], P['leaf_dark']),
        (P['leaf'], P['leaf_light'], P['leaf_deep']),
    ]
    base_rot = rng.uniform(0.0, math.tau)
    for ti, (z0, n_br, L0, up0, rad, th) in enumerate(tiers):
        for bi in range(n_br):
            a = base_rot + ti * 1.65 + (bi / n_br) * math.tau + rng.uniform(-0.20, 0.20)
            d = Vector((math.cos(a), math.sin(a), 0.0))
            cx = (-0.24 if bi % 2 == 0 else 0.28) if twin else 0.05
            orig = Vector((cx, 0.04, (z0 + rng.uniform(-0.12, 0.12)) * hk))
            L = L0 * spread * rng.uniform(0.88, 1.12)
            up = up0 * hk * rng.uniform(0.88, 1.12)
            m1 = orig + d * (L * 0.48) + Vector((0, 0, up * 0.52))
            m2 = orig + d * L + Vector((0, 0, up))
            p.tube([orig, m1, m2], [0.082 - ti * 0.014, 0.048 - ti * 0.008, 0.020], sides=5, tip=True,
                   color=P['bark_grey'], color2=P['hornbeam_bark'], grad=0.10)
            cm, ct, cd = leaf_cols[(ti + bi) % 2]
            p.leaf_cluster(m1.lerp(m2, 0.65) + Vector((0, 0, 0.12)), rad * spread,
                           scale=(1.08, 0.98, th / max(rad, 0.1)), tufts=3, tuft_r=0.64,
                           color=cm, color_tip=ct, color_dark=cd, rng=rng)

    # 꼭대기 수관(줄기 끝을 포근히 감쌈)
    top_c = (-0.18, 0.04, 7.22 * hk) if twin else (0.03, 0.05, 7.18 * hk)
    p.leaf_cluster(top_c, 0.86 * spread, scale=(1.02, 0.96, 0.82),
                   tufts=4, tuft_r=0.60, color=P['leaf_light'], color_tip=P['leaf_tip'],
                   color_dark=P['leaf_dark'], rng=rng)
    if twin:
        p.leaf_cluster((0.32, -0.05, 6.82 * hk), 0.74 * spread, scale=(1.02, 0.96, 0.78),
                       tufts=3, tuft_r=0.60, color=P['leaf'], color_tip=P['leaf_light'],
                       color_dark=P['leaf_deep'], rng=rng)

    p.collider((0.55, 0.55, 3.0))
    return p.finish(budget=budget)


def hornbeam_tree():
    """서어나무(첫째 꼴). 세로 골이 진 회갈색 줄기와 층층이 포개진 밝은 여름 잎 수관. 키 7.8m."""
    return _hornbeam_tree('hornbeam_tree', seed=611, height=7.80, spread=0.92, twin=False, budget=2300)


def hornbeam_tree_b():
    """서어나무(둘째 꼴). 두 줄기로 갈라져 솟은 풍성한 쌍줄기 서어나무. 키 7.95m."""
    return _hornbeam_tree('hornbeam_tree_b', seed=617, height=7.95, spread=0.90, twin=True, budget=2300)


def _red_pine(name, seed, height=7.70, bend=0.55, lean_dir=0.18, asymmetric=False, budget=2500):
    """소나무(적송) 꼴 하나. 짙은 밑동에서 붉은 윗줄기로 휘어 오르고, 굽은 가지 끝마다
    풍성하고 들쭉날쭉한 우산형 솔잎 뭉치(pine_spray 다발)가 층을 이룬다. 키 7.7m."""
    p = Prop(name, seed=seed, ao=(0, 0.95, 0.70))
    rng = p.rng
    hk = height / 7.70
    bd = Vector((math.cos(lean_dir), math.sin(lean_dir), 0.0))
    bs = Vector((-math.sin(lean_dir), math.cos(lean_dir), 0.0))

    # 1) 밑동 거친 껍질(어두움) -> 굽이치는 붉은 적송 줄기(pine_bark -> pine_bark_hi)
    p.ribbed_lathe([
        (0.35, 0.0), (0.27, 0.55 * hk), (0.23, 1.30 * hk),
    ], sides=9, ridges=6, ridge_amp=0.055, jitter=0.015,
        color=P['bark_warm'], dark=P['bark_deep'], shade=0.20, rng=rng)
    _roots(p, (0, 0, 0), 4, 0.44, P['bark_warm'], P['bark_deep'], seed_a=0.25 + seed * 0.1, thick=0.13)

    trunk_pts = [
        Vector((0.0, 0.0, 1.15 * hk)),
        bd * (bend * 0.45) + bs * 0.05 + Vector((0, 0, 2.35 * hk)),
        bd * (bend * 1.05) + bs * 0.10 + Vector((0, 0, 3.65 * hk)),
        bd * (bend * 0.92) + bs * 0.14 + Vector((0, 0, 4.85 * hk)),
        bd * (bend * (0.78 if asymmetric else 0.52)) + bs * 0.12 + Vector((0, 0, 5.95 * hk)),
        bd * (bend * (0.62 if asymmetric else 0.36)) + bs * 0.10 + Vector((0, 0, 6.72 * hk)),
    ]
    p.tube(trunk_pts, [0.23, 0.20, 0.175, 0.145, 0.105, 0.052], sides=8, tip=True,
           color=P['pine_bark'], color2=P['pine_bark_hi'], grad=0.14)

    # 아래쪽 마른 부러진 잔가지 둘
    for idx, ang_off, sl in ((1, 1.8, 0.55), (2, -1.5, 0.48)):
        sd = Vector((math.cos(lean_dir + ang_off), math.sin(lean_dir + ang_off), 0.0))
        o0 = trunk_pts[idx]
        p.tube([o0, o0 + sd * (sl * 0.6) - Vector((0, 0, 0.08)), o0 + sd * sl - Vector((0, 0, 0.02))],
               [0.048, 0.030, 0.014], sides=4, tip=True, color=P['dead_warm'])

    # 2) 구불구불 퍼지는 상단 굵은 가지 + 각 가지 끝 풍성한 우산형 솔잎 뭉치(4갈래 spray + 도톰한 두께)
    if asymmetric:
        bough_specs = [
            (trunk_pts[3], lean_dir - 0.10, 1.20,  0.28, 0.92, 0.62),
            (trunk_pts[3], lean_dir + 2.55, 0.86,  0.55, 0.82, 0.56),
            (trunk_pts[4], lean_dir + 0.95, 1.00,  0.48, 0.88, 0.58),
            (trunk_pts[4], lean_dir - 1.45, 0.94,  0.42, 0.86, 0.56),
            (trunk_pts[4], lean_dir - 2.65, 0.80,  0.72, 0.80, 0.54),
        ]
    else:
        bough_specs = [
            (trunk_pts[3], lean_dir + 0.15, 0.98,  0.42, 0.84, 0.58),
            (trunk_pts[3], lean_dir + 2.35, 0.96,  0.52, 0.84, 0.58),
            (trunk_pts[3], lean_dir - 1.55, 0.92,  0.24, 0.82, 0.56),
            (trunk_pts[4], lean_dir + 1.05, 0.86,  0.58, 0.82, 0.56),
            (trunk_pts[4], lean_dir - 2.25, 0.84,  0.65, 0.80, 0.56),
        ]
    for bi, (orig, ang, L, dz, sp_l, sp_w) in enumerate(bough_specs):
        a = ang + rng.uniform(-0.16, 0.16)
        d = Vector((math.cos(a), math.sin(a), 0.0))
        sd = Vector((-math.sin(a), math.cos(a), 0.0))
        m1 = orig + d * (L * 0.45) + sd * rng.uniform(-0.10, 0.10) + Vector((0, 0, dz * 0.35 - 0.08))
        m2 = orig + d * (L * 0.84) + Vector((0, 0, dz * 0.82))
        tip = orig + d * L + Vector((0, 0, dz))
        p.tube([orig, m1, m2, tip], [0.105, 0.075, 0.048, 0.026], sides=6, tip=True,
               color=P['pine_bark'], color2=P['pine_bark_hi'], grad=0.12)
        col_m = P['pine'] if bi % 2 == 0 else P['pine_dark']
        col_t = P['pine_light'] if bi % 2 == 0 else P['pine']
        # 가지 끝에 풍성하게 퍼지는 4갈래 솔잎 구름 층
        for a_off, lk, dz_s in ((0.0, 1.02, 0.10), (0.72, 0.88, 0.04), (-0.72, 0.88, 0.04), (math.pi, 0.66, 0.08)):
            p.pine_spray(m2 + Vector((0, 0, dz_s)), a + a_off,
                         sp_l * lk, sp_w * lk, thickness=0.36, droop=0.12, tip_lift=0.10,
                         snow=0.0, color=col_m, color_tip=col_t, color_dark=P['pine_deep'], rng=rng)

    # 3) 꼭대기 풍성한 2단 우산 수관
    crown = trunk_pts[-1]
    for k in range(6):
        a = lean_dir + k / 6.0 * math.tau + rng.uniform(-0.18, 0.18)
        p.pine_spray(crown + Vector((0, 0, 0.04)), a, 1.02 * rng.uniform(0.90, 1.12), 0.62,
                     thickness=0.38, droop=0.10, tip_lift=0.09, snow=0.0,
                     color=P['pine'] if k % 2 == 0 else P['pine_dark'],
                     color_tip=P['pine_light'], color_dark=P['pine_deep'], rng=rng)
    p.star_tier(height, 0.68 * hk, 0.88, 0.56, points=7, droop=0.06,
                rot_z=lean_dir + 0.5, loc=(crown.x, crown.y, 0.0),
                color=P['pine'], color_dark=P['pine_deep'], rng=rng)

    p.collider((0.6, 0.6, 3.0))
    return p.finish(budget=budget)


def red_pine():
    """소나무/적송(첫째 꼴). 붉게 휘어 오른 줄기와 굽은 가지, 풍성한 우산형 솔잎 층. 키 7.7m."""
    return _red_pine('red_pine', seed=621, height=7.70, bend=0.34, lean_dir=0.16, asymmetric=False, budget=2500)


def red_pine_b():
    """소나무/적송(둘째 꼴). 한쪽으로 멋스럽게 굽어 비대칭 긴 가지를 뻗은 늙은 적송. 키 7.45m."""
    return _red_pine('red_pine_b', seed=627, height=7.45, bend=0.54, lean_dir=0.95, asymmetric=True, budget=2500)


def _fir_tree(name, seed, height=7.50, width_k=1.0, trunk_bend=0.06, tiers=None,
              tone_dark='pine_dark', tone_main='pine', tone_tip='pine_light', budget=2600):
    """전나무 꼴 하나. 겨울 소나무(snow_pine)와 같은 결: 굵은 줄기와 뿌리 발, 아랫층 갈색 가지,
    10층의 처진 들쭉날쭉 복합 바늘잎 뭉치(pine_spray, 눈 없음)와 뾰족한 새순 꼭대기. 키 7.5m."""
    p = Prop(name, seed=seed, ao=(0, 1.0, 0.68))
    rng = p.rng
    hk = height / 7.50

    ba = rng.uniform(0.0, math.tau)
    bx, by = math.cos(ba) * trunk_bend, math.sin(ba) * trunk_bend
    p.ribbed_lathe([
        (0.30, 0.0), (0.23, 0.60 * hk), (0.20, 1.40 * hk),
    ], sides=8, ridges=5, ridge_amp=0.05, jitter=0.012,
        color=P['bark_warm'], dark=P['bark_deep'], shade=0.18, rng=rng)
    _roots(p, (0, 0, 0), 4, 0.40, P['bark_warm'], P['bark_deep'], seed_a=0.4 + seed * 0.1, thick=0.12)
    trunk_pts = [
        (0.0, 0.0, 1.20 * hk),
        (bx * 0.55, by * 0.55, 2.50 * hk),
        (bx * 0.85, by * 0.85, 4.10 * hk),
        (bx * 0.45, by * 0.45, 5.65 * hk),
        (bx * 0.15, by * 0.15, 6.75 * hk),
    ]
    p.tube(trunk_pts, [0.20, 0.16, 0.11, 0.06, 0.02], sides=6, tip=True,
           color=P['bark_deep'], color2=P['bark_warm'], grad=0.14)

    def trunk_at(z):
        t = max(0.0, min(1.0, z / (6.75 * hk)))
        s = math.sin(t * math.pi * 0.92)
        return Vector((bx * s * 0.85, by * s * 0.85, z))

    if tiers is None:
        tiers = [
            (1.42, 5, 1.48, 0.56, 0.29,  0.32),
            (2.14, 5, 1.38, 0.53, 0.28,  0.28),
            (2.86, 5, 1.28, 0.50, 0.27,  0.24),
            (3.58, 5, 1.15, 0.47, 0.26,  0.20),
            (4.28, 4, 1.00, 0.43, 0.25,  0.15),
            (4.94, 4, 0.86, 0.40, 0.24,  0.10),
            (5.56, 4, 0.70, 0.35, 0.22,  0.05),
            (6.14, 4, 0.50, 0.29, 0.19, -0.02),
            (6.66, 3, 0.34, 0.24, 0.17, -0.07),
        ]

    base_rot = rng.uniform(0.0, math.tau)
    for ti, (z0, n_br, L0, w0, th0, dr0) in enumerate(tiers):
        z_tier = z0 * hk
        tier_ang = base_rot + ti * 2.39996
        col_main = P[tone_main] if ti % 2 == 0 else P[tone_dark]
        col_tip = P[tone_tip] if ti % 2 == 0 else P[tone_main]
        for bi in range(n_br):
            a = tier_ang + (bi / n_br) * math.tau + rng.uniform(-0.24, 0.24)
            dz = rng.uniform(-0.08, 0.10) * hk
            orig = trunk_at(z_tier + dz)
            L = L0 * width_k * rng.uniform(0.86, 1.14)
            W = w0 * width_k * rng.uniform(0.88, 1.14)
            th = th0 * rng.uniform(0.90, 1.12)
            droop = dr0 * rng.uniform(0.82, 1.18)
            tip_lift = (0.08 if ti < 5 else 0.05) * rng.uniform(0.6, 1.3)
            if ti < 3 and bi % 2 == 0:
                fwd = Vector((math.cos(a), math.sin(a), 0.0))
                b1 = orig + fwd * (L * 0.44) + Vector((0, 0, -droop * 0.44 - th * 0.16))
                b2 = orig + fwd * (L * 0.70) + Vector((0, 0, -droop * 0.70 - th * 0.10))
                br_r = 0.044 - ti * 0.008
                p.tube([orig, b1, b2], [br_r, br_r * 0.60, br_r * 0.26], sides=4, tip=True,
                       color=P['bark_warm'], grad=0.06)
            p.pine_spray(orig, a, L, W, thickness=th, droop=droop, tip_lift=tip_lift,
                         snow=0.0, color=col_main, color_tip=col_tip, color_dark=P['pine_deep'], rng=rng)

    tc = trunk_at(6.85 * hk)
    p.star_tier(height, 0.88 * hk, 0.38 * width_k, 0.24 * width_k, points=5, droop=0.05,
                rot_z=base_rot + 0.7, loc=(tc.x, tc.y, 0.0),
                color=P[tone_main], color_dark=P['pine_deep'], rng=rng)

    p.collider((0.45, 0.45, 2.0))
    return p.finish(budget=budget)


def fir_tree():
    """전나무(첫째 꼴). 층층이 처진 가지와 들쭉날쭉한 여름 바늘잎 뭉치. 키 7.5m."""
    return _fir_tree('fir_tree', seed=631, height=7.50, width_k=0.95, trunk_bend=0.06, budget=2600)


def fir_tree_b():
    """전나무(둘째 꼴). 아래 줄기가 살짝 더 드러나고 가지가 넓고 짙은 오래된 전나무. 키 7.35m."""
    tiers = [
        (1.65, 5, 1.52, 0.56, 0.29,  0.36),
        (2.34, 6, 1.42, 0.53, 0.28,  0.31),
        (3.00, 5, 1.30, 0.50, 0.27,  0.26),
        (3.66, 5, 1.16, 0.47, 0.26,  0.21),
        (4.30, 5, 1.02, 0.43, 0.25,  0.16),
        (4.92, 4, 0.88, 0.40, 0.24,  0.11),
        (5.50, 4, 0.72, 0.35, 0.22,  0.06),
        (6.02, 4, 0.54, 0.30, 0.20,  0.01),
        (6.48, 4, 0.38, 0.25, 0.18, -0.05),
    ]
    return _fir_tree('fir_tree_b', seed=637, height=7.35, width_k=0.96, trunk_bend=0.11, tiers=tiers,
                     tone_dark='pine_deep', tone_main='pine_dark', tone_tip='pine', budget=2600)


def oak_mid():
    """먼 줄의 활엽수(낮은 판). 먼 숲에 놓인다. 가까운 참나무와 같은 들쭉날쭉 풍성한 수관. 키 8.0m."""
    p = Prop('oak_mid', seed=605, ao=(0, 1.2, 0.72), tint_noise=0.0)
    rng = p.rng
    p.cyl(0.40, 0.24, 4.0, sides=5, bevel=0.0, color=P['bark_deep'], color2=P['bark_warm'])
    for a in (0.5, 2.6, 4.6):
        d = Vector((math.cos(a), math.sin(a), 0.0))
        p.tube([(0, 0, 3.6), d * 0.95 + Vector((0, 0, 4.9))], [0.16, 0.08], sides=4, tip=False, color=P['bark_warm'])
    spots = [
        ((0.0, 0.0, 6.65), 1.75, (1.10, 1.06, 0.85), P['leaf'], P['leaf_tip'], P['leaf_deep']),
        ((1.30, 0.50, 5.55), 1.38, (1.08, 1.04, 0.78), P['leaf_light'], P['leaf_tip'], P['leaf_dark']),
        ((-1.22, 0.42, 5.70), 1.34, (1.08, 1.04, 0.78), P['leaf_dark'], P['leaf'], P['leaf_deep']),
        ((0.15, -1.18, 5.45), 1.28, (1.06, 1.02, 0.78), P['leaf'], P['leaf_light'], P['leaf_deep']),
    ]
    for c, r, sc, cm, ct, cd in spots:
        p.leaf_cluster(c, r, scale=sc, tufts=3, tuft_r=0.62, color=cm, color_tip=ct, color_dark=cd, rng=rng)
    return p.finish(budget=320)


def fir_mid():
    """먼 줄의 침엽수(낮은 판). 먼 숲에 놓인다. 겨울 pine_far 처럼 처진 들쭉날쭉 별 가지 층 다섯으로 원뿔을 깬다. 키 10.0m."""
    p = Prop('fir_mid', seed=635, ao=(0, 1.2, 0.72), tint_noise=0.0)
    rng = p.rng
    p.cyl(0.32, 0.16, 2.4, sides=5, bevel=0.0, color=P['bark_deep'], color2=P['bark_warm'])
    specs = [
        (3.85, 2.25, 2.38, 1.54, 7, 0.34),
        (5.45, 2.15, 2.02, 1.30, 7, 0.30),
        (6.95, 2.00, 1.64, 1.05, 6, 0.25),
        (8.38, 1.85, 1.20, 0.76, 6, 0.19),
        (10.00, 1.95, 0.70, 0.44, 5, 0.12),
    ]
    for i, (z_top, h, ro, ri, pts, dr) in enumerate(specs):
        rz = i * 1.35 + rng.uniform(-0.2, 0.2)
        col = P['pine'] if i % 2 == 0 else P['pine_dark']
        p.star_tier(z_top, h, ro, ri, points=pts, droop=dr, rot_z=rz,
                    color=col, color_dark=P['pine_deep'], rng=rng)
    return p.finish(budget=280)


def _dead_tree(name, seed, height=4.56, lean=0.0, single_snag=False, budget=1500):
    """고사목 꼴 하나. 굽고 갈라진 낡은 줄기, 뿌리 발, 부러진 뾰족한 줄기 끝,
    3단으로 뻗은 굽은 마른 가지와 잔가지, 딱따구리 구멍, 잔나비걸상 버섯과 밑동 이끼. 키 4.56m."""
    p = Prop(name, seed=seed, ao=(0, 0.75, 0.68))
    rng = p.rng
    hk = height / 4.56
    lx = math.sin(lean) * 0.36
    ly = math.cos(lean) * 0.12 * (1.0 if lean else 0.0)

    # 1) 밑동 세로 골 + 자연스럽게 휘어 오르는 고사목 줄기 + 뿌리 5개
    p.ribbed_lathe([
        (0.42, 0.0), (0.34, 0.55 * hk), (0.30, 1.25 * hk),
    ], sides=10, ridges=6, ridge_amp=0.07, jitter=0.016,
        color=P['dead_warm'], dark=P['dead_deep'], shade=0.22, rng=rng)
    p.tube([
        (0.0, 0.0, 1.05 * hk),
        (0.10 + lx * 0.35, 0.02 + ly * 0.35, 1.95 * hk),
        (0.03 + lx * 0.75, 0.05 + ly * 0.75, 2.70 * hk),
        (0.08 + lx, 0.05 + ly, 3.20 * hk),
    ], [0.30, 0.27, 0.24, 0.20], sides=8, tip=False,
           color=P['dead_deep'], color2=P['dead_warm'], grad=0.14)
    _roots(p, (0, 0, 0), 5, 0.50, P['dead_warm'], P['bark_deep'], seed_a=0.5 + seed * 0.1, thick=0.14)

    # 2) 부러진 꼭대기(첫째 꼴: 두 갈래 부러진 가지 / 둘째 꼴: 비스듬히 쪼개진 외가닥 창끝)
    top = Vector((0.08 + lx, 0.05 + ly, 3.12 * hk))
    forks = ((2.25, 1.48 * hk, 0.19),) if single_snag else ((1.05, 1.32 * hk, 0.18), (4.15, 1.05 * hk, 0.15))
    for a, L, r0 in forks:
        d = Vector((math.cos(a), math.sin(a), 0.0))
        m = top + d * 0.24 + Vector((0, 0, L * 0.52))
        e = top + d * (0.48 if single_snag else 0.40) + Vector((0, 0, L))
        p.tube([top, m, e], [r0, r0 * 0.76, r0 * 0.52], sides=7, tip=False,
               color=P['dead_warm'], color2=P['dead_light'], grad=0.14)
        for s_i in range(3):
            sa = a + s_i * 2.1 + rng.uniform(-0.2, 0.2)
            sd = Vector((math.cos(sa), math.sin(sa), 0.0))
            sh = rng.uniform(0.16, 0.34)
            p.tube([e + sd * (r0 * 0.28) - Vector((0, 0, 0.04)), e + sd * (r0 * 0.18) + Vector((0, 0, sh))],
                   [r0 * 0.24, 0.011], sides=4, tip=True, color=P['dead_light'], grad=0.10)

    # 3) 올빼미·딱따구리가 앉는 아래 가지(앉을 자리 (0.66, 0.37, 2.98) 엄격 유지!) + 굽은 마른 가지·잔가지
    p.tube([
        (0.08, 0.05, 2.60), (0.45, 0.25, 2.86), (0.72, 0.40, 3.02), (1.05, 0.58, 3.16),
    ], [0.115, 0.085, 0.062, 0.032], sides=6, tip=True, color=P['dead_warm'], color2=P['dead_light'])
    p.perch((0.66, 0.37, 2.98))

    br_specs = (
        ((3.25, 2.40 * hk, 1.12), (4.65, 3.15 * hk, 0.88), (1.65, 3.60 * hk, 0.76))
        if single_snag else
        ((3.35, 3.20 * hk, 0.96), (2.15, 2.75 * hk, 0.78), (5.20, 3.50 * hk, 0.72))
    )
    for a, z0, L in br_specs:
        d = Vector((math.cos(a), math.sin(a), 0.0))
        sd = Vector((-math.sin(a), math.cos(a), 0.0))
        s0 = Vector((0.06 + lx * 0.8, 0.04 + ly * 0.8, z0))
        s1 = s0 + d * (L * 0.50) + sd * rng.uniform(-0.12, 0.12) + Vector((0, 0, L * 0.34))
        s2 = s0 + d * L + sd * rng.uniform(-0.14, 0.14) + Vector((0, 0, L * 0.62))
        p.tube([s0, s1, s2], [0.092, 0.056, 0.020], sides=5, tip=True, color=P['dead_warm'], color2=P['dead_light'])
        for sgn in (-1, 1):
            ta = a + sgn * rng.uniform(0.55, 0.95)
            td = Vector((math.cos(ta), math.sin(ta), 0.0))
            tl = rng.uniform(0.32, 0.52)
            tp1 = s1 + td * (tl * 0.52) + Vector((0, 0, tl * 0.45))
            tp2 = s1 + td * tl + Vector((0, 0, tl * 0.78))
            p.tube([s1, tp1, tp2], [0.032, 0.019, 0.010], sides=3, tip=True, color=P['dead_light'])

    # 4) 딱따구리 둥지 구멍(줄기 표면에 자연스레 패인 검은 구멍)
    hx = 0.06 + lx * 0.35
    p.cyl(0.066, 0.066, 0.032, loc=(hx, -0.265, 2.02), rot=(math.pi / 2, 0, 0), sides=8, bevel=0.0, color=P['hole_dark'], ao=False, grad=0)

    # 5) 줄기 옆 잔나비걸상 버섯 셋 + 밑동 짙은 이끼
    for fx, fy, fz, fr, fa in ((-0.26, -0.10, 0.95, 0.13, 2.9), (-0.24, -0.14, 0.80, 0.10, 3.1), (0.24, -0.16, 1.42, 0.11, -0.5)):
        p.blob(fr, loc=(fx, fy, fz), scale=(1.2, 0.85, 0.28), rot=(0.08, 0.0, fa),
               subdiv=1, wobble=0.14, color=P['fungus'], color2=P['dead_light'], ao=False, grad=0.10)
    p.leaf_cluster((0.26, 0.10, 0.20), 0.24, scale=(1.1, 0.85, 0.32), tufts=3, tuft_r=0.52,
                   color=P['moss'], color_tip=P['leaf_light'], color_dark=P['moss_dark'], rng=rng)

    p.collider((0.8, 0.8, 3.0))
    return p.finish(budget=budget)


def dead_tree():
    """고사목(첫째 꼴). 굽고 갈라진 낡은 줄기, 두 갈래 부러진 파편 끝, 마른 잔가지, 딱따구리 구멍과 버섯. 키 4.56m."""
    return _dead_tree('dead_tree', seed=641, height=4.56, lean=0.0, single_snag=False, budget=1500)


def dead_tree_b():
    """고사목(둘째 꼴). 한쪽으로 비스듬히 기울고 외가닥으로 쪼개져 부러진 늙은 고사목. 키 4.65m."""
    return _dead_tree('dead_tree_b', seed=647, height=4.65, lean=0.65, single_snag=True, budget=1500)


def stump():
    """그루터기. 세로 골이 진 나무껍질과 굵은 뿌리 다섯, 나이테·심재와 갈라진 틈이 보이는 톱질 단면, 이끼와 버섯. 높이 0.50m."""
    p = Prop('stump', seed=651, ao=(0, 0.28, 0.70))
    rng = p.rng
    p.ribbed_lathe([
        (0.45, 0.0), (0.41, 0.16), (0.37, 0.34), (0.35, 0.46),
    ], sides=14, ridges=7, ridge_amp=0.065, jitter=0.012,
        color=P['bark'], dark=P['bark_deep'], shade=0.22, rng=rng)
    # 톱으로 벤 단면(변재 + 심재 + 갈라진 틈) — 깔끔하게 윗면에 안착
    p.cyl(0.325, 0.325, 0.028, loc=(0, 0, 0.448), sides=12, bevel=0.006, seg=1, color=P['cut'], ao=False, grad=0)
    p.cyl(0.185, 0.185, 0.008, loc=(0.01, -0.01, 0.472), sides=10, bevel=0.002, seg=1, color=P['cut_heart'], ao=False, grad=0)
    p.plank((0.26, 0.018, 0.012), loc=(0.07, -0.02, 0.470), rot=(0, 0, 0.35), bevel=0.002, color=P['bark_deep'], ao=False)
    # 뿌리 다섯: 단면(0.46) 아래인 0.24m 에서 시작해 땅으로 뻗음
    _roots(p, (0, 0, 0), 5, 0.72, P['bark'], P['bark_deep'], seed_a=0.35, thick=0.13, start_z=0.24)
    # 옆면 이끼 + 선반 버섯 둘
    p.leaf_cluster((-0.34, 0.16, 0.18), 0.16, scale=(1.0, 0.9, 0.38), tufts=3, tuft_r=0.52,
                   color=P['moss'], color_tip=P['leaf_light'], color_dark=P['moss_dark'], rng=rng)
    for zf, rf in ((0.26, 0.095), (0.18, 0.075)):
        p.blob(rf, loc=(0.35, -0.14, zf), scale=(1.15, 0.85, 0.28), rot=(0, 0, -0.4),
               subdiv=1, wobble=0.12, color=P['fungus'], ao=False, grad=0.08)
    p.collider((0.9, 0.9, 0.45))
    return p.finish(budget=650)


def _forest_bush(name, seed, height=1.10, spread=0.96, budget=950):
    """숲 덤불 꼴 하나. 아치를 그리며 뻗은 어두운 나뭇가지 뼈대 위로 둥글고 몽글몽글한 여름 잎 뭉치 15개가
    3단으로 층을 이룬다. 덤불 전체 중심 쪽으로 눕힌 돔 법선과 연속적인 빛깔 번짐으로 각진 면과 색 끊김을 없앤다."""
    from kit import mix
    p = Prop(name, seed=seed, ao=(0, 0.45, 0.68))
    rng = p.rng
    bush_dome = dict(center=(0.0, 0.0, 0.30 * height), blend=0.74, up=0.14, z_scale=0.90)
    n_st = 6
    base_a = rng.uniform(0.0, math.tau)
    for i in range(n_st):
        a = base_a + i / n_st * math.tau + rng.uniform(-0.20, 0.20)
        d = Vector((math.cos(a), math.sin(a), 0.0))
        reach = rng.uniform(0.46, 0.68) * spread
        hh = rng.uniform(0.50, 0.78) * height
        b0 = d * rng.uniform(0.03, 0.09)
        b1 = b0 + d * (reach * 0.48) + Vector((0, 0, hh * 0.52))
        b2 = b0 + d * reach + Vector((0, 0, hh * 0.84))
        p.tube([b0, b1, b2], [0.034, 0.022, 0.011], sides=4, tip=True,
               color=P['bark_deep'], color2=P['bark_warm'], grad=0.12)
        # 1단(바깥 낮은 잎 뭉치): 가지 끝을 감싸되 밑동 가지는 자연스레 드러남
        c1 = b1.lerp(b2, 0.75) + Vector((0, 0, 0.04 * height))
        r1 = rng.uniform(0.32, 0.39) * spread
        col_lo = mix(P['leaf_dark'], P['leaf'], 0.35 + 0.25 * (i % 2))
        col_hi = mix(P['leaf'], P['leaf_light'], 0.35)
        p.round_tuft(r1, loc=c1, scale=(1.12, 1.02, 0.76),
                     rot=(rng.uniform(-0.18, 0.18), rng.uniform(-0.18, 0.18), a),
                     sides=7, rings=3, wobble=0.11,
                     color=col_lo, color_tip=col_hi, color_dark=P['leaf_deep'],
                     shade=0.20, dome=bush_dome)
        # 2단(중간 어긋난 잎 뭉치): 가지 사이를 포근히 메움
        a2 = a + math.pi / n_st + rng.uniform(-0.16, 0.16)
        d2 = Vector((math.cos(a2), math.sin(a2), 0.0))
        r2_off = rng.uniform(0.34, 0.48) * spread
        z2 = rng.uniform(0.54, 0.68) * height
        c2 = d2 * r2_off + Vector((0, 0, z2))
        r2 = rng.uniform(0.30, 0.37) * spread
        col_m = mix(P['leaf_dark'], P['leaf'], 0.65 + 0.20 * ((i + 1) % 2))
        col_mt = mix(P['leaf'], P['leaf_light'], 0.65)
        p.round_tuft(r2, loc=c2, scale=(1.10, 1.00, 0.78),
                     rot=(rng.uniform(-0.18, 0.18), rng.uniform(-0.18, 0.18), a2),
                     sides=7, rings=3, wobble=0.11,
                     color=col_m, color_tip=col_mt, color_dark=P['leaf_deep'],
                     shade=0.20, dome=bush_dome)
    # 3단(꼭대기 3뭉치): 하나의 거대한 풍선 대신 둥글게 모인 3개 잎 뭉치
    for k in range(3):
        a3 = base_a + k / 3.0 * math.tau + 0.4 + rng.uniform(-0.22, 0.22)
        d3 = Vector((math.cos(a3), math.sin(a3), 0.0))
        c3 = d3 * (rng.uniform(0.14, 0.24) * spread) + Vector((0, 0, rng.uniform(0.72, 0.82) * height))
        r3 = rng.uniform(0.30, 0.36) * spread
        p.round_tuft(r3, loc=c3, scale=(1.08, 1.02, 0.78),
                     rot=(rng.uniform(-0.15, 0.15), rng.uniform(-0.15, 0.15), a3),
                     sides=7, rings=3, wobble=0.14,
                     color=P['leaf'], color_tip=P['leaf_light'], color_dark=P['leaf_dark'],
                     shade=0.18, dome=bush_dome)
    return p.finish(budget=budget)


def forest_bush():
    """숲 덤불(첫째 꼴). 가지 뼈대와 둥글고 폭신한 여름 잎 층이 어우러진 숲 아래층 떨기나무. 높이 1.1m, 폭 1.9m."""
    return _forest_bush('forest_bush', seed=661, height=1.10, spread=0.95, budget=950)


def forest_bush_b():
    """숲 덤불(둘째 꼴). 조금 더 낮고 넓게 퍼진 숲 가장자리 덤불. 높이 0.92m, 폭 2.0m."""
    return _forest_bush('forest_bush_b', seed=667, height=0.92, spread=1.04, budget=950)


def fern():
    """고사리 포기. 부드러운 곡면 깃잎 여섯 줄기가 방사형으로 아치를 그리며 펼쳐지고 가운데에 어린 고사리순 둘. 폭 1.0m, 높이 0.32m."""
    p = Prop('fern', seed=671, ao=(0, 0.24, 0.72), tint_noise=0.0)
    rng = p.rng
    fern_dome = dict(center=(0.0, 0.0, -0.10), blend=0.84, up=0.55, z_scale=0.6)
    for i in range(6):
        inner = (i >= 4)
        a = (i / 4.0 if not inner else (i - 4) * 3.1 + 0.6) * math.tau + rng.uniform(-0.24, 0.24)
        L = rng.uniform(0.32, 0.40) if inner else rng.uniform(0.46, 0.56)
        w = 0.074 if inner else rng.uniform(0.084, 0.104)
        arch = rng.uniform(0.24, 0.32) if inner else rng.uniform(0.18, 0.25)
        droop = 0.08 if inner else rng.uniform(0.14, 0.20)
        cm = P['leaf_light'] if inner else (P['fern'] if i % 2 == 0 else P['leaf'])
        p.fern_frond((0, 0, 0.01), a, L, w, arch=arch, droop=droop, segs=3,
                     notch_min=0.62, smooth_shade=True, dome=fern_dome,
                     color=cm, color_tip=P['leaf_tip'], color_dark=P['leaf_dark'], rng=rng)
    for k in range(2):
        a = k * 3.0 + 1.1
        d = Vector((math.cos(a), math.sin(a), 0.0))
        p.tube([Vector((0, 0, 0.0)), d * 0.03 + Vector((0, 0, 0.14)), d * 0.07 + Vector((0, 0, 0.19)), d * 0.05 + Vector((0, 0, 0.16))],
               [0.014, 0.011, 0.013, 0.010], sides=3, tip=True, color=P['leaf_light'], grad=0.1, dome=fern_dome)
    return p.finish(budget=300)


def mossy_rock():
    """이끼 바위. 각진 화강암 주 바위와 곁바위, 밑동 끼임돌, 바위 틈에서 기어오른 이끼와 윗면 밀착 이끼 층. 폭 1.65m."""
    p = Prop('mossy_rock', seed=681, ao=(0, 0.45, 0.66))
    bm_m = p.faceted_rock(0.60, loc=(-0.06, 0.02, 0.34), scale=(1.18, 0.96, 0.76), subdiv=3, planes=11,
                          wobble=0.16, flat_bottom=-0.32,
                          color=P['rock'], color2=P['rock_light'], dark=P['rock_deep'], grad=0.16, seed=681)
    dl = bm_m.verts.layers.float.new('gd_dirt')
    for v in bm_m.verts:
        top_m = max(0.0, min(0.88, (v.co.z - 0.36) / 0.22))
        bot_m = max(0.0, min(0.55, (0.18 - v.co.z) / 0.18 * 0.55))
        v[dl] = max(top_m, bot_m)
    p.parts[-1]['dirt'] = P['moss']

    bm_s = p.faceted_rock(0.34, loc=(0.58, -0.22, 0.17), scale=(1.15, 0.96, 0.74), rot=(0.08, -0.10, 0.5),
                          subdiv=2, planes=9, wobble=0.15, flat_bottom=-0.16,
                          color=P['rock_dark'], color2=P['rock'], dark=P['rock_deep'], grad=0.14, seed=682)
    dl2 = bm_s.verts.layers.float.new('gd_dirt')
    for v in bm_s.verts:
        v[dl2] = max(0.0, min(0.65, (v.co.z - 0.17) / 0.15 * 0.65))
    p.parts[-1]['dirt'] = P['moss_dark']

    p.faceted_rock(0.16, loc=(-0.58, -0.28, 0.07), scale=(1.2, 0.9, 0.62), subdiv=2, planes=7, wobble=0.15,
                   flat_bottom=-0.06, color=P['rock_dark'], dark=P['rock_deep'], grad=0.14, seed=683)
    p.faceted_rock(0.13, loc=(0.18, -0.44, 0.06), scale=(1.15, 0.85, 0.58), subdiv=2, planes=7, wobble=0.15,
                   flat_bottom=-0.05, color=P['rock'], dark=P['rock_deep'], grad=0.14, seed=684)

    # 주 바위 윗면에 얇고 포근하게 밀착한 이끼 이불(바위 곡면에 꼭 붙어 뜨지 않음)
    p.blob(0.38, loc=(-0.08, 0.02, 0.63), scale=(1.12, 0.90, 0.20), rot=(0.04, -0.04, 0.2),
           subdiv=2, wobble=0.22, color=P['moss'], color2=P['leaf_light'], ao=False, grad=0.08, shade=0.18)
    p.parts[-1]['dark'] = P['moss_dark']

    p.collider((1.4, 1.1, 0.8))
    return p.finish(budget=760)


def stone_cairn():
    """돌탑. 넓적하고 각진 산돌 여섯을 비스듬히 균형 잡아 쌓고 밑동에 받침돌 둘. 높이 1.05m."""
    p = Prop('stone_cairn', seed=691, ao=(0, 0.24, 0.72))
    z = 0.0
    layers = [
        (0.36, (0.00, 0.00), (0.02, -0.02, 0.2), 0.48, P['rock_dark']),
        (0.31, (0.02, -0.01), (-0.04, 0.03, 1.1), 0.46, P['rock']),
        (0.26, (-0.02, 0.02), (0.03, 0.04, 2.2), 0.48, P['rock_dark']),
        (0.21, (0.02, -0.02), (-0.03, -0.04, 0.7), 0.50, P['rock']),
        (0.16, (-0.01, 0.01), (0.04, -0.02, 1.8), 0.52, P['rock_light']),
        (0.11, (0.01, 0.00), (-0.02, 0.03, 2.7), 0.56, P['rock']),
    ]
    for i, (r, (ox, oy), rot, hk, col) in enumerate(layers):
        h = r * hk
        p.faceted_rock(r, loc=(ox, oy, z + h * 0.84), scale=(1.18, 0.98, hk), rot=rot,
                       subdiv=2, planes=8, wobble=0.12, flat_bottom=-h * 0.78 if i == 0 else None,
                       color=col, color2=P['rock_light'], dark=P['rock_deep'], grad=0.16, seed=691 + i)
        z += h * 1.44
    p.faceted_rock(0.11, loc=(0.30, -0.22, 0.05), scale=(1.2, 0.9, 0.6), subdiv=1, planes=6,
                   flat_bottom=-0.04, color=P['rock_dark'], dark=P['rock_deep'], seed=698)
    p.faceted_rock(0.09, loc=(-0.28, -0.20, 0.04), scale=(1.15, 0.95, 0.58), subdiv=1, planes=6,
                   flat_bottom=-0.03, color=P['rock'], dark=P['rock_deep'], seed=699)
    return p.finish(budget=640)


def nest_box():
    """둥지 상자. 나무 말뚝 위에 널빤지로 짜 맞춘 새집, 비스듬한 처마 지붕, 어두운 둥근 구멍(정확히 (0, -0.11, 1.44))과 횃대. 높이 1.64m."""
    p = Prop('nest_box', seed=701, ao=(0, 0.35, 0.70), grad=0.08)
    p.cyl(0.058, 0.048, 1.32, sides=8, bevel=0.012, seg=1, color=P['bark_deep'], color2=P['bark'])
    p.faceted_rock(0.09, loc=(-0.08, -0.06, 0.04), scale=(1.2, 1.0, 0.6), subdiv=1, planes=6,
                   flat_bottom=-0.035, color=P['rock_dark'], dark=P['rock_deep'], seed=702)
    p.faceted_rock(0.08, loc=(0.08, 0.05, 0.035), scale=(1.1, 0.95, 0.6), subdiv=1, planes=6,
                   flat_bottom=-0.03, color=P['rock'], dark=P['rock_deep'], seed=703)
    p.plank((0.12, 0.035, 0.42), loc=(0, 0.11, 1.15), bevel=0.005, color=P['wood_dark'])
    p.plank((0.25, 0.23, 0.028), loc=(0, 0, 1.24), bevel=0.004, color=P['wood_dark'])
    p.plank((0.24, 0.026, 0.31), loc=(0, -0.098, 1.26), bevel=0.004, color=P['wood_light'], color2=P['wood'])
    p.plank((0.24, 0.026, 0.34), loc=(0, 0.098, 1.26), bevel=0.004, color=P['wood'])
    for sx in (-1, 1):
        p.plank((0.026, 0.21, 0.32), loc=(sx * 0.108, 0, 1.26), bevel=0.004, color=P['wood'])
    p.plank((0.33, 0.31, 0.036), loc=(0, 0.01, 1.565), rot=(-0.26, 0, 0), bevel=0.006, color=P['bark_warm'], color2=P['wood_dark'])
    p.plank((0.34, 0.035, 0.022), loc=(0, -0.13, 1.535), rot=(-0.26, 0, 0), bevel=0.004, color=P['bark_deep'])
    p.cyl(0.052, 0.052, 0.016, loc=(0, -0.110, 1.44), rot=(math.pi / 2, 0, 0), sides=10, bevel=0.004, seg=1, color=P['wood_dark'], ao=False)
    p.cyl(0.036, 0.036, 0.014, loc=(0, -0.118, 1.44), rot=(math.pi / 2, 0, 0), sides=10, bevel=0.0, color=P['hole_dark'], ao=False, grad=0)
    p.cyl(0.010, 0.008, 0.075, loc=(0, -0.145, 1.355), rot=(math.pi / 2, 0, 0), sides=6, bevel=0.002, seg=1, color=P['wood_light'], ao=False)
    return p.finish(budget=500)


def path_block():
    """샛길 막이. 깎은 통나무 말뚝 둘에 자연 통나무를 새끼줄로 동여매고, 나무 틀 두른 알림판을 매달았다. 길이 1.8m, 높이 0.75m."""
    p = Prop('path_block', seed=711, ao=(0, 0.32, 0.70), grad=0.08)
    for sx, sd in ((-0.80, 712), (0.80, 713)):
        p.cyl(0.072, 0.058, 0.75, loc=(sx, 0, 0), sides=8, bevel=0.014, seg=1, color=P['bark_deep'], color2=P['bark'])
        p.cyl(0.054, 0.054, 0.010, loc=(sx, 0, 0.748), sides=8, bevel=0.0, color=P['cut'], ao=False, grad=0)
        p.faceted_rock(0.095, loc=(sx * 0.92, -0.07, 0.045), scale=(1.2, 0.95, 0.6), subdiv=1, planes=6,
                       flat_bottom=-0.04, color=P['rock_dark'], dark=P['rock_deep'], seed=sd)
        # 말뚝과 가로 통나무 이음매를 X자로 단단히 동여맨 새끼줄(z=0 중심으로 회전 후 이음매에 배치!)
        p.rope_band(0.0, 0.088, thickness=0.016, sides=10, twists=6, sag=0.004,
                    loc=(sx, 0.0, 0.55), rot=(0.0, 0.58, 0.0), color=P['rope'], dark=P['wood_dark'])
        p.rope_band(0.0, 0.088, thickness=0.016, sides=10, twists=6, sag=0.004,
                    loc=(sx, 0.0, 0.55), rot=(0.0, -0.58, 0.0), color=P['rope'], dark=P['wood_dark'])
    p.tube([
        (-0.92, 0.0, 0.55), (-0.45, 0.012, 0.56), (0.0, -0.010, 0.545), (0.45, 0.010, 0.555), (0.92, 0.0, 0.55),
    ], [0.068, 0.074, 0.076, 0.072, 0.066], sides=8, tip=False,
           color=P['wood_dark'], color2=P['wood'], grad=0.12)
    for sx in (-0.92, 0.92):
        p.cyl(0.060, 0.060, 0.010, loc=(sx, 0, 0.55), rot=(0, math.pi / 2, 0), sides=8, bevel=0.0, color=P['cut'], ao=False, grad=0)
    for lx in (-0.11, 0.11):
        p.cyl(0.009, 0.009, 0.14, loc=(lx, -0.065, 0.44), sides=5, bevel=0.0, color=P['rope'], ao=False)
    p.plank((0.36, 0.032, 0.23), loc=(0, -0.070, 0.255), bevel=0.006, color=P['wood_dark'])
    p.plank((0.31, 0.022, 0.18), loc=(0, -0.082, 0.280), bevel=0.004, color=P['flower'], color2=P['wood_light'])
    p.collider((1.8, 0.2, 0.75))
    return p.finish(budget=680)


PROPS = [
    ('oak_tree', oak_tree, '참나무', '활엽수림 칸(broadleaf)의 주인공. 낮은 가지에 올빼미류가 앉음'),
    ('oak_tree_b', oak_tree_b, '참나무 (둘째 꼴)', '활엽수림 칸과 둘레 숲에 섞어 놓을 비대칭 참나무'),
    ('hornbeam_tree', hornbeam_tree, '서어나무', '활엽수림 칸과 둘레 숲의 둘째 나무. 높이를 섞음'),
    ('hornbeam_tree_b', hornbeam_tree_b, '서어나무 (둘째 꼴)', '서어나무와 섞어 놓을 쌍줄기 꼴'),
    ('red_pine', red_pine, '소나무', '침엽수림 칸(conifer)과 숲 가장자리'),
    ('red_pine_b', red_pine_b, '소나무 (둘째 꼴)', '소나무와 섞어 놓을 굽은 늙은 적송'),
    ('fir_tree', fir_tree, '전나무', '침엽수림 칸과 먼 숲'),
    ('fir_tree_b', fir_tree_b, '전나무 (둘째 꼴)', '전나무와 섞어 놓을 짙은 늙은 전나무'),
    ('oak_mid', oak_mid, '먼 숲 활엽수 (낮은 판)', '숲 둘레의 먼 줄. forest_props.gd 의 대역을 바꿈'),
    ('fir_mid', fir_mid, '먼 숲 침엽수 (낮은 판)', '숲 둘레의 먼 줄. forest_props.gd 의 대역을 바꿈'),
    ('dead_tree', dead_tree, '고사목', '숲 속에 드문드문. 손대지 않은 숲의 표시'),
    ('dead_tree_b', dead_tree_b, '고사목 (둘째 꼴)', '고사목과 섞어 놓을 기운 외가닥 고사목'),
    ('stump', stump, '그루터기', '빈터 칸(clearing)과 "나무 베어 팔기" 뒤'),
    ('forest_bush', forest_bush, '숲 덤불', '숲 가장자리와 아래층'),
    ('forest_bush_b', forest_bush_b, '숲 덤불 (둘째 꼴)', '숲 덤불과 섞어 놓을 넓게 퍼진 덤불'),
    ('fern', fern, '고사리 포기', '숲 바닥에 흩뿌리는 작은 것'),
    ('mossy_rock', mossy_rock, '이끼 바위', '바위 칸(rock)과 계곡(valley). 걸어서 막힘'),
    ('stone_cairn', stone_cairn, '돌탑', '숲 샛길의 표지'),
    ('nest_box', nest_box, '둥지 상자', '아이템 "둥지 상자"'),
    ('path_block', path_block, '샛길 막이', '아이템 "샛길 막이"'),
]
