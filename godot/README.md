# 깃들 고도 판

깃들을 고도 4.7.2로 옮기는 프로젝트임. 내는 자리는 PC(맥, 윈도우)와 폰(아이폰, 안드로이드) 둘이고, 한 프로젝트에서 둘 다 나감. 설계는 `docs/엔진_옮기기/`에 있음(`설계.md`가 본문, `일_나누기.md`가 일 G0~G14). 웹 판(`game/`)은 얼려 두고 발표의 뒷받침과 규칙 옮기기의 기준으로만 씀.

날마다 확인하는 곳은 이 컴퓨터의 PC 판임. 화면 없는 시험, PC 창(1920x1080), 폰 크기 창(1200x540)의 셋으로 봄. 실제 폰 확인은 폰 길이 열린 뒤에 함.

## 처음 한 번

고도 4.7.2가 있어야 함(맥은 `brew install --cask godot`, 명령은 `godot`). 다른 판이면 `.import`와 `.uid`가 다르게 다시 쓰여 다른 세션과 부딪힘.

작업 사본마다 처음 한 번 가져오기를 돌림. 가져오기 캐시(`godot/.godot/`)는 저장소에 없어서, 이것을 하지 않으면 `class_name`이 안 보이고 glb가 안 열림.

```bash
godot --headless --path godot --import
```

## 확인 명령

고친 뒤, 커밋 전에 늘 이것 하나를 돌림. 가져오기와 시험 전부를 돌리고 하나라도 걸리면 1로 끝남.

```bash
godot/tools/check.sh
```

- 걸리는 것: 가져오기나 시험의 종료 코드가 0이 아님, 출력에 `SCRIPT ERROR`, `Parse Error`, `ERROR:` 줄이 있음, 달리개의 마지막 줄(`결과:`)이 없음
- 마지막 조건이 있는 까닭: 구문 오류로 시험 달리개가 아예 돌지 못하면 고도는 0으로 끝남(G0이 실제로 봄). `godot --headless --path godot --script res://tests/run.gd`만 돌리면 이것을 놓침
- 시험 일부만: `godot/tools/check.sh --only=core`(파일 이름에 core가 든 것)
- 출력 전체는 `godot/.godot/check.log`
- 맥이 아닌 곳(윈도우, 리눅스)에서는 맥 전용 시험이 실패가 아니라 건너뜀으로 끝나고, 건너뛴 수가 `결과:` 줄 맨 끝에 `, 건너뜀 N`으로 붙음(맥에서는 줄이 그대로). 윈도우에서 도는 법은 `tools/README.md`의 "윈도우에서"
- 시험이 없는 스크립트도 구문 오류가 걸리게, `tests/test_project_scripts.gd`가 프로젝트의 모든 `.gd`를 읽어 봄
- 끝날 때 남은 노드나 자원이 있다는 `ERROR:`(leaked, still in use)도 걸림. 시험에서 만든 것은 지움

## 돌려 보기와 화면 찍기

PC 판(기본). 창은 1280x720으로 뜨고 크기를 바꿀 수 있음. 마우스와 키보드로 함

```bash
godot --path godot
```

PC의 큰 창이나 넓은 모니터처럼

```bash
godot --path godot --resolution 1920x1080
```

폰 크기 창(1200x540, 20:9)에 폰 배치로. 폰에서 보는 화면을 컴퓨터에서 볼 때는 이 한 줄을 그대로 침

```bash
godot --path godot --resolution 1200x540 -- --touch --phone
```

- `--touch`: 마우스 왼쪽 단추가 손가락 하나가 됨. 돌리는 중에는 F2로 켜고 끔
- `--phone`: 글자, 단추, 띠가 폰 배치가 됨(폰 글자 body 32, small 26). 이것 없이 창 크기만 줄이면 PC 배치(body 20, small 16)가 작게 뜸. 돌리는 중에는 F4로 폰과 PC를 오감
- 둘 다 개발 스위치라 디버그 판(편집기, `godot` 명령)에서만 먹고, 내보낸 판에서는 무시됨. 설정 파일(`user://settings.cfg`)에는 쓰지 않아 그 실행 동안만 감. 따로 써도 되고 함께 써도 됨

