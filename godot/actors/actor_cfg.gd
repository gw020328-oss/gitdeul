class_name ActorCfg
extends RefCounted
## 이웃의 움직임에 쓰는 숫자와 표(G6). 웹 판 actors.js 의 MOVE, KIND_MOVE, COUNT 와 config.js 의 walk, wary.
## 거리와 빠르기는 웹 판의 땅 단위에 2.7 을 곱해 미터로 씀(world/README.md). 값은 Game.cfg 에서 읽고 없으면 아래 WEB 을 씀.
## 시험(tests/test_actors_cfg.gd)이 웹 판 config.js, actors.js 와 같음을 지킴.

const U := 2.7

## 종마다의 움직임. 없으면 갈래(kind)로 정함
const MOVE := {
	"crane": "walker", "stork": "walker", "swan": "floater", "mallard": "floater", "mandarin": "floater", "kestrel": "hover",
	"scopsowl": "perch", "hawkowl": "perch", "flyingsquirrel": "perch", "seal": "lounger",
}
const KIND_MOVE := {"bird": "ground", "mammal": "ground", "fish": "swim", "crab": "ground", "plant": "plant", "person": "stand"}
## 냇가, 숲, 바닷가에서 웹 판 표보다 먼저 보는 움직임(웹 판의 MOVE, KIND_MOVE 는 그대로 두고 여기서 덮음).
## amphibian 물과 뭍을 오가는 수달, glider 가지에서 가지로 미끄러지는 하늘다람쥐, burrower 구멍으로 숨는 게, shore 갯벌의 새(저어새, 왜가리, 도요)
const ZONE_MOVE := {
	"otter": "amphibian", "flyingsquirrel": "glider", "ghostcrab": "burrower", "fiddler": "burrower", "sandbubbler": "burrower", "mudcrab": "burrower",
	"spoonbill": "shore", "heron": "shore", "spoonbillsandpiper": "shore",
}
## 물고기가 무리 짓는가(피라미, 참갈겨니, 버들치, 은어, 블루길)
const SCHOOL := {"pirami": true, "galgyeoni": true, "beodeulchi": true, "ayu": true, "bluegill": true}
## 물고기가 서는 깊이(0 물낯 ~ 1 바닥). 물빛이 투명하지 않아도 보이는 깊이 안에서만 가라앉음(FISH_MAX_SINK)
const FISH_LEVEL := {"pirami": 0.25, "galgyeoni": 0.35, "ayu": 0.5, "beodeulchi": 0.85, "gamdol": 0.9, "eoreumchi": 0.95, "ssogari": 0.8, "bass": 0.5, "bluegill": 0.4}
## 불청객 물고기만의 모습(actor_intruder_fish.gd). grow 토종 물고기의 크기에 곱하는 배, wake 물살 네모의 한 변(m),
## ends 모형의 주둥이와 꼬리자루 z, girth 몸 가운데의 높이와 몸 높이의 반(모형 자리. 무늬를 그리는 데 씀)
const INTRUDER_FISH := {
	"bass": {"grow": 1.6, "wake": 3.0, "ends": Vector2(0.1725, -0.17), "girth": Vector2(0.067, 0.045)},
	"bluegill": {"grow": 1.45, "wake": 2.6, "ends": Vector2(0.0878, -0.083), "girth": Vector2(0.035, 0.026)},
}
const INTRUDER_BACK := 0.8  # 몸 높이 가운데 물에 잠기는 몫. 나머지(등지느러미)는 물낯 위로 나옴
const INTRUDER_ROLL := 0.3  # 라디안. 옆구리의 무늬가 위에서도 보이게 천천히 뒤척임
const INTRUDER_VEIL := 0.6  # 물빛을 섞는 양에 곱함
const FISH_MIN_DEPTH := 0.04  # m. 물고기가 들어가는 가장 얕은 물(웹 판은 0.135m 였는데 여울이 얕아 낮춤)
const FISH_MAX_SINK := 0.45  # m. 물 속으로 가라앉는 가장 큰 깊이(그보다 깊은 물에서도 이만큼만)
## 땅의 짐승마다의 버릇(웹 판에는 없음. 게임 쪽 규칙). stroll 걷는 빠르기 배, flee 달아나는 빠르기 배, freeze 달아나기 전에 얼어붙는 시간(초),
## dash 달리다 멈추기를 되풀이, zig 달아날 때 지그재그
const TRAITS := {
	"badger": {"stroll": 0.7, "flee": 0.9, "freeze": 1.5},
	"roedeer": {"stroll": 1.0, "flee": 1.8, "freeze": 2.0},
	"chipmunk": {"stroll": 1.0, "flee": 2.2, "dash": true},
	"redsquirrel": {"stroll": 1.0, "flee": 2.2, "dash": true},
	"hare": {"stroll": 1.0, "flee": 2.4, "freeze": 2.5, "zig": true},
	"goral": {"stroll": 0.8, "flee": 1.3, "freeze": 1.5},
	"heron": {"stalk": true},
	"spoonbill": {"sweep": true},
	"spoonbillsandpiper": {"dash": true},
}

