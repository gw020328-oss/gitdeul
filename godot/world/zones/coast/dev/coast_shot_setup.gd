extends RefCounted
## 찍기 도구(tools/shots/)의 바닷가 장면(바닷가 세션). sets.json의 coast_* 줄이 부름.
## args.tide: "low"(썰물 끝), "high"(밀물 끝), "mid". 물높이를 붙박고 물과 땅 셰이더에 바로 씀. 없으면 Tide.level_now()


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
		zone.fixed_level = {"low": Tide.MEAN - Tide.AMP, "high": Tide.MEAN + Tide.AMP, "mid": Tide.MEAN}[tide]
	zone.process(world, world.zone_extra, 0.0)
