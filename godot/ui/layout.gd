class_name UiLayout
extends RefCounted
## 배치 하나가 PC와 폰을 고름(설계 6장). 글자와 단추의 크기, 패널의 자리를 여기 한 곳에서 정함.
## 값은 기준 크기(높이 1080)의 화소임. 늘이기가 canvas_items라 창이 작으면 함께 줄어듦.
##
## 부르는 법
##   var m := UiLayout.metrics()          # 지금 배치의 값(사전)
##   UiLayout.kind()                      # "pc" 또는 "phone"
##   UiLayout.insets(viewport)            # 노치와 둥근 모서리만큼 들일 너비(왼, 위, 오른, 아래)
## 시험과 찍기는 Game.settings 를 쓰지 않고(사람의 설정 파일을 건드리지 않게) 아래 override 로 바꿈.

const PC := "pc"
const PHONE := "phone"

## 시험, 찍기용: 비어 있지 않으면 Game.ui_layout() 대신 이 배치를 씀
static var override_kind := ""
## 시험, 찍기용: 폰의 안전 영역을 흉내 냄(기준 화소, 왼 위 오른 아래). 비면 기기의 값
static var override_insets := Rect2()
static var use_override_insets := false

## 배치마다의 값. 글자는 body(본문) small(작은 글, 가장 작은 글자) title(제목) note(손글씨) big(돈 같은 숫자)
## btn: 누르는 것의 높이. pad: 가장자리 여백. gap: 사이
const VALUES := {
	PC: {
		"body": 20, "small": 16, "title": 24, "note": 26, "big": 26,
		"btn": 48, "icon": 26, "pad": 24, "gap": 10, "radius": 6, "border": 1,
		"top_h": 64, "ai_w": 440, "news_w": 380, "toast_w": 600, "toasts": 3,
		"tool_chip_w": 0, "walk_btn": 0, "stg": 24, "meter": 18,
	},
	PHONE: {
		"body": 32, "small": 26, "title": 36, "note": 42, "big": 40,
		"btn": 96, "icon": 44, "pad": 28, "gap": 14, "radius": 10, "border": 2,
		"top_h": 104, "ai_w": 860, "news_w": 820, "toast_w": 1040, "toasts": 1,
		"tool_chip_w": 0, "walk_btn": 132, "stg": 40, "meter": 30,
	},
}

## 가장 작은 글자의 기준(설계 6장). 시험이 이것 아래로 내려간 글자를 찾음
const MIN_SMALL := {PC: 16, PHONE: 26}
## 누르는 것의 가장 작은 높이(설계 6장)
const MIN_BTN := {PC: 48, PHONE: 96}


static func kind() -> String:
	if override_kind == PC or override_kind == PHONE:
		return override_kind
	var g = _game()
	if g == null:
		return PC
	return PHONE if g.ui_layout() == PHONE else PC


static func is_phone() -> bool:
	return kind() == PHONE


## 지금 배치의 값. 사람이 더 곱하는 배율(Game.ui_scale())을 글자와 누르는 것에 곱함
static func metrics() -> Dictionary:
	var k := kind()
	var m: Dictionary = (VALUES[k] as Dictionary).duplicate()
	var s := 1.0
	var g = _game()
	if g != null:
		s = maxf(0.5, g.ui_scale())
	if s != 1.0:
		for key in ["body", "small", "title", "note", "big", "btn", "icon", "walk_btn", "stg", "meter", "top_h"]:
			m[key] = roundi(float(m[key]) * s)
	m["kind"] = k
	m["scale"] = s
	return m


## 손가락인가(마지막 입력). 배치와 따로임(폰 배치여도 마우스로 할 수 있음)
static func touch() -> bool:
	var g = _game()
	return g != null and g.input_kind == g.INPUT_TOUCH


## 노치와 둥근 모서리만큼 들일 너비. 기준 화소(뷰포트 좌표)의 Rect2(왼, 위, 오른, 아래)
## 폰에서만 기기의 안전 영역을 읽음. PC는 0
static func insets(vp: Viewport) -> Rect2:
	if use_override_insets:
		return override_insets
	if not OS.has_feature("mobile") or vp == null:
		return Rect2()
	var screen := DisplayServer.screen_get_size()
	var safe := DisplayServer.get_display_safe_area()
	if screen.x <= 0 or screen.y <= 0 or safe.size.x <= 0:
		return Rect2()
	var view := vp.get_visible_rect().size
	var kx := view.x / float(screen.x)
	var ky := view.y / float(screen.y)
	var l := float(safe.position.x) * kx
	var t := float(safe.position.y) * ky
	var r := float(screen.x - safe.end.x) * kx
	var b := float(screen.y - safe.end.y) * ky
	# 가로 화면은 두 방향으로 돌 수 있으니 노치 쪽을 양옆에 같게 둠(돌려도 자리가 뛰지 않게)
	var side := maxf(l, r)
	return Rect2(side, t, side, b)


## 가장자리 여백(안전 영역을 더함). 왼, 위, 오른, 아래
static func margins(vp: Viewport) -> Rect2:
	var m := metrics()
	var p := float(m.pad)
	var i := insets(vp)
	return Rect2(p + i.position.x, p * 0.6 + i.position.y, p + i.size.x, p * 0.6 + i.size.y)


static func _game():
	var loop := Engine.get_main_loop()
	if loop is SceneTree:
		return (loop as SceneTree).root.get_node_or_null("Game")
	return null
