#!/usr/bin/env python3
"""두 폴더(또는 두 장)의 그림을 화소로 견줌(G8). 웹 판 `shots.js diff`와 같은 뜻의 숫자를 냄.

  python3 godot/tools/compare.py <앞 폴더> <뒤 폴더> <남길 폴더>
  python3 godot/tools/compare.py <앞.png> <뒤.png> <남길 폴더>        (한 장끼리)

앞과 뒤에 같은 이름의 .png가 있는 것끼리 견줌. 남길 폴더에 아래를 씀.
  견준_결과.tsv, 견준_결과.json   숫자 표
  <이름>_sheet.png                 앞, 뒤, 차이를 가로로 붙인 그림(각 반 크기, 차이는 네 배로 키움)
  <이름>_diff.png                  차이만 원래 크기로(네 배로 키움, 같은 화소는 검정)

숫자(웹 판과 같은 뜻)
  평균 차이     화소마다 (|dR|+|dG|+|dB|)/3 의 평균. 0~255
  크게 다른 화소  그 값이 12를 넘는 화소의 비율(%)
  빨강 초록 파랑  (뒤 - 앞)의 평균. 부호가 있어 전체가 밝아졌는지 어두워졌는지 보임
  밝기 A, B     0.3R+0.59G+0.11B의 평균
여기에 웹 판에 없던 것 둘을 더함: 다른 화소 수(한 채널이라도 다른 화소)와 가장 큰 채널 차이.

끝나는 값: 0 견줌을 마침(기본은 다른 것이 있어도 0), 1 --exact나 --max-mean을 어김, 2 쓰기 잘못이나 읽기 오류.
  --exact           한 화소라도 다르거나 크기가 다르거나 한쪽에만 있는 그림이 있으면 1
  --max-mean=0.5    평균 차이가 이 값을 넘는 그림이 있으면 1
  --quiet           표를 출력하지 않음
numpy와 Pillow가 필요함(pip install pillow numpy).
"""
import argparse
import json
import sys
from pathlib import Path

try:
    import numpy as np
    from PIL import Image
except ImportError as e:  # pragma: no cover
    sys.stderr.write("numpy와 Pillow가 필요함: pip install pillow numpy (%s)\n" % e)
    sys.exit(2)

BIG = 12          # 크게 다르다고 보는 기준(웹 판과 같음)
AMPLIFY = 4       # 차이 그림을 키우는 배수(웹 판과 같음)


def load_rgb(path: Path) -> "np.ndarray":
    """알파를 버리고 RGB int16 배열(높이, 너비, 3)로 읽음"""
    with Image.open(path) as im:
        return np.asarray(im.convert("RGB"), dtype=np.int16)


def compare_arrays(a: "np.ndarray", b: "np.ndarray") -> dict:
    """같은 크기의 두 그림을 견준 숫자와 차이 배열. 숫자는 웹 판 shots.js diffDirs와 같은 뜻"""
    d = b - a
    absd = np.abs(d)
    m = absd.sum(axis=2) / 3.0
    n = m.size
    lum_a = (0.3 * a[..., 0] + 0.59 * a[..., 1] + 0.11 * a[..., 2]).mean()
    lum_b = (0.3 * b[..., 0] + 0.59 * b[..., 1] + 0.11 * b[..., 2]).mean()
    return {
        "mean": float(m.mean()),
        "big": float((m > BIG).sum() / n * 100.0),
        "dr": float(d[..., 0].mean()),
        "dg": float(d[..., 1].mean()),
        "db": float(d[..., 2].mean()),
        "lumA": float(lum_a),
        "lumB": float(lum_b),
        "changed": int((absd.max(axis=2) > 0).sum()),
        "maxdiff": int(absd.max()),
        "pixels": int(n),
    }


def diff_image(a: "np.ndarray", b: "np.ndarray") -> Image.Image:
    """차이 그림. 채널마다 |뒤 - 앞|을 네 배로 키워 255에서 자름. 같은 화소는 검정"""
    out = np.clip(np.abs(b - a) * AMPLIFY, 0, 255).astype(np.uint8)
    return Image.fromarray(out, "RGB")


