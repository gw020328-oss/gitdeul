class_name Sim
extends RefCounted
## 하루의 흐름과 게임 규칙(웹 판 sim.js. GD.sim).
## 아침에 누가 오는지, 편안함, 흔적, 돈, 불청객, 해 넘김, 구역이 열리고 완성되는 것까지.
## 화면은 여기서 하지 않음. 바뀐 것은 아래 signal로 알리고, Game이 같은 이름의 Bus 알림으로 넘김.
## 지금 판은 store.S(웹 판 GD.S). 저장은 store.save()와 store.save_now().
##
##   var sim := Sim.new(content, store, rules)
##   sim.start_day()                  아침(누가 왔는지 정함)
##   sim.tick(dt)                     시간이 흐름(초)
##   sim.apply("field", "0,0", {"t": "tile", "id": "marsh"})
##   sim.next_morning()               "morning" 또는 "yearEnd". yearEnd면 결산을 보인 뒤 new_year()

signal land(zone_id: String, keys: PackedStringArray, all: bool)
signal objects
signal actors
signal phase_changed(phase_id: String)
signal night_end
signal morning
signal year_end(summary: Dictionary)
signal zone_changed(zone_id: String)
signal watched_sp(species_id: String)
signal recorded(info: Dictionary)
signal traced(info: Dictionary)
## 구역 완성: 그 구역의 어려운 발길이 모두 깃듦(웹 판 record의 events {done}). 첫 판에서는 이 판의 맺음
signal zone_done(zone_id: String)

## 들녘의 이웃이 내려앉는 칸. 앞에 있는 것부터 찾음
const PLACE := {
	"crane": ["paddy", "marsh", "grass"], "stork": ["marsh", "paddy", "grass"], "swan": ["water"], "mallard": ["water", "marsh"],
	"wfgoose": ["paddy", "grass"], "beangoose": ["paddy", "marsh", "grass"], "kestrel": ["grass", "paddy"],
}
const GUEST_NEWS := {"field": "visitors_coming", "stream": "anglers_coming", "forest": "hikers_coming", "coast": "tourists_coming"}
const SMALL_NEWS := {"field": "straw_choice", "forest": "forage_choice", "coast": "clam_choice"}
const WARN_NEWS := {"stream": "strange_fish", "forest": "sika_sign", "coast": "strange_grass"}

var content: Content
var store: Store
var rules: Rules
var CFG: Dictionary

## 앉아 있으면 빨라짐
var speed := 1.0
var paused := false
## 개발용 빠르기(웹 판 SIM.devSpeed)
var dev_speed := 1.0
## 첫 아침 안내 동안 해가 지지 않게 붙드는 때(웹 판 SIM.clockMax). 음수면 없음
var clock_max := -1.0
## 균형 모의와 금본 비교에서 판마다 다른 운을 주려고 아침의 씨앗 글 뒤에 붙임(웹 판 balance_sim의 hashStr 덮어쓰기)
var hash_suffix := ""
## 이번에 내는 판의 설정(구역 열림 스위치). 처음은 모두 열림(웹 판과 같음). Game이 data/release.json을 넣음
var release: Release = null:
	set(v):
		release = v
		if v != null:
			v.all_done_fn = all_zones_done
## 불청객이 땅을 보고 오는 셈(GD-46). null이면 전의 규칙 그대로(웹 판, 금본). Game이 config의 intruderLand가 켜졌을 때 넣음
var intruder_land: IntruderLand = null
## 불청객이 땅을 바꿔야 떠나는 규칙(core/intruder_stay.gd). null이면 걷어 내면 끝
var intruder_stay: IntruderStay = null
## 어제의 소식(미리 알렸는가를 봄). start_day가 오늘을 비우기 앞에 남김
var _news_before: Variant = null
var _last_phase := ""


func _init(c: Content, st: Store, rl: Rules) -> void:
	content = c
	store = st
	rules = rl
	CFG = Cfg.d()
	release = Release.all_open()


func S() -> Dictionary:
	return store.S


func did() -> Dictionary:
	return store.S.today


func open_zones() -> Array:
	var s := S()
	return content.zones.filter(func(z): return z.ready and s.z.has(z.id) and s.z[z.id].open)


static func g(n: Dictionary, k: String) -> float:
	return float(n.get(k, 0.0))


static func _is_zero(v: Variant) -> bool:
	return typeof(v) in [TYPE_INT, TYPE_FLOAT] and v == 0


# ---------- 시간 ----------

func phase(clock: Variant = null) -> Dictionary:
	var t: float = float(S().clock if clock == null else clock) / float(CFG.dayLen)
	for p in CFG.phases:
		if t < float(p.until):
			return p
	return CFG.phases[-1]


func phase_start(id: String) -> float:
	var a := 0.0
	for p in CFG.phases:
		if p.id == id:
			return a * float(CFG.dayLen)
		a = p.until
	return 0.0


func can_sleep() -> bool:
	return float(S().clock) >= phase_start(CFG.sleepFrom)


func tick(dt: float) -> void:
	var s := S()
	if not Num.truthy(s.started) or paused:
		return
	var before: float = s.clock
	s.clock = minf(float(CFG.dayLen), before + dt * speed * dev_speed)
	if clock_max >= 0.0 and before <= clock_max:
		s.clock = minf(s.clock, clock_max)
	var ph: String = phase().id
	if ph != _last_phase:
		var first := _last_phase == ""
		_last_phase = ph
		if not first:
			phase_changed.emit(ph)
	if s.clock >= float(CFG.dayLen) and before < float(CFG.dayLen):
		night_end.emit()


func reset_phase() -> void:
	_last_phase = phase().id


# ---------- 단계 ----------

func stage(sp_id: String) -> int:
	var s := S()
	var c := float(s.comfort.get(sp_id, 0))
	if c >= float(CFG.comfort.settle):
		return 3 if settle_ok(sp_id) else 2
	if c >= float(CFG.comfort.stay):
		return 2
	return 1 if Num.truthy(s.met.get(sp_id)) else 0


# ---------- 깃듦 조건(GD-66) ----------

## 편안함이 다 차도 그 이웃의 조건 하나가 맞아야 깃듦. 조건과 숫자, 글, 근거, 출처는 이 자료 파일에만 있음(코드에 숫자 없음).
## 자료의 "on"이 false이면 아무것도 묻지 않고(지금 규칙과 글자까지 같음) 저장에도 새 열쇠를 두지 않음.
## 도감에 깃듦을 한 번 적은 뒤(rec 3)에는 조건을 다시 묻지 않음
const SETTLE_PATH := "res://data/content/settle_conditions.json"
## 시험과 찍기: true, false로 자료의 "on"을 덮음. null이면 자료대로
static var settle_force: Variant = null
static var _settle: Dictionary = {}


## { on, note, by: { 종 id: 조건 } }. 처음 부를 때 한 번 읽음
static func settle_data() -> Dictionary:
	if _settle.is_empty():
		var d: Variant = Cfg.read_json(SETTLE_PATH) if FileAccess.file_exists(SETTLE_PATH) else {}
		var by := {}
		var on := false
		var note := ""
		if d is Dictionary:
			on = d.get("on") == true
			note = str(d.get("note", ""))
			for o in d.get("species", []):
				if o is Dictionary and Num.truthy(o.get("id")):
					by[str(o.id)] = o
		_settle = {"on": on, "note": note, "by": by}
	return _settle


static func settle_on() -> bool:
	if settle_force != null:
		return bool(settle_force)
	return bool(settle_data().on)


## 조건이 세는 것의 지금 값. count: left 작은 벌이를 하지 않고 남긴 칸, item 그 아이템을 놓은 칸,
## adj next 칸과 맞닿은 tile 칸, calm 처음 만난 뒤(놀라게 했으면 그 뒤) 지난 날
func _settle_have(d: Dictionary, sp_id: String) -> float:
	var s := S()
	var zid := str(content.sp[sp_id].zone)
	if not s.z.has(zid):
		return 0.0
	match str(d.get("count", "")):
		"left":
			var n := rules.counts(zid)
			return g(n, "soldable") - g(n, "sold")
		"item":
			return g(rules.counts(zid), "@" + str(d.get("item", "")))
		"adj":
			var tiles: Dictionary = s.z[zid].tiles
			var a := str(d.get("tile", ""))
			var b := str(d.get("next", ""))
			var k := 0.0
			for key in tiles:
				if tiles[key] == a and Hex.neighbors(key).any(func(nb): return tiles.get(nb, "") == b):
					k += 1.0
			return k
		"calm":
			var from: Variant = Num.or_(s, "calmFrom", {}).get(sp_id, s.firstDay.get(sp_id))
			if from is Dictionary and from.has("y") and from.has("d"):
				var yd := float(CFG.yearDays)
				return maxf(0.0, (float(s.year) - float(from.y)) * yd + float(s.day) - float(from.d))
	return 0.0


