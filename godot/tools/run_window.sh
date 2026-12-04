#!/usr/bin/env bash
# 화면을 뺏지 않고 고도로 그림을 찍거나 재는 길. 설명은 run_window.py 머리말과 godot/tools/README.md 맨 위.
#   godot/tools/run_window.sh -- --path godot --resolution 1920x1080 --fixed-fps 30 --script res://tools/snap.gd -- --out=/tmp/a.png
exec python3 -B "$(dirname "$0")/run_window.py" "$@"
