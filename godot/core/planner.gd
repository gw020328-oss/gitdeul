class_name Planner
extends RefCounted
## 예산 계획기(model/experiments/plan_budget/앱_사양.md. 기준 구현은 그 폴더의 plan.py, 같은 답을 내는 JS 시제품 05_plan.js).
## 하루에 바꿀 수 있는 칸 수(예산) 안에서, 부르고 싶은 종의 점수를 가장 많이 올리고 다른 종의 단계는 내리지 않는 판 모습을 찾음.
## 모델이 칸의 종류별 개수만 보므로 판의 상태는 개수 여섯(논, 풀밭, 숲, 물, 습지(갈대밭 포함), 비닐하우스)이고,
## 예산 안의 상태를 모두 늘어놓고 목표 종의 점수가 큰 것부터 제약을 따져 처음 통과하는 것을 고름(상한 안이면 정확한 최적).
## 규칙의 결과를 바꾸지 않고 읽기만 함. 겨울 들녘(학생 모델이 있는 구역)에서만 돎.
##
## 화면은 이것을 바로 부르지 않고 Game.request_plan(구역, [종], 예산)을 부름(따로 도는 일, 답 기억). 답의 꼴은 core/README.md.

## 상태의 열: 개수 여섯. 비닐하우스(5)는 줄이기만 함
const LANDS := ["paddy", "grass", "wood", "water", "marsh", "greenhouse"]
const K_MAX := 5
const K_DEFAULT := 3
const MAX_TRY := 100
## 목표 종은 바꾼 뒤 기록 범위 안(r <= 1), 다른 종은 r <= 3일 때만 지킴(지금의 귀띔과 같음)
const R_TARGET := 1.0
const R_OTHER := 3.0
## 상태 열쇠의 진법. 사양은 64진수지만 판을 넓히면(91칸) 한 열이 64를 넘을 수 있어 128진수로 씀.
## 모든 열이 64 아래이면 열쇠의 차례가 64진수와 같아 기준 구현과 같은 답이 나옴
const KEY_BASE := 128
## 못 찾은 이유
const NO_MODEL := "no_model"           # 학생 모델이 없는 구역(냇가, 숲, 바닷가): 화면은 지금의 귀띔을 씀
const ALREADY_HIGH := "already_high"   # 목표 종이 이미 높음
const OUT_OF_RANGE := "out_of_range"   # 시작이 범위 밖(목표 종의 r가 3을 넘음)
const NO_GAIN := "no_gain"             # 예산 안에 목표 점수가 오르는 상태가 없음
const NO_VALID := "no_valid"           # 오르는 상태는 있지만 제약(범위, 다른 종)을 지키는 것이 없음, 또는 후보 상한에 걸림

var fm: FieldModel
var _lock := Mutex.new()
var _cache := {}
const CACHE_MAX := 2000


func _init(field_model: FieldModel) -> void:
	fm = field_model


static func lv(s: float) -> int:
	return 2 if s >= 0.7 else (1 if s >= 0.4 else 0)


## 칸 개수(Rules.counts)에서 상태 여섯
static func state_of(n: Dictionary) -> Array:
	return [int(Rules.g(n, "paddy")), int(Rules.g(n, "grass")), int(Rules.g(n, "wood")), int(Rules.g(n, "water")),
		int(Rules.g(n, "marsh") + Rules.g(n, "reedbed")), int(Rules.g(n, "greenhouse"))]


## 상태 s의 칸 개수. 바꾸지 않는 칸(집, 길, 아이템 등)은 n0 그대로. 습지가 줄면 습지부터 줄고 갈대밭은 남음.
## 물꼬는 논에 놓이므로 논이 줄면 그만큼까지만 남음
static func n_of(s: Array, n0: Dictionary) -> Dictionary:
	var m := n0.duplicate()
	m.paddy = s[0]
	m.grass = s[1]
	m.wood = s[2]
	m.water = s[3]
	m.greenhouse = s[5]
	var reed := mini(int(Rules.g(n0, "reedbed")), s[4])
	m.marsh = s[4] - reed
	if n0.has("reedbed"):
		m.reedbed = reed
	if n0.has("@watergate"):
		m["@watergate"] = mini(int(Rules.g(n0, "@watergate")), s[0])
	return m


static func key_of(s: Array) -> int:
	var k := 0
	var w := 1
	for i in 6:
		k += s[i] * w
		w *= KEY_BASE
	return k


## k 걸음 안에 닿는 모든 상태와 걸음 수. 걸음 수 차례, 같은 걸음 안에서는 열쇠 차례(기준 구현과 같음)
static func reach(s0: Array, kmax: int) -> Dictionary:
	var S := [s0]
	var d := PackedInt64Array([0])
	var seen := {key_of(s0): true}
	var fr := [s0]
	for j in range(1, kmax + 1):
		var nw := {}
		for s in fr:
			for a in 6:
				if s[a] <= 0:
					continue
				for t in 5:
					if t == a:
						continue
					var x: Array = s.duplicate()
					x[a] -= 1
					x[t] += 1
					var k := key_of(x)
					if not seen.has(k) and not nw.has(k):
						nw[k] = x
		var ks := nw.keys()
		ks.sort()
		fr = []
		for k in ks:
			seen[k] = true
			fr.append(nw[k])
			S.append(nw[k])
			d.append(j)
	return {"S": S, "d": d}


