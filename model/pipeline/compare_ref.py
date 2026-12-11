"""DVC 로 다시 돌린 결과가 전(12월 6일까지 손으로 돌려 둔 것)과 같은지 견줌.

전 기준: ~/gitdeul_dvc/reference/ (깃들/model 의 cache, export, results 와 forest 의 cache, results, figs 를 12월 7일에 떠 둔 것)
견주는 법
- parquet, csv: 표의 값을 견줌 (꼴과 차례까지). 바이트는 견주지 않음: 같은 표도 pyarrow 빌드(anaconda 대 PyPI)에 따라 압축 바이트가 달라짐을 확인했음
- npz: 배열마다 값을 견줌
- json: 숫자 하나하나를 견줘 다른 것의 수와 가장 큰 차이를 셈
- js, png: 바이트를 견줌
    python -m pipeline.compare_ref [기준 폴더]
나오는 것: pipeline/결과/다시돌리기_비교.md, .json"""
import hashlib
import json
import sys
from pathlib import Path

import numpy as np
import pandas as pd

from .common import MODEL, OUT

REF = Path.home() / "gitdeul_dvc" / "reference"
MAP = {"cache": "model_cache", "export": "model_export", "results": "model_results",
       "forest/cache": "forest_cache", "forest/results": "forest_results", "forest/figs": "forest_figs"}


def outs_from_dvc():
    import yaml
    y = yaml.safe_load((MODEL / "dvc.yaml").read_text(encoding="utf-8"))
    out = []
    for name, st in y["stages"].items():
        for o in st.get("outs", []):
            p = o if isinstance(o, str) else next(iter(o))
            q = MODEL / p
            if q.is_dir():
                out += [(name, str(f.relative_to(MODEL))) for f in sorted(q.iterdir()) if f.is_file()]
            else:
                out.append((name, p))
    return out


def ref_path(rel, ref):
    for pre, d in sorted(MAP.items(), key=lambda t: -len(t[0])):
        if rel.startswith(pre + "/"):
            return ref / d / rel[len(pre) + 1:]
    return None


def walk(a, b, path="", acc=None):
    """두 JSON 값을 따라 내려가며 다른 숫자, 다른 글, 모양 차이를 셈"""
    if acc is None:
        acc = {"숫자": 0, "다른_숫자": 0, "가장큰차": 0.0, "가장큰차_곳": "", "다른_글": 0, "모양_차이": []}
    if isinstance(a, dict) and isinstance(b, dict):
        if set(a) != set(b):
            acc["모양_차이"].append(f"{path}: 열쇠 {sorted(set(a) ^ set(b))[:5]}")
        for k in set(a) & set(b):
            walk(a[k], b[k], f"{path}.{k}", acc)
    elif isinstance(a, list) and isinstance(b, list):
        if len(a) != len(b):
            acc["모양_차이"].append(f"{path}: 길이 {len(a)} 대 {len(b)}")
        for i, (x, y) in enumerate(zip(a, b)):
            walk(x, y, f"{path}[{i}]", acc)
    elif isinstance(a, (int, float)) and isinstance(b, (int, float)) and not isinstance(a, bool):
        acc["숫자"] += 1
        if a != b and not (a != a and b != b):
            acc["다른_숫자"] += 1
            d = abs(a - b)
            if d > acc["가장큰차"]:
                acc["가장큰차"], acc["가장큰차_곳"] = d, path
    elif a != b:
        acc["다른_글"] += 1
        if len(acc["모양_차이"]) < 5:
            acc["모양_차이"].append(f"{path}: {str(a)[:40]} 대 {str(b)[:40]}")
    return acc


