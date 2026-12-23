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
	# 몸 전체가 담기게 둠(발밑이 원점, 키 h, 길이 l)
	var size := maxf(h, l * 0.8)
	var cam := Camera3D.new()
	cam.fov = 30.0
	var dist := size * 2.0
	vp.add_child(cam)
	var at := Vector3(0, h * 0.55 + size * 0.25, dist)
	cam.transform = Transform3D(Basis.looking_at(Vector3(0, h * 0.45, 0) - at, Vector3.UP), at)   # 아직 나무 밖이라 look_at 대신
	if ActorModels.has_rig(sp_id):
		_fit(cam, vp.get_node("Model") as Node3D)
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


## 받은 모형(뼈대에 묶은 여섯)은 뿔과 다리가 키와 길이로 어림한 틀을 넘기도 함. 넘칠 때만 가운데로 옮기고 물러나 몸 전체를 담음
const EDGE := 0.9


static func _fit(cam: Camera3D, inst: Node3D) -> void:
	var pts := PackedVector3Array()
	for n in inst.find_children("*", "MeshInstance3D", true, false):
		var m := n as MeshInstance3D
		var t := m.transform
		var up := m.get_parent() as Node3D
		while up != null:
			t = up.transform * t
			up = up.get_parent() as Node3D if up != inst else null
		for k in m.mesh.get_surface_count():
			pts.append_array(t * (m.mesh.surface_get_arrays(k)[Mesh.ARRAY_VERTEX] as PackedVector3Array))
	if pts.is_empty():
		return
	var b := frame_box(cam, pts)
	if maxf(maxf(absf(b.position.x), absf(b.end.x)), maxf(absf(b.position.y), absf(b.end.y))) <= EDGE:
		return
	for i in 4:  # 가까운 데와 먼 데가 달리 움직이므로 몇 번 되풀이해 맞춤
		var d := -(cam.transform.affine_inverse() * (inst.transform.origin)).z
		var c := b.get_center() * d * tan(deg_to_rad(cam.fov * 0.5))
		cam.transform.origin += cam.transform.basis * Vector3(c.x, c.y, d * maxf(0.0, maxf(b.size.x, b.size.y) * 0.5 / EDGE - 1.0))
		b = frame_box(cam, pts)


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
