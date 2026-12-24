#!/usr/bin/env python3
"""소리 파일의 스펙트로그램을 그림(GD-46). 듣지 못하는 세션이 쓸 대목을 고르고, 사람이 눈으로 견주는 데 씀.

  python3 -I godot/tools/calls/spectro.py --out=<그림.png> <소리 파일> [<소리 파일> ...]

numpy 와 matplotlib 이 있어야 함(이 맥의 anaconda 에 있음). 가로는 초, 세로는 0~11kHz. 가장 큰 값보다 70dB 작은 데까지 보임.
"""
import argparse
import os
import subprocess
import tempfile
import wave

import matplotlib
import numpy as np

matplotlib.use("Agg")
import matplotlib.pyplot as plt  # noqa: E402

RATE = 22050


def decode(path: str) -> np.ndarray:
    with tempfile.TemporaryDirectory() as tmp:
        out = os.path.join(tmp, "a.wav")
        subprocess.run(["/usr/bin/afconvert", "-f", "WAVE", "-d", f"LEI16@{RATE}", os.path.abspath(path), out], check=True, capture_output=True)
        with wave.open(out) as w:
            x = np.frombuffer(w.readframes(w.getnframes()), "<i2").reshape(-1, w.getnchannels())
    return x.mean(1) / 32768


def spec(x: np.ndarray, n: int = 512, hop: int = 128) -> np.ndarray:
    if len(x) < n:
        x = np.pad(x, (0, n - len(x)))
    f = np.lib.stride_tricks.sliding_window_view(x, n)[::hop] * np.hanning(n)
    return 20 * np.log10(np.abs(np.fft.rfft(f)).T + 1e-6)


def draw(ax, x: np.ndarray, title: str = "") -> None:
    hop = 128 if len(x) < RATE * 25 else 512
    s = spec(x, hop=hop)
    ax.imshow(s, origin="lower", aspect="auto", cmap="magma", vmin=s.max() - 70, vmax=s.max(), extent=[0, len(x) / RATE, 0, RATE / 2000], interpolation="nearest")
    ax.set_ylabel("kHz")
    if title:
        ax.set_title(title, fontsize=8, loc="left")


def main() -> None:
    ap = argparse.ArgumentParser()
    ap.add_argument("--out", required=True)
    ap.add_argument("files", nargs="+")
    a = ap.parse_args()
    fig, axs = plt.subplots(len(a.files), 1, figsize=(14, 2.3 * len(a.files)), squeeze=False)
    for ax, f in zip(axs[:, 0], a.files):
        x = decode(f)
        draw(ax, x, os.path.basename(f)[:60].encode("ascii", "replace").decode() + f"  peak {np.abs(x).max():.2f}")
        ax.xaxis.set_major_locator(plt.MaxNLocator(20))
    fig.tight_layout()
    fig.savefig(a.out, dpi=75)


if __name__ == "__main__":
    main()
