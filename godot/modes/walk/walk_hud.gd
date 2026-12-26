class_name WalkHud
extends Node
## 걷는 화면의 개발용 화면. G7(화면)의 단추와 안내가 서기 전까지 쓰는 작은 것.
##   - 손가락이면 오른쪽 아래에 단추(앉기, 쌍안경, 사진기 자리), PC면 아래에 키 안내 한 줄
##   - 막대 방식이면 손가락을 댄 자리에 막대
##   - 바라보는 동안 화면 가운데에 작은 진행 고리(도감에 적기 obs, 조용히 지켜보기 look_k)
##   - 바라보는 대상(look_sp) 머리 위에 작은 세모(겹친 이웃 가운데 누구를 보는지. 12월 10일 회의)
##   - 숨는 자리 안에서는 보이는 이웃마다 작은 점, 종마다 하나에 이름(WalkHide.marks)
##   - 누른 곳으로 걸을 때 가려는 땅에 둥근 표시(3D)
##   - 개발 판에서만: 걷는 방식 바꾸기, 대역 이웃 부르기
## 단추, 키 안내, 개발용 단추는 처음에 꺼져 있음(G7 의 화면 ui/hud/walk_bar.gd 가 같은 일을 함). 켜는 법은 WalkMode.set_dev_ui.
## 막대, 바라보기 고리, 쌍안경 테, 가려는 곳 표시는 늘 이 파일이 그림

const BTN_H_PHONE := 110.0
const BTN_H_PC := 52.0
## 쌍안경 테: 둥근 두 구멍 밖을 어둡게(가장자리는 부드럽게)
const BINOC_SHADER := """
shader_type canvas_item;
uniform float k = 0.0;
uniform vec2 size = vec2(1920.0, 1080.0);
void fragment() {
	vec2 p = UV * size;
	vec2 c = size * 0.5;
	float r = size.y * 0.46;
	float off = r * 0.62;
	float d = min(length(p - c + vec2(off, 0.0)), length(p - c - vec2(off, 0.0)));
	float a = smoothstep(r - 10.0, r + 4.0, d);
	COLOR = vec4(0.04, 0.04, 0.05, a * k);
}
"""

var walk  # WalkMode
var show_dev_ui := false
var layer: CanvasLayer
var root: Control
var buttons: VBoxContainer
var hint: Label
var dev_box: HBoxContainer
var overlay: Control
var marker: MeshInstance3D
var binoc_mask: ColorRect
var _marker_t := 0.0
var _btn := {}
var names_k := 0.0  # 숨는 자리 안의 이름이 드러난 정도


func _ready() -> void:
	layer = CanvasLayer.new()
	layer.name = "WalkHud"
	layer.layer = 5
	add_child(layer)
	root = Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(root)
	binoc_mask = ColorRect.new()
	binoc_mask.set_anchors_preset(Control.PRESET_FULL_RECT)
	binoc_mask.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sh := Shader.new()
	sh.code = BINOC_SHADER
	var sm := ShaderMaterial.new()
	sm.shader = sh
	binoc_mask.material = sm
	binoc_mask.visible = false
	root.add_child(binoc_mask)
	overlay = _Overlay.new()
	overlay.hud = self
	overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(overlay)

	buttons = VBoxContainer.new()
	buttons.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	buttons.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	buttons.grow_vertical = Control.GROW_DIRECTION_BEGIN
	buttons.add_theme_constant_override("separation", 18)
	root.add_child(buttons)
	_btn.sit = _button(buttons, "기다리기", func(): walk.set_sit(not walk.sit))
	_btn.binoc = _button(buttons, "쌍안경", func(): walk.set_binoc(not walk.binoc))
	_btn.cam = _button(buttons, "사진기", func(): walk.set_cam(not walk.cam_on))

	hint = Label.new()
	hint.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	hint.grow_horizontal = Control.GROW_DIRECTION_BOTH
	hint.grow_vertical = Control.GROW_DIRECTION_BEGIN
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint.add_theme_color_override("font_color", Color(1, 1, 1, 0.92))
	hint.add_theme_color_override("font_outline_color", Color(0.15, 0.12, 0.1, 0.7))
	hint.add_theme_constant_override("outline_size", 6)
	hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(hint)

	dev_box = HBoxContainer.new()
	dev_box.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	dev_box.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	dev_box.add_theme_constant_override("separation", 14)
	root.add_child(dev_box)
	_btn.mode = _button(dev_box, "걷는 방식", _toggle_walk_mode)
	_btn.standin = _button(dev_box, "대역 이웃", func(): WalkStandIns.summon(walk))
	dev_box.visible = show_dev_ui and OS.is_debug_build()

	marker = MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = 0.22
	tm.outer_radius = 0.3
	tm.rings = 24
	tm.ring_segments = 6
	marker.mesh = tm
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = Color(1.0, 0.97, 0.88, 0.85)
	mat.no_depth_test = false
	marker.material_override = mat
	marker.scale = Vector3(1, 0.25, 1)
	marker.visible = false
	marker.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(marker)

	Bus.input_kind.connect(func(_k): _layout())
	Bus.settings_changed.connect(func(_k, _v): _layout())
	Bus.sit.connect(func(_o): _refresh())
	Bus.binoc.connect(func(_o): _refresh())
	Bus.cam.connect(func(_o): _refresh())
	get_viewport().size_changed.connect(_layout)
	_layout()


