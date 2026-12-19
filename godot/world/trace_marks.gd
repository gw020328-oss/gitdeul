class_name TraceMarks
extends Node3D
## 규칙의 흔적(Game.state.z[구역].traces)과 폐비닐(.trash)을 땅에 그림(GD-46, 1.1 흔적 조사). 네 구역 모두.
## 숲, 냇가, 바닷가의 꾸밈 흔적(forest_traces.gd, stream_traces.gd, crab_traces.gd)은 와 있는 이웃을 보이는 꾸밈이라 규칙을 건드리지 않음.
## 그것과 섞이지 않게 규칙의 흔적에만 땅의 고리를 붙임(가까이서 뜨는 돋보기 기호는 화면 쪽 ui/hud/survey_hud.gd 가 그림).
##
## 그리는 것
##   흔적 하나: 모형(조각을 한 그물로 합쳐 그리기 1번) + 땅의 고리(그리기 1번). 모형은 실제보다 BOOST 배(숲의 꾸밈 흔적 1.7배와 같게)
##     footprint 발자국 줄(새는 세 발가락, 짐승은 볼록살, 게는 점), feather 깃털 한 장, dropping 똥 몇 점, burrow 굴 입구, nibble 갉은 가지,
##     tower 잔자갈 탑, nest 둥지, sound 번지는 물결 고리(땅에 놓을 것이 없어 공중에 세운 판 하나)
##   폐비닐 하나: 검은 덩이(웹 판의 꼴). 고리 없음
##   고리: 멀리(FAR m 안)서 천천히 숨 쉬듯 커졌다 작아지고 옅어졌다 짙어짐. 살피는 동안(set_fill) 고리가 둘레를 따라 참
## 찾은 흔적과 주운 폐비닐은 그리지 않음(Bus.objects 를 받아 다시 지음). 걷는 화면에서만 보임(가꾸는 화면에서는 숨김)
## 하루 흔적 수만큼만 그리므로 그리기는 흔적마다 2번, 폐비닐마다 1번 늚. 그림자는 드리우지 않음

const BOOST := 1.7
## 작고 납작한 흔적은 3인칭 카메라(사람 뒤 위)에서 땅에 묻혀 보여서 더 키움(BOOST 에 곱함)
const EXTRA := {"footprint": 1.45, "feather": 1.45, "dropping": 1.6, "nibble": 1.3}
## 돋보기 원이 모형을 가리지 않게 모형 위로 띄우는 높이(m)
const TOP_GAP := 0.55
## 고리가 보이는 거리(m). 셰이더가 이 너머에서 옅어짐
const FAR := 15.0
const RING_IN := 0.6
const RING_OUT := 0.88
const RING_SEG := 40
const RING_LIFT := 0.07
## 모형이 보이는 거리(m). 작은 것이라 멀면 그리지 않음
const MODEL_RANGE := 40.0
## 흔적과 폐비닐 둘레의 풀을 비우는 반지름(m). 풀숲에 묻히지 않게(꾸밈이 서는 자리를 비우는 scatter.clearings 를 같이 씀)
const CLEAR_R := 0.6

