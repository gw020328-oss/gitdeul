class_name TendPlan
extends Node3D
## "부르는 길 찾기"를 판 위에 보임(GD-46). 셈과 짝짓기는 PlanSteps, 글은 예보 창(UiAiPanel).
##   찾는 동안: 칸들이 바꿀 수 있는 땅의 빛깔로 차례차례 옅게 반짝임(search)
##   답: 바꿀 칸에 손으로 그린 점선 육각과, 바꿀 땅의 기호가 살짝 떠 있음(show_steps). 칠하면 하나씩 사라짐
## 누름은 TendMode가 hit(화면 점)으로 물어 봄. 판을 고치지 않음.

const U := 2.7
const INK := Color(0.17, 0.15, 0.13, 0.92)
const CHALK := Color(1.0, 0.98, 0.9, 1.0)
const FADE := 0.35
## 반짝임 한 바퀴(초)
const SWEEP := 0.75
const LANDS := ["paddy", "marsh", "water", "wood", "grass"]
const SHADER := "shader_type spatial;
render_mode unshaded, cull_disabled, depth_test_disabled, shadows_disabled;
uniform float t = 0.0;
void fragment() {
	float d = fract(t - UV.x);
	ALBEDO = COLOR.rgb;
	ALPHA = COLOR.a * smoothstep(0.0, 0.12, d) * (1.0 - smoothstep(0.12, 0.42, d)) * step(UV.x, t);
}"

var tend: Node3D
var steps: PlanSteps = null
var layer: CanvasLayer
var _find: MeshInstance3D
var _find_mat: ShaderMaterial
var _find_t := -1.0
## 칸 열쇠 -> {to, mesh, mat, pin, out(사라지기 시작한 뒤의 초, 아직이면 -1), in}
var _marks := {}
var _gone: Array = []
var _t := 0.0

## 시험용: 0 움직임을 다 보임, 1 줄임, -1 기기의 설정
static var test_still := -1


## 움직임 줄이기. 게임 설정에는 이 항목이 없어 기기(맥, 아이폰의 '동작 줄이기')의 것을 따름. 화면 없이 돌 때도 줄임
static func still() -> bool:
	if test_still >= 0:
		return test_still == 1
	return DisplayServer.get_name() == "headless" or DisplayServer.accessibility_should_reduce_animation() == 1


func setup(t: Node3D) -> void:
	tend = t
	name = "Plan"
	layer = CanvasLayer.new()
	layer.name = "Pins"
	layer.layer = 5
	add_child(layer)
	_find = MeshInstance3D.new()
	_find.name = "Find"
	_find.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_find_mat = ShaderMaterial.new()
	_find_mat.shader = Shader.new()
	_find_mat.shader.code = SHADER
	_find_mat.render_priority = 2
	_find.material_override = _find_mat
	_find.visible = false
	add_child(_find)


func set_on(on: bool) -> void:
	layer.visible = on


# ---------------------------------------------------------------- 찾는 동안

func search(on: bool) -> void:
	if not on or still():
		_find_t = -1.0
		_find.visible = false
		return
	_find_t = 0.0
	_find.mesh = _find_mesh()
	_find_mat.set_shader_parameter("t", 0.0)
	_find.visible = true


func searching() -> bool:
	return _find_t >= 0.0


func _find_mesh() -> Mesh:
	var z: Dictionary = Game.content.zone(tend.zone_id())
	var tiles: Dictionary = tend._zone_state().tiles
	var keys: Array = tiles.keys().filter(func(k): return not Num.truthy(z.tile.get(tiles[k], {}).get("fixed")))
	# 화면 왼쪽에서 오른쪽으로 훑음
	keys.sort_custom(func(a, b): return tend.cell_screen_pos(a).x < tend.cell_screen_pos(b).x)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in keys.size():
		var k: String = keys[i]
		var land: String = LANDS[posmod(hash(k), LANDS.size())]
		var c: Color = tend.swatch(land).lightened(0.25).srgb_to_linear()
		c.a = 0.6
		_hex_fill(st, k, c, 0.9, Vector2(0.75 * i / maxf(1.0, keys.size()), 0.0))
	return st.commit()


