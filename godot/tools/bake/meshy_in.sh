#!/usr/bin/env bash
# Meshy 에서 받은 모형 하나를 게임에 들이는 명령 한 줄. 저장소 어디서 불러도 됨. 창은 안 뜸.
#   godot/tools/bake/meshy_in.sh <id> <받은.glb> [--yaw=도] [--out=폴더]
# 나오는 것: assets/animals/<id>_meshy_color.glb, manifest.json 과 표.md 고침, 견줌 그림(위 간단한 모형, 아래 새 모형)
#   --yaw  앞을 손으로 정함    --out  게임에 넣지 않고 그 폴더에만 냄(시험)
# 종마다 고르는 값(세모 수, 빛깔 덩이)은 meshy_in_table.py
# 견줌 그림의 자리: MESHY_SHOTS(기본 ~/gitdeul_wt/그림/meshy_six)
set -euo pipefail
ID="${1:?종 id 가 필요함}"; SRC="${2:?받은 glb 가 필요함}"; shift 2
[ -f "$SRC" ] || { echo "파일이 없음: $SRC"; exit 1; }
SRC="$(cd "$(dirname "$SRC")" && pwd)/$(basename "$SRC")"
OUT=""; OPT=()
for a in "$@"; do case "$a" in
	--out=*) mkdir -p "${a#--out=}"; OUT="$(cd "${a#--out=}" && pwd)";;
	--yaw=*) OPT+=("$a");;
	*) echo "모르는 옵션: $a"; exit 1;;
esac; done
cd "$(dirname "$0")/../../.."
B=godot/tools/bake; A=godot/assets/animals
BLENDER="${BLENDER:-blender}"
SHOTS="${MESHY_SHOTS:-${OUT:-$HOME/gitdeul_wt/그림/meshy_six}}"
mkdir -p "$SHOTS"
W="$(mktemp -d)"; trap 'rm -rf "$W"' EXIT
blend() {   # 블렌더의 긴 출력은 걸렸을 때만 보임
	"$BLENDER" -b --factory-startup --python-exit-code 1 --python "$@" >"$W/log" 2>&1 || { cat "$W/log"; exit 1; }
	grep -E "^(줄임|견줌 그림):" "$W/log"
}
TRIS="$(python3 -B -c "import sys; sys.path.insert(0, '$B'); import meshy_in_table as t; print(t.get(sys.argv[1])['tris'])" "$ID")"
blend "$B/meshy_in_blend.py" -- "$SRC" "$W/in.npz" "$TRIS"
python3 -B "$B/meshy_rig.py" "$ID" "$W/in.npz" ${OUT:+--out="$OUT"} ${OPT[@]+"${OPT[@]}"}
blend "$B/meshy_compare.py" -- "$SHOTS/견줌_$ID.png" "$A/$ID.glb" "${OUT:-$A}/${ID}_meshy_color.glb"
if [ -z "$OUT" ]; then
	python3 -B "$B/make_table.py"
	"${GODOT:-godot}" --headless --path godot --import >/dev/null 2>&1
	echo "들임 끝. 이어서 godot/tools/check.sh --only=animals 와 --only=actors"
fi