## 화면이 읽는 조건. 조건이 없는 이웃이거나 꺼져 있으면 {}.
## { id, count, mark, icon, what, unit, need, have, ok, done, wait, why, basis, sources, note }. done 은 이미 깃듦을 적은 뒤,
## wait 는 편안함은 다 찼는데 조건만 남은 때
func settle_need(sp_id: String) -> Dictionary:
	if not settle_on() or not content.sp.has(sp_id):
		return {}
	var d: Variant = settle_data().by.get(sp_id)
	if not (d is Dictionary):
		return {}
	var need := float(d.get("need", 0))
	var have := _settle_have(d, sp_id)
	var done: bool = float(S().rec.get(sp_id, 0)) >= 3
	var met: bool = done or have >= need
	var full: bool = float(S().comfort.get(sp_id, 0)) >= float(CFG.comfort.settle)
	return {"id": sp_id, "wait": full and not met, "count": str(d.get("count", "")), "mark": str(d.get("mark", "cell")), "icon": str(d.get("icon", "")),
		"what": str(d.get("what", "")), "unit": str(d.get("unit", "")), "need": need, "have": have, "ok": met, "done": done,
		"why": str(d.get("why", "")), "basis": str(d.get("basis", "literature")), "sources": d.get("sources", []), "note": str(settle_data().note)}


func settle_ok(sp_id: String) -> bool:
	if not settle_on():
		return true
	var d: Variant = settle_data().by.get(sp_id)
	if not (d is Dictionary) or not content.sp.has(sp_id):
		return true
	if float(S().rec.get(sp_id, 0)) >= 3:
		return true
	return _settle_have(d, sp_id) >= float(d.get("need", 0))


## 놀라게 한 날을 적어 둠(날 수를 세는 조건의 이웃만, 켜져 있을 때만). 옛 저장에는 이 열쇠가 없고, 그때는 처음 만난 날부터 셈
func _settle_spooked(sp_id: String) -> void:
	if not settle_on():
		return
	var d: Variant = settle_data().by.get(sp_id)
	if not (d is Dictionary) or str(d.get("count", "")) != "calm":
		return
	var s := S()
	if not s.has("calmFrom"):
		s.calmFrom = {}
	s.calmFrom[sp_id] = {"y": s.year, "d": s.day}


## 지금 이 이웃을 볼 수 있는가: 와 있고, 자리를 비키지 않았고, 지금이 나오는 때이고, 숨는 이웃이면 이미 만난 뒤여야 함
func visible(zone_id: String, sp_id: String) -> bool:
	var Z = S().z.get(zone_id)
	var h = Z.here.get(sp_id) if Z != null else null
	if h == null or Num.truthy(h.get("away")):
		return false
	var sp: Dictionary = content.sp[sp_id]
	if not phase().id in sp.dayPart:
		return false
	if Num.truthy(sp.hidden) and not Num.truthy(S().rec.get(sp_id)):
		return false
	return true


func can_record(zone_id: String, sp_id: String) -> bool:
	var s := S()
	return visible(zone_id, sp_id) and float(s.rec[sp_id]) < stage(sp_id) and not Num.truthy(s.today.recToday.get(sp_id))


# ---------- 오늘 한 일 적기 ----------

static func fresh_today() -> Dictionary:
	return {"lv0": {}, "paint": {}, "item": {}, "sold": 0, "soldMoney": 0, "trash": 0, "traces": [], "recs": [], "watched": {}, "spooked": {}, "dug": {}, "recToday": {}, "guest": {}, "guestHit": {}, "fixed": [], "expand": [], "decor": 0, "news": [], "came": {}, "income": null, "back": []}


func tally(k: String, n: float = 1) -> void:
	var s := S()
	if not Num.truthy(s.get("tally")):
		s.tally = {}
	s.tally[k] = s.tally.get(k, 0) + n


# ---------- 아침: 누가 왔는지 정함 ----------

static func _cells_of(Z: Dictionary, ids: Array, used: Dictionary) -> Array:
	var out := []
	for k in Z.tiles:
		if Z.tiles[k] in ids and not used.has(k):
			out.append(k)
	return out


func pick_cell(z: Dictionary, Z: Dictionary, sp: Dictionary, r: Rng, used: Dictionary) -> Variant:
	var order: Array
	if PLACE.has(sp.id):
		order = PLACE[sp.id]
	else:
		order = sp.likes.map(func(l): return l.tile).filter(func(id): return z.tile.has(id))
	# 물고기는 물이 있는 칸에만 놓음. 좋아하는 칸 가운데 물이 없으면 구역의 물 칸 아무 데나
	if sp.kind == "fish":
		var wl := content.vis_wl() - 0.03
		var wet := func(id): return content.vis_h(id) < wl
		order = order.filter(wet)
		if order.is_empty():
			order = z.tiles.map(func(t): return t.id).filter(wet)
		if order.is_empty():
			return null
	# 걷기 시작하는 자리(집 곁) 가까이에는 내려앉지 않음. 다른 칸이 없을 때만 앉음
	var sp0 = Hex.parse(z.cfg.spawn) if Num.truthy(z.cfg.get("spawn")) else null
	var far := func(k):
		if sp0 == null:
			return true
		var p := Hex.parse(k)
		return Hex.dist(p.x - sp0.x, p.y - sp0.y) >= 2
	for id in order:
		var c := _cells_of(Z, [id], used)
		var cf := c.filter(far)
		if cf.size() > 0:
			c = cf
		if id == "paddy" and (sp.id == "crane" or sp.id == "stork"):
			var wet := c.filter(func(k): return Num.truthy(Z.items.get(k)) and Num.truthy(Z.items[k].get("watergate")))
			if wet.size() > 0 and r.next() < 0.6:
				c = wet
		if id == "water":
			var inner := c.filter(func(k): return Hex.neighbors(k).filter(func(nk): return Z.tiles.get(nk) == "water").size() >= 2)
			if inner.size() > 0:
				c = inner
		if c.size() > 0:
			var k: String = c[r.index(c.size())]
			used[k] = 1
			return k
	if PLACE.has(sp.id):
		return null  # 들녘의 이웃은 맞는 칸이 없으면 내려앉지 못함
	# 좋아하는 칸이 다 찼으면 다른 이웃과 같은 칸을 씀(물고기가 뭍에 놓이지 않게)
	for id in order:
		var c := _cells_of(Z, [id], {})
		if c.size() > 0:
			return c[r.index(c.size())]
	var any := []
	for k in Z.tiles:
		var t = z.tile.get(Z.tiles[k])
		if not used.has(k) and t != null and not t.money and not t.fixed and not Num.truthy(t.get("decor")):
			any.append(k)
	if any.is_empty():
		return null
	var k2: String = any[r.index(any.size())]
	used[k2] = 1
	return k2


## 칸 안의 한 자리(흔적, 폐비닐). [x, z]
func spot_in(key: String, r: Rng, spread: float = 0.55) -> Array:
	var p := Hex.parse(key)
	var c := Hex.center_f(p.x, p.y)
	var a := r.next() * 6.283
	var d := r.next() * Hex.R() * spread
	return [c[0] + JsMath.cos_(a) * d, c[1] + JsMath.sin_(a) * d]  # 웹 판과 끝자리까지 같은 사인, 코사인


