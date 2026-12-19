"""깃들 물건 만들기 도우미 (블렌더 안에서 돈다)

docs/그림_방향.md 의 규칙을 코드로 옮긴 것이다. 물건 하나는 여러 '조각'(상자, 원기둥, 덩이, 관)을 이어 붙여 만든다.
조각마다 모서리를 죽이고(bevel), 매끈하게 음영을 주고, 빛깔은 꼭짓점 빛깔(Col)로만 칠한다. 무늬 그림(텍스처)은 쓰지 않는다.

- 단위는 미터. 발밑 가운데가 원점, 위가 +Z(블렌더). glb 로 뽑으면 위가 +Y 가 된다.
- 앞은 블렌더의 -Y 쪽이다. glb 에서는 +Z 가 되어 게임의 약속(앞이 +Z)과 같다.
- 빛깔은 눈에 보이는 색(sRGB, '#c9a46a' 꼴)으로 적는다. 칠할 때 선형으로 바꾼다.
- 칠할 때 두 가지를 저절로 더한다. 땅에 닿는 곳은 조금 어둡게(땅 그늘), 조각의 위쪽은 조금 밝게(은은한 번짐).
  해와 그림자는 게임의 빛이 그리므로, 꼭짓점 빛깔에는 이 둘만 넣는다.
"""
import bpy, bmesh, math, random
from mathutils import Vector, Matrix, Euler, noise

# ---------------- 빛깔 ----------------
def hexrgb(h):
    h = h.lstrip('#')
    return tuple(int(h[i:i + 2], 16) / 255 for i in (0, 2, 4))


def lin(c):
    return tuple(x / 12.92 if x <= 0.04045 else ((x + 0.055) / 1.055) ** 2.4 for x in c)


def mix(a, b, t):
    a, b = hexrgb(a) if isinstance(a, str) else a, hexrgb(b) if isinstance(b, str) else b
    return tuple(a[i] + (b[i] - a[i]) * t for i in range(3))


def smooth(e0, e1, x):
    t = max(0.0, min(1.0, (x - e0) / (e1 - e0))) if e1 != e0 else (1.0 if x >= e1 else 0.0)
    return t * t * (3 - 2 * t)


# ---------------- 장면 ----------------
def reset():
    bpy.ops.wm.read_factory_settings(use_empty=True)


