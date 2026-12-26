#!/bin/bash
# 깃들 모델의 자료 흐름을 DVC 로 돌림 (model/dvc.yaml).
#   bash pipeline/repro.sh              바뀐 단계와 그 뒤를 모두
#   bash pipeline/repro.sh field_js     앱 파일(export/student_field.js)까지 가는 길만
#   bash pipeline/repro.sh --dry        돌릴 단계만 보여 줌
# 환경은 바탕화면(iCloud) 밖 ~/gitdeul_env, DVC 저장소는 ~/gitdeul_dvc (.dvc/config.local).
set -euo pipefail
cd "$(dirname "$0")/.."
export UV_PROJECT_ENVIRONMENT="$HOME/gitdeul_env/venv"
export UV_CACHE_DIR="$HOME/gitdeul_env/uv_cache"
export UV_PYTHON_DOWNLOADS=never
UV="${UV:-$HOME/gitdeul_env/bin/uv}"
PY="${GITDEUL_PYTHON:-/opt/anaconda3/bin/python3.13}"
exec "$UV" run --frozen --python "$PY" dvc repro "$@"
