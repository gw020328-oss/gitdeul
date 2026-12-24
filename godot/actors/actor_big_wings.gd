class_name ActorBigWings
extends ActorWings
## 두루미, 황새, 큰고니(ActorCfg.MESHY_H)가 받은 몸 그대로 나는 길. 모형 파일에는 뼈대가 없으므로 코드로 붙임.
##   서 있을 때는 파일의 그물 그대로임. 나는 동안만 같은 그물에 뼈대를 매단 것으로 바꾸고 날개를 보임.
##   뼈대의 쉬는 자세가 곧 선 자세라, 바꾸는 순간의 모습은 같음. 몸짓 "fly" 가 목을 앞으로 뻗고 다리를 뒤로 모으고 날갯짓함
## 자리는 모두 모형의 미터(발밑이 원점, 앞이 +Z). 목과 다리의 자리는 모형마다 재어 적은 값이라, 모형을 바꾸면 다시 재야 함

const SHAPE := {
	"crane": {
		"body": Vector3(0, 0.90, 0), "pitch": 0.42,
		"neck": [Vector2(0.15, 0.98), Vector2(0.18, 1.09), Vector2(0.165, 1.20), Vector2(0.125, 1.29), Vector2(0.135, 1.385), Vector2(0.20, 1.45)],  # 목의 가운데 줄(z, y)
		"reach": [0.30, 0.12, 0.02, -0.02, -0.03], "bill": Vector2(-0.38, -0.04), "nape": 0.09,  # 날 때 목 마디가 보는 높이각, 부리의 높이각(선 때, 날 때), 목덜미와 등이 만나는 z
		"hip": Vector3(0.055, 0.63, -0.075), "ankle": Vector3(0.055, 0.035, -0.09), "leg_back": -0.15,
		"fold": [Vector2(-0.25, 0.95), Vector2(0.03, 0.78)], "fold_to": 0.95, "flank": Vector4(0.088, 0.098, 0.070, 0.085), "rump": -0.26,  # 접은 날개의 검은 깃이 시작되는 줄. 날 때 그 뒤를 줄여 넣음. flank 는 그 깃이 배와 갈라지는 x(앞쪽 둘, 뒤쪽 둘), rump 는 꼬리가 시작되는 z
		"wing": Vector3(0.085, 1.02, 0.09), "len": 1.14, "chord": 0.36, "fingers": 0.75, "beat": 0.5,
		"tail": Vector3(0, 0.90, -0.20), "tail_len": 0.17,
		"dark": "inner",  # 첫째날개깃은 희고, 둘째와 셋째날개깃이 검음
	},
	"stork": {
		"body": Vector3(0, 0.67, 0), "pitch": 0.48,
		"neck": [Vector2(0.09, 0.74), Vector2(0.125, 0.83), Vector2(0.10, 0.93), Vector2(0.065, 1.01), Vector2(0.075, 1.075), Vector2(0.115, 1.09)],
		"reach": [0.30, 0.12, 0.02, -0.02, -0.03], "bill": Vector2(-0.50, -0.05), "nape": 0.045,
		"hip": Vector3(0.04, 0.475, -0.065), "ankle": Vector3(0.045, 0.03, -0.07), "leg_back": -0.15,
		"fold": [Vector2(-0.18, 0.74), Vector2(0.03, 0.635)], "fold_to": 1.0, "flank": Vector4(0.068, 0.080, 0.048, 0.062), "rump": -0.25,
		"wing": Vector3(0.07, 0.775, 0.06), "len": 0.98, "chord": 0.30, "fingers": 1.0, "beat": 0.4545,
		"tail": Vector3(0, 0.66, -0.15), "tail_len": 0.14,
		"dark": "all",  # 날개깃이 모두 검음
	},
	"swan": {
		"body": Vector3(0, 0.14, 0), "pitch": 0.0,
		"neck": [Vector2(0.37, 0.11), Vector2(0.36, 0.24), Vector2(0.315, 0.38), Vector2(0.28, 0.51), Vector2(0.285, 0.60), Vector2(0.34, 0.66)],
		"reach": [0.75, 0.38, 0.12, 0.02, -0.02], "bill": Vector2(-0.32, -0.05), "nape": 0.31, "nape_soft": 0.14,
		"wing": Vector3(0.10, 0.215, 0.20), "len": 1.05, "chord": 0.33, "fingers": 0.45, "beat": 0.3846,
		"belly": Vector3(0.180, 0.105, 0.40), "belly_at": Vector3(0, 0.035, 0.06),  # 물에 잠기던 배가 평평해 둥근 배를 덧댐
		"dark": "",
	},
}
const WING_FOLD := 0.10  # 접었을 때 날개의 크기(몸속에 들어감)
const STEPS := 12  # 날갯짓 한 바퀴의 자리 수

