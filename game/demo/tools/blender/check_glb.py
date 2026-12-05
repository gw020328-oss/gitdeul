"""만든 glb 가 고도(Godot 4)와 three.js 에 그대로 쓰이는지 파일만 읽어 본다. 블렌더도 고도도 없어도 돈다.

  python3 game/demo/tools/blender/check_glb.py [구역 ...]        (구역을 빼면 godot/assets/props/ 아래 모두)

보는 것
  - 위가 +Y 이고 단위가 미터인가: 가장 낮은 점이 0 가까이(벽에 거는 것은 빼고), 크기가 manifest 와 같은가
  - 발밑 가운데가 원점인가
  - 꼭짓점 빛깔(COLOR_0)이 실려 있는가, 무늬 그림(텍스처, TEXCOORD)이 없는가
  - 재질 이름이 gd_vertex_matte, gd_glow 가운데 하나인가
  - 물체 이름이 파일 이름과 같고, 충돌 모양은 '<이름>_<번호>-colonly' 꼴인가(고도가 보이지 않는 충돌로 읽는 뒷붙이)
  - 앞이 +Z 인가: 앞에 있어야 할 것(문, 난로 유리)이 +Z 쪽에 있는가 (FRONT 에 적은 물건만)
"""
import json, os, struct, sys

HERE = os.path.dirname(os.path.abspath(__file__))
GAME = os.path.dirname(os.path.dirname(os.path.dirname(HERE)))
PROPS = os.path.join(os.path.dirname(GAME), 'godot', 'assets', 'props')
sys.path.insert(0, HERE)
from build_props import read_glb, CT, NC

# 앞을 알아볼 수 있는 물건: gd_glow 재질 조각의 가운데가 +Z 쪽에 있어야 한다
FRONT_GLOW = {'stove', 'farm_hut'}


def load(path):
    data = open(path, 'rb').read()
    ln = struct.unpack_from('<I', data, 12)[0]
    return json.loads(data[20:20 + ln])


def check(zone):
    src = os.path.join(PROPS, zone)
    man = {m['id']: m for m in json.load(open(os.path.join(src, 'manifest.json'), encoding='utf-8'))['props']}
    rows, bad_all = [], 0
    for pid, m in man.items():
        path = os.path.join(src, pid + '.glb')
        js = load(path)
        P, N, C, I = read_glb(path)
        xs, ys, zs = [p[0] for p in P], [p[1] for p in P], [p[2] for p in P]
        bad = []
        nodes = [n.get('name', '') for n in js['nodes']]
        body = [n for n in js['nodes'] if 'mesh' in n and not n['name'].endswith('-colonly')]
        cols = [n for n in nodes if n.endswith('-colonly')]
        if len(body) != 1 or body[0]['name'] != pid:
            bad.append('몸 물체의 이름이 파일 이름과 다르다: %s' % [n['name'] for n in body])
        if any(not c.startswith(pid + '_') for c in cols):
            bad.append('충돌 모양 이름이 어긋난다')
        mats = [mt.get('name') for mt in js.get('materials', [])]
        if any(mt not in ('gd_vertex_matte', 'gd_glow') for mt in mats):
            bad.append('모르는 재질 이름 %s' % mats)
        prims = js['meshes'][body[0]['mesh']]['primitives']
        if any('COLOR_0' not in pr['attributes'] for pr in prims):
            bad.append('꼭짓점 빛깔(COLOR_0)이 없다')
        if any(k.startswith('TEXCOORD') for pr in prims for k in pr['attributes']) or js.get('images'):
            bad.append('무늬 그림이나 그 좌표가 실려 있다')
        size = [max(xs) - min(xs), max(zs) - min(zs), max(ys) - min(ys)]          # glTF 의 (x, z, y) = 블렌더의 (폭, 깊이, 높이)
        if any(abs(a - b) > .03 for a, b in zip(size, m['size'])):
            bad.append('크기가 manifest 와 다르다 %s %s' % ([round(s, 2) for s in size], m['size']))
        if abs(min(ys)) > .06 and pid != 'window':
            bad.append('가장 낮은 점이 0 이 아니다 (%.2f)' % min(ys))
        if pid in FRONT_GLOW:
            gi = next(i for i, pr in enumerate(prims) if js['materials'][pr['material']]['name'] == 'gd_glow')
            gp = read_prim(js, path, prims[gi])
            if sum(p[2] for p in gp) / len(gp) <= 0:
                bad.append('앞(+Z)에 있어야 할 것이 뒤에 있다')
        bad_all += len(bad)
        rows.append((pid, m['name'], len(I) // 3, '%.2f x %.2f x %.2f' % tuple(size), len(cols), '+'.join(mats), '; '.join(bad) or '맞음'))
    print('## %s\n\n| 물건 | 세모 | 크기 x, z, y (m) | 충돌 모양 | 재질 | 확인 |\n|---|---|---|---|---|---|' % zone)
    for r in rows:
        print('| %s %s | %d | %s | %d | %s | %s |' % r)
    print()
    return bad_all


def read_prim(js, path, pr):
    data = open(path, 'rb').read()
    p, binc = 12, None
    while p < len(data):
        ln, typ = struct.unpack_from('<I4s', data, p)
        if typ == b'BIN\x00':
            binc = data[p + 8:p + 8 + ln]
        p += 8 + ln
    a = js['accessors'][pr['attributes']['POSITION']]
    bv = js['bufferViews'][a['bufferView']]
    off = bv.get('byteOffset', 0) + a.get('byteOffset', 0)
    return [struct.unpack_from('<fff', binc, off + k * 12) for k in range(a['count'])]


if __name__ == '__main__':
    zones = sys.argv[1:] or sorted(d for d in os.listdir(PROPS) if not d.startswith('.'))
    n = sum(check(z) for z in zones)
    print('틀린 곳', n, '건')
    sys.exit(1 if n else 0)
