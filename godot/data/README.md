# data

웹 판의 내용 자료와 모델, 숫자를 고도가 읽는 자리임. 고도는 프로젝트 밖의 파일을 읽지 못해서 복사함. 주인은 G1.

| 파일 | 원본 | 어떻게 |
|---|---|---|
| `content/zones.json`, `content/species.json`, `content/news.json` | `game/demo_content/` | 복사(`python3 godot/tools/sync_data.py`). 손으로 고치지 않음 |
| `student_field.json` | `model/export/student_field.json` | 복사 |
| `student_forest.json` | `model/export/student_forest.json` | 복사. 숲 네 종(오소리, 노루, 다람쥐, 멧토끼)의 수축 섞기. `python model/zone_fit/find_models.py forest . shrink --export`가 만듦. 어느 종을 모델로 볼지는 `config.json`의 `modelUse.forest` |
| `student_coast.json` | `model/export/student_coast.json` | 복사. 가을 바닷가 두 종(저어새, 칠면초)의 터 꼬리표를 더한 수축 섞기(`shrink_gam`). `python model/zone_fit/find_models.py coast . shrink_gam --aef --tag4 --site=유부도 --export=spoonbill,suaeda`가 만듦. 바탕 장소는 서천 유부도 둘레 하나. 장소의 터 꼬리표 네 값은 상수로 나무의 `base`에 접어 넣었음: 장소가 하나라 판마다 바뀌지 않고, 앱의 셈(`core/field_model.gd`)과 파일 꼴을 다른 구역과 같게 둘 수 있어서임. 네 값은 기록으로 머리의 `site.tag`에 두고 앱은 읽지 않음. 머리의 `site`, `embedding`에 장소(위경도, 가장 가까운 방문 행까지의 거리)와 임베딩의 출처(AlphaEarth Foundations Satellite Embedding 2023, CC-BY 4.0, 출처 글)를 적음. 어느 종을 모델로 볼지는 `config.json`의 `modelUse.coast` |
| `config.json` | 웹 판 `game/demo/js/config.js`의 `GD.CFG` | 한 번 내보냄(`sync_data.py --js`). 규칙의 기준이 고도로 넘어간 뒤로는 이 파일만 고침 |
| `words.json` | `config.js`의 낱말(`GD.TIER`, `GD.LV`, `GD.STG` 등) | 한 번 내보냄 |
| `base.json` | `data_base.js`의 바탕 자료, `content.js`의 구역 설정(처음 땅, 걷기 시작 자리 등)과 꾸밈, `visuals.js`의 칸 높이 | 한 번 내보냄 |

- 시험(`tests/test_core_data.gd`)이 복사본과 원본이 같은지 봄. 원본을 고쳤으면 `sync_data.py`를 돌림
- 고도에서 JSON을 읽을 때는 `Num.parse_json`(숫자를 꼭 맞게 읽음, `core/README.md`)
- 자료를 고치면 `node godot/tools/golden/ref_numbers.js`로 숫자 시험의 기준 값도 다시 만듦(`tools/golden/README.md`)

## invite_cards.json

도감의 "이렇게 하면 찾아와요" 카드가 읽는 자료(GD-46). 웹 판에 원본이 없고 고도에서 처음 만든 파일임. `godot --headless --path godot --script res://tools/invite_cards/pick.gd`가 species.json에서 뽑아 다시 씀. 카드는 `ui/dialogs/dex/invite_card.gd`, 길잡이는 `ui/dialogs/dex/README.md`.

맨 위는 `species` 하나이고, 그 안에 종 id마다 한 줄씩 둠(`_안내`는 풀이라 읽지 않음).

| 열쇠 | 꼴 | 뜻 | 어디서 옮기나 |
|---|---|---|---|
| (종 id) | 글 | `content/species.json`의 `id`(예: `wfgoose`) | 그대로 |
| `likes` | 칸 id의 목록 | 좋아하는 땅. 센 것부터. 카드의 맨 앞 기호가 첫째 | species.json의 `likes`에서 `tile`만, `weight`가 `strong`인 것을 먼저, 같은 세기는 적힌 차례 |
| `dislikes` | 칸 id의 목록 | 꺼리는 것. 센 것부터 | species.json의 `dislikes`에서 같은 방법 |
| `source` | `model` 또는 `rule` | 그 종의 예보를 무엇이 내는가 | 근거 도장이 `model`이면 `model`, 문헌이나 임시 규칙이면 `rule`(`Rules.basis_kind`) |

- 지금은 세 종(`wfgoose`, `swan`, `eoreumchi`)만 있음. 자료에 없는 종은 카드가 숨음
- 칸 id는 `content/zones.json`의 칸 id(예: `paddy`, `water`, `riffle`)와 같아야 함. 틀린 id는 회색 기호로 나옴

## intruder_land.json

불청객이 땅을 보고 오는 셈(GD-46, `core/intruder_land.gd`)의 값과 글. 웹 판에 원본이 없음. 스위치는 `config.json`의 `intruderLand`이고, 끄면 전의 규칙과 똑같음.

- 치우침(0~1) = 불청객이 좋아하는 땅의 몫(`tiles`, 불청객마다). 다른 땅만 넓은 것은 세지 않음
- 곱하는 배: 치우침 0이면 구역의 `min`, 1이면 `max`. 어제 소식으로 미리 알리지 않았으면 1을 넘지 않음
- 구역에 `text`가 있으면(바닷가) 그 글을 씀. 펄은 이웃의 집이라 줄이라고 말하지 않음
- 값을 바꾼 뒤에는 `python3 godot/tools/intruder_sim.py`로 끈 판과 켠 판을 견줌
- `stay`: 땅을 바꿔야 떠나는 규칙(`core/intruder_stay.gd`)의 값과 글. 스위치는 `config.json`의 `intruderStay`(`intruderLand`도 켜져 있어야 함). 끄면 걷어 내는 것으로 끝남
  - `line` 치우침이 이 아래면 떠남, `max` 줄이라고 말하는 가장 많은 칸(넘으면 걷어 내는 것으로 끝), `back` 걷어 낸 뒤 다시 오는 날, `quiet` 떠난 뒤 안 오는 날, `costUp`과 `costMax` 걷어 내는 값이 오르는 폭과 끝
  - 구역의 `spread`가 참이면(바닷가) 다시 오지 않는 대신 내버려 둔 날마다 값이 오름
  - 값을 바꾼 뒤에는 `tools/intruder_stay_sim.gd`로 걷어 내기만 하는 사람과 땅을 바꾸는 사람을 견줌
