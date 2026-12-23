extends TestCase
## 저장(설계 9장): 웹 판에서 내보낸 저장을 그대로 읽고, 같은 상태로 이어 함. 파일 쓰기와 .bak.

const PATH := "user://test_core_save.json"
## 결산의 글은 고도 판만 쉬운 말로 바꿈(GD-46). 웹 판의 말로 되돌려 견줌
const Dump := preload("res://tools/golden/dump.gd")


func _setup() -> Dictionary:
	var c := Content.new()
	var st := Store.new(c, PATH)
	var rl := Rules.new(c, st, FieldModel.shared())
	var sim := Sim.new(c, st, rl)
	return {"c": c, "st": st, "sim": sim}


func _cleanup_files() -> void:
	for p in [PATH, PATH + ".bak", PATH + ".tmp"]:
		if FileAccess.file_exists(p):
			DirAccess.remove_absolute(p)


## tools/golden/ref_save.js의 각본과 한 줄씩 같음
func _scenario(o: Dictionary) -> Array:
	var st: Store = o.st
	var sim: Sim = o.sim
	sim.hash_suffix = "#3"
	st.reset()
	var S := st.S
	S.started = true
	S.tut.done = true
	S.keeper = "규원"
	S.park = "깃들 들녘"
	for z in o.c.zones:
		if S.z.has(z.id):
			S.z[z.id].open = z.id == "field"
	sim.start_day()
	var Z: Dictionary = S.z.field
	var days := []
	var A := func(key, tool): return sim.apply("field", key, tool)
	for d in range(1, 21):
		var res := []
		if Num.truthy(Z.guest) and Z.guest.state == "waiting":
			res.append(sim.answer_guest("field", d % 2 == 0))
		if Num.truthy(Z.intruder) and d % 3 == 0:
			res.append(sim.fix_intruder("field"))
		var nt: int = Z.trash.size()
		for i in nt:
			if i < Z.trash.size() and i % 2 == 0:
				sim.pick_trash("field", i)
		var nr: int = Z.traces.size()
		for i in nr:
			if i < Z.traces.size():
				sim.find_trace("field", i)
		for ph in Cfg.d().phases:
			S.clock = sim.phase_start(ph.id) + 1
			for id in Z.here.keys():
				if sim.can_record("field", id):
					var o2 := sim.record(id)
					res.append(o2)
					if o2.k == 3:
						res.append(sim.name_spot(id, "터" + str(d)))
				elif sim.visible("field", id):
					sim.watched(id)
		if d == 2:
			sim.ensure_here("field", "wfgoose")
		if d == 3:
			res.append_array([A.call("0,0", {"t": "tile", "id": "marsh"}), A.call("1,0", {"t": "tile", "id": "water"}), A.call("1,-1", {"t": "small"}), A.call("1,-1", {"t": "small"})])
		if d == 4:
			res.append_array([A.call("2,-1", {"t": "decor", "id": "wall"}), A.call("2,-1", {"t": "decor", "id": "wall"}), A.call("-1,1", {"t": "tile", "id": "path"}), A.call("3,-3", {"t": "tile", "id": "water"})])
		if d == 5:
			S.clock = 0
			sim.reset_phase()
			for i in 15:
				sim.tick(30)
			res.append_array([sim.phase().id, sim.can_sleep()])
		if d == 6:
			res.append_array([A.call("0,1", {"t": "item", "id": "watergate"}), A.call("2,0", {"t": "tile", "id": "water"}), A.call("-1,0", {"t": "tile", "id": "reedbed"}),
				A.call("0,1", {"t": "item", "id": "watergate"}), A.call("0,1", {"t": "item", "id": "watergate"}), A.call("0,1", {"t": "tile", "id": "grass"})])
		if d == 7:
			res.append_array([A.call("0,-1", {"t": "item", "id": "sign"}), A.call("2,1", {"t": "item", "id": "rest"})])
		if d == 9:
			res.append_array([sim.expand_cost("field"), sim.expand("field")])
		if d == 12 and float(S.money) > 20:
			res.append_array([A.call("0,2", {"t": "tile", "id": "water"}), A.call("-2,0", {"t": "tile", "id": "grass"})])
		if d == 14:
			res.append_array([A.call("2,-2", {"t": "tile", "id": "greenhouse"}), A.call("2,-2", {"t": "tile", "id": "paddy"})])
		res.append_array([sim.set_zone("field"), sim.guest_hit_preview("field")])
		res.append(sim.settlement())
		if sim.next_morning() == "yearEnd":
			res.append(sim.year_summary())
			sim.new_year()
		days.append(Dump.web_words(Num.js_json({"res": res, "S": st.S})).sha256_text())
	sim.hash_suffix = ""
	return days


