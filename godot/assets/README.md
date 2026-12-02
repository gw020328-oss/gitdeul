# assets

| 자리 | 무엇 | 주인 |
|---|---|---|
| `assets/props/<구역>/` | 블렌더로 만든 물건 glb | 그림 방향 세션이 내보내고, G2가 들녘을 씀 |
| `assets/animals/` | 이웃 모형 glb | G5 |
| `assets/fonts/`, `assets/icons/` | 글꼴(쓰는 글자만 남긴 것), 기호 SVG | G7 |
| `assets/palette.json` | 빛깔표 | 그림 방향 세션 |

물건을 들이는 규칙

- 고도 판의 물건 원본은 `godot/assets/props/<구역>/`의 glb와 `manifest.json`임. 블렌더 틀(`game/demo/tools/blender/`)이 이 자리로 바로 뽑게 바꿈(그림 방향 세션의 일). 그 뒤로는 복사하지 않음
- 바뀌기 전까지는 처음 한 번만 `game/demo_models/props/<구역>/`에서 이름 그대로 복사해 옴(G2가 들녘을 들일 때). 복사하는 스크립트는 두지 않음. 원본이 두 곳이 되지 않게 하려는 것임
- `game/demo_models/props/`는 웹 판과 함께 얼림. 고도 판의 물건은 `godot/assets/props/`에서만 고침
- 새 물건이나 고친 물건은 블렌더 틀로 다시 뽑고 `python3 game/demo/tools/blender/check_glb.py`로 파일을 확인한 뒤, 확인 명령(`godot/tools/check.sh`)을 돌림
- glb는 들일 때 `tools/import/glb_import.gd`를 거침(프로젝트 기본). 꼭짓점 빛깔을 쓰게 하고 sRGB로 바꿔 넣음
- 이름이 `-colonly`로 끝나는 그물은 충돌 모양이 됨. 걸어서 막혀야 하는 것에만
- `.import` 파일도 저장소에 넣음(가져오기 설정이 그 안에 있음)
