"""민영의 지킴이 모형(keeper.blend)을 고쳐 게임의 keeper.glb 로 냄(GD-68).

  blender --background --disable-autoexec <원본 keeper.blend> --python-exit-code 1 --python godot/tools/person/fix_keeper.py -- \
      --glb=<낼 glb> [--blend=<고친 blend 를 둘 곳>] [--report=<잰 숫자를 적을 json>]

원본은 읽기만 함. 디자인(옷과 모자의 꼴, 재질 칸, 조각 이름, 키 1.50m, 앞 방향)은 두고 흠만 고침. 바꾸는 값은 모두 아래 표에 있음.
좌표는 블렌더의 것: 앞이 -Y, 위가 +Z, 1 이 1m. 동작의 앞뒤 거리는 앞이 + 인 f 로 적음.
"""
import json
import math
import sys

import bpy
from mathutils import Matrix, Quaternion, Vector

ARGS = dict(a[2:].split("=", 1) for a in sys.argv[sys.argv.index("--") + 1:] if a.startswith("--") and "=" in a)

HEIGHT = 1.50
# 1 통통하게: 덩이마다 가운데에서 x, y, z 로 키운 배율
FAT = {"torso": (1.13, 1.17, 1.0), "pelvis": (1.12, 1.14, 1.0), "head": (1.09, 1.07, 1.0), "hat": (1.10, 1.08, 1.0),
       "hand": (1.10, 1.10, 1.0), "boot": (1.08, 1.04, 1.0), "bag": (1.08, 1.0, 1.0)}
BAG_BACK = 0.018          # 몸통이 두꺼워진 만큼 가방을 뒤로
ARM_OUT = 0.022           # 어깨뼈와 팔을 바깥으로
# 1 빛깔(선형 값). 바지와 신은 밝게, 머리털은 조금 밝게
TROUSER = (0.262, 0.236, 0.172)
BOOT = (0.150, 0.099, 0.069)
HAIR = (0.240, 0.150, 0.100)
HAIR_TOP, HAIR_KEEP, HAIR_WIDE = 1.33, 0.84, 1.13   # 이 높이 아래의 머리털 길이를 이 배율로 줄이고(목덜미가 보임), 귀 뒤까지 넓힘(뒤에서 띠처럼 보이지 않게)
# 4 소매와 바지: (높이 z, 반지름) 을 위에서 아래로
SLEEVE = [(1.150, 0.030), (1.137, 0.058), (1.112, 0.079), (1.075, 0.089), (1.02, 0.091), (0.96, 0.089), (0.915, 0.086),
          (0.875, 0.084), (0.835, 0.083), (0.79, 0.083), (0.74, 0.085), (0.705, 0.086), (0.690, 0.078), (0.688, 0.045)]
LEG = [(0.715, 0.040), (0.695, 0.075), (0.66, 0.097), (0.61, 0.105), (0.55, 0.106), (0.48, 0.104), (0.42, 0.101),
       (0.385, 0.099), (0.35, 0.097), (0.315, 0.096), (0.27, 0.095), (0.21, 0.095), (0.155, 0.097), (0.130, 0.090), (0.124, 0.050)]
ELBOW, KNEE, SOFT = 0.87, 0.35, 0.065   # 굽는 높이와, 위아래로 부드럽게 섞는 폭
SEG = 14
# 5 가방끈: 폭과 두께, 지나는 자리(왼쪽 것의 |x|, y, z). 몸통 겉에 붙임. y 가 + 면 등
STRAP_W, STRAP_T = 0.046, 0.016
STRAP = [(0.120, 0.170, 1.06), (0.140, 0.115, 1.12), (0.150, 0.045, 1.155), (0.152, -0.03, 1.155), (0.150, -0.085, 1.115), (0.142, -0.13, 1.05),
         (0.138, -0.15, 0.97), (0.145, -0.15, 0.89), (0.175, -0.12, 0.825), (0.215, -0.06, 0.790), (0.225, 0.01, 0.775), (0.190, 0.09, 0.770), (0.140, 0.16, 0.775)]
