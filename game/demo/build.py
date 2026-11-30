# 깃들 데모를 묶는다.
#   python3 demo/build.py
#   python3 demo/build.py --gpu     WebGPURenderer 시험판을 배포_대기/gh-pages_gpu.html 로 묶는다(깃들_데모.html 은 그대로)
#
# 하는 일
#   1. demo_content/ 의 자료(zones.json, species.json, news.json)를 demo/js/content_data.js 로 옮긴다.
#      내용 자료를 고친 뒤에는 이 스크립트를 다시 돌려야 게임에 반영된다.
#   2. demo/index.html 과 그 안의 파일들을 한 파일로 묶어, 이 폴더의 위에 '깃들_데모.html' 을 만든다.
#      그 파일 하나만 내려받아 더블클릭하면 돈다. three.js 만 인터넷(CDN)에서 불러온다.
#      three.js(r187)는 index.html 의 LIBS 자리에서 import map 과 모듈로 불러온다. 그 자리는 그대로 옮긴다.
#      게임 코드는 그 뒤에 돌아야 해서 모듈 스크립트(type="module")로 넣는다. 파일 안에서 import 를 쓰지 않으므로
#      더블클릭(file://)으로 열어도 돈다. index.html 의 GAME 자리에는 type="gd-game" 으로 적혀 있다.
#      나뉜 파일로 열 때 그 아래의 스크립트가 차례대로 하나씩 불러오게 하려는 것이다.
import io, json, os, re, sys

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(HERE)
OUT = os.path.join(ROOT, "깃들_데모.html")


def read(path):
    return io.open(path, encoding="utf-8").read()


def write(path, text):
    io.open(path, "w", encoding="utf-8").write(text)


# ---------- 1. 내용 자료 ----------
content = {}
cdir = os.path.join(ROOT, "demo_content")
for name, key in (("zones.json", "zones"), ("species.json", "species"), ("news.json", "news")):
    p = os.path.join(cdir, name)
    if not os.path.exists(p):
        print("없음:", name, "(바탕 자료로 돈다)")
        continue
    data = json.loads(read(p))
    content[key] = data.get(key, [])
    if key == "zones" and "intruders" in data:
        content["intruders"] = data["intruders"]
js = "/* build.py 가 demo_content/ 에서 만든 파일이다. 손으로 고치지 않는다. */\nwindow.GD_CONTENT = " + (
    json.dumps(content, ensure_ascii=False, separators=(",", ":")) if content else "null") + ";\n"
write(os.path.join(HERE, "js", "content_data.js"), js)
print("내용 자료: 구역 %d, 이웃 %d, 소식 %d" % (len(content.get("zones", [])), len(content.get("species", [])), len(content.get("news", []))))

# ---------- 2. 한 파일로 묶기 ----------
html = read(os.path.join(HERE, "index.html"))


def inline_css(m):
    return "<style>\n" + read(os.path.join(HERE, m.group(1))) + "</style>"


html, n = re.subn(r'<link rel="stylesheet" href="([^"]+)">', inline_css, html)
assert n == 1, "css"

a, b = html.index("<!--GAME-->"), html.index("<!--/GAME-->")
game = html[a:b]
parts = []
srcs = re.findall(r'<script type="gd-game" src="([^"]+)"></script>', game)
assert len(srcs) == game.count("<script"), "GAME 자리의 스크립트는 모두 type=\"gd-game\" src=\"...\" 꼴이어야 한다"
for src in srcs:
    p = os.path.normpath(os.path.join(HERE, src))
    if not os.path.exists(p):
        print("없음:", src, "(빼고 묶는다)")
        continue
    code = read(p).replace("</script", "<\\/script")
    parts.append('<script type="module">/* %s */\n%s\n</script>' % (os.path.basename(src), code))
html = html[:a] + "\n".join(parts) + "\n" + html[b + len("<!--/GAME-->"):]
html = html.replace("<title>깃들 데모</title>", "<title>깃들 데모</title>\n<!-- demo/build.py 가 만든 파일이다. 고칠 때는 demo/ 의 파일을 고치고 다시 묶는다. -->")
if "--gpu" not in sys.argv:
    write(OUT, html)
    print("만든 파일:", OUT, "(%.1f MB)" % (os.path.getsize(OUT) / 1e6))
else:
    # ---------- 3. WebGPURenderer 시험판 (python3 demo/build.py --gpu) ----------
    # index_gpu.html 이 하는 일(LIBS 자리를 three.webgpu.js 로 바꿔 끼우기)을 묶을 때 미리 해 둔다.
    # 화면 왼쪽 아래에 시험판 표시와 지금 쓰는 길(WebGPU 또는 WebGL 2)을 보여 준다. 깃들_데모.html 은 건드리지 않는다.
    B = "https://cdn.jsdelivr.net/npm/three@0.187.0/"
    libs = """<!--LIBS-->
<script type="importmap">
{ "imports": { "three": "%sbuild/three.webgpu.js", "three/webgpu": "%sbuild/three.webgpu.js", "three/tsl": "%sbuild/three.tsl.js", "three/addons/": "%sexamples/jsm/" } }
</script>
<script type="module" onerror="document.getElementById('err').textContent='3D 라이브러리(three.js)를 불러오지 못했어요. 인터넷에 연결돼 있는지 확인해 주세요.'">
import * as THREE from 'three';
import { bloom } from 'three/addons/tsl/display/BloomNode.js';
window.THREE = Object.assign({}, THREE, { bloom });
window.GD_GPU = /gl2/.test(location.hash) ? 'gl2' : 'gpu';
</script>
<div id="gputag" style="position:fixed;left:10px;bottom:6px;z-index:30;font:11px ui-monospace,Menlo,monospace;color:#fff;background:rgba(40,60,50,.72);padding:3px 8px;border-radius:8px;pointer-events:none">WebGPU 시험판</div>
<script>setInterval(function () { var w = window.GD && GD.w3, e = document.getElementById('gputag'); if (w && w.backend && e) e.textContent = 'WebGPU 시험판 · ' + (w.backend === 'webgpu' ? 'WebGPU 로 그리는 중' : 'WebGL 2 로 그리는 중 (이 브라우저는 WebGPU 가 안 됨)'); }, 1000);</script>
<!--/LIBS-->""" % (B, B, B, B)
    a, b = html.index("<!--LIBS-->"), html.index("<!--/LIBS-->") + len("<!--/LIBS-->")
    html = (html[:a] + libs + html[b:]).replace("<title>깃들 데모</title>", "<title>깃들 데모 (WebGPU 시험판)</title>")
    gout = os.path.join(ROOT, "배포_대기", "gh-pages_gpu.html")
    os.makedirs(os.path.dirname(gout), exist_ok=True)
    write(gout, html)
    print("만든 파일:", gout, "(%.1f MB)" % (os.path.getsize(gout) / 1e6))
