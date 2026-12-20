# zones/coast: 가을 바닷가

바닷가 세션(G14의 바닷가 몫)의 폴더. 계획은 `계획.md`. 이음매(`world/zones/README.md`)에 맞춘 `zone.gd`가 서 있음. 서쪽(-x)이 바다고 동쪽(+x)이 뭍임.

## 있는 것

| 파일 | 하는 일 | 시험 |
|---|---|---|
| `zone.gd` (`CoastZone`) | 이음매의 땅 몫. 빛, 갯벌 칸 모양, 흩뿌림, 걷기 속도, 물 면과 먼 풍경 달기 | `tests/test_world_zone_coast.gd` |
| `tide.gd` (`Tide`) | 물때 셈. 날과 때로 물높이를 셈 | `tests/test_world_coast_tide.gd` |
| `coast_field.gd` (`CoastField`) | 둘레의 한 자리(웹 판 `fieldAt`의 coast 몫), 갯벌 둑의 자리, 탐조대 자리, 먼 마을 | `tests/test_world_coast_field.gd` |
| `tide_water.gd`, `tide_water.gdshader` | 오르내리는 물 면. 땅의 기본 물 대신(`replaces_water()`가 참). 가꾸는 화면에서는 물에 잠긴 칸의 금과 구역 테두리를 물 면이 긋고, 구역 안 물을 조금 맑게 함(`tend_lines`, `tend_clear`. 값은 `zone.gd`가 땅 재질에서 옮김) | `tests/test_world_coast_water.gd`, `tests/test_world_zones_ground.gd` |
| `coast_terrain.gdshader` | 젖은 갯벌과 마른 모래의 땅 셰이더(눈, 바퀴 자국 없음). 칸 종류를 꼭짓점 빛깔로 갈라 모래(모래알 결, 높은 곳의 바람 물결), 섞인 바닥(모래와 뻘 조각, 조개 부스러기), 펄과 갯골(젖은 윤기, 웅덩이, 작은 구멍)을 다르게 그림. 물에 잠긴 땅에는 가꾸는 화면의 금을 긋지 않음 | 그림으로 확인 |
| `coast_far.gd` (`CoastFar`) | 뭍 쪽 먼 산 세 겹과 바다의 먼 섬 일곱. 걷는 화면에서만 보임 | `tests/test_world_zone_coast.gd` |
| `dev/coast_shot_setup.gd` | 그림 찍는 도구용 설정. UI를 숨기고 `args.tide`(low, high, mid)로 물높이를 붙박음 | `tools/shots/sets.json`의 `coast_*` |

## 이웃(G6)과 걷기(G4)가 읽는 것

### 물때

규칙에는 물때가 없음. 물때는 그리는 쪽에서 `Game.state`의 `day`, `clock`과 `dayLen`으로만 셈함(규칙은 안 건드림). 이웃은 `Tide`의 정적 함수를 그대로 부르면 땅과 같은 값을 얻음.

```gdscript
var lvl := Tide.level_now()                       # 지금 물높이(땅 단위). Game이 없으면 첫날 한낮
var lvl_m := lvl * Tide.U                         # 미터
Tide.level(day, clock, day_len)                   # 날과 때로 직접
Tide.is_low(day, clock, day_len)                  # 썰물인가
Tide.rising(day, clock, day_len)                  # 밀물(오르는 중)인가
Tide.covers(tile_h, lvl)                          # 높이 tile_h의 땅이 물에 잠겼나. 땅 높이는 world.height_at(x, z) / Tide.U
Tide.fraction(lvl)                                # 0 가장 낮은 썰물, 1 가장 높은 밀물
```

- 한 번 드나드는 데 280초(2/3일). 물높이 -0.115에서 +0.015(땅 단위), 가운데는 웹 판의 -0.05
- 홀수 날 한낮은 늘 썰물(소식 `low_tide`와 맞음). 짝수 날 한낮은 밀물, 썰물은 새벽과 해 질 녘
- 땅 쪽의 `Terrain.WL` 상수와 `terrain.wl`은 바닷가에서 거짓임. "물인가"를 가르는 곳은 땅 높이와 `Tide.level_now()`를 견주어야 함(`Tide.covers`)
- 물 깊이는 `zone.water_at`과 `zone.walk_pace`가 이미 셈함. 물 깊이 0.1m 넘으면 걸을 수 없음(속도 0), 0.03m 넘으면 0.6배