그림 찍기와 빠르기 재기. 창이 뜨는 고도 명령을 직접 돌리지 않음. `tools/run_window.sh` 하나만 거치고(`tools/shots/run.py`가 이것을 씀), 창을 숨겨서 바로 띄움(12월 7일 규원이 정함). `--idle=300`을 주면 그 초 넘게 손을 안 댈 때까지 기다리고, 기다려도 안 되면 아무것도 띄우지 않고 종료 코드 75(미뤘음)로 끝남. 쓰는 법은 `tools/README.md` 맨 위

```bash
python3 godot/tools/shots/run.py --set=field --out=/절대/자리/폴더
```

- `--headless`로는 그림이 찍히지 않음(빈 렌더러). 숨긴 창은 고도(macOS 판)가 그리지 않아서, 도구가 `force_draw`로 직접 그림. 보이는 창으로 찍은 것과 화소까지 같음
- 같은 장면이면 바이트까지 같은 그림이 나옴
- 장면을 더하는 법과 전과 뒤를 견주는 법은 `tools/README.md`
- 창 없이 빈 장면이 오류 없이 도는지: `godot --headless --path godot --quit-after 120 > run.log 2>&1` 뒤에 `grep -E "SCRIPT ERROR|^ERROR:" run.log`가 아무것도 내지 않음

## 폴더와 주인

폴더가 곧 주인임. 남의 폴더는 고치지 않음. 꼭 고쳐야 하면 바라는 것을 보고에 적어 총괄에 알림.

| 폴더 | 무엇 | 주인 |
|---|---|---|
| `core/` | 규칙, 자동 로드 둘(`Game`, `Bus`), 기기 설정 | G1 (`bus.gd`는 함께 쓰는 파일, `settings.gd`는 G0) |
| `data/` | 복사한 JSON | G1 |
| `world/` | 땅, 물, 하늘, 빛, 흩뿌리기 | G2 (구역별 `world/zones/<구역>/`은 G12, G14) |
| `modes/tend/` | 가꾸는 화면 | G3 |
| `modes/walk/` | 걷는 화면 | G4 |
| `input/` | 손가락 몸짓 읽개 | G3 (G4는 씀) |
| `actors/` | 이웃의 움직임 | G6 (`actors/fish/`는 G12) |
| `photo/` | 관찰 사진 | G10 |
| `room/` | 집 안 | G13 |
| `ui/` | 화면 | G7, G10, G11 (`ui/README.md`) |
| `assets/` | 물건, 모형, 글꼴, 기호, 빛깔표 | `assets/README.md` |
| `tools/` | 도구 | `tools/README.md` |
| `tests/` | 시험 | 파일마다 그 영역의 주인 |

폴더마다 `README.md`에 그 폴더의 약속이 있음.

## 함께 쓰는 파일 셋

`project.godot`, `main.tscn`, `core/bus.gd`는 G0과 통합 차례에서만 고침. 다른 세션은 바라는 줄(새 알림, 새 입력, 프로젝트 설정)을 보고에 적고, 총괄이 합칠 때 한 번에 넣음.

- 고도 편집기를 열면 이 파일들이 저절로 다시 쓰일 수 있음(편집기 설정, 창 크기, uid 등). 커밋 전에 `git diff godot/project.godot godot/main.tscn`을 보고, 내가 바라지 않은 줄은 되돌림
- `tools/import/glb_import.gd`(glb 가져오기 기본)도 통합 차례에서만 고침. 고쳐도 이미 들인 glb는 다시 들이지 않으므로, 고친 뒤에는 `godot/.godot/imported`를 지우고 `--import`를 다시 돌림

## 장면의 틀

```text
Main (Node)                main.tscn
  World (Node3D)           world/world.tscn     땅, 물, 하늘, 해, 물건(G2)
  Actors (Node3D)          actors/actors.tscn   이웃(G6). Bus를 받아 저절로 서고 움직임
  Audio (Node)             audio/audio.tscn     합성 소리(G6). 바람, 발소리, 울음, 톡, 찰칵. N 키와 설정의 소리 끄기를 따름
  Modes (Node)
    Tend (Node3D)          modes/tend/tend.tscn 가꾸는 화면(G3)
    Walk (Node3D)          modes/walk/walk.tscn 걷는 화면(G4)
  Room (Node3D, 숨김)      room/room.tscn       아직 빈 자리(G13)
  UI (CanvasLayer)         ui/ui.tscn           화면 틀과 창(G7, G11, G15)
```

