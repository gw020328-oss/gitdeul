extends TestCase
## 첫 판 설정(data/release.json, core/release.gd)과 구역 열림 스위치(일 G15).
## - 첫 판은 들녘 하나. 다음 구역이 열리지 않고, 구역 완성(어려운 발길 셋이 깃듦)을 알림
## - 구역을 닫은 것 말고는 모두 열림(웹 판과 같은 셈)과 같음
## - 규칙이 내는 글(소식, AI 설명, 결산, 도감 기록, 한 해의 끝)에 다른 구역의 이름과 "준비 중"이 없음
## 모두 열림이 웹 판과 같은 것은 test_core_golden.gd와 균형 모의 표가 봄.

const Driver := preload("res://tools/golden/driver.gd")
const OTHER_ZONES := ["stream", "forest", "coast"]


func test_첫_판_설정_파일() -> bool:
	var r := Release.load_file()
	ok(r.on, "켜져 있음")
	eq(r.zones, ["field"], "들녘 하나")
	ok(not r.unlock_next, "다음 구역이 열리는 길이 꺼짐")
	ok(not r.map and not r.album, "지도와 사진첩 없음")
	eq(r.privacy_url, "", "개인정보 처리방침 주소는 아직 비어 있음(비면 화면에 줄이 없음)")
	ok(r.ending_title != "", "맺는 글의 제목")
	var a := Release.load_file("res://없는_파일.json")
	eq(a.zones, Release.ALL_ZONES, "파일이 없으면 모두 열림")
	ok(a.unlock_next and not a.on, "모두 열림은 웹 판과 같음")
	return true


func test_보이는_구역과_이웃() -> bool:
	eq(Game.visible_zones().map(func(z): return z.id), ["field"], "구역 목록")
	eq(Game.visible_species().map(func(s): return s.id), ["crane", "stork", "swan", "kestrel", "beangoose", "wfgoose", "mallard"], "들녘 일곱 종")
	ok(not Game.has_map(), "지도 없음")
	ok(Game.sim.release.on, "Game의 규칙이 첫 판 설정을 씀")
	return true


func _run_release(seed: int, policy: String) -> Dictionary:
	var dr := Driver.new(Release.load_file())
	var done := []
	var opens := []
	dr.sim.zone_done.connect(func(z): done.append(z))
	dr.sim.recorded.connect(func(o):
		for e in o.events:
			if e is Dictionary and e.has("open"):
				opens.append(e.open))
	var texts := PackedStringArray()
	var collect := func(d, res, st):
		var S: Dictionary = dr.store.S
		for row in st.rows:
			texts.append_array(PackedStringArray(row))
		for nw in S.today.news:
			texts.append(nw.text)
		var n := dr.rules.counts("field")
		for sp in dr.content.zone("field").species:
			texts.append(dr.rules.explain("field", sp.id, n))
		for id in S.recInfo:
			for info in S.recInfo[id]:
				texts.append(str(info.get("why", "")) + " " + str(info.get("land", "")) + " " + str(info.get("did", "")))
		if res == "yearEnd" or d % 14 == 0:
			texts.append(Num.js_json(dr.sim.year_summary()))
	dr.run("field", policy, seed, 280, false, collect, func(_d): return dr.sim.zone_is_done("field"))
	return {"dr": dr, "done": done, "opens": opens, "texts": texts}


func test_첫_판은_다음_구역이_열리지_않고_맺음을_알림() -> bool:
	var o := _run_release(0, "diligent")
	var S: Dictionary = o.dr.store.S
	eq(o.done, ["field"], "구역 완성을 한 번 알림")
	ok(o.dr.sim.zone_is_done("field"), "들녘이 완성됨")
	eq(o.opens, [], "다음 구역이 열린다는 일이 없음")
	for zid in OTHER_ZONES:
		ok(not S.z[zid].open, zid + "는 닫힘")
		ok(not S.flags.has("opened_" + zid), zid + "를 연 표시 없음")
	eq(o.dr.sim.open_zones().map(func(z): return z.id), ["field"], "열린 구역은 들녘뿐")
	return true


