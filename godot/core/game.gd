extends Node
## 지금 판을 쥐는 자리. 자동 로드 이름은 Game.
## 웹 판의 GD(GD.S, GD.sim, GD.state, GD.SP 등)에 해당함.
##
## G0은 빈 자리와 기기 쪽 몇 가지(설정, 화면 오가기, 입력 갈래, 개발 스위치)만 둠. 규칙(G1)이 아래 자리를 채움.
## 규칙 자체는 core/의 RefCounted 클래스라 시험과 균형 모의는 이 자동 로드 없이 직접 만들어 씀.
## 화면 쪽(World, Modes, UI)만 Game을 봄.
## 이 파일의 주인은 G1임(godot/core/README.md). 다른 세션은 바라는 줄을 보고에 적음.

const MODE_TEND := "tend"
const MODE_WALK := "walk"
const INPUT_TOUCH := "touch"
const INPUT_PC := "pc"
const LAYOUT_PC := "pc"
const LAYOUT_PHONE := "phone"
## PC 창의 가장 작은 크기(설계 3장). 내보낸 판(release)에서만 걺. 개발 중에는 폰 크기 창(1200x540)을 띄워야 해서 걸지 않음
const MIN_WINDOW := Vector2i(1280, 720)

## 지금 판의 상태(웹 판 GD.S). 저장되는 JSON과 같은 꼴. G1이 채움
var state: Dictionary = {}
## 규칙(웹 판 SIM). core/sim.gd의 Sim. G1이 채움
var sim = null
## 구역과 종의 내용(웹 판 GD.ZONES, GD.SP 등). core/content.gd. G1이 채움
var content = null
## 저장과 불러오기(웹 판 GD.state). core/store.gd. G1이 채움
var store = null
## 기기 설정(조작, 그래픽, 배치). 게임 판과 따로 저장됨
var settings := Settings.new()
## 지금 켜진 화면. 바꿀 때는 set_mode를 씀
var mode := MODE_TEND
## 마지막으로 들어온 입력의 갈래. 바뀌면 Bus.input_kind
var input_kind := INPUT_TOUCH if OS.has_feature("mobile") else INPUT_PC


func _ready() -> void:
	settings.load_file()
	apply_graphics()
	if not OS.has_feature("mobile") and not OS.is_debug_build() and DisplayServer.get_name() != "headless":
		get_window().min_size = MIN_WINDOW
	if OS.is_debug_build() and "--touch" in OS.get_cmdline_user_args():
		set_touch_emulation(true)


## 가꾸는 화면과 걷는 화면을 오감. 실제로 카메라와 몸짓을 켜고 끄는 것은 Modes 아래 장면이 Bus.mode를 받아서 함
func set_mode(mode_id: String) -> void:
	if mode_id == mode:
		return
	assert(mode_id in [MODE_TEND, MODE_WALK], "모르는 화면: " + mode_id)
	mode = mode_id
	Bus.mode.emit(mode_id)


## 지금의 품질 단계 이름(Quality의 상수). 그리는 쪽은 Quality.values(Game.quality_tier())로 값을 읽음
func quality_tier() -> String:
	return Quality.resolve(settings.get_value("graphics/quality"))


## 품질 단계를 지금 창에 씀. 설정이 바뀌면 다시 부름(Bus.settings_changed를 받는 쪽이 부르거나 설정 창이 부름).
## 초당 장면 수 제한은 폰과 내보낸 판에서만 걺. 개발 중에 이 컴퓨터에서 빠르기를 재는 일을 막지 않게
func apply_graphics() -> void:
	var cap := OS.has_feature("mobile") or not OS.is_debug_build()
	Quality.apply(quality_tier(), get_tree().root, cap)
	var fps: int = settings.get_value("graphics/fps")
	if cap and fps > 0:
		Engine.max_fps = fps


## 화면 배치: "pc" 또는 "phone". 설정 ui/layout이 auto면 폰에서 phone, 그 밖에는 pc(설계 6장).
## 배치에 따른 글자와 단추의 크기는 ui/layout.gd(G7)가 정함. 사람이 더 곱하는 배율은 ui_scale()
func ui_layout() -> String:
	var l: String = settings.get_value("ui/layout")
	if l == LAYOUT_PC or l == LAYOUT_PHONE:
		return l
	return LAYOUT_PHONE if OS.has_feature("mobile") else LAYOUT_PC


## 글자와 단추에 더 곱하는 배율(기준 1.0)
func ui_scale() -> float:
	return float(settings.get_value("ui/scale"))


## 개발 스위치: 마우스 왼쪽 단추를 손가락 하나로 바꿈(폰 크기 창에서 손가락 조작을 해 볼 때).
## 켜는 법: F2(dev_touch), 또는 실행할 때 -- --touch. 디버그 판에서만 됨
func set_touch_emulation(on: bool) -> void:
	Input.emulate_touch_from_mouse = on
	_set_input_kind(INPUT_TOUCH if on else INPUT_PC)


func _input(event: InputEvent) -> void:
	if OS.is_debug_build() and event.is_action_pressed("dev_touch"):
		set_touch_emulation(not Input.emulate_touch_from_mouse)
		return
	var kind := input_kind_of(event)
	if kind != "":
		_set_input_kind(kind)


## 사건 하나가 손가락인지 PC인지. 어느 쪽도 아니면 ""
## 손가락이 낸 흉내 마우스(device -1)와, 손가락 흉내 스위치가 켜진 동안의 마우스는 PC로 치지 않음
static func input_kind_of(event: InputEvent) -> String:
	if event is InputEventScreenTouch or event is InputEventScreenDrag:
		return INPUT_TOUCH
	if event is InputEventMouse:
		if event.device == InputEvent.DEVICE_ID_EMULATION or Input.emulate_touch_from_mouse:
			return ""
		return INPUT_PC
	if event is InputEventKey:
		return INPUT_PC
	return ""


func _set_input_kind(kind: String) -> void:
	if kind == input_kind:
		return
	input_kind = kind
	Bus.input_kind.emit(kind)
