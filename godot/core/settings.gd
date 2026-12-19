class_name Settings
extends RefCounted
## 기기 설정. 게임 판(저장)과 따로 두는 이 기기만의 값임.
## 자리: user://settings.cfg (ConfigFile). 게임 판의 저장 user://save.json과 섞지 않음.
## 쓰는 곳: Game.settings.get_value("controls/walk_mode"), Game.settings.set_value("controls/walk_mode", Settings.WALK_STICKS)
## 값을 바꾸면 곧바로 파일에 쓰고 Bus.settings_changed를 보냄(자동 로드가 없을 때는 보내지 않음).
##
## 새 열쇠는 DEFAULTS에 한 줄 더하고 시험(tests/test_project_settings.gd)에 그 기본값을 적음.

const PATH := "user://settings.cfg"

## 걷는 화면의 조작. 기본은 누른 곳으로 걷기(12월 2일 규원이 정함)
const WALK_TAP := "tap"        # 누른 곳으로 걷기, 한 손가락 끌기로 둘러보기
const WALK_STICKS := "sticks"  # 왼손 막대로 걷기, 오른손 끌기로 둘러보기
const WALK_MODES := [WALK_TAP, WALK_STICKS]

## 열쇠는 "갈래/이름". ConfigFile의 [갈래] 이름=값 으로 저장됨
const DEFAULTS := {
	"controls/walk_mode": WALK_TAP,
	"controls/walk_first": false,  # 걷는 화면을 1인칭으로. 거짓이면 3인칭 중간 시점(기본, 12월 18일 규원이 정함). 바꾸는 곳은 WalkMode.set_first_person
	"ui/layout": "auto",          # auto, pc, phone. auto면 폰에서 phone, 그 밖에는 pc(설계 6장). 고르는 것은 Game.ui_layout()
	"ui/scale": 1.0,              # 글자와 단추에 더 곱하는 배율. 1.0이 기준(사람이 바꾸는 설정은 발표 뒤, 설계 6장)
	"graphics/quality": "auto",   # auto 또는 Quality의 단계 이름(phone_low, phone_mid, pc_low, pc_mid, pc_high)
	"graphics/fps": 0,            # 초당 장면 수를 단계 값 대신 고를 때(30 또는 60). 0이면 단계 값
	"dev/team_key": false,        # 팀 열쇠(설정 창의 판 줄을 일곱 번 누름). data/release.json의 teamTools가 참일 때만 뜻이 있음
	"hud/bars_folded": false,     # 아래 띠(가꾸기 도구 칸, 걷기 단추와 글쇠 안내)를 단추 하나로 접었는가. 처음은 펴짐
	"intro/opening_seen": false,  # 오프닝(ui/opening)을 한 번 봤는가. 처음 켤 때 한 번 보이고 참이 됨. 설정의 '오프닝 다시 보기'는 이것과 상관없이 틂
}

var path := PATH
var _cfg := ConfigFile.new()


func _init(file_path: String = PATH) -> void:
	path = file_path


## 파일이 없거나 못 읽으면 기본값으로 시작함
func load_file() -> void:
	_cfg = ConfigFile.new()
	if FileAccess.file_exists(path):
		var err := _cfg.load(path)
		if err != OK:
			push_warning("설정 파일을 못 읽어 기본값으로 시작함: %s (%s)" % [path, error_string(err)])
			_cfg = ConfigFile.new()


func get_value(key: String) -> Variant:
	assert(DEFAULTS.has(key), "모르는 설정 열쇠: " + key)
	var parts := key.split("/")
	var v: Variant = _cfg.get_value(parts[0], parts[1], DEFAULTS[key])
	if key == "controls/walk_mode" and not WALK_MODES.has(v):
		return WALK_TAP
	return v


func set_value(key: String, value: Variant) -> void:
	assert(DEFAULTS.has(key), "모르는 설정 열쇠: " + key)
	var parts := key.split("/")
	_cfg.set_value(parts[0], parts[1], value)
	save_file()
	var tree := Engine.get_main_loop() as SceneTree
	var bus: Node = tree.root.get_node_or_null("Bus") if tree else null
	if bus:
		bus.settings_changed.emit(key, value)


## 임시 파일에 쓰고 이름을 바꿈(쓰다 꺼져도 앞의 파일이 남게)
func save_file() -> Error:
	var tmp := path + ".tmp"
	var err := _cfg.save(tmp)
	if err != OK:
		return err
	return DirAccess.rename_absolute(tmp, path)


func walk_mode() -> String:
	return get_value("controls/walk_mode")