- 큰 장면은 작은 장면을 놓기만 함. 세션은 자기 자리 장면 안만 고침
- 차례가 뜻이 있음: Actors는 World 다음(땅을 찾음), Audio는 Actors 다음(이웃의 울음을 받음)
- 큰 장면을 통째로 띄워 보는 시험은 `tests/test_project_main.gd`: 자리가 다 있음, 새 판의 낮에 이웃이 Actors 아래에 섬, 걷는 화면이 그 이웃을 봄, 하루를 돌려도 오류가 없음, 설정에서 소리를 끄면 조용함, N 키 한 번에 소리가 한 번만 바뀜
- 한 키를 두 곳에서 받지 않음. N 키(`toggle_sound`)는 `audio/audio.gd` 한 곳이 받음. 다른 곳이 같은 이름을 받으면 위 시험이 걸림
- 화면 오가기: `Game.set_mode(Game.MODE_WALK)` 한 줄. `Bus.mode`를 받아 Tend와 Walk 가운데 하나만 켜지고 카메라를 가짐(`modes/README.md`)
- 자동 로드는 `Bus`(알림 목록)와 `Game`(지금 판, 설정, 화면, 입력 갈래) 둘뿐. 더 늘리지 않음. 규칙 클래스는 자동 로드 없이 직접 만들어 씀

## 알림 (Bus)

웹 판의 `GD.emit('이름', ...)` 하나가 `Bus`의 signal 하나임. 이름은 웹 판의 것을 밑줄 소문자로 바꿈(`walkstate`는 `walk_state`, `aiPick`은 `ai_pick`). 목록과 받는 값은 `core/bus.gd`.

```gdscript
Bus.land.emit("field", keys, false)
Bus.land.connect(_on_land)
```

고도 판에서 새로 생긴 것: `mode`(화면 오가기), `input_kind`(마지막 입력이 손가락인지 PC인지), `settings_changed`(기기 설정).

## 입력

조작 이름 하나에 손가락, 마우스, 키를 다는 꼴임(설계 5장). 게임 코드는 이름만 봄(`Input.is_action_pressed("binoculars")`). 키와 마우스는 `project.godot`의 입력 지도에 웹 판과 같게 달려 있고, 손가락 몸짓은 `input/`의 몸짓 읽개(G3)가 같은 이름으로 넘김.

| 이름 | 키와 마우스 |
|---|---|
| `cell_use` | 왼쪽 단추 |
| `view_drag` | 오른쪽, 가운데 단추 |
| `turn_left`, `turn_right` | Q, 왼쪽 화살표 / E, 오른쪽 화살표 |
| `zoom_in`, `zoom_out` | 휠 위, 아래 (사진기를 들면 렌즈 바꾸기로도 씀) |
| `undo` | Ctrl+Z (맥 Cmd+Z) |
| `move_forward`, `move_back`, `move_left`, `move_right` | W와 위 화살표, S와 아래 화살표, A, D |
| `run` | Shift |
| `sit`, `binoculars`, `camera` | C, F, V |
| `shoot` | Space, 왼쪽 단추 |
| `lens_1`, `lens_2`, `lens_3` | 1, 2, 3 |
| `door` | R |
| `back` | Esc (방에서 나오기, 창 닫기) |
| `toggle_mode` | M |
| `open_dex`, `open_album`, `open_map`, `sleep`, `toggle_sound` | B, P, T, Z, N |
| `dev_panel`, `dev_touch`, `dev_fps`, `dev_layout`, `dev_screenshot` | F1, F2, F3, F4, F12 (개발용. 디버그 판에서만 씀. F4는 폰과 PC 배치를 오감) |

손가락과 마우스를 따로 받는 약속

- 손가락은 `InputEventScreenTouch`, `InputEventScreenDrag`로 받음. 손가락이 닿으면 고도는 UI 단추를 위해 흉내 낸 마우스 사건도 냄. 이것은 `event.device == InputEvent.DEVICE_ID_EMULATION`이라 3D 쪽에서는 버림(`tests/test_project_input.gd`)
- 마우스는 손가락을 흉내 내지 않음(`emulate_touch_from_mouse` 끔). 개발 스위치(F2, `-- --touch`)를 켠 동안만 마우스 왼쪽 단추가 손가락이 되고, 그동안 3D 쪽은 마우스 사건을 버림(`Input.emulate_touch_from_mouse`가 참인지 봄)
- 마지막 입력이 손가락인지 PC인지는 `Game.input_kind`(`"touch"` 또는 `"pc"`). 바뀌면 `Bus.input_kind`가 감. 화면은 이것으로 큰 단추와 키 안내를 바꿈