func arrive(z: Dictionary, force: bool = false, ensure: Variant = null) -> Array:
	var s := S()
	var Z: Dictionary = s.z[z.id]
	var n := rules.counts(z.id)
	var unk := rules.unknown(z.id, n)
	var keys: Array = Z.tiles.keys()
	keys.sort()
	var sig := ""
	for k in keys:
		sig += Z.tiles[k][0]
	sig += "|" + Num.js_str(s.year) + "-" + Num.js_str(s.day) + "|" + z.id
	var r := Rng.new(Num.hash_str(sig + hash_suffix))
	var used := {}
	var came := []
	Z.here = {}
	Z.traces = []
	Z.trash = []
	Z.guest = null
	LandLearn.begin_zone(s, z.id)
	for sp in z.species:
		if sp.stub:
			continue
		var sc := rules.score(sp.id, n)
		var L := 0 if unk else rules.level(sc)
		var roll := r.next()
		var tr := r.next()
		var p: float = CFG.arriveP[sp.tier][L]
		# 이 땅의 성격(core/land_learn.gd). 저장에 성격이 없으면 p는 그대로임
		var learn: bool = LandLearn.active(s) and not force and not (ensure != null and sp.id in ensure) and _land_counts(z, Z, sp, n, unk, used)
		p = LandLearn.shift(p, LandLearn.bias_of(s, sp.id))
		if stage(sp.id) >= 2 and L >= 1:
			p = maxf(p, float(CFG.returnP))
			learn = false
		if learn:
			LandLearn.note(s, z.id, sp.id, L, roll < p)
		if force or roll < p or (ensure != null and sp.id in ensure):
			var cell = pick_cell(z, Z, sp, r, used)
			if cell != null:
				Z.here[sp.id] = {"cell": cell}
				if not Num.truthy(s.met.get(sp.id)):
					s.met[sp.id] = true
					s.firstDay[sp.id] = {"y": s.year, "d": s.day, "t": (s.tally.duplicate() if Num.truthy(s.get("tally")) else {})}
				if sp.tier == "hard":
					Z.hardCame = true
				came.append(sp.id)
				continue
		# 다녀간 흔적: 가능성이 보통 이상인데 오늘 머물지 않았음(빈도는 게임 규칙)
		if L >= 1 and sp.traces.size() > 0 and tr < float(CFG.trace.passedP) and Z.traces.size() < float(CFG.trace.max):
			var cell2 = pick_cell(z, Z, sp, r, {})
			if cell2 != null:
				var p2 := spot_in(cell2, r)
				Z.traces.append({"sp": sp.id, "type": "passed", "what": r.pick(sp.traces), "cell": cell2, "x": p2[0], "z": p2[1], "found": false})
	# 숨은 이웃의 흔적: 와 있지만 낮에 잘 보이지 않음
	for id in came:
		var sp: Dictionary = content.sp[id]
		if (Num.truthy(sp.hidden) and not Num.truthy(s.rec.get(id))) or not "day" in sp.dayPart:
			var cell: String = Z.here[id].cell
			var p2 := spot_in(cell, r)
			var what: String = "sound" if id == "scopsowl" else (r.pick(sp.traces) if sp.traces.size() > 0 else "sound")
			Z.traces.append({"sp": id, "type": "hidden", "what": what, "cell": cell, "x": p2[0], "z": p2[1], "found": false})
	# 폐비닐
	if Num.truthy(z.cfg.get("trash")):
		var land_cells := []
		for k in Z.tiles:
			if not Z.tiles[k] in ["water", "house", "greenhouse", "pavilion"] and not used.has(k):
				land_cells.append(k)
		var i := 0
		while i < float(CFG.trashPerDay) and land_cells.size() > 0:
			var k: String = land_cells.pop_at(r.index(land_cells.size()))
			var p2 := spot_in(k, r, 0.5)
			Z.trash.append({"cell": k, "x": p2[0], "z": p2[1], "got": false})
			i += 1
	# 손님과 불청객: 첫 어려운 발길이 온 뒤에만 나타남
	var gid = z.earn.guest.get("id") if Num.truthy(z.earn.get("guest")) else null
	var iid = z.intruder.get("id") if Num.truthy(z.get("intruder")) else null
	# 땅이 바뀌어 떠나거나, 걷어 낸 뒤 다시 옴(난수를 쓰지 않음)
	var no_new: bool = intruder_stay != null and not force and intruder_stay.morning(z.id, Z, n, _day_no())
	if Num.truthy(Z.hardCame) and came.size() > 0 and not force:
		var g_need = z.earn.guest.get("needs") if Num.truthy(gid) else null
		if Num.truthy(gid) and (not Num.truthy(g_need) or g(n, g_need) > 0) and r.next() < float(z.earn.guest.get("p", CFG.guestP)):
			Z.guest = {"state": "waiting"}
		if Num.truthy(iid) and iid != gid and not Num.truthy(Z.intruder) and not no_new:
			var money := 0.0
			for t in z.tiles:
				if t.money:
					money += g(n, t.id)
			var mo = z.intruder.get("more")
			var more := 1.0 + Rules.over_part(mo.weight, g(n, mo.tile)) if Num.truthy(mo) else 1.0
			var by_land: bool = intruder_land != null and intruder_land.has(z.id)
			if by_land:
				more = intruder_land.chance_factor(z.id, n, IntruderLand.told_in(_news_before, WARN_NEWS.get(z.id, "")))
			if r.next() < float(CFG.intruderP) * (1.0 if money != 0 else 0.4) * more:
				var ids := []
				for x in content.base.intruderTable:
					if x[2] == z.id and x[3] != "person":
						ids.append(x[0])
				if by_land:
					Z.intruder = {"id": intruder_land.pick(z.id, n, r), "days": 0}
					intruder_land.came(z.id, n, Z.intruder.id, _day_no())
					if intruder_stay != null:
						intruder_stay.arrived(z.id, Z, n)
				else:
					Z.intruder = {"id": r.pick(ids) if ids.size() > 0 else iid, "days": 0}
	if Num.truthy(Z.intruder):
		Z.intruder.days += 1
	did().came[z.id] = came
	return came


## 오늘 이 이웃이 왔는가를 땅의 성격을 알아 가는 증거로 쳐도 되는가: 예보가 "모름"이 아니고 앉을 칸이 있음
func _land_counts(z: Dictionary, Z: Dictionary, sp: Dictionary, n: Dictionary, unk: bool, used: Dictionary) -> bool:
	if unk or not LandLearn.has_bias(sp) or rules.silent(sp.id) or rules.unknown_sp(sp.id, n):
		return false
	if PLACE.has(sp.id):
		return not _cells_of(Z, PLACE[sp.id], used).is_empty()
	if sp.kind == "fish":
		var wl := content.vis_wl() - 0.03
		return Z.tiles.values().any(func(id): return content.vis_h(id) < wl)
	return true


func levels(zone_id: String) -> Dictionary:
	var z: Dictionary = content.zone(zone_id)
	var n := rules.counts(zone_id)
	var unk := rules.unknown(zone_id, n)
	var o := {}
	for sp in z.species:
		if not sp.stub:
			o[sp.id] = 0 if unk else rules.level(rules.score(sp.id, n))
	return o


func income(extra: Dictionary = {}) -> Dictionary:
	var s := S()
	var I: Dictionary = CFG.income
	var inc := {"base": I.base, "big": 0, "stay": 0, "crop": Num.or_(extra, "crop", 0)}
	for z in open_zones():
		var Z: Dictionary = s.z[z.id]
		var n := rules.counts(z.id)
		for t in z.tiles:
			if t.money:
				inc.big += float(I.big) * g(n, t.id)
		for sp in z.hard:
			if Z.here.has(sp.id):
				var st := stage(sp.id)
				if st == 3:
					inc.stay += float(I.settle)
				elif st == 2:
					inc.stay += float(I.stay)
	inc.sum = inc.base + inc.big + inc.stay + inc.crop
	s.money += inc.sum
	return inc


## 오늘의 소식: 그날의 땅과 이웃의 상태에서 만듦. 글은 자료(news.json)의 것을 먼저 쓰고, 없으면 바탕 글
func make_news() -> Array:
	var s := S()
	var zid: String = s.zone
	var Z: Dictionary = s.z[zid]
	var z: Dictionary = content.zone(zid)
	var out := []
	var n := rules.counts(zid)
	var add := func(ids):
		var t := content.news_text(ids, zid)
		if t != "" and not out.any(func(o): return o.text == t):
			out.append({"id": ids[0] if typeof(ids) == TYPE_ARRAY else ids, "text": t})
	var passed: Array = Z.traces.filter(func(t): return t.type == "passed")
	var hidden: Array = Z.traces.filter(func(t): return t.type == "hidden")
	var money := 0.0
	for t in z.tiles:
		if t.money:
			money += g(n, t.id)
	var day := int(s.day)
	var lv: Dictionary = did().lv0.get(zid, {})
	var land_news := LandLearn.news_line(s, z)
	if land_news != "":
		out.append({"id": "land_learn", "text": land_news})
	if Num.truthy(Z.guest):
		add.call([GUEST_NEWS.get(zid), "guest"])
	var stay_news := intruder_stay.news_text(Z, _day_no()) if intruder_stay != null else ""
	if stay_news != "":
		out.append({"id": "intruder" if Num.truthy(Z.intruder) else "intruder_left", "text": stay_news})
	elif Num.truthy(Z.intruder):
		add.call("intruder")
	var by_land: bool = intruder_land != null and intruder_land.has(zid)
	if by_land and Num.truthy(Z.hardCame) and not Num.truthy(Z.intruder) and intruder_land.is_high(zid, n):
		out.append({"id": WARN_NEWS[zid], "text": intruder_land.warn_text(zid, n)})
	if z.species.any(func(sp): return stage(sp.id) == 3 and Z.here.has(sp.id) and float(s.rec[sp.id]) < 3):
		add.call("settled")
	if passed.any(func(t): return t.sp == "otter"):
		add.call("otter_dropping")
	if passed.any(func(t): return t.sp == "goral"):
		add.call("goral_dropping")
	if passed.size() > 0:
		add.call(["footprint", "trace_near", "passed"])
	if Z.here.has("scopsowl"):
		add.call("owl_sound")
	if hidden.size() > 0:
		add.call(["hidden_near", "hidden"])
	if Z.trash.size() > 0:
		add.call(["vinyl", "trash"])
	if not by_land and Num.truthy(Z.hardCame) and not Num.truthy(Z.intruder) and money != 0 and WARN_NEWS.has(zid) and day % 2 == 0:
		add.call(WARN_NEWS[zid])
	if zid == "stream" and day == 1:
		add.call("spawn_season")
	if zid == "stream" and Num.truthy(n.get("weir")):
		add.call("water_pooling")
	if zid == "coast" and day % 2 == 1:
		add.call("low_tide")
	if zid == "coast" and Num.truthy(n.get("@sandfence")):
		add.call("dune_grows")
	if zid == "field" and g(n, "paddy") > g(n, "@watergate") and ["crane", "stork"].any(func(id): return _is_zero(lv.get(id))) and day % 3 == 2:
		add.call("watergate_hint")
	if SMALL_NEWS.has(zid) and g(n, "soldable") > g(n, "sold") and day % 3 == 1:
		add.call(SMALL_NEWS[zid])
	if Num.truthy(s.get("watchedYesterday")):
		add.call("calm_far")
	if z.species.any(func(sp): return Z.here.has(sp.id) and stage(sp.id) == 2):
		add.call("stay")
	if z.species.any(func(sp): return Z.here.has(sp.id) and float(s.rec[sp.id]) < stage(sp.id)):
		add.call("dex")
	if z.species.any(func(sp): return _num_eq(lv.get(sp.id), 1) and not Z.here.has(sp.id)):
		add.call("near")
	if float(s.day) == float(CFG.yearDays):
		add.call("lastday")
	if out.is_empty():
		add.call("quiet")
	return out.slice(0, 3)


