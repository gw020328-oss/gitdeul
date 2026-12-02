#!/usr/bin/env bash
# 구운 모형의 그림을 찍음(G5). 화면을 뺏지 않게 godot/tools/run_window.sh 로 부름(숨긴 창, 사람이 5분 넘게 손을 안 댔을 때만 뜸. 아니면 종료 코드 75).
#   godot/tools/bake/shots.sh /내보낼/폴더
set -u
cd "$(dirname "$0")/../../.."
OUT="${1:?내보낼 폴더가 필요함}"
mkdir -p "$OUT/몸짓_띠"
TMP="$(mktemp -d)"
python3 - "$OUT" "$TMP" <<'PY'
import json, sys
out, tmp = sys.argv[1], sys.argv[2]
def j(name, shots):
    json.dump(shots, open(f"{tmp}/{name}.json", "w"), ensure_ascii=False)
j("lineup", [
    {"out": f"{out}/01_이웃_전체.png", "mode": "lineup", "cols": 10},
])
j("lineup2", [
    {"out": f"{out}/01_이웃_새.png", "mode": "lineup", "cols": 7, "group": "bird"},
    {"out": f"{out}/01_이웃_짐승_물고기_게_풀_사람.png", "mode": "lineup", "cols": 9, "group": "mammal,fish,crab,plant,person"},
])
pairs = []
for n, (sp, ko) in enumerate([("crane", "두루미"), ("stork", "황새"), ("swan", "큰고니")], 2):
    for view, vk in [("close", "가까이"), ("game", "게임거리"), ("props", "물건사이"), ("head", "머리")]:
        pairs.append({"out": f"{out}/0{n}_{ko}_{vk}.png", "mode": "pair", "id": sp, "view": view})
j("pairs", pairs)
strips = []
for f, c, kw in [("crane.glb", "fly", {}), ("crane.glb", "move", {}), ("crane_meshy_tex.glb", "feed", {}), ("crane_meshy_tex.glb", "move", {}), ("stork_meshy_color.glb", "move", {}),
                 ("swan_meshy_color.glb", "feed", {"water": 0.073}), ("otter.glb", "move", {}), ("mallard.glb", "fly", {}), ("seal.glb", "move", {}), ("fiddler.glb", "feed", {}), ("reed_s3.glb", "idle", {}),
                 ("wfgoose.glb", "feed", {}), ("beangoose.glb", "feed", {}), ("swan.glb", "feed", {})]:
    strips.append(dict({"out": f"{out}/몸짓_띠/{f[:-4]}_{c}.png", "mode": "strip", "id": f, "clip": c}, **kw))
for f in ["pirami.glb", "eoreumchi.glb"]:
    strips.append({"out": f"{out}/몸짓_띠/{f[:-4]}_move_위에서.png", "mode": "strip", "id": f, "clip": "move", "view": "top"})
j("strips", strips)
PY
run() {   # run 해상도 묶음
	godot/tools/run_window.sh --timeout=240 --wait=1500 -- --path godot --resolution "$1" --fixed-fps 30 --script res://tools/bake/view.gd -- --batch="$TMP/$2.json" | grep -E "찍음|EXIT_CODE|실패"
}
run 3000x1700 lineup
run 2400x1200 lineup2
run 1920x1080 pairs
run 1600x500 strips
rm -rf "$TMP"
