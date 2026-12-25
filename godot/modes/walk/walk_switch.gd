class_name WalkSwitch
extends Node
## 걷는 화면과 가꾸는 화면 오가기(웹 판 main.js 의 setMode 와 view.tw).
## - M(toggle_mode)이나 왼쪽 위의 개발용 단추로 오감. 가꾸는 화면에서도 받아야 해서 늘 돎(PROCESS_MODE_ALWAYS)
## - 화면이 바뀌면 앞 화면의 카메라 자리에서 새 화면의 카메라 자리까지 1.4초 동안 부드럽게(smoothstep) 옮겨 감.
##   옮기는 동안은 이 노드의 카메라가 그리고, 끝나면 새 화면의 카메라에 넘김. 새 화면의 카메라는 그동안 제 자리를 셈해 두면 됨
## - 옮기는 동안은 걷지 않음(walk.settled 거짓). 웹 판과 같음

const DUR := 1.4

var walk  # WalkMode
var tw := 1.0
var cam: Camera3D
var target: Camera3D
var _from := Transform3D.IDENTITY
var _from_fov := 52.0
var _last := Transform3D.IDENTITY
var _last_fov := 52.0
var _has_last := false
var layer: CanvasLayer
var button: Button


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	cam = Camera3D.new()
	cam.name = "SwitchCamera"
	cam.near = 0.05
	cam.far = 400.0
	add_child(cam)
	Bus.mode.connect(func(_m): _begin.call_deferred())
	layer = CanvasLayer.new()
	layer.layer = 6
	add_child(layer)
	button = Button.new()
	button.focus_mode = Control.FOCUS_NONE
	button.position = Vector2(36, 96)  # 개발용. 처음에는 숨김(G7 의 위 띠에 화면 바꾸기 단추가 있음). WalkMode.set_dev_ui 로 켬
	button.visible = false
	button.pressed.connect(toggle)
	layer.add_child(button)
	Bus.input_kind.connect(func(_k): _label())
	_label()


func _label() -> void:
	var phone := Game.input_kind == Game.INPUT_TOUCH or Game.ui_layout() == Game.LAYOUT_PHONE
	button.text = "가꾸기" if Game.mode == Game.MODE_WALK else "걷기"
	button.custom_minimum_size = Vector2(220, 96) if phone else Vector2(140, 50)
	button.add_theme_font_size_override("font_size", 34 if phone else 20)
	button.size = button.custom_minimum_size


## 화면을 바꿈. 옮기는 중이면 무시
func toggle() -> void:
	if tw < 1.0:
		return
	for n in get_tree().get_nodes_in_group("ui_modal"):
		if n is CanvasItem and (n as CanvasItem).is_visible_in_tree():
			return
	# 집 안이면 문을 나온 뒤에 가꾸는 화면으로(막을 거침). 막이 지나는 동안(들어가거나 나오는 중)에 또 누른 것은 무시
	var room := get_tree().get_first_node_in_group("room_root") as RoomRoot
	if room != null and (room.on or room.busy):
		room.leave(true)
		return
	Game.set_mode(Game.MODE_TEND if Game.mode == Game.MODE_WALK else Game.MODE_WALK)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("toggle_mode") and not event.is_echo():
		toggle()
		get_viewport().set_input_as_handled()


func _begin() -> void:
	_label()
	var now := get_viewport().get_camera_3d()
	if now == cam or now == null:
		return  # 이미 옮기는 중(한 장면에 두 번 바뀜). 가던 카메라(target)를 지킴
	target = now
	# 두 화면의 제 카메라 사이에서만 옮김. 찍기 도구처럼 다른 카메라를 세운 쪽이 있으면 손대지 않음
	if not _mode_cam(target) or not _has_last:
		_settle()
		return
	_from = _last
	_from_fov = _last_fov
	tw = 0.0
	walk.settled = false
	cam.fov = _from_fov
	cam.global_transform = _from
	cam.current = true


func _mode_cam(c: Camera3D) -> bool:
	if c == walk.cam:
		return true
	var tend: Node = walk.get_parent().get_node_or_null("Tend") if walk.get_parent() else null
	return tend != null and tend.is_ancestor_of(c)


## 옮기기를 곧바로 끝냄(시험, 첫 화면)
func finish() -> void:
	if tw < 1.0:
		tw = 1.0
		_settle()


func _settle() -> void:
	walk.settled = true
	if target != null and is_instance_valid(target):
		target.current = true


func _process(dt: float) -> void:
	if tw >= 1.0:
		var c := get_viewport().get_camera_3d()
		if c != null and c != cam:
			_last = c.global_transform
			_last_fov = c.fov
			_has_last = true
		return
	if get_viewport().get_camera_3d() != cam:
		# 다른 쪽이 카메라를 가져감(찍기 도구 등): 옮기기를 그만두고 그 카메라를 둠
		tw = 1.0
		walk.settled = true
		return
	tw = minf(1.0, tw + dt / DUR)
	var e := tw * tw * (3.0 - 2.0 * tw)
	if target == null or not is_instance_valid(target):
		finish()
		return
	var to := target.global_transform
	var q := _from.basis.get_rotation_quaternion().slerp(to.basis.get_rotation_quaternion(), e)
	cam.global_transform = Transform3D(Basis(q), _from.origin.lerp(to.origin, e))
	cam.fov = lerpf(_from_fov, target.fov, e)
	if tw >= 1.0:
		_settle()