static var _cache_big := {}  # 종 -> {mesh, skin, wing, wskin, bones}

var _plain: Mesh  # 파일의 그물
var _bent: ArrayMesh  # 뼈대에 맨 그물


static func fit_big(sp: String, model: Node3D) -> ActorBigWings:
	var body := model.get_node_or_null("model/body") as MeshInstance3D
	var ap := model.get_node_or_null("AnimationPlayer") as AnimationPlayer
	if not SHAPE.has(sp) or body == null or ap == null or not body.mesh is ArrayMesh or not ap.has_animation("idle"):
		return null
	if not _cache_big.has(sp):
		_cache_big[sp] = _build(SHAPE[sp], body.mesh)
	var made: Dictionary = _cache_big[sp]
	var w := ActorBigWings.new()
	w.clip = "fly"
	w._body = body
	w._plain = body.mesh
	w._bent = made.mesh
	var sk := Skeleton3D.new()
	sk.name = "Flight"
	for b: Dictionary in made.bones:
		var k := sk.add_bone(b.name)
		if b.up != "":
			sk.set_bone_parent(k, sk.find_bone(b.up))
		sk.set_bone_rest(k, b.rest)
	sk.reset_bone_poses()
	body.get_parent().add_child(sk)
	w.part = MeshInstance3D.new()
	w.part.name = "Wings"
	w.part.mesh = made.wing
	w.part.skin = made.skin
	w.part.material_override = body.get_active_material(0)
	w.part.visible = false
	sk.add_child(w.part)
	w.part.skeleton = NodePath("..")
	w._skins = [null, made.skin]
	var lib := ap.get_animation_library("").duplicate() as AnimationLibrary
	lib.add_animation("fly", made.fly)
	ap.remove_animation_library("")
	ap.add_animation_library("", lib)
	return w


func update(flying: bool, dt: float) -> void:
	_left = FOLD_T if flying else _left - dt
	var now := _left > 0.0
	if now == on:
		return
	on = now
	part.visible = on
	var keep: Array[float] = []  # 그물을 바꾸면 모양 키의 무게가 풀림. 고개를 숙인 채 날아오를 때 튀지 않게 옮김
	for k in _body.get_blend_shape_count():
		keep.append(_body.get_blend_shape_value(k))
	_body.mesh = _bent if on else _plain
	_body.skin = _skins[1] if on else null
	_body.skeleton = NodePath("../Flight") if on else NodePath("")
	for k in keep.size():
		_body.set_blend_shape_value(k, keep[k])


# ---------------------------------------------------------------- 뼈대와 그물 (종마다 한 번)

