class_name Quality
extends RefCounted
## 그림 품질 단계(설계 7장). PC는 높게, 폰은 낮게 가름. 렌더러는 단계와 상관없이 하나임(godot/README.md의 렌더러).
## 고르는 법: 설정 graphics/quality. "auto"면 폰에서 phone_mid, 그 밖에는 pc_mid.
## 처음 켤 때 몇 초 재서 한 단계 낮출지 묻는 일과 설정 창은 G7, G11이 함.
##
## 단계가 정하는 값 가운데 여기서 바로 쓰는 것: 3D 배율, 그림자 크기, 안티에일리어싱, 초당 장면 수(apply).
## 나머지는 그리는 쪽이 읽어 씀: shadows(해의 그림자를 켤지, G2), scatter(흩뿌림 밀도, G2), far(먼 것을 끄는 거리 m, G2).
## 숫자는 설계 7장의 표이고, far의 미터 값은 G0의 어림임. G2와 G9가 실제로 재 보고 고침.

const PHONE_LOW := "phone_low"
const PHONE_MID := "phone_mid"
const PC_LOW := "pc_low"
const PC_MID := "pc_mid"
const PC_HIGH := "pc_high"

const TIERS := {
	PHONE_LOW: {"shadows": false, "shadow_size": 1024, "shadow_splits": 1, "scale_3d": 0.67, "msaa": 0, "scatter": 0.3, "far": 60.0, "fps": 30},
	PHONE_MID: {"shadows": true, "shadow_size": 2048, "shadow_splits": 2, "scale_3d": 0.75, "msaa": 0, "scatter": 0.6, "far": 120.0, "fps": 30},
	PC_LOW: {"shadows": true, "shadow_size": 2048, "shadow_splits": 1, "scale_3d": 1.0, "msaa": 0, "scatter": 0.6, "far": 120.0, "fps": 60},
	PC_MID: {"shadows": true, "shadow_size": 2048, "shadow_splits": 2, "scale_3d": 1.0, "msaa": 0, "scatter": 1.0, "far": 200.0, "fps": 60},
	PC_HIGH: {"shadows": true, "shadow_size": 4096, "shadow_splits": 2, "scale_3d": 1.0, "msaa": 4, "scatter": 1.0, "far": 300.0, "fps": 60},
}


## 설정 값("auto" 또는 단계 이름)을 단계 이름으로. 모르는 이름이면 auto로 봄
static func resolve(name: String, mobile: bool = OS.has_feature("mobile")) -> String:
	if TIERS.has(name):
		return name
	return PHONE_MID if mobile else PC_MID


static func values(tier: String) -> Dictionary:
	return TIERS[resolve(tier)]


## 단계를 창(viewport)에 씀. fps_cap이 거짓이면 초당 장면 수는 건드리지 않음(개발 중에 재는 일을 막지 않게)
static func apply(tier: String, vp: Viewport, fps_cap: bool) -> void:
	var v := values(tier)
	vp.scaling_3d_scale = v["scale_3d"]
	vp.msaa_3d = {0: Viewport.MSAA_DISABLED, 2: Viewport.MSAA_2X, 4: Viewport.MSAA_4X}[v["msaa"]]
	RenderingServer.directional_shadow_atlas_set_size(v["shadow_size"], true)
	if fps_cap:
		Engine.max_fps = v["fps"]
