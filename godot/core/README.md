# core

규칙. 웹 판의 `util.js`, `config.js`, `content.js`, `state.js`, `rules.js`, `field_model.js`, `sim.js`를 옮긴 곳임. 노드에 기대지 않는 클래스(RefCounted)라 화면 없이 돎. 웹 판과 글자까지 같은 답을 냄(아래 "같은 답인지").

- 주인: G1(규칙 옮기기). `game.gd`의 규칙 쪽도 G1
- 함께 쓰는 파일: `bus.gd`(알림 목록). 통합 차례에서만 고침. 새 알림이 필요하면 보고에 바라는 줄을 적음
- `settings.gd`(기기 설정)와 `quality.gd`(품질 단계)는 G0이 만듦
- 자동 로드는 `Bus`(bus.gd)와 `Game`(game.gd) 둘뿐임. 더 늘리지 않음
- 시험: `tests/test_core_*.gd`

## 파일

| 파일 | 클래스 | 웹 판 | 무엇 |
|---|---|---|---|
| `num.gd` | `Num` | `util.js` 일부 | 32비트 셈, `hash_str`, `js_round`, `js_str`, `js_json`, `parse_json`, `stable_sort`, `truthy` |
| `rng.gd` | `Rng` | `U.rng` | 씨앗 난수(mulberry32) |
| `js_math.gd` | `JsMath` | `Math.sin`, `Math.cos` | 웹 판과 끝자리까지 같은 사인, 코사인(흔적 자리에만 씀) |
| `text.gd` | `Text` | `U.josa`, `U.joinNames` | 조사, 이름 잇기 |
| `hex.gd` | `Hex` | `GD.hex` | 육각 칸의 셈 |
| `cfg.gd` | `Cfg` | `GD.CFG`, 낱말 | `data/config.json`, `data/words.json` |
| `content.gd` | `Content` | `content.js`, `data_base.js`, `visuals.js`의 칸 높이 | 구역과 종 |
| `store.gd` | `Store` | `state.js` | 지금 판(S)과 저장 |
| `field_model.gd` | `FieldModel` | `field_model.js` | 겨울 들녘의 학생 모델, 판단 창구 |
| `rules.gd` | `Rules` | `rules.js` + `FM.install` | AI 판단(점수, 단계, 설명, 귀띔) |
| `sim.gd` | `Sim` | `sim.js` | 하루의 흐름과 게임 규칙 |
| `game.gd` | 자동 로드 `Game` | `GD`, `main.js`의 시작 | 지금 판을 쥐고, 규칙의 알림을 `Bus`로 넘김 |

## 화면 쪽이 부르는 것 (G2, G3, G4, G6, G7, G10, G11)

화면 쪽은 자동 로드 `Game`만 봄. 규칙 클래스를 직접 만들지 않음.

판과 시작

```gdscript
Game.state            # 지금 판(웹 판 GD.S). Dictionary. 꼴은 웹 판과 같음(아래 "상태의 꼴")
Game.content          # Content(웹 판 GD.ZONES, GD.SP 등)
Game.sim              # Sim(웹 판 GD.sim)
Game.rules            # Rules(웹 판 GD.rules)
Game.store            # Store(웹 판 GD.state)
Game.cfg              # 웹 판 GD.CFG (data/config.json)
Game.has_save()       # 이어 할 저장이 있는가(첫 화면의 "이어 하기")
Game.new_game("지킴이", "보호구역")   # 새 판. 아침이 오고 시간이 흐름
Game.continue_game()  # 저장에서 이어 함
```

켤 때 Game이 저장(`user://save.json`)을 읽어 둠. 다만 `--script`로 도는 시험과 도구(찍기 등)에서는 사람의 저장을 읽거나 쓰지 않고 늘 새 판임(`Game.store.disabled`). 첫 화면이 위의 둘 가운데 하나를 부르면 `state.started`가 참이 되고 `Game._process`가 시간(`sim.tick`)을 흘림. 저장은 바뀐 뒤 0.8초에 한 번 씀(창을 닫거나 앱을 뒤로 보낼 때는 곧바로).

내용(읽기만 함)

```gdscript
var z: Dictionary = Game.content.zone("field")   # 구역 하나
z.tiles, z.tile["paddy"], z.items, z.item["sign"], z.paintTiles, z.base, z.species, z.hard, z.cfg.spawn
var sp: Dictionary = Game.content.sp["crane"]     # 종 하나: name, zone, tier, kind, dayPart, hidden, traces, stages, likes, story
Game.content.allsp                                # 모든 종(이름표 차례)
Game.content.intruder["bass"]                     # 불청객
Game.content.words.LV                             # ["낮음", "보통", "높음"] 등(웹 판 GD.TIER, GD.LV, GD.STG, GD.TRACE, GD.BASIS, GD.KEEPER)
Game.content.vis_h("riffle")                      # 칸의 높이(웹 판 GD.vis.tile(id).h). 땅을 그리는 높이는 G2의 것
```

