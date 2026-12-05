extends RefCounted
## 찍기 도구(tools/shots/)의 바닷가 장면(바닷가 세션). sets.json의 coast_* 줄이 부름.
## args.tide: "low"(썰물 끝), "high"(밀물 끝), "mid". 물높이를 붙박고 물과 땅 셰이더에 바로 씀. 없으면 Tide.level_now()
## args.tide_scale: 물때 폭의 곱(기본 1). 2면 폭이 두 배(찍어 견주기용. 설정은 안 바뀜)
## args.no_clouds: 참이면 하늘의 구름을 끔(하늘 줄기의 원인 가리기용)


func shot_setup(main: Node, scene: Dictionary) -> void:
	var world: Node = main.get_node("World")
	if not bool(scene.get("args", {}).get("ui", false)):
		var ui: Node = main.get_node_or_null("UI")
		if ui != null and "visible" in ui:
			ui.set("visible", false)  # 땅만 보려고 화면 틀을 숨김(args.ui가 참이면 둠)
	var zone: Variant = world.zone
	if not (zone is CoastZone):
		return
	var tide: String = str(scene.get("args", {}).get("tide", ""))
	if tide != "":
		var amp: float = Tide.AMP * float(scene.get("args", {}).get("tide_scale", 1.0))
		zone.fixed_level = {"low": Tide.MEAN - amp, "high": Tide.MEAN + amp, "mid": Tide.MEAN}[tide]
	zone.process(world, world.zone_extra, 0.0)
	if bool(scene.get("args", {}).get("no_clouds", false)) and world.get("sky_mat") != null:
		world.sky_mat.set_shader_parameter("cloud_amt", 0.0)