## 기기 설정

게임 판(저장, `user://save.json`)과 따로, 이 기기만의 값을 `user://settings.cfg`에 둠(`core/settings.gd`).

| 열쇠 | 값 | 처음 |
|---|---|---|
| `controls/walk_mode` | `"tap"` 누른 곳으로 걷기, `"sticks"` 왼손 막대와 오른손 끌기(손가락일 때) | `"tap"` |
| `ui/layout` | `"auto"`, `"pc"`, `"phone"`. 읽을 때는 `Game.ui_layout()`(auto를 풀어 줌) | `"auto"` |
| `ui/scale` | 글자와 단추에 더 곱하는 배율. 읽을 때는 `Game.ui_scale()` | 1.0 |
| `graphics/quality` | `"auto"` 또는 품질 단계 이름. 읽을 때는 `Game.quality_tier()` | `"auto"` |
| `graphics/fps` | 초당 장면 수를 단계 값 대신 고를 때(30, 60). 0이면 단계 값 | 0 |

```gdscript
Game.settings.walk_mode()                                         # "tap" 또는 "sticks"
Game.settings.set_value("controls/walk_mode", Settings.WALK_STICKS)  # 곧바로 저장되고 Bus.settings_changed
```

새 열쇠는 `Settings.DEFAULTS`에 한 줄 더하고 `tests/test_project_settings.gd`에 그 기본값을 적음.

## 화면 크기, 배치, 품질

화면 크기

- 기준 크기 1920x1080, 늘이기 `canvas_items`, 비율 `expand`. 창이 넓으면 옆이, 높으면 아래가 넓어지고 기준 판은 늘 다 보임. 창 1280x720은 1920x1080, 넓은 모니터 2560x1080은 2560x1080, 폰 크기 창 1200x540은 2400x1080, 16:10 노트북 1600x1000은 1920x1200만큼 보임(`tests/test_project_setup.gd`가 지킴). 가장자리에 붙일 것은 앵커로 붙임
- 폰은 가로만(두 가로 방향을 다 받음, `sensor_landscape`). PC는 창 크기를 바꿀 수 있고, 내보낸 판에서는 가장 작은 창이 1280x720. 개발 중(디버그)에는 폰 크기 창을 띄워야 해서 막지 않음

배치와 글자 크기

- 화면은 한 벌이고 배치만 둘(PC, 폰)임(설계 6장). 어느 배치인지는 `Game.ui_layout()`(`"pc"` 또는 `"phone"`)
- 배치마다의 글자, 단추 크기와 패널의 자리는 `ui/layout.gd`(G7)가 정함. 사람이 더 곱하는 배율은 `Game.ui_scale()`(기준 1.0)
- 어느 입력으로 하는지(`Game.input_kind`)와 배치는 따로임. 폰 배치여도 마우스로 할 수 있고, 화면이 닿는 노트북은 PC 배치에 손가락으로 할 수 있음

품질 단계 (`core/quality.gd`, 설계 7장)

| 단계 | 그림자 | 3D 배율 | 안티에일리어싱 | 흩뿌림 | 먼 것(m) | 초당 장면 |
|---|---|---|---|---|---|---|
| `phone_low` | 없음 | 0.67 | 없음 | 0.3 | 60 | 30 |
| `phone_mid` (폰의 처음) | 2048, 갈래 둘 | 0.75 | 없음 | 0.6 | 120 | 30 |
| `pc_low` | 2048, 갈래 하나 | 1.0 | 없음 | 0.6 | 120 | 60 |
| `pc_mid` (PC의 처음) | 2048, 갈래 둘 | 1.0 | 없음 | 1.0 | 200 | 60 |
| `pc_high` | 4096, 갈래 둘 | 1.0 | 4x | 1.0 | 300 | 60 |

- `Game.apply_graphics()`가 3D 배율, 그림자 크기, 안티에일리어싱, 초당 장면 수를 창에 씀. 초당 장면 수는 폰과 내보낸 판에서만 걺(개발 중에 재는 일을 막지 않게)
- 그림자를 켤지, 흩뿌림 밀도, 먼 것의 거리는 그리는 쪽(G2)이 `Quality.values(Game.quality_tier())`로 읽어 씀
- 먼 것의 미터 값은 G0의 어림임. 처음 켤 때 재서 단계를 권하는 일은 G7, G9

