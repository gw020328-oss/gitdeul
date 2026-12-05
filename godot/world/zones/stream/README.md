# world/zones/stream: 봄 냇가 (G12)

판을 가로질러 흐르는 냇물, 속이 비치는 물, 봄의 들과 빛. 웹 판 냇가 다시 잡기(가지 `feature/GD-40-stream-design`, 615df0a)를 고도로 옮김. 계획과 까닭은 `계획.md`.

- 주인: 냇가 세션(G12). 시험은 `tests/test_world_zone_stream*.gd`
- 지금(12월 6일): 셈과 시험은 섰고, 땅에 끼우는 `zone.gd`는 G2의 구역 약속(`world/zones/README.md`)이 통합 가지에 들어오면 `dev/zone_draft.gd.txt`를 옮겨 씀. 그 전에는 `WorldZone`이 없어 읽히지 않으므로 `.txt`로 둠
- 물건: 그림 방향 세션의 `assets/props/stream/*.glb` 12개(b053ee3). 그 가지가 들어오기 전에는 이 가지에 glb가 없음. 시험은 이름과 자리만 봄

## 파일

| 파일 | 하는 일 |
|---|---|
| `brook.gd` (`StreamBrook`) | 냇물 한 줄기의 셈(웹 판 `brookZ`, `brookAt`). 가운데 선, 반폭, 바닥 깊이, 흐르는 쪽, 빠르기, 여울과 소. 웹 판과 같은 값을 `dev/brook_golden.json`이 지킴 |
| `stream_land.gd` (`StreamLand`) | 배치(둑까지 거리, 탐조대 둘, 마을, 징검다리 자리), 판 꼭짓점을 냇물 모양으로 파기(`shape_vertex`), 둘레의 들(`field_at`: 둔치, 자갈밭, 냇물, 둑, 봄 논밭, 오솔길) |
| `stream_looks.gd` (`StreamLooks`) | 냇가 칸의 생김새와 빛깔(봄 냇가 빛깔표) |
| `stream_water.gd` (`StreamWater`), `brook_water.gdshader` | 물 그물(깊이, 흐름, 빠르기를 꼭짓점에 구움)과 셰이더, 물고기의 물빛 |
| `stream_scatter.gd` (`StreamScatter`) | 판의 칸과 둘레에 무엇을 어디에 놓나(목록만) |
| `stream_petals.gd` (`StreamPetals`) | 떠내려가는 꽃잎(MultiMesh 하나) |
| `stream_light.gd` (`StreamLight`) | 봄 하루의 빛 일곱 마디, 먼 산 네 겹, 너른 들 빛 |
| `dev/zone_draft.gd.txt` | 약속에 맞춘 `StreamZone` 초안 |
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

- `brook`: 지금 구역의 `StreamBrook`(약속이 들어오면 `WorldRoot.zone.land.brook`)
- `height_fn`: 땅 높이(m)를 돌려주는 것. `world.height_at`
- 자리와 높이는 미터
- 돌려주는 것: `water_y` 물 높이(m, -0.135), `bed_y` 바닥 높이, `depth` 물고기가 물 위에서 얼마나 아래인가, `room` 그 자리 물의 깊이(바닥에서 물 위까지), `tint` 물고기 빛깔에 섞을 물빛(sRGB), `amount` 섞는 양(0~0.75), `visible` 물빛에 묻히지 않고 보이는가
- 보이는 가장 깊은 곳: 물 위에서 0.6m(`StreamWater.FISH_VISIBLE_DEPTH_M`). 그보다 깊으면 거의 물빛
- 바라는 것: 물고기 재질의 빛깔에 `tint`를 `amount`만큼 섞음(모형 재질의 albedo를 바꾸거나 인스턴스마다 빛깔을 곱함). 물고기는 바닥에서 0.08m 넘게, 물 위에서 0.05m 넘게 아래에 둠. 그림자는 바닥에 짐(물은 그림자를 드리우지 않음)

## G2에 바람 (구역 약속 29031de 초안을 읽고)

1. `water(t)`에 땅의 물을 끄는 열쇠(`"hide": true` 같은 것). 냇가는 땅의 물(`water.gdshader`)을 쓰지 않고 `build_extra`로 제 물을 붙이는데, 지금 약속으로는 땅의 물이 함께 그려짐
2. `build_extra`, `cells_changed`에서 땅의 꼭짓점과 세모(`vx`, `vz`, `vh`, `in_idx`, `out_idx`, `board_tris`)를 지금처럼 읽을 수 있게 둠. 냇물의 물 그물을 이것으로 지음. 칸을 바꾼 뒤 `cells_changed`가 땅의 높이를 다시 셈한 뒤에 불려야 함
3. `board_vertex`는 칸 셈(평균, 논둑) 뒤에 불림. 판 가장자리 띠(판 그물에 든 둘레 꼭짓점)에도 불러 주면 판 안과 둘레의 냇물이 이어짐. 웹 판은 모든 꼭짓점에 불렀음
4. `field_cell`, `extras`가 막히는 것(`ring_solids`)과 앉는 자리를 넣을 길. 초안은 `s.ring_solids.append_array`로 직접 넣음
5. 흩뿌림의 `s.density`를 읽을 수 있게(냇바닥 자갈 수를 품질에 맞춤)

## 아직 못 한 것

- 땅에 끼워 화면에서 본 것은 없음(약속이 들어오면)
- 목표 그림과 같은 자리에서 찍기, 폰 보통 단계 빠르기 재기
- 다슬기(작은 벌이, `smallOn: riffle`)의 모습. 웹 판도 볏단 대역이었음. 물건이 오면 여울 칸에 놓음
