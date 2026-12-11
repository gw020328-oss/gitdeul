#!/bin/bash
# 깃들 자료 흐름: 자료 검사와 좌표 검증을 한 번에 돌림.
#   bash pipeline/run.sh            모두 (2분 안팎)
#   bash pipeline/run.sh tables     자료 검사만
#   bash pipeline/run.sh proj       좌표 검증만
# 환경과 내려받은 것은 바탕화면(iCloud) 밖의 ~/gitdeul_env 에 둠.
set -euo pipefail
cd "$(dirname "$0")/.."
export UV_PROJECT_ENVIRONMENT="$HOME/gitdeul_env/venv"
export UV_CACHE_DIR="$HOME/gitdeul_env/uv_cache"
export UV_PYTHON_DOWNLOADS=never
UV="${UV:-$HOME/gitdeul_env/bin/uv}"
PY="${GITDEUL_PYTHON:-/opt/anaconda3/bin/python3.13}"
exec "$UV" run --frozen --python "$PY" python -m pipeline "$@"