const RING_SHADER := """
shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
uniform float fill = 0.0;
uniform float far_m = 15.0;
uniform float seed = 0.0;
uniform float glint_y = 0.55;
varying vec3 wpos;
varying float glint;
varying vec2 gq;
void vertex() {
	float br = sin(TIME * 1.9 + seed);
	if (UV.y > 1.5) {
		// 반짝임: 고리 가운데 위에 화면을 보는 작은 판(꼭짓점 넷)
		gq = vec2(UV.x, UV.y - 2.0) * 2.0 - 1.0;
		vec4 c = MODELVIEW_MATRIX * vec4(0.0, glint_y, 0.0, 1.0);
		c.xy += gq * 0.34;
		POSITION = PROJECTION_MATRIX * c;
		wpos = (MODEL_MATRIX * vec4(0.0, glint_y, 0.0, 1.0)).xyz;
		glint = 1.0;
	} else {
		float s = fill > 0.0 ? 1.0 : 1.0 + 0.07 * br;
		VERTEX.xz *= s;
		wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
		POSITION = PROJECTION_MATRIX * MODELVIEW_MATRIX * vec4(VERTEX, 1.0);
		glint = 0.0;
		gq = vec2(0.0);
	}
}
void fragment() {
	float d = length(CAMERA_POSITION_WORLD - wpos);
	float vis = 1.0 - smoothstep(far_m * 0.8, far_m * 1.15, d);
	if (glint > 0.5) {
		vec2 q = gq;
		float star = pow(max(0.0, 1.0 - abs(q.x)), 5.0) * smoothstep(0.14, 0.0, abs(q.y))
			+ pow(max(0.0, 1.0 - abs(q.y)), 5.0) * smoothstep(0.14, 0.0, abs(q.x));
		float core = exp(-dot(q, q) * 22.0);
		float tw = pow(0.5 + 0.5 * sin(TIME * 2.6 + seed * 3.1), 3.0);
		float a = clamp(star + core, 0.0, 1.0) * (0.25 + 0.75 * tw) * vis * (1.0 - fill);
		ALBEDO = vec3(1.5, 1.38, 1.05);
		ALPHA = a;
	} else {
		float br = 0.5 + 0.5 * sin(TIME * 1.9 + seed);
		float b = UV.y;
		float soft = smoothstep(0.0, 0.22, b) * (1.0 - smoothstep(0.78, 1.0, b));
		float core = smoothstep(0.26, 0.44, b) * (1.0 - smoothstep(0.56, 0.74, b));
		vec3 dark = vec3(0.20, 0.14, 0.08);
		vec3 lit = vec3(1.25, 1.08, 0.66);
		vec3 col = mix(dark, lit, core);
		float a = soft * mix(0.5, 0.95, core) * (0.5 + 0.5 * br);
		if (fill > 0.0) {
			float on = step(UV.x, fill);
			col = mix(mix(dark, vec3(0.55, 0.5, 0.42), core), mix(dark, vec3(1.3, 1.25, 1.05), core), on);
			a = soft * mix(0.55, 1.0, core) * mix(0.6, 1.0, on);
		}
		ALBEDO = col;
		ALPHA = a * vis;
	}
}
"""

const SOUND_SHADER := """
shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
uniform float seed = 0.0;
void vertex() {
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
}
void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	float a = 0.0;
	for (int i = 0; i < 3; i++) {
		float ph = fract(TIME * 0.45 + seed + float(i) / 3.0);
		float rr = 0.18 + ph * 0.8;
		float w = 0.045;
		float ring = smoothstep(w, 0.0, abs(r - rr));
		// 양옆으로만 번지는 소리 꼴(위아래는 옅게)
		float side = smoothstep(0.15, 0.75, abs(p.x) / max(r, 0.001));
		a = max(a, ring * (1.0 - ph) * side);
	}
	float dot_ = smoothstep(0.1, 0.06, r);
	ALBEDO = mix(vec3(0.2, 0.15, 0.1), vec3(1.0, 0.93, 0.7), clamp(a + dot_, 0.0, 1.0));
	ALPHA = clamp(a * 0.95 + dot_ * 0.9, 0.0, 1.0);
}
"""

var world: Node
## 그린 것: [{"kind": "trace"|"trash", "i": 칸 번호, "what": 종류, "node": Node3D, "ring": MeshInstance3D 또는 null, "top": Vector3}]
var marks: Array = []
var _mat: StandardMaterial3D
var _trash_mat: StandardMaterial3D
var _ring_shader: Shader
var _sound_shader: Shader
## 지금 풀을 비운 칸(바뀌면 그 칸만 다시 흩뿌림)
var _cleared := {}


func setup(w: Node) -> void:
	world = w
	name = "TraceMarks"
	_mat = StandardMaterial3D.new()
	_mat.vertex_color_use_as_albedo = true
	_mat.vertex_color_is_srgb = true
	_mat.roughness = 0.95
	_mat.metallic_specular = 0.25
	_trash_mat = StandardMaterial3D.new()
	_trash_mat.vertex_color_use_as_albedo = true
	_trash_mat.vertex_color_is_srgb = true
	_trash_mat.roughness = 0.55
	_trash_mat.metallic_specular = 0.4
	_ring_shader = Shader.new()
	_ring_shader.code = RING_SHADER
	_sound_shader = Shader.new()
	_sound_shader.code = SOUND_SHADER
	for s in [Bus.objects, Bus.morning, Bus.ui]:
		s.connect(rebuild)
	Bus.mode.connect(_on_mode)
	_on_mode(Game.mode)
	_cleared = clearings_of(str(world.zone_id))
	rebuild()


