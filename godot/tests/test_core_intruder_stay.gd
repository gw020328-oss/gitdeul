extends TestCase
## 불청객은 땅을 바꿔야 떠남(GD-46, core/intruder_stay.gd): 줄일 칸, 스스로 떠남, 다시 옴과 오르는 값, 길이 없는 판, 바닷가, 끄면 전과 같음, 저장

const PLAIN := {"stream": "riffle", "forest": "broadleaf"}
const PATH := "user://test_intruder_stay.json"


func _setup(on: bool = true) -> Dictionary:
	var c := Content.new()
	var st := Store.new(c, PATH)
	st.disabled = true
	var rl := Rules.new(c, st, FieldModel.shared())
	var sim := Sim.new(c, st, rl)
	sim.intruder_land = IntruderLand.new(c)
	if on:
		sim.intruder_stay = IntruderStay.new(sim.intruder_land)
	st.reset()
	for z in c.zones:
		if st.S.z.has(z.id):
			st.S.z[z.id].open = true
	st.S.started = true
	st.S.money = 500
	st.S.today = Sim.fresh_today()
	return {"c": c, "st": st, "rl": rl, "sim": sim}


func _board(o: Dictionary, zid: String, want: Dictionary) -> void:
	var Z: Dictionary = o.st.S.z[zid]
	var list := []
	for t in want:
		for i in int(want[t]):
			list.append(t)
	var i := 0
	for k in Z.tiles:
		Z.tiles[k] = list[i] if i < list.size() else PLAIN.get(zid, "channel")
		i += 1


func _in(o: Dictionary, zid: String, id: String) -> Dictionary:
	var Z: Dictionary = o.st.S.z[zid]
	o.st.S.zone = zid
	Z.intruder = {"id": id, "days": 1}
	o.sim.intruder_stay.arrived(zid, Z, o.rl.counts(zid))
	return Z


func _morning(o: Dictionary, zid: String) -> void:
	o.st.S.day += 1
	o.st.S.today = Sim.fresh_today()
	o.sim.arrive(o.c.zone(zid))
	o.st.S.today.news = o.sim.make_news()


func _less(o: Dictionary, zid: String, tile: String, k: int) -> void:
	var Z: Dictionary = o.st.S.z[zid]
	for key in Z.tiles:
		if k > 0 and Z.tiles[key] == tile:
			Z.tiles[key] = PLAIN[zid]
			k -= 1


func _news(o: Dictionary) -> String:
	return " / ".join(PackedStringArray(o.st.S.today.news.map(func(x): return x.text)))


func test_줄일_칸이_맞고_가장_적음() -> bool:
	var o := _setup()
	for p in [["stream", "bass", {"weir": 9}], ["stream", "bluegill", {"weir": 8, "pool": 7}], ["forest", "sika", {"clearing": 12}]]:
		_board(o, p[0], p[2])
		var Z := _in(o, p[0], p[1])
		ok(Num.truthy(Z.intruder.get("stay")), p[0] + ": 머무는 불청객")
		var plan: Dictionary = o.sim.intruder_stay.plan(p[0], o.rl.counts(p[0]), p[1])
		var total: int = plan.values().reduce(func(a, b): return a + b, 0)
		ok(total in range(1, 7), "%s: %s" % [p[0], plan])
		# 한 칸 덜 줄이면 아직, 다 줄이면 떠남. 줄이는 동안 남은 칸이 하나씩 줄어듦
		var left := total
		for t in plan:
			for k in int(plan[t]):
				eq(o.sim.intruder_status(p[0]), "stay", "아직 머묾")
				_less(o, p[0], t, 1)
				left -= 1
				var now: Dictionary = o.sim.intruder_stay.plan(p[0], o.rl.counts(p[0]), p[1])
				eq(now.values().reduce(func(a, b): return a + b, 0), left, "남은 칸이 줄어듦")
		eq(o.sim.intruder_status(p[0]), "leaving", "다 줄이면 내일 떠남")
		eq(o.sim.intruder_why(p[0]), "땅이 바뀌었어요. 내일 아침이면 떠나요.", "떠난다는 글")
	return true


func test_땅을_바꾸면_스스로_떠나고_닷새는_안_옴() -> bool:
	var o := _setup()
	_board(o, "forest", {"clearing": 12})
	var Z := _in(o, "forest", "sika")
	Z.hardCame = true
	ok(o.sim.intruder_why("forest").begins_with("풀밭과 벤 자리가 많아요. ") and o.sim.intruder_why("forest").ends_with("칸 줄이면 스스로 떠나요."), o.sim.intruder_why("forest"))
	_board(o, "forest", {"clearing": 5})
	var m: float = o.st.S.money
	_morning(o, "forest")
	eq(Z.intruder, null, "떠남")
	eq(o.st.S.money, m, "돈이 들지 않음")
	ok(_news(o).contains("땅이 바뀌어 꽃사슴이 떠났어요."), _news(o))
	# 땅을 다시 치우치게 해도 닷새 동안은 안 옴
	_board(o, "forest", {"clearing": 12})
	var came := []
	for d in 40:
		_morning(o, "forest")
		if Z.intruder != null:
			came.append(d + 1)
			Z.intruder = null
	ok(came.size() > 0 and came[0] >= 5, "닷새 뒤부터 옴 %s" % [came])
	return true


