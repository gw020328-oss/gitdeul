class_name UiPortrait
extends SubViewportContainer
## 이웃의 모습 한 장(지금 게임의 모형, assets/animals/). 축하 화면과 도감이 씀.
## 모형은 ActorModels 에서 읽기만 함(그림에서 만든 모형이 있으면 그것, 없으면 간단한 모형). 풀은 다 자란 모습.
## 화면 없이 돌 때(--headless)도 노드는 만들어지고, 그림만 비어 있음.

var sp_id := ""


static func make(sp: String, side: float) -> UiPortrait:
	var p := UiPortrait.new()
	p.sp_id = sp
	p.name = "Portrait"
	p.stretch = true
	p.custom_minimum_size = Vector2(side, side)
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p._build()
	return p


## 몸짓(AnimationPlayer)은 나무에 붙어야 돌아서, 틀에 맞추는 일은 여기서 함
func _ready() -> void:
	var inst := get_node_or_null("View/Model") as Node3D
	if inst == null:
		return
	var cam := get_node("View/Cam") as Camera3D
	if not _fits.has(inst.scene_file_path):
		_fit(cam, idle_points(inst))
		_fits[inst.scene_file_path] = cam.transform
	cam.transform = _fits[inst.scene_file_path]
	cam.near = minf(0.05, cam.position.length() * 0.1)  # 엽낭게처럼 1cm 남짓한 몸은 카메라가 아주 가까움


func _build() -> void:
	var vp := SubViewport.new()
	vp.name = "View"
	vp.own_world_3d = true
	vp.transparent_bg = true
	vp.msaa_3d = Viewport.MSAA_4X
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(vp)
	var plant := Game.content != null and Game.content.sp.has(sp_id) and str(Game.content.sp[sp_id].get("kind", "")) == "plant"
	var path := ActorModels.path_for(sp_id, false, 3 if plant else 0)
	if not plant and ActorModels.has_meshy(sp_id):
		path = ActorModels.path_for(sp_id, true)
	var info := ActorModels.info(path)
	var h := 1.0
	var l := 1.0
	if not info.is_empty():
		var inst: Node3D = (info.scene as PackedScene).instantiate()
		inst.name = "Model"
		vp.add_child(inst)
		h = maxf(0.05, float(info.height))
		l = maxf(0.05, float(info.length))
		inst.rotation.y = deg_to_rad(-35.0)   # 옆에서 조금 앞으로 돈 모습
		var ap := inst.find_child("AnimationPlayer", true, false) as AnimationPlayer
		if ap != null and ap.has_animation("idle"):
			ap.play("idle")
	# 어림한 첫 자리(발밑이 원점, 키 h, 길이 l). 보는 쪽만 이것으로 정하고, 거리와 가운데는 _fit 이 몸에 맞춤
	var size := maxf(h, l * 0.8)
	var cam := Camera3D.new()
	cam.fov = 30.0
	var dist := size * 2.0
	cam.name = "Cam"
	vp.add_child(cam)
	var at := Vector3(0, h * 0.55 + size * 0.25, dist)
	cam.transform = Transform3D(Basis.looking_at(Vector3(0, h * 0.45, 0) - at, Vector3.UP), at)   # 아직 나무 밖이라 look_at 대신
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-40, 30, 0)
	sun.light_energy = 1.2
	sun.light_color = Color(1.0, 0.95, 0.85)
	vp.add_child(sun)
	var env := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_CLEAR_COLOR
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(0.95, 0.9, 0.82)
	e.ambient_light_energy = 0.7
	env.environment = e
	vp.add_child(env)


## 몸이 그림에서 차지하는 몫(긴 쪽). 나머지가 고른 여백
const EDGE := 0.88
## idle 몸짓을 이만큼 나누어 봄(고개를 들고 꼬리를 흔들어도 틀 안에 있게)
const IDLE_SAMPLES := 8

## 모형 파일 -> 맞춘 카메라 자리. 종마다 한 번만 셈
static var _fits := {}


## 몸 전체가 가운데에, 긴 쪽이 EDGE 만큼 차게 카메라를 옮김.
## 키와 길이(gd_height, gd_length)는 몸통으로 잰 값이라 든 고개, 귀, 뿔, 집게발이 넘침. 그래서 꼭짓점으로 맞춤
static func _fit(cam: Camera3D, pts: PackedVector3Array) -> void:
	if pts.is_empty():
		return
	for i in 6:  # 가까운 데와 먼 데가 달리 움직이므로 몇 번 되풀이해 맞춤
		var b := frame_box(cam, pts)
		var d := -(cam.transform.affine_inverse() * Vector3.ZERO).z
		var c := b.get_center() * d * tan(deg_to_rad(cam.fov * 0.5))
		cam.transform.origin += cam.transform.basis * Vector3(c.x, c.y, d * (maxf(b.size.x, b.size.y) * 0.5 / EDGE - 1.0))


