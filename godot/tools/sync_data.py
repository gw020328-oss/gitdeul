#!/usr/bin/env python3
"""웹 판의 내용 자료와 모델을 godot/data/ 로 복사한다 (설계 2장).

    python3 godot/tools/sync_data.py            복사
    python3 godot/tools/sync_data.py --check    복사본이 원본과 같은지만 봄. 다르면 1로 끝남
    python3 godot/tools/sync_data.py --js       웹 판 config.js 등을 JSON 으로 다시 내보냄(Node 가 있어야 함. 일회용)

고도는 프로젝트 밖의 파일을 읽지 못해서 복사한다. 원본은 늘 저장소의 원래 자리다.
config.json, words.json, base.json 은 --js 로 한 번 내보낸 것이다. 규칙의 기준이 고도로 넘어간 뒤로는
config.json 만 고치고 --js 를 다시 돌리지 않는다.
"""
import filecmp
import os
import shutil
import subprocess
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
GODOT = os.path.dirname(HERE)
REPO = os.path.dirname(GODOT)
DATA = os.path.join(GODOT, "data")

# (원본, 복사본) 저장소 기준 자리
COPIES = [
    ("game/demo_content/zones.json", "godot/data/content/zones.json"),
    ("game/demo_content/species.json", "godot/data/content/species.json"),
    ("game/demo_content/news.json", "godot/data/content/news.json"),
    ("model/export/student_field.json", "godot/data/student_field.json"),
    ("model/export/student_stream.json", "godot/data/student_stream.json"),
    ("model/export/student_forest.json", "godot/data/student_forest.json"),
    ("model/export/student_coast.json", "godot/data/student_coast.json"),
]


def main() -> int:
    args = sys.argv[1:]
    if "--js" in args:
        subprocess.run(["node", os.path.join(HERE, "golden", "export_data.js")], check=True)
    bad = 0
    for src, dst in COPIES:
        s, d = os.path.join(REPO, src), os.path.join(REPO, dst)
        same = os.path.exists(d) and filecmp.cmp(s, d, shallow=False)
        if "--check" in args:
            if not same:
                print("다름:", dst, "<-", src)
                bad = 1
            continue
        if not same:
            os.makedirs(os.path.dirname(d), exist_ok=True)
            shutil.copyfile(s, d)
            print("복사:", src, "->", dst)
    if "--check" in args:
        print("복사본이 원본과 같음" if not bad else "sync_data.py 를 다시 돌릴 것")
    return bad


if __name__ == "__main__":
    sys.exit(main())
