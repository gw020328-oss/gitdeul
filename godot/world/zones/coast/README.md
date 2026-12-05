# zones/coast: 가을 바닷가

바닷가 세션(G14의 바닷가 몫)의 폴더. 계획은 `계획.md`. 이음매(`world/zones/README.md`)가 통합 가지에 들어오기 전이라 `zone.gd`는 아직 없음. 지금 있는 것은 이음매 없이 혼자 서는 것들뿐임.

## 있는 것

| 파일 | 하는 일 | 시험 |
|---|---|---|
| `tide.gd` (`Tide`) | 물때 셈. 날과 때로 물높이를 셈 | `tests/test_world_coast_tide.gd` |
| `coast_field.gd` (`CoastField`) | 둘레의 한 자리(웹 판 `fieldAt`의 coast 몫), 갯벌 둑의 자리, 탐조대 자리, 먼 마을 | `tests/test_world_coast_field.gd` |
| `tide_water.gd`, `tide_water.gdshader` | 오르내리는 물 면. 땅의 기본 물 대신 | `tests/test_world_coast_water.gd`(셰이더 컴파일과 그림은 아직 확인 못 함) |
| `coast_terrain.gdshader` | 젖은 갯벌과 마른 모래의 땅 셰이더(눈, 바퀴 자국 없음) | 아직 확인 못 함 |

## 이웃(G6)과 걷기(G4)가 읽는 것: 물때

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

## G6에 필요한 것(이음매가 선 뒤 `zone.gd`가 줌)

- 게 구멍 자리: 칸 열쇠마다 구멍 자리 목록. 펄과 모래 칸에만. 게는 썰물에 드러난 구멍 가까이에서만 나오고 물이 차면(`Tide.covers`) 구멍으로 들어감
- 물범 누울 바위 자리: 갯골 가의 바위. 썰물에 바위가 드러나야 누움
- 갯벌에서 먹는 새: 얕은 곳(물 깊이 0.05m 안)은 걸어 들어가도 되고 갯골은 날아서 건넘

## 아직 못 한 것

- `zone.gd`, 칸 흩뿌림, 바다와 먼 섬, 대역 장면, 그림 넉 장, 폰 예산 재기: 이음매가 와야 함
- 셰이더 둘은 화면 없이는 컴파일 여부를 확인 못 함. 그림을 찍을 때 처음 확인함