def cmp_file(new, old):
    suf = new.suffix
    if suf == ".parquet":
        a, b = pd.read_parquet(new), pd.read_parquet(old)
        if a.shape != b.shape or list(a.columns) != list(b.columns):
            return "다름", f"모양 {a.shape} 대 {b.shape}"
        try:
            pd.testing.assert_frame_equal(a, b, check_exact=True); return "같음", f"{a.shape[0]:,}줄 값이 모두 같음"
        except AssertionError:
            num = a.select_dtypes("number").columns
            d = max((float(np.nanmax(np.abs(a[c].to_numpy(float) - b[c].to_numpy(float)))) for c in num), default=0.0)
            neq = sum(int((a[c] != b[c]).sum()) for c in a.columns if c not in num)
            return "다름", f"숫자 가장 큰 차 {d:.3g}, 글이 다른 칸 {neq}"
    if suf == ".csv":
        a, b = pd.read_csv(new), pd.read_csv(old)
        try:
            pd.testing.assert_frame_equal(a, b, check_exact=True); return "같음", f"{len(a):,}줄"
        except AssertionError:
            num = a.select_dtypes("number").columns.intersection(b.columns)
            d = max((float(np.nanmax(np.abs(a[c].to_numpy(float) - b[c].to_numpy(float)))) for c in num), default=0.0) if a.shape == b.shape else float("nan")
            return "다름", f"숫자 가장 큰 차 {d:.3g}"
    if suf in (".npz", ".npy"):
        A, B = np.load(new, allow_pickle=True), np.load(old, allow_pickle=True)
        if suf == ".npy":
            A, B = {"a": A}, {"a": B}
        ks = sorted(set(A.keys()) | set(B.keys())); worst, diff = 0.0, []
        for k in ks:
            if k not in A or k not in B:
                diff.append(k); continue
            x, y = A[k], B[k]
            if x.shape != y.shape:
                diff.append(f"{k} 모양"); continue
            if x.dtype.kind in "fc":
                same = np.array_equal(x, y, equal_nan=True)
                if not same:
                    worst = max(worst, float(np.nanmax(np.abs(x - y)))); diff.append(k)
            elif not np.array_equal(x, y):
                diff.append(k)
        return ("같음", f"배열 {len(ks)}개") if not diff else ("다름", f"다른 배열 {diff[:4]}, 가장 큰 차 {worst:.3g}")
    if suf == ".json":
        a, b = json.loads(new.read_text(encoding="utf-8")), json.loads(old.read_text(encoding="utf-8"))
        acc = walk(a, b)
        if acc["다른_숫자"] == 0 and acc["다른_글"] == 0 and not acc["모양_차이"]:
            return "같음", f"숫자 {acc['숫자']:,}개"
        return "다름", (f"숫자 {acc['숫자']:,}개 가운데 {acc['다른_숫자']:,}개 다름, 가장 큰 차 {acc['가장큰차']:.3g} ({acc['가장큰차_곳'][:60]})"
                       + (f", 글 {acc['다른_글']}" if acc["다른_글"] else "") + (f", {acc['모양_차이'][:2]}" if acc["모양_차이"] else ""))
    if suf == ".pkl":
        return "건너뜀", "모델 객체. 아래 student_oof, student_sites, 내보낸 JSON 으로 견줌"
    h = lambda p: hashlib.md5(p.read_bytes()).hexdigest()
    return ("같음", "바이트") if h(new) == h(old) else ("다름", "바이트가 다름")


def main(ref=REF):
    ref = Path(ref); rows = []
    for stage, rel in outs_from_dvc():
        new = MODEL / rel; old = ref_path(rel, ref)
        if rel.endswith(".log") or rel.startswith("pipeline/"):
            continue
        if old is None or not old.exists():
            rows.append(dict(단계=stage, 파일=rel, 결과="새 파일", 설명="전에는 없던 파일 (단계마다 제 파일을 쓰게 바꾼 것 등)")); continue
        if not new.exists():
            rows.append(dict(단계=stage, 파일=rel, 결과="없음", 설명="아직 돌지 않음")); continue
        try:
            r, s = cmp_file(new, old)
        except Exception as e:
            r, s = "오류", f"{type(e).__name__}: {e}"
        rows.append(dict(단계=stage, 파일=rel, 결과=r, 설명=s))
    OUT.mkdir(parents=True, exist_ok=True)
    (OUT / "다시돌리기_비교.json").write_text(json.dumps(rows, ensure_ascii=False, indent=1), encoding="utf-8")
    n = {k: sum(1 for r in rows if r["결과"] == k) for k in ["같음", "다름", "새 파일", "건너뜀", "없음", "오류"]}
    L = ["# 다시 돌린 결과와 전 결과 견주기", "", "전 기준: `~/gitdeul_dvc/reference` (12월 6일까지 anaconda 로 손으로 돌려 둔 것). "
         "parquet 와 csv 는 값으로, json 은 숫자 하나하나로, js 와 png 는 바이트로 견줌.", "",
         "모두 " + ", ".join(f"{k} {v}" for k, v in n.items() if v), "", "| 단계 | 파일 | 결과 | 설명 |", "|---|---|---|---|"]
    L += [f"| {r['단계']} | {r['파일']} | {r['결과']} | {r['설명']} |" for r in rows]
    (OUT / "다시돌리기_비교.md").write_text("\n".join(L) + "\n", encoding="utf-8")
    print("\n".join(L))


if __name__ == "__main__":
    main(*sys.argv[1:])
