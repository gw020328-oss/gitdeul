class_name ActorWings
extends RefCounted
## 받은 모형(ActorCfg.MESHY_RIG)에 없는 나는 몸을 코드로 붙임. 모형 파일은 그대로 둠. 나는 동안만 보임.
##   하늘다람쥐: 네 발을 벌린 몸짓 "glide" 와, 앞발과 뒷발 사이의 날개막
##   넓적부리도요: 간단한 모형의 몸짓 "fly" 와 날개. 뼈대가 같아 그대로 맞음. 접은 날개는 받은 몸 속에 들어가 있어 펴며 나옴
## 뼈대가 다르면(다른 모형을 대신 끼웠을 때) 붙이지 않음(fit 이 null). 그때는 예전처럼 간단한 모형으로 바꿔 날음.

const FOLD_T := 0.3  # 내려앉은 뒤 날개를 접는 몸짓이 끝날 때까지 더 보이는 시간(초). ActorAnim.XFADE 보다 조금 김
const OPEN_T := 0.16  # 막이 펴지는 시간(초)

## 활공할 때의 발끝(뼈 n1 의 자리, 오른쪽). 왼쪽은 뒤집은 것
const FORE := Vector3(0.150, 0.064, 0.072)
const HIND := Vector3(0.138, 0.058, -0.092)
## 본디 다리는 쭉 뻗으면 배의 살을 끌고 가 각이 지므로, 활공하는 동안 줄여서 몸 안에 넣어 둠. 보이는 다리와 발은 막에 붙은 것
const TUCK := {"n16": Vector3(0.025, 0.060, 0.030), "n18": Vector3(-0.025, 0.060, 0.030), "n20": Vector3(0.030, 0.060, -0.030), "n22": Vector3(-0.030, 0.060, -0.030)}

static var _webs := {}  # 막과 날개의 그물(종마다 하나)
static var _clips := {}  # 만든 몸짓(종마다 하나)

var part: MeshInstance3D
var clip := ""
var on := false
var _web := false
var _open := 0.0
var _left := 0.0
var _body: MeshInstance3D
var _skins: Array[Skin] = []  # [평소, 나는 동안]


## 이 모형에 나는 몸을 붙임. 몸짓을 얹기(ActorAnim.attach) 전에 부름. 못 붙이면 null
static func fit(sp: String, model: Node3D) -> ActorWings:
	var sk := model.get_node_or_null("model/Skeleton3D") as Skeleton3D
	var ap := model.get_node_or_null("AnimationPlayer") as AnimationPlayer
	var body := model.get_node_or_null("model/Skeleton3D/body") as MeshInstance3D
	if sk == null or ap == null or body == null or not ap.has_animation("move"):
		return null
	var w := ActorWings.new()
	w._body = body
	match sp:
		"flyingsquirrel":
			if not ap.has_animation("cling"):
				return null
			w.clip = "glide"
			if not _webs.has(sp):
				_webs[sp] = _membrane()
				_clips[sp] = _glide(ap.get_animation("move"), sk)
			var hold := BoneAttachment3D.new()
			hold.name = "Web"
			hold.bone_name = "n1"
			sk.add_child(hold)
			w.part = MeshInstance3D.new()
			w.part.material_override = body.get_active_material(0)
			hold.add_child(w.part)
			w._web = true
		"spoonbillsandpiper":
			var info := ActorModels.info(ActorModels.path_for(sp, false))
			if info.is_empty() or not info.fly or sk.get_bone_count() != 24:
				return null
			w.clip = "fly"
			if not _webs.has(sp):
				var src := (info.scene as PackedScene).instantiate()
				_webs[sp] = _wings(src.get_node("model/Skeleton3D/body"), body)
				_clips[sp] = (src.get_node("AnimationPlayer") as AnimationPlayer).get_animation("fly")
				_webs[sp + "_skin"] = (src.get_node("model/Skeleton3D/body") as MeshInstance3D).skin
				_webs[sp + "_still"] = _still(body.skin, sk)
				src.free()
			w.part = MeshInstance3D.new()
			w.part.skin = _webs[sp + "_skin"]
			w.part.material_override = body.get_active_material(0)
			sk.add_child(w.part)
			w.part.skeleton = NodePath("..")
			w._skins = [body.skin, _webs[sp + "_still"]]
		_:
			return null
	w.part.name = "Wings"
	w.part.mesh = _webs[sp]
	w.part.visible = false
	var lib := ap.get_animation_library("").duplicate() as AnimationLibrary  # 토막 묶음은 장면이 함께 씀. 이 마리의 것만 늘림
	lib.add_animation(w.clip, _clips[sp])
	ap.remove_animation_library("")
	ap.add_animation_library("", lib)
	return w