## 단계(들름, 머묾, 깃듦)에 따라 몇이 보이는가
const COUNT := {
	"crane": [2, 3, 3], "stork": [1, 1, 3], "swan": [2, 2, 3], "wfgoose": [3, 4, 6], "beangoose": [2, 3, 4], "mallard": [2, 3, 4], "kestrel": [1, 1, 1],
	"fish": [3, 4, 6], "crab": [2, 3, 5], "plant": [3, 5, 8], "mammal": [1, 1, 2], "bird": [1, 2, 3],
}
## 이웃 모형이 그림에서 만든 것(Meshy)인 종. 키는 웹 판 actors.js 의 배율(땅 단위, 마리 순서대로 돎)
const MESHY_H := {"crane": [0.56, 0.54, 0.5], "stork": [0.43], "swan": [0.273, 0.26, 0.25]}
## 받은 Meshy 모형을 간단한 모형의 뼈대에 묶은 종(tools/bake/meshy_in.sh). 파일(<id>_meshy_color.glb)이 있는 종만 바뀌고, 없으면 간단한 모형 그대로.
## 뼈대와 몸짓이 간단한 모형과 같아서 크기, 자리, 움직임은 모두 간단한 모형의 길을 그대로 씀(위의 셋과 다름)
const MESHY_RIG := ["otter", "goral", "flyingsquirrel", "ghostcrab", "spoonbillsandpiper", "seal"]
## 받은 모형이 물에 뜰 때 가라앉는 깊이(m). 몸매가 간단한 모형과 달라 따로 둠. 등이 물 위로 나오는 높이(12cm쯤)는 같음
## 줄기에 매달린 하늘다람쥐의 발바닥 면을 줄기 겉에서 띄우는 높이(m, 모형 배율 1). 줄기가 둥글어 발은 옆구리 쪽에서 닿으므로 음수로 당김
const CLING_LIFT := -0.003
const RIG_SINK := {"otter": 0.19}
## Meshy 의 무늬: "color" 빛깔 덩이(가볍고 폰에 알맞음), "tex" 무늬 그림. 어느 쪽을 쓸지는 규원이 고름(assets/animals/README.md)
const MESHY_LOOK := "color"
## 불러올 수 없는 모형 자리에 서는 임시 덩어리의 키(미터)와 빛깔. 웹 판 BLOB
const BLOB := {"bird": [1.35, "e8e4da"], "fish": [0.67, "8fa0a8"], "mammal": [1.62, "8a6f52"], "crab": [0.16, "b5694a"], "plant": [1.62, "8a9c5a"], "person": [1.7, "6f8f6a"]}

## 웹 판 config.js 의 walk 와 wary (땅 단위). Game.cfg 가 없을 때만 씀
const WEB := {"alert": 1.35, "alertRun": 2.3, "flee": 0.85, "fleeRun": 1.5, "returnAfter": 14, "heavyFly": true}
const WEB_WARY := [1.45, 1.45, 1.0, 0.7]