# 2, 3 걸음. 한 바퀴에 몸이 나아가는 거리(발소리의 박자와 걷는 빠르기에서: 2.16m/s x 2pi/7, 4.59m/s x 2pi/11)
GAITS = {
    "move": {"go": 2.16 * math.tau / 7.0, "step": 0.70, "lead": 0.29, "h": 0.602, "bob": 0.030, "fly": 0.0, "toe_up": 0.32, "heel_up": 0.80, "lift": 0.085,
             "lean": 0.07, "twist": 0.10, "arm": 0.52, "arm_mid": -0.02, "elbow": 0.38, "elbow_swing": 0.18},
    "run": {"go": 4.59 * math.tau / 11.0, "step": 0.74, "lead": 0.27, "h": 0.575, "bob": -0.020, "fly": 0.035, "toe_up": 0.18, "heel_up": 0.95, "lift": 0.17,
            "lean": 0.24, "twist": 0.16, "arm": 0.75, "arm_mid": 0.05, "elbow": 1.25, "elbow_swing": 0.20},
}
FRAMES = 28
THIGH, SHIN = 0.29, 0.25
HEEL, BALL, ANKLE = 0.075, 0.095, 0.10    # 발목에서 뒤꿈치, 앞꿈치까지, 발목의 높이
HAND = 0.215                              # 팔꿈치에서 손 가운데까지

rig = bpy.data.objects["KeeperRig"]
REPORT = {"parts": {}, "gaits": {}}


# ---------------------------------------------------------------- 덩이

def comps(ob):
    """이어진 덩이마다 {co, faces, group, col}"""
    me = ob.data
    up = list(range(len(me.vertices)))

    def find(i):
        while up[i] != i:
            up[i] = up[up[i]]
            i = up[i]
        return i
    for e in me.edges:
        a, b = find(e.vertices[0]), find(e.vertices[1])
        if a != b:
            up[max(a, b)] = min(a, b)
    ids = {}
    for i in range(len(up)):
        ids.setdefault(find(i), []).append(i)
    col = me.color_attributes["Col"].data
    out = []
    for vs in ids.values():
        at = {v: k for k, v in enumerate(vs)}
        g = max(me.vertices[vs[0]].groups, key=lambda x: x.weight).group
        out.append({"co": [me.vertices[v].co.copy() for v in vs], "faces": [[at[v] for v in p.vertices] for p in me.polygons if p.vertices[0] in at],
                    "group": ob.vertex_groups[g].name, "col": tuple(col[vs[0]].color)[:3]})
    return out


def box(co):
    return [(min(c[k] for c in co), max(c[k] for c in co)) for k in range(3)]


def fat(p, name, pivot=None):
    b = box(p["co"])
    c = pivot or [(lo + hi) / 2 for lo, hi in b]
    k = FAT[name]
    p["co"] = [Vector(c[i] + (v[i] - c[i]) * k[i] for i in range(3)) for v in p["co"]]
    b2 = box(p["co"])
    REPORT["parts"][name] = {"전": [round(h - l, 3) for l, h in b], "후": [round(h - l, 3) for l, h in b2]}
    return p


def smooth(p):
    """한 번 잘게 나눠 둥글게. 크기는 그대로(줄어든 만큼 되돌림)"""
    me = bpy.data.meshes.new("tmp")
    me.from_pydata(p["co"], [], p["faces"])
    ob = bpy.data.objects.new("tmp", me)
    bpy.context.scene.collection.objects.link(ob)
    m = ob.modifiers.new("s", "SUBSURF")
    m.levels = 1
    dg = bpy.context.evaluated_depsgraph_get()
    ev = ob.evaluated_get(dg).to_mesh()
    co = [v.co.copy() for v in ev.vertices]
    a, b = box(p["co"]), box(co)
    p["co"] = [Vector(a[k][0] + (c[k] - b[k][0]) * (a[k][1] - a[k][0]) / (b[k][1] - b[k][0]) for k in range(3)) for c in co]
    p["faces"] = [list(f.vertices) for f in ev.polygons]
    bpy.data.objects.remove(ob)
    return p


