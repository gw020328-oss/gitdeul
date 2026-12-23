# bake: 이웃 모형 굽기 (G5)

이웃 마흔한 가지(36종, 불청객 5종)와 냇가 물고기의 새 모형을 고도가 읽는 glb로 만드는 도구임. 결과는 `godot/assets/animals/`에 감. 쓰는 쪽(G6)이 알 것은 그 폴더의 `README.md`에 있음.

## 다시 굽는 명령 한 줄

```bash
godot/tools/bake/bake.sh
```

- 같은 입력이면 바이트까지 같은 glb가 나옴(두 번 구워 `cmp`로 견줌)
- 일부만: `godot/tools/bake/bake.sh crane,swan` (간단한 모형과 Meshy 모형의 id)
- 구운 뒤 `godot/tools/check.sh`를 돌림
- 필요한 것: node 22 이상, Chrome(`/Applications/Google Chrome.app`, 다르면 `CHROME` 환경 변수), python3와 numpy와 Pillow, 고도 4.7.2, 인터넷. 인터넷은 Chrome이 three.js r187을 CDN(cdn.jsdelivr.net)에서 불러오는 데 씀(웹 판 데모와 같은 길, 새로 받아 두는 파일 없음)
- 그림 찍기(규원이 보는 그림): `godot/tools/bake/shots.sh <내보낼 폴더>`. 창은 `godot/tools/run_window.sh`로만 띄움(숨긴 창, 사람이 5분 넘게 손을 안 댔을 때만. 아니면 종료 코드 75)
- 면 묶음, 뼈, 세모 세기(화면 없이): `godot --headless --path godot --script res://tools/bake/measure.gd`. 그리기 횟수 재기(창 필요): `draws.gd`(머리말에 명령)

## 무엇이 어떻게 도는가

| 단계 | 파일 | 하는 일 |
|---|---|---|
| 1 | `bake_simple.js`, `bake_page.js` | 화면 없는 Chrome에서 웹 판의 `game/demo_models/simple_models.js`와 `src/stream_fish.js`를 그대로 돌려, 마디(자리, 돌림, 크기)와 그물과 몸짓 토막을 받아 적어 JSON으로 냄(`godot/.godot/bake_work/`, 저장소에 안 올림) |
| 2 | `json_to_glb.py` | JSON을 glb로 씀. 간단한 모형은 뼈대 하나와 그물 하나(마디가 뼈, 몸짓은 뼈의 열쇠), 물고기는 그물 하나와 모양 키 둘 |
| 3 | `meshy_to_glb.py` | 두루미, 황새, 큰고니의 자세 js(`game/demo/models/*.js`)를 모양 키가 든 glb로. 종마다 무늬 그림이 있는 것과 빛깔 덩이 둘 |
| 4 | `make_table.py` | `manifest.json`에서 세모 수와 크기의 표(`assets/animals/표.md`)를 만듦 |
| 5 | `glb_lib.py`, `manifest.py` | glb 쓰기와 manifest 고치기(numpy만 씀) |
| 그림 | `view.gd`, `shots.sh` | 구운 모형을 고도 화면에서 찍음(늘어놓기, 나란히, 몸짓 띠). 한 번 띄운 창에서 여러 장 찍음(`--batch=`) |
| 재기 | `measure.gd`, `draws.gd` | 모형마다 면 묶음, 뼈, 세모, 그리기 횟수 |

### 간단한 모형: 몸짓을 받아 적는 법

웹 판의 모형은 `update(dt, t, mode)`가 마디를 돌림. 모드마다 이렇게 함.

1. 모드를 처음부터 48초 돌려 모든 마디의 자취를 남김(날기는 480Hz로 8초)
2. 처음과 끝의 모습이 가장 닮은 창(시작 t0, 길이 T)을 찾음. 걷기는 가장 짧은 걸음 한 바퀴(0.3~3.6초), 날기는 날갯짓 한 바퀴(0.04~1.6초), 나머지는 3~9초
3. 고른 창을 그 길이에 맞는 간격(12장/초, 걷기 24장/초, 날기는 한 바퀴 24장)으로 다시 돌려 받아 적음. 몸짓이 자리 잡도록 앞서 5초 돌림
4. 남는 어긋남은 램프로 지워 처음과 끝을 이음(자리와 크기는 빼고, 돌림은 쿼터니언 램프)
5. Ramer-Douglas-Peucker로 열쇠를 줄임(돌림 0.0045 라디안, 자리 키의 0.2%, 크기 0.004)
6. 어느 몸짓에서든 쉬는 모습과 다른 마디의 갈래는 모든 몸짓에 열쇠를 둠. AnimationTree로 섞을 때 어긋나지 않게

