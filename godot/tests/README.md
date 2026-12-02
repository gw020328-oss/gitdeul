# tests

시험 달리개 `run.gd`가 이 폴더 아래(하위 폴더 포함, `fixtures/` 제외)의 `test_*.gd`를 저절로 찾아 돎. 세션은 자기 시험 파일만 더하면 됨. 쓰는 법은 `case.gd` 머리말과 `godot/README.md`.

- 파일 이름: `test_<영역>_<무엇>.gd`. 영역은 자기 폴더 이름(core, world, tend, walk, actors, ui, photo, room, tools). G0의 것은 project
- 남의 시험 파일은 고치지 않음
- `fixtures/`: 시험이 읽는 작은 파일. `fixtures/glb/`의 셋은 그림 방향 가지(d342b65)의 들녘 물건을 복사한 것(G0)
