class_name Snowfall
extends MultiMeshInstance3D
## 들녘의 눈발(웹 판 buildSnow). 송이 자리는 world/snow.gdshader 가 셈. 여기는 송이 수만큼 씨앗을 넣어 둠.
## 송이 수는 품질 단계마다(웹 판 config.js 의 낮음 250, 보통 600, 높음 950). 송이 빛깔은 하루 빛(구름의 밝은 쪽)을 따라 밤에는 어둡게

const COUNT := {"phone_low": 250, "phone_mid": 600, "pc_low": 600, "pc_mid": 950, "pc_high": 950}
const SNOW_SHADER := preload("res://world/snow.gdshader")

var mat: ShaderMaterial


func setup(tier: String) -> void:
	name = "Snowfall"
	top_level = true
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# 송이는 늘 카메라 둘레에 있으므로 잘려 나가지 않게 상자를 크게
	custom_aabb = AABB(Vector3(-5000, -5000, -5000), Vector3(10000, 10000, 10000))
	var q := QuadMesh.new()
	q.size = Vector2(1, 1)
	mat = ShaderMaterial.new()
	mat.shader = SNOW_SHADER
	q.material = mat
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = q
	var n: int = COUNT.get(tier, 600)
	mm.instance_count = n
	var rng := RandomNumberGenerator.new()
	rng.seed = 321
	for i in n:
		mm.set_instance_transform(i, Transform3D(Basis(), Vector3(rng.randf(), rng.randf(), rng.randf())))
	multimesh = mm


## 하루 빛에 맞춤: 송이 빛깔은 구름의 밝은 쪽 빛(cl), 밤에는 조금 더 옅게
func set_light(k: Dictionary) -> void:
	mat.set_shader_parameter("tint", (k["cl"] as Color))
	mat.set_shader_parameter("amount", lerpf(0.85, 0.55, float(k["stars"])))
