# photo

관찰 사진(사진기, 별 매기기, 렌즈, 사진 저장). 주인은 G10. 사진첩 창은 `ui/dialogs/album/`(G10). 웹 판 `game/demo/js/photo.js`를 옮김(설계 11장).

## 사진을 읽는 길 (집의 사진 벽 G13, 도감 표지 G11이 쓰는 것)

사진의 목록과 그림은 노드 없이 `PhotoAlbum`(static 함수)에서만 읽음. `main.tscn`에 사진 노드가 들어가기 전에도, 사진을 한 장도 안 찍었어도 부를 수 있음(빈 목록, 그림 null).

```gdscript
# 오늘 찍은 사진 가운데 벽에 걸 후보. 별이 하나라도 붙은 것만, 별이 많은 순, 많아야 6장(config 의 house.today)
var list: Array = PhotoAlbum.today()
# 각 기록: {id: "p12", sp: "crane", sc: "3", st: 3, q: 1.23, y: 해, d: 날, ph: "day", lens: "tele"}
#   sc 는 장면 칸을 글로("1" 들름, "2" 머묾, "3" 깃듦의 장면, 장면이 없으면 ""). 집의 벽이 이 꼴로 받음. 사진첩의 records(), cover() 안의 sc 는 정수(0~3). st 는 별 0~3

var tex: Texture2D = PhotoAlbum.texture(rec.id)   # 432x288(3:2) 사진 그림. 없으면 null(회색 카드로 둠)
PhotoScenes.name_of(rec.sp, rec.sc)                # "춤", "번갈아 살피기". sc 는 정수나 "3" 같은 글, 0 이면 "그 밖", ""이면 ""
Bus.photo.connect(func(info): ...)                 # 찍을 때마다. info.kept 가 {}가 아니면 사진첩에 들어감. 오늘의 후보는 별이 하나라도 붙으면 늘어남
```

- 그림 크기는 432x288(웹 판의 두 배). 3D 재질에 쓰면 `albedo_texture = tex`. 그림은 `user://photos/<id>.webp`이고 `texture()`가 처음 한 번 읽어 기억해 둠
- 벽에 걸 때는 웹 판처럼 `Game.state.house.wall[칸] = {id, sp, sc, st, y, d}`(기록 하나를 줄여 적음)으로 저장함. 사진 쪽은 `house.wall`에 든 id의 그림 파일을 지우지 않음(사진첩에서 더 좋은 사진에 밀려도 벽의 사진은 남음). 벽에서 내린 사진은 다음에 쓰지 않는 그림을 치울 때(`PhotoAlbum.purge()`, 찍을 때와 아침마다) 지워짐
- 오늘의 후보는 아침이 오면 비게 읽힘(`today()`는 오늘 해와 날의 것만). 어제 것은 벽에 걸지 않았으면 그림도 지워짐
- 도감 표지(G11): `PhotoAlbum.cover(sp_id)`가 그 종의 가장 좋은 한 장의 기록(`{}`이면 사진 없음). 그림은 같은 `texture(cover.id)`
- 사진첩 전체: `PhotoAlbum.records()`(모두) 또는 `records(sp_id)`. `PhotoAlbum.count()`, `total()`은 "찍은 장면의 수 / 채울 수 있는 장면의 수"(장면 칸만, "그 밖"은 안 셈)

사진 파일을 직접 열지 말고 위 함수로만 읽을 것. 파일 이름과 자리, 크기는 바뀔 수 있음.

## 사진을 찍는 길 (G10, 12월 7일)

찍기와 사진첩은 걷는 화면(G4)과 화면 틀(G7)의 파일을 고치지 않고 열린 자리만 써서 붙임. 붙이려면 아래 "붙이는 줄"이 필요함.

- 별 매기기(`PhotoJudge`): 웹 판 `photo.js`의 judge 그대로. 카메라의 자리와 시야, 화면 크기, 이웃 목록을 받아 틀(화면 높이의 0.76, 3:2) 안의 이웃 하나를 정해 별 셋(거리, 구도, 몸짓)을 따로 매김. 놀라 날아가거나 물러나는 이웃은 망침. 투영은 직접 셈해서 창이 없어도 같은 값. 숫자는 모두 `data/config.json`의 `photo`(웹 판 `config.js`와 같음)
  - 웹 판과 다른 것 하나: 가림 판정. 웹 판은 모형 그물에 빛줄기를 쏘았지만 고도 판의 땅과 물건에는 충돌 모양이 없어서, 땅 높이를 따라 걸으며(0.4m) 재고 바위와 나무는 `world.solids_near`의 둥근 막힘(2.5m 높이)으로 봄
