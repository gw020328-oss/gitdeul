# 여름 숲 구역 (world/zones/forest/)

구역 id 는 `forest`. `world/world_zone.gd` 의 약속을 따르고, `world/` 의 파일은 고치지 않음. 계획과 까닭은 `계획.md` 에 있음.

## 파일

- `zone.gd`: 약속을 채우는 얇은 겉(`ForestZone`). 셈은 아래 클래스가 함
- `forest_land.gd`: 판 둘레의 땅(고리 길, 바라보는 쪽 샛길, 숲 밀도). 웹 판 `fieldAt` 의 숲 갈래와 같은 값
- `forest_looks.gd`: 칸 생김새(활엽, 침엽, 계곡, 바위, 벤 자리, 길, 정자)
- `forest_light.gd`: 하루 빛 여덟 마디(해 질 녘 끝 0.78 포함), 안개, 먼 산 네 겹. 12월 19일(GD-0 look-soft): 화면 채도 0.82배(`ENV`의 `sat`. 걷는 화면 채도 0.46이 Bellwater 0.31~0.35보다 높았음), 가꾸는 화면의 바탕을 낮에 연한 연두 아이보리(e3e6c8)로 6할. 풀밭(`ForestLand.C_MEADOW` 80a45a)과 숲 바닥(`ForestLooks.FLOOR`)을 조금 밝고 연두 쪽으로
- `forest_trees.gd`: 판 칸과 둘레의 나무 놓기, 앉을 자리와 막힘, 먼 숲, 탐조대
- `forest_shafts.gd`: 걷는 화면의 빛줄기
- `forest_traces.gd`: 와 있는 이웃의 흔적(들름 발자국이나 떨어진 잎, 머묾 다져진 자리, 깃듦 종마다의 표식). 종마다의 표식은 도감의 확인된 이야기에 있는 것만
- `forest_props.gd`: 먼 숲용 낮은 판 대역(`oak_mid`, `fir_mid`)과 실제 물건이 없을 때의 대역

## 나무 위 관찰대

처음부터 하나 있음(`ForestLand.tree_hide`, 고리 길 바깥). 마루에 서면 `world.hide_at` 이 "tree_hide"(이웃이 알아채지 않고 멀리까지 바라봄), 걷는 화면은 마루 높이(1.9m)만큼 눈을 올림(`walk_walls.gd` 의 FLOORS).

## 물건

가까운 나무와 바위 같은 물건은 `assets/props/forest/*.glb`. 들녘의 `stone_small`, `bird_hide`, `pavilion` 은 들녘 것을 그대로 씀. 큰 나무는 24m 조각으로 묶어 그리기를 줄임.

## 이웃이 앉는 자리 (G6가 읽음)

- 나무 칸마다 `scatter.perches[칸]` 에 가지 자리(미터, `Vector3`), `scatter.perch_yaw[칸]` 에 같은 차례로 가지가 뻗은 쪽(라디안)을 넣음
- 방향 규약: 가지 쪽은 `(cos yaw, -sin yaw)`
- 활엽 칸은 세 곳 이상, 침엽 칸은 네 곳 이상. 계곡 칸은 없음
- 둘레의 큰 나무는 `ring_solids` 로 막고 앉을 자리도 줌

## 시험과 그림

- 시험: `godot/tools/check.sh --only=zone_forest`, `--only=world_forest_life`
- 그림: `python3 godot/tools/shots/run.py shoot --set=forest` (가꾸는 낮, 해 질 녘, 걷는 낮, 밤, 폰 보통 둘)
- 숲은 `data/release.json` 의 `zones` 에 없어서 첫 판에는 열리지 않음. 시험과 그림 장면에서만 엶

## 재 본 값 (폰 보통, 12월 6일)

- 가꾸기: 그리기 160, 세모 약 3.3만
- 걷기: 그리기 138, 세모 약 9.4만
- 예산(그리기 150, 세모 30만) 가운데 걷기는 안, 가꾸기는 들녘(155)과 같은 바탕에서 5가 더 듦

## 알아 둘 것

- 첫 판 기준의 위쪽 표시줄은 아직 "겨울 들녘" 으로 나옴(화면 쪽 일)
- 숨은 이웃(규칙의 hidden)은 한 번 기록하기 전에는 서지 않음(`Sim.visible`). 숲에 오는 아홉 종 가운데 올빼미 둘, 오소리, 산양은 시계를 때에 맞춰도 시험에서 서지 않았음

## 촘촘한 질감(GD-46 세 구역, 12월 20일)

- 땅(`terrain_body.gdshaderinc` 의 `rich_forest`): 가까운 숲 바닥(16~36m 안)은 재질 그림 묶음(`assets/textures/rich`)의 낙엽(층 17)과 이끼 방석(층 18). 낙엽은 바닥의 밝기에 갈잎 빛깔을 입힘. 풀밭은 들녘의 풀 포기 층을 반쯤만 섞고 여름 풀빛으로(`terrain_params` 의 rich_*)
- 물(`water.gdshader` 의 `rich_ripple`): 가까운 계곡과 못에 잔물결 층(12) 두 겹. `water()` 가 켜고 폰 낮음은 world.gd 가 끔
- 하늘: `env_values` 의 `cloud_bank`(지평선의 뭉게구름 띠)와 먼 산의 공기 원근(`air_*`). 산의 눈은 끔
- 물건(`PropLook.RICH`): 참나무, 서어나무, 덤불은 잎나무 9(잎 덩이와 껍질), 소나무, 전나무, 죽은 나무, 그루터기는 나무 4, 이끼 바위와 돌탑은 숲 바위 11(이끼 갓은 이끼 층, 돌 면의 윗면에 이끼가 번짐), 새집은 나무로 짠 것 6
- 폰 낮음은 모두 끔. 찍기 묶음은 `rich_forest`(`world/dev/rich_zone_shots.gd`)

