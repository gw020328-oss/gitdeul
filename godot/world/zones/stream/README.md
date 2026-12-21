# world/zones/stream: 봄 냇가 (G12)

판을 가로질러 흐르는 냇물, 속이 비치는 물, 봄의 들과 빛. 웹 판 냇가 다시 잡기(가지 `feature/GD-40-stream-design`, 615df0a)를 고도로 옮김. 계획과 까닭은 `계획.md`.

- 주인: 냇가 세션(G12). 시험은 `tests/test_world_zone_stream*.gd`
- 지금(12월 6일): `zone.gd`(`StreamZone`)가 G2의 구역 약속(`world/zones/README.md`)대로 땅에 끼워져 있음. 게임의 구역은 `godot/data/release.json`이 정하므로 냇가는 시험과 찍기 장면에서만 섬
- 12월 19일(GD-0 look-soft, 참고 Bellwater): 물빛을 탁한 풀빛으로(`StreamLooks.WATER_SHALLOW` 80a690, `WATER_DEEP` 2c5a54), `brook_water.gdshader`의 하늘 비침 0.7에서 0.5, 물결 세기 0.18과 0.6에서 0.13과 0.45. 풀 깔개를 덜 누렇게, 결의 대비를 낮춤(`terrain_params`). 노출 0.94(`env_values`). 풀 포기는 땅 빛깔을 4.5할 이어받음(`PropLook.GROUND`)
- 12월 20일(GD-46 촘촘한 질감 세 구역의 냇가): 들녘의 재질 그림 묶음(`assets/textures/rich`)에 냇돌 자갈(11), 잔물결(12), 잎 덩이(13)를 붙여 냇가에도 씀. 땅은 `terrain_params`의 `rich_*`(가까운 땅의 봄 풀 포기와 흙, 물가와 냇바닥의 냇돌 자갈, 물에 닿는 젖은 띠, 둑 비탈의 흙), 물은 `brook_water.gdshader`의 `rich_on`(잔물결 층을 흐르는 쪽으로 흘림, 여울의 물살 거품), 하늘과 먼 산은 `env_values`(뭉게구름 띠, 푸른 공기, 산의 눈 없음), 물건은 `PropLook.RICH`(냇돌 8, 잎나무 9, 마을 집 1). 폰 낮음은 모두 끔(품질 단계의 rich). 찍기 묶음은 `rich_stream`(`world/dev/rich_zone_shots.gd`)
- 물건: 그림 방향 세션의 `assets/props/stream/*.glb` 12개(b053ee3)를 흩뿌림에 씀
- 찍기: `tools/shots/sets.json`의 `stream` 묶음(`python3 godot/tools/shots/run.py --set=stream --out=...`). 카메라 자리는 `계획.md`의 자리를 미터로 바꾼 것(눈은 땅이나 물 위 1.35m)

## 파일

| 파일 | 하는 일 |
|---|---|
| `brook.gd` (`StreamBrook`) | 냇물 한 줄기의 셈(웹 판 `brookZ`, `brookAt`). 가운데 선, 반폭, 바닥 깊이, 흐르는 쪽, 빠르기, 여울과 소. 웹 판과 같은 값을 `dev/brook_golden.json`이 지킴 |
| `stream_land.gd` (`StreamLand`) | 배치(둑까지 거리, 탐조대 둘, 마을, 징검다리 자리), 판 꼭짓점을 냇물 모양으로 파기(`shape_vertex`), 둘레의 들(`field_at`: 둔치, 자갈밭, 냇물, 둑, 봄 논밭, 오솔길) |
| `stream_looks.gd` (`StreamLooks`) | 냇가 칸의 생김새와 빛깔(봄 냇가 빛깔표) |
| `stream_water.gd` (`StreamWater`), `brook_water.gdshader` | 물 그물(깊이, 흐름, 빠르기를 꼭짓점에 구움)과 셰이더, 물고기의 물빛 |
| `stream_scatter.gd` (`StreamScatter`) | 판의 칸과 둘레에 무엇을 어디에 놓나(목록만) |
| `stream_petals.gd` (`StreamPetals`) | 떠내려가는 꽃잎(MultiMesh 하나) |
| `stream_light.gd` (`StreamLight`) | 봄 하루의 빛 여덟 마디(해 질 녘 끝 0.78 포함), 먼 산 네 겹, 너른 들 빛 |
| `zone.gd` (`StreamZone`) | 구역 약속의 함수들. 위 클래스들을 땅에 이음(땅 다듬기, 물 끼우기, 걷기 빠르기, 흩뿌림 넘기기, 물고기 물빛 꽂기) |
| `dev/brook_golden.js`, `.json` | 웹 판 원문을 node로 돌려 뽑은 금본 값 |