- 칸 하나에는 `money`, `fixed`, `decor`가 늘 있음(웹 판은 없으면 거짓). 아이템 하나는 `placeOn`, `does`, `kind`

규칙 부르기(웹 판 이름의 밑줄 소문자)

| 웹 판 | 고도 | 답 |
|---|---|---|
| `SIM.phase()` | `Game.sim.phase()` | `{id, name, until}` |
| `SIM.phaseStart(id)` | `Game.sim.phase_start(id)` | 초 |
| `SIM.canSleep()` | `Game.sim.can_sleep()` | |
| `SIM.speed`, `SIM.paused`, `SIM.clockMax` | `Game.sim.speed`, `.paused`, `.clock_max`(없으면 -1) | |
| `SIM.stage(id)` | `Game.sim.stage(id)` | 0 처음, 1 들름, 2 머묾, 3 깃듦 |
| `SIM.visible(z, id)`, `SIM.canRecord(z, id)` | `visible`, `can_record` | |
| `SIM.apply(z, key, tool)` | `Game.sim.apply("field", "0,0", {"t": "tile", "id": "marsh"})` | `{ok, msg, sub, keys, left}`. tool의 t는 tile, item, small, decor |
| `SIM.tileCost`, `SIM.itemCost`, `SIM.itemOpen` | `tile_cost`, `item_cost`, `item_open` | |
| `SIM.expand(z)`, `SIM.expandCost(z)` | `expand`, `expand_cost`(없으면 null) | |
| `SIM.watched(id)`, `SIM.spooked(id)` | `watched`, `spooked` | 처음이면 true |
| `SIM.record(id)` | `record` | `{sp, k, gain, events, name}` |
| `SIM.nameSpot(id, name)` | `name_spot` | 지은 이름 |
| `SIM.findTrace(z, i)`, `SIM.pickTrash(z, i)` | `find_trace`, `pick_trash` | |
| `SIM.answerGuest(z, take)`, `SIM.guestHitPreview(z)`, `SIM.fixIntruder(z)` | `answer_guest`, `guest_hit_preview`, `fix_intruder` | |
| `SIM.settlement()` | `settlement` | `{rows: [[무엇, 그래서]], tomorrow, money, moneyDelta}` |
| `SIM.nextMorning()` | `next_morning` | `"morning"` 또는 `"yearEnd"`. yearEnd면 결산을 보인 뒤 `new_year()` |
| `SIM.yearSummary()`, `SIM.newYear()` | `year_summary`, `new_year` | |
| `SIM.setZone(z)`, `SIM.openZones()`, `SIM.levels(z)`, `SIM.ensureHere(z, id)` | `set_zone`, `open_zones`, `levels`, `ensure_here` | |
| `SIM.tick(dt)` | `Game`이 장면마다 부름 | |
| `RL.counts(z)` | `Game.rules.counts("field")` | 칸 종류별 개수. 아이템은 `"@sign"` |
| `RL.score`, `RL.level`, `RL.stayScore`, `RL.unknown`, `RL.silent`, `RL.why`, `RL.parts`, `RL.care` | `score`, `level`, `stay_score`, `unknown`, `silent`, `why`, `parts`, `care` | |
| `RL.unknownSp`, `RL.uncertainSp` | `unknown_sp`, `uncertain_sp` | 들녘 7종만 참이 될 수 있음 |
| `RL.explain(z, id, n)` | `Game.request_explain(z, id)` | 아래 "AI 패널의 설명" |
| `RL.hint`, `RL.hintText`, `RL.conflict` | `hint`, `hint_text`, `conflict` | |

AI 패널의 설명(무거운 셈, 설계 10장)

```gdscript
Game.explain_ready.connect(func(zone_id, species_id, text): ...)   # 글이 옴
Game.explain_busy.connect(func(zone_id, species_id): ...)          # "살펴보는 중"을 보임
Game.request_explain("field", "swan")
```

