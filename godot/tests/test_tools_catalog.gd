extends TestCase
## 장면 목록(tools/shots/sets.json)의 틀과 고르는 법(ShotKit). 화면 없이 돎.


func _load() -> Dictionary:
	var l := ShotKit.load_catalog()
	eq(Array(l["errors"]), [], "sets.json 틀 오류 없음")
	return l["catalog"]


func test_장면_목록이_틀에_맞음() -> bool:
	var cat := _load()
	ok(cat["scenes"].size() >= 7, "빈 판과 시험 물건 장면이 있음")
	for id in cat["scenes"]:
		var s: Dictionary = cat["scenes"][id]
		ok(Quality.TIERS.has(s["tier"]), "%s: 품질 단계" % id)
		ok(cat["sizes"].has(s["size"]), "%s: 창 크기" % id)
	var pc := ShotKit.size_of(cat, "pc")
	var phone := ShotKit.size_of(cat, "phone")
	eq(pc, Vector2i(1920, 1080), "PC 창 크기")
	eq(phone, Vector2i(1200, 540), "폰 창 크기")
	for t in ["day", "dusk", "night"]:
		ok(cat["times"].has(t), "때 " + t)
	return true


func test_묶음과_이름으로_고름() -> bool:
	var cat := _load()
	var errs := PackedStringArray()
	var blank := ShotKit.pick(cat, "blank", errs)
	ok(blank.size() >= 5, "blank 묶음")
	ok(blank.has("blank_tend_day") and not blank.has("props_tend_day"), "묶음의 안과 밖")
	var one := ShotKit.pick(cat, "blank_walk_day", errs)
	eq(Array(one), ["blank_walk_day"], "장면 하나")
	var mix := ShotKit.pick(cat, "props_tend_day,blank_walk_day", errs)
	ok(mix.size() == 2 and mix.find("blank_walk_day") < mix.find("props_tend_day"), "섞어 고르면 목록의 차례")
	eq(ShotKit.pick(cat, "all", errs).size(), cat["scenes"].size(), "all은 전부")
	eq(errs.size(), 0, "알려진 이름은 오류 없음")
	ShotKit.pick(cat, "없는이름", errs)
	eq(errs.size(), 1, "모르는 이름은 오류")
	return true


func test_틀이_틀리면_알려줌() -> bool:
	var cat := _load()
	var bad: Dictionary = cat.duplicate(true)
	bad["scenes"]["bad_one"] = {"set": "x", "setup": "empty", "mode": "fly", "tier": "pc_ultra", "size": "tv", "time": "noon"}
	bad["scenes"]["Bad-Two"] = {"set": "x", "setup": "no_such", "mode": "tend", "tier": "pc_mid", "size": "pc", "color": 1}
	bad["scenes"]["bad_three"] = {"set": "x", "setup": "res://없는/shots.gd", "mode": "tend", "tier": "pc_mid", "size": "pc", "camera": {"from": [0, 1]}}
	var errs := ShotKit.validate(bad)
	var text := "\n".join(errs)
	for part in ["bad_one: 모르는 화면", "bad_one: 모르는 품질 단계", "bad_one: 모르는 창 크기", "bad_one: 모르는 때",
			"Bad-Two: 이름은", "Bad-Two: 모르는 장면 차림", "Bad-Two: 모르는 열쇠", "bad_three: 장면 차림 스크립트가 없음", "bad_three: camera는"]:
		ok(text.contains(part), "오류 줄: " + part)
	bad["scenes"]["bad_four"] = {"set": "x", "setup": "empty", "mode": "tend", "tier": "pc_mid", "size": "pc", "args": [1]}
	ok("\n".join(ShotKit.validate(bad)).contains("bad_four: args는 사전"), "args는 사전이어야 함")
	# 필수 열쇠 빠짐
	var lack: Dictionary = cat.duplicate(true)
	lack["scenes"]["lack_one"] = {"set": "x"}
	ok("\n".join(ShotKit.validate(lack)).contains("lack_one: setup가 빠짐"), "빠진 열쇠")
	# 목록의 큰 틀
	ok(not ShotKit.validate({}).is_empty(), "빈 사전은 오류")
	return true
