# world/zones: 구역마다 갈아 끼우는 땅

땅(`world/`)은 구역과 상관없는 틀(판의 격자, 칸 바꾸기, 흩뿌림의 MultiMesh, 하늘과 빛의 셈, 먼 산을 짓는 셈)이고, 구역마다 다른 것은 모두 구역 폴더의 `zone.gd` 하나에서 물음. 구역 세션은 자기 구역 폴더만 고침.

| 폴더 | 구역 | 주인 |
|---|---|---|
| `zones/field/` | 겨울 들녘 | G2. 약속을 따르는 첫 구역이자 물러날 곳 |
| `zones/stream/` | 봄 냇가 | 냇가 세션 |
| `zones/forest/` | 여름 숲 | 숲 세션 |
| `zones/coast/` | 가을 바닷가 | 바닷가 세션 |

## 약속

1. 구역 폴더에 `zone.gd`를 두고, 첫 줄은 `class_name <이름>Zone`(예 `StreamZone`), 둘째 줄은 `extends WorldZone`(바탕부터 씀) 또는 `extends FieldZone`(들녘을 물려받아 조금만 고침)
2. 땅이 구역을 지을 때 `WorldZone.load_zone("stream")`이 `res://world/zones/stream/zone.gd`를 읽어 만듦. 그 파일이 없으면 들녘(`FieldZone`)으로 물러남. 그래서 구역 폴더가 비어 있어도 게임은 돌고, 들녘 모습의 땅이 나옴
3. `zone.gd`는 아래 함수 가운데 필요한 것만 다시 씀. 다시 쓰지 않은 것은 바탕(`world/world_zone.gd`)이나 들녘의 것이 쓰임
4. 자리와 높이는 웹 판의 땅 단위(1 = 2.7m, `Terrain.U`)로 셈함. 웹 판의 셈을 숫자 그대로 옮기면 됨. 미터로 바꾸는 것은 땅 쪽이 함. 빛깔은 sRGB 글(`Color("a7c06e")`)
5. 규칙과 겹치는 값(칸의 높이, 물의 높이, 처음 땅, 바탕 칸, 눈이 오는 구역인지)은 구역이 정하지 않음. G1의 `Content`(`data/base.json`의 `vis`, `zoneCfg`)에서 땅이 읽음

## 함수 (`world/world_zone.gd`)

| 함수 | 돌려주는 것 | 웹 판에서 가져올 곳 |
|---|---|---|
| `light_keys() -> Array` | 하루의 빛 마디들. 꼴은 들녘의 `KEYS` | `world3d.js`의 `KEYS`, `docs/그림_방향.md`의 구역 빛깔표(하늘 위와 아래, 안개, 그늘) |
| `env_values() -> Dictionary` | `walk_fog`, `tend_fog`, `exposure` | `content.js` ZCFG의 `exposure`(숲 1.3) |
| `looks() -> Dictionary` | 칸 id -> `{c, veg, snow, rough}`. 높이 `h`는 두지 않음 | `visuals.js`의 칸 표(빛깔은 그림 방향 빛깔표로) |
| `fallback_look() -> String` | 표에 없는 칸이 쓸 칸 id | |
| `colors() -> Dictionary` | `snow`, `bund`(이웃이 논일 때의 둑), `far`(들의 끝) | `world3d.js`의 `farCol`, ZCFG `farColor` |
| `layout(t)` | `t.view_a`(바라보는 쪽), `t.hides`(탐조대 둘, 땅 단위). 길의 자리 같은 구역만의 값은 구역에 둠 | `layoutField` |
| `field_at(t, x, z)` | `t.fo_h`, `t.fo_c`, `t.fo_snow`, `t.fo_path`(길 0~1), `t.fo_kind` | `fieldAt`의 그 구역 몫(`kd === 'stream'` 따위) |
| `far_y(t, x, z, d)` | 들 너머 너른 들의 높이 | `farY`(바닷가는 바다 쪽으로 낮아짐) |
| `has_board_hook()`, `board_vertex(t, x, z, v)` | 판 꼭짓점의 높이와 빛깔을 고침(`v.h`, `v.c`, `v.raw`) | 냇가 가지 `computeLand`의 `brookAt` 몫 |
| `terrain_shader()`, `terrain_params(t)` | 땅 셰이더와 그 값. 들녘은 둑길 바퀴 자국 | |
| `water(t)` | `deep`(물빛), `ring_ice`(둘레 물이 얼음인지) | `buildWater`, `buildFieldWater` |
| `build_extra(world, parent)` | 땅이 선 뒤 덧붙일 노드(판을 지나는 냇물, 바다와 물때, 꽃잎). `parent` 아래에 붙임 | 냇가 가지 `buildWater`의 냇물, `buildFar`의 바다 |
| `cells_changed`, `time_changed`, `process` | 덧붙인 것을 칸, 때, 장면마다 맞춤 | 물때, 흐름 |
| `props() -> Dictionary` | 흩뿌릴 물건 이름 -> `{path, vis, shadow}`. `vis`는 `small`, `mid`, `big`, `far`(멀면 끄는 거리, 품질 단계가 정함) | |
| `board_cell(s, key) -> Array` | 판 칸 하나의 물건 `[[이름, Transform3D(미터), Color], ...]`. `s.board_solids[key]`(못 지나가는 원), `s.perches[key]`(앉는 자리)도 채움 | `genCell` |
| `field_cell(s, key, bag)` | 둘레의 들 한 칸의 물건 | `genFieldCell`의 그 구역 몫 |
| `extras(s, bag)` | 칸과 상관없는 둘레의 큰 것 | `genFieldExtras` |
| `far(s, bag)` | 들 너머의 먼 숲 | `buildFar`의 소나무 |
| `ridges() -> Array`, `plain_color()` | 먼 산 겹들, 너른 들의 빛깔 | `buildFar`의 `ridge` |

