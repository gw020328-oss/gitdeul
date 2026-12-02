# assets

| 자리 | 무엇 | 주인 |
|---|---|---|
| `assets/props/<구역>/` | 블렌더로 만든 물건 glb | 그림 방향 세션이 내보내고, G2가 들녘을 씀 |
| `assets/animals/` | 이웃 모형 glb | G5 |
| `assets/fonts/`, `assets/icons/` | 글꼴(쓰는 글자만 남긴 것), 기호 SVG | G7 |
| `assets/palette.json` | 빛깔표 | 그림 방향 세션 |

- glb는 들일 때 `tools/import/glb_import.gd`를 거침(프로젝트 기본). 꼭짓점 빛깔을 쓰게 하고 sRGB로 바꿔 넣음
- 이름이 `-colonly`로 끝나는 그물은 충돌 모양이 됨. 걸어서 막혀야 하는 것에만
- `.import` 파일도 저장소에 넣음(가져오기 설정이 그 안에 있음)