static func _num_eq(v: Variant, x: float) -> bool:
	return typeof(v) in [TYPE_INT, TYPE_FLOAT] and v == x


func start_day(opt: Dictionary = {}) -> void:
	var s := S()
	_news_before = s.today.get("news") if s.get("today") is Dictionary else null
	LandLearn.close_day(s)
	s.today = fresh_today()
	s.clock = 0
	speed = 1.0
	_last_phase = "dawn"
	for z in open_zones():
		arrive(z, Num.truthy(opt.get("force")), opt.get("ensure"))
		did().lv0[z.id] = levels(z.id)
	# 깃든 자리로 돌아온 이웃
	for z in open_zones():
		for sp in z.species:
			var nm = s.names.get(sp.id)
			var h = s.z[z.id].here.get(sp.id)
			if Num.truthy(nm) and h != null and Num.truthy(s.z[z.id].tiles.get(nm.cell)):
				h.cell = nm.cell
				did().back.append(sp.id)
	did().income = income(opt)
	did().news = make_news()
	did().money0 = s.money
	_save_now()
	morning.emit()


# ---------- 하루의 끝: 편안함을 셈함 ----------

## 구역마다 놓는 것(zone_decor.json)을 고를 때 늘 붙는 말
const DECOR_NOTE := "이웃의 예보와는 상관이 없어요."


## 그 구역의 놓는 것이 이 땅에 놓일 수 있는가
func decor_fits(z: Dictionary, def: Dictionary, tile_id: String) -> bool:
	var t: Dictionary = z.tile.get(tile_id, {})
	if Num.truthy(t.get("fixed")):
		return false
	# 돈 되는 칸은 이름을 적은 것만("*"에는 들지 않음)
	return tile_id in def.placeOn or ("*" in def.placeOn and not Num.truthy(t.get("money")))


## 서식지 요소의 효과가 켜져 있는가(config.json decorEffect)
func decor_on(def: Dictionary) -> bool:
	return def.kind == "habitat" and Num.truthy(CFG.get("decorEffect", {}).get(def.get("effectOf", def.id), true))


## 놓는 것 하나의 풀이. 효과를 꺼 둔 것은 편안해진다고 적지 않음
func decor_desc(def: Dictionary) -> String:
	return str(def.does) + ". " + (("가까이 머무는 이웃이 조금 더 편안해져요. " + (str(def.note) + ". " if def.has("note") else "")) if decor_on(def) else (str(def.note) + ". " if def.kind == "decor" and def.has("note") else "")) + DECOR_NOTE


func decor_where(z: Dictionary, def: Dictionary) -> String:
	if "*" in def.placeOn:
		return "아무 칸"
	return ", ".join(def.placeOn.map(func(id): return str(z.tile[id].name) if z.tile.has(id) else str(id)))


## 서식지 요소가 이웃 하나에게 주는 하루 편안함(설계 1장: 이웃이 와 있고, 그 자리에서 두 칸 안이면 +2, 둘 넘게 놓아도 +3까지).
## 오는가(예보)에는 넣지 않음. config.json decorEffect 에서 요소마다 끔
func decor_comfort(z: Dictionary, Z: Dictionary, sp_id: String) -> float:
	if not Z.here.has(sp_id) or not Z.has("decor"):
		return 0.0
	var at: String = str(Z.here[sp_id].get("cell", ""))
	if at == "":
		return 0.0
	var DC: Dictionary = CFG.get("decorComfort", {"each": 2, "max": 3, "near": 2})
	var a := Hex.parse(at)
	var houses: Array = Z.tiles.keys().filter(func(k): return Z.tiles[k] == "house")
	var sum := 0.0
	for k in Z.decor:
		var def = z.get("decorBy", {}).get(Z.decor[k])
		if def == null or not sp_id in def.get("helps", []) or not decor_on(def):
			continue
		if def.has("notWithItem") and Num.truthy(Z.items.get(k, {}).get(def.notWithItem)):
			continue
		if def.has("notNear") and Hex.neighbors(k).any(func(nb): return Z.tiles.get(nb) == def.notNear):
			continue
		var b := Hex.parse(k)
		if Hex.dist(a.x - b.x, a.y - b.y) > float(DC.near):
			continue
		if def.has("farFromHouse") and houses.any(func(h):
				var c := Hex.parse(h)
				return Hex.dist(c.x - b.x, c.y - b.y) <= float(def.farFromHouse)):
			continue
		sum += float(def.get("each", DC.each))
	return minf(sum, float(DC.max))


func account() -> Dictionary:
	var s := S()
	var C: Dictionary = CFG.comfort
	var T := did()
	var log := {}
	for z in open_zones():
		var Z: Dictionary = s.z[z.id]
		var n := rules.counts(z.id)
		var care := rules.care(z.id, n)
		var care_pts := 0.0
		for i in z.items:
			if i.id != "watergate" and g(n, "@" + i.id) > 0:
				care_pts += float(C[i.id]) if C.has(i.id) else 2.0
		if g(n, "soldable") >= 2 and care.foodLeft >= 0.7:
			care_pts += float(C.food)
		care_pts = minf(float(C.careMax), care_pts)
		var guarded := g(n, "@sign") + g(n, "@blind") > 0
		var hit := float(T.guestHit.get(z.id, 0))
		if Num.truthy(Z.guest) and Z.guest.state == "waiting":
			hit += 2.0 if guarded else float(C.intruderLeft)
		if Num.truthy(Z.intruder):
			hit += float(C.intruderLeft)
		for sp in z.species:
			if sp.stub:
				continue
			var c0 := float(s.comfort.get(sp.id, 0))
			var c1 := c0
			if Z.here.has(sp.id):
				var SL := rules.level(rules.stay_score(sp.id, n, z.id))
				var gain: float = float(C.stayGain[SL]) + (float(C.watched) if Num.truthy(T.watched.get(sp.id)) else 0.0) + care_pts + decor_comfort(z, Z, sp.id) - (float(C.spooked) if Num.truthy(T.spooked.get(sp.id)) else 0.0) - (float(C.dug) if Num.truthy(T.dug.get(sp.id)) else 0.0) - hit
				c1 = maxf(0.0, minf(100.0, c0 + gain))
			elif c0 > 0:
				c1 = floorf(c0 / 2.0) if rules.level(rules.score(sp.id, n)) == 0 else maxf(0.0, c0 - float(C.awayDrop))
			s.comfort[sp.id] = c1
			log[sp.id] = [c0, c1]
	return log