func _on_mode(m: String) -> void:
	visible = m == Game.MODE_WALK


## 그 구역의 흔적과 폐비닐. 없으면 빈 사전
func _zone_state() -> Dictionary:
	if world == null or not Game.state.has("z"):
		return {}
	var Z = Game.state.z.get(world.zone_id)
	return Z if Z is Dictionary else {}


func rebuild() -> void:
	for c in get_children():
		remove_child(c)
		c.queue_free()
	marks = []
	if world == null or world.terrain == null:
		return
	var Z := _zone_state()
	var traces: Array = Z.get("traces", [])
	for i in traces.size():
		var t: Dictionary = traces[i]
		if Num.truthy(t.get("found")) or not t.has("x"):
			continue
		_add_trace(i, t)
	var trash: Array = Z.get("trash", [])
	for i in trash.size():
		var t: Dictionary = trash[i]
		if Num.truthy(t.get("got")) or not t.has("x"):
			continue
		_add_trash(i, t)
	_sync_clearings()


## 그날의 흔적과 폐비닐(찾았거나 주운 것도) 둘레의 풀을 비울 자리: 칸 -> [자리(미터), 반지름]. 한 칸에 하나(먼저 놓인 것)
static func clearings_of(zid: String) -> Dictionary:
	var out := {}
	var zs = Game.state.get("z", {})
	var Z = zs.get(zid) if zs is Dictionary else null
	if not (Z is Dictionary):
		return out
	for arr in ["traces", "trash"]:
		for t in Z.get(arr, []):
			if not (t is Dictionary and t.has("x") and t.has("z")):
				continue  # 자리가 없는 것(시험이 넣는 꼴)은 비울 풀도 없음
			var k := WorldHex.at_k(float(t.x), float(t.z))
			if not out.has(k) and str(t.get("what", "")) != "sound":
				out[k] = [Vector2(float(t.x), float(t.z)) * Terrain.U, CLEAR_R]
	return out


## 꾸밈이 비운 자리(DecorProps.clearings)에 흔적의 자리를 더함. 꾸밈이 있는 칸은 꾸밈의 것을 둠
static func with_clearings(base: Dictionary, zid: String) -> Dictionary:
	var out := base.duplicate()
	var tc := clearings_of(zid)
	for k in tc:
		if not out.has(k):
			out[k] = tc[k]
	return out


## 흔적이 바뀌었으면(새 아침) 바뀐 칸의 풀을 다시 흩뿌림
func _sync_clearings() -> void:
	if world == null or world.scatter == null:
		return
	var now := clearings_of(str(world.zone_id))
	var changed := PackedStringArray()
	for k in now:
		if not _cleared.has(k) or _cleared[k] != now[k]:
			changed.append(k)
	for k in _cleared:
		if not now.has(k):
			changed.append(k)
	_cleared = now
	if changed.is_empty():
		return
	world.scatter.clearings = with_clearings(DecorProps.clearings(world.content(), str(world.zone_id), DecorProps.forest_sotdae(world)), str(world.zone_id))
	world.scatter.update_board(changed)


## 땅 위의 자리(미터). 물이면 물낯
static func spot_of(w: Node, t: Dictionary) -> Vector3:
	var x := float(t.get("x", 0.0)) * Terrain.U
	var z := float(t.get("z", 0.0)) * Terrain.U
	var y: float = w.height_at(x, z)
	var wa: Dictionary = w.water_at(x, z)
	if float(wa.get("depth", 0.0)) > 0.0:
		y = maxf(y, float(wa.level))
	return Vector3(x, y, z)


