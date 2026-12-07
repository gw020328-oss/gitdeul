# photo

관찰 사진(사진기, 별 매기기, 렌즈, 사진 저장). 주인은 G10. 사진첩 창은 `ui/dialogs/album/`(G10). 웹 판 `game/demo/js/photo.js`를 옮김(설계 11장).

## 사진을 읽는 길 (집의 사진 벽 G13, 도감 표지 G11이 쓰는 것)

사진의 목록과 그림은 노드 없이 `PhotoAlbum`(static 함수)에서만 읽음. `main.tscn`에 사진 노드가 들어가기 전에도, 사진을 한 장도 안 찍었어도 부를 수 있음(빈 목록, 그림 null).

```gdscript
# 오늘 찍은 사진 가운데 벽에 걸 후보. 별이 하나라도 붙은 것만, 별이 많은 순, 많아야 6장(config 의 house.today)
var list: Array = PhotoAlbum.today()
# 각 기록: {id: "p12", sp: "crane", sc: 3, st: 3, q: 1.23, y: 해, d: 날, ph: "day", lens: "tele"}
#   sc 는 장면 칸(1 들름, 2 머묾, 3 깃듦의 장면, 0 장면 없음), st 는 별 0~3

var tex: Texture2D = PhotoAlbum.texture(rec.id)   # 432x288(3:2) 사진 그림. 없으면 null(회색 카드로 둠)
PhotoScenes.name_of(rec.sp, rec.sc)                # "춤", "번갈아 살피기", sc 가 0 이면 "그 밖"
Bus.photo.connect(func(info): ...)                 # 찍을 때마다. info.kept 가 {}가 아니면 사진첩에 들어감. 오늘의 후보는 별이 하나라도 붙으면 늘어남
```

- 그림 크기는 432x288(웹 판의 두 배). 3D 재질에 쓰면 `albedo_texture = tex`. 그림은 `user://photos/<id>.webp`이고 `texture()`가 처음 한 번 읽어 기억해 둠
- 벽에 걸 때는 웹 판처럼 `Game.state.house.wall[칸] = {id, sp, sc, st, y, d}`(기록 하나를 줄여 적음)으로 저장함. 사진 쪽은 `house.wall`에 든 id의 그림 파일을 지우지 않음(사진첩에서 더 좋은 사진에 밀려도 벽의 사진은 남음). 벽에서 내린 사진은 다음에 쓰지 않는 그림을 치울 때(`PhotoAlbum.purge()`, 찍을 때와 아침마다) 지워짐
- 오늘의 후보는 아침이 오면 비게 읽힘(`today()`는 오늘 해와 날의 것만). 어제 것은 벽에 걸지 않았으면 그림도 지워짐
- 도감 표지(G11): `PhotoAlbum.cover(sp_id)`가 그 종의 가장 좋은 한 장의 기록(`{}`이면 사진 없음). 그림은 같은 `texture(cover.id)`
- 사진첩 전체: `PhotoAlbum.records()`(모두) 또는 `records(sp_id)`. `PhotoAlbum.count()`, `total()`은 "찍은 장면의 수 / 채울 수 있는 장면의 수"(장면 칸만, "그 밖"은 안 셈)

사진 파일을 직접 열지 말고 위 함수로만 읽을 것. 파일 이름과 자리, 크기는 바뀔 수 있음.

## 파일

| 파일 | 하는 일 |
|---|---|
| `photo_cfg.gd` (`PhotoCfg`) | 웹 판 `config.js`의 `photo`를 `data/config.json`에서 읽음. 렌즈의 시야 |
| `photo_scenes.gd` (`PhotoScenes`) | 종마다 들름, 머묾, 깃듦의 장면(장면표, 없으면 움직임의 갈래로) |
| `photo_lens.gd` (`PhotoLens`) | 가진 렌즈, 끼운 렌즈, 렌즈 사기 |
| `photo_album.gd` (`PhotoAlbum`) | 사진첩 기록, 표지, 오늘의 후보, 그림 저장과 읽기 |

시험: `tests/test_photo_*.gd`