렌더러

- PC와 폰은 Mobile, 웹은 Compatibility. 까닭은 아래

### 렌더러를 Mobile로 둔 까닭 (G0, 12월 2일)

설계 글의 잠정값은 PC, 폰, 웹 모두 Compatibility였음. G0의 시험으로 PC와 폰은 Mobile로 바꿈. PC 높음 단계도 렌더러는 Mobile이고, 그림자 4096과 안티에일리어싱 4x로만 가름. 한 줄(`project.godot`의 `renderer/rendering_method`와 `.mobile`)이라 폰에서 재 본 뒤 다시 바꿀 수 있음.

1. Compatibility는 빛이 맞지 않음. 그림자를 켠 빛을 따로 여러 번 그리며 선형이 아니라 sRGB 공간에서 셈함(고도 문서 "3D lights and shadows"). 평평한 판(바탕빛 cda769, 해 1.3, 보랏빛 바닥 빛 0.9)을 그림자 없이 그리면 두 렌더러가 bb8857로 같지만, 해의 그림자를 켜면 Compatibility만 ffbd7c로 거의 두 배 밝아짐. 바닥 빛을 끄면 다시 같음. 우리 그림 방향은 보랏빛 바닥 빛과 해 그림자가 바탕이라 바로 걸리고, 품질 단계가 그림자를 끄고 켜면 장면의 밝기까지 바뀜. 들녘 맛보기에서 땅이 하얗게 날아감(`docs/엔진_옮기기/G0_렌더러_견줌.jpg`)
2. PC에서 Forward+를 쓸 까닭이 없음. 같은 단계에서 Forward+와 Mobile의 그림은 화소 차이가 평균 0.4~0.6(255 가운데)이고 16 넘게 다른 화소가 없음(`docs/엔진_옮기기/G0_렌더러_PC_견줌.jpg`). 우리 그림(무광, 꼭짓점 빛깔, 무늬 그림 없음, 해 하나)에는 Forward+만의 것(많은 빛, SDFGI, 부피 안개)이 쓰이지 않음. Mobile 하나면 PC와 폰이 같은 그림이고, 내장 그래픽 노트북에서도 가벼움
3. 빠르기는 가르지 못함. 이 컴퓨터(M5)에서 판 37칸, 둘레 2만 8천 세모, 물건 일곱, 풀 2천 포기, 그림자 하나(세모 약 10만 9천)를 1920x1080, 수직 동기 끔으로 300장면씩 재면 모든 조합이 한 장면 9ms 아래임(30장면이면 33ms, 60장면이면 16.7ms가 한도). 값이 들쭉날쭉해서 차례를 매기기 어려움

| 렌더러, 단계 | 한 장면(ms, 가꾸기와 걷기, 두 번) | 그리기 횟수 |
|---|---|---|
| Forward+, PC 보통 | 3.2~6.8 | 14~15 |
| Forward+, PC 높음 | 4.1~7.4 | 14~15 |
| Mobile, PC 보통 | 2.4~7.9 | 19 |
| Mobile, PC 높음 | 2.5~8.3 | 19 |
| Mobile, 폰 보통(3D 0.75) | 3.3~8.3 | 19 |
| Compatibility, PC 보통 | 1.8~2.0 | 22~23 |
| Compatibility, 폰 보통 | 1.8~2.2 | 22~23 |

4. 꼭짓점 빛깔은 이제 같음. Compatibility는 꼭짓점 빛깔을 늘 sRGB로 읽어서, 선형 값을 넣으면 짙고 어둡게 나옴. 아래 빛깔 약속을 지키면 두 렌더러가 같음

남는 것: 웹 내보내기는 Compatibility뿐이라 웹 판은 그림이 다름(밝음). 웹은 뒷받침이니 웹에서만 바닥 빛을 낮추거나 그림자를 끄는 것으로 맞출 수 있음(G2, G9가 볼 일). Vulkan이 없는 오래된 안드로이드 폰도 고도가 저절로 Compatibility로 내려가 같은 일이 생김. 이 컴퓨터(Metal)에서는 GPU 시간 재기 값이 0으로 나와 벽시계 시간만 씀. 폰의 빠르기는 폰 길이 열린 뒤 다시 잼.