def tube(rows, at, col, up_g, low_g, bend):
    """위에서 아래로 잇는 통. at(z) 는 가운데 줄, 굽는 높이 bend 둘레에서 두 뼈를 섞음"""
    co, faces, wts = [], [], []
    for z, r in rows:
        c = at(z)
        t = min(1.0, max(0.0, (bend + SOFT - z) / (2 * SOFT)))
        t = t * t * (3 - 2 * t)
        for i in range(SEG):
            a = math.tau * i / SEG
            co.append(Vector((c.x + r * math.cos(a), c.y + r * math.sin(a), z)))
            wts.append({up_g: 1 - t, low_g: t})
    for j in range(len(rows) - 1):
        for i in range(SEG):
            k = (i + 1) % SEG
            faces.append([j * SEG + i, (j + 1) * SEG + i, (j + 1) * SEG + k, j * SEG + k])
    faces.append(list(range(SEG)))
    n = (len(rows) - 1) * SEG
    faces.append([n + i for i in reversed(range(SEG))])
    return {"co": co, "faces": faces, "col": col, "wts": wts}


def strap(sx, torso_c, torso_r):
    """몸통 겉을 따라가는 폭이 고른 띠"""
    pts = [Vector((x * sx, y, z)) for x, y, z in STRAP]
    # 부드럽게 잇기(캣멀롬)
    line = []
    for i in range(len(pts) - 1):
        p0, p1, p2, p3 = pts[max(0, i - 1)], pts[i], pts[i + 1], pts[min(len(pts) - 1, i + 2)]
        for s in range(2):
            t = s / 2
            line.append(0.5 * (2 * p1 + (p2 - p0) * t + (2 * p0 - 5 * p1 + 4 * p2 - p3) * t * t + (3 * p1 - p0 - 3 * p2 + p3) * t ** 3))
    line.append(pts[-1])

    def nrm(p):
        return Vector((p[k] - torso_c[k]) / torso_r[k] ** 2 for k in range(3)).normalized()
    on = []
    for p in line:
        d = Vector((p[k] - torso_c[k]) / torso_r[k] for k in range(3))
        q = p if d.length > 1.0 and p.z > 1.09 else Vector(torso_c[k] + d[k] / d.length * torso_r[k] for k in range(3))
        on.append(q)
    co, faces = [], []
    for i, p in enumerate(on):
        d = (on[min(i + 1, len(on) - 1)] - on[max(i - 1, 0)]).normalized()
        n = nrm(p)
        w = d.cross(n).normalized() * STRAP_W / 2
        n = w.cross(d).normalized() * (1 if w.cross(d).dot(n) > 0 else -1)
        for a, b in ((-1, -0.4), (-0.82, 1), (0.82, 1), (1, -0.4)):
            co.append(p + w * a + n * (0.004 + STRAP_T * b))
    for i in range(len(on) - 1):
        for k in range(3):
            a, b = i * 4 + k, i * 4 + k + 1
            faces.append([a, b, b + 4, a + 4])
    return {"co": co, "faces": faces, "col": (0.80, 0.80, 0.80), "group": "torso"}