var alert: float  # 알아채는 거리(걸을 때) m
var alert_run: float
var flee: float  # 달아나는 거리 m
var flee_run: float
var return_after: float  # 놀라 날아간 새가 돌아오기까지 가만히 서 있어야 하는 시간(초)
var heavy_fly: bool  # 두루미, 황새, 큰고니도 놀라면 날아오르는가(받은 몸에 날개를 붙임. actor_big_wings.gd)
var fly_time := 8.0  # 날아오른 새가 사라지기까지(초). 웹 판 A.flyTime
var wary: Array  # 단계(0 처음, 1 들름, 2 머묾, 3 깃듦)마다 거리에 곱하는 값
var raw: Dictionary

static var _cur: ActorCfg = null


func _init(walk: Dictionary = {}, wary_list: Array = []) -> void:
	var w: Dictionary = walk
	if w.is_empty():
		w = WEB
	raw = w
	alert = float(w["alert"]) * U
	alert_run = float(w["alertRun"]) * U
	flee = float(w["flee"]) * U
	flee_run = float(w["fleeRun"]) * U
	return_after = float(w["returnAfter"])
	heavy_fly = Num.truthy(w.get("heavyFly", true))
	wary = wary_list if not wary_list.is_empty() else WEB_WARY


## 지금 판의 숫자(Game.cfg). 판을 새로 읽으면 다시 만듦
static func current() -> ActorCfg:
	var src: Dictionary = Game.cfg.get("walk", {})
	var wl: Array = Game.cfg.get("wary", [])
	if _cur == null or _cur.raw != (src if not src.is_empty() else WEB):
		_cur = ActorCfg.new(src, wl)
	return _cur


## 종 하나의 움직임 이름. sp_id 의 표, 없으면 갈래의 표, 없으면 ground
static func move_of(sp_id: String, kind: String) -> String:
	return String(ZONE_MOVE.get(sp_id, MOVE.get(sp_id, KIND_MOVE.get(kind, "ground"))))


## 단계(1~3)에 따라 몇 마리가 보이는가
static func count_of(sp_id: String, kind: String, stage: int) -> int:
	var arr: Array = COUNT.get(sp_id, COUNT.get(kind, [1, 1, 2]))
	return int(arr[clampi(stage, 1, 3) - 1])


## 종의 장면표(웹 판 photo.js 의 scenes): [{t, stage}], 머묾이나 깃듦에서야 하는 몸짓을 가르는 데 씀.
## 장면표는 Game.cfg.photo.scenes 에 있고, 없는 종은 움직임의 갈래로 정함(웹 판 byMove)
static func scenes_of(sp_id: String, kind: String, mv: String) -> Array:
	var table: Dictionary = Game.cfg.get("photo", {}).get("scenes", {})
	var list: Array = []
	if table.has(sp_id):
		list = table[sp_id]
	else:
		var n: Array = COUNT.get(sp_id, COUNT.get(kind, [1, 1, 2]))
		var grp := func(k: int) -> Dictionary: return {"t": "group", "n": n[k]} if int(n[k]) >= 2 else {"t": "rest"}
		if kind == "plant":
			list = [{"t": "grow"}, {"t": "grow"}, {"t": "grow"}]
		elif mv == "swim":
			list = [{"t": "any"}, {"t": "group"}, {"t": "group"}]
		elif mv == "perch" or mv == "lounger":
			list = [{"t": "any"}, {"t": "rest"}, grp.call(2)]
		elif mv == "floater":
			list = [{"t": "scan"}, {"t": "feed"}, grp.call(2)]
		elif mv == "walker":
			list = [{"t": "scan"}, {"t": "stroll"}, grp.call(2)]
		else:
			list = [{"t": "scan"}, {"t": "rest"}, grp.call(2)]
	var out: Array = []
	for i in list.size():
		out.append({"t": String(list[i].get("t", "")), "stage": i + 1})
	return out


## 그 몸짓이 열리는 단계. 장면표에 없으면 0(모든 단계에서 함). 웹 판 actors.js 의 gate
static func gate_of(sp_id: String, kind: String, mv: String, t: String) -> int:
	for s: Dictionary in scenes_of(sp_id, kind, mv):
		if s.t == t:
			return int(s.stage)
	return 0