func test_걷어_내기만_하면_이틀_뒤_또_오고_값이_오름() -> bool:
	var o := _setup()
	_board(o, "stream", {"weir": 9})
	var Z := _in(o, "stream", "bass")
	for want in [8, 12, 16, 20, 20]:
		eq(o.sim.intruder_cost("stream"), want, "걷어 내는 값")
		eq(o.sim.intruder_note("stream"), "땅이 그대로면 이틀 뒤 또 와요.", "누르기 전에 알림")
		var m: float = o.st.S.money
		var said: Dictionary = o.sim.fix_intruder("stream")
		eq(m - float(o.st.S.money), want, "그만큼 나감")
		eq(said.sub, "땅이 그대로면 이틀 뒤 또 와요.", "걷어 낸 뒤")
		_morning(o, "stream")
		eq(Z.intruder, null, "다음 날은 없음")
		_morning(o, "stream")
		ok(Z.intruder is Dictionary and Z.intruder.id == "bass" and int(Z.intruder.days) == 1, "이틀 뒤 꼭 다시 옴")
		ok(_news(o).contains("땅이 그대로라 배스가 또 왔어요."), _news(o))
	# 걷어 낸 사이에 땅을 바꾸면 오지 않고, 값이 처음으로
	o.sim.fix_intruder("stream")
	_board(o, "stream", {"weir": 3})
	_morning(o, "stream")
	_morning(o, "stream")
	eq(Z.intruder, null, "땅을 바꾸면 다시 오지 않음")
	ok(_news(o).contains("다시 오지 않았어요."), _news(o))
	_board(o, "stream", {"weir": 9})
	Z.intruder = {"id": "bass", "days": 1}
	eq(o.sim.intruder_cost("stream"), 8, "값이 처음으로")
	return true


func test_우연히_온_것과_길이_없는_판은_걷어_내면_끝() -> bool:
	var o := _setup()
	for want in [{"weir": 2}, {"weir": 19, "pool": 18}]:
		_board(o, "stream", want)
		var Z := _in(o, "stream", "bass")
		eq(o.sim.intruder_status("stream"), "chance", "걷어 내면 끝 %s" % [want])
		eq(o.sim.intruder_note("stream"), "", "다시 온다고 하지 않음")
		o.sim.fix_intruder("stream")
		ok(not (Z.get("intr") is Dictionary and Z.intr.back is Dictionary), "다시 오는 날이 없음")
	return true


func test_바닷가는_둘수록_뽑는_값이_오름() -> bool:
	var o := _setup()
	_board(o, "coast", {"mud": 20})
	var Z := _in(o, "coast", "spartina")
	for want in [8, 12, 16, 20, 20]:
		eq(o.sim.intruder_cost("coast"), want, "%d일째" % int(Z.intruder.days))
		eq(o.sim.intruder_note("coast") != "", want < 20, "더 오를 때만 알림")
		_morning(o, "coast")
	eq(o.sim.fix_intruder("coast").sub, "번지기 전에 뽑아서 다행이에요.", "뽑은 뒤")
	ok(not Z.has("intr"), "다시 오는 규칙이 없음")
	return true


func test_끄면_전과_같고_옛_저장도_열림() -> bool:
	ok(IntruderStay.is_on(), "이 판은 켬")
	Cfg.override({"intruderStay": false})
	ok(not IntruderStay.is_on() and IntruderLand.is_on(), "따로 끔")
	Cfg.reload()
	var off := _setup(false)
	_board(off, "stream", {"weir": 9})
	var Z: Dictionary = off.st.S.z.stream
	Z.intruder = {"id": "bass", "days": 3}
	eq([off.sim.intruder_cost("stream"), off.sim.intruder_note("stream"), off.sim.intruder_status("stream")], [8.0, "", ""], "값과 글이 그대로")
	eq(off.sim.intruder_why("stream"), "보가 많아 들어왔어요.", "까닭 글이 그대로")
	eq(off.sim.fix_intruder("stream").sub, "보를 줄이면 덜 와요.", "걷어 낸 뒤도 그대로")
	for d in 5:
		_morning(off, "stream")
	ok(not Z.has("intr") and (Z.intruder == null or not Z.intruder.has("stay")), "저장에 새 칸이 없음")
	# 전의 저장(칸이 없음)에 와 있던 불청객은 걷어 내면 끝
	var o := _setup()
	_board(o, "stream", {"weir": 9})
	var Y: Dictionary = o.st.S.z.stream
	Y.intruder = {"id": "bass", "days": 3}
	eq(o.sim.intruder_status("stream"), "chance", "옛 저장의 불청객")
	_morning(o, "stream")
	ok(Y.intruder is Dictionary, "열리고 이어 감")
	# 새 칸이 저장을 거쳐도 그대로
	Y.intruder = null
	Y.intr = {"k": 2, "quiet": 0, "back": {"id": "bass", "day": o.sim._day_no() + 1}, "news": null}
	o.st.S.z.stream = Num.parse_json(JSON.stringify(Y))
	_morning(o, "stream")
	ok(o.st.S.z.stream.intruder is Dictionary and o.sim.intruder_cost("stream") == 20.0, "저장을 거친 뒤에도 다시 옴")
	return true