class Prop:
    """물건 하나. 조각을 모았다가 finish() 에서 한 덩어리로 잇는다."""

    def __init__(self, name, seed=1, ao=(0.0, 0.55, 0.72), grad=0.10, tint_noise=0.05):
        self.name, self.parts = name, []
        self.rng = random.Random(seed)
        self.ao = ao            # (시작 높이, 끝 높이, 땅에 닿는 곳의 밝기)
        self.grad = grad        # 조각 안에서 아래와 위의 밝기 차이
        self.tn = tint_noise    # 넓은 면의 은은한 빛깔 흔들림

    # ---- 조각 만들기: 모두 bmesh 를 만들어 add() 로 넘긴다 ----
    def add(self, bm, color, smooth_shade=True, grad=None, mat=None, ao=True, glow=False, color2=None, shade=0.0, dome=None):
        """glow=True 인 조각은 둘째 재질(gd_glow)로 간다. 밤에 불빛이 비치는 창, 난로 유리, 등불처럼 게임에서 빛나게 할 곳이다.
        빛깔은 같은 꼭짓점 빛깔이고, 빛나는 세기는 게임 쪽에서 재질 이름으로 찾아 정한다.
        dome 이 있으면 dict(center=(x,y,z), blend=0.78, up=0.25, z_scale=1.0) 꼴로 법선을 둥근 덩어리 쪽으로 눕힌다."""
        if mat is not None:
            bmesh.ops.transform(bm, matrix=mat, verts=bm.verts[:])
        for f in bm.faces:
            f.smooth = True if dome is not None else smooth_shade
        self.parts.append(dict(bm=bm, color=color, color2=color2, grad=self.grad if grad is None else grad,
                               ao=ao, glow=glow, shade=shade, dome=dome))
        return bm

    def tilt_all(self, rx=0.0, ry=0.0):
        """지금까지 붙인 조각 모두를 발밑 원점을 축으로 기울인다(물건 전체가 한쪽으로 기운 꼴)."""
        m = Euler((rx, ry, 0), 'XYZ').to_matrix().to_4x4()
        for P in self.parts:
            bmesh.ops.transform(P['bm'], matrix=m, verts=P['bm'].verts[:])

    def sit(self):
        """가장 낮은 점이 땅(0)에 닿게 물건 전체를 올리거나 내린다(기울인 볏단, 뿌리 끝처럼 땅 아래로 들어간 것)."""
        lo = min(v.co.z for P in self.parts for v in P['bm'].verts)
        for P in self.parts:
            bmesh.ops.translate(P['bm'], vec=Vector((0, 0, -lo)), verts=P['bm'].verts[:])
        if hasattr(self, 'perches'):
            self.perches = [(x, y - lo, z) for x, y, z in self.perches]

    def perch(self, loc):
        """가지에 앉는 이웃이 앉을 자리(블렌더 좌표, 미터). manifest 의 perches 에 고도 좌표(x, 위 y, 앞 z)로 적힌다."""
        self.perches = getattr(self, 'perches', [])
        self.perches.append((round(loc[0], 2), round(loc[2], 2), round(-loc[1], 2)))

    def collider(self, size, loc=(0, 0, 0), rot=(0, 0, 0)):
        """걸어서 못 지나가는 자리(상자). 고도는 이름이 '-colonly' 로 끝나는 물체를 보이지 않는 충돌 모양으로 읽는다.
        three.js 묶음(build_props.py)에는 들어가지 않는다."""
        self.cols = getattr(self, 'cols', [])
        self.cols.append((size, loc, rot))

    def box(self, size, loc=(0, 0, 0), rot=(0, 0, 0), bevel=0.06, seg=3, color='#888888', **kw):
        """상자. size 는 (폭 x, 깊이 y, 높이 z). loc 은 바닥 가운데 자리."""
        bm = bmesh.new()
        bmesh.ops.create_cube(bm, size=1.0)
        bmesh.ops.scale(bm, vec=Vector(size), verts=bm.verts[:])
        bmesh.ops.translate(bm, vec=Vector((0, 0, size[2] / 2)), verts=bm.verts[:])
        if bevel > 0:
            b = min(bevel, min(size) * 0.45)
            bmesh.ops.bevel(bm, geom=bm.verts[:] + bm.edges[:], offset=b, offset_type='OFFSET', segments=seg, profile=0.5, affect='EDGES', clamp_overlap=True)
        return self.add(bm, color, mat=_mat(loc, rot), **kw)

    def cyl(self, r1, r2, h, loc=(0, 0, 0), rot=(0, 0, 0), sides=10, bevel=0.04, seg=2, color='#888888', **kw):
        """원기둥(아래 반지름 r1, 위 반지름 r2). loc 은 바닥 가운데 자리."""
        bm = bmesh.new()
        bmesh.ops.create_cone(bm, cap_ends=True, cap_tris=False, segments=sides, radius1=r1, radius2=r2, depth=h)
        bmesh.ops.translate(bm, vec=Vector((0, 0, h / 2)), verts=bm.verts[:])
        if bevel > 0:
            caps = [e for e in bm.edges if not _vertical(e)]
            b = min(bevel, min(r1, r2 if r2 > 0 else r1) * 0.6, h * 0.3)
            bmesh.ops.bevel(bm, geom=caps, offset=b, offset_type='OFFSET', segments=seg, profile=0.5, affect='EDGES', clamp_overlap=True)
        return self.add(bm, color, mat=_mat(loc, rot), **kw)

    def blob(self, radius, loc=(0, 0, 0), scale=(1, 1, 1), rot=(0, 0, 0), subdiv=2, wobble=0.12, seed=None, flat_bottom=None, color='#888888', **kw):
        """둥근 덩이(잎 뭉치, 돌, 눈). wobble 만큼 겉을 부드럽게 울퉁불퉁하게 한다. flat_bottom 은 그 높이 아래를 눌러 평평하게."""
        bm = bmesh.new()
        bmesh.ops.create_icosphere(bm, subdivisions=subdiv, radius=radius)
        s = self.rng.random() * 100 if seed is None else seed
        for v in bm.verts:
            n = v.co.normalized()
            d = noise.noise(n * 1.6 + Vector((s, s * 0.7, s * 0.3)))
            v.co = n * radius * (1 + wobble * d)
        bmesh.ops.scale(bm, vec=Vector(scale), verts=bm.verts[:])
        if flat_bottom is not None:
            for v in bm.verts:
                if v.co.z < flat_bottom:
                    v.co.z = flat_bottom + (v.co.z - flat_bottom) * 0.15
        return self.add(bm, color, mat=_mat(loc, rot), **kw)

    def cloud(self, radius, loc=(0, 0, 0), scale=(1, 1, 1), lobes=6, bulge=0.5, subdiv=3, seed=None, color='#888888', shade=0.6, dark=None, **kw):
        """잎 머리 하나(구름 꼴). 촘촘한 공 하나를 여러 방향으로 둥글게 부풀려 덩이 여럿이 겹친 듯한 매끈한 한 덩어리로 만든다.
        덩이 사이의 오목한 곳은 어둡게, 위는 밝게, 아래는 그늘지게 꼭짓점 빛깔에 굽는다(shade). 각진 다면체로 보이지 않는다."""
        rng = random.Random(self.rng.random() if seed is None else seed)
        dirs = []
        for i in range(lobes):                                   # 위쪽으로 치우친 고른 방향들
            z = 1 - (i + 0.5) / lobes * 1.4
            r = math.sqrt(max(0.0, 1 - z * z))
            a = i * 2.39996 + rng.uniform(-0.3, 0.3)
            dirs.append((Vector((math.cos(a) * r, math.sin(a) * r, z)).normalized(), rng.uniform(0.7, 1.0)))
        bm = bmesh.new()
        bmesh.ops.create_icosphere(bm, subdivisions=subdiv, radius=1.0)
        kl = bm.verts.layers.float.new('gd_k')
        for v in bm.verts:
            n = v.co.normalized()
            b = sum(w * max(0.0, n.dot(d)) ** 6 for d, w in dirs)       # 덩이: 너무 좁으면 성긴 그물에서 모가 선다
            v.co = n * radius * (0.85 + bulge * 0.8 * min(b, 1.0))
            v[kl] = min(b, 1.0) ** 0.6                              # 0 은 덩이 사이 오목한 곳, 1 은 덩이 꼭대기
        bmesh.ops.scale(bm, vec=Vector(scale), verts=bm.verts[:])
        bm_ = self.add(bm, color, mat=_mat(loc, (0, 0, 0)), shade=shade, **kw)
        self.parts[-1]['dark'] = dark or mix(color, '#24404A', 0.45)     # 오목한 곳의 빛깔(짙고 푸른 쪽)
        return bm_

    def tube(self, pts, radii, sides=7, flat=1.0, tip=True, color='#888888', twist=0.0, **kw):
        """점들을 따라 가늘어지는 관(가지, 풀잎, 갈대 줄기). radii 는 점마다의 반지름. flat 이 1 보다 작으면 납작해진다(풀잎)."""
        pts = [Vector(p) for p in pts]
        bm = bmesh.new()
        rings, prev_n = [], None
        for i, p in enumerate(pts):
            t = (pts[min(i + 1, len(pts) - 1)] - pts[max(i - 1, 0)]).normalized()
            if prev_n is None:
                up = Vector((0, 0, 1)) if abs(t.z) < 0.9 else Vector((1, 0, 0))
                n = t.cross(up).normalized()
            else:
                n = (prev_n - t * prev_n.dot(t)).normalized()
            prev_n = n
            b = t.cross(n).normalized()
            r = radii[i] if isinstance(radii, (list, tuple)) else radii
            ring = []
            for k in range(sides):
                a = k / sides * math.tau + twist * i
                ring.append(bm.verts.new(p + n * math.cos(a) * r + b * math.sin(a) * r * flat))
            rings.append(ring)
        for i in range(len(rings) - 1):
            for k in range(sides):
                a, b2 = rings[i][k], rings[i][(k + 1) % sides]
                c, d = rings[i + 1][(k + 1) % sides], rings[i + 1][k]
                bm.faces.new((a, b2, c, d))
        bm.faces.new(list(reversed(rings[0])))
        if tip:      # 끝을 둥글게 모은다
            t = (pts[-1] - pts[-2]).normalized()
            r = radii[-1] if isinstance(radii, (list, tuple)) else radii
            cv = bm.verts.new(pts[-1] + t * r * 0.9)
            for k in range(sides):
                bm.faces.new((rings[-1][k], rings[-1][(k + 1) % sides], cv))
        else:
            bm.faces.new(rings[-1])
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
        return self.add(bm, color, **kw)

    def prism(self, pts, depth, loc=(0, 0, 0), rot=(0, 0, 0), bevel=0.02, color='#888888', **kw):
        """옆모습 다각형(pts: (y, z) 점들, 반시계)을 x 방향으로 depth 만큼 밀어낸 덩이(박공 벽, 쐐기). loc 은 가운데."""
        bm = bmesh.new()
        a = [bm.verts.new((-depth / 2, y, z)) for y, z in pts]
        b = [bm.verts.new((depth / 2, y, z)) for y, z in pts]
        n = len(pts)
        bm.faces.new(list(reversed(a)))
        bm.faces.new(b)
        for i in range(n):
            bm.faces.new((a[i], a[(i + 1) % n], b[(i + 1) % n], b[i]))
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
        if bevel > 0:
            bmesh.ops.bevel(bm, geom=bm.verts[:] + bm.edges[:], offset=bevel, offset_type='OFFSET', segments=1, profile=0.5, affect='EDGES', clamp_overlap=True)
        return self.add(bm, color, mat=_mat(loc, rot), **kw)

    def lathe(self, profile, sides=12, loc=(0, 0, 0), rot=(0, 0, 0), color='#888888', wave=None, **kw):
        """옆모습(반지름, 높이)을 돌려 만든 덩이(낟가리, 애자, 새 몸통).
        wave=(높이, 물결 수, 어긋남): 둘레를 따라 높이를 물결치게 한다(소나무 가지 끝, 흘러내린 눈)."""
        bm = bmesh.new()
        rings, rmax = [], max(r for r, z in profile)
        for (r, z) in profile:
            if r <= 1e-5:
                rings.append([bm.verts.new((0, 0, z))])
            else:
                ring = []
                for k in range(sides):
                    a = k / sides * math.tau
                    dz = wave[0] * math.sin(wave[1] * a + wave[2]) * (r / rmax) ** 2 if wave else 0
                    ring.append(bm.verts.new((math.cos(a) * r, math.sin(a) * r, z + dz)))
                rings.append(ring)
        for i in range(len(rings) - 1):
            A, B = rings[i], rings[i + 1]
            if len(A) == 1 and len(B) == 1:
                continue
            for k in range(sides):
                if len(A) == 1:
                    bm.faces.new((A[0], B[k], B[(k + 1) % sides]))
                elif len(B) == 1:
                    bm.faces.new((A[k], A[(k + 1) % sides], B[0]))
                else:
                    bm.faces.new((A[k], A[(k + 1) % sides], B[(k + 1) % sides], B[k]))
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
        return self.add(bm, color, mat=_mat(loc, rot), **kw)

    def pine_bough(self, origin, yaw, length, width, thickness=0.22, droop=0.24, tip_lift=0.06,
                   color='#4D6E5B', color_tip='#64866A', color_dark='#2A4038', rng=None, **kw):
        """소나무 가지 하나의 들쭉날쭉한 바늘잎 뭉치(bough).
        가지 축을 따라 뻗으며 좌우로 뾰족한 잎 갈래가 어긋나고, 등줄기는 봉긋하며 아랫면은 짙은 그늘을 굽는다.
        반환값은 가지 윗면 중심선 점 목록(눈을 얹는 기준)."""
        r = rng or self.rng
        o = Vector(origin)
        fwd = Vector((math.cos(yaw), math.sin(yaw), 0.0))
        side = Vector((-math.sin(yaw), math.cos(yaw), 0.0))
        up = Vector((0.0, 0.0, 1.0))

        def spine(t):
            # 가지가 바깥으로 뻗으며 자연스레 처졌다가 끝이 살짝 들림
            z = -droop * (t ** 1.35) + tip_lift * (t ** 3.0)
            return o + fwd * (length * t) + up * z

        bm = bmesh.new()
        kl = bm.verts.layers.float.new('gd_k')

        # 5개 단면(뿌리~끝)으로 들쭉날쭉한 별/깃털형 바늘잎 뭉치 구성
        # 각 중간 단면은 등(top), 좌-위/우-위, 좌-끝/우-끝(뾰족한 잎 갈래), 아래(bot) 6점
        ts = [0.06, 0.30, 0.56, 0.80, 1.0]
        ws = [0.28, 0.88, 1.0, 0.68, 0.0]
        hs = [0.55, 0.95, 1.0, 0.65, 0.0]
        rings = []
        top_pts = []

        # 뿌리 끝 점
        p0 = spine(0.0)
        v_root = bm.verts.new(p0 + up * (thickness * 0.1))
        v_root[kl] = 0.08
        top_pts.append(p0 + up * (thickness * 0.25))

        for i in range(4):
            t = ts[i]
            c = spine(t)
            w = width * ws[i] * r.uniform(0.88, 1.14)
            th = thickness * hs[i] * r.uniform(0.88, 1.12)
            # 좌우 갈래를 앞뒤·위아래로 살짝 어긋나게 해 톱니/바늘잎 뭉치 윤곽 형성
            jl = r.uniform(-0.07, 0.09) * length
            jr = r.uniform(-0.07, 0.09) * length
            zl = r.uniform(-0.05, 0.04) * th
            zr = r.uniform(-0.05, 0.04) * th
            # 6점 고리(시계/반시계 일관): 등, 우상, 우끝, 아래, 좌끝, 좌상
            pts_k = [
                (c + up * (th * 0.68), 0.78 + 0.12 * t),
                (c + side * (w * 0.52) + fwd * (jr * 0.5) + up * (th * 0.36 + zr), 0.72 + 0.14 * t),
                (c + side * (w * 1.05) + fwd * jr + up * (-th * 0.06 + zr), 0.92),
                (c - up * (th * 0.42), 0.05),
                (c - side * (w * 1.05) + fwd * jl + up * (-th * 0.06 + zl), 0.92),
                (c - side * (w * 0.52) + fwd * (jl * 0.5) + up * (th * 0.36 + zl), 0.72 + 0.14 * t),
            ]
            ring = []
            for pt, kv in pts_k:
                v = bm.verts.new(pt)
                v[kl] = kv
                ring.append(v)
            rings.append(ring)
            top_pts.append(c + up * (th * 0.68))

        # 앞끝 뾰족한 솔잎 끝
        p_tip = spine(1.0) + up * r.uniform(-0.03, 0.05)
        v_tip = bm.verts.new(p_tip)
        v_tip[kl] = 1.0
        top_pts.append(p_tip)

        n = 6
        for k in range(n):
            bm.faces.new((v_root, rings[0][(k + 1) % n], rings[0][k]))
        for i in range(len(rings) - 1):
            A, B = rings[i], rings[i + 1]
            for k in range(n):
                bm.faces.new((A[k], A[(k + 1) % n], B[(k + 1) % n], B[k]))
        for k in range(n):
            bm.faces.new((rings[-1][k], rings[-1][(k + 1) % n], v_tip))

        # 옆으로 삐죽 뻗는 보조 바늘잎 갈래 둘(들쭉날쭉한 침엽수 실루엣의 핵심)
        for sgn, t_at, ang_off, l_k in ((-1, 0.36, 0.58, 0.52), (1, 0.48, -0.55, 0.48)):
            if length < 0.42:
                continue
            sc = spine(t_at) + side * (sgn * width * 0.25)
            sa = yaw + ang_off + r.uniform(-0.14, 0.14)
            sf = Vector((math.cos(sa), math.sin(sa), 0.0))
            ss = Vector((-math.sin(sa), math.cos(sa), 0.0))
            sl = length * l_k * r.uniform(0.85, 1.15)
            sw = width * 0.36 * r.uniform(0.85, 1.15)
            sth = thickness * 0.55
            va = bm.verts.new(sc)
            va[kl] = 0.25
            mid = sc + sf * (sl * 0.52) - up * (droop * 0.25)
            mring = []
            for pt, kv in (
                (mid + up * (sth * 0.58), 0.80),
                (mid + ss * sw - up * (sth * 0.05), 0.94),
                (mid - up * (sth * 0.35), 0.10),
                (mid - ss * sw - up * (sth * 0.05), 0.94),
            ):
                vv = bm.verts.new(pt)
                vv[kl] = kv
                mring.append(vv)
            vb = bm.verts.new(sc + sf * sl - up * (droop * 0.42 - tip_lift * 0.4))
            vb[kl] = 1.0
            for k in range(4):
                bm.faces.new((va, mring[(k + 1) % 4], mring[k]))
                bm.faces.new((mring[k], mring[(k + 1) % 4], vb))

        bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
        bm_ = self.add(bm, color, color2=color_tip, shade=0.35, grad=0.08, **kw)
        self.parts[-1]['dark'] = hexrgb(color_dark) if isinstance(color_dark, str) else color_dark
        return top_pts

    def snow_cushion(self, pts, width, thickness=0.11, color='#F2EDE4', shade_col='#C3BBD5', rng=None, **kw):
        """가지 등(pts)을 따라 포슬포슬 얹힌 불규칙한 눈 패치. 바늘잎 끝보다 좁게 얹어 잎이 사방으로 드러나게 한다."""
        r = rng or self.rng
        pts = [Vector(p) for p in pts]
        if len(pts) < 3:
            return None
        bm = bmesh.new()
        kl = bm.verts.layers.float.new('gd_k')
        up = Vector((0.0, 0.0, 1.0))

        fwd = (pts[-1] - pts[0])
        fwd.z = 0.0
        if fwd.length < 1e-4:
            fwd = Vector((1.0, 0.0, 0.0))
        else:
            fwd.normalize()
        side = Vector((-fwd.y, fwd.x, 0.0))

        # 앞뒤 끝점 + 중간 3개 단면(4각 둥근 쿠션)
        p_start = pts[0] + fwd * 0.04 + up * (thickness * 0.15)
        p_end = pts[-1] - fwd * 0.04 + up * (thickness * 0.08)
        v_s = bm.verts.new(p_start)
        v_s[kl] = 0.65
        v_e = bm.verts.new(p_end)
        v_e[kl] = 0.70

        mids = pts[1:-1]
        rings = []
        nm = len(mids)
        for i, p in enumerate(mids):
            u = (i + 1) / (nm + 1)
            arch = math.sin(u * math.pi) ** 0.7
            w = width * arch * r.uniform(0.82, 1.15)
            th = thickness * arch * r.uniform(0.85, 1.18)
            off_s = r.uniform(-0.12, 0.12) * width
            c = p + side * off_s
            # 등, 우, 바닥(잎 속에 살짝 파묻힘), 좌
            ring = []
            for pt, kv in (
                (c + up * (th * 0.95), 1.0),
                (c + side * w + up * (th * 0.15 + r.uniform(-0.02, 0.02)), 0.72),
                (c - up * (th * 0.45), 0.20),
                (c - side * w + up * (th * 0.15 + r.uniform(-0.02, 0.02)), 0.72),
            ):
                v = bm.verts.new(pt)
                v[kl] = kv
                ring.append(v)
            rings.append(ring)

        for k in range(4):
            bm.faces.new((v_s, rings[0][(k + 1) % 4], rings[0][k]))
        for i in range(len(rings) - 1):
            A, B = rings[i], rings[i + 1]
            for k in range(4):
                bm.faces.new((A[k], A[(k + 1) % 4], B[(k + 1) % 4], B[k]))
        for k in range(4):
            bm.faces.new((rings[-1][k], rings[-1][(k + 1) % 4], v_e))

        bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
        bm_ = self.add(bm, color, ao=False, grad=0.03, shade=0.14, **kw)
        self.parts[-1]['dark'] = mix(color, shade_col, 0.45)
        return bm_

    def star_tier(self, z_top, h, r_outer, r_inner, points=6, droop=0.18, rot_z=0.0, loc=(0, 0, 0),
                  color='#4D6E5B', color_dark='#2A4038', rng=None, **kw):
        """먼 소나무(pine_far)용 들쭉날쭉한 별 모양 처진 가지 층. 원뿔 대신 가지 끝과 골짜기가 교대한다."""
        r = rng or self.rng
        bm = bmesh.new()
        kl = bm.verts.layers.float.new('gd_k')
        v_top = bm.verts.new((0.0, 0.0, z_top))
        v_top[kl] = 0.85
        v_bot = bm.verts.new((0.0, 0.0, z_top - h * 0.78))
        v_bot[kl] = 0.05
        n = points * 2
        ring = []
        for k in range(n):
            a = rot_z + k / n * math.tau
            is_tip = (k % 2 == 0)
            rad = (r_outer * r.uniform(0.84, 1.14)) if is_tip else (r_inner * r.uniform(0.85, 1.10))
            dz = (-h - droop * r.uniform(0.7, 1.25)) if is_tip else (-h * 0.76)
            v = bm.verts.new((math.cos(a) * rad, math.sin(a) * rad, z_top + dz))
            v[kl] = 0.95 if is_tip else 0.30
            ring.append(v)
        for k in range(n):
            bm.faces.new((v_top, ring[k], ring[(k + 1) % n]))
            bm.faces.new((ring[(k + 1) % n], ring[k], v_bot))
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
        bm_ = self.add(bm, color, mat=_mat(loc, (0, 0, 0)), grad=0.12, shade=0.25, **kw)
        self.parts[-1]['dark'] = hexrgb(color_dark) if isinstance(color_dark, str) else color_dark
        return bm_

    def _needle_tuft_bm(self, bm, kl, origin, fwd, side, up, length, width, thickness, droop,
                        k_root=0.18, k_mid=0.72, k_tip=0.98):
        """하나의 뾰족한 침엽수 바늘잎 다발(8 세모)을 기존 bmesh 에 더한다. Decimate 없이 깨끗하고 뾰족한 실루엣을 유지한다."""
        p0 = origin
        p1 = origin + fwd * (length * 0.46) - up * (droop * 0.34)
        p2 = origin + fwd * length - up * droop

        v0 = bm.verts.new(p0)
        v0[kl] = k_root
        v2 = bm.verts.new(p2)
        v2[kl] = k_tip

        # 중간 4점(등, 우끝, 아래, 좌끝) -> 가볍고 선명한 침엽수 바늘 뭉치
        r1 = []
        for pt, kv in (
            (p1 + up * (thickness * 0.62), k_mid),
            (p1 + side * width - up * (thickness * 0.06), k_tip * 0.94),
            (p1 - up * (thickness * 0.34), 0.06),
            (p1 - side * width - up * (thickness * 0.06), k_tip * 0.94),
        ):
            v = bm.verts.new(pt)
            v[kl] = kv
            r1.append(v)

        for k in range(4):
            bm.faces.new((v0, r1[(k + 1) % 4], r1[k]))
            bm.faces.new((r1[k], r1[(k + 1) % 4], v2))

    def pine_spray(self, origin, yaw, length, width, thickness=0.22, droop=0.26, tip_lift=0.06,
                   snow=0.0, color='#4D6E5B', color_tip='#64866A', color_dark='#2A4038',
                   snow_color='#F2EDE4', snow_shade='#C3BBD5', rng=None, **kw):
        """소나무 가지 하나의 복합 바늘잎 뭉치(spray): 여러 개의 뾰족한 침엽수 잎 다발이 부채꼴·층으로 얽히고,
        snow > 0 이면 각 다발의 윗면에 얇고 들쭉날쭉한 눈 조각을 소복이 얹는다."""
        r = rng or self.rng
        o = Vector(origin)
        fwd = Vector((math.cos(yaw), math.sin(yaw), 0.0))
        up = Vector((0.0, 0.0, 1.0))

        def spine(t):
            z = -droop * (t ** 1.35) + tip_lift * (t ** 2.8)
            return o + fwd * (length * t) + up * z

        bm = bmesh.new()
        kl = bm.verts.layers.float.new('gd_k')

        # 5개의 어긋난 바늘잎 다발(앞 중심 + 좌우 안쪽/바깥쪽 깃털 갈래)
        # (축 위치 t, 각도 어긋남, 길이 배율, 폭 배율, 두께 배율, 위 어긋남)
        if length >= 0.65:
            specs = [
                (0.05,  0.00, 0.62, 0.54, 0.92,  0.02),
                (0.16,  0.62, 0.56, 0.44, 0.78, -0.02),
                (0.24, -0.60, 0.54, 0.44, 0.78, -0.02),
                (0.46,  0.42, 0.52, 0.40, 0.72,  0.01),
                (0.52, -0.44, 0.50, 0.40, 0.72,  0.01),
                (0.48,  0.02, 0.56, 0.42, 0.76,  0.03),
            ]
        elif length >= 0.35:
            specs = [
                (0.05,  0.00, 0.68, 0.55, 0.90,  0.02),
                (0.22,  0.56, 0.56, 0.44, 0.76, -0.01),
                (0.28, -0.54, 0.56, 0.44, 0.76, -0.01),
                (0.48,  0.00, 0.56, 0.44, 0.72,  0.02),
            ]
        else:
            specs = [
                (0.00,  0.00, 1.00, 0.62, 0.90,  0.00),
                (0.18,  0.55, 0.72, 0.46, 0.72, -0.01),
                (0.18, -0.55, 0.72, 0.46, 0.72, -0.01),
            ]

        snow_anchors = []
        for idx, (t0, a_off, lk, wk, thk, z_off) in enumerate(specs):
            sa = yaw + a_off + r.uniform(-0.14, 0.14)
            sf = Vector((math.cos(sa), math.sin(sa), 0.0))
            ss = Vector((-math.sin(sa), math.cos(sa), 0.0))
            orig = spine(t0) + up * (z_off + r.uniform(-0.02, 0.02))
            tl = length * lk * r.uniform(0.86, 1.14)
            tw = width * wk * r.uniform(0.84, 1.16)
            tth = thickness * thk * r.uniform(0.86, 1.14)
            tdr = droop * (0.38 + 0.25 * lk) * r.uniform(0.80, 1.25)
            # 안쪽 다발은 더 어둡고 바깥 끝 다발은 더 밝게(입체감)
            kr = 0.08 + 0.15 * t0
            km = 0.55 + 0.28 * t0
            kt = 0.85 + 0.15 * t0
            self._needle_tuft_bm(bm, kl, orig, sf, ss, up, tl, tw, tth, tdr, k_root=kr, k_mid=km, k_tip=kt)
            if snow > 0.0 and (idx in (0, 3, 4, 5) or (len(specs) <= 4 and idx in (0, 3))):
                snow_anchors.append((orig, sf, ss, tl, tw, tth, tdr))

        bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
        bm_ = self.add(bm, color, color2=color_tip, shade=0.38, grad=0.06, **kw)
        self.parts[-1]['dark'] = hexrgb(color_dark) if isinstance(color_dark, str) else color_dark

        # 잎 다발 윗면에 얇고 불규칙하게 내려앉은 포슬한 눈(초록 바늘잎 끝은 사방으로 삐죽 드러남)
        if snow > 0.0 and snow_anchors:
            sbm = bmesh.new()
            skl = sbm.verts.layers.float.new('gd_k')
            added = 0
            for (orig, sf, ss, tl, tw, tth, tdr) in snow_anchors:
                if r.random() > snow:
                    continue
                so = orig + sf * (tl * 0.08) + up * (tth * 0.46)
                sl = tl * r.uniform(0.56, 0.72)
                sw = tw * r.uniform(0.54, 0.72)
                sth = (0.065 + 0.045 * snow) * r.uniform(0.82, 1.18)
                sdr = tdr * 0.62
                self._needle_tuft_bm(sbm, skl, so, sf, ss, up, sl, sw, sth, sdr, k_root=0.72, k_mid=0.95, k_tip=0.82)
                added += 1
            if added > 0:
                bmesh.ops.recalc_face_normals(sbm, faces=sbm.faces[:])
                s_part = self.add(sbm, snow_color, ao=False, grad=0.02, shade=0.14)
                self.parts[-1]['dark'] = mix(snow_color, snow_shade, 0.42)
            else:
                sbm.free()
        return bm_

    def plank(self, size, loc=(0, 0, 0), rot=(0, 0, 0), bevel=0.008, seg=1, color='#9C7759', color2=None, warp=0.0, **kw):
        """날렵한 모서리의 목재 판자·각재. 기존 box 의 큰 모따기 대신 또렷한 나무 각을 살린다."""
        bm = bmesh.new()
        bmesh.ops.create_cube(bm, size=1.0)
        bmesh.ops.scale(bm, vec=Vector(size), verts=bm.verts[:])
        bmesh.ops.translate(bm, vec=Vector((0, 0, size[2] / 2)), verts=bm.verts[:])
        if warp > 0.0:
            for v in bm.verts:
                v.co.x += self.rng.uniform(-warp, warp)
                v.co.y += self.rng.uniform(-warp, warp)
                v.co.z += self.rng.uniform(-warp * 0.5, warp * 0.5)
        if bevel > 0.0:
            b = min(bevel, min(size) * 0.35)
            bmesh.ops.bevel(bm, geom=bm.verts[:] + bm.edges[:], offset=b, offset_type='OFFSET', segments=seg, profile=0.5, affect='EDGES', clamp_overlap=True)
        return self.add(bm, color, color2=color2, mat=_mat(loc, rot), **kw)

    def ribbed_lathe(self, profile, sides=16, loc=(0, 0, 0), rot=(0, 0, 0), color='#D7B36D', dark='#87673B',
                     ridges=8, ridge_amp=0.045, jitter=0.015, twist=0.0, shade=0.22, rng=None, **kw):
        """세로 골과 결이 살아있는 돌림체(볏짚 낟가리, 볏단). 오목한 골은 dark 빛깔로 깊게 그늘을 굽는다."""
        r_rng = rng or self.rng
        bm = bmesh.new()
        kl = bm.verts.layers.float.new('gd_k')
        rings = []
        rmax = max(r for r, z in profile) or 1.0
        zmin = min(z for r, z in profile)
        zmax = max(z for r, z in profile)
        zh = max(zmax - zmin, 1e-4)
        phase = r_rng.uniform(0.0, math.tau)
        for ri, (rad, z) in enumerate(profile):
            if rad <= 1e-5:
                v = bm.verts.new((0.0, 0.0, z))
                v[kl] = 0.72
                rings.append([v])
            else:
                u = (z - zmin) / zh
                ring = []
                for k in range(sides):
                    a = k / sides * math.tau
                    # 두 주파수 세로 골을 섞어 자연스러운 짚 다발 결 형성
                    g1 = math.sin(ridges * a + phase + twist * u)
                    g2 = 0.5 * math.sin((ridges * 2 - 1) * a + phase * 1.7 - twist * u * 0.6)
                    g = (g1 + g2) / 1.5
                    rr = rad * (1.0 + ridge_amp * g + r_rng.uniform(-jitter, jitter))
                    dz = r_rng.uniform(-jitter, jitter) * rad * 0.65
                    v = bm.verts.new((math.cos(a) * rr, math.sin(a) * rr, z + dz))
                    v[kl] = max(0.10, min(1.0, 0.58 + 0.42 * g))
                    ring.append(v)
                rings.append(ring)
        for i in range(len(rings) - 1):
            A, B = rings[i], rings[i + 1]
            if len(A) == 1 and len(B) == 1:
                continue
            for k in range(sides):
                if len(A) == 1:
                    bm.faces.new((A[0], B[k], B[(k + 1) % sides]))
                elif len(B) == 1:
                    bm.faces.new((A[k], A[(k + 1) % sides], B[0]))
                else:
                    bm.faces.new((A[k], A[(k + 1) % sides], B[(k + 1) % sides], B[k]))
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
        bm_ = self.add(bm, color, mat=_mat(loc, rot), shade=shade, **kw)
        if dark is not None:
            self.parts[-1]['dark'] = hexrgb(dark) if isinstance(dark, str) else dark
        return bm_

    def frayed_ring(self, z, r_base, count=12, length=(0.10, 0.22), width=0.045, droop=0.10, lift=0.0,
                    loc=(0, 0, 0), rot=(0, 0, 0), color='#D7B36D', color2='#E5C986', dark='#87673B', rng=None, **kw):
        """둘레를 따라 삐죽삐죽 뻗는 납작한 짚다발 끝 고리(세모 4개/가닥). 낟가리 층과 볏단 끝 윤곽을 자연스레 깬다."""
        r_rng = rng or self.rng
        bm = bmesh.new()
        kl = bm.verts.layers.float.new('gd_k')
        up = Vector((0.0, 0.0, 1.0))
        for i in range(count):
            a = (i / count) * math.tau + r_rng.uniform(-0.22, 0.22)
            fwd = Vector((math.cos(a), math.sin(a), 0.0))
            side = Vector((-math.sin(a), math.cos(a), 0.0))
            L = r_rng.uniform(length[0], length[1])
            W = width * r_rng.uniform(0.72, 1.32)
            dz = r_rng.uniform(-0.03, 0.03)
            p0 = fwd * (r_base * r_rng.uniform(0.92, 1.02)) + up * (z + dz)
            p_mid = p0 + fwd * (L * 0.52) + up * (lift * 0.6 - droop * 0.35)
            p_tip = p0 + fwd * L + up * (lift - droop)
            th = W * 0.28
            v0 = bm.verts.new(p0)
            v0[kl] = 0.22
            v_l = bm.verts.new(p_mid - side * W * 0.5)
            v_l[kl] = 0.85
            v_r = bm.verts.new(p_mid + side * W * 0.5)
            v_r[kl] = 0.85
            v_t = bm.verts.new(p_mid + up * th)
            v_t[kl] = 0.96
            v_tip = bm.verts.new(p_tip)
            v_tip[kl] = 1.0
            bm.faces.new((v0, v_r, v_t))
            bm.faces.new((v0, v_t, v_l))
            bm.faces.new((v_r, v_tip, v_t))
            bm.faces.new((v_t, v_tip, v_l))
            bm.faces.new((v0, v_l, v_r))
            bm.faces.new((v_l, v_tip, v_r))
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
        bm_ = self.add(bm, color, color2=color2, mat=_mat(loc, rot), shade=0.22, **kw)
        if dark is not None:
            self.parts[-1]['dark'] = hexrgb(dark) if isinstance(dark, str) else dark
        return bm_

    def rope_band(self, z, radius, thickness=0.024, sides=16, twists=10, sag=0.018, loc=(0, 0, 0), rot=(0, 0, 0),
                  color='#8C6C42', dark='#5C4426', knot=False, rng=None, **kw):
        """꼬인 새끼줄 띠. 둘레를 따라 굵기가 살짝 꼬이고 처짐을 주며, knot=True 이면 매듭 끝 두 가닥을 더한다."""
        r_rng = rng or self.rng
        bm = bmesh.new()
        kl = bm.verts.layers.float.new('gd_k')
        csides = 5
        rings = []
        ph = r_rng.uniform(0.0, math.tau)
        for i in range(sides):
            a = i / sides * math.tau
            ca, sa = math.cos(a), math.sin(a)
            tw = math.sin(a * twists + ph)
            rr = radius + thickness * 0.14 * tw
            zz = z + sag * math.sin(a * 2.0 + ph)
            c = Vector((ca * rr, sa * rr, zz))
            rad_v = Vector((ca, sa, 0.0))
            up_v = Vector((0.0, 0.0, 1.0))
            th = thickness * (1.0 + 0.18 * tw)
            ring = []
            for k in range(csides):
                b = k / csides * math.tau + a * 2.0
                pt = c + rad_v * (math.cos(b) * th) + up_v * (math.sin(b) * th * 1.15)
                v = bm.verts.new(pt)
                v[kl] = 0.45 + 0.50 * (0.5 + 0.5 * math.sin(b + tw))
                ring.append(v)
            rings.append(ring)
        for i in range(sides):
            A, B = rings[i], rings[(i + 1) % sides]
            for k in range(csides):
                bm.faces.new((A[k], A[(k + 1) % csides], B[(k + 1) % csides], B[k]))
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
        bm_ = self.add(bm, color, mat=_mat(loc, rot), grad=0.04, shade=0.22, **kw)
        self.parts[-1]['dark'] = hexrgb(dark) if isinstance(dark, str) else dark
        if knot:
            ka = ph
            ko = Vector((math.cos(ka) * (radius + thickness * 0.7), math.sin(ka) * (radius + thickness * 0.7), z))
            out_d = Vector((math.cos(ka), math.sin(ka), 0.0))
            side_d = Vector((-math.sin(ka), math.cos(ka), 0.0))
            for sgn in (-1, 1):
                p1 = ko + out_d * (thickness * 1.4) + side_d * (sgn * thickness * 1.6) - Vector((0, 0, thickness * 1.8))
                p2 = p1 + out_d * (thickness * 1.0) + side_d * (sgn * thickness * 1.2) - Vector((0, 0, thickness * 2.8))
                self.tube([ko, p1, p2], [thickness * 0.75, thickness * 0.52, thickness * 0.24], sides=4, tip=True,
                          mat=_mat(loc, rot), color=color, grad=0.05)
        return bm_

    def faceted_rock(self, radius, loc=(0, 0, 0), scale=(1, 1, 1), rot=(0, 0, 0), subdiv=2, planes=9,
                     wobble=0.14, flat_bottom=None, color='#9B939C', dark='#5C5563', color2=None, seed=None, **kw):
        """각진 자연석 바위. 평면 절단과 거친 능선으로 점토 공 대신 깎인 화강암·현무암 질감을 낸다."""
        r_rng = random.Random(self.rng.random() if seed is None else seed)
        bm = bmesh.new()
        bmesh.ops.create_icosphere(bm, subdivisions=subdiv, radius=radius)
        kl = bm.verts.layers.float.new('gd_k')
        cuts = []
        for _ in range(planes):
            d = Vector((r_rng.uniform(-1, 1), r_rng.uniform(-1, 1), r_rng.uniform(-0.7, 1.0))).normalized()
            dist = radius * r_rng.uniform(0.56, 0.88)
            cuts.append((d, dist))
        s = r_rng.random() * 100.0
        for v in bm.verts:
            co = v.co.copy()
            n = co.normalized()
            # 암석 노이즈
            n1 = noise.noise(n * 1.8 + Vector((s, s * 0.6, s * 0.3)))
            co *= (1.0 + wobble * n1)
            # 평면 절단으로 각진 면 형성
            cut_depth = 0.0
            for d, dist in cuts:
                over = co.dot(d) - dist
                if over > 0.0:
                    co -= d * (over * 0.86)
                    cut_depth = max(cut_depth, over / radius)
            v.co = co
            # 윗면과 모서리는 밝고, 눌린 면과 아랫면은 어둡게
            v[kl] = max(0.12, min(1.0, 0.62 + 0.25 * n.z - 0.30 * cut_depth + 0.16 * n1))
        bmesh.ops.scale(bm, vec=Vector(scale), verts=bm.verts[:])
        if flat_bottom is not None:
            for v in bm.verts:
                if v.co.z < flat_bottom:
                    v.co.z = flat_bottom + (v.co.z - flat_bottom) * 0.12
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
        bm_ = self.add(bm, color, color2=color2, smooth_shade=False, mat=_mat(loc, rot), shade=0.20, **kw)
        if dark is not None:
            self.parts[-1]['dark'] = hexrgb(dark) if isinstance(dark, str) else dark
        return bm_

    def snow_drift(self, size, loc=(0, 0, 0), rot=(0, 0, 0), seg_x=6, seg_y=4, wobble=0.025,
                   color='#F2EDE4', shade_col='#C3BBD5', rng=None, **kw):
        """지붕·가로대·돌담 위에 자연스럽게 쌓인 포슬한 눈 이불. 가장자리가 얇게 녹아내리고 울퉁불퉁하다."""
        r_rng = rng or self.rng
        wx, wy, hz = size
        bm = bmesh.new()
        kl = bm.verts.layers.float.new('gd_k')
        top_grid, bot_grid = [], []
        ph = r_rng.uniform(0.0, 50.0)
        for iy in range(seg_y + 1):
            ty = iy / seg_y
            y0 = (ty - 0.5) * wy
            ey = math.sin(ty * math.pi)
            t_row, b_row = [], []
            for ix in range(seg_x + 1):
                tx = ix / seg_x
                x0 = (tx - 0.5) * wx
                ex = math.sin(tx * math.pi)
                edge = (ex * ey) ** 0.55
                n = noise.noise(Vector((tx * 2.8 + ph, ty * 2.8, ph * 0.3)))
                # 가장자리 윤곽도 미세하게 흔들어 직사각 판 느낌 제거
                jx = (0.0 if 0 < ix < seg_x else (n * 0.06 * wx))
                jy = (0.0 if 0 < iy < seg_y else (n * 0.08 * wy))
                zt = max(0.004, hz * (0.20 + 0.80 * edge) + wobble * n * (0.35 + 0.65 * edge))
                zb = -hz * 0.12 * edge
                vt = bm.verts.new((x0 + jx, y0 + jy, zt))
                vt[kl] = 0.65 + 0.35 * edge
                vb = bm.verts.new((x0 + jx * 0.7, y0 + jy * 0.7, zb))
                vb[kl] = 0.25
                t_row.append(vt)
                b_row.append(vb)
            top_grid.append(t_row)
            bot_grid.append(b_row)
        for iy in range(seg_y):
            for ix in range(seg_x):
                bm.faces.new((top_grid[iy][ix], top_grid[iy][ix + 1], top_grid[iy + 1][ix + 1], top_grid[iy + 1][ix]))
                bm.faces.new((bot_grid[iy][ix], bot_grid[iy + 1][ix], bot_grid[iy + 1][ix + 1], bot_grid[iy][ix + 1]))
        # 네 옆면 잇기
        for ix in range(seg_x):
            bm.faces.new((bot_grid[0][ix], bot_grid[0][ix + 1], top_grid[0][ix + 1], top_grid[0][ix]))
            bm.faces.new((top_grid[seg_y][ix], top_grid[seg_y][ix + 1], bot_grid[seg_y][ix + 1], bot_grid[seg_y][ix]))
        for iy in range(seg_y):
            bm.faces.new((top_grid[iy][0], top_grid[iy + 1][0], bot_grid[iy + 1][0], bot_grid[iy][0]))
            bm.faces.new((bot_grid[iy][seg_x], bot_grid[iy + 1][seg_x], top_grid[iy + 1][seg_x], top_grid[iy][seg_x]))
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
        bm_ = self.add(bm, color, mat=_mat(loc, rot), ao=False, grad=0.02, shade=0.14, **kw)
        self.parts[-1]['dark'] = mix(color, shade_col, 0.42)
        return bm_

    def _leaf_tuft_bm(self, bm, kl, center, radius, scale, rot_m, k_base=0.22, k_tip=0.96, rng=None):
        """하나의 풍성하고 울퉁불퉁한 활엽수·꽃 잎 뭉치(2단 5각 잎 다발, 세모 20개)를 기존 bmesh 에 더한다."""
        r = rng or self.rng
        c = Vector(center)
        sx, sy, sz = scale
        n = 5
        ph = r.uniform(0.0, math.tau)
        vt = bm.verts.new(c + rot_m @ Vector((0.0, 0.0, radius * sz * r.uniform(0.82, 1.02))))
        vt[kl] = min(1.0, k_tip)
        vb = bm.verts.new(c + rot_m @ Vector((0.0, 0.0, -radius * sz * r.uniform(0.55, 0.72))))
        vb[kl] = max(0.05, k_base * 0.55)
        upper, lower = [], []
        for k in range(n):
            a = ph + k / n * math.tau + r.uniform(-0.16, 0.16)
            lobe = (1.14 if k % 2 == 0 else 0.84) * r.uniform(0.90, 1.10)
            ru = radius * 0.74 * lobe
            rl = radius * 1.02 * lobe
            zu = radius * sz * r.uniform(0.32, 0.48)
            zl = radius * sz * r.uniform(-0.18, 0.02)
            vu = bm.verts.new(c + rot_m @ Vector((math.cos(a) * ru * sx, math.sin(a) * ru * sy, zu)))
            vl = bm.verts.new(c + rot_m @ Vector((math.cos(a + 0.18) * rl * sx, math.sin(a + 0.18) * rl * sy, zl)))
            vu[kl] = min(1.0, k_tip if k % 2 == 0 else (k_base + k_tip) * 0.65)
            vl[kl] = max(0.08, (k_base * 0.7 + k_tip * 0.3) if k % 2 == 0 else k_base * 0.85)
            upper.append(vu)
            lower.append(vl)
        for k in range(n):
            kn = (k + 1) % n
            bm.faces.new((vt, upper[k], upper[kn]))
            bm.faces.new((upper[k], lower[k], lower[kn], upper[kn]))
            bm.faces.new((lower[kn], lower[k], vb))

    def leaf_cluster(self, center, radius, scale=(1.0, 1.0, 0.75), tufts=7, tuft_r=0.56,
                     color='#4F8A4A', color_tip='#86B45C', color_dark='#204230',
                     flat_shade=True, rng=None, **kw):
        """활엽수·꽃나무·덤불용 풍성하고 들쭉날쭉한 잎 뭉치(cluster). 매끈한 공 대신 여러 잎 다발을 겹쳐 틈과 굴곡을 살린다."""
        r = rng or self.rng
        c = Vector(center)
        sx, sy, sz = scale
        bm = bmesh.new()
        kl = bm.verts.layers.float.new('gd_k')
        rm0 = Euler((r.uniform(-0.22, 0.22), r.uniform(-0.22, 0.22), r.uniform(0, math.tau)), 'XYZ').to_matrix()
        self._leaf_tuft_bm(bm, kl, c + Vector((0, 0, radius * sz * 0.04)), radius * tuft_r * 1.18,
                           (sx * 0.98, sy * 0.98, sz * 0.95), rm0, k_base=0.14, k_tip=0.76, rng=r)
        base_a = r.uniform(0.0, math.tau)
        for i in range(max(1, tufts - 1)):
            u = i / max(1, tufts - 1)
            a = base_a + i * 2.39996 + r.uniform(-0.22, 0.22)
            rad_k = 0.44 + 0.30 * ((i % 2) * 0.55 + r.uniform(0.0, 0.45))
            z_k = -0.22 + 0.64 * u + r.uniform(-0.10, 0.12)
            off = Vector((math.cos(a) * radius * sx * rad_k,
                          math.sin(a) * radius * sy * rad_k,
                          radius * sz * z_k))
            tr = radius * tuft_r * r.uniform(0.82, 1.14)
            rm = Euler((r.uniform(-0.35, 0.35), r.uniform(-0.35, 0.35), a), 'XYZ').to_matrix()
            kb = 0.12 + 0.22 * max(0.0, z_k + 0.25)
            kt = 0.72 + 0.28 * max(0.0, min(1.0, z_k + 0.45))
            self._leaf_tuft_bm(bm, kl, c + off, tr, (1.12, 0.96, 0.78), rm, k_base=kb, k_tip=kt, rng=r)
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
        bm_ = self.add(bm, color, color2=color_tip, smooth_shade=not flat_shade, shade=0.34, grad=0.10, **kw)
        self.parts[-1]['dark'] = hexrgb(color_dark) if isinstance(color_dark, str) else color_dark
        return bm_

    def leaf_layer(self, origin, yaw, length, width, thickness=0.46, droop=0.06, tufts=5,
                   color='#4F8A4A', color_tip='#86B45C', color_dark='#204230',
                   flat_shade=True, rng=None, **kw):
        """가지 끝을 따라 부채꼴 층으로 풍성하게 펼쳐진 활엽수 잎 층(layer). 층과 들쭉날쭉한 윤곽을 살린다."""
        r = rng or self.rng
        o = Vector(origin)
        fwd = Vector((math.cos(yaw), math.sin(yaw), 0.0))
        side = Vector((-math.sin(yaw), math.cos(yaw), 0.0))
        up = Vector((0.0, 0.0, 1.0))
        bm = bmesh.new()
        kl = bm.verts.layers.float.new('gd_k')
        for i in range(tufts):
            t = (i + 0.25) / max(1, tufts)
            sgn = 0.0 if (i == tufts - 1 or i == 0) else (1.0 if i % 2 == 1 else -1.0)
            lat = sgn * width * (0.44 + 0.24 * math.sin(t * math.pi)) * r.uniform(0.78, 1.12)
            z_off = -droop * (t ** 1.35) + (0.16 if i == 0 else r.uniform(-0.06, 0.14)) * thickness
            pos = o + fwd * (length * t) + side * lat + up * z_off
            tr = (width * 0.56) * (1.08 - 0.28 * abs(t - 0.50)) * r.uniform(0.86, 1.14)
            rm = Euler((r.uniform(-0.28, 0.28), r.uniform(-0.28, 0.28), yaw + sgn * 0.45), 'XYZ').to_matrix()
            kb = 0.12 + 0.18 * t
            kt = 0.76 + 0.24 * t
            self._leaf_tuft_bm(bm, kl, pos, tr, (1.16, 0.98, max(0.55, thickness / max(tr, 0.05) * 0.85)), rm,
                               k_base=kb, k_tip=kt, rng=r)
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
        bm_ = self.add(bm, color, color2=color_tip, smooth_shade=not flat_shade, shade=0.34, grad=0.08, **kw)
        self.parts[-1]['dark'] = hexrgb(color_dark) if isinstance(color_dark, str) else color_dark
        return bm_

    def bush_cloud(self, radius, loc=(0, 0, 0), scale=(1, 1, 1), lobes=5, bulge=0.28, subdiv=2,
                   seed=None, color='#4F8A4A', color_tip='#86B45C', color_dark='#204230',
                   shade=0.24, dome=None, **kw):
        """덤불용 둥근 잎 구름 덩이(subdiv=2 기준 80세모). 평면 음영 다면체 대신 매끈한 구를 여러 방향으로
        부드럽게 부풀리고, 덤불 전체 덩어리 중심 쪽 돔 법선(dome)과 은은한 오목 그늘로 포근한 덩어리감을 낸다."""
        rng = random.Random(self.rng.random() if seed is None else seed)
        dirs = []
        for i in range(lobes):
            z = 0.85 - (i + 0.5) / lobes * 1.15
            r = math.sqrt(max(0.0, 1.0 - z * z))
            a = i * 2.39996 + rng.uniform(-0.28, 0.28)
            dirs.append((Vector((math.cos(a) * r, math.sin(a) * r, z)).normalized(), rng.uniform(0.76, 1.0)))
        bm = bmesh.new()
        bmesh.ops.create_icosphere(bm, subdivisions=subdiv, radius=1.0)
        kl = bm.verts.layers.float.new('gd_k')
        s_n = rng.random() * 60.0
        for v in bm.verts:
            n = v.co.normalized()
            b = sum(w * max(0.0, n.dot(d)) ** 4 for d, w in dirs)
            nd = noise.noise(n * 1.7 + Vector((s_n, s_n * 0.7, s_n * 0.4)))
            v.co = n * radius * (0.88 + bulge * 0.65 * min(b, 1.0) + 0.08 * nd)
            # 오목한 곳과 윗면의 빛깔 대비를 부드럽게 이어 면 단차를 없앰
            v[kl] = max(0.32, min(1.0, 0.48 + 0.36 * min(b, 1.0) ** 0.7 + 0.16 * max(0.0, n.z)))
        bmesh.ops.scale(bm, vec=Vector(scale), verts=bm.verts[:])
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
        bm_ = self.add(bm, color, color2=color_tip, smooth_shade=True, mat=_mat(loc, (0, 0, 0)),
                       shade=shade, dome=dome, grad=0.08, **kw)
        self.parts[-1]['dark'] = hexrgb(color_dark) if isinstance(color_dark, str) else color_dark
        return bm_

    def round_tuft(self, radius, loc=(0, 0, 0), scale=(1, 1, 1), rot=(0, 0, 0), sides=8, rings=3,
                   wobble=0.14, seed=None, color='#4F8A4A', color_tip='#86B45C', color_dark='#204230',
                   shade=0.22, dome=None, **kw):
        """가벼운 둥근 잎·꽃 덩이(sides=8, rings=3 -> 48세모 / sides=6, rings=3 -> 36세모).
        세모 예산이 빠듯한 봄 덤불의 잎과 꽃 무리에 둥근 윤곽과 부드러운 돔 법선을 준다."""
        rng = random.Random(self.rng.random() if seed is None else seed)
        bm = bmesh.new()
        kl = bm.verts.layers.float.new('gd_k')
        s_n = rng.random() * 60.0
        ph = rng.uniform(0.0, math.tau)
        sx, sy, sz = scale

        def _pt(u_dir):
            nd = noise.noise(u_dir * 1.9 + Vector((s_n, s_n * 0.6, s_n * 0.3)))
            rr = radius * (1.0 + wobble * nd)
            return Vector((u_dir.x * rr * sx, u_dir.y * rr * sy, u_dir.z * rr * sz))

        vt = bm.verts.new(_pt(Vector((0.0, 0.0, 1.0))))
        vt[kl] = 0.96
        vb = bm.verts.new(_pt(Vector((0.0, 0.0, -1.0))))
        vb[kl] = 0.32
        lat_rings = []
        for ri in range(rings):
            # 위에서 아래로 고르게 퍼지는 위도 고리
            th = (ri + 1) / (rings + 1) * math.pi
            st, ct = math.sin(th), math.cos(th)
            ring = []
            for k in range(sides):
                a = ph + (k + (0.5 if ri % 2 else 0.0)) / sides * math.tau
                u_dir = Vector((math.cos(a) * st, math.sin(a) * st, ct))
                v = bm.verts.new(_pt(u_dir))
                v[kl] = max(0.34, min(1.0, 0.62 + 0.34 * ct))
                ring.append(v)
            lat_rings.append(ring)
        for k in range(sides):
            kn = (k + 1) % sides
            bm.faces.new((vt, lat_rings[0][k], lat_rings[0][kn]))
        for ri in range(rings - 1):
            A, B = lat_rings[ri], lat_rings[ri + 1]
            for k in range(sides):
                kn = (k + 1) % sides
                bm.faces.new((A[k], B[k], B[kn], A[kn]))
        for k in range(sides):
            kn = (k + 1) % sides
            bm.faces.new((lat_rings[-1][kn], lat_rings[-1][k], vb))
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
        bm_ = self.add(bm, color, color2=color_tip, smooth_shade=True, mat=_mat(loc, rot),
                       shade=shade, dome=dome, grad=0.08, **kw)
        self.parts[-1]['dark'] = hexrgb(color_dark) if isinstance(color_dark, str) else color_dark
        return bm_

    def flower_head(self, r_outer, r_inner, petals=5, cup=0.012, thickness=0.010, rot_z=0.0,
                    loc=(0, 0, 0), color='#F1C3CB', color_tip='#FBE4E8', color_dark='#C4778B',
                    rng=None, **kw):
        """둥근 접시형 꽃송이(들꽃·해국). 표창 같은 뾰족한 별 대신 완만한 꽃잎 굴곡과 위쪽 돔 법선으로 부드럽게 빛을 받는다."""
        r = rng or self.rng
        bm = bmesh.new()
        kl = bm.verts.layers.float.new('gd_k')
        v_top = bm.verts.new((0.0, 0.0, thickness * 0.45))
        v_top[kl] = 0.65
        v_bot = bm.verts.new((0.0, 0.0, -thickness * 0.55))
        v_bot[kl] = 0.30
        n = petals * 2
        ring = []
        for k in range(n):
            a = rot_z + k / n * math.tau
            is_tip = (k % 2 == 0)
            rad = (r_outer * r.uniform(0.92, 1.08)) if is_tip else (r_inner * r.uniform(0.92, 1.08))
            dz = cup if is_tip else (cup * 0.35)
            v = bm.verts.new((math.cos(a) * rad, math.sin(a) * rad, dz))
            v[kl] = 0.96 if is_tip else 0.72
            ring.append(v)
        for k in range(n):
            kn = (k + 1) % n
            bm.faces.new((v_top, ring[k], ring[kn]))
            bm.faces.new((ring[kn], ring[k], v_bot))
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
        dome = dict(center=(loc[0], loc[1], loc[2] - 0.08), blend=0.88, up=0.45, z_scale=0.6)
        bm_ = self.add(bm, color, color2=color_tip, smooth_shade=True, mat=_mat(loc, (0, 0, 0)),
                       grad=0.06, shade=0.14, dome=dome, **kw)
        self.parts[-1]['dark'] = hexrgb(color_dark) if isinstance(color_dark, str) else color_dark
        return bm_

    def fern_frond(self, origin, yaw, length, width, arch=0.18, droop=0.14, segs=5,
                   color='#6FA04E', color_tip='#9EC868', color_dark='#2F5E3F',
                   notch_min=0.58, smooth_shade=True, dome=None, rng=None, **kw):
        """고사리 깃잎 한 줄기(우상복엽 느낌의 부드러운 굴곡 윤곽과 아치, 얇은 닫힌 단면)."""
        r = rng or self.rng
        o = Vector(origin)
        fwd = Vector((math.cos(yaw), math.sin(yaw), 0.0))
        side = Vector((-math.sin(yaw), math.cos(yaw), 0.0))
        up = Vector((0.0, 0.0, 1.0))
        bm = bmesh.new()
        kl = bm.verts.layers.float.new('gd_k')

        def sp(t):
            z = arch * math.sin(t * math.pi * 0.85) - droop * (t ** 2.2)
            return o + fwd * (length * t) + up * max(0.01, z)

        v_root = bm.verts.new(o + up * 0.01)
        v_root[kl] = 0.30
        rings = []
        n_rows = segs * 2
        for i in range(1, n_rows):
            t = i / n_rows
            c = sp(t)
            env = math.sin(t * math.pi) ** 0.72
            notch = 1.0 if (i % 2 == 1) else notch_min
            w = width * env * notch * r.uniform(0.92, 1.08)
            th = max(0.004, 0.010 * env)
            # 4점 고리: 윗등, 우끝, 아랫배, 좌끝
            vt = bm.verts.new(c + up * th)
            vr = bm.verts.new(c + side * w + up * (th * 0.30))
            vb = bm.verts.new(c - up * th)
            vl = bm.verts.new(c - side * w + up * (th * 0.30))
            kv = 0.45 + 0.50 * t
            vt[kl] = kv * 0.94
            vr[kl] = min(1.0, kv)
            vb[kl] = max(0.24, kv * 0.55)
            vl[kl] = min(1.0, kv)
            rings.append((vt, vr, vb, vl))
        v_tip = bm.verts.new(sp(1.0))
        v_tip[kl] = 1.0

        for k in range(4):
            bm.faces.new((v_root, rings[0][(k + 1) % 4], rings[0][k]))
        for i in range(len(rings) - 1):
            A, B = rings[i], rings[i + 1]
            for k in range(4):
                bm.faces.new((A[k], A[(k + 1) % 4], B[(k + 1) % 4], B[k]))
        for k in range(4):
            bm.faces.new((rings[-1][k], rings[-1][(k + 1) % 4], v_tip))
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
        if dome is None and smooth_shade:
            dome = dict(center=(o.x, o.y, o.z - 0.12), blend=0.84, up=0.55, z_scale=0.6)
        bm_ = self.add(bm, color, color2=color_tip, smooth_shade=smooth_shade, shade=0.18, grad=0.06, dome=dome, **kw)
        self.parts[-1]['dark'] = hexrgb(color_dark) if isinstance(color_dark, str) else color_dark
        return bm_

    def willow_drape(self, origin, length, width=0.13, sway_out=0.22, yaw=0.0, segs=5,
                     color='#A9C46A', color_tip='#C9D98F', color_dark='#557F45', rng=None, **kw):
        """버드나무 늘어진 잔가지 잎 커튼 한 가닥. 위에서 바깥으로 휘어 아래로 길게 처지며 마디마다 들쭉날쭉하다."""
        r = rng or self.rng
        o = Vector(origin)
        fwd = Vector((math.cos(yaw), math.sin(yaw), 0.0))
        side = Vector((-math.sin(yaw), math.cos(yaw), 0.0))
        up = Vector((0.0, 0.0, 1.0))
        bm = bmesh.new()
        kl = bm.verts.layers.float.new('gd_k')

        def pt(t):
            out = sway_out * math.sin(min(1.0, t * 1.45) * math.pi * 0.5) + 0.06 * t
            z = -length * (t ** 1.15)
            return o + fwd * out + up * z

        v0 = bm.verts.new(o)
        v0[kl] = 0.20
        rings = []
        for i in range(1, segs):
            t = i / segs
            c = pt(t)
            env = math.sin(t * math.pi) ** 0.55 * (1.0 - 0.25 * t)
            notch = 1.12 if (i % 2 == 1) else 0.72
            w = width * env * notch * r.uniform(0.85, 1.15)
            th = w * 0.55
            ring = []
            for p_off, kv in (
                (fwd * th, 0.85 - 0.15 * t),
                (side * w, 0.95 - 0.10 * t),
                (-fwd * th, 0.18),
                (-side * w, 0.95 - 0.10 * t),
            ):
                v = bm.verts.new(c + p_off)
                v[kl] = kv
                ring.append(v)
            rings.append(ring)
        v_end = bm.verts.new(pt(1.0))
        v_end[kl] = 0.92
        for k in range(4):
            bm.faces.new((v0, rings[0][k], rings[0][(k + 1) % 4]))
        for i in range(len(rings) - 1):
            A, B = rings[i], rings[i + 1]
            for k in range(4):
                bm.faces.new((A[k], B[k], B[(k + 1) % 4], A[(k + 1) % 4]))
        for k in range(4):
            bm.faces.new((rings[-1][k], v_end, rings[-1][(k + 1) % 4]))
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
        bm_ = self.add(bm, color, color2=color_tip, smooth_shade=False, shade=0.25, grad=0.14, **kw)
        self.parts[-1]['dark'] = hexrgb(color_dark) if isinstance(color_dark, str) else color_dark
        return bm_

    def reed_blade(self, origin, yaw, height, width=0.042, lean=0.26, droop=0.06, segs=4,
                   color='#8DB35A', color_tip='#C9D98F', color_dark='#557F45',
                   smooth_shade=True, dome=None, thin=0.16, rng=None, **kw):
        """부드러운 곡면 풀잎·사초·갈대 잎 한 가닥(닫힌 단면, 18~24세모).
        smooth_shade 와 돔 법선으로 3각 단면의 칼날 모서리 음영을 없앤다."""
        r = rng or self.rng
        o = Vector(origin)
        fwd = Vector((math.cos(yaw), math.sin(yaw), 0.0))
        side = Vector((-math.sin(yaw), math.cos(yaw), 0.0))
        up = Vector((0.0, 0.0, 1.0))
        bm = bmesh.new()
        kl = bm.verts.layers.float.new('gd_k')

        def sp(t):
            x = lean * (t ** 1.75)
            z = height * (t ** 0.85) - droop * (t ** 3.0)
            return o + fwd * x + up * z

        rings = []
        for i in range(segs):
            t = i / segs
            c = sp(t)
            # 밑동이 뭉툭한 기둥처럼 보이지 않게 뿌리쪽 폭을 살짝 줄이고 중간에서 부드럽게 좁아짐
            taper = (0.76 + 0.24 * math.sin(min(1.0, t * 2.2) * math.pi * 0.5)) * (1.0 - 0.72 * (t ** 1.25))
            w = width * taper
            th = max(0.0025, w * thin)
            # 3점 닫힌 납작 삼각 단면: 앞등, 좌끝, 우끝
            vf = bm.verts.new(c + fwd * th)
            vl = bm.verts.new(c - side * w - fwd * (th * 0.35))
            vr = bm.verts.new(c + side * w - fwd * (th * 0.35))
            kv = 0.36 + 0.64 * t
            vf[kl] = kv * 0.92
            vl[kl] = kv
            vr[kl] = kv
            rings.append((vf, vl, vr))
        vt = bm.verts.new(sp(1.0))
        vt[kl] = 1.0
        for i in range(len(rings) - 1):
            A, B = rings[i], rings[i + 1]
            for k in range(3):
                bm.faces.new((A[k], A[(k + 1) % 3], B[(k + 1) % 3], B[k]))
        for k in range(3):
            bm.faces.new((rings[-1][k], rings[-1][(k + 1) % 3], vt))
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
        if dome is None and smooth_shade:
            dome = dict(center=(0.0, 0.0, -0.05), blend=0.86, up=0.55, z_scale=0.65)
        bm_ = self.add(bm, color, color2=color_tip, smooth_shade=smooth_shade, shade=0.14, grad=0.10, dome=dome, **kw)
        self.parts[-1]['dark'] = hexrgb(color_dark) if isinstance(color_dark, str) else color_dark
        return bm_

    # ---- 마무리: 칠하고 잇고 뽑기 ----
    def finish(self, budget=None):
        objs = []
        a0, a1, amin = self.ao
        for i, P in enumerate(self.parts):
            bm = P['bm']
            col = bm.loops.layers.float_color.new('Col')
            zs = [v.co.z for v in bm.verts]
            z0, z1 = min(zs), max(zs)
            kl = bm.verts.layers.float.get('gd_k')
            dl = bm.verts.layers.float.get('gd_dirt')
            bm.normal_update()
            bm.verts.ensure_lookup_table()
            bm.verts.index_update()
            v_normals = None
            dome = P.get('dome')
            if dome is not None:
                dc = Vector(dome['center'])
                blend = dome.get('blend', 0.78)
                up_b = dome.get('up', 0.25)
                zs_k = dome.get('z_scale', 1.0)
                v_normals = []
                for v in bm.verts:
                    dv = v.co - dc
                    dv.z = dv.z * zs_k + up_b
                    nd = dv.normalized() if dv.length > 1e-5 else Vector((0.0, 0.0, 1.0))
                    ng = v.normal.normalized() if v.normal.length > 1e-5 else nd
                    nf = ng.lerp(nd, blend)
                    nf = nf.normalized() if nf.length > 1e-5 else nd
                    v_normals.append(nf)
            base0 = hexrgb(P['color']) if isinstance(P['color'], str) else P['color']
            top = (hexrgb(P['color2']) if isinstance(P['color2'], str) else P['color2']) if P.get('color2') else None
            dirt_c = (hexrgb(P['dirt']) if isinstance(P['dirt'], str) else P['dirt']) if P.get('dirt') else None
            for f in bm.faces:
                for l in f.loops:
                    p = l.vert.co
                    base = mix(base0, top, smooth(z0, z1, p.z)) if top else base0       # color2: 아래 color 에서 위 color2 로 번짐
                    k = 1.0
                    if kl is not None and P.get('dark'):           # 구름 꼴: 덩이 꼭대기는 제 빛깔, 오목한 곳은 짙은 빛깔
                        base = mix(P['dark'], base, smooth(0.15, 0.75, l.vert[kl]))
                    elif kl is not None:
                        k *= l.vert[kl]
                    if dl is not None and dirt_c is not None:       # 밑동 흙·얼룩·이끼 번짐(레이어가 있을 때만)
                        base = mix(base, dirt_c, max(0.0, min(1.0, l.vert[dl])))
                    if P.get('shade'):                              # 위는 밝고 아래는 그늘(하늘빛을 받는 쪽)
                        nz = v_normals[l.vert.index].z if v_normals is not None else l.vert.normal.z
                        k *= 1 + P['shade'] * (0.55 * nz - 0.1)
                    if P['ao']:
                        k *= amin + (1 - amin) * smooth(a0, a1, p.z)
                    if z1 - z0 > 1e-4:
                        k *= 1 - P['grad'] + P['grad'] * 1.5 * (p.z - z0) / (z1 - z0)
                    k *= 1 + self.tn * noise.noise(p * 0.9 + Vector((i * 3.1, 0, 0)))
                    c = lin(tuple(min(1.0, max(0.0, x * k)) for x in base))
                    l[col] = (c[0], c[1], c[2], 1.0)
            me = bpy.data.meshes.new(f'{self.name}_{i}')
            bm.to_mesh(me)
            bm.free()
            if v_normals is not None:
                me.normals_split_custom_set_from_vertices(v_normals)
            me.materials.append(vertex_material())
            me.materials.append(glow_material())
            if P['glow']:
                for poly in me.polygons:
                    poly.material_index = 1
            ob = bpy.data.objects.new(me.name, me)
            bpy.context.collection.objects.link(ob)
            objs.append(ob)
        with bpy.context.temp_override(active_object=objs[0], selected_editable_objects=objs, object=objs[0]):
            bpy.ops.object.join()
        ob = objs[0]
        ob.name = ob.data.name = self.name
        me = ob.data
        me.color_attributes.active_color_name = 'Col'
        me.color_attributes.render_color_index = me.color_attributes.find('Col')
        if budget and tris(ob) > budget:
            m = ob.modifiers.new('dec', 'DECIMATE')
            m.ratio = budget / tris(ob) * 0.98
            with bpy.context.temp_override(object=ob, active_object=ob):
                bpy.ops.object.modifier_apply(modifier='dec')
        if not any(p['glow'] for p in self.parts):        # 빛나는 곳이 없으면 재질 하나만 남긴다
            used = ob.data.materials[0]
            ob.data.materials.clear()
            ob.data.materials.append(used)
        ob['gd_float'] = bool(getattr(self, 'float_ok', False))     # 벽에 거는 것: 바닥이 원점 높이에 있지 않아도 된다
        ob['gd_perches'] = [list(v) for v in getattr(self, 'perches', [])]
        ob['gd_colliders'] = []
        for j, (size, loc, rot) in enumerate(getattr(self, 'cols', [])):
            bm = bmesh.new()
            bmesh.ops.create_cube(bm, size=1.0)
            bmesh.ops.scale(bm, vec=Vector(size), verts=bm.verts[:])
            bmesh.ops.translate(bm, vec=Vector((0, 0, size[2] / 2)), verts=bm.verts[:])
            bmesh.ops.transform(bm, matrix=_mat(loc, rot), verts=bm.verts[:])
            cn = f'{self.name}_{j + 1}-colonly'
            me = bpy.data.meshes.new(cn)
            bm.to_mesh(me)
            bm.free()
            co = bpy.data.objects.new(cn, me)
            bpy.context.collection.objects.link(co)
            co.parent = ob
            ob['gd_colliders'] = list(ob['gd_colliders']) + [cn]
        return ob