흩뿌림에서 쓰는 도우미(`Scatter`): `s.rnd_in(key, r, margin)` 칸 안의 아무 곳, `s.h_at(p)` 땅 높이, `s.put(list, 이름, x, y, z, yaw, scale, color, tilt)`, `s.bag_put(bag, ...)` 둘레의 12m 조각에 넣기, `s.bag_add(bag, list)` 목록째 넣기, `s.tuft(list, p, r, "dry"|"stub"|"marsh")`, `s.stone(list, p, r)`, `s.uv(u, v)` 바라보는 쪽 좌표에서 땅 자리로. 난수는 `WorldNoise.NoiseRng.new(씨앗)`(웹 판 `U.rng`와 같은 값), 잡음은 `WorldNoise.fbm`, `vnoise`, `sstep`, `dike`, `hash2`(웹 판과 같은 값).

땅에서 읽을 수 있는 것(`Terrain`, 땅 단위): `zone_r` 판 반지름, `field_r` 걸을 수 있는 둘레, `r_in` 너른 들이 시작되는 곳, `base_h`, `base_c`, `base_snow` 바탕 칸, `wl` 물 높이, `snowy`, `tiles`, `items`, `sample_u(x, z)`, `snow_at_u(x, z)`, `und(x, z, r)` 판에서 멀수록 살짝 오르내림, `ca`, `sa`(바라보는 쪽의 cos, sin).

## 들녘의 예 (`zones/field/zone.gd`)

```gdscript
class_name FieldZone
extends WorldZone

const KEYS := [ {"t": 0.0, "el": 0.13, "az": -2.5, "sun": "ffc9a6", ...}, ... ]

func light_keys() -> Array:
	return KEYS

func layout(t: Terrain) -> void:
	t.view_a = -0.6
	ub = t.zone_r + 2.5                     # 둘째 둑길의 자리. 구역만의 값
	t.hides = [uv(t, road_u(1.9) - 0.75, 1.9), ...]

func field_at(t: Terrain, x: float, z: float) -> void:
	...                                     # 웹 판 fieldAt 의 kd === 'field' 몫을 숫자 그대로
	t.fo_h = h; t.fo_c = c; t.fo_snow = sn; t.fo_path = path; t.fo_kind = kind
```

냇가처럼 들녘과 많이 다르면 `extends WorldZone`, 숲처럼 몇 가지만 다르면 `extends FieldZone` 하고 고칠 함수만 씀.

## 구역 세션이 지킬 것

- 고치는 곳: 자기 구역 폴더(`world/zones/<구역>/`), 자기 물건 폴더(`assets/props/<구역>/`), 자기 시험(`tests/test_world_zone_<구역>.gd`)
- 고치지 않는 곳: `world/` 바로 아래 파일(`terrain.gd`, `scatter.gd`, `far_land.gd`, `world.gd`, `world_zone.gd`, `light_keys.gd`, `tile_looks.gd`, 셰이더 셋), `world/zones/field/`, 남의 구역 폴더, 함께 쓰는 파일(`project.godot`, `main.tscn`, `core/bus.gd`)
- 셰이더가 달라야 하면 자기 폴더에 두고 `terrain_shader()`로 돌려줌. 물이 달라야 하면 `build_extra`로 자기 물을 붙임
- 땅 쪽에 바라는 것(새 함수, 바탕의 값, 셈이 느림)이 생기면 고치지 말고 보고에 "G2에 바람: ..." 한 줄로 적음. 총괄이 모아 땅 세션에 맡김. 급하면 땅 세션에 SendMessage
- 그림은 `python3 godot/tools/shots/run.py`로만 찍음(손 안 댈 때만 창이 뜸. 끝 코드 75는 미뤄진 것). 구역을 정해 찍는 장면은 `tools/shots/sets.json`에 한 줄 더함(그 파일의 안내대로)
- 시험에서 구역을 지으려면: `var w = load("res://world/world.tscn").instantiate(); w.follow_clock = false; w.zone_id = "stream"`을 붙이기 전에 정하거나, 붙인 뒤 `w.build("stream")`

## 구역이 바뀌는 길

- `Bus.zone`(구역을 옮김)이나 `Bus.land(구역, [], true)`가 오면 땅이 그 구역으로 다시 섬(`WorldRoot.build`). 칸만 바뀌면 `Bus.land(구역, 열쇠들, false)`로 닿은 곳만
- 다시 설 때 앞 구역의 `build_extra`로 붙인 노드는 지워짐
- `WorldRoot.zone`이 지금의 구역 객체임. 걷기와 이웃은 지금처럼 `WorldRoot`의 묻는 함수(`height_at`, `on_path`, `hide_at` 따위)만 씀
