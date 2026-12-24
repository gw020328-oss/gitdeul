#!/usr/bin/env python3
"""사람이 귀로 고르는 쪽을 만듦(GD-46): 종마다 권함과 예비를 나란히, 다듬은 것과 원본, 스펙트로그램.

  python3 -I godot/tools/calls/trim.py --src=<받은 폴더> --all=<쪽 폴더>/다듬은_것
  python3 -I godot/tools/calls/page.py --src=<받은 폴더> --out=<쪽 폴더>

원본은 복사하지 않고 받은 폴더를 가리킴. 쪽 폴더를 옮기면 원본은 안 들림. numpy 와 matplotlib 이 있어야 함.
"""
import argparse
import html
import json
import os
import sys
from urllib.parse import quote

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import spectro  # noqa: E402

HEAD = """<!doctype html><html lang="ko"><meta charset="utf-8"><meta name="viewport" content="width=device-width">
<title>울음 들어보기</title><style>
body{font:16px/1.6 -apple-system,sans-serif;max-width:1000px;margin:24px auto;padding:0 16px;color:#222;background:#fff}
h2{margin:36px 0 4px;border-top:1px solid #ccc;padding-top:16px}.f{display:grid;grid-template-columns:repeat(auto-fit,minmax(280px,1fr));gap:16px}
.c{border:1px solid #ccc;padding:10px}.use{border:3px solid #2b6b4f}img{width:100%;display:block;margin:6px 0}audio{width:100%;height:36px}
small{color:#555;overflow-wrap:anywhere;display:block}</style>
<h1>울음 들어보기</h1>
<p>굵은 초록 테두리가 앱에 넣은 파일임. "켬"이면 앱에서 울고, "끔"이면 파일만 있고 안 욺.
고른 것은 "큰고니 2", "수달 1 켬", "왜가리 끔"처럼 말해 주면 됨.
아무도 귀로 듣지 못하고 그림과 숫자로만 골랐음. 이 쪽의 소리는 모두 크게 맞춘 것이고 앱에서는 훨씬 작게 남.</p>
"""


def main() -> None:
    ap = argparse.ArgumentParser()
    ap.add_argument("--src", required=True)
    ap.add_argument("--out", required=True)
    a = ap.parse_args()
    with open(os.path.join(HERE, "sources.json"), encoding="utf-8") as f:
        files = json.load(f)["files"]
    with open(os.path.join(HERE, "..", "..", "data", "calls.json"), encoding="utf-8") as f:
        table = json.load(f)["calls"]
    pics = os.path.join(a.out, "그림")
    os.makedirs(pics, exist_ok=True)
    e = html.escape
    rel = os.path.relpath(os.path.abspath(a.src), os.path.abspath(a.out))
    out, last = [HEAD], ""
    for s in files:
        name = f"{s['sp']}_{s['n']}"
        fig, ax = spectro.plt.subplots(figsize=(6, 2.2))
        spectro.draw(ax, spectro.decode(os.path.join(a.out, "다듬은_것", name + ".wav")))
        fig.tight_layout()
        fig.savefig(os.path.join(pics, name + ".png"), dpi=90)
        spectro.plt.close(fig)
        if s["sp"] != last:
            if last:
                out.append("</div>")
            synth = " 끄면 지금의 합성음이 남." if s["sp"] in ("crane", "scopsowl") else ""
            out.append(f"<h2>{e(s['ko'])}: {'켬' if table[s['sp']]['on'] else '끔'}</h2><small>{e(s['sci'])}.{synth}</small><div class=f>")
            last = s["sp"]
        out.append(f"""<div class="c{' use' if s['use'] else ''}"><b>{e(s['ko'])} {s['n']}</b> ({s['rec']}{', 앱에 넣음' if s['use'] else ''})
<div>{e(s['look'])}</div><img src="{quote('그림/' + name + '.png')}" alt="{e(s['ko'])} {s['n']} 스펙트로그램">
다듬은 것 {s['seconds']}초<audio controls preload="none" src="{quote('다듬은_것/' + name + '.wav')}"></audio>
원본 ({s['from']}초부터 잘랐음)<audio controls preload="none" src="{quote(rel + '/' + s['file'])}"></audio>
<small>{e(s['by'] or '쪽에 이름 없음')}. {e(s['license'])}. <a href="{e(s['page'])}">{e(s['page'])}</a></small></div>""")
    out.append("</div></html>\n")
    with open(os.path.join(a.out, "들어보기.html"), "w", encoding="utf-8") as f:
        f.write("\n".join(out))
    print(f"{len(files)}개")


if __name__ == "__main__":
    main()
