# tools

| 자리 | 무엇 | 주인 |
|---|---|---|
| `check.sh` | 확인 명령(가져오기와 시험 전부) | G0 |
| `import/glb_import.gd` | glb 가져오기 기본 스크립트 | G0(통합 차례에서만 고침) |
| `snap.gd` | 메인 장면을 띄워 그림 한 장 찍기 | G0. 아래 `shots/`가 섰으니 갈아타고 지워도 됨(아래 "갈아타기") |
| `renderer_check/` | G0의 렌더러 시험(판, 그림자, 풀 2천) | G0. `bench.gd`가 섰으니 지워도 됨. 렌더러를 바꿔 견주는 일(`--rendering-method`)을 또 할 때만 둠 |
| `sync_data.py`, `golden/`, `balance_sim.gd` | 자료 복사, 금본 비교, 균형 모의 | G1 |
| `shots/`, `compare.py`, `bench.gd` | 장면 찍기, 그림 견주기, 빠르기 재기 | G8 (아래) |
| `bake/` | 이웃 모형 굽기 | G5 |
| `fonts/` | 글꼴 줄이기 | G7 |
| `export/` | 내보내기 | G9 |

## 장면 찍기, 견주기, 빠르기 재기 (G8)

웹 판의 `shots.js`와 `--bench=1`에 해당하는 도구임. 사람 없이 "그림이 어떻게 바뀌었는지"와 "느려지지 않았는지"를 확인함. 설계는 `docs/엔진_옮기기/설계.md` 12장.

필요한 것: 고도 4.7.2, 파이썬 3, Pillow, numpy(`pip install pillow numpy`). 창을 띄우니 화면이 있는 맥에서 돌림(`--headless`는 그림을 그리지 않음). 도는 동안 창이 잠깐씩 뜸.

### 명령 한 줄씩

저장소 맨 위(`godot/`의 위)에서 돌림. 작업 사본마다 처음 한 번 `godot --headless --path godot --import`를 돌려 둠.

장면 목록 보기

```bash
python3 godot/tools/shots/run.py --list
```

찍기. 묶음 이름(`blank`, `props`), 장면 이름, 쉼표로 여럿, `all`을 줌. 장면마다 창을 따로 띄움

```bash
python3 godot/tools/shots/run.py --set=blank --out=/어디/폴더
```

같은 그림이 나오는지 보기. 세 번 찍어 둘째와 셋째를 첫째와 화소로 견줌. 다르면 1로 끝남

```bash
python3 godot/tools/shots/run.py --set=blank --repeat=3 --out=/어디/폴더
```

품질 단계를 바꿔 찍기(`phone_low`, `phone_mid`, `pc_low`, `pc_mid`, `pc_high`)

```bash
python3 godot/tools/shots/run.py --set=blank --tier=pc_low --out=/어디/폴더
```

견주기. 두 폴더에 같은 이름의 그림이 있는 것끼리 견줌

```bash
python3 godot/tools/compare.py <앞 폴더> <뒤 폴더> <남길 폴더>
```

빠르기 재기. 품질 단계마다(기본 다섯 모두) 한 장면 시간, 그리기 횟수, 세모 수를 표로 냄. `--repeat=2`로 두 번 재서 가운데 값이 얼마나 어긋나는지도 적음

```bash
python3 godot/tools/shots/run.py bench --set=blank_tend_day --out=/어디/폴더
```

고도 명령으로 바로 돌리는 꼴(창이 멈추면 다시 해 주는 것은 `run.py`뿐이라, 여기서는 직접 다시 함)

```bash
godot --path godot --resolution 1920x1080 --fixed-fps 30 --script res://tools/shots/shots.gd -- --set=blank --out=/어디/폴더
```

```bash
godot --path godot --resolution 1920x1080 --script res://tools/bench.gd -- --set=blank_tend_day
```

### 찍은 것이 남기는 것

- `<폴더>/<장면 이름>.png`: 창 크기 그대로의 그림(PC 1920x1080, 폰 1200x540)
- `<폴더>/manifest.json`: 장면마다 크기, 단계, 렌더러, 그리기 횟수, 세모 수, 건너뛴 것(메모)
- 견주기가 남기는 것: `견준_결과.tsv`와 `.json`(숫자), `<이름>_sheet.png`(앞, 뒤, 차이를 가로로 붙인 그림. 각 반 크기), `<이름>_diff.png`(차이만. 원래 크기, 네 배로 키움, 같은 화소는 검정)

### 견주기의 숫자