def sheet_image(a: "np.ndarray", b: "np.ndarray", diff: Image.Image) -> Image.Image:
    """앞, 뒤, 차이를 가로로 붙인 그림(각 반 크기)"""
    h, w = a.shape[:2]
    half = (max(1, w // 2), max(1, h // 2))
    parts = [
        Image.fromarray(a.astype(np.uint8), "RGB").resize(half, Image.LANCZOS),
        Image.fromarray(b.astype(np.uint8), "RGB").resize(half, Image.LANCZOS),
        diff.resize(half, Image.LANCZOS),
    ]
    sheet = Image.new("RGB", (half[0] * 3, half[1]))
    for i, p in enumerate(parts):
        sheet.paste(p, (half[0] * i, 0))
    return sheet


def pairs(a_path: Path, b_path: Path):
    """견줄 짝 (이름, 앞 경로 또는 None, 뒤 경로 또는 None) 목록. 폴더면 이름 순, 한 장이면 하나"""
    if a_path.is_file() and b_path.is_file():
        return [(a_path.stem, a_path, b_path)]
    if not (a_path.is_dir() and b_path.is_dir()):
        raise SystemExit_("앞과 뒤는 둘 다 폴더이거나 둘 다 파일이어야 함: %s, %s" % (a_path, b_path))
    names_a = {p.name for p in a_path.glob("*.png")}
    names_b = {p.name for p in b_path.glob("*.png")}
    out = []
    for n in sorted(names_a | names_b):
        out.append((Path(n).stem, a_path / n if n in names_a else None, b_path / n if n in names_b else None))
    return out


class SystemExit_(Exception):
    pass


def compare(a_path: Path, b_path: Path, out_dir: Path, quiet: bool = False) -> list:
    """견주고 차이 그림과 표를 out_dir에 씀. 한 장마다의 행(사전) 목록을 돌려줌"""
    out_dir.mkdir(parents=True, exist_ok=True)
    rows = []
    for name, pa, pb in pairs(a_path, b_path):
        if pa is None or pb is None:
            rows.append({"name": name, "note": "앞에만 있음" if pb is None else "뒤에만 있음"})
            continue
        a, b = load_rgb(pa), load_rgb(pb)
        if a.shape != b.shape:
            rows.append({"name": name, "note": "크기가 다르다 (%dx%d, %dx%d)" % (a.shape[1], a.shape[0], b.shape[1], b.shape[0])})
            continue
        row = compare_arrays(a, b)
        row["name"] = name
        diff = diff_image(a, b)
        diff.save(out_dir / (name + "_diff.png"))
        sheet_image(a, b, diff).save(out_dir / (name + "_sheet.png"))
        rows.append(row)
    write_table(rows, out_dir, quiet)
    return rows


def _f(v: float, d: int = 2) -> str:
    return (" " if v >= 0 and d != 0 else "") + ("%.*f" % (d, v))


def write_table(rows: list, out_dir: Path, quiet: bool) -> None:
    ok = [r for r in rows if "note" not in r]
    lines = ["화면\t평균 차이(0~255)\t크게 다른 화소(%)\t빨강\t초록\t파랑\t밝기 A\t밝기 B\t다른 화소 수\t가장 큰 채널 차이"]
    for r in rows:
        if "note" in r:
            lines.append("%s\t%s" % (r["name"], r["note"]))
        else:
            lines.append("\t".join([r["name"], _f(r["mean"]), _f(r["big"], 1), _f(r["dr"]), _f(r["dg"]), _f(r["db"]),
                                    _f(r["lumA"], 1), _f(r["lumB"], 1), str(r["changed"]), str(r["maxdiff"])]))

    def avg(k):
        return sum(r[k] for r in ok) / (len(ok) or 1)

    lines.append("\t".join(["모두 %d장" % len(ok), _f(avg("mean")), _f(avg("big"), 1), _f(avg("dr")), _f(avg("dg")), _f(avg("db")),
                            _f(avg("lumA"), 1), _f(avg("lumB"), 1), str(sum(r["changed"] for r in ok)),
                            str(max([r["maxdiff"] for r in ok] or [0]))]))
    (out_dir / "견준_결과.tsv").write_text("\n".join(lines) + "\n", encoding="utf-8")
    (out_dir / "견준_결과.json").write_text(json.dumps(rows, ensure_ascii=False, indent=1) + "\n", encoding="utf-8")
    if not quiet:
        print("\n".join(lines))


def main(argv=None) -> int:
    ap = argparse.ArgumentParser(description="두 폴더의 그림을 화소로 견줌", add_help=True)
    ap.add_argument("before", help="앞 폴더(또는 .png 한 장)")
    ap.add_argument("after", help="뒤 폴더(또는 .png 한 장)")
    ap.add_argument("out", help="결과를 남길 폴더")
    ap.add_argument("--exact", action="store_true", help="한 화소라도 다르면 1로 끝남")
    ap.add_argument("--max-mean", type=float, default=None, help="평균 차이가 이 값을 넘으면 1로 끝남")
    ap.add_argument("--quiet", action="store_true")
    args = ap.parse_args(argv)
    try:
        rows = compare(Path(args.before), Path(args.after), Path(args.out), args.quiet)
    except SystemExit_ as e:
        sys.stderr.write(str(e) + "\n")
        return 2
    except (OSError, ValueError) as e:
        sys.stderr.write("읽거나 쓰지 못함: %s\n" % e)
        return 2
    if not rows:
        sys.stderr.write("견줄 .png가 없음\n")
        return 2
    bad = False
    for r in rows:
        if "note" in r:
            if args.exact:
                bad = True
            continue
        if args.exact and r["changed"] > 0:
            bad = True
        if args.max_mean is not None and r["mean"] > args.max_mean:
            bad = True
    if bad and not args.quiet:
        print("다름: 위 표를 봄. 차이 그림은 %s" % args.out)
    return 1 if bad else 0


if __name__ == "__main__":
    sys.exit(main())
