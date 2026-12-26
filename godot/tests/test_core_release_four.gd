extends TestCase
## 네 구역 판(data/release.json, 12월 6일 규원이 정함).
## - 처음에는 들녘만 열리고, 어려운 발길이 깃들면 냇가, 숲, 바닷가가 차례로 열림(웹 판과 같음)
## - 판 전체의 맺는 글(Game.release.ending_title)은 네 구역이 다 완성된 뒤에만 나옴. 그 전의 구역 완성은 웹 판의 구역 맺음 글
## - 들녘만 있던 판(TestFlight 1.0.0)의 저장을 읽어도 깨지지 않고, 깃든 어려운 발길이 있으면 냇가가 열림

const Driver := preload("res://tools/golden/driver.gd")
const FIRST := "res://tests/fixtures/core/release_first.json"
const ORDER := ["field", "stream", "forest", "coast"]


static func korean_count(n: int) -> String:
	var tens := ["", "열", "스물", "서른", "마흔", "쉰", "예순", "일흔", "여든", "아흔"]
	var ones := ["", "한", "두", "세", "네", "다섯", "여섯", "일곱", "여덟", "아홉"]
	return tens[n / 10] + ones[n % 10]


func _stack(rel: Release) -> Dictionary:
	var c := Content.new()
	var st := Store.new(c)
	st.disabled = true
	var rl := Rules.new(c, st, FieldModel.shared())
	var sim := Sim.new(c, st, rl)
	sim.release = rel
	return {"c": c, "st": st, "sim": sim}


func test_네_구역_설정_파일() -> bool:
	var r := Release.load_file()
	ok(r.on, "켜져 있음")
	eq(r.zones, ORDER, "네 구역")
	ok(r.unlock_next, "어려운 발길이 깃들면 다음 구역이 열림")
	ok(r.map, "지도 있음")
	ok(r.album, "사진첩 창이 있음(12월 7일, 집과 사진을 이번 판에)")
	ok(r.privacy_url.begins_with("https://"), "처리방침 주소가 있음(설정 창의 줄, 심사 지침 5.1.1(i))")
	ok(r.support_url.begins_with("https://"), "도움말과 문의 주소가 있음")
	eq(Game.visible_zones().map(func(z): return z.id), ORDER, "보이는 구역")
	var n := Game.visible_species().size()
	eq(n, 36, "보이는 이웃 서른여섯 종")
	ok(korean_count(n) + " 종" in r.about, "about의 종 수(%s)가 내용과 같음" % korean_count(n))
	for z in Game.visible_zones():
		ok(z.name in r.about, "about에 " + z.name)
	ok(Game.has_map(), "지도 창을 둠")
	return true


func test_처음에는_들녘만_열리고_차례로_열림() -> bool:
	var o := _stack(Release.load_file())
	var st: Store = o.st
	var sim: Sim = o.sim
	var c: Content = o.c
	st.reset()
	st.S.started = true
	sim.start_day()
	eq(sim.open_zones().map(func(z): return z.id), ["field"], "처음에는 들녘만")
	var done := []
	sim.zone_done.connect(func(z): done.append(z))
	var rel: Release = sim.release
	eq(rel.ending_title, "", "아무 구역도 완성 전에는 판의 맺는 글이 없음")
	for i in ORDER.size():
		var zid: String = ORDER[i]
		var z: Dictionary = c.zone(zid)
		ok(Num.truthy(st.S.z[zid].open), zid + "가 열려 있음")
		var first := true
		for h in z.hard:
			var opened := []
			for k in 3:
				var out := sim.record(h.id)
				for e in out.events:
					if e is Dictionary and e.has("open"):
						opened.append(e.open)
			if first and i + 1 < ORDER.size():
				eq(opened, [ORDER[i + 1]], zid + "의 첫 어려운 발길이 깃들면 " + ORDER[i + 1] + "가 열림")
				for later in ORDER.slice(i + 2):
					ok(not Num.truthy(st.S.z[later].open), later + "는 아직 닫힘")
			elif first:
				eq(opened, [], "바닷가 다음은 없음")
			first = false
		eq(done.size(), i + 1, zid + " 완성을 알림")
		if i + 1 < ORDER.size():
			eq(rel.ending_title, "", zid + "까지 완성해도 판의 맺는 글은 아직 없음(웹 판의 구역 맺음 글을 씀)")
			ok(not sim.all_zones_done(), "아직 다 완성되지 않음")
	eq(done, ORDER, "네 구역의 완성을 차례로 알림")
	ok(sim.all_zones_done(), "네 구역이 다 완성됨")
	eq(rel.ending_title, rel.final_title, "그때 판의 맺는 글이 나옴")
	ok(rel.ending_title != "", "맺는 글이 비지 않음")
	return true


## TestFlight 1.0.0(들녘만, 다음 구역 열림 꺼짐)으로 들녘을 완성한 판의 저장
func _first_release_save(seed: int, until_done: bool) -> String:
	var dr := Driver.new(Release.load_file(FIRST))
	var stop := func(d): return dr.sim.zone_is_done("field") if until_done else d >= 3
	dr.run("field", "diligent", seed, 280, false, Callable(), stop)
	return dr.store.export_text()


func test_들녘만_있던_판의_저장을_읽음() -> bool:
	var text := _first_release_save(0, true)
	var old: Dictionary = Num.parse_json(text, true)
	ok(Num.truthy(old.z.field.done), "1.0.0에서 들녘을 완성한 판")
	ok(not Num.truthy(old.z.stream.open) and not old.flags.has("opened_stream"), "1.0.0에서는 냇가가 닫혀 있음")
	var o := _stack(Release.load_file())
	var st: Store = o.st
	var sim: Sim = o.sim
	ok(st.import_text(text), "새 설정에서 읽힘")
	eq(sim.fit_release(), ["stream"], "깃든 어려운 발길이 있어 냇가를 엶")
	ok(Num.truthy(st.S.z.stream.open) and Num.truthy(st.S.flags.get("opened_stream")), "냇가가 열리고 열림 표시가 남음")
	ok(st.S.today.lv0.has("stream"), "냇가의 그날 이웃을 정함")
	ok(not Num.truthy(st.S.z.forest.open) and not Num.truthy(st.S.z.coast.open), "숲과 바닷가는 닫힘")
	ok(Num.truthy(st.S.z.field.done), "들녘의 완성은 그대로")
	eq(sim.fit_release(), [], "두 번 맞춰도 더 열지 않음")
	eq(st.S.flags.get("ending_field"), old.flags.get("ending_field"), "맺는 창을 본 표시는 그대로")
	# 며칠 더 놀아도 깨지지 않음
	for i in 5:
		var res := sim.next_morning()
		if res == "yearEnd":
			sim.new_year()
	eq(sim.open_zones().map(func(z): return z.id), ["field", "stream"], "들녘과 냇가가 열려 있음")
	var again := Store.new(o.c)
	again.disabled = true
	ok(again.import_text(st.export_text()), "다시 써서 읽어도 됨")
	eq(again.to_text(), st.to_text(), "같은 글")
	# 아직 깃든 어려운 발길이 없는 1.0.0의 저장은 그대로
	var o2 := _stack(Release.load_file())
	o2.st.import_text(_first_release_save(1, false))
	var any_settled: bool = o2.c.zone("field").hard.any(func(h): return float(o2.st.S.rec[h.id]) >= 3)
	eq(o2.sim.fit_release(), ["stream"] if any_settled else [], "깃든 어려운 발길이 없으면 열지 않음")
	return true
