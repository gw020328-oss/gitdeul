extends TestCase
## 숲의 흔적: 들름(발자국 둘, 나무의 이웃은 떨어진 잎), 머묾(다져진 자리), 깃듦(종마다의 표식, 확인 안 된 종은 공통 꼴).
## 숲의 이웃은 숨어 있으니 보이는 때가 아니어도 와 있으면 흔적이 남음.


func _world() -> WorldRoot:
	Game.new_game("", "")
	var z := ForestZone.new()
	z.id = "forest"
	var w: WorldRoot = load("res://world/world.tscn").instantiate()
	w.follow_clock = false
	w.zone_id = "forest"
	add_node(w)
	w.build("forest", z)
	return w


func _put(sp: String, stage: int, cell: String) -> void:
	Game.state.met[sp] = true
	Game.state.comfort[sp] = [0, 0, float(Cfg.d().comfort.stay), float(Cfg.d().comfort.settle) + 1.0][stage]
	Game.state.z.forest.here[sp] = {"cell": cell}


func _done() -> void:
	Game.state.zone = "field"
	Game.new_game("", "")


func test_단계와_갈래() -> bool:
	eq(ForestTraces.kind_of("roedeer", 1), "pass", "들름")
	eq(ForestTraces.kind_of("roedeer", 2), "stay", "머묾")
	eq(ForestTraces.kind_of("roedeer", 3), "common", "습성 글이 없는 노루는 공통 꼴")
	var own := {"goral": "latrine", "flyingsquirrel": "drey", "scopsowl": "nestbox", "hawkowl": "nestbox", "badger": "sett", "chipmunk": "hole", "redsquirrel": "cache", "hare": "browse"}
	for sp in own:
		eq(ForestTraces.kind_of(sp, 3), own[sp], "%s 깃듦" % sp)
		# 종마다의 표식은 도감의 확인된 이야기에 근거가 있어야 함
		var story: Dictionary = Game.content.sp[sp].get("story", {})
		ok(Num.truthy(story.get("checked")) and (story.get("sources", []) as Array).size() > 0, "%s 이야기가 확인되고 출처가 있음" % sp)
	return true


func test_와_있으면_보이지_않아도_흔적이_남음() -> bool:
	var w := _world()
	var tr: ForestTraces = w.zone.traces
	ok(tr != null and tr.get_parent() != null, "흔적이 구역에 붙음")
	Game.state.z.forest.here = {}
	tr.refresh()
	eq(tr.marks.size(), 0, "아무도 없으면 흔적 없음")
	_put("badger", 1, "1,0")
	Game.state.clock = Game.sim.phase_start("day") + 1.0  # 오소리는 밤에만 나옴
	Game.sim.reset_phase()
	ok(not Game.sim.visible("forest", "badger"), "낮에는 오소리가 안 보임")
	tr.refresh()
	ok(tr.marks.has("badger"), "그래도 흔적은 남음")
	eq(String(tr.marks.badger.node.get_meta("kind")), "pass", "들름: 스친 기척")
	_put("badger", 3, "1,0")
	tr.refresh()
	eq(String(tr.marks.badger.node.get_meta("kind")), "sett", "깃들면 굴")
	Game.state.z.forest.here.erase("badger")
	tr.refresh()
	ok(not tr.marks.has("badger"), "떠나면 흔적도 걷힘")
	_done()
	return true


func test_표식마다_그리기_한_번이고_자리가_맞음() -> bool:
	var w := _world()
	var tr: ForestTraces = w.zone.traces
	var cells := {"goral": "-2,1", "flyingsquirrel": "0,1", "scopsowl": "1,1", "badger": "1,0", "chipmunk": "-1,0", "redsquirrel": "0,-1", "hare": "2,-1", "roedeer": "-1,-1"}
	for sp in cells:
		for st in [1, 2, 3]:
			var n := tr.build(sp, st, cells[sp])
			add_node(n)
			eq(n.get_child_count(), 1, "%s %d: 그물 하나" % [sp, st])
			var mi := n.get_child(0) as MeshInstance3D
			eq(mi.mesh.get_surface_count(), 1, "%s %d: 면 하나(그리기 한 번)" % [sp, st])
			var tris := ForestProps.triangles(mi.mesh)
			ok(tris > 0 and tris < 1500, "%s %d: 세모 %d" % [sp, st, tris])
			var at: Vector2 = n.get_meta("at")
			near(n.position.y, w.height_at(at.x, at.y), 0.01, "%s %d: 땅 위" % [sp, st])
	# 나무의 이웃의 깃듦은 가지 높이에 걸림(판의 나무는 작아 가지가 낮음)
	for sp in ["flyingsquirrel", "scopsowl"]:
		var ts = tr.tree_spot(sp, cells[sp])
		ok(ts != null, "%s 곁에 앉을 자리" % sp)
		var n := tr.build(sp, 3, cells[sp])
		add_node(n)
		var top := n.position.y + (n.get_child(0) as MeshInstance3D).get_aabb().end.y
		ok(top > (ts[0] as Vector3).y - 0.1 and top > n.position.y + 0.5, "%s 표식이 가지 높이에 걸림(꼭대기 %.2f, 가지 %.2f)" % [sp, top, (ts[0] as Vector3).y])
	_done()
	return true
