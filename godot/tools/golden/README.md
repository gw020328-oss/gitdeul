# golden (금본 비교)

웹 판의 규칙을 고도로 옮긴 것이 글자까지 같은 답을 내는지 견주는 도구임(설계 4장, 일 G1). 주인은 G1.

웹 판은 읽기만 함. Node(웹 판 쪽)와 Python(견주기)이 있어야 함. 고도 쪽만 보는 작은 판은 확인 명령(`godot/tools/check.sh`)에 들어 있어 Node 없이 돎.

## 날마다의 상태 (끝 기준 2)

네 구역, 세 사람(꾸준히, 이틀에 한 번, 아무것도), 씨앗 열 개, 84일. 한 줄은 그날 저녁의 결산, 다음 아침의 상태 전체(저장되는 JSON), 종마다의 점수(64비트 16진수), AI 패널의 설명임.

```bash
node godot/tools/golden/dump_web.js --out=/tmp/golden_web
```

```bash
godot --headless --no-header --path godot --script res://tools/golden/dump.gd -- --out=/tmp/golden_godot
```

```bash
python3 godot/tools/golden/diff.py /tmp/golden_web /tmp/golden_godot
```

- 이 컴퓨터(M5)에서 웹 판 12초, 고도 판 47초. 파일 열둘, 10,080줄, 약 160MB
- 일부만: `--zones=field --policies=diligent --seeds=0-2 --days=30`
- 다르면 diff.py가 처음 다른 날과 값의 자리(예: `S.z.field.trash[1].x`)와 두 값을 보임

## 균형 모의 표 (끝 기준 3)

```bash
diff <(node game/demo/tools/balance_sim.js) <(godot --headless --no-header --path godot --script res://tools/balance_sim.gd)
```

`--no-header`를 빼면 고도가 첫 두 줄에 판 번호를 찍음(표는 같음). 고도 쪽은 약 44초.

## 시험이 읽는 기준 값 (tests/fixtures/core/)

웹 판이나 자료가 바뀌면 다시 만듦. 만든 뒤 `godot/tools/check.sh`.

| 스크립트 | 만드는 것 | 무엇 |
|---|---|---|
| `ref_numbers.js` | `numbers.json` | 난수 첫 만 개(씨앗 아홉), 해시, 반올림, 숫자를 글로, JSON 글, 사인과 코사인, 자료 파일의 숫자(끝 기준 1) |
| `ref_judge.js` | `judge.json` | 판단 창구 다섯 판(`model/connect/judge_check.js`의 판, 끝 기준 4) |
| `ref_save.js` | `web_save.json`, `web_save_check.json` | 웹 판에서 내보낸 저장과, 불러와 하루 뒤의 상태 |
| `dump_web.js --sha=godot/tests/fixtures/core/golden_days.json --seeds=5 --days=30` | `golden_days.json` | 금본 비교의 작은 판 |

## 그 밖

- `web.js`: 웹 판의 규칙 파일을 화면 없이 불러옴(balance_sim.js와 같은 차례)
- `export_data.js`: 웹 판 `config.js` 등을 `godot/data/`의 JSON으로 내보냄(`python3 godot/tools/sync_data.py --js`가 부름. 일회용)
- `driver.gd`: 모의 속 사람(균형 모의와 금본 비교가 함께 씀)

## 옮기며 찾은 어긋남

- 고도의 JSON 읽기가 숫자를 18자리에서 자름: `Num.parse_json`이 꼭 맞게 다시 셈
- `String.num_scientific`이 가장 짧은 자릿수가 아닐 때가 있음, `String.num(x, 0)`이 큰 정수의 끝자리를 틀림: `Num.js_str`을 직접 짬
- `Math.round(-0.5)`는 -0. 고도는 상수 `-0.0`과 `0.0`을 한 자리로 모음
- 웹 판(V8)의 `Math.sin`, `Math.cos`는 fdlibm을 clang이 FMA로 묶은 것이고 맥의 libm과 끝자리가 다름(흔적과 폐비닐의 자리): `JsMath`
