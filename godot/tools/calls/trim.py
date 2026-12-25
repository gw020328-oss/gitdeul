#!/usr/bin/env python3
"""받은 울음소리 원본을 잘라 게임에 넣을 wav 로 다듬음(GD-46). 맥의 afconvert 와 파이썬 기본 모듈만 씀.

  python3 -I godot/tools/calls/trim.py --src=<받은 폴더>                  # use 가 참인 것을 assets/audio/calls/<종>.wav 로
  python3 -I godot/tools/calls/trim.py --src=<받은 폴더> --all=<폴더>      # 예비까지 모두 <폴더>/<종>_<번호>.wav 로(들어 보는 쪽)
  --only=otter,swan 은 그 종만

쓸 대목은 sources.json. 쓸 대목을 고를 때는 spectro.py 로 봄.
하는 일: 풀기 -> 한 줄로 섞기, 22050Hz 16비트 -> 대목 자르기 -> 낮은 소리(hp)와 높은 소리(lp) 거르기
  -> 앞 20ms, 뒤 50ms 부드럽게 -> 가장 큰 값을 0.7 로 맞춤.
받은 원본은 저장소에 넣지 않음. 하나가 300KB, 모두가 5MB 를 넘거나, 표(data/calls.json)의 출처가 넣은 파일과 다르면 1 로 끝남.
"""
import argparse
import array
import json
import math
import os
import subprocess
import sys
import tempfile
import wave

HERE = os.path.dirname(os.path.abspath(__file__))
OUT = os.path.normpath(os.path.join(HERE, "..", "..", "assets", "audio", "calls"))
RATE = 22050
PEAK = 0.7
FADE_IN, FADE_OUT = 0.02, 0.05
MAX_ONE, MAX_ALL = 300_000, 5_000_000


def decode(path: str) -> array.array:
    """원본을 -1~1 의 한 줄 소리로 풂. 여러 줄이면 고르게 섞음"""
    with tempfile.TemporaryDirectory() as tmp:
        out = os.path.join(tmp, "a.wav")
        r = subprocess.run(["/usr/bin/afconvert", "-f", "WAVE", "-d", f"LEI16@{RATE}", os.path.abspath(path), out], capture_output=True, text=True)
        if r.returncode != 0:
            raise SystemExit(f"걸림: 풀지 못함 {os.path.basename(path)}: {r.stderr.strip()}")
        with wave.open(out) as w:
            ch = w.getnchannels()
            raw = array.array("h", w.readframes(w.getnframes()))
    if ch == 1:
        return array.array("f", (v / 32768 for v in raw))
    return array.array("f", (sum(raw[i : i + ch]) / ch / 32768 for i in range(0, len(raw) - ch + 1, ch)))


def rms(x) -> float:
    return math.sqrt(sum(v * v for v in x) / len(x)) if len(x) else 0.0


def db(v: float) -> float:
    return 20 * math.log10(max(v, 1e-6))


def quiet_share(x) -> float:
    """0.05초 토막 가운데 가장 큰 토막보다 30dB 넘게 작은 것의 비율"""
    n = int(RATE * 0.05)
    e = [db(rms(x[i : i + n])) for i in range(0, len(x), n)]
    return sum(v < max(e) - 30 for v in e) / len(e)


def biquad(x: array.array, hz: float, high: bool) -> array.array:
    """쌍이차 필터를 두 번 걸침(24dB/옥타브)"""
    w = 2 * math.pi * hz / RATE
    cw, al = math.cos(w), math.sin(w) / math.sqrt(2)
    k = (1 + cw) / 2 if high else (1 - cw) / 2
    b0, b1, a0, a1, a2 = k, (-2 * k if high else 2 * k), 1 + al, -2 * cw, 1 - al
    for _ in range(2):
        x1 = x2 = y1 = y2 = 0.0
        out = array.array("f", bytes(4 * len(x)))
        for i, v in enumerate(x):
            y = (b0 * v + b1 * x1 + b0 * x2 - a1 * y1 - a2 * y2) / a0
            x2, x1, y2, y1 = x1, v, y1, y
            out[i] = y
        x = out
    return x


def cut(x: array.array, s: dict) -> array.array:
    y = x[int(s["from"] * RATE) : int((s["from"] + s["seconds"]) * RATE)]
    if len(y) < RATE * 0.2:
        raise SystemExit("걸림: 자른 대목이 0.2초보다 짧음(from 을 볼 것)")
    if s["hp"]:
        y = biquad(y, s["hp"], True)
    if s["lp"]:
        y = biquad(y, s["lp"], False)
    a, b = int(RATE * FADE_IN), int(RATE * FADE_OUT)
    for i in range(len(y)):
        y[i] *= min(1.0, i / a, (len(y) - 1 - i) / b)
    top = max(abs(v) for v in y)
    if top < 1e-4:
        raise SystemExit("걸림: 자른 대목이 무음")
    for i in range(len(y)):
        y[i] *= PEAK / top
    return y


def main() -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument("--src", required=True, help="받은 원본이 있는 폴더")
    ap.add_argument("--all", default="", help="예비까지 모두 이 폴더에 씀(게임에는 안 넣음)")
    ap.add_argument("--only", default="", help="종 id. 쉼표로 여럿")
    a = ap.parse_args()
    with open(os.path.join(HERE, "sources.json"), encoding="utf-8") as f:
        files = json.load(f)["files"]
    with open(os.path.join(HERE, "..", "..", "data", "calls.json"), encoding="utf-8") as f:
        table = json.load(f)["calls"]
    only = [s for s in a.only.split(",") if s]
    out = a.all or OUT
    os.makedirs(out, exist_ok=True)
    bad = False
    for s in files:
        sp = s["sp"]
        if (only and sp not in only) or not (a.all or s["use"]):
            continue
        y = cut(decode(os.path.join(a.src, s["file"])), s)
        path = os.path.join(out, f"{sp}_{s['n']}.wav" if a.all else f"{sp}.wav")
        with wave.open(path, "wb") as w:
            w.setnchannels(1)
            w.setsampwidth(2)
            w.setframerate(RATE)
            w.writeframes(array.array("h", (round(v * 32767) for v in y)).tobytes())
        size = os.path.getsize(path)
        note = " (너무 큼)" if size > MAX_ONE else ""
        if s["use"]:
            row = table.get(sp, {})
            if [row.get("by"), row.get("license"), row.get("source")] != [s["by"], s["license"], s["page"]]:
                note += " (data/calls.json 의 출처가 다름)"
        bad = bad or note != ""
        print(f"{os.path.basename(path)}: {len(y) / RATE:.2f}초, 가장 큰 값 {max(abs(v) for v in y):.2f}, 평균 {db(rms(y)):.0f}dB, 조용한 대목 {quiet_share(y) * 100:.0f}%, {size}바이트{note}")
    total = sum(os.path.getsize(os.path.join(out, f)) for f in os.listdir(out) if f.endswith(".wav"))
    print(f"폴더 전체 {total}바이트")
    return 1 if bad or (total > MAX_ALL and not a.all) else 0


if __name__ == "__main__":
    sys.exit(main())
