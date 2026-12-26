# tools

## 창을 띄우는 일은 이 길 하나로 (12월 3일, 먼저 읽을 것)

고도 창이 뜰 때마다 사용자의 화면이 그쪽으로 넘어가 일을 막았음. 그래서 창을 띄우는 모든 일(찍기, 재기, 그림 한 장)은 `tools/run_window.py` 하나를 거침. 창이 뜨는 고도 명령을 직접 돌리지 않음.

```bash
godot/tools/run_window.sh -- --path godot --resolution 1920x1080 --fixed-fps 30 --script res://tools/snap.gd -- --out=/절대/자리/a.png --mode=walk
```

장면 찍기와 빠르기 재기는 `python3 godot/tools/shots/run.py ...`가 이 길을 저절로 씀(아래 "장면 찍기, 견주기, 빠르기 재기").

지키는 것
- 잠금(12월 3일 고침): 창은 한 번에 하나만 뜸. 잠금($TMPDIR/gitdeul_godot_window.lock)은 창이 실제로 뜨는 동안만 쥠. 손을 안 댈 때를 기다리는 동안에는 쥐지 않으므로, 한 세션이 기다리는 중에도 다른 세션의 확인 명령은 막히지 않음. 잠금을 얻은 뒤 손 안 댄 시간을 한 번 더 보고, 그사이 사용자가 돌아왔으면 잠금을 놓고 다시 기다림
- 시험은 진짜 잠금을 쓰지 않음: `GD_WINDOW_LOCK=<파일>` 환경 변수로 잠금 파일을 바꿈. `tests/test_tools_window.gd`는 시험마다 따로 둔 파일을 쓰고, 진짜 자리가 잡혀 있어도 몇 초 안에 끝나는지와 기다리는 동안 잠금이 비어 있는지를 지킴
- 손을 안 댈 때를 기다리는 길(`--idle`을 줄 때): 띄우기 전에 마지막 키보드, 마우스 입력 뒤로 흐른 시간(`ioreg -c IOHIDSystem`의 HIDIdleTime)을 봄. 기본은 0이라 기다리지 않고 바로 띄움(12월 7일 규원이 정함). `--idle=300`처럼 주면 그 초 넘게 안 닿았을 때만 띄우고, 아직이면 30초마다 다시 보며 최대 3600초 기다림
- 끝내 못 띄우면 아무것도 띄우지 않고 종료 코드 75(미뤘음)로 끝남. `run.py`는 `<폴더>/미뤘음.md`에 다시 돌릴 명령을 적음. 75를 받은 세션은 그림이 없는 것으로 알고 나중에 다시 돌림(실패가 아님)
- 기본은 기다리지 않음(`--idle=0`). 기다리게 하려면 `--idle=300`이나 환경 변수 `GD_IDLE_MIN=300`. `--wait=초`로 기다리는 최대 시간을 바꿈(`run.py`는 `--idle-wait`). 그래도 창은 숨겨 띄우고 잠금으로 한 번에 하나만 뜨는 것은 그대로
- 한 번에 모아 찍음: `run.py`는 기본으로 장면 여럿을 고도 한 번에 찍음(띄우는 횟수가 곧 화면이 넘어가는 횟수). 빠르기 재기도 같음. 장면마다 따로 띄우려면 `--one-by-one`
- 앞의 앱 되돌리기: 띄우기 직전의 앞 앱을 적어 두었다가 고도가 앞으로 오면 그 앱을 다시 앞으로 가져오고(`open -b`), 바뀐 횟수를 출력 끝에 `FRONT_RESTORED=n`으로 적음. 완전히 막지는 못함
- 설치된 고도만 씀. 고도 앱의 사본을 만들거나 서명, 격리 표시를 건드리지 않음