## 취침을 누르면 뜨는 오늘의 결산. { rows: [[무엇, 그래서]], tomorrow: [...], money, moneyDelta }
func settlement() -> Dictionary:
	var s := S()
	var T := did()
	var rows := []
	var name_of := func(zid, id):
		var z: Dictionary = content.zone(zid)
		if z.tile.has(id):
			return z.tile[id].name
		if z.item.has(id):
			return z.item[id].name
		return id
	var lv_word := func(zid, changed: Callable):
		# 그 일을 하지 않았다면 가능성이 어땠을지와 견줌
		var z: Dictionary = content.zone(zid)
		var n := rules.counts(zid)
		var m: Dictionary = changed.call(n.duplicate())
		var up := []
		var down := []
		for sp in z.species:
			if sp.stub:
				continue
			var a := rules.level(rules.score(sp.id, m))
			var b := rules.level(rules.score(sp.id, n))
			if b > a:
				up.append(sp.name)
			elif b < a:
				down.append(sp.name)
		var parts := PackedStringArray()
		if up.size() > 0:
			parts.append("내일 " + Text.join_names(up) + " 예보가 오름")
		if down.size() > 0:
			parts.append(Text.join_names(down) + " 예보가 내림")
		var j := ". ".join(parts)
		return j if j != "" else "예보는 그대로임"
	var by_to := {}
	for k in T.paint:
		var p: PackedStringArray = k.split("|")
		var bk: String = p[0] + "|" + p[2]
		if not by_to.has(bk):
			by_to[bk] = []
		by_to[bk].append([p[1], T.paint[k]])
	for k in by_to:
		var p: PackedStringArray = k.split("|")
		var zid := p[0]
		var to := p[1]
		var cnt := 0.0
		for q in by_to[k]:
			cnt += float(q[1])
		var z: Dictionary = content.zone(zid)
		var t = z.tile.get(to)
		var is_money: bool = t != null and t.money
		var lst: Array = by_to[k]
		var undo := func(m: Dictionary) -> Dictionary:
			for q in lst:
				m[to] = g(m, to) - float(q[1])
				m[q[0]] = g(m, q[0]) + float(q[1])
			return m
		var word: String = lv_word.call(zid, undo)
		rows.append([name_of.call(zid, to) + " " + Num.js_str(cnt) + "칸 " + ("설치" if is_money else "조성"), word + (". 매일 돈이 들어옴" if is_money else "")])
	for k in T.item:
		var p: PackedStringArray = k.split("|")
		var zid := p[0]
		var id := p[1]
		var c := float(T.item[k])
		if c == 0:
			continue
		var care := id != "watergate"
		var why_s: String
		if care:
			why_s = "와 있는 이웃이 더 편히 머묾" if c > 0 else "돌봄이 줄어듦"
		else:
			var undo := func(m: Dictionary) -> Dictionary:
				m["@" + id] = g(m, "@" + id) - c
				return m
			why_s = lv_word.call(zid, undo)
		rows.append([name_of.call(zid, id) + " " + Num.js_str(absf(c)) + "개 " + ("설치" if c > 0 else "거둠"), why_s])
	if Num.truthy(T.sold):
		rows.append(["작은 벌이 " + Num.js_str(T.sold) + "칸", "돈 +" + Num.js_str(T.soldMoney) + ". 이웃의 먹이가 줄어듦"])
	var watched_names := []
	for id in T.watched:
		if content.sp.has(id):
			watched_names.append(content.sp[id].name)
	if watched_names.size() > 0:
		rows.append([Text.join_names(watched_names) + " 관찰", "편안함이 오름"])
	for r in T.recs:
		rows.append([content.sp[r.sp].name + "의 " + content.words.STG[int(r.k)] + "을 도감에 적음", "돈 +" + Num.js_str(CFG.income.record[int(r.k) - 1])])
	if T.traces.size() > 0:
		var uniq := []
		for id in T.traces:
			if not id in uniq:
				uniq.append(id)
		rows.append(["흔적 " + str(T.traces.size()) + "개 찾음", "예보가 " + Text.join_names(uniq.map(func(id): return content.sp[id].name)) + "에 대해 더 자세히 말해 줌"])
	if Num.truthy(T.trash):
		rows.append(["폐비닐 " + Num.js_str(T.trash) + "개 주움", "돈 +" + Num.js_str(float(T.trash) * float(CFG.income.trash)) + ". 와 있는 이웃의 편안함이 오름"])
	for zid in T.guest:
		var taken: bool = T.guest[zid] == "taken"
		rows.append(["손님을 받음" if taken else "손님을 돌려보냄", "돈 +" + Num.js_str(CFG.income.guest) + ". 편안함이 깎임" if taken else "이웃이 조용히 지냄"])
	for z in open_zones():
		var Z: Dictionary = s.z[z.id]
		if Num.truthy(Z.guest) and Z.guest.state == "waiting":
			rows.append(["구경꾼을 내버려 둠", "이웃의 편안함이 깎임"])
		if Num.truthy(Z.intruder):
			rows.append([Text.josa(content.intruder[Z.intruder.id].name, "을/를") + " 내버려 둠", "이웃의 편안함이 깎임"])
	for id in T.fixed:
		rows.append([Text.josa(content.intruder[id].name, "을/를") + " 걷어 냄", "이웃이 다시 편히 지냄"])
	for id in T.spooked:
		if content.sp.has(id):
			rows.append([Text.josa(content.sp[id].name, "을/를") + " 놀라게 함", "편안함이 깎임"])
	for id in T.dug:
		if content.sp.has(id):
			rows.append([Text.josa(content.sp[id].name, "이/가") + " 머무는 칸을 바꿈", "편안함이 깎임"])
	for zid in T.expand:
		rows.append([content.zone(zid).name + "의 땅을 넓힘", "가꿀 칸이 늘어남"])
	if Num.truthy(T.decor):
		rows.append(["꾸밈 " + Num.js_str(T.decor) + "개", "보호구역의 모습이 달라짐"])
	if Num.truthy(T.get("journal")):
		rows.append(["관찰 일지를 씀", "돈 +" + Num.js_str(T.journal)])
	# 흔적 조사(core/survey.gd): 탐조대나 집에서 낸 날에만 생김(금본의 사람은 내지 않으므로 줄이 같음)
	if Num.truthy(T.get("surveyN")):
		rows.append(["조사 기록 " + Num.js_str(T.surveyN) + "장을 냄", "돈 +" + Num.js_str(T.get("survey", 0))])
	# 내일의 가능성
	var tomorrow := []
	for z in open_zones():
		var n := rules.counts(z.id)
		var unk := rules.unknown(z.id, n)
		var lv0: Dictionary = T.lv0.get(z.id, {})
		for sp in z.species:
			if sp.stub:
				continue
			var sil := rules.silent(sp.id) or unk
			tomorrow.append({"zone": z.id, "sp": sp.id, "lv": 0 if unk else rules.level(rules.score(sp.id, n)), "lv0": Num.or_(lv0, sp.id, 0),
				"stay": rules.level(rules.stay_score(sp.id, n, z.id)), "silent": sil, "here": s.z[z.id].here.has(sp.id), "stage": stage(sp.id), "comfort": s.comfort.get(sp.id)})
	return {"rows": rows, "tomorrow": tomorrow, "money": s.money, "moneyDelta": float(s.money) - float(Num.or_(T, "money0", s.money))}


# ---------- 다음 아침, 해 넘김 ----------

func next_morning(opt: Dictionary = {}) -> String:
	var s := S()
	s.watchedYesterday = did().watched.size() > 0
	account()
	s.day += 1
	if float(s.day) > float(CFG.yearDays) and not Num.truthy(opt.get("force")):
		for z in open_zones():
			var Z: Dictionary = s.z[z.id]
			Z.here = {}
			Z.traces = []
			Z.trash = []
			Z.guest = null
		actors.emit()
		year_end.emit(year_summary())
		return "yearEnd"
	start_day(opt)
	return "morning"


func year_summary() -> Dictionary:
	var s := S()
	var rows := []
	for z in open_zones():
		for sp in z.species:
			if sp.stub:
				continue
			var st := stage(sp.id)
			if st != 0 or Num.truthy(s.rec.get(sp.id)):
				rows.append({"zone": z.id, "sp": sp.id, "stage": st, "rec": s.rec.get(sp.id)})
	var crop := 0.0
	for z in open_zones():
		var n := rules.counts(z.id)
		for id in z.cropOn:
			crop += float(CFG.income.crop) * g(n, id)
	var names := []
	for id in s.names:
		names.append({"sp": id, "name": s.names[id].name})
	return {"year": s.year, "rows": rows, "crop": crop, "money": s.money, "names": names}


func new_year() -> float:
	var s := S()
	var sum := year_summary()
	var C: Dictionary = CFG.comfort
	s.annals.append({"year": s.year, "rows": sum.rows, "names": sum.names})
	s.year += 1
	s.day = 1
	for sp in content.allsp:
		var c := float(s.comfort.get(sp.id, 0))
		s.comfort[sp.id] = C.nextYear.settle if c >= float(C.settle) else (C.nextYear.stay if c >= float(C.stay) else 0)
	for z in open_zones():
		s.z[z.id].sold = {}
		# 해가 바뀌면 달라지는 놓는 것(산란 자갈은 절반이 쓸려 감)
		var dec: Dictionary = s.z[z.id].get("decor", {})
		for k in dec:
			var to = z.get("decorBy", {}).get(dec[k], {}).get("yearTo")
			if to != null:
				dec[k] = to
	land.emit(s.zone, PackedStringArray(), true)
	start_day({"crop": sum.crop})
	return sum.crop


# ---------- 가꾸기 ----------

func _cost_of(t: Dictionary) -> float:
	if Num.truthy(t.get("decor")):
		return float(Num.or_(CFG.decorCost, t.id, 3))
	return float(Num.or_(CFG.cost, t.costLevel, 3))


## 구역의 처음 판에 놓여 있던 돈 되는 칸인가(아직 헐지 않음). 처음 판(z.cfg.start)과 견주고,
## 헐었던 처음 칸은 Z.torn에 남겨 같은 자리에 다시 지은 칸은 지은 칸으로 셈함. Z.torn은 처음 칸을 처음 헐 때 생김(옛 저장은 그대로 읽힘)
func is_initial_money(zone_id: String, key: String) -> bool:
	var z: Dictionary = content.zone(zone_id)
	var Z: Dictionary = S().z[zone_id]
	var cur = Z.tiles.get(key)
	if cur == null or not z.tile.has(cur) or not z.tile[cur].money:
		return false
	var start: Dictionary = z.cfg.get("start", {})
	if start.get(key) != cur:
		return false
	return not (Z.has("torn") and Num.truthy(Z.torn.get(key)))


## 이 칸을 헐면(다른 칸으로 바꾸면) 돌아오는 돈. 돈 되는 칸이 아니거나 처음부터 놓여 있던 칸이면 0, 지은 돈 되는 칸이면 지은 값의 절반.
## 헐기(apply)와 화면의 글(TendText.refund_at), 계획(Game.plan_spend)이 모두 이것을 씀
func refund_of(zone_id: String, key: String) -> float:
	var z: Dictionary = content.zone(zone_id)
	var cur = S().z[zone_id].tiles.get(key)
	if cur == null or not z.tile.has(cur) or not z.tile[cur].money or is_initial_money(zone_id, key):
		return 0.0
	return Num.js_round(_cost_of(z.tile[cur]) * float(CFG.bigRefund))


