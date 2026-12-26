extends TestCase
## 1.0의 저장이 1.1에서 그대로 열리는가(GD-66). 앱이 12월 17일에 나가 있어 실제 사용자의 저장이 있음.
## 표본은 1.0.8 판(4f2c699)의 코드로 뽑음: tests/fixtures/save_1_0/ (어떻게 뽑았는지는 그 폴더의 README.md).
## 보는 것: 열리는가, 돈과 도감과 깃든 이웃이 그대로인가, 깃듦 조건을 켜도 이미 깃든 이웃이 안 내려가는가,
## 옛 저장에 없는 값이 기본값으로 채워지는가, 하루를 더 보내도 이어지는가.

const DIR := "res://tests/fixtures/save_1_0/"
const FILES := ["first_day.json", "day_5.json", "settled.json", "four_zones.json"]
const PATH := "user://test_core_save_1_0.json"


func _setup() -> Dictionary:
	var c := Content.new()
	var st := Store.new(c, PATH)
	st.disabled = true
	var rl := Rules.new(c, st, FieldModel.shared())
	var sim := Sim.new(c, st, rl)
	return {"c": c, "st": st, "sim": sim}


func _text(name: String) -> String:
	return FileAccess.get_file_as_string(DIR + name)


## 저장 글을 읽어 들인 판. 못 읽으면 st.S 가 빔
func _open(name: String) -> Dictionary:
	var o := _setup()
	o.text = _text(name)
	o.raw = Num.parse_json(o.text, true)
	o.ok = (o.st as Store).import_text(o.text)
	return o


## want 에 있는 것은 got 에 모두 같은 값으로 있는가(got 에 더 있는 것은 괜찮음). 다르면 그 자리를 돌려줌
func _missing(got: Variant, want: Variant, at: String = "") -> String:
	if want is Dictionary:
		if not (got is Dictionary):
			return at
		for k in want:
			if not got.has(k):
				return at + "/" + str(k)
			var m := _missing(got[k], want[k], at + "/" + str(k))
			if m != "":
				return m
		return ""
	if want is Array:
		if not (got is Array) or got.size() != want.size():
			return at
		for i in want.size():
			var m := _missing(got[i], want[i], at + "/" + str(i))
			if m != "":
				return m
		return ""
	if typeof(want) in [TYPE_INT, TYPE_FLOAT] and typeof(got) in [TYPE_INT, TYPE_FLOAT]:
		return "" if float(got) == float(want) else at
	return "" if got == want else at


func _settled(S: Dictionary) -> Array:
	var out := []
	for id in S.rec:
		if float(S.rec[id]) >= 3:
			out.append(id)
	out.sort()
	return out


func test_표본이_1_0_꼴() -> bool:
	for name in FILES:
		ok(FileAccess.file_exists(DIR + name), name + ": 표본이 있음")
		var raw: Variant = Num.parse_json(_text(name), true)
		ok(Store.is_save(raw, true), name + ": 깃들 저장 꼴")
		if not (raw is Dictionary):
			continue
		eq(float(raw.v), 1.0, name + ": 저장 판 번호 1")
		ok(not raw.has(Store.LOOK_KEY), name + ": 1.0에는 꾸미기 값이 없음")
		ok(not raw.has("calmFrom"), name + ": 1.0에는 깃듦 조건의 날 적기가 없음")
	var first: Dictionary = Num.parse_json(_text("first_day.json"), true)
	eq([float(first.year), float(first.day)], [1.0, 1.0], "첫날 표본은 첫 해 첫날")
	var later: Dictionary = Num.parse_json(_text("day_5.json"), true)
	ok(float(later.day) > 1.0, "며칠 지난 표본")
	var settled: Dictionary = Num.parse_json(_text("settled.json"), true)
	ok(_settled(settled).size() > 0, "깃든 이웃이 있는 표본")
	var by: Dictionary = Sim.settle_data().by
	ok(_settled(settled).any(func(id): return by.has(id)), "깃든 이웃 가운데 조건이 붙는 종이 있음 " + str(_settled(settled)))
	var four: Dictionary = Num.parse_json(_text("four_zones.json"), true)
	for zid in ["field", "stream", "forest", "coast"]:
		ok(four.z.has(zid) and bool(four.z[zid].open), "네 구역 표본: " + zid + " 열림")
	return true


