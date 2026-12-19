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

## 땅의 바닥(GD-0 세 구역의 땅). 칸마다 땅 꼭짓점의 빛깔(sRGB)과 풀이 덮는 정도(0 숲 바닥, 1 풀밭).
## 땅 셰이더(zone_floor 1)가 풀이 덮지 않은 곳에 낙엽, 이끼, 드러난 흙을 섞음. 칸의 갈래가 가꾸는 화면에서 갈려 보이게:
## 활엽수림은 누런 낙엽과 이끼, 침엽수림은 붉은 밤빛 솔잎 바닥(더 어둡고 고름), 벤 자리는 밝은 풀밭, 계곡은 젖은 이끼, 바위는 잿빛 이끼
## GD-0 look-soft: 나무 밑 바닥이 가꾸는 화면에서 짙은 올리브로 가라앉아 조금 밝힘(활엽 66643a, 침엽 5e4a32, 계곡 5d7048, 바위 7c7a62 에서). 칸끼리의 차이는 그대로
const FLOOR := {
	"broadleaf": {"c": "76763f", "grass": 0.3},
	"conifer": {"c": "6c5638", "grass": 0.05},
	"valley": {"c": "6a7e52", "grass": 0.45},
	"rock": {"c": "88866c", "grass": 0.3},
	"clearing": {"c": "93a25a", "grass": 0.92},
	"path": {"c": "8a7452", "grass": 0.3},
	"pavilion": {"c": "8f8c5e", "grass": 0.6},
}

const FALLBACK := "broadleaf"

## 숲 칸이 나무로 덮이는 종류
const WOODED := ["broadleaf", "conifer"]


static func looks() -> Dictionary:
	return LOOKS.duplicate(true)


## 칸이 나무 숲인가(숲의 이웃과 빛줄기, 고사리가 읽음)
static func is_wooded(tile: String) -> bool:
	return tile in WOODED