func tile_cost(zone_id: String, id: String) -> float:
	return _cost_of(content.zone(zone_id).tile[id])


func item_cost(_zone_id: String, _id: String) -> float:
	return float(CFG.cost["보통"])


func item_open(zone_id: String, id: String) -> bool:
	return not (zone_id == "field" and (id == "sign" or id == "blind")) or Num.truthy(S().flags.careOpen)


static func _poor() -> Dictionary:
	return {"ok": false, "msg": "돈이 모자라요", "sub": "아침마다 수입이 들어와요. 작은 벌이를 하거나 폐비닐을 주울 수도 있어요."}


## 이웃이 머무는 칸을 건드리면 자리를 비킴
func _disturb(zone_id: String, key: String, res: Dictionary) -> void:
	var Z: Dictionary = S().z[zone_id]
	for id in Z.here:
		var h: Dictionary = Z.here[id]
		if h.cell == key and not Num.truthy(h.get("away")):
			h.away = true
			did().dug[id] = 1
			if not res.has("left"):
				res.left = []
			res.left.append(id)


## tool: {t="tile", id} | {t="item", id} | {t="small"} | {t="decor", id}. 답 { ok, msg, sub, keys, left }
func apply(zone_id: String, key: String, tool: Dictionary) -> Dictionary:
	var s := S()
	var z: Dictionary = content.zone(zone_id)
	var Z: Dictionary = s.z[zone_id]
	if not Z.tiles.has(key):
		return {"ok": false}
	var cur: String = Z.tiles[key]
	var T := did()
	var curT: Dictionary = z.tile[cur]
	var res := {"ok": true, "keys": [key]}
	var tt: String = tool.get("t", "")
	if tt == "tile":
		var t = z.tile.get(tool.id)
		if t == null:
			return {"ok": false}
		if curT.fixed:
			return {"ok": false, "msg": Text.josa(curT.name, "은/는") + " 그대로 둬요"}
		if cur == tool.id:
			return {"ok": false}
		var cost := _cost_of(t)
		if s.money < cost:
			return _poor()
		s.money -= cost
		if curT.money:
			# 처음부터 놓여 있던 돈 되는 칸은 돌려주지 않음(규원, 12월 11일). 지은 칸만 절반
			var back := refund_of(zone_id, key)
			if is_initial_money(zone_id, key):
				if not Z.has("torn"):
					Z.torn = {}
				Z.torn[key] = 1
			s.money += back
			if back > 0:
				res.msg = Text.josa(curT.name, "을/를") + " 헐었어요 · 돈 +" + Num.js_str(back)
				res.sub = "지은 값의 절반이 돌아와요."
			else:
				res.msg = Text.josa(curT.name, "을/를") + " 헐었어요"
				res.sub = "처음부터 있던 칸이라 돌아오는 돈이 없어요. 날마다 들어오던 수입이 사라져요."
		# 새 칸에 놓을 수 없는 아이템은 거둬 둠
		var it = Z.items.get(key)
		if Num.truthy(it):
			for id in it.keys():
				var def = z.item.get(id)
				if def == null or (not "*" in def.placeOn and not tool.id in def.placeOn):
					it.erase(id)
					Z.stock[id] = Z.stock.get(id, 0) + 1
					if not Num.truthy(res.get("msg")):
						res.msg = Text.josa(def.name if def != null else id, "은/는") + " 거둬 뒀어요"
					if not Num.truthy(res.get("sub")):
						res.sub = "다른 칸에 다시 놓을 때는 돈이 들지 않아요."
			if it.is_empty():
				Z.items.erase(key)
		Z.sold.erase(key)
		Z.tiles[key] = tool.id
		# 새 땅에 놓일 수 없는 구역의 놓는 것은 거둠(쉼섬은 물에만)
		var zd = z.get("decorBy", {}).get(str(Z.decor.get(key, "")))
		if zd != null and not decor_fits(z, zd, tool.id):
			Z.decor.erase(key)
		var pk: String = zone_id + "|" + cur + "|" + tool.id
		var rk: String = zone_id + "|" + tool.id + "|" + cur
		if Num.truthy(T.paint.get(rk)):
			T.paint[rk] -= 1
			if not Num.truthy(T.paint[rk]):
				T.paint.erase(rk)
		else:
			T.paint[pk] = T.paint.get(pk, 0) + 1
		if Num.truthy(t.get("decor")):
			T.decor += 1
		tally("tiles")
		_disturb(zone_id, key, res)
	elif tt == "item":
		var def = z.item.get(tool.id)
		if def == null:
			return {"ok": false}
		var it: Dictionary = Z.items.get(key, {})
		var ik: String = zone_id + "|" + tool.id
		if Num.truthy(it.get(tool.id)):
			it.erase(tool.id)
			if it.is_empty():
				Z.items.erase(key)
			else:
				Z.items[key] = it
			Z.stock[tool.id] = Z.stock.get(tool.id, 0) + 1
			T.item[ik] = T.item.get(ik, 0) - 1
			res.msg = Text.josa(def.name, "을/를") + " 거뒀어요"
			res.sub = "다른 칸에 다시 놓을 때는 돈이 들지 않아요."
		else:
			# 돈 되는 칸에는 그 칸을 콕 집어 둔 아이템(보의 물고기 길)만 놓음
			if curT.fixed or (curT.money and not cur in def.placeOn):
				return {"ok": false, "msg": "여기에는 놓을 수 없어요"}
			if not "*" in def.placeOn and not cur in def.placeOn:
				return {"ok": false, "msg": Text.josa(def.name, "은/는") + " " + ", ".join(def.placeOn.map(func(id): return z.tile[id].name if z.tile.has(id) else id)) + "에만 놓을 수 있어요"}
			if not item_open(zone_id, tool.id):
				return {"ok": false, "msg": "아직 살 수 없어요", "sub": "어려운 발길의 이웃을 처음 도감에 적으면 살 수 있어요."}
			if float(Z.stock.get(tool.id, 0)) > 0:
				Z.stock[tool.id] -= 1
			else:
				var cost := item_cost(zone_id, tool.id)
				if s.money < cost:
					return _poor()
				s.money -= cost
			it[tool.id] = 1
			Z.items[key] = it
			T.item[ik] = T.item.get(ik, 0) + 1
			tally("items")
			res.msg = Text.josa(def.name, "을/를") + " 놓았어요"
			res.sub = def.does + "." if Num.truthy(def.get("does")) else ""
	elif tt == "small":
		if not cur in z.smallOn:
			return {"ok": false, "msg": ", ".join(z.smallOn.map(func(id): return z.tile[id].name)) + "에서만 할 수 있어요"}
		if Num.truthy(Z.sold.get(key)):
			return {"ok": false, "msg": "이 칸에서는 올해 이미 거뒀어요"}
		Z.sold[key] = 1
		s.money += float(CFG.income.small)
		T.sold += 1
		T.soldMoney += float(CFG.income.small)
		res.msg = (z.earn.small.name if Num.truthy(z.earn.get("small")) else "작은 벌이") + " · 돈 +" + Num.js_str(CFG.income.small)
		res.sub = "이 칸에는 이웃이 먹을 것이 줄어요."
	elif tt == "decor":
		if curT.fixed:
			return {"ok": false, "msg": Text.josa(curT.name, "은/는") + " 그대로 둬요"}
		var zdef = z.get("decorBy", {}).get(tool.id)
		if Z.decor.get(key) == tool.id:
			Z.decor.erase(key)
			res.msg = "꾸밈을 거뒀어요"
		elif zdef != null and not decor_fits(z, zdef, cur):
			return {"ok": false, "msg": Text.josa(zdef.name, "은/는") + " " + decor_where(z, zdef) + "에만 놓아요"}
		elif zdef != null:
			var zcost := float(Num.or_(CFG.decorCost, tool.id, 3))
			if s.money < zcost:
				return _poor()
			s.money -= zcost
			Z.decor[key] = tool.id
			T.decor += 1
			res.msg = Text.josa(zdef.name, "을/를") + " 놓았어요"
			res.sub = DECOR_NOTE if not decor_on(zdef) else "가까이 머무는 이웃이 조금 더 편안해져요. " + DECOR_NOTE
		else:
			var cost := float(Num.or_(CFG.decorCost, tool.id, 3))
			if s.money < cost:
				return _poor()
			s.money -= cost
			Z.decor[key] = tool.id
			T.decor += 1
			var dname := "꾸밈"
			for d in content.decor:
				if d.id == tool.id:
					dname = d.name
					break
			res.msg = Text.josa(dname, "을/를") + " 놓았어요"
	else:
		return {"ok": false}
	if res.has("left") and res.left.size() > 0 and not Num.truthy(res.get("msg")):
		res.msg = Text.josa(Text.join_names(res.left.map(func(id): return content.sp[id].name)), "이/가") + " 자리를 비켰어요"
		res.sub = "머무는 칸을 바꾸면 편안함이 깎여요."
	_save()
	land.emit(zone_id, PackedStringArray(res["keys"]), false)
	if res.has("left"):
		actors.emit()
	return res


func expand_cost(zone_id: String) -> Variant:
	return CFG.expandCost.get(Num.key_of(float(S().z[zone_id].rings) + 1))


