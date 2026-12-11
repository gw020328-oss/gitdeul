class_name MudCam
extends Node3D
## 갯벌 카메라(바닷가). 판의 남서쪽 가장자리 바로 밖 갯벌에 낮게 놓인 카메라 하나. 처음부터 있음(사지 않음).
## 그 자리(R 안)에 서면 world.hide_at 이 "mud_cam"(탐조대와 같은 규칙: 이웃이 알아채지 않고 바라보기가 멀리까지 됨).
## 걷는 화면에서 그 자리에 서 있으면 펄 바닥 높이(H)의 창(왼쪽 위)이 뜸. 사람이 보는 쪽(앞 70도 안)에서 가장 가까이 나와 있는 게를
## 따라가며 당겨 찍어(게가 창의 세로 1/4쯤) 둘레의 게가 크게 보임. 게가 없으면 사람이 보는 쪽을 넓게 담음.
## 창은 서 있는 동안만 그림(나머지 때는 SubViewport 를 멈춰 폰의 그리기 수를 늘리지 않음).
##   var c := MudCam.new(); parent.add_child(c); c.build(world, spot_m)
##   c.update(world)   장면마다(zone.process)

const R := 0.95  # 서는 자리의 반지름(m)
const H := 0.16  # 카메라 렌즈 높이(땅에서 m)
const FOV := 34.0  # 게가 없을 때
const FOV_MIN := 5.0
const CRAB_R := 14.0  # 따라갈 게의 거리(m)
const FRAME_H := 0.45  # 게 둘레로 담을 세로 폭(m)

var spot := Vector2.ZERO  # 미터
var face := 0.0  # 카메라 몸이 보는 쪽(판 가운데)
var view_on := false
var _layer: CanvasLayer
var _vp: SubViewport
var _cam: Camera3D
var _walk: Node = null
var target := ""  # 지금 따라가는 게(종 id). 시험과 그림이 읽음
var _aim := Vector3.ZERO
var _fov := FOV
var _title: Label
var _root: Control
var _laid_for := Vector2.ZERO
var _laid_btn := Rect2()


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


## 창: 냇가 수중 카메라 창과 같은 자리 규칙(오른쪽 아래, Card, 16:9, 폭은 손가락 36%·PC 27%를 320~620으로).
## 폰에서는 걷는 화면의 오른쪽 단추 줄(앉기, 쌍안경, 사진기) 왼쪽에 붙여 단추를 가리지 않음. 노치(안전 영역)만큼 들임
func _view() -> void:
	_layer = CanvasLayer.new()
	_layer.layer = 4
	_layer.visible = false
	add_child(_layer)
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_layer.add_child(_root)
	_vp = SubViewport.new()
	_vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
	_vp.msaa_3d = Viewport.MSAA_2X
	_cam = Camera3D.new()
	_cam.fov = FOV
	_cam.near = 0.03
	_cam.far = 160.0
	_vp.add_child(_cam)


