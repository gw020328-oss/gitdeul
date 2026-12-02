# ui

화면. `ui.tscn`의 뿌리 UI(CanvasLayer)가 `main.tscn`에 놓여 있음. 지금 든 글 한 줄(Placeholder)은 G0의 임시 자리라 지워도 됨.

| 폴더 | 주인 |
|---|---|
| `ui/ui.tscn`, `theme/`, `hud/`, `ai_panel/`, `dialogs/settlement/` | G7 |
| `dialogs/album/` | G10 |
| `dialogs/dex/`, `map/`, `settings/`, `intro/`, `year_end/`, `tutorial/` | G11 |

- 기준 크기는 1920x1080. 폰의 긴 화면(20:9)에서는 옆이 넓어짐(늘이기 canvas_items, 비율 expand). 가장자리에 붙일 것은 앵커로 붙이고, 노치와 둥근 모서리는 안전 영역만큼 들임(`DisplayServer.get_display_safe_area()`)
- 글자와 누르는 것의 크기 기준은 설계 6장
- 설정 창(G11)은 걷는 조작을 `Game.settings.set_value("controls/walk_mode", ...)`로 바꿈
- 시험: `tests/test_ui_*.gd`