static func _build(S: Dictionary, src: ArrayMesh) -> Dictionary:
	var out := {}
	var bones: Array[Dictionary] = []
	var at := {}  # 뼈 이름 -> 선 자세의 자리(모형 안)
	var add := func(name: String, up: String, pos: Vector3, basis: Basis = Basis.IDENTITY) -> void:
		at[name] = pos
		var from: Vector3 = at[up] if up != "" else Vector3.ZERO
		bones.append({"name": name, "up": up, "rest": Transform3D(basis, pos - from)})
	add.call("body", "", S.body)
	add.call("trunk", "body", S.body)
	var neck: Array = S.neck
	for k in neck.size():
		add.call("neck%d" % k, "body" if k == 0 else "neck%d" % (k - 1), Vector3(0, neck[k].y, neck[k].x))
	if S.has("fold"):
		var mid: Vector2 = (S.fold[0] + S.fold[1]) * 0.5
		add.call("fold", "body", Vector3(0, mid.y, mid.x))
		add.call("tail", "body", S.tail, Basis.from_scale(Vector3.ONE * WING_FOLD))
	for sd: Array in [["R", 1.0], ["L", -1.0]]:
		var m := Vector3(sd[1], 1, 1)
		if S.has("hip"):
			add.call("leg" + sd[0], "body", S.hip * m)
			add.call("foot" + sd[0], "leg" + sd[0], S.ankle * m)
		var L: float = S.len
		var root: Vector3 = S.wing * m
		add.call("arm" + sd[0], "body", root, Basis(Vector3.UP, 1.3 * sd[1]).scaled_local(Vector3.ONE * WING_FOLD))
		add.call("fore" + sd[0], "arm" + sd[0], root + Vector3(0.27 * L * sd[1], 0, 0))
		add.call("hand" + sd[0], "fore" + sd[0], root + Vector3(0.55 * L * sd[1], 0, 0))
	var ids := {}
	var skin := Skin.new()
	for k in bones.size():
		ids[bones[k].name] = k
		skin.add_bind(k, Transform3D(Basis.IDENTITY, -at[bones[k].name]))
	out.bones = bones
	out.skin = skin
	out.mesh = _bend(S, src, ids)
	out.wing = _feathers(S, src, ids)
	out.fly = _fly(S, bones)
	return out


