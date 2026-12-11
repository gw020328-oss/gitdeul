#!/bin/bash
# 깃들 자료 흐름의 파이썬 환경을 바탕화면(iCloud) 밖 ~/gitdeul_env 에 만듦.
#   bash pipeline/setup_env.sh          uv.lock 이 있으면 그 판 그대로 깖 (다시 만들기)
#   bash pipeline/setup_env.sh lock     pyproject.toml 로 uv.lock 을 새로 만든 뒤 깖
# 받는 곳은 PyPI 뿐임. uv 는 웹 설치 스크립트가 아니라 PyPI 의 wheel 에서 꺼냄.
# 파이썬은 이미 깔린 anaconda 3.13 을 바탕으로만 씀(anaconda 자체는 고치지 않음). uv 가 파이썬을 따로 받지 않게 막음.
set -euo pipefail
cd "$(dirname "$0")/.."
ENV="$HOME/gitdeul_env"
PY="${GITDEUL_PYTHON:-/opt/anaconda3/bin/python3.13}"
UV_VERSION=0.13.13
export UV_PROJECT_ENVIRONMENT="$ENV/venv" UV_CACHE_DIR="$ENV/uv_cache" UV_PYTHON_DOWNLOADS=never
mkdir -p "$ENV/wheels" "$ENV/bin"

if [ ! -x "$ENV/bin/uv" ]; then
  "$PY" -m pip download "uv==$UV_VERSION" --no-deps --only-binary=:all: --no-cache-dir -d "$ENV/wheels"
  W=$(ls "$ENV"/wheels/uv-$UV_VERSION-*.whl | head -1)
  unzip -o -j "$W" "uv-$UV_VERSION.data/scripts/uv" -d "$ENV/bin"
  chmod +x "$ENV/bin/uv"
fi
UV="$ENV/bin/uv"
"$UV" --version

if [ "${1:-}" = "lock" ] || [ ! -f uv.lock ]; then
  "$UV" lock --python "$PY"
fi
"$UV" sync --frozen --python "$PY"
"$UV" pip list --python "$ENV/venv/bin/python"
