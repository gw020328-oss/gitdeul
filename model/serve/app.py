"""겨울 들녘 판단 창구를 웹 서버로 감싼 것 (GD-22).
계산은 모두 judge.py 가 한다. 이 파일은 요청을 받아 judge() 에 넘기고 답을 돌려주기만 한다.

띄우기 (저장소 맨 위 폴더에서)
    pip install -r model/serve/requirements.txt
    python -m uvicorn app:app --app-dir model/serve --port 8000

창구
    POST /judge   요청 본문(JSON)을 judge() 에 넘기고 결과를 돌려줌. 모양은 docs/주고받는_값.md
    GET  /health  살아 있는지만 알려 줌

허용하는 주소(CORS)는 아래 ORIGINS 다. 더 넣으려면 환경 변수 GD_ORIGINS 에 쉼표로 이어 적는다.
"""
import os
import sys
from functools import lru_cache
from pathlib import Path

from fastapi import FastAPI, Request
from fastapi.concurrency import run_in_threadpool
from fastapi.middleware.cors import CORSMiddleware
from fastapi.responses import JSONResponse

sys.path.insert(0, str(Path(__file__).resolve().parent))
import judge as J  # noqa: E402  (같은 폴더의 judge.py)

ORIGINS = ["https://gw020328-oss.github.io", "http://localhost:8765"]
ORIGINS += [o.strip() for o in os.environ.get("GD_ORIGINS", "").split(",") if o.strip()]

CODES = sorted(J.CODE2TILE)  # P Q S M W R F G V H

app = FastAPI(title="깃들 판단 창구", version="1")
app.add_middleware(CORSMiddleware, allow_origins=ORIGINS, allow_methods=["GET", "POST"], allow_headers=["Content-Type"])


def _count(v):
    """0 이상의 정수면 그 값, 아니면 None. true/false 와 3.5 같은 값은 받지 않는다"""
    if isinstance(v, bool):
        return None
    if isinstance(v, float) and v.is_integer():
        v = int(v)
    return v if isinstance(v, int) and v >= 0 else None


def check(inp):
    """요청이 맞으면 None, 틀리면 짧은 까닭"""
    if not isinstance(inp, dict):
        return "요청은 JSON 객체여야 해요"
    counts = inp.get("counts")
    if not isinstance(counts, dict):
        return "counts 가 없거나 객체가 아니에요"
    for k, v in counts.items():
        if k not in J.CODE2TILE:
            return f"모르는 칸 이름이에요: {k} (쓸 수 있는 이름: {' '.join(CODES)})"
        if _count(v) is None:
            return f"칸 수는 0 이상의 정수여야 해요: {k}"
    if "signs" in inp and _count(inp["signs"]) is None:
        return "signs 는 0 이상의 정수여야 해요"
    return None


@lru_cache(maxsize=512)
def _judge(counts, signs, intruder):
    """judge() 는 한 번에 몇 초가 걸린다(귀띔을 찾느라). 같은 요청은 같은 답이라 한 번 셈한 것은 적어 둔다"""
    inp = {"counts": dict(counts), "signs": signs}
    if intruder:
        inp["intruder"] = True
    return J.judge(inp)


def bad(why):
    return JSONResponse({"error": why}, status_code=400)


@app.get("/health")
def health():
    return {"ok": True, "zone": "field", "mode": J.mode, "species": len(J.M["species"])}


@app.post("/judge")
async def judge(request: Request):
    try:
        inp = await request.json()
    except Exception:
        return bad("요청 본문이 JSON 이 아니에요")
    why = check(inp)
    if why:
        return bad(why)
    counts = tuple(sorted((k, _count(v)) for k, v in inp["counts"].items() if _count(v)))
    return await run_in_threadpool(_judge, counts, _count(inp.get("signs", 0)), bool(inp.get("intruder")))
