class_name RoomCfg
extends RefCounted
## 집 안의 숫자(G13). 규칙의 숫자(줄 수, 쉬는 빠르기 등)는 웹 판 config.js 의 house 를 옮긴 data/config.json 에서 읽고(Cfg),
## 여기 있는 것은 방의 치수와 물건 자리, 카메라 자리, 때에 따른 빛(웹 판 room.js 의 상수와 KEYS)임. 자리는 모두 미터.

## 집 칸의 앞에서 문 쪽으로 나가는 방향의 돌림. 땅이 농막을 놓는 돌림(world/zones/field/zone.gd 의 face)과 같아야 함.
## 시험(test_room_door.gd)이 zone.gd 의 값과 같은지 지킴
const HOUSE_FACE := 0.677

## 방의 안 치수(config.json house.room): 너비 3.2, 깊이 2.7, 처마 쪽 벽 2.05, 용마루 2.9
const WT := 0.14  # 벽 두께

## 뒷벽의 창
const WIN := {"x": -0.2, "w": 0.82, "y0": 0.96, "y1": 1.74}

const TIER_SHADOWS := ["pc_low", "pc_mid", "pc_high", "phone_mid"]

## 고정 시점(웹 판 VIEWS). pos, at 은 m, fov 는 세로 시야(도), hfov 는 좁은 화면에서도 지킬 가로 시야(도)
const VIEWS := {
	"main": {"pos": Vector3(0.24, 1.8, 2.5), "at": Vector3(0.0, 0.78, -0.95), "fov": 50.0, "hfov": 78.0},
	"wall": {"pos": Vector3(0.78, 1.5, 0.3), "at": Vector3(0.95, 1.42, -1.35), "fov": 46.0, "hfov": 58.0},
	"rest": {"pos": Vector3(0.62, 1.55, 0.55), "at": Vector3(-0.95, 0.5, -0.85), "fov": 46.0, "hfov": 66.0},
	"bed": {"pos": Vector3(0.3, 1.32, 0.75), "at": Vector3(1.0, 1.1, -1.3), "fov": 48.0, "hfov": 66.0},
}

## 때에 따른 빛(웹 판 KEYS). t 는 하루의 몫(0~1). 같은 순서로 두 마디 사이를 sstep 으로 섞음.
## sun: 창으로 드는 빛 빛깔, si: 세기, el: 높이(라디안), sx: 창에서 옆으로 기운 정도
## sky: 창밖 하늘의 위와 아래 빛깔, land: 창밖 땅에 곱하는 빛깔, hemi: 방을 고루 채우는 빛(세기, 빛깔)
## fill: 문 쪽 창으로 드는 고른 빛, fire: 난로 불빛, ex: 노출, lamp: 등불(0~1), star: 별(0~1)
const KEYS := [
	{"t": 0.00, "sun": [1, .66, .58], "si": .7, "el": .22, "sx": .55, "sky": [[.42, .45, .62], [.92, .70, .62]], "land": [.62, .58, .66], "hemi": .16, "hc": [.75, .72, .86], "fill": 2.5, "fc": [.8, .74, .9], "fire": 4.0, "ex": 1.0, "lamp": .7, "star": .25},
	{"t": 0.13, "sun": [1, .90, .76], "si": 3.4, "el": .48, "sx": .5, "sky": [[.50, .66, .86], [.90, .88, .84]], "land": [1, 1, 1], "hemi": .5, "hc": [.86, .9, 1], "fill": 11, "fc": [.9, .93, 1], "fire": 2.6, "ex": .92, "lamp": 0.0, "star": 0.0},
	{"t": 0.40, "sun": [1, .95, .86], "si": 4.4, "el": .78, "sx": -.2, "sky": [[.48, .66, .88], [.88, .90, .90]], "land": [1.02, 1.02, 1.03], "hemi": .48, "hc": [.86, .9, 1], "fill": 12, "fc": [.93, .96, 1], "fire": 2.4, "ex": .9, "lamp": 0.0, "star": 0.0},
	{"t": 0.60, "sun": [1, .80, .58], "si": 3.8, "el": .42, "sx": -.55, "sky": [[.56, .64, .80], [.98, .84, .68]], "land": [1, .92, .82], "hemi": .42, "hc": [.96, .9, .84], "fill": 9, "fc": [1, .92, .84], "fire": 2.8, "ex": .92, "lamp": 0.0, "star": 0.0},
	{"t": 0.70, "sun": [1, .55, .28], "si": 3.4, "el": .16, "sx": -.8, "sky": [[.36, .36, .58], [1, .52, .3]], "land": [.9, .62, .48], "hemi": .24, "hc": [.92, .72, .62], "fill": 4, "fc": [1, .74, .58], "fire": 3.6, "ex": .98, "lamp": .85, "star": 0.0},
	{"t": 0.79, "sun": [.86, .44, .34], "si": .8, "el": .06, "sx": -.85, "sky": [[.16, .17, .34], [.72, .36, .32]], "land": [.42, .32, .38], "hemi": .1, "hc": [.52, .46, .62], "fill": 1.2, "fc": [.6, .55, .78], "fire": 4.4, "ex": 1.0, "lamp": 1.0, "star": .3},
	{"t": 0.86, "sun": [.55, .66, 1], "si": .7, "el": .62, "sx": .3, "sky": [[.05, .07, .15], [.12, .15, .26]], "land": [.16, .19, .29], "hemi": .04, "hc": [.4, .5, .8], "fill": .45, "fc": [.5, .6, 1], "fire": 4.8, "ex": 1.0, "lamp": 1.0, "star": 1.0},
	{"t": 1.00, "sun": [.55, .66, 1], "si": .6, "el": .66, "sx": .2, "sky": [[.04, .05, .12], [.10, .12, .22]], "land": [.13, .15, .24], "hemi": .035, "hc": [.4, .5, .8], "fill": .4, "fc": [.5, .6, 1], "fire": 4.8, "ex": 1.0, "lamp": 1.0, "star": 1.0},
]


