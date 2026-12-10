class_name MudCam
extends Node3D
## 갯벌 카메라(바닷가). 판의 남서쪽 가장자리 바로 밖 갯벌에 낮게 놓인 카메라 하나. 처음부터 있음(사지 않음).
## 그 자리(R 안)에 서면 world.hide_at 이 "mud_cam"(탐조대와 같은 규칙: 이웃이 알아채지 않고 바라보기가 멀리까지 됨).
## 걷는 화면에서 그 자리에 서 있으면 펄 바닥 높이(H)에서 사람이 보는 쪽을 담은 창(오른쪽 위)이 뜸. 둘레의 게가 크게 보임.
## 창은 서 있는 동안만 그림(나머지 때는 SubViewport 를 멈춰 폰의 그리기 수를 늘리지 않음).
##   var c := MudCam.new(); parent.add_child(c); c.build(world, spot_m)
##   c.update(world)   장면마다(zone.process)

const R := 0.95  # 서는 자리의 반지름(m)
const H := 0.16  # 카메라 렌즈 높이(땅에서 m)
const FOV := 34.0

var spot := Vector2.ZERO  # 미터
var face := 0.0  # 카메라 몸이 보는 쪽(판 가운데)
var view_on := false
var _layer: CanvasLayer
var _vp: SubViewport
var _cam: Camera3D
var _walk: Node = null


func _init() -> void:
	name = "MudCam"


func build(world: Node3D, spot_m: Vector2) -> void:
	spot = spot_m
	face = atan2(-spot.x, -spot.y)
	var g: float = world.height_at(spot.x, spot.y)
	position = Vector3(spot.x, g, spot.y)
	rotation.y = face
	_prop()
	_view()


func at(x: float, z: float) -> bool:
	return Vector2(x, z).distance_to(spot) < R


## 낮은 말뚝 둘 위에 무른 빛 상자와 렌즈. 둥글고 무광
func _prop() -> void:
	var wood := _mat(Color(0.47, 0.36, 0.26))
	var body := _mat(Color(0.30, 0.38, 0.33))
	var dark := _mat(Color(0.12, 0.13, 0.14))
	for sx in [-0.09, 0.09]:
		var st := MeshInstance3D.new()
		var cy := CylinderMesh.new()
		cy.top_radius = 0.018
		cy.bottom_radius = 0.022
		cy.height = 0.16
		cy.radial_segments = 8
		st.mesh = cy
		st.material_override = wood
		st.position = Vector3(sx, 0.06, -0.02)
		add_child(st)
	var box := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(0.26, 0.13, 0.18)
	box.mesh = bm
	box.material_override = body
	box.position = Vector3(0, H, 0)
	add_child(box)
	var roof := MeshInstance3D.new()
	var rm := BoxMesh.new()
	rm.size = Vector3(0.30, 0.025, 0.24)
	roof.mesh = rm
	roof.material_override = wood
	roof.position = Vector3(0, H + 0.08, 0.02)
	add_child(roof)
	var lens := MeshInstance3D.new()
	var lm := CylinderMesh.new()
	lm.top_radius = 0.045
	lm.bottom_radius = 0.05
	lm.height = 0.06
	lm.radial_segments = 12
	lens.mesh = lm
	lens.material_override = dark
	lens.rotation.x = PI / 2.0
	lens.position = Vector3(0, H, 0.11)  # 앞(+z)이 판 쪽
	add_child(lens)
	for c in get_children():
		(c as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _mat(c: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = 1.0
	m.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
	return m


## 화면 오른쪽 위의 창: 둥근 테 + 펄 높이의 그림 + 이름
func _view() -> void:
	_layer = CanvasLayer.new()
	_layer.layer = 4
	_layer.visible = false
	add_child(_layer)
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_layer.add_child(root)
	var frame := PanelContainer.new()
	frame.name = "Frame"
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.16, 0.15, 0.13, 0.92)
	sb.set_corner_radius_all(14)
	sb.set_content_margin_all(6)
	sb.content_margin_top = 4
	frame.add_theme_stylebox_override("panel", sb)
	frame.anchor_left = 0.60
	frame.anchor_right = 0.985
	frame.anchor_top = 0.15
	frame.anchor_bottom = 0.58
	root.add_child(frame)
	var box := VBoxContainer.new()
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_theme_constant_override("separation", 3)
	frame.add_child(box)
	var name_l := Label.new()
	name_l.text = "갯벌 카메라 · 펄 바닥에서"
	name_l.add_theme_color_override("font_color", Color(0.95, 0.92, 0.84))
	name_l.add_theme_font_size_override("font_size", 15)
	box.add_child(name_l)
	var svc := SubViewportContainer.new()
	svc.stretch = true
	svc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	svc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(svc)
	_vp = SubViewport.new()
	_vp.size = Vector2i(480, 300)
	_vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
	_vp.msaa_3d = Viewport.MSAA_2X
	svc.add_child(_vp)
	_cam = Camera3D.new()
	_cam.fov = FOV
	_cam.near = 0.03
	_cam.far = 160.0
	_vp.add_child(_cam)


## 걷는 화면에서 그 자리에 서 있나. 서 있으면 창을 켜고 카메라를 사람이 보는 쪽으로 돌림
func update(world: Node3D) -> void:
	if _walk == null or not is_instance_valid(_walk):
		_walk = get_tree().get_first_node_in_group("walk_mode") if is_inside_tree() else null
	var on := false
	var yaw := face
	if _walk != null and String(world.mode) == "walk" and _walk.has_method("active") and _walk.active():
		var p: Vector2 = _walk.pos
		on = at(p.x, p.y)
		yaw = float(_walk.yaw)
	_set_on(on)
	if on:
		var g: float = world.height_at(spot.x, spot.y)
		var f := Vector3(-sin(yaw), 0.0, -cos(yaw))
		_cam.global_position = Vector3(spot.x, g + H, spot.y) + f * 0.12
		_cam.global_rotation = Vector3(-0.05, yaw, 0.0)


func _set_on(on: bool) -> void:
	if on == view_on:
		return
	view_on = on
	_layer.visible = on
	_vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS if on else SubViewport.UPDATE_DISABLED