어떻게 되는가
- 설치된 고도 앱을 `open -g -j -W -n`으로 숨겨 띄움(-g 앞으로 가져오지 않음, -j 숨김, -W 끝까지 기다림). 인자 끝에 `--hidden`을 붙여 주고, 도구가 마지막 줄에 찍는 `EXIT_CODE=n`을 읽어 종료 코드로 삼음(open은 앱의 종료 코드를 못 돌려줌). `--timeout=60`이 넘으면 앱을 죽이고 124로 끝남. 상대 자리 `--path`, `--out=`은 절대 자리로 바꿔 줌
- 숨긴 창에서는 고도(macOS 판)가 그리지 않음. 그래서 `--hidden`이 오면 도구가 장면마다 `RenderingServer.force_draw(false)`를 직접 불러 뷰포트만 그리고 `get_image()`로 가져옴. 이렇게 찍은 그림은 보이는 창으로 찍은 것과 화소까지 같음(G8이 견줌)
- 전부터 있던 "창이 그리기를 멈춤"의 까닭도 이것이었음: 다른 창에 가려진 창은 그리지 않았던 것임
- 직접 쓰는 도구(`snap.gd`, `shots.gd`, `bench.gd`)는 `--hidden`이 없으면 보이는 창이 그리기를 기다림. 화면을 뺏으니 직접 돌리지 않음. 예전 길(창을 그냥 띄움)은 `--visible`이고 이것도 손을 안 댈 때 기다림을 거침

잰 것(12월 3일 새벽, 사용자가 자는 동안, 0.1초마다 앞의 앱을 적음): 고도는 시작할 때 한 번 앞으로 오지만(고도 macOS 판이 시작할 때 활성화 정책 Regular을 정하고 앱을 앞으로 가져옴. 4.7.2 소스 `os_macos.mm`, `godot_application.mm`) 되돌리기가 0.2~0.3초 안에 원래 앱을 앞으로 가져옴. 한 장 찍기를 세 번 돌렸을 때 고도가 앞에 있던 표본은 0~2개(0.2초 이하), 17장을 한 번에 두 번 찍었을 때는 둘 합쳐 3개(0.3초). 끝난 뒤 앞의 앱은 늘 원래 앱이었음(시스템 설정과 Claude로 해 봄). 그러니 화면이 안 넘어가는 것은 아니고 번쩍이고 돌아옴. 그래서 손을 안 댈 때만 띄우는 문은 그대로 둠.

써 본 것과 안 되는 것
- `--embedded`(창 없는 디스플레이 서버): 혼자 돌리면 시작하고 2초 안에 MoltenVK의 SPIR-V 변환에서 죽음(signal 11). 못 씀
- 고도 앱을 고친 사본: 맥의 경고만 뜨고 앞의 앱 바뀜도 안 풀려서 접음. 만들지 않음
- `--headless`: 그림을 그리지 않음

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
| `opening_clips/` | 오프닝 넷째 컷의 영상 셋을 찍어 ogv 로 묶기(쓰는 법은 `make.py` 머리, `ui/opening/README.md`) | GD-46 |

## 윈도우에서 (12월 9일, G8이 영현의 메모를 읽고 적음. 윈도우에서는 G8이 돌려 보지 않음)

위의 `run_window`와 `shots/run.py`는 맥 전용임(`open`, `ioreg`, `ps -axo`, `fcntl`을 씀). 윈도우에서는 돌지 않음. 아래는 영현이 윈도우에서 해 본 것을 옮긴 것이고, "확인 안 함"이라고 적은 것은 윈도우에서 확인하지 못한 것임.

- 고도: 4.7.2 표준판(mono, .NET 아님). 시험과 가져오기는 콘솔판(`Godot_v4.7.2-stable_win64_console.exe`), 창을 띄울 때는 보통판. 영현이 확인함
- 확인 명령은 Git Bash에서, 저장소 맨 위에서. 영현이 확인함(30분쯤)

```bash
GODOT="<고도 폴더>/Godot_v4.7.2-stable_win64_console.exe" bash godot/tools/check.sh
```

