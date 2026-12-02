# ui

화면. `ui.tscn`의 뿌리 UI(CanvasLayer, `ui.gd`의 `GameUi`)가 `main.tscn`에 놓여 있음. 웹 판의 관찰 수첩(UI 방향 A)을 옮김.

| 폴더 | 주인 |
|---|---|
| `ui/ui.tscn`, `ui.gd`, `layout.gd`, `ui_hit.gd`, `theme/`, `hud/`, `ai_panel/`, `dialogs/settlement/`, `dev/` | G7 |
| `dialogs/album/` | G10 |
| `dialogs/dex/`, `map/`, `settings/`, `intro/`, `year_end/`, `tutorial/` | G11 |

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
| `ai_panel/ai_panel.gd` | AI 패널 |
| `dialogs/settlement/settlement.gd` | 오늘의 결산 창 |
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
- 한 해의 끝 창(G11)이 `register_screen("year_end", ...)`로 올라오기 전까지는 결산 뒤 바로 새 해로 넘어가고 알림만 띄움
- 글꼴은 `tools/fonts/README.md`. 파일이 없으면 시스템 글꼴

## 임시로 해 둔 것

- `GameUi._quiet_dev_bars()`: G3의 개발용 도구 띠와 G4의 개발용 단추, 화면 바꾸기 단추를 장면 안에서 숨김(파일은 건드리지 않음). 그 세션들이 끄는 스위치를 두면 지움. 시험 달리개 아래에서는 하지 않음(그 시험들이 자기 단추를 누름)
- 찍기 도구의 `UI.show_screen` 자리: G8의 시험이 "없음"을 기대해서 이름을 `open_screen`으로 둠. 찍기는 `setup` 스크립트(`dev/ui_shots.gd`)로 함

## 확인

```bash
godot/tools/check.sh --only=ui
```

```bash
python3 godot/tools/shots/run.py --set=ui --out=/절대/자리
```

- `tests/test_ui_layout.gd`: 폰 1200x540, 1280x720(노치 흉내), PC 1920x1080, 1280x720에서 조각이 안전 영역 안이고 서로 겹치지 않음, 가장 작은 글자와 단추 높이, 잘린 글 없음, 손가락과 PC로 바꾸면 단추와 안내가 바뀜
- `tests/test_ui_panels.gd`: 결산 줄이 `Game.sim.settlement()`와 같고 덧붙이는 말이 웹 판 `ui.js`에 있음, AI 패널의 단계와 까닭이 규칙과 같음, 살펴보는 중, 귀띔 칩, 도구 칸과 되돌리기, 알림
