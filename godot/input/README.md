# input

손가락 몸짓 읽개(`gestures.gd`). G3이 만들고 G4는 씀. 주인은 G3.

손가락과 마우스를 따로 받는 약속(G0, `tests/test_project_input.gd`가 지킴)

- 손가락: `InputEventScreenTouch`, `InputEventScreenDrag`로 받음. 벌리기와 비틀기는 손가락 둘의 자리로 직접 셈함(고도의 확대 몸짓 사건은 쓰지 않음, 설계 5장)
- 마우스: `InputEventMouseButton`, `InputEventMouseMotion` 가운데 `event.device != InputEvent.DEVICE_ID_EMULATION`인 것만. 손가락이 닿으면 고도가 UI 단추를 위해 흉내 낸 마우스 사건(device -1)도 내므로, 이것을 버리지 않으면 한 번 누름이 두 번이 됨
- 프로젝트 설정: 손가락이 마우스를 흉내 냄(켬, UI 단추가 손가락으로 눌리게), 마우스가 손가락을 흉내 냄(끔)
- 개발 스위치(F2, 실행할 때 `-- --touch`)를 켜면 마우스 왼쪽 단추가 손가락 하나가 됨. 그동안(`Input.emulate_touch_from_mouse`가 참) 몸짓 읽개는 마우스 사건을 버림
- 몸짓은 `project.godot`의 조작 이름(`cell_use`, `view_drag`, `zoom_in` 등, `godot/README.md`의 입력 표)으로 넘김. 손가락에만 있는 몸짓(길게 누르기, 두 손가락 비틀기)도 같은 일을 하는 이름으로 넘김
- 마지막 입력이 손가락인지 PC인지는 `Game.input_kind`가 정함(G0). 몸짓 읽개가 따로 셈하지 않음
- 개발용 키(`dev_`로 시작하는 입력)는 이 컴퓨터에서 시험할 때만 씀. 폰에서는 없는 셈 치고, 게임 규칙이 이 키에 기대지 않게 함
