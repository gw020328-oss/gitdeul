class_name IntruderStay
extends RefCounted
## 불청객이 땅을 바꿔야 떠남(GD-46, 규원 12월 26일). 걷어 내기는 잠깐이고 땅을 바꾸는 것이 해결이 되게 함.
## 스위치는 config.json 의 intruderStay(intruderLand 도 켜져 있어야 함). 숫자와 글은 data/intruder_land.json 의 stay. 오는 확률은 건드리지 않음.
##
## 냇가, 숲: 치우침이 line 위인 땅에 들어오면 "머무는 불청객"(Z.intruder.stay). 땅을 줄여 line 아래가 되면 다음 아침 스스로 떠나고 quiet 일 동안 안 옴.
##   걷어 내면 없어지지만 땅이 그대로면 back 일 뒤 아침에 꼭 다시 오고 그때마다 값이 오름. 줄일 칸이 max 를 넘으면(길이 없음) 걷어 내는 것으로 끝
## 바닷가(구역의 spread): 땅을 탓하지 않음. 내버려 둔 날마다 뽑는 값이 오름
##
## 저장: z.<구역>.intr {k 다시 온 횟수, quiet 이날 앞까지 안 옴, back {id, day} | null, news {id, day, what} | null}. 처음 쓸 때 생기고, 없으면 옛 저장으로 봄

var il: IntruderLand
var D: Dictionary


func _init(land: IntruderLand) -> void:
	il = land
	D = land.D.stay


static func is_on() -> bool:
	return IntruderLand.is_on() and Num.truthy(Cfg.d().get("intruderStay"))


func _spread(zone_id: String) -> bool:
	return Num.truthy(il.D.zones[zone_id].get("spread"))


static func _st(Z: Dictionary) -> Dictionary:
	if not Z.get("intr") is Dictionary:
		Z.intr = {"k": 0, "quiet": 0, "back": null, "news": null}
	return Z.intr


func _low(zone_id: String, n: Dictionary, id: String) -> bool:
	return Rules.cl(il.liked(zone_id, id, n)) <= float(D.line)


## 떠나게 하려면 줄일 칸 {땅: 칸 수}. 이미 선 아래면 {}. max 칸으로도 안 되면 null.
## 칸 수가 가장 적은 것, 같으면 땅의 갈래가 적은 것, 그다음은 더 많이 내려가는 것
func plan(zone_id: String, n: Dictionary, id: String) -> Variant:
	if _low(zone_id, n, id):
		return {}
	var names: Array = il.D.zones[zone_id].names.keys()
	for total in range(1, int(D.max) + 1):
		var best = null
		var best_v := INF
		for p in _splits(names, total):
			var m := n.duplicate()
			var can := true
			for t in p:
				m[t] = Rules.g(n, t) - p[t]
				can = can and m[t] >= 0.0
			if can and _low(zone_id, m, id):
				var v: float = p.size() * 10.0 + il.liked(zone_id, id, m)
				if v < best_v:
					best_v = v
					best = p
		if best != null:
			return best
	return null


## total 칸을 땅들에 나누는 모든 길(0칸인 땅은 뺌)
static func _splits(names: Array, total: int) -> Array:
	if total == 0:
		return [{}]
	if names.is_empty():
		return []
	var out := []
	for k in range(0, total + 1):
		for rest in _splits(names.slice(1), total - k):
			var p := {}
			if k > 0:
				p[names[0]] = k
			p.merge(rest)
			out.append(p)
	return out


## 와 있는 불청객의 처지: "stay" 땅을 줄이면 떠남, "leaving" 내일 떠남, "spread" 번지는 풀, "chance" 걷어 내면 끝, "" 없음
func status(zone_id: String, Z: Dictionary, n: Dictionary) -> String:
	var it = Z.get("intruder")
	if not it is Dictionary or not il.has(zone_id):
		return ""
	if _spread(zone_id):
		return "spread"
	if not Num.truthy(it.get("stay")):
		return "chance"
	var p = plan(zone_id, n, str(it.id))
	if p == null:
		return "chance"
	return "leaving" if p.is_empty() else "stay"


## 걷어 내는 값
func cost(zone_id: String, Z: Dictionary) -> float:
	var up := 0.0
	if il.has(zone_id) and Z.get("intruder") is Dictionary:
		if _spread(zone_id):
			up = maxf(0.0, float(Z.intruder.get("days", 1)) - 1.0)
		elif Z.get("intr") is Dictionary:
			up = float(Z.intr.k)
	return minf(float(Cfg.d().intruderFixCost) + float(D.costUp) * up, float(D.costMax))