- 사진기 장치(`PhotoRig`, `photo.tscn`): 시작하면 `walk.cam_ready`를 켜서 V 키와 사진기 단추가 듣게 함. 든 동안 시야를 끼운 렌즈의 것으로 덮고(걷는 화면 다음에 돎, `process_priority` 10) 걷는 빠르기에 `photo.walkSpeed`를 곱함. 틀, 셔터(Space, 둥근 단추, PC는 끌지 않은 클릭), 렌즈 칩(숫자 1 2 3, 휠, 칩), 내리기, 결과 카드는 자기 층(6, 걷는 화면의 단추 5 위, 창 10 아래)에 그림. 사진 그림은 그 장면의 3D 화면에서 틀만 오려(단추와 글은 빼고) 432x288로 저장
- 사진첩 창(`ui/dialogs/album/album.gd`, `UiAlbum`): 구역 갈래, 렌즈 줄(끼우기, 사기), 이웃마다 세 장면 칸(장면 없는 사진이 표지면 "그 밖" 넷째 칸), 칸을 누르면 큰 사진, 이웃 이름을 누르면 도감
- 저장: 게임 저장 `Game.state.photo`(기록 목록. 열쇠는 문자열이라 JSON을 거쳐도 그대로). 사진 그림은 `user://photos/<기록 id>.webp`. 설계 9장은 `<종>_<칸>.webp`로 적었지만, 벽에 건 사진과 오늘의 후보가 사진첩에서 밀려난 뒤에도 남아야 해서 기록 id로 이름 붙임

### 붙이는 줄 (총괄이 통합할 때)

1. `main.tscn`: `res://photo/photo.tscn`을 `Modes` 옆에 `Photo` 노드로 놓음(걷는 화면과 이웃 뿌리를 그룹 `walk_mode`, `actors_root`로 찾음)
2. `ui/ui.gd`(G7): `relayout`에서 `album = UiAlbum.new()`를 다른 창처럼 만들고 `setup(self, m, mg)`, `closed`를 `_next_queued`에 잇고, `screens["album"] = func(): album.open()`, 열려 있던 것을 다시 열 때 `keep`에 `album` 추가, P 키(`open_album` 동작)는 `screens["album"]` 호출. 위 띠의 단추는 `Release.album`이 켜졌을 때(`tests/test_core_release_four.gd`는 아직 "사진첩 창이 없어 거짓"을 바라니 그 시험과 함께 바꿈)
3. 선택(G4): 사진기를 든 동안 화면을 누르면 누른 곳으로 걷는데(`walk.tap_at`은 `active()`만 봄), `cam_on`이면 무시하면 좋음. 망원으로 멀리 있는 이웃을 바라보게 하려면(웹 판 `bin_k > 0.8`) `walk_watch.gd`가 `cam_on`이고 망원 렌즈이면 `bin_k`를 1처럼 셈하도록 한 줄

## 사진 그림 찍기

`tools/shots/sets.json`의 `photo_*` 장면(차림은 `photo/dev/photo_shots.gd`). `python3 godot/tools/shots/run.py --set=photo_cam_phone,photo_card_phone,photo_album_phone --out=/절대/자리`. 사진을 진짜로 찍어 결과 카드와 사진첩에 넣음.

## 파일

| 파일 | 하는 일 |
|---|---|
| `photo_cfg.gd` (`PhotoCfg`) | 웹 판 `config.js`의 `photo`를 `data/config.json`에서 읽음. 렌즈의 시야 |
| `photo_scenes.gd` (`PhotoScenes`) | 종마다 들름, 머묾, 깃듦의 장면(장면표, 없으면 움직임의 갈래로) |
| `photo_lens.gd` (`PhotoLens`) | 가진 렌즈, 끼운 렌즈, 렌즈 사기 |
| `photo_album.gd` (`PhotoAlbum`) | 사진첩 기록, 표지, 오늘의 후보, 그림 저장과 읽기 |
| `photo_judge.gd` (`PhotoJudge`) | 별 매기기(거리, 구도, 몸짓), 망침, 틀과 투영, 가림 |
| `photo_rig.gd` (`PhotoRig`), `photo.tscn` | 사진기 장치: 시야 덮기, 틀과 단추, 찍기, 사진 오려 내기, 결과 카드 |
| `photo_stars.gd` (`PhotoStars`) | 별 셋 그림 |
| `dev/photo_shots.gd` | 그림 찍기 차림 |

시험: `tests/test_photo_*.gd`