func test_규칙의_글에_다른_구역이_없음() -> bool:
	var bad := ["준비 중", "곧 나와요"]
	var c := Content.new()
	for zid in OTHER_ZONES:
		var z: Dictionary = c.zone(zid)
		bad.append(z.name)
		bad.append(z.keeper)
		for sp in z.species:
			bad.append(sp.name)
	# 들녘의 칸과 아이템 이름에 든 낱말은 뺌(바닷가의 "갈대"와 들녘의 "갈대밭")
	var fz: Dictionary = c.zone("field")
	var field_words: Array = fz.tiles.map(func(t): return t.name) + fz.items.map(func(i): return i.name)
	bad = bad.filter(func(w): return not field_words.any(func(f): return w in f))
	var found := []
	var n_texts := 0
	for seed in [0, 1, 2]:
		for p in ["diligent", "light"]:
			var o := _run_release(seed, p)
			n_texts += o.texts.size()
			for t in o.texts:
				for w in bad:
					if w in t and found.size() < 5:
						found.append(w + ": " + t)
	print("  규칙의 글 %d줄을 봄" % n_texts)
	eq(found, [], "다른 구역 이름이나 \"준비 중\"이 든 글")
	return true


## 모두 열림과 첫 판을 같은 씨앗으로 돌려, 다음 구역이 열리는 날까지 상태가 같고 그날 다른 곳은 다른 구역의 몫뿐인가
func test_구역을_닫은_것_말고는_같음() -> bool:
	for seed in [0, 3]:
		var a := Driver.new()
		var b := Driver.new(Release.load_file())
		var la := []
		var lb := []
		a.run("field", "diligent", seed, 40, false, func(d, res, st): la.append(Num.js_json(a.store.S)))
		b.run("field", "diligent", seed, 40, false, func(d, res, st): lb.append(Num.js_json(b.store.S)))
		var open_day := -1
		for i in la.size():
			if la[i] != lb[i]:
				open_day = i
				break
		ok(open_day > 0, "씨앗 %d: 처음 며칠은 바이트까지 같음(다른 날 %d)" % [seed, open_day + 1])
		var sa: Dictionary = Num.parse_json(la[open_day], true)
		var sb: Dictionary = Num.parse_json(lb[open_day], true)
		ok(Num.truthy(sa.flags.get("opened_stream")), "씨앗 %d: 처음 다른 날은 모두 열림에서 냇가가 열린 날" % seed)
		# 다른 구역의 몫을 지우면 같음. 돈은 냇가의 돈 되는 칸(밭 둘)이 그날 아침부터 벌어 다를 수 있음
		for s in [sa, sb]:
			for k in s.flags.keys():
				if k.begins_with("opened_"):
					s.flags.erase(k)
			for zid in OTHER_ZONES:
				s.z.erase(zid)
				s.today.lv0.erase(zid)
				s.today.came.erase(zid)
				for sp in a.content.zone(zid).species:
					for k in ["comfort", "met", "rec", "firstDay", "recInfo", "traceRec", "settledOn", "names"]:
						s[k].erase(sp.id)
			s.erase("money")
			s.today.erase("income")
			s.today.erase("money0")
		eq(Num.js_json(sa), Num.js_json(sb), "씨앗 %d: 그날 다른 구역과 그 이웃의 몫, 돈 말고는 같음" % seed)
		# 첫 판에서 다른 구역은 처음 그대로 닫혀 있음
		var fresh: Dictionary = b.store.new_zone(b.content.zone("stream"), false)
		eq(Num.js_json(Num.parse_json(lb[-1], true).z.stream), Num.js_json(fresh), "씨앗 %d: 첫 판의 냇가는 처음 그대로" % seed)
	return true
