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
| `env_values() -> Dictionary` | `walk_fog`, `tend_fog`, `exposure`, `sat`(화면 채도에 곱함, 없으면 1. GD-0 look-soft), `soft`(부드러운 빛을 거는 몫, 없으면 1. 들녘 0.25), `curve`(빛깔 곡선의 S, 없으면 `GRADE["curve"]`. 들녘 0.34), `tend_bg`와 `tend_bg_amt`(가꾸는 화면의 바탕) | `content.js` ZCFG의 `exposure`(숲 1.3) |
| `looks() -> Dictionary` | 칸 id -> `{c, veg, snow, rough}`. 높이 `h`는 두지 않음 | `visuals.js`의 칸 표(빛깔은 그림 방향 빛깔표로) |
| `fallback_look() -> String` | 표에 없는 칸이 쓸 칸 id | |
| `colors() -> Dictionary` | `snow`, `bund`(이웃이 논일 때의 둑), `far`(들의 끝) | `world3d.js`의 `farCol`, ZCFG `farColor` |
| `layout(t)` | `t.view_a`(바라보는 쪽), `t.hides`(탐조대 둘, 땅 단위). 길의 자리 같은 구역만의 값은 구역에 둠 | `layoutField` |
| `field_at(t, x, z)` | `t.fo_h`, `t.fo_c`, `t.fo_snow`, `t.fo_path`(길 0~1), `t.fo_kind`, `t.fo_fk`(숲 밀도 0~1, 웹 판 `fk`) | `fieldAt`의 그 구역 몫(`kd === 'stream'` 따위) |
| `far_y(t, x, z, d)` | 들 너머 너른 들의 높이 | `farY`(바닷가는 바다 쪽으로 낮아짐) |
| `has_board_hook()`, `board_vertex(t, x, z, v)` | 판 꼭짓점의 높이와 빛깔을 고침(`v.h`, `v.c`, `v.sb`). 빛깔의 알파는 땅 셰이더가 읽을 수 있음(들녘: 풀이 덮는 정도) | 냇가 가지 `computeLand`의 `brookAt` 몫 |
| `board_begin(t)`, `board_hook_wide()` | 꼭짓점 다듬기 앞에 한 번 부름(칸마다의 값을 모아 둠). `board_hook_wide()`가 참이면 칸을 바꿀 때 이웃 칸의 꼭짓점도 다시 셈. 들녘의 둥근 물가와 눈(GD-0) | |
| `terrain_shader()`, `terrain_params(t)` | 땅 셰이더와 그 값. 들녘은 둑길 바퀴 자국, 마른 풀 깔개(`thatch`), 부드러운 눈 가장자리(`snow_soft`). `thatch`를 주면 너른 들도 땅 셰이더로 그림(`plain_snow`, `plain_cover`). 땅이 지을 때 `thatch`, `snow_soft`를 먼저 0으로 되돌림 | |
| `terrain_params(t)`의 세 구역 값(GD-0) | 풀 깔개의 빛깔 `thatch_tone0`, `thatch_tone1`, `thatch_lo`, `thatch_hi`(기본은 들녘의 마른 풀). `zone_floor` 1 숲 바닥(낙엽, 이끼, 흙, 나무 갓 그늘), 2 냇가(풀 없는 물가의 자갈). `bloom` 풀 위 들꽃 점. `plain_ground` 거짓이면 너른 들은 예전 가벼운 셰이더 그대로. `straw_lite` 0 이면 폰에서 풀 깔개 무늬를 덜 읽음 | |
| `keep_alpha()` | 참이면 둘레(판 밖) 꼭짓점 빛깔의 알파를 땅 셰이더에 넘김(숲과 냇가: 풀이 덮는 정도). 거짓이면 예전처럼 1 | |
| `tend_extras(s, bag)` | 가꾸는 화면에서만 보이는 둘레의 물건(숲: 판과 같은 크기의 작은 나무). PC 보통과 높음(`tend_trees`)에서만 부름. 걷는 화면과 폰에서는 숨김 | |
| `water(t)` | `ring_ice`(둘레 물이 얼음인지)와 물 셰이더의 값(`deep_color`, `ice_color`, `sky_mix`, 들녘의 `shore_ice` 살얼음). 주지 않은 값은 셰이더의 기본값(`shore_ice`는 땅이 지을 때 0으로 되돌림) | `buildWater`, `buildFieldWater` |
| `replaces_water()` | 참이면 땅의 기본 물(판의 물, 둘레의 물과 얼음)을 짓지 않음. 구역이 `build_extra`로 제 물을 붙일 때 | 냇가의 냇물, 바닷가의 물때 |
| `water_level(t)` | 지금의 물 높이(땅 단위). 물때처럼 때에 따라 바뀌면 다시 씀. 기본은 `Content.vis_wl()` | 바닷가 `tide.gd` |
| `water_at(t, x, z)` | 한 자리의 물 `{level, bed, depth, color}`. 물고기와 걷기가 `WorldRoot.water_at(x, z)`(미터)로 읽음 | 냇가 `StreamBrook.at`의 `bed`, 물빛 |
| `walk_pace(t, x, z)` | 걷는 빠르기에 곱할 값. 0이면 못 들어감 | 냇가의 깊은 소 |
| `build_extra(world, parent)` | 땅이 선 뒤 덧붙일 노드(판을 지나는 냇물, 바다와 물때, 꽃잎). `parent` 아래에 붙임 | 냇가 가지 `buildWater`의 냇물, `buildFar`의 바다 |
| `cells_changed`, `time_changed`, `process` | 덧붙인 것을 칸, 때, 장면마다 맞춤 | 물때, 흐름 |
| `props() -> Dictionary` | 흩뿌릴 물건 이름 -> `{path 또는 mesh, vis, shadow, chunk, begin, end}`. `path`는 glb, `mesh`는 코드로 지은 Mesh(대역 물건). `vis`는 `small`, `mid`, `big`, `far`(멀면 끄는 거리, 품질 단계가 정함). `end`(m)를 주면 그 거리로 끔, `begin`(m)을 주면 그보다 가까울 때 끔(가까운 나무와 먼 나무 갈아 끼우기). `chunk`는 둘레 조각의 한 변(m, 없으면 12. 숲의 큰 나무는 24처럼) | |
| `board_cell(s, key) -> Array` | 판 칸 하나의 물건 `[[이름, Transform3D(미터), Color], ...]`. `s.board_solids[key]`(못 지나가는 원), `s.perches[key]`(앉는 자리, `[Vector3 미터]`)도 채움. 가지 방향이 있으면 `s.perch_yaw[key]`에 같은 차례로 라디안 | `genCell` |
| `field_cell(s, key, bag)` | 둘레의 들 한 칸의 물건 | `genFieldCell`의 그 구역 몫 |
| `extras(s, bag)` | 칸과 상관없는 둘레의 큰 것 | `genFieldExtras` |
| `far(s, bag)` | 들 너머의 먼 숲 | `buildFar`의 소나무 |
| `ridges() -> Array`, `plain_color()` | 먼 산 겹들, 너른 들의 빛깔 | `buildFar`의 `ridge` |