def write(ob, parts):
    """덩이들로 그물을 새로 씀. 재질 칸과 이름은 그대로"""
    old = ob.data
    mats = list(old.materials)
    co, faces, cols, wts = [], [], [], []
    for p in parts:
        n = len(co)
        co += p["co"]
        faces += [[n + v for v in f] for f in p["faces"]]
        cols += [p["col"]] * len(p["co"])
        wts += p.get("wts") or [{p["group"]: 1.0}] * len(p["co"])
    me = bpy.data.meshes.new(ob.name + "_fix")
    me.from_pydata(co, [], faces)
    for m in mats:
        me.materials.append(m)
    ca = me.color_attributes.new("Col", "FLOAT_COLOR", "POINT")
    for i, c in enumerate(cols):
        ca.data[i].color = (*c, 1.0)
    me.color_attributes.active_color = ca
    me.color_attributes.render_color_index = 0
    for f in me.polygons:
        f.use_smooth = True
    ob.data = me
    nm = old.name
    bpy.data.meshes.remove(old)
    me.name = nm
    ob.vertex_groups.clear()
    vg = {}
    for i, w in enumerate(wts):
        for g, k in w.items():
            if k > 0.001:
                if g not in vg:
                    vg[g] = ob.vertex_groups.new(name=g)
                vg[g].add([i], k, "REPLACE")
    # 겉면이 바깥을 보게(띠처럼 열린 것은 그대로 둠: 재질이 두 면을 다 그림)
    import bmesh
    bm = bmesh.new()
    bm.from_mesh(me)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.to_mesh(me)
    bm.free()


def fix_bones():
    bpy.context.view_layer.objects.active = rig
    rig.hide_set(False)
    bpy.ops.object.mode_set(mode="EDIT")
    eb = rig.data.edit_bones
    for s, sx in (("L", -1), ("R", 1)):
        for n in ("upper_arm", "forearm"):
            b = eb["%s.%s" % (n, s)]
            b.head.x += ARM_OUT * sx
            b.tail.x += ARM_OUT * sx
            b.align_roll(Vector((0, 1, 0)))   # 굽는 축을 몸의 옆으로
    bpy.ops.object.mode_set(mode="OBJECT")


def fix_mesh():
    ob = bpy.data.objects
    # 옷: 몸통은 통통하게, 소매는 한 통으로
    cs = comps(ob["coat"])
    torso = smooth(fat([p for p in cs if p["group"] == "torso"][0], "torso"))
    tb = box(torso["co"])
    tc, tr = [(l + h) / 2 for l, h in tb], [(h - l) / 2 for l, h in tb]
    parts = [torso]
    for s, sx in (("L", -1), ("R", 1)):
        def at(z, sx=sx):
            x = 0.21 + 0.045 * min(1.0, max(0.0, (1.08 - z) / 0.21)) + 0.014 * max(0.0, (0.87 - z) / 0.19)
            return Vector(((x + ARM_OUT) * sx, 0.0, 0.0))
        parts.append(tube(SLEEVE, at, (1.0, 1.0, 1.0), "upper_arm." + s, "forearm." + s, ELBOW))
    write(ob["coat"], parts)
    # 몸: 머리, 머리털, 엉덩이, 바지, 신, 손
    cs = comps(ob["body"])
    head_c = (0.0, -0.015, 1.25)
    skin = cs[1]["col"]
    parts = []
    for p in cs:
        b = box(p["co"])
        g = p["group"]
        if g.startswith(("thigh", "shin")):
            continue
        if g == "root":
            p["col"] = TROUSER
            fat(smooth(p), "pelvis")
            p["co"] = [Vector((v.x, v.y, 0.65 - (0.65 - v.z) * 0.6 if v.z < 0.65 else v.z)) for v in p["co"]]   # 가랑이를 조금 올림(두 다리가 바로 이어지게)
        elif g.startswith("foot"):
            p["col"] = BOOT
            fat(smooth(p), "boot")
            mid = 0.085
            p["co"] = [Vector((v.x, v.y, mid - mid * ((mid - v.z) / mid) ** 0.62 if v.z < mid else v.z)) for v in p["co"]]   # 밑창을 조금 판판하게
        elif g.startswith("forearm"):
            sx = 1 if g.endswith("R") else -1
            fat(p, "hand")
            p["co"] = [v + Vector((ARM_OUT * sx, 0.012, 0.0)) for v in p["co"]]
        elif g == "head":
            hair = p["col"] != skin and b[2][1] - b[2][0] > 0.2
            big = b[2][1] - b[2][0] > 0.2
            if hair:
                p["col"] = HAIR
                smooth(p)
                p["co"] = [Vector((v.x * HAIR_WIDE, v.y, HAIR_TOP - (HAIR_TOP - v.z) * HAIR_KEEP if v.z < HAIR_TOP else v.z)) for v in p["co"]]
            elif big or abs(b[0][0] + b[0][1]) < 0.01 or b[1][1] < -0.1:   # 얼굴, 코, 눈
                smooth(p)
            fat(p, "head", head_c)
            if hair:
                REPORT["hair_bottom"] = {"전": round(b[2][0], 3), "후": round(box(p["co"])[2][0], 3)}
        parts.append(p)
    for s, sx in (("L", -1), ("R", 1)):
        parts.append(tube(LEG, lambda z, sx=sx: Vector((0.125 * sx, 0.0, 0.0)), TROUSER, "thigh." + s, "shin." + s, KNEE))
    write(ob["body"], parts)
    # 모자
    parts = []
    for p in comps(ob["hat"]):
        parts.append(fat(smooth(p) if len(p["co"]) > 40 else p, "hat", head_c))
    write(ob["hat"], parts)
    # 가방: 가슴의 조각 둘을 빼고 띠를 두름
    parts = []
    for p in comps(ob["bag"]):
        if box(p["co"])[1][1] < 0.0:
            continue
        fat(p, "bag")
        p["co"] = [v + Vector((0, BAG_BACK, 0)) for v in p["co"]]
        parts.append(p)
    parts += [strap(sx, tc, tr) for sx in (-1, 1)]
    write(ob["bag"], parts)
    # 키는 그대로
    top = max((o.matrix_world @ v.co).z for o in bpy.data.objects if o.type == "MESH" for v in o.data.vertices)
    assert abs(top - HEIGHT) < 0.002, top


