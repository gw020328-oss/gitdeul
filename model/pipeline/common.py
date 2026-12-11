"""흐름 검사에서 함께 쓰는 것: 길, 읽기, 결과 한 줄의 모양.

있는 단계 스크립트(model/scripts)와 캐시(model/cache)는 읽기만 함. 쓰는 곳은 pipeline/결과/ 하나뿐임."""
import sys
from pathlib import Path

MODEL = Path(__file__).resolve().parents[1]          # model/
ROOT = MODEL.parent                                  # 깃들/
CACHE = MODEL / "cache"
SCRIPTS = MODEL / "scripts"
RAW = ROOT / "data_raw"
OUT = MODEL / "pipeline" / "결과"

# 단계 스크립트의 도우미(geo.py, feat.py)를 고치지 않고 그대로 불러 씀
if str(SCRIPTS) not in sys.path:
    sys.path.insert(0, str(SCRIPTS))


def read_parquet(path, columns=None):
    """parquet 을 DuckDB 로 읽어 pandas 표로 돌려줌.
    이 환경에는 pyarrow 가 없음(허락받은 여덟 개에 없음). DuckDB 가 parquet 을 직접 읽음."""
    import duckdb
    rel = duckdb.read_parquet(str(path))
    if columns:
        rel = rel.select(*[duckdb.ColumnExpression(c) for c in columns])
    return rel.df()


def fmt(n):
    """숫자를 1,234 꼴로"""
    if isinstance(n, float) and not n.is_integer():
        return f"{n:,.3f}"
    return f"{int(n):,}"
