"""godot/assets/animals/manifest.json 을 읽고 고치는 도구. 굽는 스크립트가 함께 쓴다.

항목의 열쇠는 파일 이름. 열쇠 순서대로 쓰므로 같은 입력이면 같은 파일이 나온다.
"""
import json
import os
import sys


def load(path):
    if os.path.exists(path):
        return json.load(open(path))
    return {"_about": "godot/tools/bake 가 쓴다. 손으로 고치지 않는다. 자세한 것은 godot/tools/bake/README.md", "models": {}}


def update(path, entries):
    m = load(path)
    m["models"].update(entries)
    m["models"] = {k: m["models"][k] for k in sorted(m["models"])}
    _write(path, m)


def _write(path, m):
    with open(path, "w", encoding="utf-8") as f:
        json.dump(m, f, ensure_ascii=False, indent=1, sort_keys=False)
        f.write("\n")


def clean(path):
    """처음부터 다시 굽기 전에 비움. 받은 모형(received, meshy_in.sh)은 저장소 안의 것으로 다시 못 만드니 남김"""
    m = load(path)
    m["models"] = {k: e for k, e in m["models"].items() if e.get("received")}
    d = os.path.dirname(path)
    for f in os.listdir(d):
        if f.endswith(".glb") and f not in m["models"]:
            os.remove(os.path.join(d, f))
    _write(path, m)


if __name__ == "__main__":
    clean(os.path.abspath(sys.argv[2])) if sys.argv[1:2] == ["clean"] else sys.exit("쓰는 법: manifest.py clean <manifest.json>")