# ---------------------------------------------------------------- 동작

def rx(a):
    return Quaternion((1, 0, 0), a)


def leg(f, z, h, pitch, hip_f=0.0):
    """엉덩이 높이 h, 앞뒤 hip_f 에서 발목 (f, z) 로 가는 다리. pitch 는 발끝이 들린 각. (허벅지, 종아리, 발) 의 x 각"""
    df, dz = f - hip_f, h - z
    d = min(math.hypot(df, dz), (THIGH + SHIN) * 0.9985)
    a = math.atan2(df, dz)
    k = math.acos((THIGH ** 2 + d * d - SHIN ** 2) / (2 * THIGH * d))
    n = math.pi - math.acos(max(-1.0, min(1.0, (THIGH ** 2 + SHIN ** 2 - d * d) / (2 * THIGH * SHIN))))
    th = -(a + k)          # 뼈는 앞으로 갈 때 -
    return th, n, -(th + n) - pitch


def foot_path(g, p):
    """한 바퀴의 때 p(0 뒤꿈치가 닿음)에서 발목의 (f, z), 발끝이 들린 각"""
    go, st = g["go"], g["step"] / g["go"]

    def stance(q):
        fl = g["lead"] - go * q
        up = g["toe_up"] * max(0.0, 1 - q / (st * 0.22))
        dn = g["heel_up"] * max(0.0, (q / st - 0.52) / 0.48) ** 1.4
        if up > 0:
            return fl - HEEL + HEEL * math.cos(up) - ANKLE * math.sin(up), ANKLE * math.cos(up) + HEEL * math.sin(up), up
        return fl + BALL - BALL * math.cos(dn) + ANKLE * math.sin(dn), ANKLE * math.cos(dn) + BALL * math.sin(dn), -dn
    if p <= st:
        return stance(p)
    u = (p - st) / (1 - st)
    a, b = stance(st), stance(0.0)
    span = 1 - st
    v0, v1 = -go * span * 0.55, -go * span * 0.55
    f = (2 * u ** 3 - 3 * u * u + 1) * a[0] + (u ** 3 - 2 * u * u + u) * v0 + (3 * u * u - 2 * u ** 3) * b[0] + (u ** 3 - u * u) * v1
    e = u * u * (3 - 2 * u)
    z = a[1] + (b[1] - a[1]) * e + g["lift"] * math.sin(math.pi * u) ** 1.5
    w = min(1.0, u / 0.75)
    w = w * w * (3 - 2 * w)
    return f, z, a[2] + (b[2] - a[2]) * w