## 파일의 그물에 뼈의 무게를 더함. 꼭짓점, 빛깔, 모양 키는 그대로
static func _bend(S: Dictionary, src: ArrayMesh, ids: Dictionary) -> ArrayMesh:
	var a := src.surface_get_arrays(0)
	var vs: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	var js := PackedInt32Array()
	var ws := PackedFloat32Array()
	js.resize(vs.size() * 4)
	ws.resize(vs.size() * 4)
	var trunk: int = ids.trunk
	var neck: Array = S.neck
	var n0: Vector2 = neck[0]
	var up: Vector2 = (neck[1] - n0).normalized()
	var starts: Array[float] = [0.0]
	for k in range(1, neck.size()):
		starts.append(starts[k - 1] + neck[k - 1].distance_to(neck[k]))
	var nape: float = S.nape
	var soft: float = S.get("nape_soft", 0.0)  # 등이 목을 따라 부드럽게 당겨지는 너비
	var has_fold := S.has("fold")
	var hip: Vector3 = S.get("hip", Vector3.ZERO)
	var foot_y: float = S.get("ankle", Vector3.ZERO).y
	var f0 := Vector2.ZERO
	var fn := Vector2.ZERO
	if has_fold:
		f0 = S.fold[0]
		var d: Vector2 = (S.fold[1] - f0).normalized()
		fn = Vector2(d.y, -d.x)
	for i in vs.size():
		var v := vs[i]
		var q := Vector2(v.z, v.y)
		var j0 := trunk
		var j1 := trunk
		var w1 := 0.0
		var w2 := 0.0  # 몸통에 남는 몫
		var s := (q - n0).dot(up)
		if s > -0.07 and v.z > nape - soft - 0.6 * maxf(s - 0.13, 0.0):
			if soft > 0.0:
				w2 = (1.0 - smoothstep(nape - soft, nape + 0.04, v.z)) * (1.0 - smoothstep(0.16, 0.26, s))
			# 목: 가운데 줄을 따라 잰 자리. 마디 사이는 부드럽게 섞음
			var best := INF
			for k in neck.size() - 1:
				var e: Vector2 = neck[k + 1] - neck[k]
				var u: float = (q - neck[k]).dot(e) / e.length_squared()
				var uc := clampf(u, 0.0, 1.0)
				var d2: float = q.distance_squared_to(neck[k] + e * uc)
				if d2 < best:
					best = d2
					s = starts[k] + (minf(u, 0.0) if k == 0 else uc) * e.length() if k < neck.size() - 2 else starts[k] + maxf(u, 0.0) * e.length()
			var hit := -1
			for k in neck.size():
				if s > starts[k] - (0.07 if k == 0 else 0.05):
					hit = k
			var on_bill: float = (q - neck[-1]).dot(Vector2.from_angle(S.bill.x))
			if on_bill > 0.04 and absf((q - neck[-1]).cross(Vector2.from_angle(S.bill.x))) < 0.06:
				j1 = ids["neck%d" % (neck.size() - 1)]  # 아래로 숙인 긴 부리가 목 마디에 붙지 않게
				w1 = 1.0
			elif hit >= 0:
				j0 = trunk if hit == 0 else int(ids["neck%d" % (hit - 1)])
				j1 = ids["neck%d" % hit]
				w1 = smoothstep(starts[hit] - (0.07 if hit == 0 else 0.05), starts[hit] + 0.05, s)
		elif has_fold and v.y < hip.y + 0.05 and v.z > hip.z - 0.085 and (absf(v.x) < hip.x + 0.03 or v.y < hip.y - 0.12):
			# 다리와 발
			var sd := "R" if v.x > 0.0 else "L"
			if v.y < foot_y + 0.03:
				j0 = ids["leg" + sd]
				j1 = ids["foot" + sd]
				w1 = 1.0 - smoothstep(foot_y - 0.01, foot_y + 0.03, v.y)
			else:
				j1 = ids["leg" + sd]
				w1 = 1.0 - smoothstep(hip.y - 0.03, hip.y + 0.05, v.y)
		elif has_fold:
			# 접은 날개의 뒷깃. 배는 가운데(x 가 작은 곳)라 빼 둠
			var back := (q - f0).dot(fn)
			var fl: Vector4 = S.flank
			var rear := 1.0 - smoothstep(hip.z - 0.06, hip.z - 0.02, v.z)
			var side := maxf(smoothstep(lerpf(fl.x, fl.z, rear), lerpf(fl.y, fl.w, rear), absf(v.x)), 1.0 - smoothstep(S.rump, S.rump + 0.05, v.z))
			j1 = ids.fold
			w1 = smoothstep(0.0, 0.07, back) * side
		js[i * 4] = j0
		js[i * 4 + 1] = j1
		js[i * 4 + 2] = trunk
		ws[i * 4] = (1.0 - w1) * (1.0 - w2)
		ws[i * 4 + 1] = w1 * (1.0 - w2)
		ws[i * 4 + 2] = w2
	a[Mesh.ARRAY_BONES] = js
	a[Mesh.ARRAY_WEIGHTS] = ws
	a[Mesh.ARRAY_TANGENT] = null
	var out := ArrayMesh.new()
	out.blend_shape_mode = src.blend_shape_mode
	for k in src.get_blend_shape_count():
		out.add_blend_shape(src.get_blend_shape_name(k))
	var shapes := src.surface_get_blend_shape_arrays(0)
	for sh: Array in shapes:
		sh[Mesh.ARRAY_TANGENT] = null
	out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a, shapes, _lods(src, vs.size()))
	out.surface_set_material(0, src.surface_get_material(0))
	out.custom_aabb = AABB(Vector3(-1.4, -0.6, -1.4), Vector3(2.8, 2.8, 2.8))
	return out


## 파일의 그물이 멀 때 쓰는 성긴 세모 목록. 셋에 하나만 옮김
static func _lods(src: ArrayMesh, verts: int) -> Dictionary:
	var out := {}
	var all: Array = RenderingServer.mesh_get_surface(src.get_rid(), 0).get("lods", [])
	for k in range(all.size() - 1, -1, -3):
		var raw: PackedByteArray = all[k].index_data
		var ix := PackedInt32Array()
		if verts > 65536:
			ix = raw.to_int32_array()
		else:
			ix.resize(raw.size() / 2)
			for i in ix.size():
				ix[i] = raw.decode_u16(i * 2)
		out[float(all[k].edge_length)] = ix
	return out


# ---------------------------------------------------------------- 날개

