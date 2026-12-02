class_name WorldContentStub
extends RefCounted
## G1의 Content가 서기 전까지 땅이 쓰는 작은 대역.
## 구역의 처음 땅(웹 판 content.js의 ZCFG)과 칸의 생김새(웹 판 visuals.js)를 여기 둠.
## Content가 서면 World가 Content에서 같은 이름과 꼴로 받게 바꾸고 이 파일을 지움(바라는 꼴은 world/README.md).
##
## 칸의 생김새: h 높이(땅 단위, 1 = 2.7m), c 흙빛(sRGB 글), veg 자라는 것, snow 눈이 쌓이는 정도, rough 울퉁불퉁함.
## 높이, veg, snow, rough는 웹 판 visuals.js 그대로. 빛깔만 그림 방향의 겨울 들녘 빛깔표 쪽으로 옮김(볏짚 빛 CDA769 둘레).

const WL := -0.05  # 물의 높이(땅 단위). visuals.js WL
const OUT_H := 0.03  # 구역 바깥 땅의 높이

const LOOKS := {
	"paddy": {"h": 0.0, "c": "c9a86e", "veg": "stubble", "snow": -0.08},
	"paddy+watergate": {"h": -0.085, "c": "7a6a52", "veg": "stubble", "snow": -1.0},
	"marsh": {"h": -0.05, "c": "a09a68", "veg": "marsh", "snow": -0.25, "rough": 0.13},
	"water": {"h": -0.34, "c": "6a6c62", "veg": "", "snow": -1.0, "rough": 0.05},
	"reedbed": {"h": -0.02, "c": "b59c6a", "veg": "reed", "snow": -0.16, "rough": 0.04},
	"grass": {"h": 0.05, "c": "c2b07a", "veg": "grass", "snow": 0.0},
	"wood": {"h": 0.1, "c": "8a8160", "veg": "pine", "snow": 0.1, "rough": 0.1},
	"house": {"h": 0.06, "c": "bba684", "veg": "yard", "snow": -0.02},
	"greenhouse": {"h": 0.04, "c": "a99c82", "veg": "", "snow": -0.3},
	"path": {"h": 0.03, "c": "b09674", "veg": "", "snow": -0.5},
	"pavilion": {"h": 0.05, "c": "b2a27a", "veg": "yard", "snow": -0.3},
}

## 구역마다의 처음 땅과 바탕. 웹 판 content.js ZCFG.field 그대로
const ZONES := {
	"field": {
		"rings": 3,
		"base": "grass",
		"snow": true,
		"kind": "field",
		"spawn": "3,-2",
		"start": {"3,-3": "house", "-3,0": "wood", "-3,1": "wood", "-3,2": "wood", "-3,3": "wood", "-2,-1": "wood", "-2,0": "wood", "-2,1": "wood", "1,0": "paddy", "0,0": "paddy", "0,1": "paddy", "1,-1": "paddy", "1,1": "paddy", "2,-1": "paddy", "2,0": "paddy", "-1,1": "paddy", "0,-1": "paddy", "0,2": "paddy", "2,-2": "paddy", "2,1": "paddy", "3,-1": "paddy", "-1,0": "paddy"},
	},
}


static func zone(id: String) -> Dictionary:
	return ZONES.get(id, ZONES["field"])


## 칸의 생김새. 모르는 칸은 풀밭으로 봄(웹 판은 이름으로 어림했음)
static func look(tile: String) -> Dictionary:
	return LOOKS.get(tile, LOOKS["grass"])


## 처음 판의 칸 전부: 열쇠 "q,r"에서 칸 id로. 처음 땅에 없는 칸은 바탕
static func start_tiles(zone_id: String) -> Dictionary:
	var z := zone(zone_id)
	var out := {}
	for p in WorldHex.disk(int(z["rings"])):
		var k := WorldHex.key(p.x, p.y)
		out[k] = z["start"].get(k, z["base"])
	return out