func expand(zone_id: String) -> Dictionary:
	var s := S()
	var z: Dictionary = content.zone(zone_id)
	var Z: Dictionary = s.z[zone_id]
	var next := int(Z.rings) + 1
	var cost = CFG.expandCost.get(str(next))
	if next > int(CFG.maxRings) or cost == null:
		return {"ok": false, "msg": "더 넓힐 수 없어요"}
	if s.money < cost:
		return _poor()
	s.money -= cost
	Z.rings = next
	for k in Hex.ring(next):
		Z.tiles[k] = z.base
	did().expand.append(zone_id)
	_save()
	land.emit(zone_id, PackedStringArray(), true)
	return {"ok": true, "msg": "땅을 한 겹 넓혔어요", "sub": str(Hex.ring(next).size()) + "칸이 늘었어요."}


# ---------- 바라보기와 도감 ----------

## 멀리서 조용히 바라봄(도감에 적을 것이 없어도 편안함이 오름)
func watched(sp_id: String) -> bool:
	var T := did()
	if not content.sp.has(sp_id):
		return false
	if Num.truthy(T.watched.get(sp_id)):
		return false
	T.watched[sp_id] = 1
	LandLearn.looked(S(), content.sp[sp_id].zone)
	tally("watch")
	watched_sp.emit(sp_id)
	return true


## 첫 아침 안내를 다시 볼 때: 그 이웃이 오늘 와 있지 않으면 내려앉게 함
func ensure_here(zone_id: String, sp_id: String) -> void:
	var s := S()
	var z: Dictionary = content.zone(zone_id)
	var Z: Dictionary = s.z[zone_id]
	LandLearn.drop(s, zone_id, sp_id)
	if Z.here.has(sp_id) and not Num.truthy(Z.here[sp_id].get("away")):
		return
	var cell = pick_cell(z, Z, content.sp[sp_id], Rng.new(float(s.day) * 31 + float(s.year)), {})
	if cell == null:
		return
	Z.here[sp_id] = {"cell": cell}
	s.met[sp_id] = true
	if not Num.truthy(s.firstDay.get(sp_id)):
		s.firstDay[sp_id] = {"y": s.year, "d": s.day, "t": (s.tally.duplicate() if Num.truthy(s.get("tally")) else {})}
	actors.emit()


func spooked(sp_id: String) -> bool:
	var T := did()
	if not content.sp.has(sp_id):
		return false  # 불청객은 이웃이 아니라서 적지 않음
	if Num.truthy(T.spooked.get(sp_id)):
		return false
	T.spooked[sp_id] = 1
	_settle_spooked(sp_id)
	return true


func spot_name(sp: Dictionary) -> String:
	var suf := {"water": "못", "paddy": "논", "marsh": "늪", "grass": "들", "wood": "숲", "reedbed": "갈대밭"}
	var Z: Dictionary = S().z[sp.zone]
	var h = Z.here.get(sp.id)
	var t = Z.tiles.get(h.cell) if h != null else null
	return sp.name + " " + str(suf.get(t, "터"))


func record(sp_id: String) -> Dictionary:
	var s := S()
	var sp: Dictionary = content.sp[sp_id]
	var z: Dictionary = content.zone(sp.zone)
	var Z: Dictionary = s.z[sp.zone]
	var T := did()
	s.rec[sp_id] += 1
	var k = s.rec[sp_id]
	T.recToday[sp_id] = 1
	LandLearn.looked(s, sp.zone)
	T.watched[sp_id] = 1
	T.recs.append({"sp": sp_id, "k": k})
	var gain = CFG.income.record[int(k) - 1]
	s.money += gain
	var n := rules.counts(sp.zone)
	var fd: Dictionary = Num.or_(s.firstDay, sp_id, {"y": s.year, "d": s.day, "t": {}})
	var land_parts := PackedStringArray()
	for t in z.paintTiles + z.tiles.filter(func(t): return t.money):
		if Num.truthy(n.get(t.id)):
			land_parts.append(t.name + " " + Num.js_str(n[t.id]))
	var info := {"k": k, "year": s.year, "day": s.day, "why": "" if rules.silent(sp_id) else rules.why(sp_id, n), "land": ", ".join(land_parts)}
	if k == 3:
		info.days = (float(s.year) - float(fd.y)) * float(CFG.yearDays) + (float(s.day) - float(fd.d)) + 1
		var a: Dictionary = Num.or_(s, "tally", {})
		var b: Dictionary = Num.or_(fd, "t", {})
		var dif := func(key): return Num.js_str(float(Num.or_(a, key, 0)) - float(Num.or_(b, key, 0)))
		info.did = "칸 " + dif.call("tiles") + "번 바꿈, 아이템 " + dif.call("items") + "개 놓음, 조용히 바라본 날 " + dif.call("watch") + "번, 폐비닐 " + dif.call("trash") + "개 주움"
	if not Num.truthy(s.recInfo.get(sp_id)):
		s.recInfo[sp_id] = []
	s.recInfo[sp_id].append(info)
	var out := {"sp": sp_id, "k": k, "gain": gain, "events": []}
	if k == 1 and sp.tier == "hard" and not Num.truthy(s.flags.careOpen):
		s.flags.careOpen = true
		out.events.append("care")
	if k == 3:
		s.settledOn[sp_id] = {"y": s.year, "d": s.day}
		out.name = {"sp": sp_id, "zone": sp.zone}
		if Z.here.has(sp_id) and Z.here[sp_id].has("cell"):
			out.name.cell = Z.here[sp_id].cell  # 웹 판은 없으면 열쇠가 빠짐
		out.name.suggest = spot_name(sp)
		if sp.tier == "hard":
			var all: bool = z.hard.all(func(h): return float(s.rec[h.id]) >= 3)
			var next = null
			for o in content.zones:
				if float(o.order) == float(z.order) + 1:
					next = o
					break
			# 다음 구역이 열리는 길. 이번 판에 든 구역까지만, 스위치가 켜져 있을 때만(첫 판은 꺼짐)
			if next != null and not (release.unlock_next and release.has_zone(next.id)):
				next = null
			if next != null and not (s.z.has(next.id) and Num.truthy(s.z[next.id].open)) and not Num.truthy(s.flags.get("opened_" + next.id)):
				s.flags["opened_" + next.id] = true
				if next.ready and s.z.has(next.id):
					s.z[next.id].open = true
					# 새로 열린 구역이 첫날에 텅 비어 있지 않게, 열리는 그날의 이웃을 바로 정함
					arrive(next)
					did().lv0[next.id] = levels(next.id)
				out.events.append({"open": next.id, "ready": next.ready})
			if all and not Num.truthy(Z.done):
				Z.done = true
				out.events.append({"done": z.id})
	_save_now()
	recorded.emit(out)
	if {"done": sp.zone} in out.events:
		zone_done.emit(sp.zone)
	return out


## 그 구역이 완성됐는가(어려운 발길이 모두 깃듦)
func zone_is_done(zone_id: String) -> bool:
	var Z = S().z.get(zone_id)
	return Z != null and Num.truthy(Z.get("done"))


## 이 판에 든 구역이 모두 완성됐는가(판 전체의 맺음)
func all_zones_done() -> bool:
	var any := false
	for z in content.zones:
		if not z.ready or not release.has_zone(z.id) or not S().z.has(z.id):
			continue
		any = true
		if not zone_is_done(z.id):
			return false
	return any


## 불러온 판을 이 판의 설정에 맞춤. 돌려주는 것은 이때 연 구역들.
## - 이 판에 없는 구역은 닫음(웹 판에서 내보낸 저장 등)
## - 다음 구역이 열리는 판이면, 깃든 어려운 발길이 있는데 다음 구역이 닫힌 판(들녘만 있던 TestFlight 1.0.0의 저장)에서
##   그 구역을 엶. 웹 판에서 깃드는 순간 열리는 것과 같게 열림 표시를 남기고, 아침이 와 있으면 그날의 이웃도 정함
func fit_release() -> Array:
	var s := S()
	var opened := []
	if s.is_empty():
		return opened
	for zid in s.z:
		if not release.has_zone(zid):
			s.z[zid].open = false
	if not release.has_zone(s.zone) and release.zones.size() > 0:
		s.zone = release.zones[0]
	if not release.unlock_next:
		return opened
	for z in content.zones:
		if not release.has_zone(z.id) or not s.z.has(z.id) or not Num.truthy(s.z[z.id].open):
			continue
		if not z.hard.any(func(h): return float(s.rec.get(h.id, 0)) >= 3):
			continue
		var next = null
		for o in content.zones:
			if float(o.order) == float(z.order) + 1:
				next = o
				break
		if next == null or not next.ready or not release.has_zone(next.id) or not s.z.has(next.id):
			continue
		if Num.truthy(s.z[next.id].open) or Num.truthy(s.flags.get("opened_" + next.id)):
			continue
		s.flags["opened_" + next.id] = true
		s.z[next.id].open = true
		if typeof(s.get("today")) == TYPE_DICTIONARY:
			arrive(next)
			did().lv0[next.id] = levels(next.id)
		opened.append(next.id)
	return opened