## 받은 몸의 흰 자리와 검은 자리의 빛깔(가운데값)
static func _tones(src: ArrayMesh) -> Array[Color]:
	var cs: PackedColorArray = src.surface_get_arrays(0)[Mesh.ARRAY_COLOR]
	var light: Array[Color] = []
	var dark: Array[Color] = []
	for k in range(0, cs.size(), 7):
		if cs[k].s < 0.25 and cs[k].v > 0.7:
			light.append(cs[k])
		elif cs[k].v < 0.25:
			dark.append(cs[k])
	var by := func(x: Color, y: Color) -> bool: return x.v < y.v
	light.sort_custom(by)
	dark.sort_custom(by)
	return [light[light.size() / 2] if not light.is_empty() else Color.WHITE, dark[dark.size() / 2] if not dark.is_empty() else Color.BLACK]


static func _feathers(S: Dictionary, src: ArrayMesh, ids: Dictionary) -> ArrayMesh:
	var tone := _tones(src)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(0)
	var quill := SurfaceTool.new()  # 깃은 면의 방향을 손으로 정함(겹친 깃마다 밝기가 들쭉날쭉하지 않게)
	quill.begin(Mesh.PRIMITIVE_TRIANGLES)
	for sx: float in [1.0, -1.0]:
		_wing(st, quill, S, ids, sx, tone)
	if S.has("tail"):
		for k in 7:
			var f := (k - 3) / 3.0
			var way := Vector3(sin(f * 0.42), 0, -cos(f * 0.42))
			_feather(quill, S.tail + Vector3(f * 0.035, -absf(f) * 0.006 - 0.001 * k, 0.03), way, S.tail_len * (1.06 - 0.12 * absf(f)), 0.05, 0.0, 0.0, _shade(tone[0], k), [ids.tail, ids.tail, 0.0])
	if S.has("belly"):
		var ball := SphereMesh.new()
		ball.radius = 1.0
		ball.height = 2.0
		ball.radial_segments = 20
		ball.rings = 11
		var m := ball.get_mesh_arrays()
		for k: int in m[Mesh.ARRAY_INDEX]:
			_point(st, S.belly_at + m[Mesh.ARRAY_VERTEX][k] * S.belly, tone[0], [ids.trunk, ids.trunk, 0.0])
	st.index()
	st.generate_normals()
	quill.index()
	var out := quill.commit(st.commit())
	out.custom_aabb = AABB(Vector3(-1.4, -0.6, -1.4), Vector3(2.8, 2.8, 2.8))
	return out


static func _shade(c: Color, k: int) -> Color:
	return c.darkened(0.05 if k % 2 == 0 else 0.0)


static func _point(st: SurfaceTool, p: Vector3, c: Color, b: Array) -> void:
	st.set_color(c)
	st.set_bones(PackedInt32Array([b[0], b[1], 0, 0]))
	st.set_weights(PackedFloat32Array([1.0 - b[2], b[2], 0, 0]))
	st.add_vertex(p)


## 날개를 따라 x(0 어깨 ~ 1 끝)의 뼈와 무게
static func _bone_at(ids: Dictionary, side: String, x: float) -> Array:
	if x < 0.41:
		return [ids["arm" + side], ids["fore" + side], smoothstep(0.20, 0.34, x)]
	return [ids["fore" + side], ids["hand" + side], smoothstep(0.48, 0.62, x)]


## 앞 가장자리의 z (날개 길이의 몫). 손목이 앞으로 나옴
static func _lead(x: float) -> float:
	return 0.055 * smoothstep(0.15, 0.55, x) - 0.02 * sin(clampf(x / 0.4, 0, 1) * PI) - 0.10 * pow(clampf((x - 0.55) / 0.45, 0, 1), 1.6)


