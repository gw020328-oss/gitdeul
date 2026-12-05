"""깃들 물건을 처음부터 다시 만든다. 한 줄이면 된다.

  python3 game/demo/tools/blender/build_props.py stream
  python3 game/demo/tools/blender/build_props.py stream --render <그림 폴더>     시안 그림(하나씩 크게, 실제 크기 줄)도 그린다
  python3 game/demo/tools/blender/build_props.py stream --only willow,river_rock 몇 개만 다시 만든다
  python3 game/demo/tools/blender/build_props.py field --web                    웹 판(three.js)이 읽는 묶음 파일도 만든다(웹 판은 얼려 둠)
  python3 game/demo/tools/blender/build_props.py field --pack-only              블렌더 없이 glb 에서 웹 묶음 파일만 다시 만든다
구역: field(겨울 들녘), room(농막의 방), stream(봄 냇가), forest(여름 숲), coast(가을 바닷가)

하는 일
  1. 블렌더를 화면 없이 띄워 props_<구역>.py 의 물건을 만들고 고도 판의 자리 godot/assets/props/<구역>/*.glb 로 바로 뽑는다.
     고도가 들일 때 godot/tools/import/glb_import.gd(프로젝트 기본)를 거친다. .import 파일은 고도의 가져오기(godot/tools/check.sh)가 만든다.
     블렌더의 자리는 BLENDER 환경 변수, 없으면 /opt/homebrew/bin/blender, 그다음 PATH 의 blender.
  2. --web 일 때만: glb 를 읽어 game/demo/models/props_<구역>.js 를 만든다. 지금의 models/*.js 처럼 window 에 자료를 붙이는 한 파일이라
     build.py 가 그대로 묶을 수 있다. 읽는 쪽은 game/demo/js/props3d.js.
     자리는 16비트 정수, 법선은 8비트 정수, 빛깔은 8비트 sRGB 로 줄인다. 무늬 그림은 없다.
  python3 만 쓴다(따로 깔 것 없음).
"""
import base64, json, os, shutil, struct, subprocess, sys

HERE = os.path.dirname(os.path.abspath(__file__))
DEMO = os.path.dirname(os.path.dirname(HERE))
GAME = os.path.dirname(DEMO)
PROPS = os.path.join(os.path.dirname(GAME), 'godot', 'assets', 'props')      # 고도 판의 물건 자리. 원본은 여기 한 곳


def blender_bin():
    for b in (os.environ.get('BLENDER'), '/opt/homebrew/bin/blender', shutil.which('blender'), '/Applications/Blender.app/Contents/MacOS/Blender'):
        if b and os.path.exists(b):
            return b
    sys.exit('블렌더를 찾지 못했다. BLENDER 환경 변수에 자리를 적어 준다.')


# ---------------- glb 읽기 ----------------
CT = {5120: 'b', 5121: 'B', 5122: 'h', 5123: 'H', 5125: 'I', 5126: 'f'}
NC = {'SCALAR': 1, 'VEC2': 2, 'VEC3': 3, 'VEC4': 4}


def read_glb(path):
    data = open(path, 'rb').read()
    assert data[:4] == b'glTF', path
    p, js, binc = 12, None, None
    while p < len(data):
        ln, typ = struct.unpack_from('<I4s', data, p)
        chunk = data[p + 8:p + 8 + ln]
        if typ == b'JSON':
            js = json.loads(chunk)
        elif typ == b'BIN\x00':
            binc = chunk
        p += 8 + ln

    def acc(i):
        a = js['accessors'][i]
        bv = js['bufferViews'][a['bufferView']]
        n, c, ct = a['count'], NC[a['type']], a['componentType']
        size = struct.calcsize('<' + CT[ct])
        stride = bv.get('byteStride') or size * c
        off = bv.get('byteOffset', 0) + a.get('byteOffset', 0)
        out = []
        for k in range(n):
            v = struct.unpack_from('<' + CT[ct] * c, binc, off + k * stride)
            if a.get('normalized'):
                mx = {5121: 255, 5123: 65535, 5120: 127, 5122: 32767}[ct]
                v = tuple(max(-1.0, x / mx) for x in v)
            out.append(v)
        return out

    mi = next((n['mesh'] for n in js['nodes'] if 'mesh' in n and not n.get('name', '').endswith('-colonly')), 0)     # 충돌 모양(-colonly)은 빼고 물건 몸만
    prims = js['meshes'][mi]['primitives']
    P, Nn, Cc, I = [], [], [], []
    for pr in prims:
        base = len(P)
        at = pr['attributes']
        P += acc(at['POSITION'])
        Nn += acc(at['NORMAL'])
        if 'COLOR_0' not in at:
            sys.exit('꼭짓점 빛깔(COLOR_0)이 없다: ' + path)
        cols = acc(at['COLOR_0'])
        Cc += [c[:3] for c in cols]
        I += [base + i[0] for i in acc(pr['indices'])]
    return P, Nn, Cc, I


