#!/usr/bin/env bash
# 깃들 고도 판의 확인 명령. 가져오기와 시험 전부를 돌리고, 하나라도 걸리면 1로 끝남.
#   godot/tools/check.sh                 저장소 어디서 불러도 됨
#   godot/tools/check.sh --only=core     파일 이름에 core가 든 시험만
#   GODOT=/다른/자리/godot godot/tools/check.sh
# 걸리는 것: 가져오기나 시험의 종료 코드가 0이 아님, 출력에 SCRIPT ERROR, Parse Error, ERROR: 줄이 있음,
#            달리개의 마지막 줄(결과:)이 없음(구문 오류로 달리개가 아예 돌지 못한 경우. 이때 고도는 0으로 끝남)
# 출력 전체는 godot/.godot/check.log 에 남음.
set -u
cd "$(dirname "$0")/.." || exit 1
GODOT="${GODOT:-godot}"
mkdir -p .godot
LOG=.godot/check.log

# 여러 작업 사본이 같은 때에 확인을 돌려도 서로 부딪치지 않게, 이 실행만의 홈 폴더를 씀. 고도의 user://(설정, 저장, 사진)가 홈 아래에 있으므로
# 진짜 user://settings.cfg와 save.json을 읽거나 쓰지 않고 다른 실행과 나누지도 않음(12월 7일 걷기 시험이 흔들린 일)
# TMPDIR 끝의 /를 뗌: 경로에 //가 끼면 고도의 파일 이름 바꾸기(저장의 .bak)가 실패함
CHECK_HOME="$(mktemp -d "$(printf '%s' "${TMPDIR:-/tmp}" | sed 's:/*$::')/gitdeul_check_home.XXXXXX")"
trap 'rm -rf "$CHECK_HOME"' EXIT
export HOME="$CHECK_HOME"
# 고도의 user://는 맥에서는 $HOME 아래이지만, 리눅스는 $XDG_DATA_HOME, 윈도우는 %APPDATA% 아래임. 맥이 아닌 곳에서는 이 둘도 이 실행만의 자리로 돌림
# (맥에서는 아래 두 줄이 아무 일도 안 함. 리눅스와 윈도우에서는 확인 못 함)
export XDG_DATA_HOME="$CHECK_HOME/.local/share"
if command -v cygpath >/dev/null 2>&1; then export APPDATA="$(cygpath -w "$CHECK_HOME")"; fi

"$GODOT" --headless --path . --import >"$LOG" 2>&1
import_code=$?
# --fixed-fps는 쓰지 않음: 따로 도는 셈(계획기, 설명)과 미뤄 쓰는 저장을 장면 수로 기다리는 시험이 깨짐
"$GODOT" --headless --path . --script res://tests/run.gd -- "$@" >>"$LOG" 2>&1
test_code=$?

bad=0
if [ $import_code -ne 0 ]; then echo "걸림: 가져오기 종료 코드 $import_code"; bad=1; fi
if [ $test_code -ne 0 ]; then echo "걸림: 시험 종료 코드 $test_code"; bad=1; fi
if grep -nE "SCRIPT ERROR|Parse Error|^ERROR:" "$LOG" >/dev/null; then
	echo "걸림: 오류 줄"
	grep -nE -A1 "SCRIPT ERROR|Parse Error|^ERROR:" "$LOG" | head -40
	bad=1
fi
if ! grep -q "^결과:" "$LOG"; then echo "걸림: 시험 달리개가 끝까지 돌지 못함(결과: 줄이 없음)"; bad=1; fi

grep -E "^결과:|FAIL" "$LOG"
# 이 운영체제에서 못 돌려 건너뛴 시험(결과 줄 맨 끝의 ", 건너뜀 N"과 같은 것)을 이름과 까닭까지 보임. 맥에서는 없음
grep -E "^  건너뜀:" "$LOG" | sort | uniq -c | head -20
if [ $bad -ne 0 ]; then
	echo "확인 실패. 전체 출력: godot/$LOG"
	exit 1
fi
echo "확인 통과"
exit 0
