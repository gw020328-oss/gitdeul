class_name WalkCfg
extends RefCounted
## 걷는 화면의 숫자. 웹 판 config.js 의 walk 를 미터로 바꾼 것(땅 단위 하나 = 2.7m, world/README.md).
## 값은 Game.cfg["walk"](G1 이 data/config.json 에서 읽음)에서 오고, 없으면 아래 WEB 을 씀.
## 시험(tests/test_walk_cfg.gd)이 웹 판 config.js 의 숫자와 같음을 지킴.

const U := 2.7

## 웹 판 config.js 의 walk (땅 단위, 초, 도). Game.cfg 가 없을 때만 씀
const WEB := {
	"speed": 0.8, "run": 1.7, "eye": 0.5, "watchTime": 3.5, "watchRange": 2.8,
	"alert": 1.35, "alertRun": 2.3, "flee": 0.85, "fleeRun": 1.5, "pick": 0.45, "returnAfter": 14,
	"pathWary": 0.6, "hideRange": 3, "hideR": 0.3, "binocRange": 3.5, "binocFov": 14, "binocSpeed": 0.15,
}

## 웹 판 walk.js 안의 숫자 (땅 단위)
const DEEP_U := 0.165  # 못 들어가는 물 깊이(0.45m)
const BODY_U := 0.085  # 몸의 반지름(0.23m)
const SIT_DROP_U := 0.22  # 앉으면 눈이 내려가는 만큼
const BOB_U := 0.006  # 걸을 때 눈이 흔들리는 만큼
const ACTOR_GAP_U := 0.34  # 이웃 몸에 닿는 거리
const FOV := 52.0  # 걷는 화면의 시야(세로, 도). 웹 판 three.js 의 fov 도 세로
const TURN := 1.5  # Q, E, 화살표로 도는 빠르기(라디안/초)
const PITCH_MAX := 1.1  # 위아래로 볼 수 있는 끝(라디안)
const MOUSE_LOOK := 0.0026  # 마우스 한 화소에 도는 라디안(웹 판 그대로)
const HIDE_WATCH := 2.0  # 숨는 자리 안에서 도감에 적히기까지(초). 밖은 watch_time(3.5초). 웹 판에는 없음(GD-46)
const STILL_WATCH := 0.4  # 이만큼 가만히 서 있어야 바라보기가 시작됨(초)
const CONE := 0.86  # 바라보기: 화면 가운데에서 이웃까지의 코사인
const CONE_BINOC := 0.975
const FLOAT_RANGE := 1.25  # 떠 있는 새, 떠서 사냥하는 새는 바라보기 거리가 이만큼 더 김
const SIT_SPEED_FALLBACK := 12.0  # 앉아 있으면 시간이 빨리 감(config.js sitSpeed)
## 숨죽이고 기다리기(앉기, 12월 10일 회의): 이웃이 알아채는 거리와 달아나는 거리에 곱하는 값. 길 위 배율(pathWary 0.6)과 곱해짐.
## 탐조대(아예 알아채지 않음)보다 약하게. Game.cfg.walk.sitWary 가 있으면 그것(웹 판 config.js walk.sitWary)
const SIT_WARY_FALLBACK := 0.7

var speed: float  # 걷기 m/s
var run: float  # 뛰기 m/s
var eye: float  # 눈높이 m
var watch_time: float  # 초
var watch_range: float  # m
var alert: float
var alert_run: float
var flee: float
var flee_run: float
var pick: float  # 흔적과 폐비닐을 줍는 거리 m
var return_after: float  # 초
var path_wary: float  # 배율
var hide_range: float  # 배율
var hide_r: float  # m
var binoc_range: float  # 배율
var binoc_fov: float  # 도
var binoc_speed: float  # 배율
var deep: float  # m
var body: float  # m
var sit_drop: float
var bob: float
var actor_gap: float
var sit_speed: float
var sit_wary: float  # 배율
var raw: Dictionary


func _init(src: Dictionary = {}) -> void:
	var w: Dictionary = src
	if w.is_empty():
		w = WEB
	raw = w
	speed = float(w["speed"]) * U
	run = float(w["run"]) * U
	eye = float(w["eye"]) * U
	watch_time = float(w["watchTime"])
	watch_range = float(w["watchRange"]) * U
	alert = float(w["alert"]) * U
	alert_run = float(w["alertRun"]) * U
	flee = float(w["flee"]) * U
	flee_run = float(w["fleeRun"]) * U
	pick = float(w["pick"]) * U
	return_after = float(w["returnAfter"])
	path_wary = float(w["pathWary"])
	hide_range = float(w["hideRange"])
	hide_r = float(w["hideR"]) * U
	binoc_range = float(w["binocRange"])
	binoc_fov = float(w["binocFov"])
	binoc_speed = float(w["binocSpeed"])
	deep = DEEP_U * U
	body = BODY_U * U
	sit_drop = SIT_DROP_U * U
	bob = BOB_U * U
	actor_gap = ACTOR_GAP_U * U
	sit_speed = SIT_SPEED_FALLBACK
	sit_wary = float(w.get("sitWary", SIT_WARY_FALLBACK))


## 지금 판의 숫자(Game.cfg 가 있으면 그것)
static func current() -> WalkCfg:
	var src: Dictionary = Game.cfg.get("walk", {})
	var c := WalkCfg.new(src)
	if Game.cfg.has("sitSpeed"):
		c.sit_speed = float(Game.cfg["sitSpeed"])
	return c