def arm_to(side, hand, pole):
    """어깨에서 hand(월드)로 손을 뻗는 (위팔, 아래팔) 의 회전. 몸통이 선 자세일 때"""
    pb = rig.data.bones
    U, F = pb["upper_arm." + side], pb["forearm." + side]
    s = U.head_local.copy()
    l1, l2 = (F.head_local - s).length, HAND
    d = hand - s
    n = min(d.length, (l1 + l2) * 0.995)
    a = math.acos((l1 * l1 + n * n - l2 * l2) / (2 * l1 * n))
    ax = d.normalized()
    side_v = (pole - ax * pole.dot(ax)).normalized()
    e = s + ax * (l1 * math.cos(a)) + side_v * (l1 * math.sin(a))
    h = s + ax * n
    m1 = U.matrix_local.to_quaternion()
    q1 = (U.tail_local - U.head_local).normalized().rotation_difference((e - s).normalized())
    m2 = F.matrix_local.to_quaternion()
    # 아래팔은 위팔을 따라 돈 뒤의 쪽에서 더 돌림
    f0 = q1 @ (F.tail_local - F.head_local).normalized()
    q2 = f0.rotation_difference((h - e).normalized())
    return m1.inverted() @ q1 @ m1, (q1 @ m2).inverted() @ q2 @ (q1 @ m2)


BONES = [b.name for b in rig.data.bones]


def pose(rot, loc=(0.0, 0.0, 0.0)):
    """rot: 뼈 -> 사원수, loc: 엉덩이의 (옆, 위, 앞)"""
    for b in rig.pose.bones:
        b.rotation_mode = "QUATERNION"
        b.rotation_quaternion = rot.get(b.name, Quaternion())
        b.location = loc if b.name == "root" else (0, 0, 0)
        b.scale = (1, 1, 1)


def low(names=("body", "coat", "bag")):
    bpy.context.view_layer.update()
    dg = bpy.context.evaluated_depsgraph_get()
    r = 9.0
    for n in names:
        ev = bpy.data.objects[n].evaluated_get(dg)
        m = ev.to_mesh()
        r = min(r, min(v.co.z for v in m.vertices))
        ev.to_mesh_clear()
    return r


def bake(name, frames, length, ground):
    """frames(i) -> (rot, loc). ground(i) 는 가장 낮은 곳의 높이(m)"""
    ad = rig.animation_data
    act = bpy.data.actions.new(name + "_fix")
    ad.action = act
    last = {}
    moved = []
    for i in frames[0]:
        rot, loc = frames[1](i)
        pose(rot, loc)
        dy = ground(i) - low()
        loc = (loc[0], loc[1] + dy, loc[2])
        moved.append(dy)
        pose(rot, loc)
        for b in rig.pose.bones:
            q = b.rotation_quaternion.copy()
            if b.name in last and last[b.name].dot(q) < 0:
                q.negate()
                b.rotation_quaternion = q
            last[b.name] = q
            b.keyframe_insert("rotation_quaternion", frame=i, group=b.name)
            if b.name == "root":
                b.keyframe_insert("location", frame=i, group=b.name)
    ad.action = None
    act.name = name
    tr = ad.nla_tracks.new()
    tr.name = name
    st = tr.strips.new(name, 0, act)
    st.name = name
    tr.mute = True
    return moved


