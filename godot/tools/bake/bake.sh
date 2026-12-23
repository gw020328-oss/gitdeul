#!/usr/bin/env bash
# 이웃 모형을 처음부터 다시 굽는 명령 한 줄(G5). 저장소 어디서 불러도 됨.
#   godot/tools/bake/bake.sh              전부
#   godot/tools/bake/bake.sh crane,swan   일부(간단한 모형과 Meshy 모형의 id)
# 같은 입력이면 바이트까지 같은 glb 가 나옴. 필요한 것: node(22 이상), Chrome, python3(numpy, Pillow), godot 4.7.2, 인터넷(Chrome 이 three.js 를 CDN 에서 불러옴)
set -euo pipefail
cd "$(dirname "$0")/../../.."
ONLY="${1:-}"
OUT=godot/assets/animals
if [ -z "$ONLY" ]; then
	python3 -B godot/tools/bake/manifest.py clean "$OUT/manifest.json"   # 받은 모형(meshy_in.sh)은 남김
	node godot/tools/bake/bake_simple.js
	python3 godot/tools/bake/json_to_glb.py
	python3 godot/tools/bake/meshy_to_glb.py
else
	node godot/tools/bake/bake_simple.js --only="$ONLY"
	python3 godot/tools/bake/json_to_glb.py --only="$ONLY"
	python3 godot/tools/bake/meshy_to_glb.py --only="$ONLY" || true
fi
python3 godot/tools/bake/make_table.py
"${GODOT:-godot}" --headless --path godot --import >/dev/null 2>&1
echo "구움 끝. 이어서 godot/tools/check.sh"