func test_각본대로_20일() -> bool:
	var o := _setup()
	o.st.disabled = true
	var want: Dictionary = Num.parse_json(FileAccess.get_file_as_string("res://tests/fixtures/core/web_save_check.json"))
	var got := _scenario(o)
	var first := -1
	for i in want.days.size():
		if got[i] != want.days[i]:
			first = i + 1
			break
	eq(first, -1, "처음 다른 날(-1이면 20일 모두 같음)")
	eq(o.st.export_text(), FileAccess.get_file_as_string("res://tests/fixtures/core/web_save.json"), "20일 뒤 내보낸 글이 웹 판과 같음")
	return true


func test_웹_판_저장을_읽고_이어_함() -> bool:
	var o := _setup()
	var st: Store = o.st
	st.disabled = true
	var text := FileAccess.get_file_as_string("res://tests/fixtures/core/web_save.json")
	var want: Dictionary = Num.parse_json(FileAccess.get_file_as_string("res://tests/fixtures/core/web_save_check.json"))
	ok(st.import_text(text), "깃들 저장으로 읽힘")
	eq(st.to_text().sha256_text(), want.loaded, "읽은 상태가 웹 판과 글자까지 같음")
	eq(st.export_text(), text, "다시 내보낸 글이 웹 판의 글과 같음")
	var sim: Sim = o.sim
	sim.watched("crane")
	sim.next_morning()
	eq(st.to_text().sha256_text(), want.next, "하루 뒤의 상태도 같음")
	eq([st.S.year, st.S.day], [want.year, want.day], "날")
	ok(not st.import_text("{\"v\": 2}"), "판 번호가 다르면 읽지 않음")
	ok(not st.import_text("깃들 아님"), "JSON이 아니면 읽지 않음")
	return true


func test_파일에_쓰고_읽기와_bak() -> bool:
	_cleanup_files()
	var o := _setup()
	var st: Store = o.st
	st.reset()
	st.S.started = true
	st.S.money = 77
	ok(st.save_now(), "씀")
	st.S.money = 88
	ok(st.save_now(), "한 번 더 씀(앞의 것은 .bak)")
	ok(FileAccess.file_exists(PATH + ".bak"), ".bak이 남음")
	var o2 := _setup()
	ok(o2.st.load(), "읽음")
	eq(o2.st.S.money, 88, "마지막 저장")
	# 저장이 깨지면 .bak을 읽음
	var f := FileAccess.open(PATH, FileAccess.WRITE)
	f.store_string("{깨진")
	f.close()
	var o3 := _setup()
	ok(o3.st.load(), ".bak을 읽음")
	eq(o3.st.S.money, 77, "앞의 저장")
	# 미뤄 쓰기
	o3.st.S.money = 5
	o3.st.save()
	o3.st.flush(true)
	var o4 := _setup()
	o4.st.load()
	eq(o4.st.S.money, 5, "미뤄 둔 저장을 씀")
	o4.st.reset()
	ok(not FileAccess.file_exists(PATH), "새 판이면 저장을 지움")
	_cleanup_files()
	return true


func test_새_판의_꼴() -> bool:
	var o := _setup()
	var st: Store = o.st
	st.disabled = true
	st.reset()
	eq(st.S.z.keys(), ["field", "stream", "forest", "coast"], "네 구역")
	ok(st.S.z.field.open and not st.S.z.stream.open, "들녘만 열림")
	eq(st.S.z.field.tiles.size(), 37, "37칸")
	eq(st.S.z.field.tiles["3,-3"], "house", "집")
	eq(st.S.money, 30, "처음 돈")
	return true