def gait(name):
    g = GAITS[name]

    def frame(i):
        ph = i / FRAMES
        r = {}
        mid = g["step"] / g["go"] / 2                 # 디딘 발의 가운데 때
        up = math.cos(2 * math.tau * (ph - mid))      # 1 이면 디딘 가운데, -1 이면 두 발이 가장 벌어진 때
        h = g["h"] + g["bob"] * up
        feet = {"L": foot_path(g, ph % 1.0), "R": foot_path(g, (ph + 0.5) % 1.0)}
        for s, (f, z, pt) in feet.items():
            q = (ph if s == "L" else ph + 0.5) % 1.0
            if q <= g["step"] / g["go"] or g["fly"] == 0.0:   # 디딘 다리가 닿게
                h = min(h, z + math.sqrt(max(0.01, ((THIGH + SHIN) * 0.997) ** 2 - f * f)))
        for s, (f, z, pt) in feet.items():
            a, b, c = leg(f, z, h, pt)
            r["thigh." + s], r["shin." + s] = rx(a), rx(b)
            r["foot." + s] = rx(-c)       # 발뼈는 앞(-Y)을 보고 x 축이 뒤집혀 있음
        sw = math.cos(math.tau * (ph + (0.5 - 2 * mid) / 2))   # 두 다리가 가장 벌어지고 왼발이 앞일 때 +1(왼팔은 뒤로)
        tw = g["twist"] * sw
        r["torso"] = Quaternion((0, 1, 0), -tw) @ rx(g["lean"])
        r["head"] = rx(-g["lean"] * 0.8) @ Quaternion((0, 1, 0), tw)
        for s, k in (("L", 1.0), ("R", -1.0)):
            r["upper_arm." + s] = rx(g["arm_mid"] + g["arm"] * sw * k - g["lean"] * 0.5)
            r["forearm." + s] = rx(-g["elbow"] + g["elbow_swing"] * sw * k)
        return r, (0.0, h - 0.64, 0.0)

    def ground(i):
        # 뛸 때는 두 발이 바뀌는 사이에 살짝 뜸
        ph = (i / FRAMES) % 0.5
        st = g["step"] / g["go"]
        return g["fly"] * math.sin(math.pi * (ph - st) / (0.5 - st)) if g["fly"] and ph > st else 0.0
    mv = bake(name, (range(FRAMES + 1), frame), FRAMES, ground)
    REPORT["gaits"][name] = {"한 바퀴에 몸이 나아가는 거리": round(g["go"], 3), "디딘 걸음 폭": g["step"], "디딘 때의 몫": round(g["step"] / g["go"], 3),
                             "땅에 맞춘 양": [round(min(mv), 3), round(max(mv), 3)]}


def still(name, n, rot, h, hip_f=0.0, feet=None, every=5, wave=None):
    def frame(i):
        w = math.sin(math.tau * i / n)
        r = {k: v.copy() for k, v in rot.items()}
        hh = h
        if wave:
            hh += wave(r, w, math.cos(math.tau * i / n)) or 0.0
        if feet:
            for s, (f, z, pt) in feet.items():
                a, b, c = leg(f, z, hh, pt, hip_f)
                r["thigh." + s], r["shin." + s], r["foot." + s] = rx(a), rx(b), rx(-c)
        return r, (0.0, hh - 0.64, hip_f)
    bake(name, (range(0, n + 1, every), frame), n, lambda i: 0.0)