func test_열리고_돈과_도감과_깃든_이웃이_그대로() -> bool:
	for name in FILES:
		var o := _open(name)
		ok(bool(o.ok), name + ": 1.1에서 열림")
		if not bool(o.ok):
			continue
		var S: Dictionary = o.st.S
		var raw: Dictionary = o.raw
		eq([float(S.year), float(S.day), float(S.money)], [float(raw.year), float(raw.day), float(raw.money)], name + ": 날과 돈")
		eq(_missing(S.rec, raw.rec), "", name + ": 도감에 적은 단계")
		eq(_missing(S.recInfo, raw.recInfo), "", name + ": 도감의 기록")
		eq(_missing(S.comfort, raw.comfort), "", name + ": 편안함")
		eq(_missing(S.names, raw.names), "", name + ": 지어 준 이름과 자리")
		eq(_missing(S.settledOn, raw.settledOn), "", name + ": 깃든 날")
		eq(_settled(S), _settled(raw), name + ": 깃든 이웃")
		eq(_missing(S, raw), "", name + ": 저장에 있던 것은 모두 그대로")
		eq(o.st.export_text(), str(o.text), name + ": 다시 내보낸 글이 1.0의 글과 같음")
		var sim: Sim = o.sim
		for id in _settled(raw):
			if float(raw.comfort[id]) >= float(Cfg.d().comfort.settle):
				eq(sim.stage(id), 3, name + ": " + str(id) + " 깃듦 그대로")
	return true


func test_깃듦_조건을_켜도_깃든_이웃은_안_내려감() -> bool:
	var o := _open("settled.json")
	var S: Dictionary = o.st.S
	var sim: Sim = o.sim
	var by: Dictionary = Sim.settle_data().by
	var full := float(Cfg.d().comfort.settle)
	var seen := 0
	Sim.settle_force = true
	# 조건이 가장 안 맞는 판으로 바꿈: 볏짚을 다 팔고, 놓은 것을 모두 걷고, 오늘 놀라게 함
	for zid in S.z:
		var Z: Dictionary = S.z[zid]
		Z.items = {}
		for k in Z.tiles:
			Z.sold[k] = 1
	for id in by:
		S.calmFrom = S.get("calmFrom", {})
		if str(by[id].count) == "calm":
			S.calmFrom[id] = {"y": S.year, "d": S.day}
	for id in _settled(o.raw):
		if not by.has(id):
			continue
		seen += 1
		S.comfort[id] = full
		ok(not bool(sim.settle_need(id).have >= sim.settle_need(id).need), str(id) + ": 조건은 안 맞게 해 둠")
		eq(sim.stage(id), 3, str(id) + ": 이미 깃든 이웃은 조건을 켜도 깃듦")
		ok(bool(sim.settle_need(id).done), str(id) + ": 다시 묻지 않는 이웃으로 알림")
	ok(seen > 0, "조건이 붙는 깃든 이웃을 봄")
	# 아직 깃듦을 적지 않은 조건 종은 조건을 물음(견줌)
	for id in by:
		if float(S.rec.get(id, 0)) < 3 and S.z.has(str(o.c.sp[id].zone)):
			S.comfort[id] = full
			eq(sim.stage(id), 2, str(id) + ": 아직 적지 않은 이웃은 조건이 안 맞으면 머묾")
	Sim.settle_force = null
	return true