## 흔적 i 의 고리를 살피는 만큼 채움(0 이면 숨 쉬기로 돌아감). 걷는 화면의 살피기(walk_survey.gd)가 부름
func set_fill(i: int, k: float) -> void:
	for mk in marks:
		if mk.kind == "trace" and int(mk.i) == i and mk.ring != null:
			(mk.ring.material_override as ShaderMaterial).set_shader_parameter("fill", clampf(k, 0.0, 1.0))


## 흔적 i 의 돋보기를 띄울 자리(모형 위). 없으면 Vector3.INF
func top_of(i: int) -> Vector3:
	for mk in marks:
		if mk.kind == "trace" and int(mk.i) == i:
			return mk.top
	return Vector3.INF


func trace_count() -> int:
	return marks.filter(func(mk): return mk.kind == "trace").size()


func trash_count() -> int:
	return marks.filter(func(mk): return mk.kind == "trash").size()


func _add_trace(i: int, t: Dictionary) -> void:
	var at := spot_of(world, t)
	var what := str(t.get("what", "footprint"))
	var sp := str(t.get("sp", ""))
	var kind := ""
	if Game.content != null and Game.content.sp.has(sp):
		kind = str(Game.content.sp[sp].get("kind", ""))
	var root := Node3D.new()
	root.name = "Trace_%d" % i
	add_child(root)
	root.position = at
	var h := absi(("%s|%d|%s" % [sp, i, what]).hash())
	var yaw := float(h % 628) / 100.0
	var snow: float = world.snow_at(at.x, at.z) if world.has_method("snow_at") else 0.0
	var top := 0.35
	if what == "sound":
		var q := MeshInstance3D.new()
		q.name = "Sound"
		var qm := QuadMesh.new()
		qm.size = Vector2(1.3, 1.3)
		q.mesh = qm
		var sm := ShaderMaterial.new()
		sm.shader = _sound_shader
		sm.set_shader_parameter("seed", float(h % 97) / 97.0)
		q.material_override = sm
		q.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		q.position = Vector3(0, 1.5, 0)
		q.visibility_range_end = FAR * 1.4
		root.add_child(q)
		top = 2.3
	else:
		var mesh := build_model(what, kind, snow > 0.5, h)
		var mi := MeshInstance3D.new()
		mi.name = "Model"
		mi.mesh = mesh
		mi.material_override = _mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.visibility_range_end = MODEL_RANGE
		mi.rotation.y = yaw
		var sc := BOOST * float(EXTRA.get(what, 1.0))
		mi.scale = Vector3.ONE * sc
		root.add_child(mi)
		top = mesh.get_aabb().end.y * sc + TOP_GAP
	var ring := MeshInstance3D.new()
	ring.name = "Ring"
	ring.mesh = _ring_mesh(at)
	var rm := ShaderMaterial.new()
	rm.shader = _ring_shader
	rm.set_shader_parameter("far_m", FAR)
	rm.set_shader_parameter("seed", float(h % 31) * 0.2)
	ring.material_override = rm
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	ring.visibility_range_end = FAR * 1.25
	ring.custom_aabb = AABB(Vector3(-1.2, -0.6, -1.2), Vector3(2.4, 1.8, 2.4))
	root.add_child(ring)
	marks.append({"kind": "trace", "i": i, "what": what, "node": root, "ring": ring, "top": at + Vector3(0, top, 0)})


func _add_trash(i: int, t: Dictionary) -> void:
	var at := spot_of(world, t)
	var root := Node3D.new()
	root.name = "Trash_%d" % i
	add_child(root)
	root.position = at
	var h := absi(("trash|%d|%s" % [i, str(t.get("cell", ""))]).hash())
	var mi := MeshInstance3D.new()
	mi.name = "Model"
	mi.mesh = build_trash(h)
	mi.material_override = _trash_mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.visibility_range_end = MODEL_RANGE
	mi.rotation.y = float(h % 628) / 100.0
	mi.scale = Vector3.ONE * 1.3
	root.add_child(mi)
	marks.append({"kind": "trash", "i": i, "what": "trash", "node": root, "ring": null, "top": at + Vector3(0, 0.5, 0)})


