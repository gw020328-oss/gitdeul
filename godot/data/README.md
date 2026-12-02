# data

웹 판의 내용 자료와 모델, 숫자를 고도가 읽는 자리임. 고도는 프로젝트 밖의 파일을 읽지 못해서 복사함. 주인은 G1.

| 파일 | 원본 | 어떻게 |
|---|---|---|
| `content/zones.json`, `content/species.json`, `content/news.json` | `game/demo_content/` | 복사(`python3 godot/tools/sync_data.py`). 손으로 고치지 않음 |
| `student_field.json` | `model/export/student_field.json` | 복사 |
| `config.json` | 웹 판 `game/demo/js/config.js`의 `GD.CFG` | 한 번 내보냄(`sync_data.py --js`). 규칙의 기준이 고도로 넘어간 뒤로는 이 파일만 고침 |
| `words.json` | `config.js`의 낱말(`GD.TIER`, `GD.LV`, `GD.STG` 등) | 한 번 내보냄 |
| `base.json` | `data_base.js`의 바탕 자료, `content.js`의 구역 설정(처음 땅, 걷기 시작 자리 등)과 꾸밈, `visuals.js`의 칸 높이 | 한 번 내보냄 |

- 시험(`tests/test_core_data.gd`)이 복사본과 원본이 같은지 봄. 원본을 고쳤으면 `sync_data.py`를 돌림
- 고도에서 JSON을 읽을 때는 `Num.parse_json`(숫자를 꼭 맞게 읽음, `core/README.md`)
- 자료를 고치면 `node godot/tools/golden/ref_numbers.js`로 숫자 시험의 기준 값도 다시 만듦(`tools/golden/README.md`)
