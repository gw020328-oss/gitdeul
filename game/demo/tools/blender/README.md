# 블렌더로 물건 만들기

깃들의 물건(나무, 돌, 탐조대 같은 것)을 블렌더로 만드는 틀이다. 그림의 규칙은 `docs/그림_방향.md`에 있다.

```bash
python3 game/demo/tools/blender/build_props.py field
```

이 한 줄이 블렌더를 화면 없이 띄워 물건을 만들고, glb 로 뽑고, 게임이 읽는 묶음 파일까지 만든다. 블렌더 5.x 가 있어야 한다(자리는 `BLENDER` 환경 변수로 바꿀 수 있다).

| 파일 | 하는 일 |
|---|---|
| `build_props.py` | 한 줄 명령. 블렌더를 부르고, glb 를 `game/demo/models/props_<구역>.js` 로 묶는다 |
| `make_props.py` | 블렌더 안에서 돈다. 물건을 만들어 `game/demo_models/props/<구역>/*.glb` 와 `manifest.json` 으로 뽑고, `--render` 면 시안 그림을 그린다 |
| `kit.py` | 조각(상자, 원기둥, 덩이, 관, 돌림체)과 칠하기, 잇기, 뽑기 |
| `palette.py` | 네 구역의 빛깔표. `docs/그림_방향.md` 의 표와 같은 값 |
| `props_field.py` | 겨울 들녘의 물건. 물건 하나가 함수 하나 |
| `sheet.py` | 시안표, 빛깔표, 견줌 그림(보여 주기용, Pillow 필요) |

새 물건을 더하는 법

1. `props_<구역>.py` 에 함수를 하나 더한다. `Prop('이름')` 을 만들고 조각을 붙인 뒤 `p.finish(budget=세모 수)` 를 돌려준다
2. 맨 아래 `PROPS` 목록에 `(이름, 함수, 한국어 이름)` 을 더한다
3. `build_props.py <구역> --render <폴더>` 로 만들고 그림을 본다. 몇 개만 다시 만들 때는 `--only 이름,이름`
4. 게임의 빛에서 보려면 `node game/demo/tools/art_shots.js <폴더>` (겨울 들녘의 지금 물건을 새 물건으로 바꿔 끼운 화면을 찍는다)

게임에서 쓰는 법은 `game/demo/js/props3d.js` 첫머리에 있다. 아직 `index.html` 과 `build.py` 에는 넣지 않았다(둘째 토막에서 넣는다).
