extends RefCounted
## 균형 모의와 금본 비교가 함께 쓰는 "모의 속 사람"(웹 판 game/demo/tools/balance_sim.js의 run).
## 화면 없이 규칙만 돌림. 자동 로드(Game)를 쓰지 않고 core의 클래스를 직접 만듦.
##
## 모의 속 사람이 하는 일: 손님은 돌려보내고, 불청객은 걷어 내고, 폐비닐과 흔적은 다 줍고,
## 하루의 네 때마다 보이는 이웃을 모두 바라보고, 가장 점수가 오르는 칸 바꾸기를 고름.
##   const Driver := preload("res://tools/golden/driver.gd")
##   var dr := Driver.new()
##   var out := dr.run("field", "diligent", 0, 84, true)          균형 모의(깃들면 14일 뒤 멈춤)
##   dr.run("field", "diligent", 0, 84, false, func(d, res): ...)  금본 비교(84일 다, 날마다 부름)

var content: Content
var store: Store
var rules: Rules
var sim: Sim
var CFG: Dictionary
## 하루를 마치고 잠들기 바로 앞에 부름(d). 일지 앞뒤 표가 씀
var at_night := Callable()
## 새 판을 만들고 첫 아침 앞에 부름(). 내 땅을 배우는 예보의 모의가 땅의 성격을 넣음
var at_start := Callable()
## 있으면 이 답이 참인 날(d)에만 흔적을 줍고 이웃을 바라봄. 없으면 날마다
var look_on := Callable()
## 있으면 이 답이 참일 때만 불청객을 걷어 냄(그 자리에서 땅을 바꿀 수도 있음). 없으면 늘
var fix_on := Callable()


## release: 구역 열림 스위치(Release). 없으면 모두 열림(웹 판과 같음)
func _init(release: Release = null) -> void:
	CFG = Cfg.d()
	content = Content.new()
	store = Store.new(content)
	store.disabled = true
	rules = Rules.new(content, store, FieldModel.shared())
	sim = Sim.new(content, store, rules)
	if release != null:
		sim.release = release


static func _max0(a: Array) -> float:
	var m := 0.0
	for v in a:
		m = maxf(m, v)
	return m


## policy: "diligent"(꾸준히), "light"(이틀에 한 번), "idle"(아무것도 안 함). on_day(d, 다음 아침의 답)은 하루가 끝날 때마다
## until(d)가 참이면 그날 뒤에 멈춤(첫 판의 균형 모의)
func run(zid: String, policy: String, seed: int, max_days: int, stop_early: bool, on_day: Callable = Callable(), until: Callable = Callable()) -> Dictionary:
	sim.hash_suffix = "#" + str(seed)  # 판마다 다른 운
	store.reset()
	var S := store.S
	S.started = true
	if Num.truthy(S.get("tut")):
		S.tut.done = true
	for z in content.zones:
		if S.z.has(z.id):
			S.z[z.id].open = z.id == zid
	S.zone = zid
	var z: Dictionary = content.zone(zid)
	var Z: Dictionary = S.z[zid]
	var hard: Array = z.species.filter(func(s): return s.tier == "hard").map(func(s): return s.id)
	if at_start.is_valid():
		at_start.call()
	sim.start_day()
	var out := {"arr": 0, "stay": 0, "settle": 0, "who": "", "chg": 0, "m7": 0, "m14": 0, "low": S.money}
	for d in range(1, max_days + 1):
		S = store.S
		Z = S.z[zid]
		if Num.truthy(Z.guest) and Z.guest.state == "waiting":
			sim.answer_guest(zid, false)
		if Num.truthy(Z.intruder) and (not fix_on.is_valid() or fix_on.call()):
			sim.fix_intruder(zid)
		# 웹 판 forEach와 같게: 처음 길이만큼, 그 자리에 있는 것만
		var n_trash: int = Z.trash.size()
		for i in n_trash:
			if i < Z.trash.size():
				sim.pick_trash(zid, i)
		var look: bool = not look_on.is_valid() or look_on.call(d)
		var n_tr: int = Z.traces.size() if look else 0
		for i in n_tr:
			if i < Z.traces.size():
				sim.find_trace(zid, i)
		for ph in CFG.phases if look else []:
			S.clock = sim.phase_start(ph.id) + 1
			for id in Z.here.keys():
				if sim.can_record(zid, id):
					sim.record(id)
				elif sim.visible(zid, id):
					sim.watched(id)
		for id in hard:
			if Z.here.has(id) and not Num.truthy(out.arr):
				out.arr = d
			if float(S.rec[id]) >= 2 and not Num.truthy(out.stay):
				out.stay = d
			if float(S.rec[id]) >= 3 and not Num.truthy(out.settle):
				out.settle = d
				out.who = id
		if d == 7:
			out.m7 = S.money
		if d == 14:
			out.m14 = S.money
		if stop_early and Num.truthy(out.settle) and d >= 14:
			break
		if policy != "idle" and (policy == "diligent" or d % 2 == 1):
			var cap := 6 if policy == "diligent" else 3
			for c in cap:
				var n0 := rules.counts(zid)
				var tg: Array = hard.filter(func(id): return not rules.silent(id))
				var val := func(n: Dictionary) -> float:
					return _max0(tg.map(func(id): return rules.score(id, n) + 0.6 * rules.stay_score(id, n, zid)))
				var best = null
				var base: float = val.call(n0)
				var seen := {}
				for key in Z.tiles.keys():
					var cur: String = Z.tiles[key]
					for t in z.paintTiles:
						var sk: String = cur + ">" + t.id
						if t.id == cur or seen.has(sk):
							continue
						seen[sk] = 1
						if z.tile[cur].fixed or sim.tile_cost(zid, t.id) > float(S.money):
							continue
						var n := n0.duplicate()
						n[cur] = float(n[cur]) - 1
						n[t.id] = float(n.get(t.id, 0)) + 1
						var gain: float = val.call(n) - base
						if gain > 1e-6 and (best == null or gain > best.g):
							best = {"g": gain, "key": key, "tool": {"t": "tile", "id": t.id}}
				if best == null:
					break
				var r := sim.apply(zid, best.key, best.tool)
				if not Num.truthy(r.get("ok")):
					break
				out.chg += 1
				out.low = minf(out.low, S.money)
		if at_night.is_valid():
			at_night.call(d)
		var st := sim.settlement() if on_day.is_valid() else {}
		var res := sim.next_morning()
		if res == "yearEnd":
			sim.new_year()
		if on_day.is_valid():
			on_day.call(d, res, st)
		if until.is_valid() and until.call(d):
			break
	out.money = store.S.money
	sim.hash_suffix = ""
	return out