def _vertical(e):
    a, b = e.verts[0].co, e.verts[1].co
    return abs(a.z - b.z) > 1e-4 and abs(a.x - b.x) + abs(a.y - b.y) < abs(a.z - b.z) * 2


def _mat(loc, rot):
    return Matrix.Translation(Vector(loc)) @ Euler(rot, 'XYZ').to_matrix().to_4x4()


def tris(ob):
    return sum(len(p.vertices) - 2 for p in ob.data.polygons)


_VMAT = None


def vertex_material():
    """꼭짓점 빛깔만 쓰는 무광 재질. 게임은 이 재질을 쓰지 않고 제 재질을 입히지만, 블렌더와 다른 도구에서 볼 때 빛깔이 보이게 한다."""
    global _VMAT
    if _VMAT and _VMAT.name in bpy.data.materials:
        return _VMAT
    m = bpy.data.materials.new('gd_vertex_matte')
    m.use_nodes = True
    nt = m.node_tree
    bsdf = nt.nodes.get('Principled BSDF')
    ca = nt.nodes.new('ShaderNodeVertexColor')
    ca.layer_name = 'Col'
    nt.links.new(ca.outputs['Color'], bsdf.inputs['Base Color'])
    bsdf.inputs['Roughness'].default_value = 0.92
    # 반사의 세기(Specular)는 손대지 않는다. 바꾸면 glTF 에 KHR_materials_specular 가 붙고,
    # 고도 4.7 이 그 재질에서 꼭짓점 빛깔을 바탕빛으로 쓰지 않아 물건이 하얗게 나왔다(12월 2일 확인)
    m.use_backface_culling = True       # 한 면만 그린다(glTF doubleSided=false). 모바일에서 덜 그린다
    _VMAT = m
    return m