## 땅을 따라 굽은 고리(자리 at 둘레의 높이를 꼭짓점마다 읽음). UV.x 둘레(0~1), UV.y 안에서 밖(0~1)
func _ring_mesh(at: Vector3) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var ys := PackedFloat32Array()
	for j in RING_SEG + 1:
		var a := TAU * float(j) / RING_SEG
		for r: float in [RING_IN, RING_OUT]:
			var p := Vector2(at.x, at.z) + Vector2(sin(a), -cos(a)) * r
			var g: float = world.height_at(p.x, p.y)
			var wa: Dictionary = world.water_at(p.x, p.y)
			if float(wa.get("depth", 0.0)) > 0.0:
				g = maxf(g, float(wa.level))
			ys.append(g - at.y + RING_LIFT)
	for j in RING_SEG:
		var a0 := TAU * float(j) / RING_SEG
		var a1 := TAU * float(j + 1) / RING_SEG
		var v := [
			[Vector3(sin(a0) * RING_IN, ys[j * 2], -cos(a0) * RING_IN), Vector2(float(j) / RING_SEG, 0)],
			[Vector3(sin(a0) * RING_OUT, ys[j * 2 + 1], -cos(a0) * RING_OUT), Vector2(float(j) / RING_SEG, 1)],
			[Vector3(sin(a1) * RING_IN, ys[j * 2 + 2], -cos(a1) * RING_IN), Vector2(float(j + 1) / RING_SEG, 0)],
			[Vector3(sin(a1) * RING_OUT, ys[j * 2 + 3], -cos(a1) * RING_OUT), Vector2(float(j + 1) / RING_SEG, 1)],
		]
		for q in [0, 1, 2, 2, 1, 3]:
			st.set_normal(Vector3.UP)
			st.set_uv(v[q][1])
			st.add_vertex(v[q][0])
	# 반짝임 판(셰이더가 UV.y 2~3 을 화면을 보는 판으로 폄. 자리는 셰이더가 정함)
	var g := [Vector2(0, 2), Vector2(1, 2), Vector2(0, 3), Vector2(1, 3)]
	for q in [0, 1, 2, 2, 1, 3]:
		st.set_normal(Vector3.UP)
		st.set_uv(g[q])
		st.add_vertex(Vector3(0, 0.5, 0))
	return st.commit()


# ---------------------------------------------------------------- 모형(실제 크기, 미터. 놓을 때 BOOST 배)

const C_PRINT := Color("3b2c1f")
const C_PRINT_SNOW := Color("5d6d86")
const C_FEATHER := Color("b8ab96")
const C_FEATHER_TIP := Color("3d3630")
const C_SHAFT := Color("ece6da")
const C_DROP := Color("4f4128")
const C_DROP_BIRD := Color("6a6a3c")
const C_DIRT := Color("7b5f43")
const C_HOLE := Color("1b1612")
const C_SAND := Color("cdbb98")
const C_BARK := Color("6a4e36")
const C_CHEW := Color("e2cf9f")
const C_PEBBLE := [Color("a29d93"), Color("8c877d"), Color("b7b0a2"), Color("7d786f")]
const C_NEST := Color("7b5d3c")
const C_NEST_IN := Color("a78a5e")
const C_TRASH := Color("1d1d1f")
const C_TRASH_HI := Color("38383c")


