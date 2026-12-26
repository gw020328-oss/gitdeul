class_name ActorIntruderFish
extends RefCounted
## 냇가의 불청객 물고기(배스, 블루길)만의 모습(GD-46). 3인칭으로 걷는 폰 화면에서도 어디 있는지 보이게 함.
## 몸은 조금 크고(ActorCfg.INTRUDER_FISH) 물낯에 등이 닿을 만큼 올라와 있으며, 물보다 나중에 그려 물빛에 덜 묻히고, 물낯에 물살을 냄.
## 토종 물고기는 이 길을 지나지 않음. 그리기는 물고기마다 한 번(물살) 늚

const BODY := preload("res://actors/intruder_fish.gdshader")
const WAKE := preload("res://actors/fish_wake.gdshader")
const AFTER_WATER := 2  # 냇물(StreamWater.material)의 render_priority 는 1
const WAKE_LIFT := 0.012  # m. 물살을 물낯에서 띄우는 높이

var body: ShaderMaterial
var ripple: ShaderMaterial
var wake: MeshInstance3D
var go := 0.0


func _init(a: Actor) -> void:
	var c: Dictionary = ActorCfg.INTRUDER_FISH[a.sp]
	body = ShaderMaterial.new()
	body.shader = BODY
	body.render_priority = AFTER_WATER
	body.set_shader_parameter("bluegill", 1.0 if a.sp == "bluegill" else 0.0)
	body.set_shader_parameter("ends", c.ends)
	body.set_shader_parameter("girth", c.girth)
	for m: MeshInstance3D in a.model.find_children("*", "MeshInstance3D", true, false):
		m.material_override = body
	ripple = ShaderMaterial.new()
	ripple.shader = WAKE
	ripple.render_priority = AFTER_WATER + 1
	var q := PlaneMesh.new()
	q.size = Vector2.ONE * float(c.wake)
	wake = MeshInstance3D.new()
	wake.name = "Wake"
	wake.mesh = q
	wake.material_override = ripple
	wake.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	wake.top_level = true  # 몸이 기울어도 물낯에 납작하게
	a.add_child(wake)


static func fits(a: Actor) -> bool:
	return a.intruder and a.move == "swim" and ActorCfg.INTRUDER_FISH.has(a.sp)


## 몸을 놓은 뒤마다. 물살을 물낯에 맞추고 빠르기를 따라 세기를 바꿈
func place(a: Actor, dt: float) -> void:
	var wy := a.land.water_y
	go = move_toward(go, 1.0 if a.mode == "move" else 0.0, dt * 1.5)
	ripple.set_shader_parameter("go", go)
	ripple.set_shader_parameter("beat", a.clock + a.i * 0.7)
	body.set_shader_parameter("water_y", wy)
	# 네모의 앞(-z, UV 0)이 머리 쪽이고 몸은 앞에서 0.35 자리
	var back := Vector3(-sin(a.yaw), 0.0, -cos(a.yaw))
	var q := wake.mesh as PlaneMesh
	wake.transform = Transform3D(Basis(Vector3.UP, a.yaw + PI), Vector3(a.p.x, wy + WAKE_LIFT, a.p.y) + back * q.size.y * 0.15)


func dye(tint: Color, amount: float) -> void:
	body.set_shader_parameter("tint", tint)
	body.set_shader_parameter("amount", amount)
