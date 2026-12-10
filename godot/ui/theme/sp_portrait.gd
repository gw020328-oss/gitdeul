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
