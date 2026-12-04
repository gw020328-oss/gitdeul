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

"$GODOT" --headless --path . --import >"$LOG" 2>&1
import_code=$?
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
if [ $bad -ne 0 ]; then
	echo "확인 실패. 전체 출력: godot/$LOG"
	exit 1
fi
echo "확인 통과"
exit 0
