#!/usr/bin/env bash
# 깃들 아이폰 내보내기. 화면 없이 Xcode 프로젝트를 뽑음. Xcode가 없어도 돎(프로젝트만 뽑고 빌드는 안 함).
#   godot/tools/export/ios.sh <내보낼 폴더> [--debug] [--no-smoke] [--review]
#   GD_IOS_TEAM_ID=ABCDE12XYZ GD_IOS_BUNDLE_ID=io.github.gw020328oss.gitdeul godot/tools/export/ios.sh ~/Desktop/dev/깃들/내보낸_것/ios
#
# 하는 일
#   1. godot/ 를 임시 폴더로 복사하고, 복사본의 export_presets.cfg에 팀 ID와 번들 ID를 넣음(저장소 파일은 안 건드림)
#   2. 복사본의 project.godot에 import_etc2_astc가 없으면 켬(없으면 고도가 오류 글 없이 내보내기를 거절함. docs/내보내기.md)
#   3. 가져오기, 내보내기(--export-release, --debug면 --export-debug)
#   4. 뽑힌 것 확인, 리소스 묶음(pck)을 화면 없이 한 번 돌려 오류가 없는지 봄
#   5. 크기를 적음. 임시 폴더는 지움
# --review: 심사에 넣는 판. 뽑기 전에 review_check.py로 teamTools 거짓, 처리방침과 문의 주소, 권한 설명 글을 봄. 걸리면 뽑지 않음
#           --review 없이 teamTools가 참이면 팀원 시험 판이라고 끝에 한 줄 적음
# 환경 변수: GODOT(고도 실행 파일, 기본 godot), GD_IOS_TEAM_ID(없으면 자리 채움 값. 서명은 안 됨),
#            GD_IOS_BUNDLE_ID(없으면 export_presets.cfg의 값)
# 끝 코드: 0 성공, 1 실패, 2 쓰는 법이 틀림. 창을 띄우지 않음.
set -u

usage() { sed -n '2,3p' "$0" | sed 's/^# \{0,1\}//'; exit 2; }

OUT=""; MODE="release"; SMOKE=1; REVIEW=0
for a in "$@"; do
	case "$a" in
		--debug) MODE="debug" ;;
		--no-smoke) SMOKE=0 ;;
		--review) REVIEW=1 ;;
		-h|--help) usage ;;
		-*) echo "모르는 옵션: $a"; usage ;;
		*) if [ -z "$OUT" ]; then OUT="$a"; else echo "내보낼 폴더가 둘임"; usage; fi ;;
	esac
done
[ -n "$OUT" ] || usage

GODOT="${GODOT:-godot}"
SRC="$(cd "$(dirname "$0")/../.." && pwd)"   # godot/ 폴더
PRESET="iOS"
mkdir -p "$OUT" || { echo "내보낼 폴더를 못 만듦: $OUT"; exit 1; }
OUT="$(cd "$OUT" && pwd)"

