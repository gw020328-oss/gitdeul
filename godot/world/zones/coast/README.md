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

## 이웃(G6)이 읽는 방식(e76339c 뒤)

- 이웃이 `world.water_level()`을 읽어 물과 마른땅을 가름. 밀물에 구멍이나 바위가 잠기면 게는 구멍에 숨고 물범은 물로 들어감
- 게는 `zone.crab_holes`의 구멍을, 물범은 `zone.seal_spots`의 바위를 자리로 씀. 시험에서 이웃을 바라볼 때는 물높이를 썰물로 붙박아야 함(`zone.fixed_level`)

## 아직 못 한 것

- 걷기로 만나고 도감에 적히는 흐름 전체를 이어서 본 시험은 없음(땅 위에 서는 것까지만 봄)
- 폰 실제 기기 속도는 못 잼. 그리기 수와 삼각형 수만 `tools/shots/run.py bench`로 잼
