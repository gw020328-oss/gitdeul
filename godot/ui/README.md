# ui

화면. `ui.tscn`의 뿌리 UI(CanvasLayer, `ui.gd`의 `GameUi`)가 `main.tscn`에 놓여 있음. 웹 판의 관찰 수첩(UI 방향 A)을 옮김.

| 폴더 | 주인 |
|---|---|
| `ui/ui.tscn`, `ui.gd`, `layout.gd`, `ui_hit.gd`, `theme/`, `hud/`, `ai_panel/`, `dialogs/settlement/`, `dev/` | G7 |
| `dialogs/album/` | G10 |
| `dialogs/dex/`, `map/`, `settings/`, `intro/`, `year_end/`, `tutorial/`, `opening/` | G11 |

## 파일

| 파일 | 무엇 |
|---|---|
| `ui.gd` (`GameUi`) | 뿌리. 조각을 놓고, 배치나 창 크기, 입력 갈래가 바뀌면 다시 지음(`relayout`). 알림을 받아 글을 채움(`refresh`). 아침 소식, 때 바뀜, 놀람, 흔적, 도감 적힘의 알림 글(웹 판 ui.js 의 GD.on 들) |
| `layout.gd` (`UiLayout`) | 배치 하나가 PC와 폰을 고름. 글자, 단추, 패널의 크기와 노치만큼 들이기 |
| `theme/notebook_theme.gd` (`NotebookTheme`) | 웹 판 `style.css` 맨 위의 변수를 고도 테마로. 배치마다 글자 크기가 달라 코드로 지음 |
| `theme/ui_kit.gd` (`UiKit`) | 기호, 세 단계 표시, 가능성 막대, 근거 도장, 칸 견본 |
| `theme/icons/*.svg` | 웹 판 `index.html`의 기호 26개를 그대로. 흰 선이라 쓰는 쪽이 물들임 |
| `hud/top_bar.gd` | 위 띠: 화면 바꾸기(왼쪽 위), 구역, 날, 때, 돈, 잠자리, 창 단추 |
| `hud/news_box.gd` | 오늘의 소식과 손님, 불청객 |
| `hud/tool_bar.gd` | 가꾸는 화면의 도구 칸: 칸, 돌봄, 벌이, 되돌리기 |
| `hud/walk_bar.gd` | 걷는 화면: 손가락이면 큰 단추, PC면 키 안내 |
| `hud/toasts.gd` | 잠깐 뜨는 알림 |
| `hud/step_gain.gd` | 발자국을 얻는 순간(`Bus.footprint`): 발자국이 위쪽 종이로 날아가 쌓이고, 셋이 차면 "가득 찼어요". 잠깐 뒤 사라짐 |
| `ai_panel/ai_panel.gd` | AI 패널 |
| `ai_panel/land_mark.gd` (`UiLandMark`) | 예보 창의 "내 땅" 표시와 까닭 창의 줄. 글은 `core/land_learn.gd` |
| `dialogs/settlement/settlement.gd` | 오늘의 결산 창 |
| `dialogs/sheet.gd` (`UiSheet`) | 창 하나의 틀(뒤 흐림, 종이, 제목, 굴림 몸, 단추 줄). PC는 가운데, 폰은 화면을 덮는 한 장. 열린 동안 시간이 멈춤 |
| `dialogs/intro/intro.gd` | 시작 화면과 이름 짓기. 앱을 켜면 뜸(시험과 도구에서는 안 뜸). 새 판이면 쇠기러기가 반드시 오고 첫 아침을 엶 |
| `opening/opening.gd` (`UiOpening`) | 오프닝(38초, 컷 다섯). 처음 켤 때 한 번, 설정에서 다시. 끝 컷이 시작 화면으로 이어짐. 콘티와 저장을 건드리지 않는 법은 `opening/README.md` |
| `tutorial/tutorial.gd` (`UiTutorial`) | 첫 아침 여덟 차례(웹 판 tutorial.js)에 입힌 장 다섯(왼쪽 위 안내 종이, 장 진행, 단추 고리, 땅 위의 고리)과 처음 한 번 뜨는 한 줄. 폰과 PC의 말을 따로. 장과 말의 표는 `tutorial/README.md` |
| `tutorial/recap.gd` (`UiTutorialRecap`) | 첫 아침 끝의 정리 한 장(배운 것 셋, 다음에 해 볼 것 하나) |
| `tutorial/words.gd` (`UiTutorialWords`) | 첫 아침의 말과 기호의 짝을 모은 표. 장마다 배우는 기호(GLYPHS) |
| `dialogs/dex/dex.gd` | 도감. 첫 판은 들녘 일곱 종만, 구역 탭과 사진첩 탭 없음 |
| `dialogs/settings/settings.gd` | 설정: 걷는 방식(누른 곳으로 걷기, 막대), 그래픽, 소리, 둘러보는 빠르기, 이름, 첫 아침 다시 보기, 오프닝 다시 보기, 처음부터 다시 |
| `dialogs/year_end/year_end.gd` | 한 해의 끝(`Bus.year_end`가 오면 엶) |
| `dialogs/credits/credits.gd`, `credits.json` | 만든 사람과 출처. 줄은 자료 파일에서(모형의 줄은 그 파일만 고침). 이웃 이야기의 출처는 `Game.visible_species()`에서 |
| `dialogs/ending/ending.gd` | 구역 완성의 맺음(솟대, 맺는 글, 계속 가꾸기) |
| `dialogs/name_spot/name_spot.gd` | 깃든 자리에 이름 짓기 |
| `dialogs/map/map.gd` (`UiMap`) | 지도. 열린 구역만 그림과 카드로(안 열린 구역은 이름도 없음). 가기 단추 |
| `dialogs/zone_open/zone_open.gd` (`UiZoneOpen`) | 다음 구역이 열렸다는 창(웹 판 글). 지도 보기 |
| `ui_hit.gd` (`UiHit`) | 화면의 한 점 위에 누르는 UI가 있는지(손가락이 땅으로 가지 않게) |
| `dev/ui_shots.gd` | 그림 찍기 차림(`tools/shots/sets.json`의 `ui` 묶음) |