흩뿌림에서 쓰는 도우미(`Scatter`): `s.rnd_in(key, r, margin)` 칸 안의 아무 곳, `s.h_at(p)` 땅 높이, `s.put(list, 이름, x, y, z, yaw, scale, color, tilt)`, `s.bag_put(bag, 이름, x, y, z, yaw, scale, color, tilt, chunk)` 둘레 조각에 넣기(`chunk`를 주면 그 크기 m, 없으면 물건의 `chunk`, 그것도 없으면 12m), `s.density` 품질 단계의 흩뿌림 양(0.3~1), `s.ring_solids.append(Vector3(x, z, 반지름))` 둘레의 못 지나가는 것(미터), `s.perches[칸 열쇠]` 앉는 자리, `s.bag_add(bag, list)` 목록째 넣기, `s.tuft(list, p, r, "dry"|"stub"|"marsh")`, `s.stone(list, p, r)`, `s.uv(u, v)` 바라보는 쪽 좌표에서 땅 자리로. 난수는 `WorldNoise.NoiseRng.new(씨앗)`(웹 판 `U.rng`와 같은 값), 잡음은 `WorldNoise.fbm`, `vnoise`, `sstep`, `dike`, `hash2`(웹 판과 같은 값).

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
- `WorldRoot.zone`이 지금의 구역 객체임. 걷기와 이웃은 지금처럼 `WorldRoot`의 묻는 함수(`height_at`, `on_path`, `hide_at`, `field_pace`, `water_level`, `water_at` 따위)만 씀
- 시험에서 구역 객체를 바로 주려면 `w.build("stream", MyZone.new())`