func test_옛_저장에_없는_날_적기는_처음_만난_날부터() -> bool:
	var o := _open("settled.json")
	var S: Dictionary = o.st.S
	var sim: Sim = o.sim
	var by: Dictionary = Sim.settle_data().by
	Sim.settle_force = true
	ok(not S.has("calmFrom"), "켜기만 해서는 저장에 새 열쇠가 생기지 않음")
	var yd := float(Cfg.d().yearDays)
	for id in by:
		if str(by[id].count) != "calm":
			continue
		var fd: Variant = S.firstDay.get(id)
		var want := 0.0
		if fd is Dictionary:
			want = maxf(0.0, (float(S.year) - float(fd.y)) * yd + float(S.day) - float(fd.d))
		eq(float(sim.settle_need(id).have), want, str(id) + ": 날 수는 처음 만난 날부터(없으면 0)")
	Sim.settle_force = null
	return true


func test_없는_값은_기본값으로() -> bool:
	for name in FILES:
		var raw: Dictionary = Num.parse_json(_text(name), true)
		# 옛 판의 저장을 흉내 냄: 뒤에 생긴 값들을 지움(튜토리얼, 설정의 일부, 구역의 일부). 1.1이 더하는 값도 같은 틀로 채워짐
		raw.erase("tut")
		raw.erase("house")
		raw.erase("annals")
		raw.settings.erase("look")
		raw.flags.erase("allOpen")
		for zid in raw.z:
			raw.z[zid].erase("decor")
			raw.z[zid].erase("cleaned")
		var o := _setup()
		var st: Store = o.st
		ok(st.import_text(Num.js_json(raw, 1)), name + ": 빠진 값이 있어도 열림")
		var S := st.S
		var F := st.fresh()
		eq(S.tut, {"done": Num.truthy(raw.get("started")), "step": 0}, name + ": 튜토리얼을 봤는지는 시작했는지로 채움")
		eq(S.house, F.house, name + ": 빠진 열쇠는 새 판의 값")
		eq(S.annals, F.annals, name + ": 빠진 열쇠는 새 판의 값(해의 기록)")
		eq(S.settings.look, F.settings.look, name + ": 설정의 빠진 값")
		eq(S.flags.allOpen, F.flags.allOpen, name + ": 표시의 빠진 값")
		for zid in S.z:
			eq([S.z[zid].decor, float(S.z[zid].cleaned)], [{}, 0.0], name + ": 구역의 빠진 값 " + str(zid))
		for k in F:
			ok(S.has(k), name + ": 새 판에 있는 열쇠는 모두 있음 " + str(k))
		# 꾸미기 빛깔: 저장에 없으면 첫 값이고, 고르기 전에는 저장에 두지 않음
		eq(st.avatar_look(), Store.LOOK_FIRST, name + ": 꾸미기 빛깔은 첫 값")
		ok(not S.has(Store.LOOK_KEY), name + ": 고르기 전에는 꾸미기 값을 저장에 두지 않음")
		eq(_missing(S, raw), "", name + ": 남아 있던 값은 그대로")
	return true


func test_하루를_더_보내도_이어짐() -> bool:
	for name in FILES:
		var o := _open(name)
		if not bool(o.ok):
			fail(name + ": 못 열음")
			continue
		var S: Dictionary = o.st.S
		var sim: Sim = o.sim
		var settled0 := _settled(S)
		var day0 := float(S.day)
		var year0 := float(S.year)
		if S.today == null:
			sim.start_day()
		for z in sim.open_zones():
			for id in S.z[z.id].here.keys():
				if sim.visible(z.id, id):
					sim.watched(id)
		var res := sim.next_morning()
		if res == "yearEnd":
			sim.new_year()
			eq(float(S.year), year0 + 1.0, name + ": 해가 넘어감")
		else:
			eq(float(S.day), day0 + 1.0, name + ": 다음 날 아침")
		eq(_settled(S), settled0, name + ": 하루 뒤에도 깃든 이웃이 그대로")
		ok(Store.is_save(Num.parse_json(o.st.export_text(), true), true), name + ": 하루 뒤의 저장도 깃들 저장 꼴")
		ok(not S.has("calmFrom"), name + ": 조건이 꺼진 채로는 새 열쇠가 생기지 않음")
	return true