## 두 배치 (설계 6장)

| | PC | 폰 |
|---|---|---|
| 글자(기준 1080) | 본문 20, 작은 글 16 | 본문 32, 작은 글 26 |
| 누르는 것 | 높이 48 | 높이 96 |
| 위 띠 | 구역 이름, 날, 때, 돈, 화면 바꾸기에 M | 구역 기호, 날, 때, 돈. 잠자리는 해 질 녘부터 |
| AI 패널 | 오른쪽에 펼침(접을 수 있음) | 접혀 높음, 보통, 낮음의 개수만. 누르면 서랍 |
| 오늘의 소식 | 왼쪽에 펼침 | 새 기호와 온 이웃 수만. 누르면 펼침 |
| 서랍 | | 소식과 AI는 하나만 펼침 |
| 도구 칸 | 칩에 이름과 개수, 마우스를 올리면 풀이 | 칩에 이름만. 넘치면 옆으로 굴림 |
| 걷는 화면 | 아래 가운데 키 안내 | 오른쪽 아래 큰 단추(앉기, 쌍안경, 사진기가 서면 사진기) |
| 알림 | 위 띠 아래 가운데, 셋까지, 둘째 줄까지 | 위 띠 줄의 빈자리에 하나만, 첫 줄만(누르면 둘째 줄) |
| 결산 | 가운데 띄운 창(70%) | 화면을 덮는 한 장 |

- 배치는 `Game.ui_layout()`, 손가락인지는 `Game.input_kind`. 둘은 따로임(폰 배치에 마우스도 됨)
- `Game.ui_layout()`이 고르는 차례: 개발 스위치(`Game.launch_layout`, 실행할 때 `-- --phone`, 돌리는 중에는 F4) 다음 설정 `ui/layout`(pc, phone) 다음 기기(auto면 폰에서 phone, 그 밖에는 pc). 스위치는 디버그 판에서만 먹고 설정 파일에는 쓰지 않음. 시험과 그림 찍기는 `UiLayout.override_kind`를 씀(이것이 가장 먼저)
- 폰 배치를 컴퓨터에서 볼 때: `godot --path godot --resolution 1200x540 -- --touch --phone`
- 노치와 둥근 모서리: 폰에서 `DisplayServer.get_display_safe_area()`를 기준 화소로 바꿔 양옆에 같게 들임(가로가 두 방향으로 돌아도 자리가 뛰지 않게)
- 시험과 찍기는 사람의 설정 파일을 건드리지 않게 `UiLayout.override_kind`, `override_insets`를 씀

