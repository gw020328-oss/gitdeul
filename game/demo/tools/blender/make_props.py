"""블렌더 안에서 물건을 만들어 glb 로 뽑고, 원하면 시안 그림을 그린다.
보통은 이 파일을 직접 부르지 않고 build_props.py 를 부른다(블렌더를 부르고 묶음 파일까지 만든다).

  blender --background --factory-startup --python make_props.py -- field <glb 폴더> [--render <그림 폴더>] [--only id,id]
"""
import sys, os, json, math, importlib

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import bpy
from mathutils import Vector
import kit
from palette import ZONES

argv = sys.argv[sys.argv.index('--') + 1:] if '--' in sys.argv else []
zone, out = argv[0], argv[1]
render_dir = argv[argv.index('--render') + 1] if '--render' in argv else None
only = set(argv[argv.index('--only') + 1].split(',')) if '--only' in argv else None
mod = importlib.import_module('props_' + zone)
os.makedirs(out, exist_ok=True)

kit.reset()
built, manifest = [], []
for row in mod.PROPS:
    pid, fn, label = row[:3]
    use = row[3] if len(row) > 3 else ''
    if only and pid not in only:
        continue
    col = bpy.data.collections.new(pid)
    bpy.context.scene.collection.children.link(col)
    lc = bpy.context.view_layer.layer_collection.children[pid]
    bpy.context.view_layer.active_layer_collection = lc
    ob = fn()
    path = os.path.join(out, pid + '.glb')
    kit.export_glb(ob, path)
    lo, hi = kit.bounds(ob)
    bad = kit.check(ob)
    info = dict(id=pid, name=label, use=use, tris=kit.tris(ob), verts=len(ob.data.vertices), glbKB=round(os.path.getsize(path) / 1024, 1),
                size=[round(hi[0] - lo[0], 2), round(hi[1] - lo[1], 2), round(hi[2] - lo[2], 2)],
                colliders=list(ob.get('gd_colliders', [])), perches=[list(v) for v in ob.get('gd_perches', [])], source='깃들 팀이 블렌더 스크립트로 만듦 (game/demo/tools/blender/props_%s.py)' % zone,
                license='팀 저작물. 바깥 그림이나 모형을 쓰지 않음', technical_checks_passed=not bad, problems=bad)
    if bad:
        print('확인 필요', pid, bad)
    manifest.append(info)
    built.append((pid, ob, label))
    print('물건', pid, info['tris'], '세모', info['size'], 'm', info['glbKB'], 'KB')
mp = os.path.join(out, 'manifest.json')
if only and os.path.exists(mp):        # 몇 개만 다시 만들 때는 나머지의 기록을 지킨다
    old = {d['id']: d for d in json.load(open(mp, encoding='utf-8'))['props']}
    old.update({d['id']: d for d in manifest})
    manifest = [old[r[0]] for r in mod.PROPS if r[0] in old]
json.dump(dict(zone=zone, props=manifest), open(mp, 'w', encoding='utf-8'), ensure_ascii=False, indent=1)

if not render_dir:
    sys.exit(0)

# ---------------- 시안 그림 ----------------
os.makedirs(render_dir, exist_ok=True)
PAL = dict(ZONES['field'], **ZONES[zone])        # 방처럼 하늘이 없는 묶음은 들녘의 빛을 빌린다
sc = bpy.context.scene
sc.render.engine = 'BLENDER_EEVEE'
sc.eevee.taa_render_samples = 48
sc.view_settings.view_transform = 'Standard'
sc.view_settings.look = 'None'
sc.render.film_transparent = False


def matte(name, hexc):
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    b = m.node_tree.nodes['Principled BSDF']
    b.inputs['Base Color'].default_value = kit.lin(kit.hexrgb(hexc)) + (1,)
    b.inputs['Roughness'].default_value = 1.0
    return m