## 흔적 모형 하나(조각을 합친 그물 하나). kind 는 이웃의 갈래(bird, mammal, crab, fish), snow 면 발자국을 눈 그늘 빛으로
static func build_model(what: String, kind: String, snow: bool, h: int) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var r := RandomNumberGenerator.new()
	r.seed = h
	match what:
		"footprint":
			_footprints(st, kind, C_PRINT_SNOW if snow else C_PRINT, r)
		"feather":
			_feather(st, Transform3D(Basis(Vector3.UP, 0.4), Vector3(0, 0.012, 0)))
			_feather(st, Transform3D(Basis(Vector3.UP, -0.9) * Basis.from_scale(Vector3.ONE * 0.7), Vector3(0.09, 0.01, 0.07)))
		"dropping":
			var c := C_DROP_BIRD if kind == "bird" else C_DROP
			for j in 5:
				var p := Vector3(r.randf_range(-0.07, 0.07), 0.012, r.randf_range(-0.07, 0.07))
				var b := Basis(Vector3.UP, r.randf() * TAU)
				if kind == "bird":
					_put(st, _cyl(0.012, 0.05), Transform3D(b * Basis(Vector3.RIGHT, PI / 2), p), c)
				else:
					_put(st, _ball(), Transform3D(b * Basis.from_scale(Vector3(0.026, 0.02, 0.026)), p), c.lightened(r.randf() * 0.08))
		"burrow":
			var crab := kind == "crab"
			var s := 0.55 if crab else 1.0
			_put(st, _ball(), Transform3D(Basis().scaled(Vector3(0.2, 0.06, 0.2) * s), Vector3(0, 0.0, 0)), C_SAND if crab else C_DIRT)
			_put(st, _cyl(0.085 * s, 0.02), Transform3D(Basis(), Vector3(0, 0.055 * s, 0)), C_HOLE)
			for j in (9 if crab else 4):
				var a := r.randf() * TAU
				var d := r.randf_range(0.2, 0.3) * s
				_put(st, _ball(true), Transform3D(Basis().scaled(Vector3.ONE * (0.012 if crab else 0.03)), Vector3(cos(a) * d, 0.01, sin(a) * d)), C_SAND if crab else C_DIRT.lightened(0.08))
		"nibble":
			var bb := Basis(Vector3.UP, 0.3) * Basis(Vector3.FORWARD, PI / 2)
			_put(st, _cyl(0.022, 0.42), Transform3D(bb, Vector3(0, 0.024, 0)), C_BARK)
			_put(st, _cyl(0.024, 0.1), Transform3D(bb, Vector3(0.05, 0.025, 0.015)), C_CHEW)
			_put(st, _cyl(0.012, 0.16), Transform3D(Basis(Vector3.UP, -0.6) * Basis(Vector3.FORWARD, PI / 2), Vector3(-0.08, 0.02, 0.06)), C_BARK)
			for j in 6:
				_put(st, _box(0.02, 0.006, 0.012), Transform3D(Basis(Vector3.UP, r.randf() * TAU), Vector3(r.randf_range(-0.05, 0.15), 0.004, r.randf_range(-0.09, 0.09))), C_CHEW)
		"tower":
			var y := 0.0
			for ring_i in 4:
				var n: int = [7, 5, 3, 1][ring_i]
				var rad: float = [0.13, 0.09, 0.05, 0.0][ring_i]
				for j in n:
					var a := TAU * j / maxf(1, n) + ring_i * 0.5
					var sz := r.randf_range(0.04, 0.055)
					_put(st, _ball(), Transform3D(Basis().scaled(Vector3(sz, sz * 0.75, sz)), Vector3(cos(a) * rad, y + sz * 0.5, sin(a) * rad)), C_PEBBLE[(j + ring_i) % 4])
				y += 0.045
		"nest":
			_put(st, _ball(), Transform3D(Basis().scaled(Vector3(0.17, 0.08, 0.17)), Vector3(0, 0.03, 0)), C_NEST)
			_put(st, _ball(), Transform3D(Basis().scaled(Vector3(0.12, 0.03, 0.12)), Vector3(0, 0.085, 0)), C_NEST_IN)
			for j in 10:
				var a := r.randf() * TAU
				_put(st, _cyl(0.005, 0.16), Transform3D(Basis(Vector3.UP, a) * Basis(Vector3.FORWARD, PI / 2 - 0.2), Vector3(cos(a) * 0.15, 0.07, sin(a) * 0.15)), C_NEST.darkened(0.15))
		_:
			_footprints(st, kind, C_PRINT_SNOW if snow else C_PRINT, r)
	st.index()
	return st.commit()