날기(`fly`)는 새 13종(간단한 모형)만 있음. 쉬는 모습은 idle의 첫 장면임.

### 그리기 줄이기: 뼈대 하나에 그물 하나

웹 판의 간단한 모형은 마디마다 그물이 따로라 한 마리가 9~15개의 그물(그리기 9~15번, 그림자까지 두 배)이었음. 첫 굽기에서 이 마디를 그대로 노드로 옮겼더니 폰 보통의 걷는 화면에서 두루미 둘레의 그리기가 280번까지 올랐음(G6이 잼). 지금은 모든 그물을 하나로 합치고 마디를 뼈로 바꿔(`Skeleton3D`), 꼭짓점이 제 마디의 뼈에 무게 1로 붙음. 몸짓은 같은 열쇠가 뼈의 자리, 돌림, 크기를 움직임. 쉬는 자세와 움직임이 같다는 것은 시험(`test_animals_clips.gd`)과 그림으로 봄. 그 결과 한 마리가 그리기 두 번(그림 한 번, 그림자 갈래 하나에 한 번)임. 재질은 처음부터 하나였음.

노드 `model`은 뼈가 아니라 그대로 있고(메타 `extras`), 뼈는 그 아래 `Skeleton3D`에 들어감.

### 웹 판과 다르게 한 것(몸짓)

웹 판의 `simple_models.js`는 고치지 않고, 굽을 때만 `bake_simple.js`의 `PATCHES`로 글자를 바꿈(한 번만 나오는지 확인하고 아니면 멈춤).

- 쇠기러기와 큰기러기의 `feed`: 웹 판은 목이 몸과 같은 높이로 곧게 뻗어 부리가 땅에 닿지 않고 몸이 말려 보였음. 몸을 조금 낮추고 앞을 숙이고 목의 둘째 마디를 더 꺾어 부리가 땅에 닿게 함(`a1 1.5, a2 1.1, hd 1.3, pitch 0.4, crouch 0.3`)
- 큰고니(간단한 모형)의 `feed`: 목이 앞으로 곧게 뻗어 몸과 겹쳤음. 목이 앞으로 내려가 물에 닿게 함
- 큰고니(Meshy 두 판)의 `feed`: `meshy_to_glb.py`의 `tilt_deg`. 고개를 묻는 자세(feed와 사이 자세)에서 몸을 앞으로 기울여 꼬리가 물 위로 올라오게 하고(축은 몸 옆, 물 높이에 둠), 먹기 무게의 범위를 .84~1.0에서 .45~1.0으로 넓혀 목의 굽이와 머리가 보이는 얕은 때를 섞음

### 물고기

웹 판은 점을 매 장면 옮겨 몸이 물결치게 했음. 식이 `x += A e(s) sin(5.2 s - ph)` 꼴이라 `sin(5.2 s) cos(ph)`와 `cos(5.2 s) sin(ph)`의 합으로 풀어, 모양 키 둘(`wave_cos`, `wave_sin`)의 무게를 cos, sin으로 돌려 같은 움직임을 냄. 그래서 셰이더가 필요 없고 다른 모형과 같은 방식(AnimationPlayer)으로 돎. 몸짓마다 진동수와 크기는 `stream_fish.js`의 `update`의 값임. 먹기의 코 숙임은 마디 돌림으로 넣음.

`src/stream_fish.js`는 냇가 가지(`feature/GD-40-stream-design` 615df0a)의 `game/demo/models/stream_fish.js`를 그대로 복사한 것임. 그 가지가 main에 들어가면 `game/demo/models/stream_fish.js`로 바꿀 수 있음. 웹 판은 만들 때 `Math.random()`으로 처음 위상을 잡는데, 굽는 쪽은 그것을 0으로 눌러 같은 결과가 나오게 함.

### 두루미, 황새, 큰고니

- 크기를 미터로 바꿈: 웹 판은 그물 키를 1로 두고 종마다 배율(두루미 .56, 황새 .43, 큰고니 .273)을 곱해 1 m = 1/2.68로 읽음. 곱해서 미터가 되게 함(두루미 1.5 m, 황새 1.15 m, 큰고니 키 .73 m에 길이 1.05 m)
- 앞을 +X에서 +Z로 돌림(꼭짓점에 구워 넣음). 간단한 모형과 같음
- 몸짓 토막은 `actors.js`의 무게 식을 그대로 옮김. `feed`는 먹이 쪼기(f = 평균 + 폭 sin)의 한 바퀴, `move`는 걸음 한 바퀴(`stepA = max(0, sin ph)`, `stepB = max(0, -sin ph)`)
- 빛깔 덩이: 무늬 그림의 빛깔을 꼭짓점마다 읽어 덩이로 나누고(두루미 넷, 황새 셋, 큰고니 셋), 이웃 꼭짓점을 따라 잔무늬를 지움. 두루미의 나누는 규칙은 그림 방향 세션의 맛보기(`game/demo/tools/art_shots.js`)와 같음. 빛깔은 `meshy_to_glb.py`의 `SPECIES`에 있음