func _hex_fill(st: SurfaceTool, k: String, col: Color, scale_k: float, uv: Vector2) -> void:
	var c := TendMarks.center_m(k)
	for i in 6:
		var a := c + (TendMarks.corner_m(k, i) - c) * scale_k
		var b := c + (TendMarks.corner_m(k, (i + 1) % 6) - c) * scale_k
		for s in 3:
			for p in [c, a.lerp(b, s / 3.0), a.lerp(b, (s + 1) / 3.0)]:
				st.set_color(col)
				st.set_uv(uv)
				st.add_vertex(Vector3(p.x, tend.marks._h(p.x, p.y), p.y))


# ---------------------------------------------------------------- 답

## 남은 칸의 점선을 지금의 steps에 맞춤. null이면 모두 걷음
func show_steps(s: PlanSteps) -> void:
	search(false)
	steps = s
	var want := {}
	if s != null:
		for sl in s.open_slots():
			if sl.cell != "":
				want[sl.cell] = sl.to
	for k in _marks.keys():
		if want.get(k, "") != _marks[k].to:
			var mk: Dictionary = _marks[k]
			_marks.erase(k)
			# 답째로 걷을 때와 움직임을 줄일 때는 바로 지움
			if s == null or still():
				_drop(mk)
			else:
				mk.out = 0.0
				_gone.append(mk)
	for k in want:
		if not _marks.has(k):
			_marks[k] = _make(k, want[k])
	place()


func _drop(mk: Dictionary) -> void:
	mk.mesh.queue_free()
	mk.pin.queue_free()


func _make(k: String, to: String) -> Dictionary:
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.vertex_color_use_as_albedo = true
	mat.vertex_color_is_srgb = true
	mat.no_depth_test = true
	mat.render_priority = 2
	var mi := MeshInstance3D.new()
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.material_override = mat
	mi.mesh = _dash_mesh(k, tend.swatch(to))
	add_child(mi)
	var pin := Pin.new(to, tend.swatch(to), _pin_size())
	pin.name = "Pin_" + to
	layer.add_child(pin)
	return {"key": k, "to": to, "mesh": mi, "mat": mat, "pin": pin, "out": -1.0, "in": 1.0 if still() else 0.0, "ph": float(posmod(hash(k), 100)) / 16.0}


func _pin_size() -> float:
	return float(UiLayout.metrics().icon) * (1.75 if UiLayout.is_phone() else 2.2)


## 손으로 그은 점선 육각: 변마다 획 둘. 길이, 굵기, 자리가 조금씩 다름. 먹빛 획을 먼저 깔고 분필빛 획을 얹어 눈 위와 흙 위에서 모두 보이게
func _dash_mesh(k: String, tint: Color) -> Mesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(k)
	var c := TendMarks.center_m(k)
	var dashes := []
	for i in 6:
		var a := c + (TendMarks.corner_m(k, i) - c) * 0.93
		var b := c + (TendMarks.corner_m(k, (i + 1) % 6) - c) * 0.93
		for part in [[0.04, 0.42], [0.55, 0.95]]:
			var u0: float = part[0] + rng.randf_range(-0.03, 0.04)
			var u1: float = part[1] + rng.randf_range(-0.05, 0.03)
			var n := (c - (a + b) * 0.5).normalized()
			dashes.append([a.lerp(b, u0) + n * rng.randf_range(-0.05, 0.05), a.lerp(b, u1) + n * rng.randf_range(-0.05, 0.05), rng.randf_range(0.17, 0.23)])
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	_hex_fill(st, k, Color(tint, 0.22), 0.9, Vector2.ZERO)
	for pass_i in 2:
		for d in dashes:
			_dash(st, d[0], d[1], d[2] + (0.15 if pass_i == 0 else 0.0), INK if pass_i == 0 else CHALK, 0.06 if pass_i == 0 else 0.0)
	return st.commit()