- 같은 칸 개수의 판은 답을 기억함. 기억한 답이 있으면 `explain_ready`가 곧바로(같은 장면에서) 옴
- 없으면 `explain_busy`를 먼저 보내고, 무거운 셈(기록 범위 거리, 귀띔)을 따로 도는 일(WorkerThreadPool)에서 돌린 뒤 다음 장면들에서 `explain_ready`를 보냄. 글은 바로 셈한 것과 같음(`tests/test_core_hint.gd`)
- 이 컴퓨터(M5)에서 기억 없이 설명 한 번: 가운데 1.8ms, 가장 김 20.9ms(큰고니). 들녘 판 1,764번 가운데 63번이 한 장면(16ms)을 넘음. 폰은 몇 배 느릴 것으로 봄
- `Game.rules.explain(z, id, n)`을 바로 불러도 같은 글이 나오지만 화면이 멈출 수 있음. 화면 쪽은 `request_explain`을 씀
- `sim.record()`(도감에 적기)는 그 자리에서 `why`를 셈함(학생 모델의 모자란 것, 이 컴퓨터에서 수 ms)

알림

규칙이 보내는 것은 `Game`이 같은 이름의 `Bus` 알림으로 넘김: `Bus.land`, `objects`, `actors`, `phase`, `night_end`, `morning`, `year_end`, `zone`, `watched`, `record`, `trace`. 웹 판 `GD.emit`과 같은 때에 감. 웹 판에서 화면이 보내던 것(`walk_state`, `sit`, `binoc`, `ui`, `toast` 등)은 화면 쪽이 보냄.

## 이번에 내는 판 (G15)

설정은 `data/release.json` 한 곳이고 `core/release.gd`(`Release`)가 읽음. `on`이 거짓이거나 파일이 없으면 "모두 열림"이고 규칙은 웹 판과 같음.
지금(12월 6일, 규원이 정함)은 네 구역 판: 처음에는 겨울 들녘만 열리고, 어려운 발길이 깃들면 봄 냇가, 여름 숲, 가을 바닷가가 차례로 열림. 들녘만 담았던 TestFlight 1.0.0의 설정은 `tests/fixtures/core/release_first.json`(시험이 그 스위치를 지킴).

| 열쇠 | 지금 | 1.0.0 | 무엇 |
|---|---|---|---|
| `on` | true | true | 판 설정을 씀 |
| `zones` | 네 구역 | ["field"] | 이 판에 든 구역 |
| `unlockNext` | true | false | 어려운 발길이 깃들면 다음 구역이 열리는 길(이 판에 든 구역까지만) |
| `map` | true | false | 지도 창 |
| `album` | false | false | 사진첩 창(고도 판에 아직 없음) |
| `about` | 겨울 들녘, 봄 냇가, 여름 숲, 가을 바닷가의 이웃 서른여섯 종과 함께하는 보호구역 | 겨울 들녘의 이웃 일곱 종과 함께하는 보호구역 | 설정의 "이 앱에 대하여". 종 수는 시험이 Content와 견줌 |
| `ending.title`, `ending.text` | 보호구역이 자리 잡았어요, "" | 같음 | 판 전체의 맺는 글. 이 판의 구역이 모두 완성된 뒤에만 `Game.release.ending_title`이 이 글을 돌려주고, 그 전에는 빈 글(그래서 구역 하나의 완성은 웹 판의 구역 맺음 글) |
| `privacyUrl`, `supportUrl` | "" | "" | 개인정보 처리방침과 지원 주소. 아직 정해지지 않음. 비면 화면에 그 줄을 보이지 않음 |

화면 쪽이 부르는 것

```gdscript
Game.release                    # Release. .on, .zones, .map, .album, .about, .ending_title, .ending_text, .privacy_url, .support_url
Game.visible_zones()            # 이 판에 든 구역. 구역의 목록은 늘 이것으로(열린 것만 보이려면 Game.sim.open_zones())
Game.visible_species()          # 이 판에 든 이웃(구역 차례, 구역 안은 어려운 발길부터)
Game.has_map()                  # 지도 창을 둘지
Game.zone_completed.connect(func(zone_id): ...)   # 구역 하나의 완성(어려운 발길이 모두 깃듦). 솟대와 구역 맺음
Game.all_completed.connect(func(): ...)           # 이 판에 든 구역이 모두 완성됨(판 전체의 맺음). zone_completed 바로 뒤
Game.all_zones_done()           # 모두 완성됐는가
Game.is_zone_done("field")      # 그 구역이 완성됐는가
Game.ending_shown("field")      # 맺는 창을 이미 보였는가
Game.ending_seen("field")       # 맺는 창을 닫을 때 부름(저장에 남아 다시 뜨지 않음)
Game.opened_on_load             # 저장을 읽을 때 설정에 맞춰 연 구역(들녘만 있던 1.0.0의 저장에서 냇가 등). 화면이 "열렸어요"를 알릴 수 있음
```

