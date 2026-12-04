# tools/fonts

글꼴 줄이기(G7). 웹 판의 글꼴 셋을 앱에 넣을 때 쓰는 글자만 남겨 줄임.

12월 3일에 규원의 허락으로 받은 원본(`~/Desktop/dev/깃들/내려받은_것/글꼴/`, 저장소에 넣지 않음)으로 줄였음.

| 파일 | 원본 | 앱에 넣은 것 |
|---|---|---|
| `GowunDodum-Regular.ttf` | 7,229,088바이트 | 1,188,480바이트(줄임) |
| `GowunBatang-Bold.ttf` | 8,178,712바이트 | 1,356,472바이트(줄임) |
| `NanumPenScript-Regular.ttf` | 3,201,664바이트 | 3,201,664바이트(원본 그대로) |

- 나눔손글씨 펜을 줄이지 않은 까닭: OFL에 예약 글꼴 이름(Reserved Font Name: Nanum, NanumPen 등)이 있어, 줄인 것(OFL의 고친 판)은 그 이름을 쓸 수 없음. 줄이려면 글꼴 안의 이름을 바꿔야 해서 원본 그대로 넣음. 고운 두 글꼴은 예약 이름이 없어 줄였음
- 라이선스 글 셋(각 폴더의 `OFL.txt`)은 `assets/fonts/ofl.json` 하나에 모음. 출처 화면이 글꼴마다 접어 보임. .txt는 내보낸 앱에서 빠질 수 있어 JSON으로 둠
- 빠진 글자는 `tests/test_ui_fonts.gd`가 봄(0건). 이름 짓기 칸에 남긴 글자 밖의 글자를 치면 시스템 글꼴로 넘어감(테마의 대체 글꼴)

## 받은 파일

모두 Google Fonts 저장소의 `ofl/` 폴더에 있고 SIL Open Font License 1.1임. 크기는 `엔진_옮기기/설계.md` 6장의 값(받기 전이라 직접 재지 않음).

| 자리 | 파일 | 출처 | 크기 | 쓰는 곳 |
|---|---|---|---|---|
| 본문 | `GowunDodum-Regular.ttf` | https://github.com/google/fonts/tree/main/ofl/gowundodum | 약 7.2MB | 테마의 기본 글꼴 |
| 제목 | `GowunBatang-Bold.ttf` | https://github.com/google/fonts/tree/main/ofl/gowunbatang | 두 굵기 합쳐 약 16.6MB(굵은 것 하나만 받으면 그 절반쯤) | Title, Big 변형, 이름 |
| 손글씨 | `NanumPenScript-Regular.ttf` | https://github.com/google/fonts/tree/main/ofl/nanumpenscript | 약 3.2MB | Note 변형(날, 때) |
| 도구 | fonttools(`pip install fonttools`) | https://pypi.org/project/fonttools/ | 약 5MB | 줄이기 |

각 폴더의 `OFL.txt`도 함께 받아 앱의 "만든 사람과 출처" 화면에 넣음(출시 계획 6장).

## 줄이는 법

남기는 글자는 자주 쓰는 한글 2,350자(KS X 1001)와 `godot/` 안의 JSON과 스크립트에 나오는 글자, ASCII. 12월 3일에 세어 보니 2,459자이고, 내용에 나오는 한글은 모두 2,350자 안에 있었음.

```bash
python3 godot/tools/fonts/subset.py --chars-only
```

```bash
python3 godot/tools/fonts/subset.py --src=/받은/글꼴/폴더
```

줄인 파일은 `godot/assets/fonts/`에 같은 이름으로 들어감. 테마(`ui/theme/notebook_theme.gd`의 `FONT_*`)가 이 자리를 먼저 보고, 없으면 시스템 글꼴로 넘어감. 그래서 파일을 넣기만 하면 화면이 바뀜. 한 글자에 수 KB라 셋 합쳐 2~3MB쯤으로 줄 것으로 봄(줄인 뒤 잼).
