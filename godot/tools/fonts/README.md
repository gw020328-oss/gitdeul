# tools/fonts

글꼴 줄이기(G7). 웹 판의 글꼴 셋을 앱에 넣을 때 쓰는 글자만 남겨 줄임. 아직 받지 않았음(내려받기는 허락이 먼저).

## 받을 파일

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