## 장면마다 부름. flying 은 지금 나는 몸짓인가
func update(flying: bool, dt: float) -> void:
	if flying:
		_left = FOLD_T
	else:
		_left -= dt
	if _web:
		_open = move_toward(_open, 1.0 if flying else 0.0, dt / OPEN_T)
		part.scale = Vector3(maxf(_open, 0.01), 1.0, 0.75 + 0.25 * _open)
	var now := (_open > 0.0) if _web else _left > 0.0
	if now != on:
		on = now
		part.visible = on
		if not _skins.is_empty():
			_body.skin = _skins[1 if on else 0]


# ---------------------------------------------------------------- 하늘다람쥐

static func _set_key(an: Animation, bone: String, type: Animation.TrackType, v: Variant) -> void:
	var path := NodePath("model/Skeleton3D:" + bone)
	var t := an.find_track(path, type)
	if t < 0:
		t = an.add_track(type)
		an.track_set_path(t, path)
	while an.track_get_key_count(t) > 0:
		an.track_remove_key(t, 0)
	an.track_insert_key(t, 0.0, v)


## 걷는 몸짓에서 몸을 앞으로 눕혀 납작하게, 꼬리를 곧게, 다리는 몸 안으로 넣음
static func _glide(move: Animation, sk: Skeleton3D) -> Animation:
	var an := move.duplicate(true) as Animation
	an.resource_name = "glide"
	_set_key(an, "n2", Animation.TYPE_POSITION_3D, sk.get_bone_rest(sk.find_bone("n2")).origin)
	_set_key(an, "n3", Animation.TYPE_SCALE_3D, Vector3(1.05, 0.8, 1.05))
	_set_key(an, "n3", Animation.TYPE_ROTATION_3D, Quaternion(Vector3.RIGHT, 0.22))  # 앉은 몸을 앞으로 눕힘
	_set_key(an, "n14", Animation.TYPE_ROTATION_3D, Quaternion.IDENTITY)
	for bone: String in TUCK:
		_set_key(an, bone, Animation.TYPE_POSITION_3D, TUCK[bone])
		_set_key(an, bone, Animation.TYPE_ROTATION_3D, Quaternion.IDENTITY)
		_set_key(an, bone, Animation.TYPE_SCALE_3D, Vector3.ONE * 0.2)
	return an


## 앞발 끝에서 뒷발 끝까지의 막. 위는 등 빛깔, 아래는 배 빛깔. 가장자리로 갈수록 얇아지고 가운데가 위로 부풂
static func _membrane() -> ArrayMesh:
	var back := Color("7d7466")
	var belly := Color("ece6da")
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	const NS := 7
	const NT := 10
	for sx: float in [1.0, -1.0]:
		for top: bool in [true, false]:
			st.set_smooth_group(int(top) + (2 if sx > 0.0 else 0))
			for i in NS:
				for j in NT:
					var c: Array[Vector3] = []
					var u: Array[float] = []
					for d: Array in [[0, 0], [1, 0], [1, 1], [0, 1]]:
						var s := float(i + d[0]) / NS
						var t := float(j + d[1]) / NT
						c.append(_web_at(s, t, sx, 1.0 if top else -1.0))
						u.append(s)
					var order := [0, 1, 2, 0, 2, 3] if (sx > 0.0) != top else [0, 2, 1, 0, 3, 2]
					for k: int in order:
						st.set_color(back if top or u[k] > 0.93 else belly)
						st.add_vertex(c[k])
		st.set_smooth_group(4)
		for tip: Vector3 in [FORE, HIND]:
			var end := tip * Vector3(sx, 1.0, 1.0)
			var hip := Vector3(0.045 * sx, tip.y - 0.004, tip.z * 0.55)
			_blob(st, hip.lerp(end, 0.5), end - hip, Vector3(0.010, 0.008, hip.distance_to(end) * 0.56), back, belly)
			_blob(st, end, end - hip, Vector3(0.011, 0.007, 0.018), belly, belly)
	st.set_smooth_group(5)
	_blob(st, Vector3(0, 0.047, -0.012), Vector3(0, 0.12, 1.0), Vector3(0.080, 0.034, 0.088), belly, belly)  # 다리를 넣은 자리의 울퉁불퉁한 배를 덮음
	st.index()
	st.generate_normals()
	return st.commit()


