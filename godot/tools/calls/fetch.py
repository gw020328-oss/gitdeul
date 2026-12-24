#!/usr/bin/env python3
"""sources.json 의 녹음을 받아 받은_목록.md 를 씀(GD-46). 허락받은 목록에 있는 것만 받음.

  python3 -I godot/tools/calls/fetch.py --out=<빈 폴더>

파일마다 머리글의 크기를 먼저 보고, 적힌 크기와 두 배 넘게 다르거나 20MB 를 넘으면 받지 않음.
소리가 아닌 것(HTML 등)이 오면 버리고 "못 받음"으로 적음. 다른 길로 다시 받지 않음. 이미 있는 파일은 다시 받지 않음.
"""
import argparse
import hashlib
import json
import os
import re
import subprocess
import sys
from concurrent.futures import ThreadPoolExecutor

HERE = os.path.dirname(os.path.abspath(__file__))
UA = "generic-audio-fetch/1.0"
LIMIT = 20_000_000


def curl(*a: str) -> str:
    return subprocess.run(["/usr/bin/curl", "-sL", "-A", UA, "-m", "90", "--proto", "=https", "--proto-redir", "=https", *a], capture_output=True, text=True, errors="replace").stdout


def is_audio(path: str) -> bool:
    with open(path, "rb") as f:
        h = f.read(12)
    return h[:4] in (b"RIFF", b"OggS") or h[:3] == b"ID3" or h[4:8] == b"ftyp" or (h[0] == 0xFF and h[1] & 0xE0 == 0xE0)


def get(s: dict, out: str) -> str:
    """받았으면 빈 글, 아니면 까닭"""
    path = os.path.join(out, s["file"])
    if os.path.exists(path):
        return ""
    head = curl("-I", s["url"])
    codes = re.findall(r"(?im)^HTTP/\S+ (\d+)", head)
    if not codes or codes[-1] != "200":
        return f"머리글 응답 {codes[-1] if codes else '없음'}"
    size = re.findall(r"(?im)^content-length: (\d+)", head)
    if not size:
        return "서버가 크기를 안 알림"
    n = int(size[-1])
    if n > LIMIT or n > 2 * s["size"] or 2 * n < s["size"]:
        return f"크기가 표와 다름({n}바이트, 표는 {s['size']})"
    tmp = path + ".part"
    code = curl("-o", tmp, "-w", "%{http_code}", "--max-filesize", str(LIMIT), s["url"])
    if code != "200" or not os.path.exists(tmp) or os.path.getsize(tmp) != n or not is_audio(tmp):
        if os.path.exists(tmp):
            os.remove(tmp)
        return f"응답 {code}, 소리 파일이 아니거나 덜 옴"
    os.rename(tmp, path)
    os.chmod(path, 0o644)
    return ""


def seconds(path: str) -> str:
    r = subprocess.run(["/usr/bin/afinfo", path], capture_output=True, text=True, errors="replace").stdout
    m = re.search(r"estimated duration: ([\d.]+)", r)
    return f"{float(m.group(1)):.1f}초" if m else "맥이 못 읽음"


def main() -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument("--out", required=True)
    out = os.path.abspath(ap.parse_args().out)
    with open(os.path.join(HERE, "sources.json"), encoding="utf-8") as f:
        src = json.load(f)["files"]
    os.makedirs(out, exist_ok=True)
    with ThreadPoolExecutor(4) as ex:
        why = list(ex.map(lambda s: get(s, out), src))
    lines = ["# 받은 울음소리 녹음 (GD-46, 12월 25일)", "", "규원이 허락한 31개. 소리 자료로만 다룸. 저장소에 넣지 않음.", "", "| 종 | 권함 | 파일 | 받은 주소 | 크기(바이트) | 길이 | sha256 | 조건 | 녹음한 이 |", "|---|---|---|---|---|---|---|---|---|"]
    miss, total = [], 0
    for s, w in zip(src, why):
        p = os.path.join(out, s["file"])
        if w:
            miss.append(f"- {s['ko']} {s['rec']}: {s['file']}. {w}. 쪽 주소 {s['page']}")
            continue
        with open(p, "rb") as f:
            sha = hashlib.sha256(f.read()).hexdigest()
        total += os.path.getsize(p)
        lines.append(f"| {s['ko']} | {s['rec']} | {s['file']} | {s['url']} | {os.path.getsize(p)} | {seconds(p)} | {sha} | {s['license']} | {s['by'] or '쪽에 이름 없음'} |")
    lines += ["", "## 못 받은 것", ""] + (miss or ["없음"])
    with open(os.path.join(out, "받은_목록.md"), "w", encoding="utf-8") as f:
        f.write("\n".join(lines) + "\n")
    print(f"받음 {len(src) - len(miss)}개, {total}바이트. 못 받음 {len(miss)}개")
    print("\n".join(miss))
    return 0


if __name__ == "__main__":
    sys.exit(main())
