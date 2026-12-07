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
    def add(self, bm, color, smooth_shade=True, grad=None, mat=None, ao=True, glow=False, color2=None, shade=0.0):
        """glow=True 인 조각은 둘째 재질(gd_glow)로 간다. 밤에 불빛이 비치는 창, 난로 유리, 등불처럼 게임에서 빛나게 할 곳이다.
        빛깔은 같은 꼭짓점 빛깔이고, 빛나는 세기는 게임 쪽에서 재질 이름으로 찾아 정한다."""
        if mat is not None:
            bmesh.ops.transform(bm, matrix=mat, verts=bm.verts[:])
        for f in bm.faces:
            f.smooth = smooth_shade
        self.parts.append(dict(bm=bm, color=color, color2=color2, grad=self.grad if grad is None else grad, ao=ao, glow=glow, shade=shade))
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
            bm.normal_update()
            base0 = hexrgb(P['color']) if isinstance(P['color'], str) else P['color']
            top = (hexrgb(P['color2']) if isinstance(P['color2'], str) else P['color2']) if P.get('color2') else None
            for f in bm.faces:
                for l in f.loops:
                    p = l.vert.co
                    base = mix(base0, top, smooth(z0, z1, p.z)) if top else base0       # color2: 아래 color 에서 위 color2 로 번짐
                    k = 1.0
                    if kl is not None and P.get('dark'):           # 구름 꼴: 덩이 꼭대기는 제 빛깔, 오목한 곳은 짙은 빛깔
                        base = mix(P['dark'], base, smooth(0.15, 0.75, l.vert[kl]))
                    elif kl is not None:
                        k *= l.vert[kl]
                    if P.get('shade'):                              # 위는 밝고 아래는 그늘(하늘빛을 받는 쪽)
                        k *= 1 + P['shade'] * (0.55 * l.vert.normal.z - 0.1)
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
