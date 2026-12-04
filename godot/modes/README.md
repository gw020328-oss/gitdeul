# modes

가꾸는 화면(`tend/`, 주인 G3)과 걷는 화면(`walk/`, 주인 G4). `main.tscn`의 Modes 아래에 둘 다 놓여 있고 하나만 켜짐.

화면 오가기 약속(G0)

- 오가는 것은 `Game.set_mode(Game.MODE_TEND)` 또는 `Game.set_mode(Game.MODE_WALK)` 한 줄. 그러면 `Bus.mode`가 감
- 각 화면의 뿌리 스크립트가 `Bus.mode`를 받아 자기 차례면 켜지고(보임, 돎, 카메라를 가짐) 아니면 꺼짐. 지금 `tend.gd`, `walk.gd`에 그 몇 줄만 있음. 주인 세션이 이 약속을 지키며 키움
- 1.4초 카메라 옮김(웹 판)은 G4가 넣음
- 걷는 조작의 두 방식은 `Game.settings.walk_mode()`로 읽음(`Settings.WALK_TAP` 또는 `Settings.WALK_STICKS`). 바뀌면 `Bus.settings_changed`가 옴
- 시험: `tests/test_tend_*.gd`(G3), `tests/test_walk_*.gd`(G4)
