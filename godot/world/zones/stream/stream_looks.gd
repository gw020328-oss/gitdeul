class_name StreamLooks
extends RefCounted
## 봄 냇가의 빛깔과 칸의 생김새. 웹 판 visuals.js(615df0a)의 냇가 칸과 world3d.js 의 냇가 빛깔을
## 그림 방향(docs/그림_방향.md)의 봄 냇가 빛깔표 쪽으로 옮김. 값은 모두 눈에 보이는 빛깔(sRGB)
##
## - 칸의 높이는 규칙과 겹치므로 여기 두지 않고 Content.vis_h 에서 읽음(들녘의 TileLooks 와 같은 약속)
## - veg 는 그 칸에 무엇이 자라는가(stream_scatter.gd 가 읽음)
## - grass 는 풀이 땅을 덮는 정도(꼭짓점 알파. 땅 셰이더의 풀 깔개와 물가 자갈이 읽음, GD-0 세 구역의 땅)

const LOOKS := {
	"riffle": {"c": "bfae8a", "veg": "pebble", "grass": 0.0},  # 여울: 자갈빛 바닥(물에 잠겨 젖은 빛은 stream_land 가 입힘)
	"pool": {"c": "6f7462", "veg": "", "grass": 0.0},  # 깊은 물: 어두운 바닥
	"bankwood": {"c": "8fae5a", "veg": "willow", "rough": 0.08, "grass": 0.8},  # 물가 숲: 버드나무
	"riparian": {"c": "8fae5a", "veg": "willow", "rough": 0.08, "grass": 0.8},
	"bank": {"c": "a7c06e", "veg": "meadow", "grass": 0.92},  # 둔치: 새 풀빛(봄 냇가의 땅 빛)
	"farm": {"c": "b7a777", "veg": "crop", "grass": 0.15},  # 논밭: 갈아 놓은 흙에 봄 작물 줄
	"farmland": {"c": "b7a777", "veg": "crop", "grass": 0.15},
	"village": {"c": "c4b9a4", "veg": "hut", "grass": 0.35},  # 마을: 작은 집 둘
	"weir": {"c": "b1aca2", "veg": "weir", "grass": 0.0},  # 보: 돌을 쌓은 낮은 둑
}

# 땅의 빛깔
const MEADOW := Color("a7c06e")  # 둔치의 풀밭(빛깔표의 땅)
const GRAVEL := Color("c9bfae")  # 자갈밭(빛깔표의 자갈)
const BED := Color("94866a")  # 냇바닥(물에 잠긴 흙과 자갈)
const LEVEE_SLOPE := Color("98b45e")  # 둑의 비탈
const LEVEE_TOP := Color("c7b48c")  # 둑 위의 흙길
const BARLEY := Color("7fae5a")  # 보리밭(빛깔표의 잎)
const TILLED := Color("a98a68")  # 갈아 놓은 밭
const FLOOD := Color("8a8572")  # 물을 댄 논의 바닥
const FIELD_BUND := Color("a3bb67")  # 논밭 사이 둑
const TRAIL := Color("c9b48e")  # 오솔길
const FAR := Color("adc07c")  # 들의 끝(멀리 보이는 너른 들)

# 물 (빛깔표의 물 5FA2A3 이 얕은 물과 깊은 물 사이에 오게).
# GD-0 look-soft: 밝은 하늘빛 물이 땅과 따로 놀아 탁한 풀빛 쪽으로(6fb0a2, 1f5a63 에서. 참고 Bellwater)
const WATER_SHALLOW := Color("80a690")
const WATER_DEEP := Color("2c5a54")
const WATER_FOAM := Color("f4f1ea")

# 물건의 빛깔 (웹 판 PAL 을 빛깔표로)
const LEAF: Array[Color] = [Color("a9c46a"), Color("9cbb5f"), Color("b3c975")]  # 연두: 버드나무, 덤불
const LEAF_DEEP: Array[Color] = [Color("7fae5a"), Color("6e9a4f")]  # 짙은 풀빛
const PINK: Array[Color] = [Color("f1c3cb"), Color("f6d6db")]  # 벚꽃, 꽃잎
const YELLOW := Color("f4d35e")  # 개나리, 민들레
const WHITE := Color("f4efe4")  # 냉이
const VIOLET := Color("a996d8")  # 제비꽃
const STONE: Array[Color] = [Color("b7adb8"), Color("aaa29a"), Color("c4b39c")]  # 돌: 보랏빛 잿빛, 따뜻한 잿빛, 모래빛
const BARK := Color("6f5a4a")
const GRASS := Color("8db35a")


## 칸의 생김새에 높이(h)를 붙여 줌. 모르는 칸은 둔치의 생김새
static func look(content: Content, tile: String) -> Dictionary:
	var l: Dictionary = LOOKS.get(tile, LOOKS["bank"]).duplicate()
	l["h"] = content.vis_h(tile)
	l["snow"] = -1.0
	return l


## 냇바닥 자갈의 빛: 잿빛, 누런빛, 붉은 밤빛이 섞임 (웹 판 brookPebble). t 는 0.38~0.58 쯤
static func pebble(q: float, t: float) -> Color:
	var g := GRAVEL * (t / 0.48)
	if q < 0.5:
		return Color(g.r * 0.98, g.g * 0.96, g.b * 0.92)
	if q < 0.8:
		return Color(g.r * 1.04, g.g * 0.98, g.b * 0.8)
	return Color(g.r * 1.02, g.g * 0.86, g.b * 0.78)