### 꼭짓점 빛깔 약속

- 꼭짓점 빛깔은 sRGB 값으로 넣고, 재질의 `vertex_color_use_as_albedo`와 `vertex_color_is_srgb`를 켬. 그러면 Mobile과 Compatibility가 같은 빛깔을 냄(G0이 두 렌더러에서 화소 값으로 확인)
- glb는 가져오기 기본 스크립트(`tools/import/glb_import.gd`)가 이렇게 해 줌. glTF의 빛깔은 선형이라 들일 때 sRGB로 바꿔 넣고 두 표시를 켬. 그물의 첫 조각 재질이 꼭짓점 빛깔을 쓰지 않는 고도 4.7.2의 버릇도 여기서 고침. 멀리서 쓸 낮은 판(LOD)과 압축 표시는 그대로 남김
- 코드로 짓는 그물(땅, 둘레)도 같은 약속을 지킴. `Color("cda769")`처럼 빛깔표의 값을 그대로 넣으면 됨

## 이름 규칙

- 파일과 폴더: 영어 소문자와 밑줄(`field_ring.gd`, `field_ring.tscn`)
- 클래스: `class_name FieldRing`(PascalCase). 노드 이름도 PascalCase
- 함수와 변수: 밑줄 소문자. 안에서만 쓰는 것은 앞에 밑줄
- 종과 칸의 id는 웹 판 그대로(`crane`, `paddy`)
- 입력 이름: 밑줄 소문자, 개발용은 `dev_`로 시작
- 화면의 글은 한국말이고 내용 JSON에서 옴. 코드 안의 주석도 한국말
- 타입을 적음. 고도 4.7은 `:=`로 타입을 알 수 없는 값(Dictionary에서 꺼낸 값 등)에 구문 오류를 냄. 그럴 때는 `var x: float = d["x"]`처럼 적음

## 시험 쓰는 법

`tests/` 아래 `test_<영역>_<무엇>.gd`를 두면 달리개(`tests/run.gd`)가 저절로 찾아 돎. 영역은 자기 폴더 이름(core, world, tend, walk, actors, ui, photo, room, tools).

```gdscript
extends TestCase

func test_칸_바꾸기() -> bool:
	eq(1 + 1, 2, "하나 더하기 하나")
	ok(true, "참")
	near(0.1 + 0.2, 0.3, 1e-9, "실수")
	var n := add_node(Node3D.new())   # 함수가 끝나면 달리개가 지움
	await frames(2)                    # 장면을 기다릴 때
	return true                        # 끝까지 왔다는 표시. 빠지면 실패
```

- `test_`로 시작하는 함수만, 적힌 차례대로 돎
- 마지막 줄은 `return true`. 실행 오류가 나면 고도가 함수를 멈추고 true가 아닌 값을 돌려주므로 실패로 셈
- `assert()`는 쓰지 않음. 실패하면 달리개가 멈춰 끝나지 않음
- 파일을 쓰는 시험은 `user://test_*` 자리를 쓰고 끝에 지움
- 시험이 읽는 작은 파일은 `tests/fixtures/`. 이 폴더 아래의 `test_*.gd`는 돌지 않음
- 남의 시험 파일은 고치지 않음

## 물건(glb)을 들이는 규칙

- 고도 판의 물건 원본 자리는 `godot/assets/props/<구역>/`(glb와 `manifest.json`)임. 블렌더 틀(`game/demo/tools/blender/`)이 이 자리로 바로 뽑게 바꿈(그림 방향 세션의 일)
- 바뀌기 전까지는 처음 한 번만 `game/demo_models/props/<구역>/`에서 이름 그대로 복사해 옴(들녘은 G2). 복사하는 스크립트는 두지 않음. 원본이 두 곳이 되지 않게 하려는 것임
- `game/demo_models/props/`는 웹 판과 함께 얼림. 고도 판의 물건은 `godot/assets/props/`에서만 고침
- 가져오기 스크립트는 `tools/import/glb_import.gd` 하나임. 블렌더 틀에 딸린 `game/demo/tools/blender/godot/gd_props_import.gd`는 이것의 앞선 판이라 고도 프로젝트에 넣지 않음(빛깔을 선형 그대로 둬서 Compatibility에서 짙게 나옴)
- 이름이 `-colonly`로 끝나는 그물은 충돌 모양(StaticBody3D)이 됨. 걸어서 막혀야 하는 것에만