## 받은 Meshy 모형 들이기 (meshy_in.sh)

어려운 발길 여섯 종(수달, 산양, 하늘다람쥐, 달랑게, 넓적부리도요, 점박이물범)은 서 있는 모형 하나만 받아, 간단한 모형의 뼈대에 묶음.

```bash
godot/tools/bake/meshy_in.sh otter <받은 폴더>/otter.glb
```

- 필요한 것: 블렌더 5.3(화면 없이만 돎), python3와 numpy와 Pillow, 고도. 창은 안 뜸
- 차례: `meshy_in_blend.py`(세모 줄이기, 무늬 그림에서 꼭짓점 빛깔 읽기), `meshy_rig.py`(앞 찾기, 크기 맞추기, 뼈에 묶기, 빛깔 덩이), `meshy_compare.py`(견줌 그림), 표와 가져오기
- 종마다 고르는 값은 `meshy_in_table.py` 하나에 있음. 빛깔은 명령이 알려 주는 "받은 그림의 빛깔"을 보고 셋째 칸을 고친 뒤 다시 돌림
- 앞을 틀리게 찾으면 `--yaw=도`. 게임에 넣지 않고 보기만 하려면 `--out=폴더`
- 몸매가 간단한 모형과 많이 다르면(고개를 높이 든 수달과 물범 등) 표의 `joints`에 관절 자리와 나누는 면을 적음. 안 적으면 가까운 조각으로 묶는데, 고개를 숙일 때 머리가 늘어남. 값은 크기를 맞춘 뒤의 미터임
- 크기는 몸길이(표의 `fit`)로 맞춤. 고개를 든 모형은 키가 간단한 모형보다 커짐. 물에 뜨는 수달은 가라앉는 깊이를 `ActorCfg.RIG_SINK`에 둠
- 눈이 모나거나 얼룩지면 표의 `eyes`에 눈알의 자리와 반지름을 적음. 받은 그림의 눈을 지우고 둥근 눈을 같은 그물에 얹음(여섯 가운데 물범만 안 씀)
- 얼굴을 크게 보기: `blender -b --factory-startup --python godot/tools/bake/meshy_compare.py -- --face=x,y,z,반지름 나올.png 가.glb` (정면, 비스듬히, 옆)
- 하늘다람쥐만 표의 `cling`으로 줄기를 쥐는 몸짓(`cling`, `cling_alert`)이 더 있음. 매달리는 자리는 `world/zones/forest/forest_trees.gd`의 `cling`
- 게임 그림은 `python3 godot/tools/shots/run.py --set meshy_six --idle=0`
- 뼈의 짜임과 돌림은 간단한 모형의 것 그대로임. 그래서 간단한 모형을 다시 구우면 이 명령도 다시 돌림. 받은 파일은 저장소에 없으니 `bake.sh`는 이 모형들을 지우지 않음
- `fly`는 뺌. 접은 날개를 펼 수 없어, 도요는 날 때 간단한 모형으로 바꿔 끼우고 내려앉으면 되돌림(`Actor.wear_rig`)
- 받은 파일 없이 시험하는 대역은 `meshy_in_fake.py`

## 몸짓 토막 이름

모든 모형이 같은 이름을 씀: `idle`, `feed`, `alert`, `move`, `rest`. 새 13종의 간단한 모형만 `fly`가 더 있음. 이름 끝의 `-loop`는 가져올 때 고도가 떼고 반복(loop_mode 선형)으로 바꿈. 시험(`tests/test_animals_clips.gd`)이 모든 모형의 이름을 찾음.

## 걸리는 것

- 인터넷이 없으면 1단계가 안 됨(three.js를 CDN에서 불러옴). three.js를 저장소에 두지 않으려고 이렇게 했음
- Meshy 셋은 세모가 1만 4천~2만임(`assets/animals/표.md`). 모바일에서는 무거움
- 날개짓과 걷기는 정지 사진(`몸짓_띠`)으로 봤고 움직이는 모습은 못 봄