_GMAT = None


def glow_material():
    """빛날 수 있는 곳의 재질. 블렌더에서는 꼭짓점 빛깔로 조금 빛난다. 게임은 이름(gd_glow)으로 찾아 밤에만 세기를 올린다."""
    global _GMAT
    if _GMAT and _GMAT.name in bpy.data.materials:
        return _GMAT
    m = bpy.data.materials.new('gd_glow')
    m.use_nodes = True
    nt = m.node_tree
    bsdf = nt.nodes.get('Principled BSDF')
    ca = nt.nodes.new('ShaderNodeVertexColor')
    ca.layer_name = 'Col'
    nt.links.new(ca.outputs['Color'], bsdf.inputs['Base Color'])
    bsdf.inputs['Roughness'].default_value = 0.5
    m.use_backface_culling = True
    _GMAT = m
    return m


def export_glb(ob, path):
    for o in bpy.context.scene.objects:
        o.select_set(False)
    ob.select_set(True)
    for c in ob.children:
        c.select_set(True)
    bpy.context.view_layer.objects.active = ob
    bpy.ops.export_scene.gltf(filepath=path, export_format='GLB', use_selection=True, export_apply=True, export_yup=True,
                              export_texcoords=False, export_normals=True, export_tangents=False, export_materials='EXPORT',
                              export_vertex_color='NAME', export_vertex_color_name='Col', export_all_vertex_colors=False, export_attributes=False)