## 다른 화면이 부르는 것

```gdscript
var ui: GameUi = get_tree().get_first_node_in_group("game_ui")
ui.register_screen("dex", func(): ...)   # G11: 올리면 위 띠에 단추가 생김
ui.open_screen("dex")
ui.open_settlement(false)                 # 잠자리(Z)와 같음
UiHit.blocks(get_tree(), pos)             # 이 점 위에 누르는 UI가 있는가(G3, G4)
```

- 창(결산 등)은 그룹 `ui_modal`에 넣음. 열린 동안 화면 바꾸기가 막힘(G4의 `WalkSwitch`)
- 패널은 바탕까지 `MOUSE_FILTER_STOP`이라 마우스는 패널에서 멈춤. 손가락은 고도가 3D 쪽까지 내려보내므로 땅을 쓰는 쪽이 `UiHit`으로 거름
- 이 판에 든 것은 G1의 `Game` 한 곳에서만 읽음: 구역 `Game.visible_zones()`(화면 쪽 줄임 `GameUi.shown_zone_ids()`), 이웃 `Game.visible_species()`(`GameUi.shown_species(구역)`), 지도 `Game.has_map()`, 처리방침과 지원 주소 `Game.release.privacy_url`, `support_url`(비면 설정에 줄이 안 나옴). `Game.content.zones`, `allsp`, `state.z`를 바로 돌지 않음
- 맺음: `Game.zone_completed(구역)`이 오면 `Game.ending_shown`이 거짓일 때만 띄움. "계속 가꾸기"로 닫으면 `Game.ending_seen`. 이어 하기에서 완성됐는데 안 본 맺음이 있으면 다시 띄움. 글은 `Game.release.ending_title`, `ending_text`가 채워져 있으면 그것, 비면 웹 판 글("겨울 들녘을 완성했어요", "어려운 발길의 이웃이 모두 깃들었어요. …")
- 길잡이(`Game.request_plan`, GD-46에 "계획 세우기"를 고침): 예보 창에서 이웃을 고르면 단추 하나. 들녘의 일곱 종만이고, 이미 높음이거나 모름이거나 첫 아침 안내 중이면 없음. 부르는 이웃의 문헌 방향이 좋은 땅만 권함(`config.json`의 `guide.literature`). 3칸으로 찾고 막대가 오르는 길이 없으면 4, 5칸으로 스스로 넓힘. 그래도 없으면 점수가 가장 많이 오르는 답. 길이 있으면 예보 창이 접히고 할 일 카드(`ui/tutorial/guide.gd`)가 위에 뜸. 판은 어두워지고 바꿀 칸만 밝게 남으며 손가락(`ui/tutorial/hand.gd`)이 다음 칸을 짚음(`modes/tend/tend_plan.gd`). 도구는 저절로 들리고, 같은 땅의 다른 칸을 칠해도 하나로 침(`plan_steps.gd`). 다 하면 "다 됐어요"가 2.4초 뒤 저절로 닫힘. 길이 없으면 단추 자리에 까닭 한 줄. 글은 `plan_look.gd`에 모음. 한 번에 발자국 하나를 씀(`core/guide_steps.gd`, 단추에 가진 수). 길이 없거나 막대가 오르지 않는 답이면 쓰지 않고, 그날 이미 연 이웃은 "이어 하기"로 공짜. 발자국이 없으면 단추가 흐려지고, 누르면 얻는 법 한 줄과 걷기 단추(노드 GuideWalk). 상태는 `ui.state.plan`에 있어 화면 틀을 다시 지어도 이어지고, `ai.close_guide()`가 닫고 `ai.drop_plan()`이 상태만 걷음. 지금은 들녘만이지만, 다른 구역은 `ai.start_guide(구역, 이웃, {moves: [{from, to, n}]})`에 답만 넣으면 같은 화면이 돎(단추와 답을 찾는 셈은 붙이는 쪽의 몫. 시험 `test_ui_plan_other_zone.gd`)
- 네 구역 판: 들녘을 완성하면 "봄 냇가가 열렸어요" 창이 먼저 뜨고, 닫으면 구역의 맺는 창("겨울 들녘을 완성했어요"). 판 전체의 맺는 글("보호구역이 자리 잡았어요")은 네 구역이 다 완성된 뒤에만(`Game.release.ending_title`). 구역 맺음 제목은 받침에 맞춰 을/를을 고름(웹 판은 늘 "을"이라 "봄 냇가을"이 됨)
- 들녘만 하던 1.0.0 저장을 이어 할 때 규칙이 연 구역(`Game.opened_on_load`)은 "이어 하기" 뒤에 열렸다는 창으로 한 번 알리고 비움(`GameUi.announce_opened_on_load`)
- 시작 화면, 한 해의 끝, 맺음, 이름 짓기는 내용만큼의 작은 창(`UiSheet.compact`)이라 뒤의 들녘이 보임
- 창이 열려 있으면 다음 창은 그 뒤에 뜸(`GameUi.queue_sheet`)
- 지도: `Game.has_map()`이 참이면 창 이름이 올라오고, 열린 구역이 둘 이상이고 첫 아침이 끝났을 때 위 띠의 단추와 T 키가 들음(`GameUi.map_available`). 열린 구역은 `GameUi.open_zone_ids()`(이 판에 든 구역 가운데 열린 것). 지도, 도감의 구역 갈래, 결산의 다른 구역 줄이 이것만 씀
- 구역 넘어가기 `GameUi.go_zone(구역)`: 덮는 막(구역 기호와 이름), `Game.sim.set_zone`, World가 아직 그 구역이 아니면 `World.build`, "…에 왔어요" 알림, 막 걷기
- AI 패널: "모름" 뒤 세 문장 자리(`Unknown`)와 절충 한 줄 자리(`Tradeoff`). 규칙에 `unknown_detail(구역, 이웃, 칸 수)`({similar, why, source}), `tradeoff(구역, 이웃, 칸 수)`가 서면 채워짐
- 뺀 것: 사진첩, 안 열린 구역의 이름과 잠긴 칸, "준비 중". 웹 판의 설정에 있던 파일 내보내기와 "이 데모에 대하여"도 뺌
- 첫 아침의 여덟째 차례는 웹 판이 지도(T)를 열게 했지만 지도가 없어, 세 단계(들름, 머묾, 깃듦)를 말하고 정리 한 장을 닫으면 끝남(GD-46)
- 첫 아침의 글은 PC, 손가락(누른 곳으로 걷기), 막대 셋으로 나눠 둠(`UiTutorialWords.LINES`). 단추의 자리와 모양이 배치마다 다른 줄(벌이, 예보, 잠자리)은 화면 배치(폰, PC)로 고름. 걷는 화면이 3인칭이라 "가운데 점" 대신 "화면 가운데"
- 글꼴은 `tools/fonts/README.md`. 파일이 없으면 시스템 글꼴