def to_srgb(x):
    x = max(0.0, min(1.0, x))
    return x * 12.92 if x <= 0.0031308 else 1.055 * x ** (1 / 2.4) - 0.055


def pack(zone):
    src = os.path.join(PROPS, zone)
    man = json.load(open(os.path.join(src, 'manifest.json'), encoding='utf-8'))
    items, rows = {}, []
    for m in man['props']:
        P, N, C, I = read_glb(os.path.join(src, m['id'] + '.glb'))
        ext = max(abs(c) for v in P for c in v) or 1
        sc = ext / 32767
        b64 = lambda fmt, arr: base64.b64encode(struct.pack('<%d%s' % (len(arr), fmt), *arr)).decode()
        p = [int(round(c / sc)) for v in P for c in v]
        n = [max(-127, min(127, int(round(c * 127)))) for v in N for c in v]
        c = [int(round(to_srgb(x) * 255)) for v in C for x in v]
        big = len(P) > 65535
        items[m['id']] = dict(s=sc, p=b64('h', p), n=b64('b', n), c=b64('B', c), i=b64('I' if big else 'H', I), i32=big,
                              tris=len(I) // 3, size=m['size'], name=m['name'])
        kb = sum(len(items[m['id']][k]) for k in ('p', 'n', 'c', 'i')) / 1024
        rows.append((m['id'], m['name'], len(I) // 3, len(P), m['size'], kb))
    out = os.path.join(DEMO, 'models', 'props_%s.js' % zone)
    with open(out, 'w', encoding='utf-8') as f:
        f.write('// 깃들 %s 의 물건. tools/blender/build_props.py 가 godot/assets/props/%s/*.glb 에서 만든다. 손으로 고치지 않는다.\n' % (zone, zone))
        f.write('// 읽는 쪽은 js/props3d.js. 자리 p(16비트, s 를 곱하면 미터), 법선 n(8비트), 빛깔 c(sRGB 8비트), 세모 i.\n')
        f.write('window.GD_PROPS = window.GD_PROPS || {};\nwindow.GD_PROPS[%s] = %s;\n' % (json.dumps(zone), json.dumps(items, ensure_ascii=False, separators=(',', ':'))))
    print('묶음 파일:', os.path.relpath(out, GAME), '%.1f KB' % (os.path.getsize(out) / 1024))
    print('| 물건 | 세모 | 꼭짓점 | 크기 (폭 x 깊이 x 높이, m) | 묶음에서 KB |')
    print('|---|---|---|---|---|')
    for r in rows:
        print('| %s %s | %d | %d | %.1f x %.1f x %.1f | %.1f |' % (r[1], r[0], r[2], r[3], r[4][0], r[4][1], r[4][2], r[5]))


if __name__ == '__main__':
    args = sys.argv[1:]
    if not args:
        sys.exit(__doc__)
    zone = args[0]
    if '--pack-only' not in args:
        cmd = [blender_bin(), '--background', '--factory-startup', '--python', os.path.join(HERE, 'make_props.py'), '--', zone,
               os.path.join(PROPS, zone)]
        if '--render' in args:
            cmd += ['--render', os.path.abspath(args[args.index('--render') + 1])]
        if '--only' in args:
            cmd += ['--only', args[args.index('--only') + 1]]
        r = subprocess.run(cmd, capture_output=True, text=True)
        for line in r.stdout.splitlines():
            if line.startswith(('물건', '그림')) or 'Error' in line or 'Traceback' in line:
                print(line)
        if r.returncode != 0 or 'Traceback' in r.stdout + r.stderr:
            print(r.stderr[-3000:])
            sys.exit('블렌더에서 실패했다')
    if '--web' in args or '--pack-only' in args:
        pack(zone)
