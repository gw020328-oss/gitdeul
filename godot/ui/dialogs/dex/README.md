# 도감의 "이렇게 하면 찾아와요" 카드 길잡이

나영이 채울 카드(GD-46)의 길잡이. 도감에서 이웃을 누르면 그림 칸 아래에 그 이웃이 좋아하는 땅과 꺼리는 것이 칸 기호로 나옴. 글은 없고, 못 만난 이웃에도 실마리로 나옴.

지금은 뼈대만 있음: 좋아하는 땅의 첫 기호 하나(육각형 하나)만 뜸.

## 파일 셋이 어떻게 이어지나

| 파일 | 하는 일 |
|---|---|
| `godot/data/invite_cards.json` | 자료. 종마다 좋아하는 땅(`likes`), 꺼리는 것(`dislikes`), 예보의 출처(`source`). 꼴은 `godot/data/README.md`의 표 |
| `godot/ui/dialogs/dex/invite_card.gd` | 카드. `setup(종 id)`가 자료를 읽어 기호를 그림. 채울 곳은 `# 나영: 여기서부터` |
| `godot/ui/dialogs/dex/dex.gd` | 도감. `_detail` 안의 한 줄 `det.add_child(UiInviteCard.new(m).setup(str(sp.id)))`이 카드를 붙임. 고칠 일 없음 |

그 밖에: 그림 찍기 차림은 `invite_card_shots.gd`(묶음 `dexcard`), 시험은 `godot/tests/test_ui_dex_invite_card.gd`.

다시 쓰는 것(새 그림 파일은 만들지 않음)

- 칸 기호: `UiKit.Swatch`(가꾸는 화면의 칸 고르기 칩에 있는 육각형). 빛깔은 `UiInviteCard.tile_color(칸 id)`
- 위와 아래 세모: `UiTileIcons.Tri.new(true, 크기)`(좋아함), `UiTileIcons.Tri.new(false, 크기)`(꺼림). `ui/hud/tile_icons.gd`
- 길게 누르면 말풍선: `ui/hud/tile_icons.gd`의 `decorate` 아래쪽과 `show_balloon`

## 명령 두 줄

저장소 맨 위(작업 사본 폴더)에서 돌림. 이 작업 사본에서 고도를 처음 돌리면 먼저 `godot --headless --path godot --import`(30초쯤, 창 없음).

그림 찍기(폰과 PC, 만난 쇠기러기와 못 만난 큰고니. 20초쯤, 창은 숨겨짐):

```
python3 godot/tools/shots/run.py shoot --set dexcard --idle=0 --out ~/gitdeul_wt/그림/dex-card
```

시험(1분쯤. 마지막 줄이 `확인 통과`면 됨):

```
godot/tools/check.sh --only=dex_invite
```

## 자료를 뽑는 스크립트

`godot/tools/invite_cards/pick.gd`가 `invite_cards.json`을 다시 씀. 지금은 예시 세 종(`SPECIES`)을 `content/species.json`의 `likes`, `dislikes`에서 읽어 센 것부터 줄 세우고, 예보의 출처(`model` 또는 `rule`)를 붙이는 데까지. 학생 모델에서 뽑는 곳은 `# 나영:` 주석 자리. 화면 없이 돎(몇 초):

```
godot --headless --path godot --script res://tools/invite_cards/pick.gd
```

`씀: res://data/invite_cards.json (3종)`이 나오면 됨. 같은 자료로 다시 돌리면 파일이 바뀌지 않음(`git diff`가 빔). 손으로 고친 줄은 다음에 돌릴 때 덮이니, 뽑기로 정한 뒤에는 스크립트만 고침.

## 채울 차례

하나 할 때마다 그림을 찍어 보고, 시험을 돌림. 시험에 확인을 더해도 됨(지금은 "뼈대는 기호 하나만"을 보는 줄이 있어서 1번을 하면 그 줄을 고쳐야 함).

1. 좋아하는 땅을 줄 세우기: `likes[0]` 하나 대신 `likes`를 모두
2. 꺼리는 것 줄: `dislikes`로 줄을 하나 더
3. 위와 아래 세모: 좋아하는 줄 끝에 위 세모, 꺼리는 줄 끝에 아래 세모
4. 길게 누르면 문장 하나: 카드에 늘 떠 있는 글자는 두지 않음. 문장은 새로 짓지 말고 자료에서
5. 못 만난 이웃일 때의 꼴: 흐리게 하는 식. 만났는지는 `invite_card.gd`의 주석에 적은 한 줄로 앎
6. 나머지 종의 자료: `pick.gd`의 `SPECIES`에 종을 더하고 돌림. 학생 모델에서 뽑는 것은 그 스크립트의 `# 나영:` 자리

## 자주 나는 오류 셋

1. 카드가 아예 안 보임: 자료 파일의 쉼표나 따옴표가 깨졌거나, 종 id가 틀림. 카드는 깨진 자료를 조용히 건너뜀. `python3 -m json.tool godot/data/invite_cards.json`으로 자료가 읽히는지 보고, 종 id를 `content/species.json`의 `id`와 견줌
2. 육각형이 회색: 칸 id가 틀림(예: `paddy`를 `padi`로). `content/zones.json`의 칸 id와 견줌
3. `Mixed use of tabs and spaces for indentation` 또는 `Expected indented block`: 고도 스크립트는 들여쓰기를 탭으로만 함. 편집기가 띄어쓰기로 바꾸지 않게 하고, 둘레 줄과 같은 수의 탭을 씀
