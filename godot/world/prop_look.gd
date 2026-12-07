class_name PropLook
extends RefCounted
## 흩뿌린 물건의 재질(world/prop.gdshader)을 만듦. 12월 7일 그래픽 올리기(GD-46).
## glb 의 재질은 모두 흰 바탕에 정점 빛깔이라 셰이더 하나로 바꿀 수 있음. 빛을 받는 방식은 예전(무광, 감싸는 빛, 반짝임 없음)과 같음.
## SWAY: 이름 -> [꼭대기 폭(m), 휨, 빠르기, 끝 밝게]. 없는 물건은 움직이지 않음(돌, 집, 울타리, 볏단, 먼 나무)
## 밑동 그늘은 모든 물건에 줌(AO 세기와 닿는 높이)

const PROP_SHADER := preload("res://world/prop.gdshader")

const SWAY := {
	# 풀: 가볍게 자주
	"grass_tuft": [0.045, 1.6, 1.0, 0.18],
	"river_grass": [0.05, 1.6, 1.0, 0.18],
	"wildflower": [0.05, 1.6, 1.0, 0.12],
	"fern": [0.03, 1.6, 0.9, 0.12],
	"dune_grass": [0.06, 1.6, 1.1, 0.18],
	"saltwort": [0.02, 1.8, 0.9, 0.08],
	"glasswort": [0.015, 1.8, 0.9, 0.06],
	"sea_aster": [0.04, 1.6, 1.0, 0.12],
	"bank_sedge": [0.07, 1.8, 1.0, 0.15],
	# 갈대: 크게 천천히
	"reed_clump": [0.16, 2.2, 0.8, 0.12],
	"coast_reed": [0.16, 2.2, 0.8, 0.12],
	# 덤불
	"bush": [0.025, 2.0, 0.8, 0.0],
	"spring_bush": [0.03, 2.0, 0.8, 0.0],
	"forest_bush": [0.03, 2.0, 0.8, 0.0],
	# 나무: 잎 덩이만 느리게
	"willow": [0.14, 2.5, 0.55, 0.0],
	"cherry_tree": [0.06, 3.0, 0.5, 0.0],
	"oak_tree": [0.07, 3.0, 0.5, 0.0],
	"hornbeam_tree": [0.07, 3.0, 0.5, 0.0],
	"red_pine": [0.05, 3.0, 0.45, 0.0],
	"fir_tree": [0.05, 3.0, 0.45, 0.0],
	"black_pine": [0.05, 3.0, 0.45, 0.0],
	"snow_pine": [0.04, 3.0, 0.45, 0.0],
	"bare_tree": [0.05, 3.0, 0.5, 0.0],
	"dead_tree": [0.03, 3.0, 0.5, 0.0],
}

## 밑동 그늘(차례 4): 땅에 닿은 곳을 이만큼 어둡게(0~1)하고, 닿는 높이(m)까지 차츰 밝아짐. 풀처럼 낮은 것은 높이의 60%까지
const AO := 0.38
const AO_LEN := 0.32


## glb 의 재질 하나를 바꿈. nm 은 물건 이름, aabb 는 그물의 상자(높이로 휨과 그늘을 셈)
static func material(src: BaseMaterial3D, nm: String, aabb: AABB) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = PROP_SHADER
	m.set_shader_parameter("albedo", src.albedo_color)
	m.set_shader_parameter("vc_srgb", 1.0 if src.vertex_color_is_srgb else 0.0)
	m.set_shader_parameter("h0", aabb.position.y)
	m.set_shader_parameter("h1", aabb.size.y)
	# 여러 꼴(이름_b, _c, _d)은 첫째 꼴의 값을 씀
	var base := nm
	for suf in ["_b", "_c", "_d"]:
		if base.ends_with(suf):
			base = base.trim_suffix(suf)
	var s: Array = SWAY.get(nm, SWAY.get(base, [0.0, 2.0, 1.0, 0.0]))
	m.set_shader_parameter("sway", s[0])
	m.set_shader_parameter("bend_pow", s[1])
	m.set_shader_parameter("sway_speed", s[2])
	m.set_shader_parameter("tip", s[3])
	m.set_shader_parameter("ao", AO)
	m.set_shader_parameter("ao_len", minf(AO_LEN, aabb.size.y * 0.6))
	return m
