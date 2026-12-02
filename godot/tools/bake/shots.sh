#!/usr/bin/env bash
# 구운 모형의 그림을 한꺼번에 찍음(G5). 창을 띄워서 찍으므로 열에 한 번쯤 멎으면 다시 돎.
#   godot/tools/bake/shots.sh /내보낼/폴더
set -u
cd "$(dirname "$0")/../.."
OUT="${1:?내보낼 폴더가 필요함}"
mkdir -p "$OUT/몸짓_띠"
shot() {   # shot 파일 view.gd 인자들
	local f="$1"; shift
	rm -f "$f"
	for i in 1 2 3 4; do
		godot --path . --resolution "${RES:-1920x1080}" --fixed-fps 30 --disable-vsync --script res://tools/bake/view.gd -- --out="$f" "$@" >/dev/null 2>&1
		[ -f "$f" ] && { echo "찍음 $f"; return; }
	done
	echo "실패 $f"
}
RES=3000x1700 shot "$OUT/01_이웃_전체.png" --mode=lineup --cols=10
RES=2400x1200 shot "$OUT/01_이웃_새.png" --mode=lineup --cols=7 --group=bird
RES=2400x1200 shot "$OUT/01_이웃_짐승_물고기_게_풀_사람.png" --mode=lineup --cols=9 --group=mammal,fish,crab,plant,person
n=2
for sp in crane:두루미 stork:황새 swan:큰고니; do
	id="${sp%%:*}"; ko="${sp##*:}"
	shot "$OUT/0${n}_${ko}_가까이.png" --mode=pair --id=$id --view=close
	shot "$OUT/0${n}_${ko}_게임거리.png" --mode=pair --id=$id --view=game
	shot "$OUT/0${n}_${ko}_물건사이.png" --mode=pair --id=$id --view=props
	shot "$OUT/0${n}_${ko}_머리.png" --mode=pair --id=$id --view=head
	n=$((n+1))
done
for s in "crane.glb:fly" "crane.glb:move" "crane_meshy_tex.glb:feed" "crane_meshy_tex.glb:move" "stork_meshy_color.glb:move" "swan_meshy_color.glb:feed" "otter.glb:move" "mallard.glb:fly" "seal.glb:move" "fiddler.glb:feed" "reed_s3.glb:idle"; do
	f="${s%%:*}"; c="${s##*:}"
	shot "$OUT/몸짓_띠/${f%.glb}_$c.png" --mode=strip --id=$f --clip=$c
done
shot "$OUT/몸짓_띠/pirami_move_위에서.png" --mode=strip --id=pirami.glb --clip=move --view=top
shot "$OUT/몸짓_띠/eoreumchi_move_위에서.png" --mode=strip --id=eoreumchi.glb --clip=move --view=top
