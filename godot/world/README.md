# world

땅, 둘레의 들, 물, 하늘, 빛, 흩뿌리기. `world.tscn`의 뿌리 World(Node3D)가 `main.tscn`에 놓여 있음.

- 주인: G2(겨울 들녘). 구역별 몫은 `world/zones/<구역>/`에: 냇가 G12, 숲과 바닷가 G14
- 지금 `world.tscn`의 Env, Sun, Ground는 G0이 놓은 임시 자리임. G2가 바꾸거나 지워도 됨. 다만 WorldEnvironment는 늘 하나 둠(없으면 Compatibility에서 바닥 빛이 0이라 검게 나옴)
- 코드로 짓는 그물의 꼭짓점 빛깔은 sRGB 값으로 넣고 재질의 `vertex_color_is_srgb`를 켬(godot/README.md의 빛깔 약속)
- 시험: `tests/test_world_*.gd`
