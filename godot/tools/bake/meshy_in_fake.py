#!/usr/bin/env python3
"""받은 파일이 없을 때 meshy_in.sh 를 시험할 대역을 지음.

    python3 meshy_in_fake.py crane 나올.glb      두루미의 선 자세 하나(무늬 그림 있음, 크기와 앞은 웹 판 그대로)
    blender -b --factory-startup --python-exit-code 1 --python meshy_in_fake.py -- otter 나올.glb
        간단한 모형의 조각들을 한 덩어리로 잇고(다시 그물 짜기) 크기와 앞을 일부러 틀어 놓은 것. 빛깔은 꼭짓점에
"""
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
ARGS = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else sys.argv[1:]


def crane(sp, out):
    import base64
    import numpy as np
    from glb_lib import ARRAY_BUFFER, ELEMENT_ARRAY_BUFFER, FLOAT, GLB, USHORT
    from meshy_to_glb import SPECIES, dec, load_js
    d = load_js(SPECIES[sp]["js"])
    g = GLB()
    p = dec(d["poses"]["stand"]["p"], np.int16).astype(float).reshape(-1, 3) * d["scale"]
    uv = dec(d["uv"], np.uint16).astype(float).reshape(-1, 2) / 65535
    m = g.material("m", texture=g.texture(base64.b64decode(d["tex"].split(",", 1)[1])))
    at = {"POSITION": g.accessor(p, FLOAT, "VEC3", ARRAY_BUFFER, minmax=True), "TEXCOORD_0": g.accessor(uv, FLOAT, "VEC2", ARRAY_BUFFER)}
    ia = g.accessor(dec(d["idx"], np.uint16), USHORT, "SCALAR", ELEMENT_ARRAY_BUFFER)
    g.meshes = [{"name": "Mesh1", "primitives": [{"attributes": at, "indices": ia, "material": m, "mode": 4}]}]
    g.nodes = [{"name": "Mesh1", "mesh": 0}]
    open(out, "wb").write(g.pack())


def blob(sp, out):
    import bpy
    from mathutils.bvhtree import BVHTree
    for o in list(bpy.data.objects):
        bpy.data.objects.remove(o)
    bpy.ops.import_scene.gltf(filepath=os.path.join(HERE, "..", "..", "assets", "animals", sp + ".glb"))
    src = next(o for o in bpy.data.objects if o.type == "MESH" and o.name.startswith("body"))
    me = bpy.data.meshes.new_from_object(src)           # 쉬는 자세
    ob = bpy.data.objects.new("Mesh1", me)
    bpy.context.scene.collection.objects.link(ob)
    size = max(ob.dimensions) or 1
    ob.modifiers.new("w", "WELD").merge_threshold = size * 1e-4
    s = ob.modifiers.new("s", "SOLIDIFY")               # 종이처럼 얇은 막과 지느러미에 두께를
    s.thickness = size * 0.012
    s.offset = 0
    r = ob.modifiers.new("r", "REMESH")
    r.mode, r.voxel_size = "VOXEL", size * 0.007
    done = bpy.data.meshes.new_from_object(ob.evaluated_get(bpy.context.evaluated_depsgraph_get()))
    ob.modifiers.clear()
    ob.data = done
    # 빛깔은 원래 조각의 가장 가까운 세모에서
    tree = BVHTree.FromPolygons([v.co[:] for v in me.vertices], [f.vertices[:] for f in me.polygons])
    was = me.color_attributes[0]
    now = done.color_attributes.new("Color", "FLOAT_COLOR", "POINT")
    for v in done.vertices:
        f = me.polygons[tree.find_nearest(v.co)[2]]
        now.data[v.index].color = was.data[f.vertices[0] if was.domain == "POINT" else f.loop_start].color
    done.color_attributes.active_color = now
    ob.rotation_euler[2] = 1.5707963                    # 앞을 옆으로 틀고 크기를 1.9 로
    ob.scale = [1.9 / size] * 3
    bpy.ops.object.select_all(action="DESELECT")
    ob.select_set(True)
    bpy.ops.export_scene.gltf(filepath=out, use_selection=True, export_apply=True, export_animations=False, export_skins=False,
                              export_vertex_color="ACTIVE", export_all_vertex_colors=True)


(crane if ARGS[0] in ("crane", "stork", "swan") else blob)(ARGS[0], ARGS[1])