- `Game.content.zones`, `Game.content.allsp`, `Game.state.z`에는 네 구역과 서른여섯 종이 늘 있음(상태의 꼴과 저장을 웹 판과 같게 두려고). 화면은 위의 것으로 거름
- 다음 구역이 열리면 `Bus.record`의 `events`에 `{open}`이, 구역 완성은 `{done}`이 옴(웹 판과 같음)
- 저장을 읽을 때(`Sim.fit_release`): 이 판에 없는 구역은 닫고, 깃든 어려운 발길이 있는데 다음 구역이 닫힌 판(1.0.0)은 그 구역을 열고 그날의 이웃을 정함
- 판 설정으로 구역 완성까지 며칠 걸리는지: `godot --headless --no-header --path godot --script res://tools/balance_sim.gd -- 120 --release`(설정에 든 구역마다 그 구역만 가꾸는 사람으로 셈)

## 상태의 꼴 (Game.state)

웹 판 `GD.S`와 같음. 저장 파일(`user://save.json`)은 이것을 웹 판 `JSON.stringify`와 바이트까지 같게 쓴 것이고, 웹 판에서 내보낸 저장을 그대로 읽음.

```text
v 1, zone, mode, year, day, clock(초), money, started, keeper, park, tut{done, step}, seen{}, settings{quality, sound, autoChecked, look},
flags{careOpen, allOpen, opened_<구역>}, comfort{종: 0~100}, met{}, rec{종: 0~3}, recInfo{종: [...]}, traceRec{}, names{종: {zone, cell, name, y, d}},
settledOn{}, firstDay{}, photo{lens, use, n, alb}, house{wall}, today{...}, annals[], tally{}, watchedYesterday
z.<구역>: open, done, rings, tiles{"q,r": 칸}, items{"q,r": {아이템: 1}}, stock{}, sold{}, decor{}, here{종: {cell, away}},
          traces[{sp, type, what, cell, x, z, found}], trash[{cell, x, z, got}], guest{state}, intruder{id, days}, hardCame, cleaned
```

- 숫자는 JSON에서 읽으면 모두 실수(3은 3.0). 글에 넣을 때는 `Num.js_str`(3.0을 "3"으로), 배열의 번호로 쓸 때는 `int()`
- 사진 그림은 게임 저장과 따로 둠(G10, 설계 9장)

## 웹 판에서 옮길 때 지킬 것 (설계 4장)

- 나눗셈은 실수로(`/ 2.0`). 정수끼리는 몫만 남음
- 반올림은 `Num.js_round`(고도 `round(-2.5)`는 -3)
- 숫자를 글로는 `Num.js_str`. 고도 `str(3.0)`은 "3.0", `str(0.1+0.2)`는 "0.3", `String.num_scientific`도 3,530개 가운데 35개가 가장 짧지 않음
- JSON 읽기는 `Num.parse_json`(고도 `JSON.parse`는 숫자를 18자리에서 자름. 학생 모델의 0.001081081081081081이 5 ulp 다름)
- 같은 값의 차례가 중요한 정렬은 `Num.stable_sort`(고도 `sort_custom`은 안정 정렬이 아님)
- 자바스크립트에서 없는 열쇠는 거짓. 고도에서 없는 열쇠를 `d.x`로 읽으면 오류라 `d.get("x")`와 `Num.truthy`를 씀
- 상수 `-0.0`은 같은 함수의 `0.0`과 한 자리로 모임(고도의 상수 모음). -0이 필요하면 셈으로 만듦
- 사인, 코사인은 `JsMath.sin_`, `JsMath.cos_`(규칙에 닿는 곳만). 그리는 쪽은 고도의 것을 써도 됨

## 같은 답인지 (끝 기준)

| 무엇 | 어떻게 | 결과(12월 2일) |
|---|---|---|
| 난수 첫 만 개 | `tests/test_core_num.gd`(씨앗 아홉) | 같음 |
| 금본 비교 | `tools/golden/README.md`. 네 구역, 세 사람, 씨앗 열 개, 84일 | 10,080줄이 글자까지 같음 |
| 균형 모의 표 | `diff <(node game/demo/tools/balance_sim.js) <(godot --headless --no-header --path godot --script res://tools/balance_sim.gd)` | 한 글자도 다르지 않음 |
| 판단 창구 다섯 판 | `tests/test_core_judge.gd` | 같음 |
| 귀띔 시간과 따로 돌리기 | `tests/test_core_hint.gd` | 큰고니가 16ms를 넘음. 따로 도는 길이 같은 글을 냄 |

확인 명령(`godot/tools/check.sh`)에는 금본 비교의 작은 판(씨앗 하나, 30일, sha256)이 들어 있음(`tests/test_core_golden.gd`).