- 처음 한 번은 가져오기가 필요함(30초쯤): `"<고도 폴더>/Godot_v4.7.2-stable_win64_console.exe" --headless --path godot --import`. 영현이 확인함
- 맥 전용 시험은 윈도우에서 실패가 아니라 건너뜀으로 끝남(`tests/test_tools_window.gd`의 시험들. 이름 없는 `python3`가 없거나 numpy, Pillow가 없을 때의 `test_tools_compare.gd`도 같음). 건너뛴 수는 `결과:` 줄 맨 끝에 `, 건너뜀 N`으로 붙고 이름과 까닭은 그 아래에 나옴. 맥에서는 건너뜀이 없어서 줄이 그대로임. 이 건너뜀 고침 뒤의 윈도우 실행은 확인 안 함
- 윈도우에서만 걸리던 나머지 13개(`test_core_num`, `test_core_golden`, `test_core_store`의 숫자 글자 끝자리 차이)는 이 고침과 상관없음(G1이 따로 봄)
- 확인 명령은 시험마다 이 실행만의 홈 폴더를 씀. 맥은 `HOME`으로 `user://`가 갈라지는 것을 확인함. 리눅스(`XDG_DATA_HOME`)와 윈도우(`APPDATA`)로 갈라지는 줄도 `check.sh`에 있지만 확인 안 함. 그래도 시험은 진짜 `settings.cfg`를 쓰지 않음(`tests/run.gd`가 시험마다 이 프로세스만의 설정 파일을 씀)
- 그림 찍기(영현이 확인함): 맥용 `run_window`가 안 돌아서 고도를 바로 불러 찍음. 창이 잠깐 뜸. 저장소 맨 위에서

```bash
"<고도 폴더>/Godot_v4.7.2-stable_win64.exe" --path godot --resolution 1920x1080 --fixed-fps 30 --script res://tools/shots/shots.gd -- --set=ui_phone_phone_ai,ui_pc_pc_tend --out=<절대 경로 폴더>
```

  장면 이름은 `godot/tools/shots/sets.json`에 있음. `--hidden`은 맥에서 숨긴 창을 그리게 하는 것이라 윈도우에서는 붙이지 않음(`--hidden`을 붙인 윈도우 실행은 확인 안 함)
- 폰 크기 창: `--resolution 1200x540 -- --touch`. 폰 글자 크기로 보려면 `%APPDATA%\Godot\app_userdata\깃들\settings.cfg`에 `[ui]`, `layout="phone"`을 적음(영현이 확인함. 다 보면 `layout="auto"`로 돌림)
- 두 그림을 견주는 `compare.py`와 `shots/run.py`의 견주기: Pillow와 numpy가 있는 파이썬이 필요함. 영현은 아나콘다 파이썬(`~/anaconda3/python.exe`)을 씀. `shots/run.py` 자체는 `ps -axo`를 써서 윈도우에서는 확인 안 함
- 줄 끝은 저장소 `.gitattributes`가 LF로 맞춤(`* text=auto eol=lf`). `check.sh`가 `\r` 때문에 걸린다면 `git config core.autocrlf false` 뒤 다시 받음(확인 안 함)

## 장면 찍기, 견주기, 빠르기 재기 (G8)

웹 판의 `shots.js`와 `--bench=1`에 해당하는 도구임. 사람 없이 "그림이 어떻게 바뀌었는지"와 "느려지지 않았는지"를 확인함. 설계는 `docs/엔진_옮기기/설계.md` 12장.

필요한 것: 고도 4.7.2, 파이썬 3, Pillow, numpy(`pip install pillow numpy`). 창을 띄우니 화면이 있는 맥에서 돌림(`--headless`는 그림을 그리지 않음). 도는 동안 창이 잠깐씩 뜸.

### 명령 한 줄씩

저장소 맨 위(`godot/`의 위)에서 돌림. 작업 사본마다 처음 한 번 `godot --headless --path godot --import`를 돌려 둠.