## 임시로 해 둔 것

- `GameUi._quiet_dev_bars()`: G4의 개발용 단추와 화면 바꾸기 단추를 장면 안에서 숨김(파일은 건드리지 않음). G4가 끄는 스위치를 두면 지움. 시험 달리개 아래에서는 하지 않음(그 시험들이 자기 단추를 누름). G3의 개발용 띠는 처음부터 꺼져 있음(`set_dev_bar`)
- 도구 칸은 가꾸는 화면의 `set_tool_dict({t, id})` 하나로 도구를 듦(같은 것을 다시 고르면 `{}`)
- 찍기 도구의 `UI.show_screen` 자리: G8의 시험이 "없음"을 기대해서 이름을 `open_screen`으로 둠. 찍기는 `setup` 스크립트(`dev/ui_shots.gd`)로 함

## 확인

```bash
godot/tools/check.sh --only=ui
```

```bash
python3 godot/tools/shots/run.py --set=ui --out=/절대/자리
```

- `tests/test_ui_layout.gd`: 폰 1200x540, 1280x720(노치 흉내), PC 1920x1080, 1280x720에서 조각이 안전 영역 안이고 서로 겹치지 않음, 가장 작은 글자와 단추 높이, 잘린 글 없음, 손가락과 PC로 바꾸면 단추와 안내가 바뀜
- `tests/test_ui_tutorial_steps.gd`: 첫 아침의 장 다섯(장 진행, 안내 종이의 자리와 두 줄, 고리, 예보 장, 정리 한 장), 건너뛰기 두 번, 옛 저장
- `tests/test_ui_first_path.gd`: 처음 온 사람이 밟는 길 여덟 차례를 폰 배치(1200x540, 노치 흉내)에서. 건너뛰기, 처음 한 번 한 줄, 도감 일곱 종, 설정의 걷는 방식, 한 해의 끝, 다른 구역과 "준비 중"이 안 보임, 화면 글자 수(첫 아침 66, 결산 340, 도감 421 안)
- `tests/test_ui_release_text.gd`: 스크립트의 글, 첫 판 구역의 내용 자료, 끝까지 놀며(어려운 발길 셋이 깃들어 구역 완성) 화면과 알림에 나온 글에서 다른 구역 이름과 "준비 중"이 0건. 맺음, 출처 화면, 처리방침 줄, 손님 안내
- `tests/test_ui_map.gd`: 한 구역 설정이면 지도가 없음, 네 구역 설정이면 열림 창, 지도, 넘어가기, 구역마다 위 띠 기호와 도구 칸과 AI 패널과 도감이 바뀜, 네 크기에서 지도와 열림 창과 도감이 화면 안
- `tests/test_ui_plan.gd`: 들녘의 일곱 종에서 카드의 할 일과 밝은 칸이 답과 같은가, 길이 없는 까닭마다 한 줄, 냇가와 숲과 바닷가에는 없음, 네 크기에서 카드가 넘치거나 겹치지 않음. `tests/test_ui_plan_steps.gd`: 칠한 칸 짝짓기, 눌러서 다 하기, 되돌리기, 닫기, 움직임 줄이기, 모자란 돈, 발자국이 없을 때와 얻을 때. 규칙은 `tests/test_core_guide_steps.gd`. 그림 묶음 `plan`(누르기 전, 시작, 하나 칠함, 다 함, 길 없음, 발자국 없음. PC와 폰)
- `tests/test_ui_zones.gd`: 모두 열림 판에서 지도의 가기 단추로 냇가, 숲, 바닷가, 들녘을 차례로 옮기고, 구역마다 위 띠의 이름과 철과 기호, AI 판단 표의 이웃, 칸 고르기의 땅 종류, 도감, 오늘의 소식, 물꼬 길잡이가 그 구역 것인지 봄. 그림 묶음 `zones4`는 게임 상태의 구역을 `Game.sim.set_zone`으로 옮긴 가꾸는 화면(PC, 폰, AI 표와 소식을 편 채)
- `tests/test_ui_panels.gd`: 결산 줄이 `Game.sim.settlement()`와 같고 덧붙이는 말이 웹 판 `ui.js`에 있음, AI 패널의 단계와 까닭이 규칙과 같음, 살펴보는 중, 귀띔 칩, 도구 칸과 되돌리기, 알림

## 이웃의 얼굴 그림이 틀에 드는 길 (GD-46)

`theme/sp_portrait.gd`(UiPortrait)는 모든 종을 idle 몸짓의 꼭짓점으로 재어 같은 여백(긴 쪽이 틀의 88%)으로 맞춤. 종마다 한 번만 셈함. 모형의 키와 길이(`gd_height`, `gd_length`)는 틀에 쓰지 않음(든 고개와 귀, 집게발이 넘침). 시험은 `tests/test_ui_portrait_frame.gd`, 서른여섯 종을 모은 그림과 가장자리 화소 세기는 `portraits` 묶음(`ui/dev/portrait_shots.gd`).