웹 판 `shots.js diff`와 같은 뜻이고 같은 두 그림에서 같은 값이 나옴(G8이 확인함). 평균 차이(0~255), 크게 다른 화소(%, 12 초과), 빨강 초록 파랑(뒤에서 앞을 뺀 평균. 부호로 밝아졌는지 어두워졌는지 앎), 밝기 앞과 뒤. 웹 판에 없던 것으로 다른 화소 수와 가장 큰 채널 차이를 더했음.

- 같은 장면은 화소까지 같음. 그러니 다른 화소가 하나라도 있으면 그림이 바뀐 것이고, 숫자가 작아도 뜻이 있음
- `--exact`를 주면 하나라도 다를 때 1로 끝남, `--max-mean=0.5`면 평균 차이가 그보다 클 때 1로 끝남. 주지 않으면 다른 것이 있어도 0으로 끝남(견주기는 보고서이므로)
- 크기가 다르거나 한쪽에만 있는 그림은 표에 알림으로 남음

### 전과 뒤를 견주는 차례

예: main의 것과 내 가지의 것

1. 내 가지에서 바꾸기 전 판을 찍음. main 사본이 `gitdeul_main/`처럼 따로 있으면 거기서, 없으면 `git worktree add`로 만들어 `--import`를 한 번 돌림. 찍는 도구는 같은 것(내 가지의 `tools/`)을 쓰는 것이 안전함. main에 `tools/shots/`가 아직 없으면 내 가지의 `godot/tools/shots/`를 main 사본에 복사해 찍음(복사는 둘 다 커밋하지 않음)
2. 각 사본에서 같은 묶음을 찍음

```bash
python3 godot/tools/shots/run.py --set=blank --out=/어디/전
python3 godot/tools/shots/run.py --set=blank --out=/어디/후
```

3. 견줌

```bash
python3 godot/tools/compare.py /어디/전 /어디/후 /어디/견줌
```

4. `견줌/견준_결과.tsv`의 숫자와 `*_sheet.png`를 봄. 바란 곳만 바뀌었는지 눈으로 확인하고, 총괄에 줄 때는 `*_sheet.png`를 붙임

빠르기도 같은 차례: 두 사본에서 `bench`를 돌려 `bench.md`를 견줌. 값은 흔들리므로(아래) 30% 안쪽 차이는 뜻이 없음.

### 자기 장면을 더하는 법

`godot/tools/shots/sets.json`의 `scenes`에 줄 하나를 더하면 됨. 줄 하나가 장면 하나이고, 이름이 그림 이름이 됨. 다른 곳은 고치지 않음.

```json
"open_tend_dusk": {"set": "open", "setup": "res://world/zones/field/shots.gd", "mode": "tend", "time": "dusk", "tier": "pc_mid", "size": "pc", "zone": "field"},
```

| 열쇠 | 뜻 | 값 |
|---|---|---|
| `set` | 묶음 이름. 새 이름을 쓰면 새 묶음이 생김 | 영어 소문자 |
| `setup` | 장면을 차리는 법 | `empty`(메인 장면 그대로), `props`(G0의 시험 물건 셋), 또는 스크립트 경로 `res://...` |
| `mode` | 화면 | `tend`, `walk` |
| `time` | 하루의 때 | `dawn`, `day`, `dusk`, `night`(sets.json 위쪽 `times`에 0~1 값) |
| `tier` | 품질 단계 | `phone_low` ... `pc_high` |
| `size` | 창 크기 | `pc` 1920x1080, `phone` 1200x540(위쪽 `sizes`에 더 둘 수 있음) |
| `zone` | 구역(고르게) | 구역 id |
| `screen` | 띄울 창(고르게) | 창 id |
| `camera` | 카메라 자리(고르게). 주면 장면 위에 카메라를 하나 얹어 씀 | `{"from": [x,y,z], "at": [x,y,z], "fov": 40}` |
| `frames` | 찍기 전에 기다릴 장면 수(고르게) | 기본 90 |
| `args` | `shot_setup`에 넘길 자기만의 값(고르게). 도구는 뜻을 모르고 그대로 넘김 | 사전 |

장면을 차리는 일은 `shot_kit.gd`가 차례대로 함: 품질 단계, 창 크기, 메인 장면, 화면, 구역, 때, `setup`, 창(UI), 카메라, 기다림. 자기 영역이 붙이는 자리는 셋이고, 함수가 없으면 건너뛰고 manifest의 메모에 적힘(오류로 치지 않음).