### zone.gd가 내놓는 것

- `fixed_level`: 물높이를 붙박음(땅 단위). 기본은 `NAN`이라 물때를 따름. 시험과 그림에서만 씀
- `crab_holes`: 칸 열쇠(`"q,r"`)마다 게 구멍 자리 목록(미터, x와 z). 펄(mud), 섞인 땅(mixed), 모래(sand)에만 있음. 게는 썰물에 드러난 구멍 가까이에서만 나오고 물이 차면(`Tide.covers`) 구멍으로 들어감
- `seal_spots`: 물범 누울 바위 자리 `Vector3(x_m, z_m, yaw)`(미터. 두 번째 값이 높이가 아니라 z임). 갯골 가에 둘. 썰물에 바위가 드러나야 누움
- 갯벌에서 먹는 새: 얕은 곳(물 깊이 0.05m 안)은 걸어 들어가도 되고 갯골은 날아서 건넘

### 이웃과 맞춰 본 것(edf0e4b 뒤)

- `ActorLand.tide_level()`의 어림(2/3일에 한 번, 첫날 한낮에 썰물)은 `Tide.fraction(Tide.level_now())`와 같은 값임(`tests/test_world_coast_actors.gd`가 하루 사이 여러 때를 견줌). 그래서 `tide_fn`을 꽂지 않아도 갯벌의 새는 땅의 물때를 따름
- 진짜 바닷가 땅 위에 게, 물범, 저어새, 왜가리를 세우면 펄과 모래 칸의 마른땅에 섬

## 12월 7일에 고친 것(바다로 읽히게)

- 물 면(`tide_water.gd`)의 세모가 뒷면으로 깔려 물이 통째로 안 그려지고 있었음(고도는 시계 방향이 앞면). 앞면으로 바로잡았고 `test_면이_위를_봄`이 지킴
- 갯벌이 끝나고 바다가 트이는 곳을 판 바로 옆(`zr + 1.0`)으로 당겼음. 첫째 갯골은 그 안(`creek_x1`)에 있고 둘째는 바다 안으로 들어가 거의 안 보임
- 가꾸는 화면의 둘레 사라짐(`fade0`, `fade1`)을 넓혀 서쪽 바다가 들어옴(`zone.gd`의 `layout`)
- 물 빛은 짙은 청록(깊은 곳)과 옅은 청록(얕은 곳)이고 물가 띠는 얇게. 밀물에는 잠긴 갯벌이 청록 물로 덮여 썰물과 한눈에 다름
- 찍기 장면: `coast_sea_look`(위에서 본 바다), `coast_walk_day_noclouds`(구름 끔)

## 12월 19일에 고친 것(GD-0 look-soft. 구역의 빛과 빛깔)

부드러운 빛을 네 구역에 건 뒤에도 바닷가는 심심했음. 걷는 화면의 땅(글자판과 주인공을 뺀 곳)이 밝기 폭(p90-p10) 0.17, 빛깔 퍼짐 0.047로 네 구역 가운데 가장 고름(다른 구역 0.23~0.62, 0.074~0.119). 모래, 섞인 바닥, 펄이 모두 색상 20도 언저리의 분홍빛 갈색 하나로 모였음. 판의 대부분이 섞인 바닥(24칸)이라 칸 사이보다 칸 안의 얼룩이 화면을 정함. 빛 값만 바꿔서는 폭이 0.17에 머물렀음