func _button(parent: Control, text: String, cb: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.toggle_mode = false
	b.focus_mode = Control.FOCUS_NONE
	b.pressed.connect(cb)
	parent.add_child(b)
	return b


func _toggle_walk_mode() -> void:
	var m := Settings.WALK_STICKS if Game.settings.walk_mode() == Settings.WALK_TAP else Settings.WALK_TAP
	Game.settings.set_value("controls/walk_mode", m)


## 개발용 단추와 키 안내를 켜고 끔
func set_dev_ui(on: bool) -> void:
	show_dev_ui = on
	_layout()


func set_on(on: bool) -> void:
	if layer:
		layer.visible = on
	if not on:
		hide_goal()


func _layout() -> void:
	if root == null:
		return
	var touch := Game.input_kind == Game.INPUT_TOUCH
	var phone := Game.ui_layout() == Game.LAYOUT_PHONE or touch
	var h := BTN_H_PHONE if phone else BTN_H_PC
	var fs := 36 if phone else 20
	for b: Button in [_btn.sit, _btn.binoc, _btn.cam, _btn.mode, _btn.standin]:
		b.custom_minimum_size = Vector2(h * 2.1, h)
		b.add_theme_font_size_override("font_size", fs)
	_btn.mode.custom_minimum_size = Vector2(h * 2.6, h * 0.8)
	_btn.standin.custom_minimum_size = Vector2(h * 2.6, h * 0.8)
	buttons.visible = touch and show_dev_ui
	dev_box.visible = show_dev_ui and OS.is_debug_build()
	buttons.offset_right = -48
	buttons.offset_bottom = -48
	dev_box.offset_right = -36
	dev_box.offset_top = 36
	hint.visible = not touch and show_dev_ui
	hint.add_theme_font_size_override("font_size", 22)
	hint.offset_bottom = -22
	hint.text = "W A S D 걷기 · Shift 뛰기 · 누르면 둘러보기(Esc 풂) · C 기다리기 · F 쌍안경 · M 가꾸는 화면"
	_btn.mode.text = "걷는 방식: " + ("막대" if Game.settings.walk_mode() == Settings.WALK_STICKS else "누른 곳")
	_refresh()


func _refresh() -> void:
	if _btn.is_empty():
		return
	_btn.sit.text = "일어서기" if walk.sit else "기다리기"
	_btn.binoc.text = "쌍안경 내리기" if walk.binoc else "쌍안경"
	_btn.cam.disabled = not walk.cam_ready
	_btn.cam.visible = walk.cam_ready


func show_goal(p: Vector2, run: bool) -> void:
	marker.visible = true
	marker.global_position = Vector3(p.x, walk.body.ground(p.x, p.y) + 0.03, p.y)
	(marker.material_override as StandardMaterial3D).albedo_color = Color(1.0, 0.86, 0.7, 0.9) if run else Color(1.0, 0.97, 0.88, 0.85)
	_marker_t = 0.0


func hide_goal() -> void:
	if marker:
		marker.visible = false


func _process(dt: float) -> void:
	if marker.visible:
		_marker_t += dt
		var s := 1.0 + 0.12 * sin(_marker_t * 5.0)
		marker.scale = Vector3(s, 0.25, s)
	var show_names: bool = walk.hide != "" and walk.active() and not walk.binoc and not walk.cam_on
	names_k = move_toward(names_k, 1.0 if show_names else 0.0, dt / 0.4)
	overlay.queue_redraw()
	var bk: float = walk.bin_k
	binoc_mask.visible = bk > 0.02
	if binoc_mask.visible:
		var sm := binoc_mask.material as ShaderMaterial
		sm.set_shader_parameter("k", bk * 0.92)
		sm.set_shader_parameter("size", binoc_mask.size)


## 막대와 바라보기 고리를 그림
class _Overlay:
	extends Control
	var hud: WalkHud
	var _pill := StyleBoxFlat.new()  # 숨는 자리 안의 이름 바탕

	func _init() -> void:
		_pill.set_corner_radius_all(8)

	func _draw() -> void:
		var w = hud.walk
		if w == null:
			return
		var sz := get_viewport_rect().size
		var t: WalkTouch = w.touch
		if t.mode == Settings.WALK_STICKS and t.stick_on:
			var r := WalkTouch.STICK_R * sz.y
			draw_circle(t.stick_origin, r, Color(1, 1, 1, 0.14))
			draw_arc(t.stick_origin, r, 0, TAU, 48, Color(1, 1, 1, 0.55), 4.0, true)
			var knob: Vector2 = t.stick_origin + t.stick * r
			draw_circle(knob, r * 0.38, Color(1, 0.96, 0.88, 0.75 if t.stick_run else 0.5))
		elif t.mode == Settings.WALK_STICKS and Game.input_kind == Game.INPUT_TOUCH and w.active():
			# 막대 자리를 옅게 알려 줌
			var r2 := WalkTouch.STICK_R * sz.y
			var o2 := Vector2(sz.x * 0.16, sz.y * 0.72)
			if bool(w.guide):
				# 걷는 법 안내 동안: 막대 자리를 또렷이, 숨 쉬듯 커졌다 작아짐, 아래에 한 마디
				var pulse := 0.5 + 0.5 * sin(Time.get_ticks_msec() * 0.005)
				draw_circle(o2, r2, Color(1, 1, 1, 0.12 + 0.1 * pulse))
				draw_arc(o2, r2 * (1.0 + 0.08 * pulse), 0, TAU, 48, Color(1, 0.96, 0.85, 0.85), 5.0, true)
				draw_circle(o2, r2 * 0.38, Color(1, 0.96, 0.88, 0.55))
				var font := NotebookTheme.font("body")
				var fs := int(maxf(18.0, sz.y * 0.03))
				var txt := "누른 채 밀면 걸어요"
				var tw := font.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
				var tp := o2 + Vector2(-tw * 0.5, r2 + fs * 1.4)
				draw_string_outline(font, tp, txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, maxi(2, fs / 6), Color(0.17, 0.15, 0.13, 0.8))
				draw_string(font, tp, txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(1, 0.99, 0.95))
			else:
				draw_arc(o2, r2, 0, TAU, 48, Color(1, 1, 1, 0.22), 3.0, true)
		var k := float(w.obs) if float(w.obs) > 0.0 else float(w.look_k)
		var c2 := _ring_at(w, sz)
		if k > 0.0 and c2.x != INF:
			# 숨는 자리 안에서 도감에 적는 중이면 굵고 노란 고리(더 빨리 참)
			var quick: bool = str(w.hide) != "" and float(w.obs) > 0.0
			var th := 9.0 if quick else 6.0
			draw_arc(c2, 34.0, 0, TAU, 40, Color(0.1, 0.09, 0.08, 0.35), th + 2.0, true)
			draw_arc(c2, 34.0, 0, TAU, 40, Color(1, 1, 1, 0.3), th - 1.0, true)
			draw_arc(c2, 34.0, -PI / 2, -PI / 2 + TAU * k, 40, Color(1, 0.84, 0.42, 0.98) if quick else Color(1, 0.95, 0.8, 0.95), th, true)
		_draw_names(w, sz)
		_draw_target(w)

	## 바라보기 고리의 자리. 1인칭(쌍안경, 사진기를 든 3인칭도)은 화면 가운데. 3인칭은 가운데가 사람이라 바라보는 이웃의 몸 가운데(없거나 카메라 뒤면 INF)
	func _ring_at(w, sz: Vector2) -> Vector2:
		if str(w.third) == "" or w.third_rig.fp_k() > 0.5:
			return sz * 0.5
		var n = w.look_node
		if n == null or not is_instance_valid(n) or not (n is Node3D):
			return Vector2(INF, INF)
		var p3 := WalkWatch.body_mid(n)
		if w.cam.is_position_behind(p3):
			return Vector2(INF, INF)
		return w.cam.unproject_position(p3)

	## 숨는 자리 안에서 보이는 이웃: 저마다 머리 위에 작은 점, 종마다 가장 가까운 하나에 이름.
	## 바라보는 이웃은 세모와 이름 카드가 있으므로 그 종의 이름은 뺌
	func _draw_names(w, sz: Vector2) -> void:
		var al := hud.names_k
		if al <= 0.0 or w.cam == null:
			return
		var font := NotebookTheme.font("body")
		var fs := int(maxf(18.0, sz.y * 0.032))
		var named := {str(w.look_sp): true}
		var used: Array[Rect2] = [w.hide_view.card]
		for m: Dictionary in w.hide_view.marks:
			var n = m.node
			if not is_instance_valid(n) or n == w.look_node or bool(n.get("gone")):
				continue
			var top := maxf(WalkWatch.head_h(n), 0.3)
			var p3: Vector3 = (n as Node3D).global_position + Vector3(0.0, top + 0.15, 0.0)
			if w.cam.is_position_behind(p3):
				continue
			var p: Vector2 = w.cam.unproject_position(p3)
			if p.x < 0.0 or p.x > sz.x or p.y < 0.0 or p.y > sz.y:
				continue
			draw_circle(p, 5.0, Color(0.17, 0.15, 0.13, 0.45 * al))
			draw_circle(p, 3.5, Color(1, 0.97, 0.88, 0.85 * al))
			if named.has(m.sp):
				continue
			named[m.sp] = true
			var txt := WalkWatch.display_name(m.sp)
			var ts := font.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs)
			var r := Rect2(p + Vector2(-ts.x * 0.5, -ts.y - 10.0), ts).grow_individual(8.0, 1.0, 8.0, 1.0)
			for _i in 6:  # 다른 이름과 겹치면 위로
				for u in used:
					if r.intersects(u):
						r.position.y = u.position.y - r.size.y - 3.0
			r.position.x = clampf(r.position.x, 8.0, sz.x - r.size.x - 8.0)
			used.append(r)
			var at := r.position + Vector2(8.0, 1.0 + font.get_ascent(fs))
			_pill.bg_color = Color(0.17, 0.15, 0.13, 0.55 * al)
			draw_style_box(_pill, r)
			draw_string(font, at, txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(1, 0.99, 0.95, 0.96 * al))

	## 바라보는 이웃의 머리 위(키 h 또는 몸 크기 size 위 0.25m)에 아래를 가리키는 세모
	func _draw_target(w) -> void:
		if str(w.look_sp) == "" or not w.active():
			return
		var n = w.look_node
		if n == null or not is_instance_valid(n) or not (n is Node3D):
			return
		var top := maxf(float(n.get("h")) if n.get("h") != null else 0.0, float(n.get("size")) if n.get("size") != null else 0.0)
		var p3: Vector3 = (n as Node3D).global_position + Vector3(0.0, maxf(top, 0.3) + 0.25, 0.0)
		var cam: Camera3D = w.cam
		if cam == null or cam.is_position_behind(p3):
			return
		var p := cam.unproject_position(p3)
		var a := 11.0
		var tri := PackedVector2Array([p + Vector2(-a, -a * 1.2), p + Vector2(a, -a * 1.2), p])
		draw_colored_polygon(tri, Color(1, 0.97, 0.88, 0.95))
		draw_polyline(PackedVector2Array([tri[0], tri[1], tri[2], tri[0]]), Color(0.17, 0.15, 0.13, 0.8), 2.0, true)