## 발자국 줄: 걸어간 쪽(-z)으로 엇갈린 다섯 걸음
static func _footprints(st: SurfaceTool, kind: String, c: Color, r: RandomNumberGenerator) -> void:
	for j in 5:
		var side := 1.0 if j % 2 == 0 else -1.0
		var p := Vector3(side * 0.05, 0.004, 0.3 - j * 0.15)
		var b := Basis(Vector3.UP, r.randf_range(-0.12, 0.12))
		match kind:
			"bird":
				for a in [-0.55, 0.0, 0.55]:
					var bt := b * Basis(Vector3.UP, a)
					_put(st, _box(0.022, 0.008, 0.09), Transform3D(bt, p + bt * Vector3(0, 0, -0.042)), c)
				_put(st, _box(0.018, 0.008, 0.035), Transform3D(b, p + b * Vector3(0, 0, 0.018)), c)
			"crab":
				for k in 3:
					_put(st, _ball(true), Transform3D(Basis().scaled(Vector3.ONE * 0.012), p + Vector3(side * 0.03 * k, 0, 0)), c)
			_:
				_put(st, _ball(), Transform3D(b * Basis.from_scale(Vector3(0.034, 0.006, 0.04)), p), c)
				for a in [-0.6, -0.2, 0.2, 0.6]:
					_put(st, _ball(true), Transform3D(Basis().scaled(Vector3(0.012, 0.006, 0.014)), p + b * Vector3(sin(a) * 0.05, 0, -cos(a) * 0.05)), c)


## 깃털 한 장: 깃대와 넓은 깃 판, 끝이 짙음
static func _feather(st: SurfaceTool, xf: Transform3D) -> void:
	_put(st, _ball(), xf * Transform3D(Basis().scaled(Vector3(0.035, 0.008, 0.1)), Vector3(0.012, 0, 0)), C_FEATHER)
	_put(st, _ball(), xf * Transform3D(Basis().scaled(Vector3(0.026, 0.009, 0.04)), Vector3(0.012, 0.002, -0.075)), C_FEATHER_TIP)
	_put(st, _box(0.006, 0.006, 0.24), xf * Transform3D(Basis(), Vector3(0, 0.004, 0.0)), C_SHAFT)


## 폐비닐: 구겨진 검은 덩이
static func build_trash(h: int) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var r := RandomNumberGenerator.new()
	r.seed = h
	_put(st, _ball(), Transform3D(Basis(Vector3.UP, r.randf() * TAU) * Basis.from_scale(Vector3(0.2, 0.09, 0.15)), Vector3(0, 0.04, 0)), C_TRASH)
	for j in 4:
		var a := r.randf() * TAU
		var b := Basis(Vector3.UP, a) * Basis(Vector3.RIGHT, r.randf_range(-0.5, 0.5))
		_put(st, _ball(), Transform3D(b * Basis.from_scale(Vector3(0.1, 0.05, 0.08)), Vector3(cos(a) * 0.1, 0.06 + r.randf() * 0.03, sin(a) * 0.08)), C_TRASH_HI if j % 2 == 0 else C_TRASH)
	st.index()
	return st.commit()


## 반지름 1 의 낮은 공(놓을 때 늘여 씀). lo 면 더 낮게(작은 조각)
static func _ball(lo := false) -> SphereMesh:
	var s := SphereMesh.new()
	s.radius = 1.0
	s.height = 2.0
	s.radial_segments = 6 if lo else 10
	s.rings = 3 if lo else 5
	return s


static func _cyl(r: float, h: float) -> CylinderMesh:
	var c := CylinderMesh.new()
	c.top_radius = r
	c.bottom_radius = r
	c.height = h
	c.radial_segments = 8
	c.rings = 1
	return c


static func _box(x: float, y: float, z: float) -> BoxMesh:
	var b := BoxMesh.new()
	b.size = Vector3(x, y, z)
	return b


## 조각 하나를 빛깔과 함께 그물에 더함
static func _put(st: SurfaceTool, m: PrimitiveMesh, xf: Transform3D, c: Color) -> void:
	var a := m.get_mesh_arrays()
	var vs: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	var ns: PackedVector3Array = a[Mesh.ARRAY_NORMAL]
	var idx: PackedInt32Array = a[Mesh.ARRAY_INDEX]
	var nb := xf.basis.inverse().transposed()
	for i in idx:
		st.set_color(c)
		st.set_normal((nb * ns[i]).normalized())
		st.add_vertex(xf * vs[i])