## 물

- 물 높이보다 낮은 땅 세모만 평평한 물로 만듦. 판의 물과 둘레의 물, 그리기 둘
- 꼭짓점에 굽는 값: UV = 흐르는 쪽(x, z), UV2 = (깊이(땅 단위), 빠르기 0~1)
- 셰이더: 깊이 k = 1 - exp(-6.5 x 깊이)로 얕은 빛(`6FB0A2`)과 깊은 빛(`1F5A63`)을 섞고 맑기(0.2~0.8)도 정함. 물결은 64x64 잡음 그림 하나(코드로 만듦)를 흐르는 쪽으로 두 박자 번갈아 흘림. 얕고 빠른 곳에 흰 물살, 얕은 곳에 어른거리는 빛(폰 낮음은 끔). 비스듬히 볼수록 하늘빛
- 화면 뒤 그림과 깊이 그림을 읽지 않음(Mobile과 Compatibility에서 같음)
- 물은 투명한 차례에 그려지므로 물고기(불투명)가 먼저 그려지고 물이 그 위에 덮임. 재질의 `render_priority`는 1

## 이웃(G6)이 부를 것: 물고기의 물빛

```gdscript
var look := StreamWater.fish_look(brook, height_fn, x_m, z_m, y_m)
```

이웃이 따로 부르지 않아도 됨. `StreamZone`이 지어질 때 이웃의 `ActorLand.fish_look_fn`(무리 `actors_root`의 `land`)에 `StreamZone.fish_look(x_m, z_m, y_m)`을 꽂음. 이웃이 늦게 서면 1초마다 다시 해 봄. 구역이 냇가가 아니면 빈 사전을 돌려줌. 아래는 그 속의 셈임.

- `brook`: 지금 구역의 `StreamBrook`(`WorldRoot.zone.land.brook`)
- `height_fn`: 땅 높이(m)를 돌려주는 것. `world.height_at`
- 자리와 높이는 미터
- 돌려주는 것: `water_y` 물 높이(m, -0.135), `bed_y` 바닥 높이, `depth` 물고기가 물 위에서 얼마나 아래인가, `room` 그 자리 물의 깊이(바닥에서 물 위까지), `tint` 물고기 빛깔에 섞을 물빛(sRGB), `amount` 섞는 양(0~0.75), `visible` 물빛에 묻히지 않고 보이는가
- 보이는 가장 깊은 곳: 물 위에서 0.6m(`StreamWater.FISH_VISIBLE_DEPTH_M`). 그보다 깊으면 거의 물빛
- 바라는 것: 물고기 재질의 빛깔에 `tint`를 `amount`만큼 섞음(모형 재질의 albedo를 바꾸거나 인스턴스마다 빛깔을 곱함). 물고기는 바닥에서 0.08m 넘게, 물 위에서 0.05m 넘게 아래에 둠. 그림자는 바닥에 짐(물은 그림자를 드리우지 않음)

## G2에 바랐던 것 (모두 마지막 약속에 들어옴)

1. 땅의 물 끄기: `replaces_water()`
2. 땅의 꼭짓점과 세모 읽기: `build_extra`, `cells_changed`에서 `vx`, `vz`, `vh`, `in_idx`, `out_idx`, `board_tris`
3. 판 가장자리 띠의 꼭짓점: `board_vertex`가 판에 닿는 꼭짓점 모두에 불림
4. 막히는 것과 앉는 자리: `s.ring_solids`, `s.perches`
5. 흩뿌림의 `s.density`

## 아직 못 한 것

- 걷는 눈높이가 물 위에서 어떻게 되는지는 걷는 화면(G4)의 몫. 지금은 `walk_pace`로 깊은 소(0.43m 넘게)에 못 들어가게만 함
- 이웃(G6)의 `ActorLand.water_y`는 아직 한 값(-0.135m)이라 냇가의 물 높이와 같음. 물 높이가 자리마다 달라지면 `water_at`을 읽게 바꿔야 함
- 물고기 가까이 그림(계획의 7번)은 이웃 놓기가 필요해 찍지 않음
- 다슬기(작은 벌이, `smallOn: riffle`)의 모습. 웹 판도 볏단 대역이었음. 물건이 오면 여울 칸에 놓음