## 둥근 덩이 하나(다리, 발). along 쪽으로 긴 타원. 위와 아래의 빛깔이 다름
static func _blob(st: SurfaceTool, at: Vector3, along: Vector3, r: Vector3, up: Color, low: Color) -> void:
	var ball := SphereMesh.new()
	ball.radius = 1.0
	ball.height = 2.0
	ball.radial_segments = 8 if r.x < 0.03 else 16
	ball.rings = 5 if r.x < 0.03 else 9
	var a := ball.get_mesh_arrays()
	var vs: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	var turn := Basis.looking_at(-along.normalized(), Vector3.UP)
	for k: int in a[Mesh.ARRAY_INDEX]:
		st.set_color(up if vs[k].y > -0.1 else low)
		st.add_vertex(at + turn * (vs[k] * r))


static func _web_at(s: float, t: float, sx: float, side: float) -> Vector3:
	var f := FORE
	var h := HIND
	var hang := sin(PI * t)
	var x := lerpf(0.0, lerpf(f.x, h.x, t) - 0.026 * hang, s)
	var z := lerpf(lerpf(0.050, -0.075, t), lerpf(f.z, h.z, t), s) + 0.010 * sin(PI * s) * cos(PI * t) * -1.0
	var thick := 0.005 * (1.0 - s * s) * (0.25 + 0.75 * hang)
	return Vector3(x * sx, lerpf(f.y, h.y, t) + 0.014 * sin(PI * s) * hang + thick * side, z)


# ---------------------------------------------------------------- 넓적부리도요

## 간단한 모형의 그물에서 날개 뼈(n10, n13)에 붙은 세모만 떼고, 빛깔은 받은 몸의 등 빛깔로, 면은 매끈하게
static func _wings(src: MeshInstance3D, body: MeshInstance3D) -> ArrayMesh:
	var a := src.mesh.surface_get_arrays(0)
	var vs: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	var js: PackedInt32Array = a[Mesh.ARRAY_BONES]
	var ix: PackedInt32Array = a[Mesh.ARRAY_INDEX]
	if ix.is_empty():
		ix = PackedInt32Array(range(vs.size()))
	var per := js.size() / vs.size()
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(0)
	for k in range(0, ix.size(), 3):
		var b := js[ix[k] * per]
		if b != 10 and b != 13:
			continue
		for q in 3:
			st.set_color(Color("8b7d69"))
			st.set_bones(PackedInt32Array([b, 0, 0, 0]))
			st.set_weights(PackedFloat32Array([1, 0, 0, 0]))
			st.add_vertex(vs[ix[k + q]])
	st.index()
	st.generate_normals()
	return st.commit()


## 받은 몸의 접은 날개 살이 날갯짓에 끌려가지 않게, 날개 뼈에 매인 자리를 몸통 뼈(n4)에 맴
static func _still(skin: Skin, sk: Skeleton3D) -> Skin:
	var out := skin.duplicate() as Skin
	var hold := sk.find_bone("n4")
	for k in out.get_bind_count():
		var b := out.get_bind_bone(k)
		if b < 0:
			b = sk.find_bone(out.get_bind_name(k))
		if sk.get_bone_name(b) in ["n8", "n9", "n10", "n11", "n12", "n13"]:
			var to := sk.get_bone_global_rest(hold).affine_inverse() * sk.get_bone_global_rest(b)
			if out.get_bind_bone(k) >= 0:
				out.set_bind_bone(k, hold)
			else:
				out.set_bind_name(k, "n4")
			out.set_bind_pose(k, to * out.get_bind_pose(k))
	return out
