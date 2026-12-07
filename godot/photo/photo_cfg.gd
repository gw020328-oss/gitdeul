class_name PhotoCfg
extends RefCounted
## 관찰 사진의 숫자(G10). 웹 판 config.js 의 photo 를 그대로 data/config.json 에서 읽음(tests/test_photo_cfg.gd 가 웹 판 파일과 견줌).
## 거리는 걷는 화면과 같은 미터가 아니라 "화면에서 틀을 채우는 몫"이라 단위 문제가 없음.
## 사진 그림의 크기만 웹 판의 두 배(설계 9장): 폰 화면이 더 촘촘해서 사진첩에서 흐려 보이지 않게.

## 사진 그림(저장, 결과 카드)의 가로세로를 웹 판(216x144, 384x256)에 곱하는 값
const IMG_SCALE := 2
## 걷는 화면의 시야(세로, 도). 렌즈의 배율은 이 시야에 견줌(modes/walk/walk_cfg.gd 의 FOV 와 같음)
const BASE_FOV := 52.0


static func raw() -> Dictionary:
	var d: Dictionary = Cfg.d()
	return d.get("photo", {})


static func frame_h() -> float:
	return float(raw().get("frameH", 0.76))


## 거리 별: 찍힌 이웃이 틀의 높이나 너비를 이 몫 이상 채우면(아래쪽)
static func fill_lo() -> float:
	return float((raw().get("fill", [0.3, 0.95]) as Array)[0])


## 거리 별: 이 몫 이하로 채우면(위쪽)
static func fill_hi() -> float:
	return float((raw().get("fill", [0.3, 0.95]) as Array)[1])


static func edge() -> float:
	return float(raw().get("edge", 0.015))


static func back() -> float:
	return float(raw().get("back", -0.5))


## 한 번 찍은 뒤 다음을 찍기까지(초)
static func cool() -> float:
	return float(raw().get("cool", 0.6))


## 사진기를 든 동안 걷는 빠르기에 곱하는 값(기본 렌즈)
static func walk_speed() -> float:
	return float(raw().get("walkSpeed", 0.5))


## 저장하는 사진 그림의 크기(화소)
static func thumb() -> Vector2i:
	var t: Array = raw().get("thumb", [216, 144])
	return Vector2i(int(t[0]), int(t[1])) * IMG_SCALE


## 찍은 바로 뒤 결과 카드의 사진 크기(저장하지 않음)
static func big() -> Vector2i:
	var t: Array = raw().get("big", [384, 256])
	return Vector2i(int(t[0]), int(t[1])) * IMG_SCALE


## 저장하는 사진의 품질(0~1)
static func quality() -> float:
	return float(raw().get("jpegQ", 0.62))


## 렌즈 목록: [{id, name, zoom, cost}]
static func lenses() -> Array:
	return raw().get("lenses", [{"id": "base", "name": "기본 렌즈", "zoom": 1, "cost": 0}])


static func lens(id: String) -> Dictionary:
	for l: Dictionary in lenses():
		if l.id == id:
			return l
	return lenses()[0]


## 렌즈의 세로 시야(도). 웹 판 PH.fov: 걷는 화면의 시야 52도에서
static func fov_of(lens_def: Dictionary) -> float:
	return 2.0 * rad_to_deg(atan(tan(deg_to_rad(BASE_FOV * 0.5)) / float(lens_def.zoom)))


## 집의 벽에 걸 오늘의 후보 수(웹 판 CFG.house.today)
static func today_max() -> int:
	var h: Dictionary = Cfg.d().get("house", {})
	return int(h.get("today", 6))
