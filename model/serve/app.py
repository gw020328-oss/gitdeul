"""겨울 들녘 판단 창구를 웹 서버로 감싼 것 (GD-22).
계산은 모두 judge.py 가 한다. 이 파일은 요청을 받아 judge() 에 넘기고 답을 돌려주기만 한다.

띄우기 (저장소 맨 위 폴더에서)
    pip install -r model/serve/requirements.txt
    python -m uvicorn app:app --app-dir model/serve --port 8000

창구
    POST /judge   요청 본문(JSON)을 judge() 에 넘기고 결과를 돌려줌. 모양은 docs/주고받는_값.md
    GET  /health  살아 있는지와 어느 모델이 떠 있는지(version, md5)를 알려 줌

모델 파일(model/export/student_field.json)은 띄울 때 한 번 읽는다. 파일이 바뀌면 다시 배포한다.
허용하는 주소(CORS)는 아래 ORIGINS 다. 더 넣으려면 환경 변수 GD_ORIGINS 에 쉼표로 이어 적는다.

공개 주소에 두는 것이라 세 가지를 막아 둔다.
    - 칸 수와 signs 의 위쪽 끝(MAX_CELLS), 본문 크기(MAX_BODY). 본문은 MAX_BODY 까지만 읽고 넘으면 더 받지 않음
    - intruder 는 JSON 의 true, false 만 받음. "false" 같은 글은 참으로 읽히므로 400
    - judge() 는 한 번에 몇 초가 걸리므로 한꺼번에 도는 수(WORKERS)와 기다리는 수(QUEUE)를 묶음. 넘치면 503.
      차례를 기다리다 끊긴 요청은 줄에서 뺌(기다리는 사람이 없는 판은 셈하지 않음)
"""
import asyncio
import hashlib
import json
import os
import sys
from collections import OrderedDict
from pathlib import Path

from fastapi import FastAPI, Request
from fastapi.concurrency import run_in_threadpool
from fastapi.middleware.cors import CORSMiddleware
from fastapi.responses import JSONResponse

sys.path.insert(0, str(Path(__file__).resolve().parent))
import judge as J  # noqa: E402  (같은 폴더의 judge.py)

ORIGINS = ["https://gw020328-oss.github.io", "http://localhost:8765"]
ORIGINS += [o.strip() for o in os.environ.get("GD_ORIGINS", "").split(",") if o.strip()]

CODES = sorted(J.CODE2TILE)  # F G H M P Q R S V W
MAX_CELLS = 200   # 판 하나의 칸 수. 게임의 들녘은 37칸
MAX_BODY = 2048   # 요청 본문의 바이트 수
WORKERS = max(1, int(os.environ.get("GD_JUDGE_WORKERS", "2")))   # 한꺼번에 도는 judge() 의 수
QUEUE = max(0, int(os.environ.get("GD_JUDGE_QUEUE", "8")))       # 차례를 기다리는 요청의 수
CACHE = 512       # 적어 두는 답의 수
LOOK = 0.25       # 기다리는 요청이 끊겼는지 보는 간격(초)

# 떠 있는 모델. judge.py 가 읽은 것과 같은 파일
MODEL_PATH = Path(os.environ.get("GD_MODEL_JSON") or (Path(__file__).resolve().parents[1] / "export/student_field.json"))
MODEL = {"file": MODEL_PATH.name, "version": J.M.get("version"), "md5": hashlib.md5(MODEL_PATH.read_bytes()).hexdigest()}

app = FastAPI(title="깃들 판단 창구", version="1", docs_url=None, redoc_url=None, openapi_url=None)
app.add_middleware(CORSMiddleware, allow_origins=ORIGINS, allow_methods=["GET", "POST"], allow_headers=["Content-Type"])


def _count(v):
    """0 이상 MAX_CELLS 이하의 정수면 그 값, 아니면 None. true/false 와 3.5 같은 값은 받지 않는다"""
    if isinstance(v, bool):
        return None
    if isinstance(v, float) and v.is_integer():
        v = int(v)
    return v if isinstance(v, int) and 0 <= v <= MAX_CELLS else None


def read(inp):
    """요청을 읽어 (열쇠, None) 을, 틀리면 (None, 짧은 까닭) 을 돌려준다.
    열쇠는 (칸 수 묶음, 푯말 수, 불청객) 이고, judge() 에는 이 열쇠로 다시 만든 요청만 넘긴다"""
    if not isinstance(inp, dict):
        return None, "요청은 JSON 객체여야 해요"
    counts = inp.get("counts")
    if not isinstance(counts, dict):
        return None, "counts 가 없거나 객체가 아니에요"
    for k, v in counts.items():
        if k not in J.CODE2TILE:
            return None, f"모르는 칸 이름이에요: {k} (쓸 수 있는 이름: {' '.join(CODES)})"
        if _count(v) is None:
            return None, f"칸 수는 0 이상 {MAX_CELLS} 이하의 정수여야 해요: {k}"
    cells = sum(_count(v) for v in counts.values())
    if cells < 1:
        return None, "칸이 하나도 없어요"
    if cells > MAX_CELLS:
        return None, f"칸 수를 모두 더해 {MAX_CELLS} 이하여야 해요"
    signs = _count(inp.get("signs", 0))
    if signs is None:
        return None, f"signs 는 0 이상 {MAX_CELLS} 이하의 정수여야 해요"
    intruder = inp.get("intruder", False)
    if not isinstance(intruder, bool):
        return None, "intruder 는 true 나 false 여야 해요"
    return (tuple(sorted((k, _count(v)) for k, v in counts.items() if _count(v))), signs, intruder), None