장면 목록 보기

```bash
python3 godot/tools/shots/run.py --list
```

찍기. 묶음 이름(`field`, `mode`), 장면 이름, 쉼표로 여럿, `all`을 줌. 장면마다 창을 따로 띄움

```bash
python3 godot/tools/shots/run.py --set=field --out=/어디/폴더
```

같은 그림이 나오는지 보기. 세 번 찍어 둘째와 셋째를 첫째와 화소로 견줌. 다르면 1로 끝남

```bash
python3 godot/tools/shots/run.py --set=field --repeat=3 --out=/어디/폴더
```

품질 단계를 바꿔 찍기(`phone_low`, `phone_mid`, `pc_low`, `pc_mid`, `pc_high`)

```bash
python3 godot/tools/shots/run.py --set=field --tier=pc_low --out=/어디/폴더
```

견주기. 두 폴더에 같은 이름의 그림이 있는 것끼리 견줌

```bash
python3 godot/tools/compare.py <앞 폴더> <뒤 폴더> <남길 폴더>
```

빠르기 재기. 품질 단계마다(기본 다섯 모두) 한 장면 시간, 그리기 횟수, 세모 수를 표로 냄. `--repeat=2`로 두 번 재서 가운데 값이 얼마나 어긋나는지도 적음

```bash
python3 godot/tools/shots/run.py bench --set=field_tend_day --out=/어디/폴더
```

고도 명령으로 바로 돌리는 꼴(창이 멈추면 다시 해 주는 것은 `run.py`뿐이라, 여기서는 직접 다시 함)

```bash
godot --path godot --resolution 1920x1080 --fixed-fps 30 --script res://tools/shots/shots.gd -- --set=field --out=/어디/폴더
```

```bash
godot --path godot --resolution 1920x1080 --script res://tools/bench.gd -- --set=field_tend_day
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
python3 godot/tools/shots/run.py --set=field --out=/어디/전
python3 godot/tools/shots/run.py --set=field --out=/어디/후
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
| `setup` | 장면을 차리는 법 | `empty`(메인 장면 그대로), 또는 스크립트 경로 `res://...` |
| `mode` | 화면 | `tend`, `walk` |
| `time` | 하루의 때 | `dawn`, `day`, `dusk`, `night`(위쪽 `times`) |
| `tier` | 품질 단계 | `phone_low` ... `pc_high` |
| `size` | 창 크기 | `pc` 1920x1080, `phone` 1200x540(위쪽 `sizes`에 더 둘 수 있음) |
| `zone` | 구역(고르게). 게임 상태의 구역과 땅이 함께 옮겨 감(지도 창이 쓰는 `Game.sim.set_zone`과 같은 길). 구역이 닫힌 판이어도 찍는 동안만 열고, 사람의 저장은 건드리지 않음. 없으면 들녘(`field`) | 구역 id |
| `screen` | 띄울 창(고르게) | 창 id |
| `camera` | 카메라 자리(고르게). 주면 장면 위에 카메라를 하나 얹어 씀 | `{"from": [x,y,z], "at": [x,y,z], "fov": 40}` |
| `frames` | 찍기 전에 기다릴 장면 수(고르게) | 기본 90 |
| `args` | `shot_setup`에 넘길 자기만의 값(고르게). 도구는 뜻을 모르고 그대로 넘김 | 사전 |

지금 있는 묶음 둘
- `field`: 겨울 들녘을 정한 카메라 자리에서 찍음(가꾸기, 둘레에서 판, 판 가장자리에서 바깥. 자리는 G2의 `world/dev/world_shots.gd`와 같음). 때(새벽, 낮, 해 질 녘, 밤)와 품질 단계, PC 창과 폰 크기 창을 갖춤. 카메라가 고정이라 땅, 빛, 물건이 바뀐 것만 견줄 때 씀
- `mode`: 가꾸는 화면(G3)과 걷는 화면(G4)이 가진 카메라 그대로 찍음. 그 화면의 카메라와 조작을 고쳤을 때 씀

