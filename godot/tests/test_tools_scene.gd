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


func test_들녘을_차리고_치움() -> bool:
	var old: Variant = ShotKit.use_temp_settings(tree)
	var before := tree.root.get_child_count()
	var built := await ShotKit.build(tree, _cat(), _scene({}))
	var world: Node = built["main"].get_node_or_null("World")
	ok(world != null and world.has_method("set_time"), "G2의 World가 섬")
	ok(world != null and not world.get("follow_clock"), "도구가 시계 따라가기를 끔")
	eq(_game().mode, "tend", "화면 tend")
	eq(_game().quality_tier(), "pc_mid", "품질 단계가 설정에 들어감")
	eq(Array(built["notes"]), [], "낮의 들녘에는 건너뛴 것이 없음")
	ShotKit.release(tree, built)
	ShotKit.restore_settings(tree, old)
	eq(tree.root.get_child_count(), before, "치운 뒤 나무가 처음과 같음")
	ok(not FileAccess.file_exists(ShotKit.TEMP_SETTINGS), "임시 설정 파일을 지움")
	return true


func test_화면과_때와_카메라() -> bool:
	var old: Variant = ShotKit.use_temp_settings(tree)
	var mode_before: String = _game().mode
	var built := await ShotKit.build(tree, _cat(), _scene({
		"mode": "walk", "time": "night", "tier": "phone_low", "size": "phone",
		"camera": {"from": [1, 2, 3], "at": [0, 0, 0], "fov": 55}}))
	var world: Node = built["main"].get_node("World")
	eq(_game().mode, "walk", "화면 walk")
	eq(_game().quality_tier(), "phone_low", "품질 단계 phone_low")
	var cam: Camera3D = built["cam"]
	ok(cam != null and cam.current, "카메라를 덮어씀")
	near(cam.fov, 55.0, 1e-6, "fov")
	near(cam.global_position.distance_to(Vector3(1, 2, 3)), 0.0, 1e-4, "카메라 자리")
	near(world.get("time_of_day"), 0.9, 1e-6, "밤: World.set_time이 불림")
	var night_energy: float = (world.get_node("Sun") as DirectionalLight3D).light_energy
	eq(Array(built["notes"]), [], "건너뛴 것 없음")
	ShotKit.release(tree, built)
	eq(_game().mode, mode_before, "화면을 처음대로 되돌림")
	# 다른 장면에 앞 장면의 때가 남지 않아야 함
	var again := await ShotKit.build(tree, _cat(), _scene({}))
	var w2: Node = again["main"].get_node("World")
	near(w2.get("time_of_day"), 0.36, 1e-6, "낮 장면의 때가 밤에 물들지 않음")
	ok((w2.get_node("Sun") as DirectionalLight3D).light_energy > night_energy, "낮의 해가 밤보다 셈")
	ShotKit.release(tree, again)
	ShotKit.restore_settings(tree, old)
	return true


func test_붙이는_자리가_없으면_알림() -> bool:
	var old: Variant = ShotKit.use_temp_settings(tree)
	var built := await ShotKit.build(tree, _cat(), _scene({"screen": "dex"}))
	ok("\n".join(built["notes"]).contains("UI.show_screen이 없어"), "화면 창 자리가 없음")
	ShotKit.release(tree, built)
	ShotKit.restore_settings(tree, old)
	return true


func test_장면_차림_스크립트를_부름() -> bool:
	var old: Variant = ShotKit.use_temp_settings(tree)
	var built := await ShotKit.build(tree, _cat(), _scene({"setup": "res://tests/test_tools_scene.gd", "zone": "field"}))
	ok(built["main"].get_node_or_null("Probe") != null, "shot_setup이 메인 장면에 노드를 더함")
	eq(Array(built["notes"]).filter(func(n): return str(n).contains("장면 차림")).size(), 0, "스크립트를 찾았음")
	ShotKit.release(tree, built)
	var bad := await ShotKit.build(tree, _cat(), _scene({"setup": "res://tests/test_tools_catalog.gd"}))
	ok("\n".join(bad["notes"]).contains("shot_setup이 없음"), "shot_setup이 없으면 알림")
	ShotKit.release(tree, bad)
	ShotKit.restore_settings(tree, old)
	return true