## 저장소에 넣는 것

넣음: `.tscn`, `.tres`, `.gd`, `.gd.uid`, `.gdshader`, `.import`, 자산 원본(glb, svg, png, 글꼴), `project.godot`, `export_presets.cfg`(G9)

넣지 않음: `.godot/`(가져오기 캐시와 확인 기록), 내보낸 판(`build/`, APK, 웹 판). `godot/.gitignore`에 적혀 있음

- 판 번호는 두 곳에 있음: `export_presets.cfg`의 `application/version`(내보내는 판)과 `project.godot`의 `config/version`(설정 창 아래 줄). 올릴 때 함께 올림. 한쪽만 올리면 `tests/test_project_version.gd`가 걸림
- `.uid` 파일은 스크립트와 함께 커밋함. 지우면 다른 세션의 장면이 그 스크립트를 못 찾을 수 있음
- 파일을 옮기거나 이름을 바꾸면 그것을 부르는 장면(`.tscn`의 경로)도 함께 고침. 확인 명령이 못 찾는 경로를 `ERROR:`로 잡음

## G0이 해 둔 것과 남긴 것

- 렌더러 시험: `tools/renderer_check/renderer_check.gd`(`--tier=pc_high`처럼 품질 단계를 줌). 다시 돌리는 법은 파일 머리말. G8의 `bench.gd`가 서면 지워도 됨. 이 스크립트처럼 `--script`로 도는 도구도 자동 로드 Game이 `_ready`에서 품질 단계를 창에 쓰므로, 창의 값은 한 장면 기다린 뒤에 정함
- 시험용 glb 셋(`tests/fixtures/glb/`)은 저장소의 `game/demo_models/props/field/`(main 136bb3b)에서 복사한 것. 물건 전체를 `assets/props/`로 들이는 것은 G2의 일

## 처음 열어 본 사람의 메모 (GD-6, 영현, 윈도우)

- 고도는 최신판이 아니라 4.7.2를 받아야 함: https://godotengine.org/download/archive/ 에서 4.7.2-stable의 Windows 표준판(이름에 mono, .NET이 없는 것). 압축만 풀면 되고 깔기는 없음
- 윈도우에는 `godot` 명령이 없음. 이 문서의 `godot`는 받은 exe의 경로로 바꿔 Git Bash에서 침. 가져오기와 시험은 콘솔판(`..._console.exe`), 창은 보통판. 자세한 것은 `tools/README.md`의 "윈도우에서"
- 처음 가져오기는 30초쯤. 새 작업 사본의 첫 가져오기에서 고도가 한 번 멈춘 적이 있음(종료 코드 139). 다시 돌리니 괜찮았음
- 윈도우의 `check.sh`는 30분쯤 걸림. 고친 곳만 먼저 보려면 `--only=ui`처럼 줄여 돌림
- 장면 파일(`.tscn`)에는 빛도 글도 거의 없음. 대부분 코드(`.gd`)가 돌 때 만듦. `main.tscn`의 `UI`처럼 🎬 기호가 붙은 줄은 다른 장면을 넣은 것이라 펼쳐지지 않고, 🎬를 누르면 그 장면이 열림
- 장면에 글(`Label`)을 넣어 보려면 `ui.tscn`의 `Root` 밑은 안 됨(`ui.gd`가 화면을 지을 때 `Root`의 자식을 다 지움). `Main` 밑에 `CanvasLayer`(`Layer` 100)를 만들고 그 밑에 넣어야 보임. 화면 틀(UI)이 10층이라, 그보다 낮은 층에 넣은 것은 화면 틀 조각에 가려질 수 있음
- 편집기 글 칸에 한글이 쳐지지 않았음. 영어로 해 봄
- 편집기를 한 번 열고 닫았더니 `project.godot`가 다시 쓰임: 맨 위 설명 줄이 지워지고, `[input_devices]`(손가락-마우스 흉내)와 웹 렌더러 줄 같은 설정도 빠짐. 장면을 저장하면 `main.tscn`, `ui.tscn`도 바뀜. 커밋 전에 `git status`로 보고 `git restore godot/project.godot godot/main.tscn godot/ui/ui.tscn`으로 되돌림