장면을 차리는 일은 `shot_kit.gd`가 차례대로 함: 품질 단계, 창 크기, 메인 장면, 화면, 구역, 때, `setup`, 창(UI), 카메라, 기다림. 자기 영역이 붙이는 자리는 셋이고, 없으면 건너뛰고 manifest의 메모에 적힘(오류로 치지 않음).

- 때: `World.set_time(t)`(G2가 둠). 0~1은 웹 판의 clock / dayLen과 같음. 장면의 `time`은 sets.json 위쪽 `times`의 값(새벽 0.06, 낮 0.36, 해 질 녘 0.71, 밤 0.90)으로 바뀜. 도구가 `World.follow_clock`을 꺼서 `Game.state`의 시계가 덮지 못하게 함
- 구역: `Game.sim.set_zone(구역)`으로 게임 상태의 구역을 옮기면 `Bus.zone`을 받은 `World`가 땅을 다시 지음(12월 6일 고침. 예전에는 땅만 옮겨 위 띠와 AI 판단 표가 들녘 것으로 찍혔음). 규칙이 없는 틀에서만 `World.set_zone`이나 `World.build`로 땅만 옮김
- 창: `UI`에 `func show_screen(screen_id: String)`(G7, G10, G11)
- 그 밖에 장면을 차려야 할 것(땅 모양, 이웃 놓기, 날짜 맞추기)은 `setup`에 스크립트 경로를 줌. 그 스크립트에 `func shot_setup(main: Node, scene: Dictionary) -> void`를 두면 `await`까지 해서 불림(`scene`은 그 줄의 사전. 자기만의 값은 `args`에 담아 `scene["args"]`로 읽음. 장면 줄에는 위 표의 열쇠만 쓸 수 있음). 메인 장면 안만 고치고 치우는 것은 도구가 함
- 같은 장면은 같은 그림이어야 함. `shot_setup`에서 난수를 쓰면 씨를 고정함(`seed(...)`, `RandomNumberGenerator.seed`). 시간이 흐르는 것은 `--fixed-fps 30`이 같게 만들어 줌

넣은 뒤 확인: `godot/tools/check.sh`(`tests/test_tools_catalog.gd`가 sets.json의 틀을 봄)와 `python3 godot/tools/shots/run.py --set=<내 묶음> --repeat=2 --out=...`(같은 그림이 나오는지).

### 창이 그리기를 멈출 때

이 컴퓨터에서는 창이 그리기를 멈추는 일이 가끔 있었음. 까닭은 다른 창에 가려진 창을 고도(macOS 판)가 그리지 않는 것임(위의 `force_draw` 길로 풀림). 보이는 창으로 직접 돌릴 때(`--visible`)는 아래 다시 하기가 받쳐 줌.

- `run.py`는 기본으로 장면 여럿을 고도 한 번에 찍고, 못 찍은 장면만 하나씩 다시 함. 시간(`--timeout`, 기본 60초)이 넘으면 죽이고 다시 함(`--retries`, 기본 4번). `--fixed-fps` 길에서는 시간이 게임 시간이라 창이 멈추면 실제로는 1~2초 만에 넘음
- 고도가 오류를 냈을 때(`SCRIPT ERROR`, `Parse Error`, `ERROR:` 줄, 0이 아닌 종료 코드)는 다시 하지 않고 실패로 셈. 끝내 못 찍은 장면이 있으면 1로 끝남
- 이 도구끼리는 잠금 파일(`$TMPDIR/gitdeul_godot_window.lock`)로 차례를 서므로, 세션 둘이 `run.py`를 동시에 돌려도 창이 겹치지 않음. 도구를 거치지 않고 따로 띄운 창은 막지 못함
- 빠르기를 잴 때는 다른 고도 창이 없어지길 최대 120초(`--quiet-wait`) 기다림. 그래도 남아 있으면 경고를 내고 잼. 그 값은 흔들림

