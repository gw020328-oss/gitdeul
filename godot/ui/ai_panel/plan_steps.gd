class_name PlanSteps
extends RefCounted
## 길잡이의 답(Planner의 답)을 판 위에서 칠할 칸 몇 개로 펼치고, 얼마나 칠했는지 셈(GD-46).
## 예보는 칸의 자리를 보지 않고 종류마다의 개수만 봄. 그래서 여기의 자리(cell)는 "여기여야 한다"가 아니라 "이런 칸 하나"이고,
## 같은 땅의 다른 칸을 그 땅으로 바꿔도 하나를 칠한 것으로 침. 되돌리면 다시 남은 것이 됨.
## 판은 읽기만 함. 그리는 것은 TendPlan, 글과 막대는 UiPlanLook.

var zone := ""
var sp := ""
var res: Dictionary = {}
## {from, to, cell(짚은 칸), by(칠한 칸. 비면 아직)}. cell이 비면 바꿀 땅이 판에 남아 있지 않음
var slots: Array = []
var _was: Dictionary = {}
## 칸의 점수(클수록 먼저 고름): func(cell: String) -> float. 화면이 넣음(예보 창에 가리는가 등)
var rate: Callable


func _init(zone_id: String, sp_id: String, result: Dictionary, tiles: Dictionary, cell_rate: Callable = Callable()) -> void:
	zone = zone_id
	sp = sp_id
	res = result
	rate = cell_rate
	_was = tiles.duplicate()
	for mv in result.get("moves", []):
		for i in int(mv.n):
			slots.append({"from": str(mv.from), "to": str(mv.to), "cell": "", "by": ""})
	for s in slots:
		s.cell = _pick(s, tiles)


## 셈에서 같은 땅으로 치는 이름(갈대밭은 습지)
static func land(tile: String) -> String:
	return "marsh" if tile == "reedbed" else tile


func open_slots() -> Array:
	return slots.filter(func(s): return s.by == "")


func done_count() -> int:
	return slots.size() - open_slots().size()


func finished() -> bool:
	return not slots.is_empty() and open_slots().is_empty()


## 할 일을 땅마다 모음(답의 차례대로): [{to, n, done}]
func jobs() -> Array:
	var out := []
	for s in slots:
		var at = null
		for j in out:
			if j.to == s.to:
				at = j
		if at == null:
			at = {"to": s.to, "n": 0, "done": 0}
			out.append(at)
		at.n += 1
		if s.by != "":
			at.done += 1
	return out


## 남은 칸을 바꿀 땅이 판에 없음(다시 찾아야 함)
func lost() -> bool:
	return open_slots().any(func(s): return s.cell == "")


## 이 칸에 짚은 것이 바꾸라는 땅. 없으면 ""
func to_at(k: String) -> String:
	for s in slots:
		if s.by == "" and s.cell == k and k != "":
			return s.to
	return ""


## 판이 바뀐 뒤 부름. 달라진 것이 있으면 참
func update(tiles: Dictionary) -> bool:
	var changed := []
	for k in tiles:
		if _was.get(k) != tiles[k]:
			changed.append(k)
	if changed.is_empty():
		return false
	# 칠한 칸이 다시 다른 땅이 되었으면(되돌리기 등) 남은 것으로
	for s in slots:
		if s.by != "" and land(str(tiles.get(s.by, ""))) != s.to:
			var k: String = s.by
			s.by = ""
			s.cell = k if land(str(tiles.get(k, ""))) == s.from and to_at(k) == "" else ""
	# 새로 칠한 칸을 짝지음. 그 칸에 짚은 것이 먼저, 없으면 같은 바꾸기의 다른 자리
	for k in changed:
		if slots.any(func(s): return s.by == k):
			continue
		var a := land(str(_was.get(k, "")))
		var b := land(str(tiles[k]))
		var hit = null
		for s in slots:
			if s.by == "" and s.from == a and s.to == b and (hit == null or s.cell == k):
				hit = s
		if hit != null:
			# 다른 칸을 칠했으면 그 칸을 짚던 것은 줄어든 것의 자리로 옮김
			for s in slots:
				if s != hit and s.by == "" and s.cell == k:
					s.cell = hit.cell
			hit.by = k
	_was = tiles.duplicate()
	# 짚은 칸이 다른 땅이 되었으면 자리를 다시 고름
	for s in slots:
		if s.by == "" and (s.cell == "" or land(str(tiles.get(s.cell, ""))) != s.from):
			s.cell = ""
			s.cell = _pick(s, tiles)
	return true


## 남은 것을 모두 칠한 판의 칸 개수
func counts_after(n: Dictionary) -> Dictionary:
	var m := n.duplicate()
	for s in open_slots():
		var f: String = str(_was.get(s.cell, s.from))
		m[f] = maxf(0.0, Rules.g(m, f) - 1)
		m[s.to] = Rules.g(m, s.to) + 1
	return m


## 바꿀 칸 하나를 고름: 바꿀 땅이 이미 있는 곳의 옆(짚은 칸끼리도), 화면이 매긴 점수
func _pick(slot: Dictionary, tiles: Dictionary) -> String:
	var best := ""
	var top := -INF
	var keys := tiles.keys()
	keys.sort()
	for k in keys:
		if land(str(tiles[k])) != slot.from or slots.any(func(s): return s.cell == k and s.by == ""):
			continue
		var v := 0.0
		for nk in Hex.neighbors(k):
			if tiles.has(nk) and land(str(tiles[nk])) == slot.to:
				v += 1.0
			elif slots.any(func(s): return s.cell == nk and s.to == slot.to):
				v += 1.2
		v = minf(v, 2.5) - Hex.dist_k(k) * 0.15
		if rate.is_valid():
			v += float(rate.call(k))
		if v > top + 1e-6:
			top = v
			best = k
	return best