static func _wing(st: SurfaceTool, quill: SurfaceTool, S: Dictionary, ids: Dictionary, sx: float, tone: Array[Color]) -> void:
	var L: float = S.len
	var C: float = S.chord
	var side := "R" if sx > 0.0 else "L"
	var o: Vector3 = S.wing * Vector3(sx, 1, 1)
	var m := Vector3(sx, 1, 1)
	# 날개깃: 안쪽(셋째와 둘째) 13장, 바깥(첫째) 10장
	for k in 23:
		var arm := k < 13
		var u := k / 12.0 if arm else (k - 13) / 9.0
		var x := lerpf(0.0, 0.55, u) if arm else lerpf(0.57, 0.84, u)
		var turn := lerpf(-0.04, 0.14, u) if arm else lerpf(0.20, 1.28, pow(u, 0.9))
		var long: float = C * (lerpf(0.86, 0.74, u) + 0.10 * pow(1.0 - u, 3.0)) if arm else L * lerpf(0.245, 0.27, sin(u * PI)) * (1.0 - 0.16 * u * u)
		var back := C * 0.20 if arm else C * lerpf(0.19, 0.05, u)
		var root := Vector3(x * L, 0.004 - 0.0006 * k, _lead(x) * L - back)
		var black: bool = S.dark == "all" or (S.dark == "inner" and arm)
		var wide := C * (0.25 if arm else 0.18)
		_feather(quill, o + root * m, Vector3(sin(turn) * sx, 0, -cos(turn)), long, wide, 0.0 if arm else float(S.fingers), 0.05 * sx, _shade(tone[1 if black else 0], k), _bone_at(ids, side, x))
	# 덮깃: 앞 가장자리가 둥근 도톰한 살. 위아래를 한 바퀴로 두름
	const NX := 16
	const PROF: Array[Vector2] = [Vector2(1.0, 0.30), Vector2(0.72, 0.50), Vector2(0.42, 0.85), Vector2(0.18, 1.0), Vector2(0.03, 0.55), Vector2(0.0, 0.0), Vector2(0.05, -0.35), Vector2(0.35, -0.30), Vector2(0.72, -0.30), Vector2(1.0, -0.28)]
	var ring := func(k: int) -> PackedVector3Array:
		var x := 0.88 * k / NX
		var c := C * (0.44 - 0.10 * x) * (1.0 - 0.80 * pow(maxf(0.0, (x - 0.5) / 0.38), 1.5))
		var th := 0.034 * (1.0 - 0.80 * x) * L
		var r := PackedVector3Array()
		for q in PROF:
			var scal := 1.0 + (0.05 * (k % 2) if q.x == 1.0 else 0.0)
			r.append(o + Vector3(x * L, q.y * th, _lead(x) * L - q.x * c * scal) * m)
		return r
	for k in NX:
		var a: PackedVector3Array = ring.call(k)
		var b: PackedVector3Array = ring.call(k + 1)
		var ba := _bone_at(ids, side, 0.88 * k / NX)
		var bb := _bone_at(ids, side, 0.88 * (k + 1) / NX)
		for q in PROF.size() - 1:
			var quad := [[a[q], ba], [b[q], bb], [b[q + 1], bb], [a[q], ba], [b[q + 1], bb], [a[q + 1], ba]]
			if sx < 0.0:
				quad.reverse()
			for e: Array in quad:
				_point(st, e[0], tone[0], e[1])


## 깃 한 장: 밑에서 끝까지 살짝 처지고 가운데가 솟음. finger 는 끝이 갈라지는 정도(0~1). 위아래 두 겹
static func _feather(st: SurfaceTool, root: Vector3, way: Vector3, long: float, wide: float, finger: float, tilt: float, col: Color, bone: Array) -> void:
	var across := way.cross(Vector3.UP).normalized()
	across = across.rotated(way, tilt)
	const T: Array[float] = [0.0, 0.45, 0.72, 0.90, 1.0]
	var w: Array[float] = [0.85, 1.0, lerpf(0.98, 0.72, finger), lerpf(0.78, 0.55, finger), 0.16]
	var rows: Array[PackedVector3Array] = []
	for k in T.size():
		var c := root + way * long * T[k] + Vector3.DOWN * 0.05 * long * T[k] * T[k]
		var h := across * wide * 0.5 * w[k]
		rows.append(PackedVector3Array([c - h, c + Vector3.UP * wide * 0.04 * w[k], c + h]))
	for face in 2:
		for k in T.size() - 1:
			for e in 2:
				var a := rows[k][e]
				var b := rows[k][e + 1]
				var c := rows[k + 1][e + 1]
				var d := rows[k + 1][e]
				st.set_normal((Vector3.UP + across * 0.16 * (e * 2 - 1)).normalized() if face == 0 else Vector3.DOWN)
				for p: Vector3 in ([a, c, b, a, d, c] if face == 0 else [a, b, c, a, c, d]):
					_point(st, p - Vector3.UP * 0.0012 * face, col, bone)


