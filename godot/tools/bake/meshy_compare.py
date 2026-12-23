"""glb 여럿의 다섯 몸짓을 한 장에 세워 견줌. 화면 없는 블렌더로 그림(창이 안 뜸).

    blender -b --factory-startup --python-exit-code 1 --python meshy_compare.py -- 나올.png 가.glb 나.glb ...
    맨 앞에 --pair 를 붙이면 서 있는 모습만 크게 나란히
    --face=x,y,z,반지름 을 붙이면 그 자리(미터, 게임의 축)를 둘레로 얼굴만 크게: 칸 = 정면, 비스듬히, 옆
    줄 = glb, 칸 = idle, feed(가장 깊은 때 둘), alert, move(반 걸음 둘), rest
"""
import math
import sys

import bmesh
import bpy
import mathutils
import numpy as np

args = sys.argv[sys.argv.index("--") + 1:]
PAIR = args[0] == "--pair"
FACE = [float(v) for v in args[0][7:].split(",")] if args[0].startswith("--face=") else None
out, *files = args[1:] if PAIR or FACE else args
SHOTS = [("idle", 0.0), ("feed", 0.25), ("feed", 0.6), ("alert", 0.5), ("move", 0.25), ("move", 0.75), ("rest", 0.5)]
if PAIR or FACE:
    SHOTS = SHOTS[:1]
sc = bpy.context.scene
for o in list(bpy.data.objects):
    bpy.data.objects.remove(o)
sc.render.fps = 30
mat = bpy.data.materials.new("v")
mat.use_nodes = True
nt = mat.node_tree
va = nt.nodes.new("ShaderNodeVertexColor")
bs = next(n for n in nt.nodes if n.type == "BSDF_PRINCIPLED")
nt.links.new(va.outputs["Color"], bs.inputs["Base Color"])
bs.inputs["Roughness"].default_value = 0.9
frozen, big = [], 0.0
for row, f in enumerate(files):
    for a in list(bpy.data.actions):
        bpy.data.actions.remove(a)
    before = set(bpy.data.objects)
    bpy.ops.import_scene.gltf(filepath=f)
    new = [o for o in bpy.data.objects if o not in before]
    body = next(o for o in new if o.type == "MESH" and o.name.startswith("body"))
    holders = [h for o in new for h in (o, getattr(o.data, "shape_keys", None) if o.type == "MESH" else None) if h is not None and h.animation_data]
    for h in holders:
        # 가져오기가 몸짓마다 NLA 줄을 만듦. 하나만 켬
        h.animation_data.action = None
    for col, (clip, u) in enumerate(SHOTS):
        end = 1.0
        for h in holders:
            for tr in h.animation_data.nla_tracks:
                tr.mute = not tr.name.startswith(clip)
                if not tr.mute:
                    end = tr.strips[0].frame_end
        t = u * end
        sc.frame_set(int(t), subframe=t - int(t))
        me = bpy.data.meshes.new_from_object(body.evaluated_get(bpy.context.evaluated_depsgraph_get()))
        me.transform(body.matrix_world)
        me.materials.clear()
        me.materials.append(mat)
        if me.color_attributes:
            me.color_attributes.active_color_index = 0
            me.color_attributes.render_color_index = 0
        co = np.array([v.co[:] for v in me.vertices])
        if col == 0:
            big = max(big, float((co.max(0) - co.min(0)).max()))
        frozen.append((row, col, me))
    for o in new:
        bpy.data.objects.remove(o)
if FACE:
    big = FACE[3] * 2
gx, gz = big * 1.2, big * 1.2
if PAIR:
    frozen = [(0, row, me) for row, _, me in frozen]
TURN = [62] * len(SHOTS)
if FACE:
    TURN = [0, 45, 90]
    for _, _, me in frozen:         # 얼굴 밖은 잘라 이웃 칸을 안 가리게
        bm = bmesh.new()
        bm.from_mesh(me)
        far = [v for v in bm.verts if (v.co - mathutils.Vector((FACE[0], -FACE[2], FACE[1]))).length > FACE[3] * 1.15]
        bmesh.ops.delete(bm, geom=far, context="VERTS")
        bm.to_mesh(me)
        bm.free()
    frozen = [(row, i, me) for row, _, me in frozen for i in range(3)]
for row, col, me in frozen:
    o = bpy.data.objects.new("s", me)
    sc.collection.objects.link(o)
    o.matrix_world = mathutils.Matrix.Translation((col * gx, 0, -row * gz)) @ mathutils.Matrix.Rotation(math.radians(62 if PAIR else TURN[col]), 4, "Z") @ mathutils.Matrix.Translation(
        (-FACE[0], FACE[2], -FACE[1]) if FACE else (0, 0, 0))
COLS, ROWS = (len(files), 1) if PAIR else (len(TURN), len(files))
W, H = COLS * gx, ROWS * gz * (1.05 if PAIR else 1)
cam = bpy.data.objects.new("c", bpy.data.cameras.new("c"))
sc.collection.objects.link(cam)
cam.data.type, cam.data.ortho_scale = "ORTHO", max(W, H)
el = math.radians(12)
mid = mathutils.Vector(((COLS - 1) * gx / 2, 0, -(ROWS - 1) * gz / 2 + (0 if FACE else big * 0.38)))
cam.data.clip_end = 1000
cam.location = mid + mathutils.Vector((0, -math.cos(el), math.sin(el))) * big * 20
cam.data.clip_start = 0.001
cam.rotation_euler = (math.pi / 2 - el, 0, 0)
sc.camera = cam
sun = bpy.data.objects.new("l", bpy.data.lights.new("l", "SUN"))
sun.data.energy = 3
sun.rotation_euler = (math.radians(50), 0, math.radians(-30))
sc.collection.objects.link(sun)
wd = bpy.data.worlds.new("w")
sc.world = wd
wd.use_nodes = True
wd.node_tree.nodes["Background"].inputs[0].default_value = (0.75, 0.66, 0.58, 1)
sc.view_settings.view_transform = "Standard"
sc.render.resolution_x, sc.render.resolution_y = 2100, int(2100 * H / W)
sc.render.filepath = out
bpy.ops.render.render(write_still=True)
print("견줌 그림: " + out)