func _layout() -> void:
	if _vp.get_parent() != null:
		_vp.get_parent().remove_child(_vp)
	for c in _root.get_children():
		_root.remove_child(c)
		c.queue_free()
	var m := UiLayout.metrics()
	_root.theme = NotebookTheme.build(m)
	var vs := get_viewport().get_visible_rect().size
	_laid_for = vs
	var touch := UiLayout.touch()
	var w := clampf(vs.x * (0.36 if touch else 0.27), 320.0, 620.0)
	var panel := PanelContainer.new()
	panel.name = "Panel"
	panel.theme_type_variation = "Card"
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(panel)
	var box := UiKit.vbox(6.0)
	panel.add_child(box)
	var head := UiKit.hbox(8.0)
	head.add_child(UiKit.icon("cam", float(m.get("icon", 26))))
	_title = UiKit.label("갯벌 카메라", "")
	head.add_child(_title)
	box.add_child(head)
	var svc := SubViewportContainer.new()
	svc.stretch = true
	svc.custom_minimum_size = Vector2(w, w * 9.0 / 16.0)
	svc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	svc.add_child(_vp)
	box.add_child(svc)
	var mg := UiLayout.margins(get_viewport())
	var pad := 16.0 if not touch else 12.0
	var right := maxf(pad, mg.size.x)
	var bottom := maxf(float(m.get("btn", 44.0)) * (1.9 if touch else 1.5), mg.size.y + pad)
	# 폰: 오른쪽 단추 줄의 왼쪽에 붙임(단추 줄이 창 높이에 걸칠 때)
	_laid_btn = _btn_rect()
	if _laid_btn.size.x > 0.0:
		var br := _laid_btn
		if br.size.x > 0.0 and br.position.x < vs.x - right:
			right = maxf(right, vs.x - br.position.x + pad)
	panel.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	panel.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	panel.grow_vertical = Control.GROW_DIRECTION_BEGIN
	var ms := panel.get_combined_minimum_size()
	panel.offset_right = -right
	panel.offset_bottom = -bottom
	panel.offset_left = -right - ms.x
	panel.offset_top = -bottom - ms.y
	_vp.size = Vector2i(int(w), int(w * 9.0 / 16.0))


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
	if on and (get_viewport().get_visible_rect().size != _laid_for or _btn_rect() != _laid_btn):
		_layout()
	if on:
		var g: float = world.height_at(spot.x, spot.y)
		var eye := Vector3(spot.x, g + H, spot.y)
		var f := Vector2(-sin(yaw), -cos(yaw))
		var best: Node3D = null
		var bd := 1e9
		for a in get_tree().get_nodes_in_group("actors"):
			if String(a.get("move")) != "burrower" or bool(a.get("gone")) or not (a as Node3D).visible:
				continue
			var ap: Vector3 = (a as Node3D).global_position
			var d := Vector2(ap.x, ap.z) - spot
			var l := d.length()
			if l < 0.3 or l > CRAB_R or d.dot(f) / l < cos(deg_to_rad(70.0)):
				continue
			if l < bd:
				bd = l
				best = a
		var want_aim: Vector3
		var want_fov: float
		if best != null:
			target = String(best.get("sp"))
			want_aim = best.global_position + Vector3(0, 0.03, 0)
			want_fov = clampf(rad_to_deg(2.0 * atan(FRAME_H * 0.5 / maxf(bd, 0.5))), FOV_MIN, FOV)
			_title.text = "갯벌 카메라 · " + _sp_name(target)
		else:
			target = ""
			want_aim = eye + Vector3(f.x, -0.05, f.y) * 4.0
			want_fov = FOV
			_title.text = "갯벌 카메라 · 펄 바닥에서"
		var k := 1.0 if _aim == Vector3.ZERO else 0.15
		_aim = _aim.lerp(want_aim, k)
		_fov = lerpf(_fov, want_fov, k)
		_cam.fov = _fov
		var to := Vector2(_aim.x - eye.x, _aim.z - eye.z)
		var lens := eye + (Vector3(to.x, 0, to.y).normalized() * 0.25 if to.length() > 0.01 else Vector3.ZERO)  # 카메라 몸 밖(렌즈 앞)
		_cam.global_position = lens
		if lens.distance_to(_aim) > 0.05:
			_cam.look_at(_aim, Vector3.UP)
	else:
		target = ""
		_aim = Vector3.ZERO


## 걷는 화면의 오른쪽 단추 줄 자리(폰의 UiWalkBar 단추, 또는 걷는 화면 HUD 단추). 없거나 숨었으면 빈 칸
func _btn_rect() -> Rect2:
	var out := Rect2()
	if _walk == null:
		return out
	var ui: Node = _walk.get_node_or_null("../../UI")
	var bar: Variant = ui.get("walkbar") if ui != null else null
	var hud: Variant = _walk.get("hud")
	for b in [bar.buttons if bar != null else null, hud.buttons if hud != null else null]:
		if b != null and is_instance_valid(b) and (b as Control).is_visible_in_tree() and (b as Control).size.x > 0.0:
			var r := (b as Control).get_global_rect()
			out = r if out.size.x <= 0.0 else out.merge(r)
	return out


func _sp_name(id: String) -> String:
	if Game.content != null and Game.content.sp.has(id):
		return String(Game.content.sp[id].name)
	return id


func _set_on(on: bool) -> void:
	if on == view_on:
		return
	view_on = on
	if on:
		_layout()
	_layer.visible = on
	_vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS if on else SubViewport.UPDATE_DISABLED


## 창을 한 번도 열지 않았으면 작은 화면(_vp)이 아직 어디에도 안 붙어 있어 저절로 지워지지 않음. 구역을 떠날 때 함께 지움
func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE and is_instance_valid(_vp) and _vp.get_parent() == null:
		_vp.free()