### 빠르기 재기에서 알아 둘 것

- 숨겨서 띄우는 기본 길(`--hidden`)에서 한 장면 시간은 그리기만 이어서 불러(`force_draw`) 잰 시간임. 끝에서 그림을 읽어 와 GPU가 끝날 때까지 기다리고 되풀이(기본 9번 x 300번)마다 평균을 내서 그 가운데 값을 씀. 게임 코드(`_process`, 이웃의 움직임)와 창에 내보내는 몫은 빠짐. 숨긴 창은 장면 사이를 화면 주기(약 8.3ms)에 맞춰 쉬어 버려서, 장면 돌리기를 끼우면 모든 단계가 8~9ms 하나로 나옴(G8이 보고 이렇게 바꿈)
- 이 길로 잰 값은 흔들림이 아주 작음: 12월 3일 새벽(사용자가 자는 동안) 겨울 들녘 두 장면을 열 단계로 두 번 재서 가운데 값이 가장 크게 어긋난 것이 0.7%. 한 되풀이 안의 흔들림(최대 최소 차이)은 0.6~24%(가벼운 폰 낮음 단계가 큼). 단계가 높을수록 값이 단조롭게 커져서 단계끼리 견줄 수 있음
- `--visible`(보이는 창)로 직접 잰 값은 장면 돌리기와 내보내기까지 들어가고, 가벼운 장면에서는 20% 안팎, 다른 세션의 창이 돌 때는 60~110%까지 흔들림(G0의 빈 판으로 잰 것). 두 길의 값을 한 표에서 견주지 말 것
- 이 컴퓨터(Metal)에서는 GPU 시간 재기 값이 0이라 벽시계 시간만 씀. 맥(Apple M5)에서 잰 것이고 아이폰의 숫자가 아님
- 그리기 횟수와 세모 수는 되풀이해도 같음. 이것이 먼저 늘었는지를 봄
- 폰의 빠르기는 이 도구로 잴 수 없음(설계 12장). 폰에서 사람이 켜서 숫자를 받음

### 갈아타기

- `snap.gd --out=a.png --mode=walk`를 쓰던 곳은 `python3 godot/tools/shots/run.py --set=field_walk_day --out=폴더`로. 장면이 없으면 `sets.json`에 줄 하나를 더함
- G0의 `renderer_check/`로 재던 곳은 `bench`로. `--set=field_walk_day`처럼 장면을 고름
- `snap.gd`와 `renderer_check/`는 이 도구가 서서 필요 없어졌고, 지우는 것은 총괄이 합칠 때 함(G8은 두 폴더를 건드리지 않았음)

## 지킴이 모형 다시 내기 (GD-68)

`person/fix_keeper.py`가 민영의 원본 `keeper.blend`(저장소에 없음)를 읽어 고친 `assets/person/keeper.glb`를 냄. 바꾸는 값(통통한 정도, 빛깔, 소매와 바지의 굵기, 가방끈의 자리, 걸음 폭)은 파일 위쪽의 표에 있음. 화면 없이 돎. 받은 파일을 여는 것이라 `--disable-autoexec`를 꼭 붙임.

```bash
blender --background --disable-autoexec <원본 keeper.blend> --python-exit-code 1 --python godot/tools/person/fix_keeper.py -- --glb=godot/assets/person/keeper.glb
godot --headless --path godot --import
```

## 내 땅을 배우는 예보의 모의

`land_learn_sim.gd`가 저장마다 한 줄(JSON)을 내고 `land_learn_table.py`가 표로 모음. 화면 없음. 구역 넷을 나란히 돌리면 250판씩 2분쯤 걸림.

```bash
godot --headless --no-header --path godot --script res://tools/land_learn_sim.gd -- --zone=field --from=0 --n=250 --policy=light --out=/자리/field.jsonl
python3 godot/tools/land_learn_table.py /자리/*.jsonl
```