## 팀 열쇠로 아직 안 열린 구역을 엶(fit_release가 다음 구역을 여는 것과 같게: 열림, opened_ 표시, 아침이 왔으면 그날의 이웃).
## 규칙 셈은 바꾸지 않음. 이 판에 든 구역만. 연 판에는 flags.team_key를 남김
func team_open(zid: String) -> bool:
	var s := S()
	if s.is_empty() or not release.has_zone(zid) or not s.z.has(zid):
		return false
	s.flags["team_key"] = true
	if Num.truthy(s.z[zid].open):
		return false
	var z: Dictionary = content.zone(zid)
	s.flags["opened_" + zid] = true
	s.z[zid].open = true
	if typeof(s.get("today")) == TYPE_DICTIONARY:
		arrive(z)
		did().lv0[zid] = levels(zid)
	return true


## 깃든 이웃에게 짓는 이름의 꼴(3차 회의 뒤 규원이 고름). 새와 젖먹이동물은 처음 깃든 그 한 마리의 이름("neighbor"),
## 물고기와 게와 풀은 깃든 자리의 이름("spot"). 깃듦은 종 단위 그대로임
static func name_kind(sp: Dictionary) -> String:
	return "neighbor" if str(sp.get("kind", "")) in ["bird", "mammal"] else "spot"


## 이웃 이름을 비워 두었을 때의 이름
static func neighbor_suggest(sp: Dictionary) -> String:
	return "첫 " + str(sp.name)


## 깃든 그 한 마리의 이름. 이웃 이름이 아니면(자리 이름이거나 아직 없음) 빈 글.
## 꼴(kind)이 없는 옛 저장의 이름은 모두 자리 이름으로 침(그때는 자리에만 이름을 지었음)
func neighbor_name(sp_id: String) -> String:
	var nm = S().names.get(sp_id)
	if nm is Dictionary and str(nm.get("kind", "spot")) == "neighbor":
		return str(nm.get("name", ""))
	return ""


## 깃든 그 한 마리에게 이름을 지음(새와 젖먹이동물). 팻말과 지도는 자리 이름과 같은 칸(names[종])을 쓰고, 꼴만 "neighbor"를 더함.
## name_spot 은 웹 판과 같게 둠(저장의 꼴이 웹 판 각본과 글자까지 같아야 함)
func name_neighbor(sp_id: String, name: String) -> String:
	var sp: Dictionary = content.sp[sp_id]
	name = name.strip_edges().substr(0, 12)
	if name == "":
		name = neighbor_suggest(sp)
	name_spot(sp_id, name)
	S().names[sp_id]["kind"] = "neighbor"
	_save_now()
	return name


func name_spot(sp_id: String, name: String) -> String:
	var s := S()
	var sp: Dictionary = content.sp[sp_id]
	var Z: Dictionary = s.z[sp.zone]
	var h = Z.here.get(sp_id)
	name = name.strip_edges().substr(0, 12)
	if name == "":
		name = spot_name(sp)
	var old_cell = s.names[sp_id].get("cell") if s.names.has(sp_id) else null
	var cell = h.cell if h != null else (old_cell if Num.truthy(old_cell) else "0,0")
	s.names[sp_id] = {"zone": sp.zone, "cell": cell, "name": name, "y": s.year, "d": s.day}
	_save_now()
	objects.emit()
	return name


# ---------- 흔적, 폐비닐, 손님, 불청객 ----------

func find_trace(zone_id: String, i: int) -> Variant:
	var s := S()
	var Z: Dictionary = s.z[zone_id]
	if i < 0 or i >= Z.traces.size():
		return null
	var t: Dictionary = Z.traces[i]
	if Num.truthy(t.found):
		return null
	t.found = true
	LandLearn.looked(s, zone_id)
	s.traceRec[t.sp] = s.traceRec.get(t.sp, 0) + 1
	did().traces.append(t.sp)
	tally("trace")
	var sp: Dictionary = content.sp[t.sp]
	var out := {"trace": t, "sp": t.sp}
	# 숨는 이웃은 모습이 아니라 흔적으로 처음 만남
	if t.type == "hidden" and Num.truthy(sp.hidden) and not Num.truthy(s.rec.get(t.sp)) and Z.here.has(t.sp) and not Num.truthy(did().recToday.get(t.sp)):
		out.rec = record(t.sp)
	_save()
	objects.emit()
	traced.emit(out)
	return out


func pick_trash(zone_id: String, i: int) -> bool:
	var s := S()
	var Z: Dictionary = s.z[zone_id]
	if i < 0 or i >= Z.trash.size():
		return false
	var t: Dictionary = Z.trash[i]
	if Num.truthy(t.got):
		return false
	t.got = true
	s.money += float(CFG.income.trash)
	Z.cleaned += 1
	did().trash += 1
	tally("trash")
	for id in Z.here:
		s.comfort[id] = minf(100.0, float(s.comfort.get(id, 0)) + float(CFG.comfort.trash))
	_save()
	objects.emit()
	return true


func answer_guest(zone_id: String, take: bool) -> Variant:
	var s := S()
	var Z: Dictionary = s.z[zone_id]
	if not Num.truthy(Z.guest) or Z.guest.state != "waiting":
		return null
	var n := rules.counts(zone_id)
	var guarded := g(n, "@sign") + g(n, "@blind") > 0
	if take:
		Z.guest.state = "taken"
		s.money += float(CFG.income.guest)
		did().guestHit[zone_id] = CFG.comfort.guestHitGuarded if guarded else CFG.comfort.guestHit
		did().guest[zone_id] = "taken"
	else:
		Z.guest.state = "sent"
		did().guest[zone_id] = "sent"
	_save()
	return {"take": take, "guarded": guarded}


func guest_hit_preview(zone_id: String) -> float:
	var n := rules.counts(zone_id)
	return float(CFG.comfort.guestHitGuarded) if g(n, "@sign") + g(n, "@blind") > 0 else float(CFG.comfort.guestHit)


func fix_intruder(zone_id: String) -> Dictionary:
	var s := S()
	var Z: Dictionary = s.z[zone_id]
	if not Num.truthy(Z.intruder):
		return {"ok": false}
	var cost := intruder_cost(zone_id)
	if s.money < cost:
		return _poor()
	s.money -= cost
	did().fixed.append(Z.intruder.id)
	var id: String = Z.intruder.id
	var sub := "이웃이 다시 편히 지내요."
	if intruder_land != null and intruder_land.has(zone_id):
		sub = intruder_land.fix_text(zone_id, intruder_blame(zone_id))
	if intruder_stay != null and intruder_land.has(zone_id):
		sub = intruder_stay.fixed(zone_id, Z, rules.counts(zone_id), _day_no(), intruder_blame(zone_id))
	Z.intruder = null
	_save()
	actors.emit()
	return {"ok": true, "msg": Text.josa(content.intruder[id].name, "을/를") + " 걷어 냈어요", "sub": sub}


## 처음부터 센 날 수
func _day_no() -> int:
	return int(S().year) * int(CFG.yearDays) + int(S().day)


## 와 있는 불청객이 들어온 까닭인 땅의 id 들. 땅을 보는 셈이 꺼졌으면 []
func intruder_blame(zone_id: String) -> Array:
	var it = S().z[zone_id].get("intruder")
	if intruder_land == null or not intruder_land.has(zone_id) or not Num.truthy(it):
		return []
	return intruder_land.blame_now(zone_id, rules.counts(zone_id), str(it.id), _day_no() - int(it.days) + 1)


## 불청객 칸에 뜨는 까닭 한 줄. 땅을 보는 셈이 꺼졌으면 ""
func intruder_why(zone_id: String) -> String:
	if intruder_land == null or not intruder_land.has(zone_id) or not Num.truthy(S().z[zone_id].get("intruder")):
		return ""
	if intruder_status(zone_id) in ["stay", "leaving"]:
		return intruder_stay.path_text(zone_id, S().z[zone_id], rules.counts(zone_id))
	return intruder_land.why_text(zone_id, intruder_blame(zone_id))


## 와 있는 불청객의 처지(IntruderStay.status). 규칙이 꺼졌으면 ""
func intruder_status(zone_id: String) -> String:
	return intruder_stay.status(zone_id, S().z[zone_id], rules.counts(zone_id)) if intruder_stay != null else ""


## 걷어 내는 값. 다시 올 때마다(바닷가는 내버려 둔 날마다) 오름
func intruder_cost(zone_id: String) -> float:
	return intruder_stay.cost(zone_id, S().z[zone_id]) if intruder_stay != null else float(CFG.intruderFixCost)


## 걷어 내는 단추 아래의 작은 글. 없으면 ""
func intruder_note(zone_id: String) -> String:
	return intruder_stay.note_text(zone_id, S().z[zone_id], rules.counts(zone_id)) if intruder_stay != null else ""


# ---------- 구역 ----------

func set_zone(zone_id: String) -> bool:
	var s := S()
	if not s.z.has(zone_id) or not Num.truthy(s.z[zone_id].open):
		return false
	s.zone = zone_id
	did().news = make_news()
	_save()
	zone_changed.emit(zone_id)
	return true


func new_game() -> void:
	store.reset()
	start_day()


func _save() -> void:
	store.save()


func _save_now() -> void:
	store.save_now()
