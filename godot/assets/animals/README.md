# animals: 이웃 모형 glb (G5)

`godot/tools/bake/bake.sh`가 구운 것임. 손으로 고치지 않음(다시 구우면 덮어씀). 세모 수와 크기의 표는 `표.md`, 파일마다의 값은 `manifest.json`에 있음. 구운 법은 `godot/tools/bake/README.md`.

## 파일

| 이름 | 무엇 |
|---|---|
| `<id>.glb` | 이웃 한 종. 간단한 모형(코드로 그린 것)을 몸짓마다 받아 적어 구움. 새 13종은 `fly`가 있음. 쇠기러기, 큰기러기, 큰고니는 먹는 몸짓을 웹 판과 다르게 고쳤음(`tools/bake/README.md`) |
| `<풀>_s1.glb`, `_s2`, `_s3` | 풀 넷(`rugosa`, `reed`, `suaeda`, `spartina`)은 자란 정도(싹, 자람, 군락)마다 파일이 따로 |
| `eoreumchi.glb`, `gamdol.glb`, `pirami.glb` | 냇가 물고기의 새 모형(`stream_fish.js`). 이 셋은 간단한 모형이 아님. `pirami_nuptial.glb`는 번식기 수컷 빛깔(웹 판은 단계 2 이상의 짝수 번째에 씀) |
| `crane_meshy_tex.glb`, `stork_meshy_tex.glb`, `swan_meshy_tex.glb` | Meshy 모형, 무늬 그림이 있는 것(지금 모습 그대로) |
| `crane_meshy_color.glb`, `stork_meshy_color.glb`, `swan_meshy_color.glb` | 같은 모형의 빛깔 덩이판(무늬 그림 없음, 그림 방향의 "가" 길) |
| `otter`, `goral`, `flyingsquirrel`, `ghostcrab`, `spoonbillsandpiper`, `seal`의 `_meshy_color.glb` | 받은 Meshy 모형을 간단한 모형의 뼈대에 묶은 것(`tools/bake/meshy_in.sh`). 파일이 들어온 종만 있음. 없으면 게임은 간단한 모형을 씀 |
| `crane.glb`, `stork.glb`, `swan.glb` | 이 셋의 간단한 모형. 날아오를 때 이것으로 바꿔 끼움(`fly`가 있음) |

어느 쪽을 쓸지(무늬 그림과 빛깔 덩이)는 규원이 고름. 정해지기 전까지는 둘 다 있음.

## 모두 같은 약속

- 1 단위 = 1 m. 발밑(물고기는 몸 가운데)이 원점, 위가 +Y, 앞이 +Z
- 루트 노드 `model` 아래에 모형이 있고, 루트의 `AnimationPlayer`에 몸짓 토막이 있음. 장면의 맨 위 이름은 파일 이름
- 모형마다 그물 하나, 면 묶음 하나, 재질 하나. 한 마리가 그리기 두 번(그림 한 번, 그림자 갈래 하나에 한 번). 간단한 모형은 `Skeleton3D` 아래 뼈(마디마다 하나, 열쇠가 뼈를 움직임). `AnimationPlayer`와 `AnimationTree`를 쓰는 쪽은 그대로 됨
- 노드 `model`의 메타 `extras`에 `gd_id`, `gd_kind`, `gd_height`, `gd_length`, `gd_width`
- 몸짓 토막: `idle`, `feed`, `alert`, `move`, `rest`, 날 수 있는 새만 `fly`. 모두 반복(loop_mode 선형). 쉴 때 섞는 것은 AnimationTree가 맡음
- 간단한 모형은 꼭짓점 빛깔만 쓰고 무광(재질 하나), 무늬 그림 없음. 가져오기는 프로젝트 기본(`tools/import/glb_import.gd`)이 꼭짓점 빛깔을 켬

## 몸짓마다 알아 둘 것(G6)

- `move`: 걷는 새와 짐승은 걸음 한 바퀴가 한 토막임. 빠르기는 `AnimationPlayer.speed_scale`로 맞춤. 간단한 모형은 걷는 빠르기와 몸짓이 묶여 있지 않으니 마음대로 정함. 두루미와 황새(Meshy)는 걸어 다니는 빠르기 0.4 m/s(`actors.js`의 stroll 0.15 땅 단위/초)에서 한 바퀴가 2.26초이고, 도망(1.2~2.3 m/s)은 그 배율로 `speed_scale`을 키움. 큰고니(Meshy)는 걷지 않아 `move`가 `idle`과 같음
- `fly`: 날갯짓 한 바퀴가 한 토막(종마다 다름, 두루미 0.5초). 날개를 편 길이는 웹 판과 같은 값이고, 높이는 모형이 아니라 움직임 쪽이 정함. Meshy 셋(두루미, 황새, 큰고니)은 파일에 `fly`가 없음. 게임이 뼈대와 날개를 코드로 붙여(`actors/actor_big_wings.gd`) 받은 몸 그대로 날음. 그 파일의 `SHAPE`는 모형에서 잰 자리라, 이 셋의 모형을 바꾸면 다시 재야 함
- `rest`: Meshy 셋은 쉬는 자세가 따로 없어 서 있는 자세(`idle`)와 같음. 움직임 쪽이 단계에 따라 `idle`을 대신 쓰면 됨
- 풀은 `idle`, `feed`, `alert`, `move`, `rest` 모두 바람에 흔들리는 몸짓임(웹 판처럼 `alert`와 `move`에서 더 세게). 파일마다 자란 정도가 다름
- 물고기: 모양 키 둘의 무게와 마디 돌림(`body` 노드, 먹기의 코 숙임)으로 움직임. 물빛과 투명함(웹 판의 `material(...)`)은 모형이 아니라 재질에서 입힘(G12의 몫). glb 재질은 불투명 PBR이고 거칠기와 금속성만 종마다 다름
- Meshy 셋의 몸짓은 모양 키 무게 토막임. 큰고니의 `feed`는 고개를 묻을 때 몸을 앞으로 기울여 꼬리가 올라오고, 얕게 묻는 때가 섞여 있음(범위 .45~1.0). 먹기 무게는 웹 판의 식(`feed`는 `f` 한 바퀴, 사이 자세 셋은 삼각 모양)과 같음. 다른 `feed` 높이가 필요하면 `AnimationTree`로 `feed`와 `idle`을 섞음
- `-colonly` 같은 충돌 그물은 없음

## 알려진 것

- 크기: 간단한 모형의 키는 `demo_models/README.md`의 값(기억으로 정한 대략)이고 문헌 확인이 안 됐음. Meshy는 `actors.js`의 배율에서 나옴
- Meshy 셋은 무거움(세모 1만 4천~2만, 파일 1.3~3.6 MB). 한 마리의 세모는 그림자 갈래마다 한 번 더 그려지니(그림 한 번, 그림자 한두 번) 두루미 하나가 6만쯤 듦. 폰 보통의 한 장면 예산이 세모 30만임. 걷는 화면에서 두루미가 보이면 세모의 대부분이 이 셋임. 줄이려면 그림자를 안 드리우게 하거나(`Actor._no_shadow`, G6) 먼 이웃을 간단한 모형으로 두거나 모형의 세모를 줄이는 일이 따로 듦. 표를 봄
- 이용 조건: Meshy 무료판 모형(`자산_목록.md`). 출시 전에 확인해야 함