# ---------------------------------------------------------------- 몸짓

## 뼈마다 모형 안에서 본 돌림을 정하고, 어미 뼈를 덜어 내어 토막으로 적음(선 자세의 돌림은 모두 없음)
static func _fly(S: Dictionary, bones: Array[Dictionary]) -> Animation:
	var an := Animation.new()
	an.resource_name = "fly"
	an.length = S.beat
	an.loop_mode = Animation.LOOP_LINEAR
	var neck: Array = S.neck
	for b in bones:
		var name: String = b.name
		var t := an.add_track(Animation.TYPE_ROTATION_3D)
		an.track_set_path(t, NodePath("model/Flight:" + name))
		for k in STEPS + 1:
			var ph := TAU * k / STEPS
			var q := _turn_of(S, neck, name, ph)
			if b.up != "":
				q = _turn_of(S, neck, b.up, ph).inverse() * q
			an.rotation_track_insert_key(t, an.length * k / STEPS, q)
		var sc := Vector3.ONE
		if name == "fold":
			sc = Vector3(0.45, 0.30, 0.30)
		elif name == "trunk" and S.has("fold"):
			sc = Vector3(0.90, 1.0, 1.0)
		t = an.add_track(Animation.TYPE_SCALE_3D)
		an.track_set_path(t, NodePath("model/Flight:" + name))
		an.scale_track_insert_key(t, 0.0, sc)
		if name == "body":  # 날개를 내리칠 때 몸이 조금 떠오름
			t = an.add_track(Animation.TYPE_POSITION_3D)
			an.track_set_path(t, NodePath("model/Flight:body"))
			for k in STEPS + 1:
				an.position_track_insert_key(t, an.length * k / STEPS, S.body + Vector3.UP * 0.018 * -cos(TAU * k / STEPS + 0.4))
	return an


static func _turn_of(S: Dictionary, neck: Array, name: String, ph: float) -> Quaternion:
	if name.begins_with("neck"):
		var k := int(name.substr(4))
		if k == neck.size() - 1:
			return Quaternion(Vector3.RIGHT, S.bill.x - S.bill.y)
		var e: Vector2 = neck[k + 1] - neck[k]
		return Quaternion(Vector3.RIGHT, atan2(e.y, e.x) - float(S.reach[k]))
	var sd := 1.0 if name.ends_with("R") else -1.0
	match name.trim_suffix("R").trim_suffix("L"):
		"leg":
			return Quaternion(Vector3.RIGHT, PI * 0.5 + float(S.leg_back) + 0.03 * sin(ph))
		"foot":
			return Quaternion(Vector3.RIGHT, PI * 0.5 + float(S.leg_back) + 1.25)
		"fold":
			return Quaternion(Vector3.RIGHT, S.fold_to)
		"tail":
			return Quaternion(Vector3.RIGHT, 0.06)
		"arm":
			return _wing_turn(sd, 0.16 + 0.55 * cos(ph), 0.0, 0.10 * sin(ph))
		"fore":
			return _wing_turn(sd, 0.14 + 0.72 * cos(ph - 0.45), -0.10 * _lift(ph), 0.14 * sin(ph))
		"hand":
			return _wing_turn(sd, 0.10 + 0.95 * cos(ph - 0.95), 0.42 * _lift(ph), 0.18 * sin(ph))
	return Quaternion(Vector3.RIGHT, S.pitch)


## 날개를 올리는 동안 0~1(끝을 뒤로 접음)
static func _lift(ph: float) -> float:
	return pow(maxf(0.0, -sin(ph - 0.3)), 1.5)


static func _wing_turn(sd: float, up: float, sweep: float, twist: float) -> Quaternion:
	return Quaternion(Vector3.BACK, up * sd) * Quaternion(Vector3.UP, sweep * sd) * Quaternion(Vector3.RIGHT, twist)
