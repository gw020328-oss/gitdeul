extends RefCounted
## 찍기 도구의 렌더 설정 흉내(12월 7일 그래픽 올리기 5, 6). sets.json 의 gfx_rs 묶음이 "setup"으로 부름.
## 폰 전용 설정(soft_shadow_filter_quality.mobile)은 맥에서 찍으면 적용되지 않으므로, 맥에서 폰의 전과 뒤를 보려고 같은 값을 직접 넣음.
## 차례: 화면 틀과 구역은 zone_view.gd 그대로. 그 뒤 args.shadow_q(그림자 부드럽게 0~5), args.ssaa(0 끔, 1 FXAA, 2 SMAA)를 넣음
## 고도 전체에 걸리는 값이라 이 묶음은 따로 찍음(같이 찍는 다른 장면에 남지 않게, 다른 장면은 이 setup 을 쓰지 않음)

const ZONE_VIEW := "res://tools/shots/zone_view.gd"


func shot_setup(main: Node, scene: Dictionary) -> void:
	await (load(ZONE_VIEW) as GDScript).new().call("shot_setup", main, scene)
	var a: Dictionary = scene.get("args", {})
	if a.has("shadow_q"):
		RenderingServer.directional_soft_shadow_filter_set_quality(int(a["shadow_q"]) as RenderingServer.ShadowQuality)
	if a.has("ssaa"):
		main.get_viewport().screen_space_aa = int(a["ssaa"]) as Viewport.ScreenSpaceAA
