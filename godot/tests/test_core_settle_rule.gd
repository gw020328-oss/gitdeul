extends TestCase
## 깃듦 조건(GD-66): 편안함이 100이어도 그 이웃의 조건 하나가 맞아야 깃듦.
## 조건과 숫자는 data/content/settle_conditions.json 에만 있음. 끈 채로는 지금 규칙과 같고 저장에 새 열쇠가 없음.
## 켜는 것은 Sim.settle_force 로(자료 파일의 "on"은 false 그대로).

const ICONS := "res://ui/theme/icons/"


func _setup() -> Dictionary:
	var c := Content.new()
	var st := Store.new(c, "user://test_core_settle.json")
	st.disabled = true
	var rl := Rules.new(c, st, FieldModel.shared())
	var sim := Sim.new(c, st, rl)
	st.reset()
	st.S.started = true
	for z in c.zones:
		if st.S.z.has(z.id):
			st.S.z[z.id].open = z.id in ["field", "stream"]
	st.S.today = Sim.fresh_today()
	return {"c": c, "st": st, "sim": sim}


## 구역의 칸을 모두 kind 로 칠함(조건을 0에서 시작하게)
func _paint_all(o: Dictionary, zid: String, kind: String) -> Array:
	var Z: Dictionary = o.st.S.z[zid]
	var keys: Array = Z.tiles.keys()
	for k in keys:
		Z.tiles[k] = kind
	Z.items = {}
	Z.sold = {}
	return keys


func _need(o: Dictionary, id: String) -> float:
	return float(Sim.settle_data().by[id].need)


func test_자료_파일의_꼴() -> bool:
	var o := _setup()
	var c: Content = o.c
	var raw: Dictionary = Num.parse_json(FileAccess.get_file_as_string(Sim.SETTLE_PATH))
	eq(raw.get("on"), false, "올리는 값은 꺼짐")
	ok(str(raw.get("note", "")).contains("연구") and str(raw.get("note", "")).contains("게임"), "방향은 연구, 숫자는 게임 값이라는 글")
	var by: Dictionary = Sim.settle_data().by
	eq(by.size(), (raw.species as Array).size(), "종마다 한 줄")
	ok(by.size() > 0, "조건이 하나는 있음")
	for id in by:
		var d: Dictionary = by[id]
		ok(c.sp.has(id), str(id) + ": 있는 종")
		if not c.sp.has(id):
			continue
		var sp: Dictionary = c.sp[id]
		var z: Dictionary = c.zone(sp.zone)
		eq(str(sp.tier), "hard", str(id) + ": 어려운 발길 종에만 붙음")
		ok(str(sp.zone) in ["field", "stream"], str(id) + ": 들녘이나 냇가")
		ok(float(d.get("need", 0)) >= 1.0, str(id) + ": 숫자")
		ok(str(d.get("count", "")) in ["left", "item", "adj", "calm"], str(id) + ": 세는 것")
		ok(str(d.get("mark", "")) in ["cell", "day"], str(id) + ": 칸 기호인지 날 기호인지")
		eq(str(d.get("mark", "")) == "day", str(d.get("count", "")) == "calm", str(id) + ": 날 수를 세는 조건만 날 기호")
		ok(FileAccess.file_exists(ICONS + str(d.get("icon", "")) + ".svg"), str(id) + ": 기호 그림이 있음(" + str(d.get("icon", "")) + ")")
		ok(str(d.get("what", "")) != "" and str(d.get("unit", "")) != "" and str(d.get("why", "")) != "", str(id) + ": 조건 글, 단위, 근거 한 줄")
		eq(str(d.get("basis", "")), "literature", str(id) + ": 근거의 갈래")
		var src: Array = d.get("sources", [])
		ok(src.size() > 0, str(id) + ": 출처")
		for s in src:
			ok(str(s.get("name", "")) != "" and str(s.get("url", "")).begins_with("http") and str(s.get("read", "")) != "", str(id) + ": 출처의 이름, 주소, 읽은 정도")
		match str(d.count):
			"item":
				ok(z.item.has(str(d.get("item", ""))), str(id) + ": 구역에 있는 아이템")
			"adj":
				ok(z.tile.has(str(d.get("tile", ""))) and z.tile.has(str(d.get("next", ""))), str(id) + ": 구역에 있는 칸")
			"left":
				ok((z.smallOn as Array).size() > 0, str(id) + ": 작은 벌이를 하는 칸이 있는 구역")
	return true


func test_끈_채로는_지금_규칙_그대로() -> bool:
	var o := _setup()
	var sim: Sim = o.sim
	var S: Dictionary = o.st.S
	Sim.settle_force = false
	for id in Sim.settle_data().by:
		S.comfort[id] = 100
		eq(sim.stage(id), 3, str(id) + ": 편안함 100이면 깃듦")
		eq(sim.settle_need(id), {}, str(id) + ": 화면에 줄 조건이 없음")
		ok(sim.settle_ok(id), str(id) + ": 묻지 않음")
	var keys0: Array = S.keys()
	sim.spooked("swan")
	eq(S.keys(), keys0, "놀라게 해도 저장에 새 열쇠가 없음")
	ok(not S.has("calmFrom"), "날을 적지 않음")
	Sim.settle_force = null
	eq(Sim.settle_on(), false, "덮지 않으면 자료 파일대로 꺼짐")
	return true