## idle 몸짓의 여러 때에 몸의 꼭짓점이 있는 자리(모형을 담은 그림의 좌표). 나무에 붙어 있어야 몸짓이 돎.
## 뼈대에 묶인 점은 그 점을 끄는 뼈마다의 자리를 모두 넣음(진짜 자리는 늘 그 사이라 틀 밖으로 나가지 않음)
static func idle_points(inst: Node3D, samples: int = IDLE_SAMPLES) -> PackedVector3Array:
	var parts := []  # [MeshInstance3D, Skeleton3D 또는 null, {묶임 번호 -> 점들}]
	for n in inst.find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		var sk := mi.get_node_or_null(mi.skeleton) as Skeleton3D if mi.skin != null else null
		var groups := {}
		for k in mi.mesh.get_surface_count():
			var arr := mi.mesh.surface_get_arrays(k)
			var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
			if sk == null:
				groups[0] = groups.get(0, PackedVector3Array()) + v
				continue
			var bones: PackedInt32Array = arr[Mesh.ARRAY_BONES]
			var weights: PackedFloat32Array = arr[Mesh.ARRAY_WEIGHTS]
			var per := bones.size() / v.size()
			var seen := {}  # 면마다 나뉜 같은 점은 한 번만
			for i in v.size():
				for j in per:
					if weights[i * per + j] < 0.02:
						continue
					var bi := bones[i * per + j]
					var key := [bi, v[i]]
					if seen.has(key):
						continue
					seen[key] = true
					if not groups.has(bi):
						groups[bi] = []
					groups[bi].append(v[i])
		if sk == null and groups.has(0):
			# 뼈대 없는 받은 모형은 점이 만 개가 넘어 겉껍질만 씀(틀 안의 자리는 같음)
			var hull := mi.mesh.create_convex_shape(true, false)
			if hull != null and hull.points.size() > 3:
				groups[0] = hull.points
		for g in groups:
			groups[g] = PackedVector3Array(groups[g])
		parts.append([mi, sk, groups])
	var ap := inst.find_child("AnimationPlayer", true, false) as AnimationPlayer
	var moving := ap != null and ap.has_animation("idle")
	var out := PackedVector3Array()
	for s in (samples if moving else 1):
		if moving:
			ap.play("idle")
			ap.seek(ap.get_animation("idle").length * float(s) / samples, true)
		for p in parts:
			var mi: MeshInstance3D = p[0]
			var sk: Skeleton3D = p[1]
			var t := _to_view(mi, inst)
			for g in p[2]:
				if sk == null:
					var v: PackedVector3Array = p[2][g]
					# 뼈대 없는 물고기는 모양 바꿈(blend shape)으로 꼬리를 흔듦
					if range(mi.get_blend_shape_count()).any(func(i): return absf(mi.get_blend_shape_value(i)) > 0.001):
						var baked := mi.bake_mesh_from_current_blend_shape_mix()
						v = PackedVector3Array()
						for k in baked.get_surface_count():
							v.append_array(baked.surface_get_arrays(k)[Mesh.ARRAY_VERTEX])
					out.append_array(t * v)
				else:
					var bone := mi.skin.get_bind_bone(g)
					if bone < 0:
						bone = sk.find_bone(mi.skin.get_bind_name(g))
					out.append_array((t * sk.get_bone_global_pose(bone) * mi.skin.get_bind_pose(g)) * (p[2][g] as PackedVector3Array))
	if moving:
		ap.seek(0.0, true)
	return out


static func _to_view(n: Node3D, inst: Node3D) -> Transform3D:
	var t := n.transform
	while n != inst:
		n = n.get_parent() as Node3D
		t = n.transform * t
	return t


## 점들이 그림 안에서 차지하는 자리(가운데가 0, 네 변이 -1 과 1)
static func frame_box(cam: Camera3D, pts: PackedVector3Array) -> Rect2:
	var inv := cam.transform.affine_inverse()
	var k := 1.0 / tan(deg_to_rad(cam.fov * 0.5))
	var out := Rect2()
	for i in pts.size():
		var q := inv * pts[i]
		var s := Vector2(q.x, q.y) * k / -q.z
		out = Rect2(s, Vector2.ZERO) if i == 0 else out.expand(s)
	return out
