"""받은 glb 를 화면 없는 블렌더로 읽어 세모를 줄이고 꼭짓점마다 빛깔을 읽어 npz 로 냄. meshy_in.sh 가 부름.

    blender -b --factory-startup --python-exit-code 1 --python meshy_in_blend.py -- 받은.glb 나올.npz 세모수

npz: pos(앞뒤와 크기는 받은 그대로, 위가 +Y), tri, rgb(sRGB 0~1), full(줄이기 전의 세모 수)
빛깔은 줄인 뒤의 꼭짓점에서 원래 그물의 가장 가까운 곳을 찾아 그 자리의 무늬 그림에서 읽음. 줄이면서 무늬 자리(UV)가 틀어져도 빛깔이 안 틀어짐
"""
import sys

import bpy
import numpy as np
from mathutils.bvhtree import BVHTree

src, out, want = sys.argv[sys.argv.index("--") + 1:][:3]
want = int(want)
for o in list(bpy.data.objects):
    bpy.data.objects.remove(o)
bpy.ops.import_scene.gltf(filepath=src)
obs = [o for o in bpy.context.scene.objects if o.type == "MESH" and not o.hide_get()]
if not obs:
    raise SystemExit("그물이 없음")
bpy.context.view_layer.update()

images = {}


def image_of(mat):
    """재질의 바탕빛 그림(높이, 너비, 3)과 바탕빛 곱(sRGB)"""
    if mat is None or not mat.use_nodes:
        return None, (0.6, 0.6, 0.6)
    bsdf = next((n for n in mat.node_tree.nodes if n.type == "BSDF_PRINCIPLED"), None)
    if bsdf is None:
        return None, (0.6, 0.6, 0.6)
    sock, seen = bsdf.inputs["Base Color"], []
    todo = [l.from_node for l in sock.links]
    while todo:
        n = todo.pop()
        if n in seen:
            continue
        seen.append(n)
        if n.type == "TEX_IMAGE" and n.image:
            im = n.image
            if im.name not in images:
                w, h = im.size
                images[im.name] = np.array(im.pixels[:], np.float32).reshape(h, w, im.channels)[:, :, :3]
            return images[im.name], (1, 1, 1)
        todo += [l.from_node for i in n.inputs for l in i.links]
    c = np.array(sock.default_value[:3])
    return None, tuple(np.where(c < 0.0031308, c * 12.92, 1.055 * np.maximum(c, 1e-9) ** (1 / 2.4) - 0.055))


# 원래 그물: 세모마다 꼭짓점 자리, 무늬 자리, 재질
V, T, UVS, COL, LOOK = [], [], [], [], []
base = 0
for o in obs:
    me = o.evaluated_get(bpy.context.evaluated_depsgraph_get()).to_mesh()
    me.calc_loop_triangles()
    mw = np.array(o.matrix_world)
    v = np.empty(len(me.vertices) * 3)
    me.vertices.foreach_get("co", v)
    V.append(v.reshape(-1, 3) @ mw[:3, :3].T + mw[:3, 3])
    n = len(me.loop_triangles)
    t, lo, mi = np.empty(n * 3, int), np.empty(n * 3, int), np.empty(n, int)
    me.loop_triangles.foreach_get("vertices", t)
    me.loop_triangles.foreach_get("loops", lo)
    me.loop_triangles.foreach_get("material_index", mi)
    T.append(t.reshape(-1, 3) + base)
    base += len(me.vertices)
    uv = np.zeros((n, 3, 2))
    if me.uv_layers.active:
        a = np.empty(len(me.loops) * 2)
        me.uv_layers.active.data.foreach_get("uv", a)
        uv = a.reshape(-1, 2)[lo].reshape(-1, 3, 2)
    UVS.append(uv)
    ca = me.color_attributes.active_color or (me.color_attributes[0] if len(me.color_attributes) else None)
    col = np.full((n, 3, 3), np.nan)
    if ca is not None:
        a = np.empty(len(ca.data) * 4)
        ca.data.foreach_get("color_srgb", a)
        col = a.reshape(-1, 4)[t if ca.domain == "POINT" else lo][:, :3].reshape(-1, 3, 3)
    COL.append(col)
    looks = [image_of(m) for m in o.material_slots.keys() and [s.material for s in o.material_slots]] or [(None, (0.6, 0.6, 0.6))]
    LOOK += [looks[min(k, len(looks) - 1)] for k in mi]
V, T, UVS, COL = np.concatenate(V), np.concatenate(T), np.concatenate(UVS), np.concatenate(COL)
full = len(T)
bvh = BVHTree.FromPolygons(V.tolist(), T.tolist())

# 한 덩어리로 잇고(무늬 이음새에서 갈라진 꼭짓점을 붙임) 줄임
me = bpy.data.meshes.new("in")
me.from_pydata(V.tolist(), [], T.tolist())
ob = bpy.data.objects.new("in", me)
bpy.context.scene.collection.objects.link(ob)
span = float((V.max(0) - V.min(0)).max())
m = ob.modifiers.new("weld", "WELD")
m.merge_threshold = span * 1e-4
if full > want:
    m = ob.modifiers.new("dec", "DECIMATE")
    m.ratio = want / full
    m.use_collapse_triangulate = True
ev = ob.evaluated_get(bpy.context.evaluated_depsgraph_get()).to_mesh()
ev.calc_loop_triangles()
P = np.array([v.co[:] for v in ev.vertices])
F = np.array([t.vertices[:] for t in ev.loop_triangles])

rgb = np.zeros((len(P), 3))
for i, p in enumerate(P):
    q, _, k, _ = bvh.find_nearest(p.tolist())
    a, b, c = V[T[k]]
    q = np.array(q)
    e0, e1, e2 = b - a, c - a, q - a
    d00, d01, d11, d20, d21 = e0 @ e0, e0 @ e1, e1 @ e1, e2 @ e0, e2 @ e1
    den = d00 * d11 - d01 * d01
    w = np.array([1, 1, 1]) / 3 if abs(den) < 1e-20 else np.array([0, (d11 * d20 - d01 * d21) / den, (d00 * d21 - d01 * d20) / den])
    w[0] = 1 - w[1] - w[2]
    w = np.clip(w, 0, 1)
    w /= w.sum()
    im, flat = LOOK[k]
    if im is not None:
        u = w @ UVS[k]
        h, wd = im.shape[:2]
        rgb[i] = im[int(u[1] % 1.0 * h) % h, int(u[0] % 1.0 * wd) % wd]
    elif not np.isnan(COL[k]).any():
        rgb[i] = w @ COL[k]
    else:
        rgb[i] = flat
pos = np.stack([P[:, 0], P[:, 2], -P[:, 1]], 1)          # 블렌더(위 +Z)에서 glb(위 +Y)로
np.savez(out, pos=pos, tri=F, rgb=np.clip(rgb, 0, 1), full=full)
print("줄임: 세모 %d -> %d, 꼭짓점 %d, 무늬 그림 %d장" % (full, len(F), len(P), len(images)))
