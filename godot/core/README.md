# core

규칙. 웹 판의 `util.js`, `config.js`, `content.js`, `state.js`, `rules.js`, `field_model.js`, `sim.js`를 옮긴 곳임. 노드에 기대지 않는 클래스(RefCounted)라 화면 없이 돎.

- 주인: G1(규칙 옮기기). `game.gd`의 빈 자리도 G1이 채움
- 함께 쓰는 파일: `bus.gd`(알림 목록). 통합 차례에서만 고침. 새 알림이 필요하면 보고에 바라는 줄을 적음
- `settings.gd`(기기 설정)는 G0이 만듦. 열쇠를 더하는 것은 설정 창(G11)이나 통합 차례에서
- 자동 로드는 `Bus`(bus.gd)와 `Game`(game.gd) 둘뿐임. 더 늘리지 않음
- 시험: `tests/test_core_*.gd`