- 구역: `World`에 `func set_zone(zone_id: String)`(G2, G12, G14)
- 때: `World`에 `func set_clock(frac: float)`. 0~1은 웹 판 `config.js`의 `phases`와 같은 뜻의 하루 가운데 자리임. 이 함수가 서기 전에는 도구가 해 빛만 바꿔 때를 흉내 냄(메모에 적힘). 선 뒤에는 이 함수가 불림
- 창: `UI`에 `func show_screen(screen_id: String)`(G7, G10, G11)
- 그 밖에 장면을 차려야 할 것(땅 모양, 이웃 놓기, 날짜 맞추기)은 `setup`에 스크립트 경로를 줌. 그 스크립트에 `func shot_setup(main: Node, scene: Dictionary) -> void`를 두면 `await`까지 해서 불림(`scene`은 그 줄의 사전. 자기만의 값은 `args`에 담아 `scene["args"]`로 읽음. 장면 줄에는 위 표의 열쇠만 쓸 수 있음). 메인 장면 안만 고치고 치우는 것은 도구가 함
- 같은 장면은 같은 그림이어야 함. `shot_setup`에서 난수를 쓰면 씨를 고정함(`seed(...)`, `RandomNumberGenerator.seed`). 시간이 흐르는 것은 `--fixed-fps 30`이 같게 만들어 줌

넣은 뒤 확인: `godot/tools/check.sh`(`tests/test_tools_catalog.gd`가 sets.json의 틀을 봄)와 `python3 godot/tools/shots/run.py --set=<내 묶음> --repeat=2 --out=...`(같은 그림이 나오는지).

### 창이 그리기를 멈출 때

이 컴퓨터에서는 창이 그리기를 멈추는 일이 가끔 있음. 같은 컴퓨터에서 다른 세션이 창을 함께 띄우고 있을 때 더 잦음(G8이 두 세션이 겹친 때 연달아 멈추는 것을 봄).

- `run.py`는 장면마다 새 고도 프로세스를 띄움. 시간(`--timeout`, 기본 60초)이 넘으면 죽이고 다시 함(`--retries`, 기본 2번). `--fixed-fps` 길에서는 시간이 게임 시간이라 창이 멈추면 실제로는 1~2초 만에 넘음
- 고도가 오류를 냈을 때(`SCRIPT ERROR`, `Parse Error`, `ERROR:` 줄, 0이 아닌 종료 코드)는 다시 하지 않고 실패로 셈. 끝내 못 찍은 장면이 있으면 1로 끝남
- 이 도구끼리는 잠금 파일(`$TMPDIR/gitdeul_godot_window.lock`)로 차례를 서므로, 세션 둘이 `run.py`를 동시에 돌려도 창이 겹치지 않음. 도구를 거치지 않고 따로 띄운 창은 막지 못함
- 빠르기를 잴 때는 다른 고도 창이 없어지길 최대 120초(`--quiet-wait`) 기다림. 그래도 남아 있으면 경고를 내고 잼. 그 값은 흔들림

### 빠르기 재기에서 알아 둘 것

- 한 장면 시간은 벽시계 시간임. 수직 동기와 초당 장면 한도를 끄고, 되풀이마다 평균을 내서(기본 9번 x 300장면) 그 가운데 값을 씀. 흔들림은 되풀이 평균들의 (가장 큰 값 - 가장 작은 값) / 가운데 값
- 이 컴퓨터(Metal)에서는 GPU 시간 재기 값이 0이라 GPU 시간을 따로 못 봄. 한 장면이 2ms 안팎인 가벼운 장면에서는 두 번 잰 가운데 값이 보통 20% 안팎, 다른 세션의 창이 돌고 있으면 60~110%까지 어긋남(G8이 12월 2~3일에 잰 것: 다른 창이 없을 때 blank_tend_day 다섯 단계의 두 번 차이가 0.1~36%, props_tend_day는 20~110%). 그래서 30% 안쪽 차이는 뜻이 없다고 봄. 장면이 무거워져(5~8ms) 비율이 줄 것을 기대하나 아직 재지 못함. 그리기 횟수와 세모 수는 흔들리지 않으니 이것이 먼저 늘었는지를 봄. 같은 값을 여러 번 재서 비교할 때는 `--repeat=2`로 어긋남을 함께 보고, 새벽이나 다른 세션이 쉴 때 잼
- 폰의 빠르기는 이 도구로 잴 수 없음(설계 12장). 폰에서 사람이 켜서 숫자를 받음

### 갈아타기

- `snap.gd --out=a.png --mode=walk`를 쓰던 곳은 `python3 godot/tools/shots/run.py --set=blank_walk_day --out=폴더`로. 장면이 없으면 `sets.json`에 줄 하나를 더함
- G0의 `renderer_check/`로 재던 곳은 `bench`로. `--set=props_tend_day`처럼 장면을 고름
- `snap.gd`와 `renderer_check/`는 이 도구가 서서 필요 없어졌고, 지우는 것은 총괄이 합칠 때 함(G8은 두 폴더를 건드리지 않았음)
