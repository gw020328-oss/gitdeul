extends TestCase
## 장면을 차리는 길(ShotKit.build)을 화면 없이 봄. 창 크기와 그림 찍기는 창이 있어야 하므로 여기서는 안 봄
## (그것은 tools/shots/run.py --repeat=3 으로 확인함, tools/README.md).
## 이 파일 자체가 "장면 차림 스크립트" 흉내를 냄(아래 shot_setup).

var setup_calls := 0
var setup_scene := {}


## sets.json의 "setup": "res://어디/shots.gd"가 부르는 꼴. 이 파일이 그 흉내를 냄
func shot_setup(main: Node, scene: Dictionary) -> void:
	setup_calls += 1
	setup_scene = scene
	var n := Node3D.new()
	n.name = "Probe"
	main.add_child(n)
	await main.get_tree().process_frame


func _scene(over: Dictionary) -> Dictionary:
	var s := {"set": "t", "setup": "empty", "mode": "tend", "time": "day", "tier": "pc_mid", "size": "pc", "frames": 2}
	s.merge(over, true)
	return s


func _cat() -> Dictionary:
	return ShotKit.load_catalog()["catalog"]


func _game() -> Node:
	return tree.root.get_node("Game")


func test_빈_판을_차리고_치움() -> bool:
	var old: Variant = ShotKit.use_temp_settings(tree)
	var before := tree.root.get_child_count()
	var built := await ShotKit.build(tree, _cat(), _scene({}))
	ok(is_instance_valid(built["main"]), "메인 장면이 섬")
	ok(built["main"].get_node_or_null("World/Board") != null, "빈 판(G0)이 있음")
	eq(_game().mode, "tend", "화면 tend")
	eq(_game().quality_tier(), "pc_mid", "품질 단계가 설정에 들어감")
	eq(Array(built["notes"]), [], "낮 + 빈 판에는 건너뛴 것이 없음")
	ShotKit.release(tree, built)
	ShotKit.restore_settings(tree, old)
	eq(tree.root.get_child_count(), before, "치운 뒤 나무가 처음과 같음")
	ok(not FileAccess.file_exists(ShotKit.TEMP_SETTINGS), "임시 설정 파일을 지움")
	return true


func test_화면과_때와_카메라() -> bool:
	var old: Variant = ShotKit.use_temp_settings(tree)
	var built := await ShotKit.build(tree, _cat(), _scene({
		"mode": "walk", "time": "night", "tier": "phone_low", "size": "phone",
		"camera": {"from": [1, 2, 3], "at": [0, 0, 0], "fov": 55}}))
	var main: Node = built["main"]
	eq(_game().mode, "walk", "화면 walk")
	eq(_game().quality_tier(), "phone_low", "품질 단계 phone_low")
	var cam: Camera3D = built["cam"]
	ok(cam != null and cam.current, "카메라를 덮어씀")
	near(cam.fov, 55.0, 1e-6, "fov")
	near(cam.global_position.distance_to(Vector3(1, 2, 3)), 0.0, 1e-4, "카메라 자리")
	var sun: DirectionalLight3D = main.get_node("World/Sun")
	ok(sun.light_energy < 0.5, "밤에는 해 빛이 줄어듦(World.set_clock이 서기 전의 흉내)")
	ok("\n".join(built["notes"]).contains("World.set_clock이 없어"), "흉내 냈다고 알림")
	ShotKit.release(tree, built)
	# 다른 장면에 흉내 낸 하늘이 남지 않아야 함(장면 자원을 복사해서 고침)
	var again := await ShotKit.build(tree, _cat(), _scene({}))
	var env: Environment = (again["main"].get_node("World/Env") as WorldEnvironment).environment
	ok(env.background_color.is_equal_approx(Color(0.945, 0.847, 0.753, 1)), "낮 장면의 하늘이 밤 흉내에 물들지 않음")
	ShotKit.release(tree, again)
	ShotKit.restore_settings(tree, old)
	return true


func test_붙이는_자리가_없으면_알림() -> bool:
	var old: Variant = ShotKit.use_temp_settings(tree)
	var built := await ShotKit.build(tree, _cat(), _scene({"zone": "field", "screen": "dex"}))
	var text := "\n".join(built["notes"])
	ok(text.contains("World.set_zone이 없어"), "구역 자리가 없음")
	ok(text.contains("UI.show_screen이 없어"), "화면 창 자리가 없음")
	ShotKit.release(tree, built)
	ShotKit.restore_settings(tree, old)
	return true


func test_장면_차림_스크립트를_부름() -> bool:
	var old: Variant = ShotKit.use_temp_settings(tree)
	var scene := _scene({"setup": "res://tests/test_tools_scene.gd", "zone": "field"})
	# 이 파일의 새 사본이 불리므로 부른 흔적은 메인 장면에 남은 노드로 봄
	var built := await ShotKit.build(tree, _cat(), scene)
	ok(built["main"].get_node_or_null("Probe") != null, "shot_setup이 메인 장면에 노드를 더함")
	eq(Array(built["notes"]).filter(func(n): return str(n).contains("장면 차림")).size(), 0, "스크립트를 찾았음")
	ShotKit.release(tree, built)
	var bad := await ShotKit.build(tree, _cat(), _scene({"setup": "res://tests/test_tools_catalog.gd"}))
	ok("\n".join(bad["notes"]).contains("shot_setup이 없음"), "shot_setup이 없으면 알림")
	ShotKit.release(tree, bad)
	ShotKit.restore_settings(tree, old)
	return true


func test_시험_물건을_놓음() -> bool:
	var old: Variant = ShotKit.use_temp_settings(tree)
	var built := await ShotKit.build(tree, _cat(), _scene({"setup": "props"}))
	var holder: Node = built["main"].get_node_or_null("World/ShotProps")
	ok(holder != null, "물건 자리")
	eq(holder.get_child_count() if holder else 0, 3, "관목, 농가 집, 풀 셋")
	ShotKit.release(tree, built)
	ShotKit.restore_settings(tree, old)
	return true
