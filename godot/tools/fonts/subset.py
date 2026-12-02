#!/usr/bin/env python3
"""글꼴 줄이기(G7). 앱에 넣을 한글 글꼴 셋을 쓰는 글자만 남겨 줄임.

남기는 글자
  - 자주 쓰는 한글 2,350자(KS X 1001 완성형. euc-kr 의 B0A1~C8FE)
  - 내용 JSON(data/)과 고도 스크립트(.gd)에 나오는 모든 글자
  - 영어, 숫자, 문장 부호(ASCII), 가운뎃점 등 화면에 쓰는 기호
이름 짓기 칸에 이 밖의 글자를 쓰면 고도의 대체 글꼴(시스템 글꼴)로 넘어감.

쓰는 법(저장소 맨 위에서)
  python3 godot/tools/fonts/subset.py --chars-only          # 남길 글자만 세어 chars.txt 로 씀(fonttools 없이 됨)
  python3 godot/tools/fonts/subset.py --src=<받은 글꼴 폴더>  # fonttools 의 pyftsubset 으로 줄여 godot/assets/fonts/ 에 씀
받는 파일과 fonttools 는 허락을 받은 뒤에 받음(README.md).
"""
import argparse
import os
import re
import shutil
import subprocess
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
GODOT = os.path.normpath(os.path.join(HERE, "..", ".."))
OUT = os.path.join(GODOT, "assets", "fonts")
FONTS = ["GowunDodum-Regular.ttf", "GowunBatang-Bold.ttf", "NanumPenScript-Regular.ttf"]


def ks_x_1001() -> set:
    out = set()
    for hi in range(0xB0, 0xC9):
        for lo in range(0xA1, 0xFF):
            try:
                ch = bytes([hi, lo]).decode("euc-kr")
            except UnicodeDecodeError:
                continue
            if "가" <= ch <= "힣":
                out.add(ch)
    return out


def used_chars() -> set:
    out = set()
    for root, dirs, files in os.walk(GODOT):
        dirs[:] = [d for d in dirs if d != ".godot"]
        for f in files:
            if f.endswith((".json", ".gd", ".tscn", ".tres")):
                with open(os.path.join(root, f), encoding="utf-8", errors="ignore") as fh:
                    out.update(fh.read())
    return {c for c in out if c.isprintable() and not c.isspace()}


def main() -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument("--src", help="받은 글꼴 파일이 있는 폴더")
    ap.add_argument("--chars-only", action="store_true")
    a = ap.parse_args()
    chars = ks_x_1001() | used_chars() | {chr(c) for c in range(0x20, 0x7F)} | set("·…‘’“”「」–—○●")
    hangul = sum(1 for c in chars if "가" <= c <= "힣")
    path = os.path.join(HERE, "chars.txt")
    with open(path, "w", encoding="utf-8") as fh:
        fh.write("".join(sorted(chars)))
    print(f"남길 글자 {len(chars)}자(한글 {hangul}자) -> {path}")
    if a.chars_only:
        return 0
    if not a.src:
        print("--src 가 없음", file=sys.stderr)
        return 2
    tool = shutil.which("pyftsubset")
    if tool is None:
        print("pyftsubset(fonttools)이 없음. 허락을 받은 뒤 pip install fonttools", file=sys.stderr)
        return 2
    os.makedirs(OUT, exist_ok=True)
    for f in FONTS:
        src = os.path.join(a.src, f)
        if not os.path.exists(src):
            print("없음:", src, file=sys.stderr)
            continue
        dst = os.path.join(OUT, f)
        subprocess.run([tool, src, f"--text-file={path}", f"--output-file={dst}", "--layout-features=*", "--no-hinting"], check=True)
        print(f"{f}: {os.path.getsize(src) // 1024}KB -> {os.path.getsize(dst) // 1024}KB")
    return 0


if __name__ == "__main__":
    sys.exit(main())
