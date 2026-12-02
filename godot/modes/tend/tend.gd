extends Node3D
## 가꾸는 화면의 자리. 주인은 G3.
## 약속(G0): Modes 아래 화면은 Bus.mode를 받아 자기 차례면 켜지고 아니면 꺼짐. 켜진 화면만 카메라와 입력을 가짐.

const MODE_ID := "tend"

@onready var cam: Camera3D = $Camera


func _ready() -> void:
	Bus.mode.connect(_apply)
	_apply(Game.mode)


func _apply(mode_id: String) -> void:
	var on := mode_id == MODE_ID
	visible = on
	process_mode = Node.PROCESS_MODE_INHERIT if on else Node.PROCESS_MODE_DISABLED
	cam.current = on
