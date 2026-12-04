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
## 단계(들름, 머묾, 깃듦)에 따라 몇이 보이는가
const COUNT := {
	"crane": [2, 3, 3], "stork": [1, 1, 3], "swan": [2, 2, 3], "wfgoose": [3, 4, 6], "beangoose": [2, 3, 4], "mallard": [2, 3, 4], "kestrel": [1, 1, 1],
	"fish": [3, 4, 6], "crab": [2, 3, 5], "plant": [3, 5, 8], "mammal": [1, 1, 2], "bird": [1, 2, 3],
}
## 이웃 모형이 그림에서 만든 것(Meshy)인 종. 키는 웹 판 actors.js 의 배율(땅 단위, 마리 순서대로 돎)
const MESHY_H := {"crane": [0.56, 0.54, 0.5], "stork": [0.43], "swan": [0.273, 0.26, 0.25]}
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
var heavy_fly: bool  # 두루미, 황새, 큰고니도 놀라면 간단한 모형으로 바꿔 날아오르는가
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
	return String(MOVE.get(sp_id, KIND_MOVE.get(kind, "ground")))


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
