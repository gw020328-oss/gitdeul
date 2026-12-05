extends TestCase
## 구역마다 갈아 끼우는 땅(G2): 구역 폴더가 비면 들녘으로 물러남, Bus.zone 으로 땅이 다시 섬, 구역 몫이 끼어드는 자리.

const U := Terrain.U


## 판 꼭짓점을 낮추고, 땅의 기본 물을 대신하고, 덧붙임을 붙이는 시험용 구역
class HookZone extends FieldZone:
	var extra_built := 0
	var times := 0
	var changed := PackedStringArray()

	func has_board_hook() -> bool:
		return true

	func board_vertex(_t: Terrain, _x: float, _z: float, v: Dictionary) -> void:
		v["h"] = float(v["h"]) - 0.2

	func replaces_water() -> bool:
		return true

	func water_level(t: Terrain) -> float:
		return t.wl + 0.1

	func walk_pace(_t: Terrain, x: float, _z: float) -> float:
		return 0.0 if x > 0.0 else 1.0

	func build_extra(_world: Node3D, parent: Node3D) -> void:
		extra_built += 1
		var n := Node3D.new()
		n.name = "Brook"
		parent.add_child(n)

	func time_changed(_world: Node3D, _parent: Node3D, _t: float) -> void:
		times += 1

	func cells_changed(_world: Node3D, _parent: Node3D, keys: PackedStringArray) -> void:
		changed.append_array(keys)


func _world(zid: String = "field") -> Node:
	var w = (load("res://world/world.tscn") as PackedScene).instantiate()
	w.follow_clock = false
	w.zone_id = zid
	return add_node(w)


func test_구역_폴더가_비면_들녘으로() -> bool:
	var z := WorldZone.load_zone("field")
	ok(z is FieldZone, "들녘은 FieldZone")
	eq(z.fallback_from, "", "들녘은 물러난 것이 아님")
	var n := WorldZone.load_zone("없는구역")
	ok(n is FieldZone, "폴더가 없으면 들녘으로 물러남")
	eq(n.fallback_from, "없는구역", "물러난 것을 적어 둠")
	eq(n.id, "없는구역", "구역 id 는 물은 것 그대로")
	return true


func test_구역이_바뀌면_땅이_다시_섬() -> bool:
	var w = _world("field")
	await frames(1)
	var t_old: Terrain = w.terrain
	var built := []
	var on_built := func(zid: String) -> void: built.append(zid)
	Bus.built.connect(on_built)
	# 다른 구역으로(이 가지에는 forest 폴더가 없을 수 있으니 물러나도 서야 함)
	Bus.zone.emit("forest")
	Bus.built.disconnect(on_built)
	eq(w.zone_id, "forest", "구역이 바뀜")
	ok(w.terrain != t_old, "땅을 새로 지음")
	ok(not is_instance_valid(t_old), "앞 구역의 땅은 지워짐")
	eq(built, ["forest"], "다 지으면 Bus.built")
	var start: Dictionary = TileLooks.start_tiles(w.content(), "forest")
	eq(w.terrain.tiles.size(), start.size(), "숲의 처음 땅으로")
	eq(w.tile_at(0, 0), str(start["0,0"]), "칸 묻기가 숲의 칸")
	ok(w.terrain.n > 1000, "땅 그물이 섬")
	# 다시 들녘으로, 판 전체를 다시 짓는 알림으로
	Bus.land.emit("field", PackedStringArray(), true)
	eq(w.zone_id, "field", "판 전체 알림으로 구역이 돌아옴")
	# 같은 구역을 다시 알리면 짓지 않음
	var t_now: Terrain = w.terrain
	Bus.zone.emit("field")
	ok(w.terrain == t_now, "같은 구역이면 다시 짓지 않음")
	# 다른 구역의 칸 몇 개는 건너뜀
	Bus.land.emit("coast", PackedStringArray(["0,0"]), false)
	eq(w.zone_id, "field", "보이지 않는 구역의 칸은 건너뜀")
	return true


func test_구역_몫이_끼어드는_자리() -> bool:
	var w = _world("field")
	await frames(1)
	var base_h: float = w.height_at(0, 0)
	var hz := HookZone.new()
	hz.id = "field"
	w.build("field", hz)
	near(w.height_at(0, 0), base_h - 0.2 * U, 0.05, "판 꼭짓점 다듬기")
	ok(w.terrain.board_water == null and w.terrain.ring_water == null, "구역의 물이 땅의 기본 물을 대신함")
	eq(hz.extra_built, 1, "덧붙임을 한 번 붙임")
	ok(w.zone_extra.get_node_or_null("Brook") != null, "덧붙임은 ZoneExtra 아래")
	near(w.water_level(), (w.terrain.wl + 0.1) * U, 1e-5, "때에 따라 바뀌는 물 높이")
	var wa: Dictionary = w.water_at(-1.0, 0.0)
	ok(wa.has("depth") and wa.has("color") and wa.has("bed"), "물의 깊이와 물빛을 물음")
	eq(w.field_pace(1.0, 0.0), 0.0, "구역이 걷기를 막음")
	var tn := hz.times
	w.set_time(0.5)
	ok(hz.times > tn, "때가 바뀌면 구역에 알림")
	w.update_cells(PackedStringArray(["0,0"]), {"0,0": "grass"})
	ok("0,0" in hz.changed, "칸이 바뀌면 구역에 알림")
	# 들녘으로 다시 지으면 덧붙임이 지워짐
	w.build("field")
	ok(w.zone_extra.get_node_or_null("Brook") == null, "구역이 바뀌면 덧붙임이 지워짐")
	ok(w.terrain.ring_water != null, "들녘은 땅의 기본 물(얼음)")
	return true


## 코드로 지은 그물과 보이는 거리의 시작과 끝, 조각 크기를 주는 구역
class PropZone extends FieldZone:
	func props() -> Dictionary:
		var p := super.props()
		var bm := BoxMesh.new()
		p["test_tree_near"] = {"mesh": bm, "vis": "big", "shadow": false, "end": 30.0, "chunk": 24.0}
		p["test_tree_far"] = {"mesh": bm, "vis": "big", "shadow": false, "begin": 30.0}
		return p

	func far(s: Scatter, bag: Dictionary) -> void:
		s.bag_put(bag, "test_tree_near", 1.0, 0.0, 1.0, 0.0, Vector3.ONE)
		s.bag_put(bag, "test_tree_far", 1.0, 0.0, 1.0, 0.0, Vector3.ONE)
		s.bag_put(bag, "test_tree_far", 20.0, 0.0, 1.0, 0.0, Vector3.ONE, Color(1, 1, 1), Vector2.ZERO, 48.0)


func test_흩뿌림의_물건과_거리와_조각() -> bool:
	var w = _world("field")
	await frames(1)
	w.build("field", PropZone.new())
	var near: MultiMeshInstance3D = null
	var far_n := 0
	for c in w.scatter.far_root.get_children():
		if c.name.begins_with("test_tree_near"):
			near = c
		if c.name.begins_with("test_tree_far"):
			far_n += 1
			eq(c.visibility_range_begin, 30.0, "먼 나무는 30m 안에서 끔")
	ok(near != null, "코드로 지은 그물을 흩뿌림")
	eq(near.visibility_range_end, 30.0, "가까운 나무는 30m 밖에서 끔")
	ok(near.multimesh.mesh is BoxMesh, "glb 대신 준 그물")
	eq(str(near.name), "test_tree_near_0_0", "물건의 조각 크기 24m")
	eq(far_n, 2, "bag_put 의 조각 크기 인자(48m, x 54m)로 다른 조각")
	return true