- 땅(`coast_terrain.gdshader`의 기본값): 넓은 얼룩의 서늘한 쪽을 보랏빛(0.94, 0.92, 0.99)에서 어두운 회색(0.9, 0.89, 0.89)으로, 따뜻한 쪽을 (1.05, 0.99, 0.87)로. 젖은 빛을 보랏빛(0.46, 0.44, 0.46)에서 따뜻한 회색(0.45, 0.43, 0.42)으로. 섞인 바닥의 모래와 뻘 조각의 밝기 차를 0.88~1.07에서 0.78~1.1로. 젖은 윤기 0.5에서 0.8
- 칸 빛깔(`LOOKS`): 펄 7e6b5c를 서늘한 회갈색 6f6659로, 모래 e8d2a0, 언덕 efdfae. 둘레의 젖은 갯벌(`CoastField.C_FLAT`) 675e54. 칠면초 띠(`C_SALT`)와 칠면초, 퉁퉁마디는 그대로(가을의 붉은 강조). 칸 빛깔은 땅 셰이더가 밝기로 종류를 가르는 띠(모래 0.78 위, 섞인 바닥 0.6~0.68, 펄 0.5 아래) 안에 둠
- 물(`tide_water.gdshader`, `zone.gd`의 `C_DEEP`): 깊은 곳 6c97a2를 탁한 청록 4c787a로, 얕은 곳 (0.46, 0.66, 0.66)을 (0.48, 0.59, 0.56)으로. 더 회색(54766f)으로 끌면 폰 가꾸는 화면에서 갯골 칸이 섞인 바닥과 덜 갈렸음(빛깔 차 0.31, 전 0.32, 이 값 0.36). 하늘 비침(`sky_mix`) 1에서 0.6, 너울과 잔물결(`wave_amt`) 0.7배. 해의 반짝임과 물가 거품, 가꾸는 화면의 맑기(`tend_clear`)와 금은 그대로
- 빛(`env_values`): 부드러운 빛 6할(`soft` 0.6. 가을 낮은 해의 따뜻한 빛과 젖은 펄의 윤기가 살게), 빛깔 곡선 0.3, 채도 0.92배, 노출 1.05배
- 걷는 화면 pc 낮의 땅: 밝기 폭 0.17에서 0.20, 밝기 0.56에서 0.54. 폰 걷는 화면은 폭 0.20에서 0.33. 견줌 그림은 저장소 밖(`~/gitdeul_wt/그림/look-soft/바닷가/구역값/`)

## 이웃(G6)이 읽는 방식(e76339c 뒤)

- 이웃이 `world.water_level()`을 읽어 물과 마른땅을 가름. 밀물에 구멍이나 바위가 잠기면 게는 구멍에 숨고 물범은 물로 들어감
- 게는 `zone.crab_holes`의 구멍을, 물범은 `zone.seal_spots`의 바위를 자리로 씀. 시험에서 이웃을 바라볼 때는 물높이를 썰물로 붙박아야 함(`zone.fixed_level`)

## 아직 못 한 것

- 걷기로 만나고 도감에 적히는 흐름 전체를 이어서 본 시험은 없음(땅 위에 서는 것까지만 봄)
- 폰 실제 기기 속도는 못 잼. 그리기 수와 삼각형 수만 `tools/shots/run.py bench`로 잼

## 촘촘한 질감(GD-46 세 구역, 12월 20일)

- 땅(`coast_terrain.gdshader`의 `rich_ground`): 가까운 땅(16~36m 안)에 재질 그림 묶음(`assets/textures/rich`)의 모래(층 14)와 갯벌 펄(층 15). 섞인 바닥은 모래 조각과 펄 조각을 따라 나눠 입힘. 펄의 고인 곳은 더 번들거림. `terrain_params`가 켬
- 물(`tide_water.gdshader`의 `rich_on`): 잔물결 층(12)을 뭍 쪽으로 흘림. `build_extra`가 품질 단계의 rich 로 켬
- 하늘: `env_values`의 `cloud_bank`(지평선의 뭉게구름 띠). 먼 섬(`CoastFar`)은 StandardMaterial3D 라 공기 원근 값을 받지 않음
- 물건(`PropLook.RICH`): 곰솔 4, 갯바위와 물범 바위 10(층 16, 아래쪽이 젖고 해조), 말뚝과 모래 울타리, 김 발 틀, 뻘배는 나무로 짠 것 6
- 폰 낮음은 모두 끔. 찍기 묶음은 `rich_coast`(`world/dev/rich_zone_shots.gd`, 물때 low)