## 구역 세션이 바란 것과 답 (12월 6일)

냇가(`stream/계획.md` 5장), 숲(`forest/계획.md` 6장), 바닷가(`coast/계획.md`)의 바람을 한 약속으로 묶었음.

| 바람 | 누가 | 답 |
|---|---|---|
| 배치(바라보는 쪽, 탐조대, 고리 길의 반지름) | 냇가, 숲 | 있음: `layout(t)`. 길의 반지름 같은 구역만의 값은 구역 객체의 변수로 둠(들녘의 `ub`처럼) |
| 칸 셈 뒤 판 꼭짓점 다듬기(냇물이 판을 파고 지나감) | 냇가 | 있음: `has_board_hook()`, `board_vertex(t, x, z, v)`. `v.h`, `v.c`, `v.sb`(눈 정도)를 고침. 칸을 바꿀 때도 닿은 꼭짓점만 다시 부름 |
| 둘레의 `field_at`, 숲 밀도 `fo_fk` | 냇가, 숲 | 있음. `t.fo_fk`를 더했음 |
| 칸 생김새 표 | 셋 다 | 있음: `looks()`. `TileLooks.LOOKS` 상수는 없앴음(들녘의 표는 `FieldZone.LOOKS`) |
| 물 그물과 재질(깊이와 흐름을 꼭짓점에 구움) | 냇가 | `replaces_water()`로 땅의 기본 물을 끄고 `build_extra`로 제 물을 붙임. 땅 쪽에 물 그물 짓기를 두지 않은 까닭: 냇물과 물때는 그물의 꼴부터 달라 한 셈으로 묶으면 둘 다 어색해짐 |
| 물 높이가 때에 따라 바뀜(물때) | 바닷가 | 있음: `water_level(t)`, `WorldRoot.water_level()`. 걷기와 이웃이 `Terrain.WL`로 물을 가르는 곳은 이것으로 옮겨야 함(G4, G6에 알릴 일. 땅은 그 폴더를 고치지 않음) |
| 물의 깊이와 물빛을 이웃이 읽음(물고기) | 냇가, G6 | 있음: `water_at(t, x, z)`, `WorldRoot.water_at(x, z)`(미터) |
| 깊은 소는 못 들어감 | 냇가 | 있음: `walk_pace(t, x, z)`. `WorldRoot.field_pace`가 곱함. 걷는 눈높이를 물 위로 두는 것은 G4의 일(`water_level()`과 `height_at`의 큰 쪽) |
| 흩뿌림(판, 둘레, 큰 것, 먼 것), 조각 크기를 물건마다 | 숲, 냇가 | 있음. `props()`의 `chunk`를 더했음 |
| 하루의 빛 표, 먼 산 빛깔 | 셋 다 | 있음: `light_keys()`, `ridges()`, `plain_color()`. `LightKeys.KEYS`와 `Terrain.C_FAR`는 없앴음 |
| 셰이더의 따뜻한 빛, 서늘한 빛, 눈 빛 | 숲 | 있음: `terrain_params(t)`에 `warm_tint`, `cool_tint`, `snow_color`. 눈이 없는 구역은 Content의 `snow`가 거짓이라 눈을 그리지 않음 |
| 매 장면 부를 것(꽃잎, 물때) | 냇가, 바닷가 | 있음: `process`, `time_changed`, `cells_changed` |
| 앉을 자리의 방향 `perch_yaw` | 숲 | 넣음: `s.perch_yaw[key]`(없으면 아무 쪽). `perches`의 꼴은 그대로라 G6의 지금 코드가 깨지지 않음. 읽는 쪽은 G6 |
| 구역을 정해 찍는 장면 | 셋 다 | `tools/shots/sets.json`은 G8의 파일. 그 파일의 안내대로 줄 하나씩 더함 |