## 규칙의 숫자(웹 판 CFG.house). Game 이 없는 시험에서도 읽힘
static func house() -> Dictionary:
	return Cfg.d().house


static func room_w() -> float:
	return float(house().room.w)


static func room_d() -> float:
	return float(house().room.d)


static func eave() -> float:
	return float(house().room.eave)


static func ridge() -> float:
	return float(house().room.ridge)


static func x0() -> float:
	return -room_w() * 0.5


static func x1() -> float:
	return room_w() * 0.5


static func z0() -> float:
	return -room_d() * 0.5


static func z1() -> float:
	return room_d() * 0.5


## 사진을 거는 두 줄: 침대 머리 위 뒷벽. x 범위와 줄 높이(위, 아래)
static func photo_x0() -> float:
	return x1() - 1.12


static func photo_x1() -> float:
	return x1() - 0.22


const PHOTO_Y := [1.62, 1.28]


## 하루의 몫 t 에 맞는 두 마디 사이를 섞은 빛 값. 키마다 숫자 배열은 배열로, 수는 수로 섞음
static func light_at(t: float) -> Dictionary:
	var tt := clampf(t, 0.0, 1.0)
	var i := 0
	while i < KEYS.size() - 2 and tt > float(KEYS[i + 1].t):
		i += 1
	var a: Dictionary = KEYS[i]
	var b: Dictionary = KEYS[i + 1]
	var f := _sstep(float(a.t), float(b.t), tt)
	var out := {}
	for k in a:
		if k == "t":
			continue
		out[k] = _mix(a[k], b[k], f)
	# 해 질 녘에서 밤으로 넘어갈 때는 해가 지고 달이 뜸: 세기를 한 번 0 으로 내렸다가 올리고 방향은 한가운데서 바뀜
	if float(a.t) == 0.79:
		out["si"] = _mix(a.si, b.si, f) * absf(f * 2.0 - 1.0)
		out["el"] = a.el if f < 0.5 else b.el
		out["sx"] = a.sx if f < 0.5 else b.sx
	out["f"] = f
	return out


static func _mix(x: Variant, y: Variant, f: float) -> Variant:
	if x is Array:
		var r := []
		for k in (x as Array).size():
			r.append(_mix(x[k], y[k], f))
		return r
	return float(x) + (float(y) - float(x)) * f


static func _sstep(a: float, b: float, x: float) -> float:
	var t := clampf((x - a) / maxf(b - a, 1e-6), 0.0, 1.0)
	return t * t * (3.0 - 2.0 * t)


static func col(v: Array) -> Color:
	return Color(float(v[0]), float(v[1]), float(v[2]))