func test_볏짚_남긴_논을_세는_두루미() -> bool:
	var o := _setup()
	var sim: Sim = o.sim
	var S: Dictionary = o.st.S
	Sim.settle_force = true
	var z: Dictionary = o.c.zone("field")
	var keys := _paint_all(o, "field", str(z.smallOn[0]))
	var need := int(_need(o, "crane"))
	ok(keys.size() > need, "칸이 넉넉함")
	var Z: Dictionary = S.z.field
	S.comfort.crane = 100
	# 볏짚을 다 팖
	for k in keys:
		Z.sold[k] = 1
	eq(sim.settle_need("crane").have, 0.0, "다 팔면 남긴 논이 없음")
	eq(sim.stage("crane"), 2, "편안함 100이어도 조건이 안 맞으면 머묾")
	for i in need - 1:
		Z.sold.erase(keys[i])
	eq(sim.settle_need("crane").have, float(need - 1), "하나 모자람")
	eq(sim.stage("crane"), 2, "하나 모자라면 머묾")
	ok(not bool(sim.settle_need("crane").ok), "조건이 안 맞음")
	Z.sold.erase(keys[need - 1])
	eq(sim.stage("crane"), 3, "맞으면 깃듦")
	ok(bool(sim.settle_need("crane").ok), "조건이 맞음")
	S.comfort.crane = 99
	eq(sim.stage("crane"), 2, "조건이 맞아도 편안함이 모자라면 머묾")
	Sim.settle_force = null
	return true


func test_물꼬_댄_논을_세는_황새() -> bool:
	var o := _setup()
	var sim: Sim = o.sim
	var S: Dictionary = o.st.S
	Sim.settle_force = true
	var d: Dictionary = Sim.settle_data().by.stork
	var z: Dictionary = o.c.zone("field")
	var on: Array = z.item[str(d.item)].placeOn
	var keys := _paint_all(o, "field", str(on[0]) if not ("*" in on) else str(z.base))
	var need := int(d.need)
	var Z: Dictionary = S.z.field
	S.comfort.stork = 100
	eq(sim.stage("stork"), 2, "물꼬가 없으면 머묾")
	for i in need:
		Z.items[keys[i]] = {str(d.item): 1}
		eq(sim.stage("stork"), 3 if i == need - 1 else 2, "물꼬 " + str(i + 1) + "칸")
	Sim.settle_force = null
	return true


func test_놀라게_하지_않은_날을_세는_큰고니() -> bool:
	var o := _setup()
	var sim: Sim = o.sim
	var S: Dictionary = o.st.S
	Sim.settle_force = true
	var need := int(_need(o, "swan"))
	var yd := int(Cfg.num("yearDays"))
	S.comfort.swan = 100
	eq(sim.stage("swan"), 2, "만난 적이 없으면 날이 0")
	S.firstDay.swan = {"y": 1, "d": 1, "t": {}}
	S.year = 1
	S.day = need
	eq(sim.settle_need("swan").have, float(need - 1), "처음 만난 날부터 셈")
	eq(sim.stage("swan"), 2, "하루 모자라면 머묾")
	S.day = need + 1
	eq(sim.stage("swan"), 3, "날이 차면 깃듦")
	# 놀라게 하면 그날부터 다시 셈
	ok(sim.spooked("swan"), "놀라게 함")
	eq(S.calmFrom.swan, {"y": S.year, "d": S.day}, "놀라게 한 날을 적음")
	eq(sim.settle_need("swan").have, 0.0, "다시 0")
	eq(sim.stage("swan"), 2, "놀라게 한 날은 머묾")
	S.day += need
	eq(sim.stage("swan"), 3, "그 뒤로 날이 차면 깃듦")
	# 해를 넘겨도 이어 셈
	S.calmFrom.swan = {"y": 1, "d": yd - 1}
	S.year = 2
	S.day = need - 1
	eq(sim.settle_need("swan").have, float(need), "해를 넘겨 이어 셈")
	# 날 수를 세지 않는 이웃은 놀라게 해도 적지 않음
	sim.spooked("crane")
	ok(not S.calmFrom.has("crane"), "두루미는 날을 적지 않음")
	Sim.settle_force = null
	return true