## 상태를 바꾸는 데 드는 돈과, 그날 가진 돈으로 할 수 있는가.
## cost: 칸 종류마다 그 칸으로 바꾸는 값(Sim.tile_cost). refund: 비닐하우스를 헐면 돌아오는 돈(한 칸 값, 또는 칸마다의 값을
## 작은 차례로 늘어놓은 배열. 배열이면 헐 g칸은 작은 것부터 셈함. 처음 놓인 칸은 0, Sim.refund_of)
## 비닐하우스를 먼저 헐어(돌아오는 돈을 먼저 받음) 나머지를 바꾸는 차례로 봄. 바꾸는 한 걸음마다 그 값이 있어야 함
## 비닐하우스 g칸을 헐면 돌아오는 돈의 합
static func refund_sum(refund: Variant, g: int) -> float:
	if g <= 0:
		return 0.0
	if typeof(refund) == TYPE_ARRAY:
		var t := 0.0
		for i in mini(g, refund.size()):
			t += float(refund[i])
		return t
	return float(refund) * g


static func affordable(s0: Array, s: Array, money: float, cost: Dictionary, refund: Variant) -> bool:
	var total := 0.0
	var maxc := 0.0
	for i in 5:
		if s[i] > s0[i]:
			var c: float = cost.get(LANDS[i], 0.0)
			total += c * (s[i] - s0[i])
			maxc = maxf(maxc, c)
	var g: int = s0[5] - s[5]
	if g > 0 and money < maxc:
		return false
	return money + refund_sum(refund, g) - total >= -1e-9


## 계획 하나. 순수한 셈이라 따로 도는 일에서 불러도 됨(학생 모델의 기억은 잠금).
## n0: 지금 판의 칸 개수. targets: 목표 종(1~3). k: 예산(1~5).
## spend: {money, cost{칸: 값}, refund} 이면 그날 할 수 있는 바꾸기만(없으면 돈을 보지 않음. 기준 구현과 견줄 때).
## lit: 부르는 종의 문헌 방향대로만(좋은 땅만 늘리고, 좋은 땅은 줄이지 않음. 길잡이가 씀, config 의 guide.literature). 거짓이면 기준 구현과 같음
func plan(n0: Dictionary, targets: Array, k: int = K_DEFAULT, max_try: int = MAX_TRY, spend: Variant = null, lit: bool = false) -> Dictionary:
	var t0 := Time.get_ticks_usec()
	k = clampi(k, 1, K_MAX)
	var ck := ",".join(PackedStringArray(targets)) + "|" + str(k) + "|" + str(max_try) + "|" + Rules.n_key(n0) + "|" + (Num.js_json(spend) if spend != null else "") + ("|lit" if lit else "")
	_lock.lock()
	var hit = _cache.get(ck)
	_lock.unlock()
	if hit != null:
		return hit
	var res := _plan(n0, targets, k, max_try, spend, lit)
	res.ms = (Time.get_ticks_usec() - t0) / 1000.0
	_lock.lock()
	if _cache.size() >= CACHE_MAX:
		_cache.clear()
	_cache[ck] = res
	_lock.unlock()
	return res


## 이 판의 답을 이미 셈해 두었는가
func ready(n0: Dictionary, targets: Array, k: int, max_try: int, spend: Variant, lit: bool = false) -> bool:
	k = clampi(k, 1, K_MAX)
	var ck := ",".join(PackedStringArray(targets)) + "|" + str(k) + "|" + str(max_try) + "|" + Rules.n_key(n0) + "|" + (Num.js_json(spend) if spend != null else "") + ("|lit" if lit else "")
	_lock.lock()
	var hit := _cache.has(ck)
	_lock.unlock()
	return hit


## 이 바꾸기가 모든 목표 종의 문헌 방향대로인가. 귀띔과 같은 자료와 함수(FieldModel._ok_add, likes)를 씀
func by_literature(s0: Array, s: Array, targets: Array) -> bool:
	for a in 6:
		if s[a] > s0[a] and not targets.all(func(t): return fm._ok_add(t, LANDS[a])):
			return false
		if s[a] < s0[a] and targets.any(func(t): return fm.likes(t, LANDS[a])):
			return false
	return true