## zone 키는 땅만이 아니라 게임 상태의 구역도 옮김(12월 6일 고침. 위 띠와 AI 판단 표가 게임 상태를 읽으므로)
func test_zone_키가_게임_상태의_구역도_옮김() -> bool:
	var old: Variant = ShotKit.use_temp_settings(tree)
	var game := _game()
	var release_before: Variant = game.release
	var built := await ShotKit.build(tree, _cat(), _scene({"zone": "stream"}))
	var world: Node = built["main"].get_node("World")
	eq(str(game.state.get("zone")), "stream", "게임 상태의 구역이 냇가")
	eq(str(world.get("zone_id")), "stream", "땅이 냇가")
	eq((built["main"].get_node("UI") as GameUi).zone_id(), "stream", "화면이 읽는 구역이 냇가")
	ok(game.release.has_zone("stream"), "설정이 이 구역을 가짐(찍는 동안만)")
	eq(Array(built["notes"]), [], "건너뛴 것 없음")
	ShotKit.release(tree, built)
	ok(game.release == release_before, "끝나면 설정을 되돌림")
	# zone이 없는 다음 장면은 들녘으로 돌아옴
	var again := await ShotKit.build(tree, _cat(), _scene({}))
	eq(str(game.state.get("zone")), "field", "zone이 없으면 들녘")
	eq(str(again["main"].get_node("World").get("zone_id")), "field", "땅도 들녘")
	ShotKit.release(tree, again)
	ShotKit.restore_settings(tree, old)
	return true


## 위 띠의 알림과 오늘의 소식 카드가 같은 상태에서 나옴(12월 7일 어긋남의 원인은 ui_shots.gd가 따로 띄운 알림이었음)
## 화면 틀이 카드를 다음 장면에 고치므로, 실제 시간에 기대지 않고 둘이 맞을 때까지 장면(프레임)을 세어 기다림
func test_구역_그림의_알림과_소식_카드가_같음() -> bool:
	var old: Variant = ShotKit.use_temp_settings(tree)
	var cat := _cat()
	for id in ["r_nb_stream_pc", "r_walk_forest_pc_day"]:
		var built := await ShotKit.build(tree, cat, (cat["scenes"][id] as Dictionary).duplicate(true))
		var ui: GameUi = built["main"].get_node("UI")
		var msg := ""
		var card := ""
		var same := false
		for i in 120:
			var msgs: Array = []
			for c in ui.toasts.get_children():
				if not c.is_queued_for_deletion() and str(c.get_meta("kind")) == "morning":
					msgs.append(str(c.get_meta("msg")))
			msg = msgs[0] if msgs.size() == 1 else ""
			var who: Label = ui.find_child("Who", true, false)
			card = who.text if who != null else ""
			if msg != "" and card != "":
				if card.ends_with(" 왔어요"):
					same = msg.ends_with(card.trim_suffix(" 왔어요") + " 새로 왔어요")
				else:
					same = msg.ends_with("아무도 오지 않았어요") and card == "아무도 오지 않았어요"
			if same:
				break
			await tree.process_frame
		ok(same, "%s: 카드 '%s'와 알림 '%s'가 같은 이웃" % [id, card, msg])
		ShotKit.release(tree, built)
	ShotKit.restore_settings(tree, old)
	return true


## 물에 뜨는 이웃(원앙)은 물이 있는 칸에 세워야 땅 밑에 묻히지 않음(12월 7일 냇가 그림에서 원앙이 안 보였던 까닭)
func test_냇가_원앙이_물_위에_섬() -> bool:
	var old: Variant = ShotKit.use_temp_settings(tree)
	var cat := _cat()
	var built := await ShotKit.build(tree, cat, (cat["scenes"]["r_nb_stream_pc"] as Dictionary).duplicate(true))
	var root: ActorsRoot = built["main"].get_node("Actors")
	var list: Array = root.of_species("mandarin")
	ok(list.size() > 0, "원앙이 섬")
	if list.size() > 0:
		var a: Actor = list[0]
		ok(a.land.is_water(a.p.x, a.p.y), "원앙이 물이 있는 자리에 섬")
	ShotKit.release(tree, built)
	ShotKit.restore_settings(tree, old)
	return true
