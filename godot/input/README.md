# input

손가락 몸짓 읽개(`gestures.gd`, `class_name Gestures`). G3이 만들고 G4는 씀. 주인은 G3.

손가락과 마우스를 따로 받는 약속(G0, `tests/test_project_input.gd`가 지킴)

- 손가락: `InputEventScreenTouch`, `InputEventScreenDrag`로 받음. 벌리기와 비틀기는 손가락 둘의 자리로 직접 셈함(고도의 확대 몸짓 사건은 쓰지 않음, 설계 5장)
- 마우스: `InputEventMouseButton`, `InputEventMouseMotion` 가운데 `event.device != InputEvent.DEVICE_ID_EMULATION`인 것만. 손가락이 닿으면 고도가 UI 단추를 위해 흉내 낸 마우스 사건(device -1)도 내므로, 이것을 버리지 않으면 한 번 누름이 두 번이 됨. 입력 지도의 `cell_use`(왼쪽 단추)도 이 흉내 사건에 걸리므로 3D 쪽은 `event.device`를 먼저 봄
- 프로젝트 설정: 손가락이 마우스를 흉내 냄(켬, UI 단추가 손가락으로 눌리게), 마우스가 손가락을 흉내 냄(끔)
- 개발 스위치(F2, 실행할 때 `-- --touch`)를 켜면 마우스 왼쪽 단추가 손가락 하나가 됨. 그동안(`Input.emulate_touch_from_mouse`가 참) 3D 쪽은 마우스 사건을 버림
- 마지막 입력이 손가락인지 PC인지는 `Game.input_kind`가 정함(G0). 몸짓 읽개가 따로 셈하지 않음
- 개발용 키(`dev_`로 시작하는 입력)는 이 컴퓨터에서 시험할 때만 씀

## 몸짓 읽개 쓰는 법

몸짓 읽개는 손가락만 읽음. 마우스와 키는 각 화면이 입력 지도의 조작 이름으로 직접 받음. 화면마다 자기 몸짓 읽개를 하나씩 자식으로 둠(켜진 화면만 돌므로 둘이 겹치지 않음).

```gdscript
var g := Gestures.new()
add_child(g)
g.tap.connect(func(pos: Vector2): ...)
g.drag.connect(func(pos: Vector2, rel: Vector2): ...)
```

- 손가락은 `_unhandled_input`으로 받음. UI(단추, 패널)가 먼저 받아 처리한 손가락은 오지 않음
- 자리(`pos`, `center`)는 모두 뷰포트 좌표. `Camera3D.project_ray_origin(pos)`에 그대로 넣음
- 화면이 꺼지면(`PROCESS_MODE_DISABLED`) 읽개도 멈춤. 다시 켤 때 `reset()`을 불러 남은 손가락을 비움
- 시험: `feed(event)`로 가짜 사건을 넣고 `advance(초)`로 시간을 흘림(길게 누르기, 두 번 누르기). `_process`는 `advance(delta)`를 부를 뿐임

## 알림 (signal)

한 손가락

| 알림 | 값 | 언제 |
|---|---|---|
| `tap` | `pos` | 닿은 자리에서 `SLOP`(뷰포트 24) 안에 머물다 `LONG_SEC`(0.45초) 전에 뗌 |
| `double_tap` | `pos` | 앞의 `tap`에서 `DOUBLE_SEC`(0.3초) 안, `DOUBLE_DIST`(뷰포트 60) 안에 또 `tap`. `tap`이 먼저 가고 바로 뒤에 감 |
| `drag_start` | `pos`, `start` | 닿은 자리에서 `SLOP`을 넘어 움직임. `start`는 처음 닿은 자리 |
| `drag` | `pos`, `rel` | 끄는 동안. `drag_start`가 간 장면부터, 넘은 몫도 `rel`에 들어 있음 |
| `drag_end` | `pos` | 끌다 뗌 |
| `long_press` | `pos` | `SLOP` 안에서 `LONG_SEC`만큼 누르고 있음 |
| `long_press_end` | `pos` | 길게 누른 뒤 뗌(그사이 움직이면 `long_press_move`) |
| `long_press_move` | `pos` | 길게 누른 채 움직임 |
| `cancel` | | 한 손가락 몸짓(끌기, 길게 누르기)이 둘째 손가락 때문에 끊김. `drag_end`, `long_press_end`는 가지 않음 |

두 손가락

| 알림 | 값 | 언제 |
|---|---|---|
| `two_start` | `center` | 둘째 손가락이 닿음 |
| `pinch` | `factor`, `center` | 두 손가락 사이가 벌어지거나 오므라듦. `factor`는 지난 장면의 거리에 대한 비(1보다 크면 벌림). 처음 닿은 때에서 4%를 넘게 바뀐 뒤부터 감 |
| `twist` | `angle`, `center` | 두 손가락을 비틂. 라디안, 화면에서 시계 방향이 +. 처음 닿은 때에서 8도를 넘게 돈 뒤부터 감 |
| `pan2` | `rel`, `center` | 두 손가락의 가운데가 움직임(늘 감) |
| `two_end` | | 손가락이 하나 남거나 다 뗌 |

날것 (막대처럼 손가락마다 따로 볼 때. G4의 "왼손 막대, 오른손 끌기")

| 알림 | 값 |
|---|---|
| `finger_down` | `index`, `pos` |
| `finger_move` | `index`, `pos`, `rel` |
| `finger_up` | `index`, `pos` |

날것은 위의 몸짓과 함께 늘 감. 막대 방식에서는 날것만 쓰고 몸짓은 무시해도 됨.

## 겹칠 때 가르는 법

1. 첫 손가락이 닿으면 아직 아무것도 아님. 움직이면 끌기, 머물면 길게 누르기, 곧 떼면 누르기. 셋 가운데 먼저 정해진 하나만 감
2. 둘째 손가락이 닿으면 한 손가락 몸짓은 끝남. 시작한 것이 있었으면 `cancel`, 아니면 아무것도 가지 않음(누르기도 가지 않음). 그 뒤는 두 손가락 몸짓
3. 벌리기와 비틀기는 처음 닿은 때에서 문턱(4%, 8도)을 넘어야 시작됨. 줌을 하다 판이 조금씩 도는 일을 막으려는 것. 둘 다 넘으면 함께 감
4. 두 손가락에서 하나를 떼면 `two_end`. 남은 손가락은 모두 뗄 때까지 아무 몸짓도 내지 않음(줌 뒤에 판이 끌려 돌거나 칸이 칠해지는 일을 막음)
5. 셋째 손가락부터는 무시함

## 화면마다 조작 이름으로 (설계 5장)

| 조작 이름 | 가꾸는 화면(G3) | 걷는 화면(G4, 누른 곳으로 걷기) |
|---|---|---|
| `cell_use` | `tap`, 도구를 든 채 `drag`(이어 칠함) | |
| `view_drag` | 도구 없이 `drag`, `twist` | `drag`(둘러보기) |
| `zoom_in`, `zoom_out` | `pinch` | `pinch`(사진기의 렌즈) |
| 칸의 풀이 | `long_press` | |
| 걷기, 뛰기 | | `tap`, `double_tap` |
