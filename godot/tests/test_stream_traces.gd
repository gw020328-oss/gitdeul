extends TestCase
## 봄 냇가의 물속 흔적: 들름(파문, 지나가는 그림자), 머묾(무리), 깃듦(남는 표식. 어름치 산란탑, 피라미 혼인색, 그 밖은 공통)


func _traces() -> StreamTraces:
	Game.new_game("", "")
	var l := StreamLand.new()
	var t := StreamTraces.new()
	t.setup(l, null)
	add_node(t)
	return t


func _settle(sp: String, cell: String) -> void:
	Game.state.comfort[sp] = float(Cfg.d().comfort.settle) + 1.0
	Game.state.met[sp] = true
	Game.state.z.stream.here[sp] = {"cell": cell}


func test_단계마다_흔적() -> bool:
	var t := _traces()
	var at := t.spot("ayu", "-1,0")
	var b := t.land.brook.at(at.x, at.y)
	ok(b.ad < b.hw, "흔적 자리는 물줄기 안")
	var n1 := t._build("ayu", 1, at)
	ok(n1.has_node("Ripple0") and n1.has_node("Pass"), "들름: 파문과 지나가는 그림자")
	var n2 := t._build("ayu", 2, at)
	eq(n2.get_children().filter(func(c): return c.name.begins_with("School")).size(), 5, "머묾: 그림자 무리 다섯")
	var n3 := t._build("eoreumchi", 3, at)
	ok(n3.has_node("Tower"), "어름치 깃듦: 산란탑")
	ok(n3.get_node("Tower").get_child_count() > 20, "산란탑은 잔자갈 여럿")
	var n4 := t._build("ayu", 3, at)
	eq(String(n4.get_meta("kind")), "common", "확인 안 된 종은 공통 꼴")
	ok(n4.has_node("Patch"), "공통 깃듦: 남는 바닥 자리")
	var n5 := t._build("pirami", 3, at)
	eq(String(n5.get_meta("kind")), "nuptial", "피라미 깃듦: 혼인색")
	for n in [n1, n2, n3, n4, n5]:
		n.free()
	return true


func test_와_있는_이웃만() -> bool:
	var t := _traces()
	Game.state.z.stream.here = {}
	t.refresh()
	eq(t.marks.size(), 0, "아무도 없으면 흔적 없음")
	_settle("eoreumchi", "-1,0")
	var w := t.wanted()
	ok(w.has("eoreumchi"), "깃든 어름치는 늘 흔적")
	if w.has("eoreumchi"):
		eq(int(w.eoreumchi.stage), Game.sim.stage("eoreumchi"), "단계는 규칙의 단계 그대로")
	t.refresh()
	ok(t.marks.has("eoreumchi"), "흔적 노드가 섬")
	Game.state.z.stream.here.erase("eoreumchi")
	t.refresh()
	ok(not t.marks.has("eoreumchi"), "떠나면 흔적도 걷힘")
	return true
