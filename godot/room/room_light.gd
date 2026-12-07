class_name RoomLight
extends RefCounted
## 방의 빛(G13). 바깥의 때(새벽, 낮, 해 질 녘, 밤)에 따라 창으로 드는 해, 방을 채우는 빛, 난로 불빛(깜빡임), 등불, 창밖 하늘을 바꿈.
## 웹 판 room.js 의 light()를 옮김. 숫자는 RoomCfg.KEYS. 웹 판의 세기 단위(three.js 물리 단위)를 고도로 옮기는 곱은 아래 K_*.
## 해의 그림자를 못 쓰는 품질 단계(phone_low)에서는 해를 끄고 방 안을 고르게 채움(해가 벽을 지나 방 전체를 비추는 것을 막음).

const K_SUN := 0.5
const K_FILL := 0.2
const K_HEMI := 0.62
const K_FIRE := 0.4
const K_LAMP := 0.5

var env: Environment
var sky_mat: ProceduralSkyMaterial
var sun: DirectionalLight3D
var fill: DirectionalLight3D
var fire: OmniLight3D
var bounce: OmniLight3D
var lamp: OmniLight3D
var refs: Dictionary = {}
var shadows := true
## 지금 값(시험이 읽음)
var now: Dictionary = {}


## 노드와 환경을 root 아래에 만듦. refs 는 RoomBuild 가 돌려 준 사전
func setup(root: Node3D, r: Dictionary, with_shadows: bool) -> void:
	refs = r
	shadows = with_shadows
	sky_mat = ProceduralSkyMaterial.new()
	sky_mat.sky_curve = 0.2
	sky_mat.ground_curve = 0.02
	sky_mat.sun_angle_max = 0.0
	sky_mat.use_debanding = true
	var sky := Sky.new()
	sky.sky_material = sky_mat
	sky.radiance_size = Sky.RADIANCE_SIZE_32
	env = Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_white = 2.6
	env.adjustment_enabled = true
	env.adjustment_saturation = 1.12
	sun = DirectionalLight3D.new()
	sun.name = "WindowSun"
	sun.light_specular = 0.0
	sun.shadow_enabled = shadows
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	sun.directional_shadow_max_distance = 14.0
	sun.shadow_bias = 0.03
	sun.shadow_normal_bias = 1.0
	sun.shadow_blur = 1.5
	root.add_child(sun)
	# 문 쪽 창으로 드는 고른 빛: 카메라 뒤에서 방 안쪽으로. 그림자 없음
	fill = DirectionalLight3D.new()
	fill.name = "DoorFill"
	fill.light_specular = 0.0
	fill.transform = Transform3D(Basis.looking_at(Vector3(0.12, -0.55, -1.0).normalized(), Vector3.UP), Vector3.ZERO)
	root.add_child(fill)
	fire = OmniLight3D.new()
	fire.name = "FireLight"
	fire.light_specular = 0.0
	fire.omni_range = 5.5
	fire.omni_attenuation = 1.3
	fire.shadow_enabled = shadows
	fire.shadow_bias = 0.04
	fire.light_color = Color(1.0, 0.62, 0.3)
	fire.position = refs.get("fire_at", Vector3(-0.7, 0.6, -0.4))
	root.add_child(fire)
	bounce = OmniLight3D.new()
	bounce.name = "FireBounce"
	bounce.light_specular = 0.0
	bounce.omni_range = 3.5
	bounce.omni_attenuation = 1.2
	bounce.light_color = Color(1.0, 0.5, 0.25)
	bounce.position = Vector3(-0.8, 1.5, -0.2)
	root.add_child(bounce)
	lamp = OmniLight3D.new()
	lamp.name = "LampLight"
	lamp.light_specular = 0.0
	lamp.omni_range = 3.2
	lamp.omni_attenuation = 1.2
	lamp.light_color = Color(1.0, 0.72, 0.4)
	lamp.position = refs.get("lamp_at", Vector3(0.35, 0.8, -1.1))
	root.add_child(lamp)


