class_name ForestLooks
extends RefCounted
## 여름 숲 칸의 생김새(흙빛, 자라는 것, 눈, 울퉁불퉁함). 웹 판 visuals.js 의 broadleaf, conifer, valley, rock, clearing 과
## 길, 정자 같은 공통 칸. 높이(h)는 두지 않음(규칙의 Content.vis_h 에서 땅이 읽음).
## 빛깔은 docs/그림_방향.md 의 여름 숲 빛깔표 안에서 고름(sRGB): 땅 6E9A4E, 잎 4F8A4A, 짙은 잎 2F5E3F, 이끼 8AAE58, 바위 8F8C86.
## veg 는 ForestTrees 가 읽는 이름: tree(활엽), fir(침엽), creek(계곡), crag(바위), cut(벤 자리), yard, path, ""

const LOOKS := {
	"broadleaf": {"c": "628f48", "veg": "tree", "snow": -1.0, "rough": 0.10},
	"conifer": {"c": "4f7a4c", "veg": "fir", "snow": -1.0, "rough": 0.10},
	"valley": {"c": "7f9588", "veg": "creek", "snow": -1.0, "rough": 0.03},
	"rock": {"c": "8d8a82", "veg": "crag", "snow": -1.0, "rough": 0.16},
	"clearing": {"c": "a7a05e", "veg": "cut", "snow": -1.0},
	"path": {"c": "9a8560", "veg": "path", "snow": -1.0},
	"pavilion": {"c": "9c9266", "veg": "yard", "snow": -1.0},
}

const FALLBACK := "broadleaf"

## 숲 칸이 나무로 덮이는 종류
const WOODED := ["broadleaf", "conifer"]


static func looks() -> Dictionary:
	return LOOKS.duplicate(true)


## 칸이 나무 숲인가(숲의 이웃과 빛줄기, 고사리가 읽음)
static func is_wooded(tile: String) -> bool:
	return tile in WOODED