def fix_anims():
    ad = rig.animation_data
    for t in list(ad.nla_tracks):
        ad.nla_tracks.remove(t)
    for a in list(bpy.data.actions):
        bpy.data.actions.remove(a)
    ad.action = None
    for m in [m for o in bpy.data.objects if o.type == "MESH" for m in o.modifiers]:
        m.show_viewport = True

    # 서기: 숨 쉬듯. 무릎이 1cm 굽었다 펴지고 몸통이 조금 부풂(발은 땅에)
    def breathe(r, w, c):
        r["torso"] = rx(0.02 + 0.014 * w)
        r["head"] = rx(-0.02 - 0.012 * w)
        for s in "LR":
            r["upper_arm." + s] = rx(-0.03 - 0.02 * w)
            r["forearm." + s] = rx(-0.16 - 0.02 * w)
        return -0.0004 * (1 + c)
    still("idle", 60, {}, 0.6398, feet={"L": (0.0, ANKLE, 0.0), "R": (0.0, ANKLE, 0.0)}, wave=breathe)
    gait("move")
    gait("run")

    # 앉기: 민영의 자세 그대로, 땅에 닿게만 내림
    def sit(r, w, c):
        r["torso"] = rx(0.035 + 0.017 * w)
    rest = {"thigh.L": rx(-1.361), "thigh.R": rx(-1.361), "shin.L": rx(-0.209), "shin.R": rx(-0.209), "foot.L": rx(0.14), "foot.R": rx(0.14)}
    for s in "LR":
        rest["upper_arm." + s], rest["forearm." + s] = rx(-0.593), rx(-0.349)
    still("rest", 60, rest, 0.21, wave=sit)

    # 허리 숙여 일하기(오프닝의 물꼬): 무릎을 굽히고 두 손을 앞의 땅으로
    def work(r, w, c):
        for s, k in (("L", 1), ("R", -1)):
            r["upper_arm." + s] = rx(-1.12 + 0.12 * w * k)
            r["forearm." + s] = rx(-0.35 - 0.12 * w * k)
        r["torso"] = rx(0.86 + 0.03 * c)
    still("work", 30, {"head": rx(-0.30)}, 0.46, hip_f=-0.10, feet={"L": (0.12, ANKLE, 0.0), "R": (-0.10, ANKLE + 0.03, -0.25)}, every=3, wave=work)

    # 쌍안경, 사진기 들기: 두 손을 눈앞으로. 코드가 팔만 가져다 씀
    up = {}
    for s, sx in (("L", -1), ("R", 1)):
        up["upper_arm." + s], up["forearm." + s] = arm_to(s, Vector((0.085 * sx, -0.265, 1.255)), Vector((0.8 * sx, -0.1, -0.7)))
    still("binoc", 2, up, 0.6398, feet={"L": (0.0, ANKLE, 0.0), "R": (0.0, ANKLE, 0.0)}, every=2)
    pose({})


def export(path):
    for t in rig.animation_data.nla_tracks:
        t.mute = False
    bpy.ops.object.select_all(action="DESELECT")
    for o in bpy.data.objects:
        if o.type in ("MESH", "ARMATURE"):
            o.hide_set(False)
            o.select_set(True)
    bpy.ops.export_scene.gltf(filepath=path, export_format="GLB", use_selection=True, export_yup=True, export_apply=False,
                              export_animations=True, export_animation_mode="NLA_TRACKS", export_force_sampling=True, export_frame_range=False,
                              export_optimize_animation_size=True, export_texcoords=False, export_normals=True, export_tangents=False,
                              export_vertex_color="ACTIVE", export_all_vertex_colors=False, export_active_vertex_color_when_no_material=True,
                              export_skins=True, export_def_bones=False, export_morph=False, export_lights=False, export_cameras=False)


bpy.context.scene.render.fps = 30
fix_bones()
fix_mesh()
fix_anims()
REPORT["verts"] = {o.name: len(o.data.vertices) for o in bpy.data.objects if o.type == "MESH"}
export(ARGS["glb"])
if "blend" in ARGS:
    bpy.ops.wm.save_as_mainfile(filepath=ARGS["blend"])
if "report" in ARGS:
    with open(ARGS["report"], "w", encoding="utf-8") as fh:
        json.dump(REPORT, fh, ensure_ascii=False, indent=1)
print("KEEPER", json.dumps(REPORT, ensure_ascii=False))