def check(ob, budget=None):
    """고도와 three.js 에 그대로 쓰이는지 본다. 틀린 것을 글로 돌려준다(없으면 빈 목록)."""
    bad = []
    lo, hi = bounds(ob)
    w, d, h = hi[0] - lo[0], hi[1] - lo[1], hi[2] - lo[2]
    if abs(lo[2]) > 0.06 and not ob.get('gd_float'):
        bad.append('바닥이 원점 높이에 있지 않다 (%.2f m)' % lo[2])
    if abs(lo[0] + hi[0]) / 2 > max(0.12, w * 0.2) or abs(lo[1] + hi[1]) / 2 > max(0.12, d * 0.2):
        bad.append('바닥 가운데가 원점에서 벗어났다 (%.2f, %.2f)' % ((lo[0] + hi[0]) / 2, (lo[1] + hi[1]) / 2))
    if 'Col' not in ob.data.color_attributes:
        bad.append('꼭짓점 빛깔(Col)이 없다')
    if budget and tris(ob) > budget:
        bad.append('세모가 예산을 넘는다 (%d > %d)' % (tris(ob), budget))
    if any(m.name.endswith(('-col', '-colonly', '-noimp')) for m in [ob]):
        bad.append('물건 이름에 고도의 뒷붙이가 붙어 있다')
    return bad


def bounds(ob):
    xs = [v.co.x for v in ob.data.vertices]
    ys = [v.co.y for v in ob.data.vertices]
    zs = [v.co.z for v in ob.data.vertices]
    return (min(xs), min(ys), min(zs)), (max(xs), max(ys), max(zs))