## 아침: 떠나거나 다시 옴. 참이면 오늘은 새로 오지 않음(난수를 쓰지 않음)
func morning(zone_id: String, Z: Dictionary, n: Dictionary, day: int) -> bool:
	if not il.has(zone_id) or _spread(zone_id):
		return false
	if status(zone_id, Z, n) == "leaving":
		var id := str(Z.intruder.id)
		Z.intruder = null
		_solved(Z, id, day, "left")
		return true
	if not Z.get("intr") is Dictionary:
		return false
	var b = Z.intr.get("back")
	if b is Dictionary and not Num.truthy(Z.intruder):
		if day < int(b.day):
			return true
		Z.intr.back = null
		var p = plan(zone_id, n, str(b.id))
		if p == null:
			Z.intr.k = 0
			return false
		if p.is_empty():
			_solved(Z, str(b.id), day, "gone")
			return true
		Z.intr.k = int(Z.intr.k) + 1
		Z.intr.news = {"id": b.id, "day": day, "what": "back"}
		Z.intruder = {"id": b.id, "days": 0, "stay": true}
		il.came(zone_id, n, str(b.id), day)
		return true
	return day < int(Z.intr.quiet)


func _solved(Z: Dictionary, id: String, day: int, what: String) -> void:
	var st := _st(Z)
	st.k = 0
	st.back = null
	st.quiet = day + int(D.quiet)
	st.news = {"id": id, "day": day, "what": what}


## 새로 들어온 날: 땅을 보고 온 것이면 머무는 불청객으로 적음
func arrived(zone_id: String, Z: Dictionary, n: Dictionary) -> void:
	if _spread(zone_id):
		return
	if Z.get("intr") is Dictionary:
		Z.intr.k = 0
	var p = plan(zone_id, n, str(Z.intruder.id))
	if p is Dictionary and not p.is_empty():
		Z.intruder["stay"] = true


## 걷어 내기 바로 앞에 부름(Z.intruder 가 아직 있을 때). 걷어 낸 뒤의 한 줄을 줌
func fixed(zone_id: String, Z: Dictionary, n: Dictionary, day: int, tiles: Array) -> String:
	var id := str(Z.intruder.id)
	match status(zone_id, Z, n):
		"stay":
			var st := _st(Z)
			st.back = {"id": id, "day": day + int(D.back)}
			return str(D.text.fixStay)
		"leaving":
			var st := _st(Z)
			st.k = 0
			st.quiet = day + 1 + int(D.quiet)
			return str(il.D.text.fixNone)
	return il.fix_text(zone_id, tiles)


## 칸의 첫 줄: 까닭과 길. "chance" 와 "spread" 는 il.why_text 를 그대로 씀
func path_text(zone_id: String, Z: Dictionary, n: Dictionary) -> String:
	var p = plan(zone_id, n, str(Z.intruder.id))
	if p == null:
		return ""
	if p.is_empty():
		return str(D.text.leaving)
	var names: Dictionary = il.D.zones[zone_id].names
	var ks: Array = p.keys()
	Num.stable_sort(ks, func(a, b): return float(p[b]) - float(p[a]))
	var who := Text.josa(Text.join_names(ks.map(func(t): return names[t])), "이/가")
	if ks.size() == 1:
		return str(D.text.pathOne) % [who, int(p[ks[0]])]
	return str(D.text.pathMany) % [who, ", ".join(PackedStringArray(ks.map(func(t): return "%s %d칸" % [names[t], int(p[t])])))]


## 단추 아래의 작은 글
func note_text(zone_id: String, Z: Dictionary, n: Dictionary) -> String:
	match status(zone_id, Z, n):
		"stay":
			return str(D.text.noteStay)
		"spread":
			return str(D.text.noteSpread) if cost(zone_id, Z) < float(D.costMax) else ""
	return ""


## 오늘 아침 떠났거나 다시 온 일의 소식. 없으면 ""
func news_text(Z: Dictionary, day: int) -> String:
	var w = Z.intr.get("news") if Z.get("intr") is Dictionary else null
	if not w is Dictionary or int(w.day) != day:
		return ""
	return str(D.text[w.what]) % Text.josa(str(il.content.intruder[w.id].name), "이/가")