### 숲의 두 번째 바람과 냇가의 바람 (12월 6일)

| 바람 | 누가 | 답 |
|---|---|---|
| 코드로 지은 그물(대역 물건)을 흩뿌림 | 숲 | 넣음: `props()`의 `mesh` |
| 보이는 거리의 시작(가까운 나무와 먼 나무 갈아 끼우기) | 숲 | 넣음: `props()`의 `begin`, `end`. 둘을 같은 거리로 맞물리게 줌. 그 거리에서 툭 바뀌므로 잎 모양이 비슷한 둘끼리 쓰기를 권함 |
| `s.bag_put`에 조각 크기 | 숲 | 넣음: 마지막 인자 `chunk`. 물건마다 정하려면 `props()`의 `chunk`. 둘레의 큰 나무는 24m 조각으로 그리기 횟수를 줄임 |
| `perch_yaw` | 숲 | 있음(ce263b6) |
| `world.gd`가 들녘 이름(`paddy`, `bund`)만 읽는지 | 숲 | 아님. `field_kind_at`은 구역의 `fo_kind`를 그대로 돌려주고, `on_path`는 `fo_path`(0~1), `field_pace`는 둘레 끝 늦추기와 구역의 `walk_pace`만 씀. `hide_at`의 `pavilion`은 모든 구역의 꾸밈 칸(정자)이라 그대로 둠 |
| 땅의 물을 끄는 열쇠 | 냇가 | 있음: `replaces_water()`가 참이면 땅의 기본 물을 짓지 않음(`water(t)`의 열쇠가 아니라 함수 하나로 둠) |
| 땅의 꼭짓점과 세모를 읽게 둠, `cells_changed`는 땅을 다시 셈한 뒤 | 냇가 | 그대로 둠: `t.vx`, `t.vz`, `t.vh`, `t.in_idx`, `t.out_idx`, `t.board_tris`(땅 단위). `WorldRoot.update_cells`는 땅, 흩뿌림, `cells_changed` 차례로 부름 |
| `board_vertex`를 판 가장자리 띠에도 | 냇가 | 판의 칸에 닿은 꼭짓점(판 안과, 판과 둘레가 만나는 꼭짓점) 모두에 불림. 그보다 바깥의 둘레 꼭짓점은 구역의 `field_at`이 셈하니, 냇물을 `field_at`에서도 같은 셈(`brookAt`)으로 파면 판 안과 둘레가 이어짐. 둘레 꼭짓점에 `board_vertex`를 또 부르면 같은 셈이 두 번 들어가 두지 않음 |
| 막히는 것과 앉는 자리를 넣을 길 | 냇가 | 있음: `s.ring_solids.append(...)`, `s.perches[key]`(둘레 칸 열쇠도 됨) |
| `s.density` | 냇가 | 있음(위 도우미) |

넣지 않은 것: 땅의 셈을 구역이 통째로 바꾸는 길(격자, 칸 바꾸기, 법선)은 두지 않았음. 판과 둘레가 한 그물이라는 틀과 칸 바꾸기 16ms를 지키려는 것임. 구역은 꼭짓점 값(`board_vertex`, `field_at`)으로만 끼어듦.