# 바탕: 따뜻한 종이빛 바닥과 뒷벽(둥글게 이어서 경계가 보이지 않게)
bpy.ops.mesh.primitive_plane_add(size=1)
floor = bpy.context.active_object
floor.scale = (400, 400, 1)
floor.data.materials.append(matte('floor', '#E9DECB'))
world = bpy.data.worlds.new('w')
sc.world = world
world.use_nodes = True
nt = world.node_tree
bg = nt.nodes['Background']
bg.inputs['Color'].default_value = kit.lin(kit.hexrgb('#D9D2E2')) + (1,)       # 그늘에 스미는 연보랏빛
bg.inputs['Strength'].default_value = 0.85
bg2 = nt.nodes.new('ShaderNodeBackground')                                     # 사진기에는 바닥과 같은 종이빛으로 보인다
bg2.inputs['Color'].default_value = kit.lin(kit.hexrgb('#E9DECB')) + (1,)
lp, mx = nt.nodes.new('ShaderNodeLightPath'), nt.nodes.new('ShaderNodeMixShader')
nt.links.new(lp.outputs['Is Camera Ray'], mx.inputs[0])
nt.links.new(bg.outputs[0], mx.inputs[1])
nt.links.new(bg2.outputs[0], mx.inputs[2])
nt.links.new(mx.outputs[0], nt.nodes['World Output'].inputs['Surface'])

sun_d = bpy.data.lights.new('sun', 'SUN')
sun_d.energy = 3.2
sun_d.color = kit.lin(kit.hexrgb(PAL['sun_day']))
sun_d.angle = math.radians(6)
sun = bpy.data.objects.new('sun', sun_d)
sc.collection.objects.link(sun)
sun.rotation_euler = (math.radians(58), 0, math.radians(-38))      # 왼쪽 앞 위에서 낮게

cam_d = bpy.data.cameras.new('cam')
cam = bpy.data.objects.new('cam', cam_d)
sc.collection.objects.link(cam)
sc.camera = cam


def aim(target, direction, dist):
    cam.location = target + direction.normalized() * dist
    cam.rotation_euler = (target - cam.location).to_track_quat('-Z', 'Y').to_euler()


def show_only(obs):
    for pid, ob, _ in built:
        ob.hide_render = ob not in obs
        for c in ob.children:           # 충돌 모양은 그리지 않는다
            c.hide_render = True


# 하나씩 크게
cam_d.type = 'PERSP'
cam_d.lens = 50
sc.render.resolution_x = sc.render.resolution_y = 900
for pid, ob, label in built:
    show_only([ob])
    lo, hi = kit.bounds(ob)
    c = Vector(((lo[0] + hi[0]) / 2, (lo[1] + hi[1]) / 2, (lo[2] + hi[2]) / 2))
    r = (Vector(hi) - Vector(lo)).length / 2
    fov = 2 * math.atan(36 / 2 / cam_d.lens)
    aim(c, Vector((0.62, -1.0, 0.5)), r / math.sin(fov / 2) * 0.98)
    sc.render.filepath = os.path.join(render_dir, pid + '.png')
    bpy.ops.render.render(write_still=True)

# 실제 크기로 줄 세우기
show_only([b[1] for b in built])
x = 0.0
for pid, ob, label in built:
    lo, hi = kit.bounds(ob)
    ob.location = (x - lo[0], 0, 0)
    x += (hi[0] - lo[0]) + 0.7
cam_d.type = 'ORTHO'
sc.render.resolution_x, sc.render.resolution_y = 2600, 900
H = max(kit.bounds(b[1])[1][2] for b in built)
cam_d.ortho_scale = max(x + 0.5, H * 2600 / 900 * 1.1)
aim(Vector((x / 2 - 0.35, 0, H * 0.48)), Vector((0.0, -1.0, 0.16)), 60)
sc.render.filepath = os.path.join(render_dir, '_lineup.png')
bpy.ops.render.render(write_still=True)
print('그림', render_dir)