case "$OUT" in
	"$SRC"|"$SRC"/*) rmdir "$OUT" 2>/dev/null; echo "내보낼 폴더가 godot/ 안임. 저장소 밖으로 잡을 것: $OUT"; exit 2 ;;
esac

if [ $REVIEW -eq 1 ]; then
	python3 -I "$SRC/tools/export/review_check.py" "$SRC" || { echo "심사 판을 뽑지 않음. 위의 것을 고친 뒤 다시 뽑음"; exit 1; }
fi
TEAMTOOLS="$(python3 -I -c 'import json,sys; print(json.load(open(sys.argv[1], encoding="utf-8")).get("teamTools") is True)' "$SRC/data/release.json")"

if ! command -v "$GODOT" >/dev/null 2>&1; then echo "고도를 못 찾음: $GODOT"; exit 1; fi
VER="$("$GODOT" --version)"
case "$VER" in 4.7.2.stable*) ;; *) echo "고도 4.7.2가 아님: $VER (내보내기 틀의 판과 맞아야 함)"; exit 1 ;; esac
TPL="$HOME/Library/Application Support/Godot/export_templates/4.7.2.stable"
if [ ! -f "$TPL/ios.zip" ]; then echo "아이폰 내보내기 틀이 없음: $TPL/ios.zip"; exit 1; fi

TEAM="${GD_IOS_TEAM_ID:-}"
if [ -z "$TEAM" ]; then
	TEAM="AAAAAAAAAA"
	echo "주의: GD_IOS_TEAM_ID가 없어 자리 채움 팀 ID($TEAM)로 뽑음. Xcode에서 팀을 새로 골라야 서명됨."
fi

STAGE="$(mktemp -d "${TMPDIR:-/tmp}/gitdeul_ios_stage.XXXXXX")" || exit 1
trap 'rm -rf "$STAGE"' EXIT
rsync -a --exclude 'build/' "$SRC/" "$STAGE/proj/" || { echo "임시 복사 실패"; exit 1; }

GD_TEAM="$TEAM" GD_BUNDLE="${GD_IOS_BUNDLE_ID:-}" python3 -I - "$STAGE/proj" <<'PY' || exit 1
import os, re, sys
d = sys.argv[1]
p = os.path.join(d, "export_presets.cfg")
s = open(p, encoding="utf-8").read()
s, n = re.subn(r'application/app_store_team_id="[^"]*"', 'application/app_store_team_id="%s"' % os.environ["GD_TEAM"], s)
if n != 1: sys.exit("export_presets.cfg에서 팀 ID 줄을 못 찾음")
b = os.environ["GD_BUNDLE"]
if b:
    if not re.fullmatch(r"[A-Za-z0-9.-]+", b): sys.exit("번들 ID에는 영문, 숫자, 점, 하이픈만 쓸 수 있음: " + b)
    s, n = re.subn(r'application/bundle_identifier="[^"]*"', 'application/bundle_identifier="%s"' % b, s)
    if n != 1: sys.exit("export_presets.cfg에서 번들 ID 줄을 못 찾음")
open(p, "w", encoding="utf-8").write(s)
q = os.path.join(d, "project.godot")
t = open(q, encoding="utf-8").read()
if "vram_compression/import_etc2_astc=true" not in t:
    print("알림: 원본 project.godot에 rendering/textures/vram_compression/import_etc2_astc=true가 없음. 복사본에만 켜고 뽑음.")
    if "[rendering]\n" in t:
        t = t.replace("[rendering]\n", "[rendering]\n\ntextures/vram_compression/import_etc2_astc=true\n", 1)
    else:
        t += "\n[rendering]\n\ntextures/vram_compression/import_etc2_astc=true\n"
    open(q, "w", encoding="utf-8").write(t)
PY

LOG="$STAGE/export.log"
cd "$STAGE/proj" || exit 1
echo "고도 $VER, 번들 ID $(grep -o 'bundle_identifier="[^"]*"' export_presets.cfg | cut -d'"' -f2), 모양 $MODE"
"$GODOT" --headless --path . --import >"$STAGE/import.log" 2>&1
FLAG="--export-release"; [ "$MODE" = "debug" ] && FLAG="--export-debug"
"$GODOT" --headless --path . "$FLAG" "$PRESET" "$OUT/gitdeul.xcodeproj" >"$LOG" 2>&1
code=$?
cp "$LOG" "$OUT/export.log"

fail=0
if [ $code -ne 0 ]; then echo "걸림: 내보내기 종료 코드 $code"; fail=1; fi
if grep -qE "SCRIPT ERROR|^ERROR:" "$LOG"; then echo "걸림: 오류 줄"; grep -E -A2 "SCRIPT ERROR|^ERROR:" "$LOG" | head -30; fail=1; fi
for f in gitdeul.xcodeproj/project.pbxproj gitdeul.pck gitdeul.xcframework gitdeul/gitdeul-Info.plist PrivacyInfo.xcprivacy; do
	[ -e "$OUT/$f" ] || { echo "걸림: 뽑힌 것에 $f 가 없음"; fail=1; }
done
if [ $fail -ne 0 ]; then echo "실패. 전체 출력: $OUT/export.log"; exit 1; fi

if [ $SMOKE -eq 1 ]; then
	( cd "$OUT" && timeout 120 "$GODOT" --headless --main-pack gitdeul.pck --script "$SRC/tools/export/smoke.gd" >"$STAGE/smoke.log" 2>&1 ); sc=$?
	if [ $sc -ne 0 ] || grep -qE "SCRIPT ERROR|^ERROR:" "$STAGE/smoke.log" || ! grep -q "^SMOKE_OK" "$STAGE/smoke.log"; then
		echo "걸림: 묶음(pck)을 화면 없이 돌리다 오류 (종료 코드 $sc)"; grep -E -A2 "SCRIPT ERROR|^ERROR:" "$STAGE/smoke.log" | head -30
		grep -q "^SMOKE_OK" "$STAGE/smoke.log" || echo "끝까지 돌지 못함(SMOKE_OK 줄이 없음)"
		cp "$STAGE/smoke.log" "$OUT/smoke.log"; exit 1
	fi
	echo "묶음 한 번 돌려 봄: 오류 없음"
fi

echo "뽑았음: $OUT/gitdeul.xcodeproj"
echo "전체 $(du -sh "$OUT" | cut -f1)"
echo "리소스 묶음(pck) $(du -sh "$OUT/gitdeul.pck" | cut -f1)"
echo "  gitdeul.xcframework(고도 엔진, 기기용과 시뮬레이터용) $(du -sh "$OUT/gitdeul.xcframework" | cut -f1)"
echo "  MoltenVK.xcframework $(du -sh "$OUT/MoltenVK.xcframework" | cut -f1)"
if [ $REVIEW -eq 0 ] && [ "$TEAMTOOLS" = "True" ]; then
	echo "주의: teamTools 참. 팀원 시험 판(TestFlight)으로만 씀. 심사 판은 teamTools를 거짓으로 하고 --review로 뽑음"
fi
echo "다음: Xcode에서 gitdeul.xcodeproj를 열고 Signing & Capabilities에서 팀을 고름(docs/내보내기.md)"
exit 0