## 하루의 몫 t(0~1)에 맞춤. tm 은 깜빡임의 시계(초), dim 은 잠들 때 어두워짐(0~1)
func apply(t: float, tm: float, dim: float) -> void:
	var k := RoomCfg.light_at(t)
	now = k
	var sc := RoomCfg.col(k.sun)
	var el: float = k.el
	var sx: float = k.sx
	var d := Vector3(sx, sin(el), -cos(el)).normalized()
	sun.transform = Transform3D(Basis.looking_at(-d, Vector3.UP), Vector3.ZERO)
	sun.light_color = sc
	sun.light_energy = float(k.si) * K_SUN if shadows else 0.0
	env.ambient_light_color = RoomCfg.col(k.hc)
	env.ambient_light_energy = float(k.hemi) * K_HEMI * (1.0 if shadows else 1.9) + (0.0 if shadows else float(k.si) * 0.12)
	fill.light_color = RoomCfg.col(k.fc)
	fill.light_energy = float(k.fill) * K_FILL
	env.tonemap_exposure = float(k.ex) * (1.0 - 0.22 * dim)
	var sky: Array = k.sky
	var top := RoomCfg.col(sky[0])
	var hor := RoomCfg.col(sky[1])
	sky_mat.sky_top_color = top
	sky_mat.sky_horizon_color = hor
	var land := RoomCfg.col(k.land)
	sky_mat.ground_horizon_color = hor
	sky_mat.ground_bottom_color = land * 0.8
	# 창밖의 눈 들과 먼 산은 빛을 받지 않는 빛깔 덩이: 때의 빛깔을 곱함
	var snow_mat := refs.get("snow_mat") as StandardMaterial3D
	if snow_mat != null:
		snow_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		snow_mat.albedo_color = Color(0.86, 0.88, 0.93) * land
	var hill_mat := refs.get("hill_mat") as StandardMaterial3D
	if hill_mat != null:
		hill_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		hill_mat.albedo_color = land
	var star_mat := refs.get("star_mat") as StandardMaterial3D
	if star_mat != null:
		star_mat.albedo_color = Color(1, 0.98, 0.92, float(k.star))
	# 난로: 늘 타고 있음. 흔들리는 빛
	var fl := 1.0 + 0.1 * sin(tm * 9.1) + 0.07 * sin(tm * 15.7 + 1.0) + 0.05 * sin(tm * 23.3 + 2.0)
	fire.light_energy = float(k.fire) * K_FIRE * fl * (1.0 - 0.6 * dim)
	bounce.light_energy = fire.light_energy * 0.22
	var ember := refs.get("ember") as StandardMaterial3D
	if ember != null:
		ember.emission_energy_multiplier = (1.6 + 0.5 * sin(tm * 2.3) + 0.3 * sin(tm * 5.1)) * (1.0 - 0.5 * dim)
	var flames: Array = refs.get("flames", [])
	for i in flames.size():
		var f: MeshInstance3D = flames[i]
		var s := 1.0 + 0.14 * sin(tm * (6.0 + i * 1.7) + i) + 0.08 * sin(tm * (13.0 + i) + i * 2.0)
		f.scale = Vector3(float(f.get_meta("sx")) * (1.0 + 0.06 * sin(tm * 7.0 + i)), float(f.get_meta("sy")) * s * (1.0 - 0.7 * dim), f.scale.z)
		f.position.x = float(f.get_meta("px")) + 0.006 * sin(tm * 5.0 + i * 3.0)
		f.visible = dim < 0.95
	# 등불: 해 질 녘부터 켬
	var lq := float(k.lamp) * (1.0 - dim)
	lamp.light_energy = lq * K_LAMP * 3.0 * (1.0 + 0.03 * sin(tm * 11.0))
	var lg := refs.get("lamp_glass") as StandardMaterial3D
	if lg != null:
		lg.emission_energy_multiplier = lq * 1.6
