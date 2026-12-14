#!/usr/bin/env python3
"""심사에 넣는 판을 뽑기 전 확인. 걸리는 것이 있으면 까닭을 적고 끝 코드 1.

    python3 -I godot/tools/export/review_check.py [godot 폴더]

ios.sh --review 가 내보내기 전에 부름. 혼자 돌려도 됨(아무것도 고치지 않음).
- data/release.json 의 teamTools 가 참이면 걸림(팀 열쇠와 팀 도구가 심사 판에 남음)
- privacyUrl, supportUrl 이 비면 걸림(설정 창에 처리방침, 문의 단추가 안 나옴. 지침 5.1.1(i))
- export_presets.cfg 의 카메라, 마이크, 사진 보관함 설명 글이 비면 걸림(고도가 키를 늘 넣으므로 빈 키가 됨)
"""
import json
import os
import re
import sys


def problems(root: str) -> list:
    out = []
    rel = json.load(open(os.path.join(root, "data", "release.json"), encoding="utf-8"))
    if rel.get("teamTools") is True:
        out.append("data/release.json의 teamTools가 참임. 심사 판은 거짓으로 뽑음")
    for k in ("privacyUrl", "supportUrl"):
        if not str(rel.get(k, "")).strip():
            out.append("data/release.json의 %s 값이 비어 설정 창에 단추가 안 나옴" % k)
    cfg = open(os.path.join(root, "export_presets.cfg"), encoding="utf-8").read()
    for k in ("camera", "microphone", "photolibrary"):
        m = re.search(r'^privacy/%s_usage_description="([^"]*)"' % k, cfg, re.M)
        if m is None or not m.group(1).strip():
            out.append("export_presets.cfg의 privacy/%s_usage_description이 비어 있음" % k)
    return out


def main() -> int:
    root = sys.argv[1] if len(sys.argv) > 1 else os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..")
    bad = problems(root)
    for b in bad:
        print("심사 판 걸림: " + b)
    if not bad:
        print("심사 판 확인: 걸리는 것 없음")
    return 1 if bad else 0


if __name__ == "__main__":
    sys.exit(main())