func _plan(n0: Dictionary, targets: Array, k: int, max_try: int, spend: Variant, lit: bool) -> Dictionary:
	var ids: Array = fm.species_ids
	var s0 := state_of(n0)
	var sc0 := {}
	var r0 := {}
	for o in ids:
		sc0[o] = fm.score(o, n0)
		r0[o] = fm.ratio(o, n0)
	var out := {"ok": false, "reason": "", "targets": targets.duplicate(), "budget": k, "used": 0, "from": _counts(s0), "to": _counts(s0),
		"moves": [], "cost": 0.0, "up": false, "species": {}, "tries": 0, "capped": false, "states": 0}
	for t in targets:
		if not fm.has(t):
			out.reason = NO_MODEL
			return _finish(out, sc0, sc0)
	for t in targets:
		if lv(sc0[t]) == 2:
			out.reason = ALREADY_HIGH
			return _finish(out, sc0, sc0)
	for t in targets:
		if float(r0[t]) > R_OTHER:
			out.reason = OUT_OF_RANGE
			return _finish(out, sc0, sc0)
	var R := reach(s0, k)
	var S: Array = R.S
	var d: PackedInt64Array = R.d
	# 예산 안이고(걸음 수 <= k, reach가 이미 지킴) 그날 할 수 있는 상태만(사양의 allowed)
	var idx := []
	var ns := []
	var obj := PackedFloat64Array()
	for j in S.size():
		if lit and not by_literature(s0, S[j], targets):
			continue
		if spend != null and not affordable(s0, S[j], float(spend.money), spend.cost, spend.refund):
			continue
		var n := n_of(S[j], n0)
		var o := 0.0
		for t in targets:
			o += fm.score(t, n)
		idx.append(j)
		ns.append(n)
		obj.append(o)
	out.states = idx.size()
	var order := range(idx.size())
	order.sort_custom(func(p, q):
		if obj[p] != obj[q]:
			return obj[p] > obj[q]
		if d[idx[p]] != d[idx[q]]:
			return d[idx[p]] < d[idx[q]]
		return p < q)
	var obj0 := 0.0
	for t in targets:
		obj0 += float(sc0[t])
	var tries := 0
	for p in order:
		if obj[p] <= obj0 + 1e-9:
			break
		tries += 1
		if max_try > 0 and tries > max_try:
			out.capped = true
			break
		var n: Dictionary = ns[p]
		if targets.any(func(t): return fm.ratio(t, n) > R_TARGET):
			continue
		if targets.size() > 1 and targets.any(func(t): return lv(fm.score(t, n)) < lv(sc0[t])):
			continue
		var bad := false
		for o in ids:
			if o in targets or float(r0[o]) > R_OTHER:
				continue
			var so := fm.score(o, n)
			if lv(so) < lv(sc0[o]) and so < float(sc0[o]) + 1e-9 and fm.ratio(o, n) <= R_OTHER:
				bad = true
				break
		if bad:
			continue
		var s: Array = S[idx[p]]
		out.ok = true
		out.used = d[idx[p]]
		out.to = _counts(s)
		out.moves = moves(s0, s)
		out.cost = _cost(s0, s, spend)
		out.tries = tries
		var sc1 := {}
		for o in ids:
			sc1[o] = fm.score(o, n)
		out.up = targets.all(func(t): return lv(sc1[t]) >= lv(sc0[t])) and targets.any(func(t): return lv(sc1[t]) > lv(sc0[t]))
		return _finish(out, sc0, sc1)
	out.tries = tries
	out.reason = NO_VALID if tries > 0 else NO_GAIN
	return _finish(out, sc0, sc0)


## 계획기를 돌리지 않는 답(모델이 없는 구역 등). 꼴은 plan의 답과 같음
func empty(targets: Array, reason: String) -> Dictionary:
	return {"ok": false, "reason": reason, "targets": targets.duplicate(), "budget": 0, "used": 0, "from": {}, "to": {},
		"moves": [], "cost": 0.0, "up": false, "species": {}, "tries": 0, "capped": false, "states": 0, "ms": 0.0}


func _finish(out: Dictionary, sc0: Dictionary, sc1: Dictionary) -> Dictionary:
	for o in fm.species_ids:
		out.species[o] = {"before": lv(sc0[o]), "after": lv(sc1[o]), "score_before": sc0[o], "score_after": sc1[o]}
	return out


static func _counts(s: Array) -> Dictionary:
	var c := {}
	for i in 6:
		c[LANDS[i]] = s[i]
	return c


static func _cost(s0: Array, s: Array, spend: Variant) -> float:
	if spend == null:
		return 0.0
	var total := 0.0
	for i in 5:
		if s[i] > s0[i]:
			total += float(spend.cost.get(LANDS[i], 0.0)) * (s[i] - s0[i])
	return total - refund_sum(spend.refund, s0[5] - s[5])


## 바꾸는 일: 줄이는 칸과 느는 칸을 열 차례로 짝지음(기준 구현의 explain). [{from, to, n}]
static func moves(s0: Array, s1: Array) -> Array:
	var dec := []
	var inc := []
	for a in 6:
		if s1[a] < s0[a]:
			dec.append([a, s0[a] - s1[a]])
		elif s1[a] > s0[a]:
			inc.append([a, s1[a] - s0[a]])
	var out := []
	var di := 0
	var ii := 0
	while di < dec.size() and ii < inc.size():
		var n: int = mini(dec[di][1], inc[ii][1])
		out.append({"from": LANDS[dec[di][0]], "to": LANDS[inc[ii][0]], "n": n})
		dec[di][1] -= n
		inc[ii][1] -= n
		if dec[di][1] == 0:
			di += 1
		if inc[ii][1] == 0:
			ii += 1
	return out
