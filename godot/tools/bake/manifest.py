"""godot/assets/animals/manifest.json 을 읽고 고치는 도구. 굽는 스크립트가 함께 쓴다.

항목의 열쇠는 파일 이름. 열쇠 순서대로 쓰므로 같은 입력이면 같은 파일이 나온다.
"""
import json
import os


def load(path):
    if os.path.exists(path):
        return json.load(open(path))
    return {"_about": "godot/tools/bake 가 쓴다. 손으로 고치지 않는다. 자세한 것은 godot/tools/bake/README.md", "models": {}}


def update(path, entries):
    m = load(path)
    m["models"].update(entries)
    m["models"] = {k: m["models"][k] for k in sorted(m["models"])}
    with open(path, "w", encoding="utf-8") as f:
        json.dump(m, f, ensure_ascii=False, indent=1, sort_keys=False)
        f.write("\n")