def compute(key):
    counts, signs, intruder = key
    inp = {"counts": dict(counts), "signs": signs}
    if intruder:
        inp["intruder"] = True
    return J.judge(inp)


# 같은 요청은 같은 답이라 한 번 셈한 것은 적어 둔다. 셈하는 중인 같은 요청은 그 셈을 함께 기다린다.
# 아래 셋은 서버의 한 줄기(이벤트 루프)에서만 만지므로 잠금이 필요 없다. judge() 는 함께 쓰는 값을 고치지 않아 여럿이 한꺼번에 돌아도 답이 같다
_done = OrderedDict()   # 열쇠 -> 답
_going = {}             # 열쇠 -> 셈하는 중이거나 차례를 기다리는 일(Job)
_slots = asyncio.Semaphore(WORKERS)


class Busy(Exception):
    pass


class Gone(Exception):
    """묻던 쪽이 끊김"""


class Job:
    """판 하나의 셈. 요청과 따로 돌아서, 묻던 쪽이 끊겨도 함께 기다리는 다른 요청은 답을 받는다"""

    def __init__(self, key):
        self.key = key
        self.fut = asyncio.get_running_loop().create_future()
        self.waiters = 0       # 이 답을 기다리는 요청의 수
        self.started = False   # 셈을 시작했는가(시작한 셈은 멈출 수 없음)
        self.task = None


async def work(job):
    try:
        async with _slots:
            job.started = True
            out = await run_in_threadpool(compute, job.key)
        _done[job.key] = out
        if len(_done) > CACHE:
            _done.popitem(last=False)
        job.fut.set_result(out)
    except asyncio.CancelledError:
        job.fut.cancel()
        raise
    except Exception as e:
        job.fut.set_exception(e)
        job.fut.exception()   # 기다리는 요청이 없어도 경고가 남지 않게
    finally:
        if _going.get(job.key) is job:
            del _going[job.key]


async def answer(key, request):
    if key in _done:
        _done.move_to_end(key)
        return _done[key]
    job = _going.get(key)
    if job is None:
        if len(_going) >= WORKERS + QUEUE:
            raise Busy()
        job = _going[key] = Job(key)
        job.task = asyncio.create_task(work(job))
    job.waiters += 1
    try:
        while True:
            await asyncio.wait({job.fut}, timeout=LOOK)
            if job.fut.done():
                return job.fut.result()
            if await request.is_disconnected():
                raise Gone()
    finally:
        job.waiters -= 1
        # 기다리는 요청이 하나도 없고 아직 차례가 오지 않은 판은 줄에서 뺀다. 묻자마자 끊은 요청이 줄을 채워 남의 요청이 503 을 받던 것
        if job.waiters == 0 and not job.started and not job.fut.done():
            job.task.cancel()
            if _going.get(key) is job:
                del _going[key]


async def read_body(request):
    """본문을 MAX_BODY 까지만 읽어 돌려준다. 넘으면 None.
    request.body() 는 길이를 알리지 않은 본문(Transfer-Encoding: chunked)을 끝까지 메모리에 받아서, 300MB 를 보내면 서버가 그만큼 먹었다"""
    buf = bytearray()
    async for chunk in request.stream():
        buf += chunk
        if len(buf) > MAX_BODY:
            return None
    return bytes(buf)


def bad(why, status=400, headers=None):
    return JSONResponse({"error": why}, status_code=status, headers=headers)


@app.get("/health")
def health():
    return {"ok": True, "zone": "field", "mode": J.mode, "species": len(J.M["species"]), "model": MODEL}


@app.post("/judge")
async def judge(request: Request):
    size = request.headers.get("content-length", "")
    if size.isdigit() and int(size) > MAX_BODY:
        return bad("요청 본문이 너무 커요")
    body = await read_body(request)
    if body is None:
        return bad("요청 본문이 너무 커요", headers={"Connection": "close"})
    try:
        inp = json.loads(body)
    except Exception:
        return bad("요청 본문이 JSON 이 아니에요")
    key, why = read(inp)
    if why:
        return bad(why)
    try:
        return await answer(key, request)
    except Gone:
        return bad("요청이 끊겼어요", 499)   # 받을 쪽이 없는 답. 기록에만 남음
    except Busy:
        return bad("지금 판단이 밀려 있어요. 조금 뒤에 다시 물어 주세요", 503, {"Retry-After": "5"})