func test_냇가의_세_조건() -> bool:
	var o := _setup()
	var sim: Sim = o.sim
	var S: Dictionary = o.st.S
	Sim.settle_force = true
	var by: Dictionary = Sim.settle_data().by
	var z: Dictionary = o.c.zone("stream")
	var Z: Dictionary = S.z.stream
	# 어름치: 다슬기를 줍지 않은 여울
	var keys := _paint_all(o, "stream", str(z.smallOn[0]))
	var need := int(by.eoreumchi.need)
	S.comfort.eoreumchi = 100
	for k in keys:
		Z.sold[k] = 1
	eq(sim.stage("eoreumchi"), 2, "어름치: 다 주우면 머묾")
	for i in need:
		Z.sold.erase(keys[i])
	eq(sim.stage("eoreumchi"), 3, "어름치: 줍지 않은 여울이 차면 깃듦")
	# 감돌고기: 깊은 물과 맞닿은 여울
	var g: Dictionary = by.gamdol
	keys = _paint_all(o, "stream", str(g.tile))
	S.comfort.gamdol = 100
	eq(sim.settle_need("gamdol").have, 0.0, "감돌고기: 깊은 물이 없으면 0")
	eq(sim.stage("gamdol"), 2, "감돌고기: 머묾")
	Z.tiles["0,0"] = str(g.next)
	var nb := 0
	for k in Hex.neighbors("0,0"):
		if Z.tiles.has(k):
			nb += 1
	eq(sim.settle_need("gamdol").have, float(nb), "감돌고기: 깊은 물 한 칸에 맞닿은 여울을 셈")
	eq(sim.stage("gamdol"), 3 if nb >= int(g.need) else 2, "감돌고기: 맞닿은 여울이 차면 깃듦")
	# 수달: 물가 풀숲
	var t: Dictionary = by.otter
	var on: Array = z.item[str(t.item)].placeOn
	keys = _paint_all(o, "stream", str(on[0]) if not ("*" in on) else str(z.base))
	S.comfort.otter = 100
	eq(sim.stage("otter"), 2, "수달: 풀숲이 없으면 머묾")
	for i in int(t.need):
		Z.items[keys[i]] = {str(t.item): 1}
	eq(sim.stage("otter"), 3, "수달: 풀숲이 차면 깃듦")
	Sim.settle_force = null
	return true


func test_깃든_뒤에는_다시_묻지_않음() -> bool:
	var o := _setup()
	var sim: Sim = o.sim
	var S: Dictionary = o.st.S
	Sim.settle_force = true
	var z: Dictionary = o.c.zone("field")
	var keys := _paint_all(o, "field", str(z.smallOn[0]))
	S.comfort.crane = 100
	eq(sim.stage("crane"), 3, "볏짚을 남겨 깃듦")
	S.rec.crane = 3
	for k in keys:
		S.z.field.sold[k] = 1
	eq(sim.settle_need("crane").have, 0.0, "깃든 뒤 볏짚을 다 팖")
	eq(sim.stage("crane"), 3, "도감에 깃듦을 적은 뒤에는 내려가지 않음")
	ok(bool(sim.settle_need("crane").done) and bool(sim.settle_need("crane").ok), "화면에도 끝난 조건으로 알림")
	S.rec.crane = 2
	eq(sim.stage("crane"), 2, "적기 전이면 조건을 물음")
	Sim.settle_force = null
	return true


func test_조건이_없는_이웃은_그대로() -> bool:
	var o := _setup()
	var sim: Sim = o.sim
	var S: Dictionary = o.st.S
	Sim.settle_force = true
	var by: Dictionary = Sim.settle_data().by
	var seen := 0
	for sp in o.c.allsp:
		if by.has(sp.id) or sp.stub or not S.z.has(sp.zone):
			continue
		seen += 1
		S.comfort[sp.id] = 100
		eq(sim.stage(sp.id), 3, str(sp.name) + ": 편안함 100이면 깃듦")
		eq(sim.settle_need(sp.id), {}, str(sp.name) + ": 조건 없음")
		S.comfort[sp.id] = float(Cfg.d().comfort.stay)
		eq(sim.stage(sp.id), 2, str(sp.name) + ": 머묾은 그대로")
	ok(seen > 10, "조건이 없는 이웃이 대부분")
	Sim.settle_force = null
	return true


func test_편안함은_찼는데_조건만_남은_때를_알림() -> bool:
	var o := _setup()
	var sim: Sim = o.sim
	var S: Dictionary = o.st.S
	_paint_all(o, "field", "grass")
	Sim.settle_force = true
	S.rec.crane = 2
	S.comfort.crane = 100
	ok(bool(sim.settle_need("crane").wait), "편안함 100, 조건 안 맞음: 조건만 남음")
	S.comfort.crane = 80
	ok(not bool(sim.settle_need("crane").wait), "편안함이 덜 참: 조건만 남은 것이 아님")
	S.comfort.crane = 100
	var keys: Array = S.z.field.tiles.keys()
	for i in int(_need(o, "crane")):
		S.z.field.tiles[keys[i]] = "paddy"
	ok(bool(sim.settle_need("crane").ok) and not bool(sim.settle_need("crane").wait), "조건이 맞으면 남은 것이 없음")
	_paint_all(o, "field", "grass")
	S.rec.crane = 3
	ok(not bool(sim.settle_need("crane").wait), "이미 깃든 이웃은 남은 것이 없음")
	Sim.settle_force = null
	return true