func _dash(st: SurfaceTool, a: Vector2, b: Vector2, w: float, col: Color, more: float) -> void:
	var dir := (b - a).normalized()
	var side := Vector2(-dir.y, dir.x)
	a -= dir * more
	b += dir * more
	var n := 6
	for i in n:
		var u0 := float(i) / n
		var u1 := float(i + 1) / n
		# 두 끝이 살짝 가늘어지는 획
		var w0 := w * 0.5 * (0.45 + 0.55 * sqrt(maxf(0.0, sin(PI * clampf(u0, 0.06, 0.94)))))
		var w1 := w * 0.5 * (0.45 + 0.55 * sqrt(maxf(0.0, sin(PI * clampf(u1, 0.06, 0.94)))))
		var p := a.lerp(b, u0)
		var q := a.lerp(b, u1)
		var v := [p - side * w0, q - side * w1, q + side * w1, p + side * w0]
		for t in [0, 1, 2, 0, 2, 3]:
			st.set_color(col)
			st.add_vertex(Vector3(v[t].x, tend.marks._h(v[t].x, v[t].y), v[t].y))


## 기호를 칸 위에 맞춤(카메라가 움직일 때도)
func place() -> void:
	for mk in _marks.values() + _gone:
		var pin: Control = mk.pin
		var up := pin.size.y * 0.12
		if not still():
			up += sin(_t * 2.2 + mk.ph) * pin.size.y * 0.05
		pin.position = tend.cell_screen_pos(mk.key) - pin.size * 0.5 - Vector2(0, up)


## 화면의 한 점이 점선 칸(또는 그 위의 기호)인가. 칸 열쇠, 아니면 ""
func hit(pos: Vector2) -> String:
	if steps == null or _marks.is_empty():
		return ""
	var k: String = tend.cell_at(pos)
	if _marks.has(k):
		return k
	for key in _marks:
		var pin: Control = _marks[key].pin
		if pos.distance_to(pin.position + pin.size * 0.5) <= pin.size.x * 0.5:
			return key
	return ""


## 그 점선이 바꾸라는 땅을 도구로. 점선 칸이 아니면 {}
func tool_at(k: String) -> Dictionary:
	return {"t": "tile", "id": _marks[k].to} if _marks.has(k) else {}


func _process(dt: float) -> void:
	_t += dt
	if _find_t >= 0.0:
		_find_t += dt
		_find_mat.set_shader_parameter("t", _find_t / SWEEP * 1.17)
	if _marks.is_empty() and _gone.is_empty():
		return
	for mk in _marks.values():
		if mk.in < 1.0:
			mk.in = minf(1.0, mk.in + dt / FADE)
			_look(mk, mk.in, 0.7 + 0.3 * ease(mk.in, 0.4))
	for mk in _gone.duplicate():
		mk.out += dt / FADE
		if mk.out >= 1.0:
			_gone.erase(mk)
			_drop(mk)
			continue
		_look(mk, 1.0 - mk.out, 1.0 + 0.35 * mk.out)
	place()


func _look(mk: Dictionary, a: float, s: float) -> void:
	mk.mat.albedo_color.a = a
	mk.pin.modulate.a = a
	mk.pin.scale = Vector2(s, s)


## 칸 위에 뜬 땅 기호: 종이빛 물감 자국 위에 칸 기호(도구 칸의 것과 같은 그림)
class Pin:
	extends Control

	func _init(to: String, sw: Color, s: float) -> void:
		custom_minimum_size = Vector2(s, s)
		size = custom_minimum_size
		pivot_offset = size * 0.5
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		var mk := UiTileIcons.Mark.new(to, sw, s * 0.8)
		mk.size = Vector2(s, s) * 0.8
		mk.position = Vector2(s, s) * 0.1
		add_child(mk)

	func _draw() -> void:
		var c := size * 0.5
		for lay in [[1.06, Color(NotebookTheme.C.ink, 0.3), Vector2(0, size.y * 0.04)], [1.0, NotebookTheme.C.paper_hi, Vector2.ZERO]]:
			var pts := PackedVector2Array()
			for i in 24:
				var a := TAU * i / 24.0
				pts.append(c + lay[2] + Vector2(cos(a), sin(a)) * size.x * 0.5 * lay[0] * (0.97 + 0.03 * sin(a * 3.0 + 1.1)))
			draw_colored_polygon(pts, lay[1])
