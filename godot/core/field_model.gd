class_name FieldModel
extends RefCounted
## 겨울 들녘의 학생 모델(웹 판 model/connect/field_model.js, game/demo/js/field_model.js와 같은 파일).
## 학생 모델은 data/student_field.json(웹 판 GD_FIELD_MODEL). 셈은 웹 판과 64비트까지 같음.
## Rules가 들녘 7종의 score, stayScore, unknown, why, parts, hint를 이것으로 바꿔 씀(웹 판 FM.install).
##
## 무게(설계 10장, 15장): 기록 범위 거리(ratio)와 귀띔(hint) 셈이 GDScript에서 무거움.
## 그래서 칸 개수가 같은 판의 답을 기억함(값은 바뀌지 않음). 기억은 여러 일꾼(WorkerThreadPool)이 함께 써도 되게 잠금.
##
##   var fm := FieldModel.shared()        한 번 읽어 같이 씀
##   fm.score("crane", n)                 오는가 점수(0~1)
##   fm.judge({counts={P=4, ...}, signs=0})   판단 창구(model/serve/judge.py와 같은 답)

const PATH := "res://data/student_field.json"
## 칸 바꾸기에 나오는 들녘 칸
const PAINT := ["paddy", "marsh", "water", "reedbed", "grass", "wood"]
const UNC := " 다만 이런 땅은 기록이 드물어 덜 확실해요."
const GAIN := 0.2
const WET_ROOST := {"crane": 1.0, "stork": 1.0, "beangoose": 1.0, "wfgoose": 0.5}
const CODE2TILE := {"P": "paddy", "Q": "paddy", "S": "paddy", "M": "marsh", "W": "water", "R": "reedbed", "F": "wood", "G": "grass", "V": "house", "H": "greenhouse"}
const TNAME := {"paddy": "논", "marsh": "습지", "water": "물", "reedbed": "갈대밭", "grass": "풀밭", "wood": "숲", "house": "집터", "greenhouse": "비닐하우스"}
const LVN := ["낮음", "보통", "높음"]

static var _shared: FieldModel = null

var M: Dictionary
var mode := "core"
var H := 3.0
var species_ids: Array = []
var _land: Array
var _nl := 0
var _li := {}
var _t2l_keys: Array = []        ## tile2land의 칸 id
var _t2l_idx := PackedInt64Array() ## 그 칸의 땅 번호
var _std := PackedFloat64Array()
var _trees := {}                 ## id -> [모델, 접은 모델 다섯]. 모델 하나는 [base, 나무들]. 나무 하나는 [feat, thr, left, right, leaf]의 Packed 배열
var _cuts := {}
var _dirs := {}
var _aoa := {}                   ## id -> [ref1*w, ref5*w, e1, e5]
var _mu1: PackedFloat64Array
var _sd1: PackedFloat64Array
var _mu5: PackedFloat64Array
var _sd5: PackedFloat64Array

var _lock := Mutex.new()
var _c_score := {}
var _c_logit := {}
var _c_ratio := {}
var _c_hint := {}
var _c_lae := {}
var _c_contrib := {}
var _x_base := PackedFloat64Array()  ## 점수 기여표의 기준 판(Contrib.BASE)의 입력
## 기억한 답의 수를 넘으면 비움(판이 아주 많이 바뀌는 균형 모의에서도 쌓이지 않게)
const CACHE_MAX := 200000


static func shared() -> FieldModel:
	if _shared == null:
		_shared = FieldModel.new(Cfg.read_json(PATH))
	return _shared


static var _by_path := {}

## 다른 구역의 학생 모델(같은 꼴의 파일). 냇가: FieldModel.shared_at(FieldModel.STREAM_PATH). 셈은 들녘과 같고,
## 들녘만의 것(두루미의 잠자리, 칸 바꾸기의 귀띔과 기여표)은 쓰지 않음
static func shared_at(path: String) -> FieldModel:
	if not _by_path.has(path):
		_by_path[path] = FieldModel.new(Cfg.read_json(path))
	return _by_path[path]


const STREAM_PATH := "res://data/student_stream.json"


## 판에 모델의 땅으로 셀 칸이 하나도 없는가(냇가의 여울, 깊은 물, 둔치만 있는 판. 땅 비율이 모두 0)
func no_land(n: Dictionary) -> bool:
	for t in _t2l_keys:
		if g(n, t) > 0:
			return false
	return true


func _init(m: Dictionary) -> void:
	M = m
	_land = M.land
	_nl = _land.size()
	for i in _nl:
		_li[_land[i]] = i
	mode = M.get("boardMode", "core")
	for t in M.tile2land:
		_t2l_keys.append(t)
		_t2l_idx.append(_li[M.tile2land[t]])
	_std = PackedFloat64Array(M.stdEffort)
	var A: Dictionary = M.aoaSp
	H = A.hard
	_mu1 = PackedFloat64Array(A.mu1)
	_sd1 = PackedFloat64Array(A.sd1)
	_mu5 = PackedFloat64Array(A.mu5)
	_sd5 = PackedFloat64Array(A.sd5)
	for id in M.species:
		species_ids.append(id)
		var s: Dictionary = M.species[id]
		var folds := []
		for f in s.folds:
			folds.append(_pack_model(f))
		_trees[id] = [_pack_model(s.model), folds]
		_cuts[id] = PackedFloat64Array(s.cuts)
		_dirs[id] = s.dirs
		var e: Dictionary = A.species[id]
		_aoa[id] = [_flat(A.ref1, e["1"].w), _flat(A.ref5, e["5"].w), e["1"], e["5"]]


static func _pack_model(mod: Dictionary) -> Array:
	var trees := []
	for tr in mod.trees:
		var feat := PackedInt64Array()
		var thr := PackedFloat64Array()
		var lo := PackedInt64Array()
		var hi := PackedInt64Array()
		var leaf := PackedFloat64Array()
		for d in tr:
			if d.size() > 1:
				feat.append(int(d[0]))
				thr.append(d[1])
				lo.append(int(d[2]))
				hi.append(int(d[3]))
				leaf.append(0.0)
			else:
				feat.append(-1)
				thr.append(0.0)
				lo.append(0)
				hi.append(0)
				leaf.append(d[0])
		trees.append([feat, thr, lo, hi, leaf])
	return [float(mod.base), trees]


## 기준점 r에 무게 w를 미리 곱해 폄(값은 웹 판에서 고리 안에서 곱한 것과 같음)
static func _flat(ref: Array, w: Array) -> PackedFloat64Array:
	var out := PackedFloat64Array()
	for r in ref:
		for j in w.size():
			out.append(float(r[j]) * float(w[j]))
	return out


static func cl(v: float) -> float:
	return maxf(0.0, minf(1.0, v))


static func g(n: Dictionary, k: String) -> float:
	return float(n.get(k, 0.0))


func has(id: String) -> bool:
	return M.species.has(id)


# ---------- 칸 개수 -> 모델 입력 ----------

## 모델이 쓰는 칸 개수의 열쇠
func _land_key(n: Dictionary) -> String:
	var s := ""
	for t in _t2l_keys:
		s += Num.js_str(g(n, t)) + ","
	return s


func _cache_get(c: Dictionary, k: String) -> Variant:
	_lock.lock()
	var v = c.get(k)
	_lock.unlock()
	return v


func _cache_set(c: Dictionary, k: String, v: Variant) -> void:
	_lock.lock()
	if c.size() >= CACHE_MAX:
		c.clear()
	c[k] = v
	_lock.unlock()


## 기억한 답을 모두 지움
func clear_cache() -> void:
	_lock.lock()
	for c in [_c_score, _c_logit, _c_ratio, _c_hint, _c_lae, _c_contrib]:
		c.clear()
	_lock.unlock()


func shares(n: Dictionary) -> PackedFloat64Array:
	var s := PackedFloat64Array()
	s.resize(_nl)
	var tot := 0.0
	for i in _t2l_keys.size():
		var c := g(n, _t2l_keys[i])
		if c > 0:
			s[_t2l_idx[i]] += c
			tot += c
	if tot > 0:
		for i in _nl:
			s[i] = s[i] / tot
	return s


func features(n: Dictionary) -> PackedFloat64Array:
	var sh := shares(n)
	var x := PackedFloat64Array()
	for w in M.windows:
		if w == "1" or mode == "landscape":
			x.append_array(sh)
		else:
			var b: Array = M.background5
			var ts: float = M.tileShare["5"]
			for i in b.size():
				x.append(float(b[i]) * (1.0 - ts * 37.0) + sh[i] * ts * 37.0)
	x.append_array(_std)
	return x


# ---------- 나무 따라가기 ----------

static func _run(pm: Array, x: PackedFloat64Array) -> float:
	var s: float = pm[0]
	for tr in pm[1]:
		var feat: PackedInt64Array = tr[0]
		var thr: PackedFloat64Array = tr[1]
		var lo: PackedInt64Array = tr[2]
		var hi: PackedInt64Array = tr[3]
		var i := 0
		while feat[i] >= 0:
			i = lo[i] if x[feat[i]] <= thr[i] else hi[i]
		s += tr[4][i]
	return s


func logit(id: String, x: PackedFloat64Array) -> float:
	return _run(_trees[id][0], x)


func _logit_n(id: String, n: Dictionary) -> float:
	var k := id + "|" + _land_key(n)
	var v = _cache_get(_c_logit, k)
	if v == null:
		v = logit(id, features(n))
		_cache_set(_c_logit, k, v)
	return v


func fold_logits(id: String, x: PackedFloat64Array) -> Array:
	var out := []
	for f in _trees[id][1]:
		out.append(_run(f, x))
	return out


## 점수: 실제 지점들 사이의 순위에 맞춰 늘임. 하위 50%가 0.4 아래(낮음), 상위 10%가 0.7 위(높음)
func rank_score(id: String, z: float) -> float:
	var c: PackedFloat64Array = _cuts[id]
	var a := [0.0, 0.4, 0.7, 1.0]
	if z <= c[0]:
		return 0.0
	for k in 3:
		if z <= c[k + 1]:
			return a[k] + (a[k + 1] - a[k]) * (z - c[k]) / (c[k + 1] - c[k])
	return 1.0


## 두루미의 잠자리(문헌 규칙의 방향, 게임 규칙의 크기)
static func roost(n: Dictionary) -> float:
	return minf(1.0, (g(n, "@watergate") + g(n, "marsh") + 0.5 * g(n, "reedbed") + 0.5 * g(n, "water")) / 2.0)


static func literature(id: String, n: Dictionary) -> float:
	return 0.6 + 0.4 * roost(n) if id == "crane" else 1.0


func model_score(id: String, n: Dictionary) -> float:
	return rank_score(id, _logit_n(id, n))


func score(id: String, n: Dictionary) -> float:
	var k := id + "|" + _land_key(n) + Num.js_str(g(n, "@watergate"))
	var v = _cache_get(_c_score, k)
	if v == null:
		v = model_score(id, n) * literature(id, n)
		_cache_set(_c_score, k, v)
	return v


func basis_of(id: String) -> Dictionary:
	if id == "crane":
		return {"come": "모델과 문헌 규칙", "stay": "모델과 문헌 규칙", "note": "잠자리가 필요하다는 방향은 문헌, 0.6배라는 크기와 물꼬를 잠자리로 세는 것은 게임 규칙"}
	return {"come": "모델", "stay": "모델과 문헌 규칙"}


# ---------- 아직 모름 ----------

## 판의 땅 비율이 학습 지점들과 얼마나 먼가(종마다). r <= 1 기록 범위 안, 1 < r <= H 덜 확실, r > H 아직 모름
static func _dist(rw: PackedFloat64Array, nl: int, mu: PackedFloat64Array, sd: PackedFloat64Array, e: Dictionary, sh: PackedFloat64Array) -> float:
	var w: Array = e.w
	var z := PackedFloat64Array()
	z.resize(nl)
	for j in nl:
		z[j] = (sh[j] - mu[j]) / sd[j] * float(w[j])
	var best := INF
	var i := 0
	var size := rw.size()
	while i < size:
		var d := 0.0
		for j in nl:
			var q := z[j] - rw[i + j]
			d += q * q
			if d >= best:
				break
		if d < best:
			best = d
		i += nl
	return sqrt(best) / float(e.dbar) / float(e.T)


func ratio(id: String, n: Dictionary) -> float:
	var k := id + "|" + _land_key(n)
	var v = _cache_get(_c_ratio, k)
	if v != null:
		return v
	var sh := shares(n)
	var a: Array = _aoa[id]
	var r := _dist(a[0], _nl, _mu1, _sd1, a[2], sh)
	if mode == "landscape":
		r = maxf(r, _dist(a[1], _nl, _mu5, _sd5, a[3], sh))
	_cache_set(_c_ratio, k, r)
	return r


func unknown_sp(id: String, n: Dictionary) -> bool:
	return ratio(id, n) > H


func uncertain_sp(id: String, n: Dictionary) -> bool:
	var r := ratio(id, n)
	return r > 1 and r <= H


## 판 전체: 가장 먼 종의 r
func dissimilarity(n: Dictionary) -> float:
	var m := -INF
	for id in species_ids:
		m = maxf(m, ratio(id, n))
	return m


## 모든 종이 모름일 때만 판 전체를 모름으로 봄
func unknown(n: Dictionary) -> bool:
	for id in species_ids:
		if not unknown_sp(id, n):
			return false
	return true


# ---------- 머묾 ----------

func stay_score(id: String, n: Dictionary, care: Dictionary) -> float:
	var wg := minf(2.0, g(n, "@watergate")) * 0.05 * float(WET_ROOST.get(id, 0.0))
	var sold := g(n, "sold") / g(n, "soldable") if Num.truthy(n.get("soldable")) else 0.0
	var food := 1.0 - 0.3 * sold if id in ["crane", "beangoose", "wfgoose"] else 1.0
	return cl(score(id, n) * food * (0.74 + 0.26 * float(care.ratio)) * (0.8 if Num.truthy(n.get("intruder")) else 1.0) + wg)


# ---------- 설명: 무엇을 몇 칸 바꾸면 단계가 오르는가 ----------

static func level(s: float) -> int:
	return 2 if s >= 0.7 else (1 if s >= 0.4 else 0)


func likes(id: String, t: String) -> bool:
	var land = M.tile2land.get(t)
	if land == null:
		return false
	var d = _dirs[id].get(land)
	return d != null and d > 0


## T 칸을 k개 늘림. 빼는 칸은 풀밭부터, 그다음 이 이웃이 바라지 않는 칸 가운데 많은 것부터
func add_tiles(id: String, n: Dictionary, T: String, k: int) -> Variant:
	var m := n.duplicate()
	m[T] = g(m, T) + k
	var left := float(k)
	var rest := PAINT.filter(func(d): return d != "grass")
	Num.stable_sort(rest, func(a, b): return g(m, b) - g(m, a))
	var order := ["grass"] + rest
	for D in order:
		if D == T or likes(id, D) or M.tile2land.get(D) == M.tile2land.get(T):
			continue
		var t := minf(left, g(m, D))
		m[D] = g(m, D) - t
		left -= t
		if left == 0:
			break
	return null if left != 0 else m


static func remove_tiles(n: Dictionary, T: String, k: int) -> Variant:
	if g(n, T) < k:
		return null
	var m := n.duplicate()
	m[T] = g(m, T) - k
	m["grass"] = g(m, "grass") + k
	return m


## 늘리라고 권할 칸: 바탕 칸(풀밭)은 그것을 바라는 이웃에게만
func add_targets(id: String) -> Array:
	return PAINT.filter(func(t): return t != "grass" or likes(id, t))


## 귀띔은 문헌 방향이 있는 땅만 권함(12월 8일, 학생 JSON의 hintRule "literature"). 웹 판 field_model.js, model/serve/judge.py와 같음.
## 늘리라는 말은 늘수록 좋은 땅, 줄이라는 말은 늘수록 나쁜 땅만. 판단(점수)은 그대로이고 권하는 말만 가림
func _lit_only() -> bool:
	return str(M.get("hintRule", "")) == "literature"


func _dir_of(id: String, t: String) -> float:
	return float(M.species[id].dirs.get(M.tile2land[t], 0))


func _ok_add(id: String, t: String) -> bool:
	return not _lit_only() or _dir_of(id, t) > 0


func _ok_rm(id: String, t: String) -> bool:
	return not _lit_only() or _dir_of(id, t) < 0


## 가장 적게 바꿔 단계가 오르는 길. { T, k, L, less, m, agree, stable } 또는 null.
## 무거움(이 컴퓨터에서 한 번 수십~수백 ms). 같은 판의 답은 기억함
func hint(id: String, n: Dictionary) -> Variant:
	var key := id + "|" + Rules.n_key(n)
	_lock.lock()
	var hit := _c_hint.has(key)
	var v = _c_hint.get(key)
	_lock.unlock()
	if hit:
		return v
	v = _hint(id, n)
	_cache_set(_c_hint, key, v)
	return v


## 이 판의 설명에 드는 셈(모든 종의 기록 범위 거리, 이 종의 귀띔과 모자란 것, 점수 기여표)을 이미 해 두었는가
func explain_ready(id: String, n: Dictionary) -> bool:
	var lk := _land_key(n)
	var nk := id + "|" + Rules.n_key(n)
	var ck := _contrib_key(id, n)
	_lock.lock()
	var hit := _c_hint.has(nk) and _c_lae.has(nk) and _c_contrib.has(ck)
	for o in species_ids:
		hit = hit and _c_ratio.has(o + "|" + lk)
	_lock.unlock()
	return hit


## 설명에 드는 셈을 모두 돌려 기억에 넣음(따로 도는 일에서 부름)
func warm(id: String, n: Dictionary) -> void:
	for o in species_ids:
		ratio(o, n)
	hint(id, n)
	lack_and_excess(id, n)
	contrib(id, n)


# ---------- 점수 기여표 (core/contrib.gd) ----------

## 기여표의 열쇠: 칸 개수(모델이 보는 것)와, 두루미면 잠자리 값(물꼬 수를 씀)
func _contrib_key(id: String, n: Dictionary) -> String:
	return id + "|" + _land_key(n) + ("|" + Num.js_str(roost(n)) if id == "crane" else "")


## 처음 땅과 견준 땅마다의 기여, 말과 막대. 모름이거나 모델에 없는 종이면 Contrib.empty().
## 판이 바뀔 때만 셈하고 답을 기억함(따로 도는 일에서 불러도 됨)
func contrib(id: String, n: Dictionary) -> Dictionary:
	if not has(id):
		return Contrib.empty()
	var key := _contrib_key(id, n)
	var v = _cache_get(_c_contrib, key)
	if v != null:
		return v
	var res: Dictionary
	if unknown(n) or ratio(id, n) > H:
		res = Contrib.empty()
	else:
		var x := features(n)
		var z := _base_x()
		var c := Contrib.new(x.size())
		var main := c.shap(_trees[id][0], x, z)
		var folds := []
		for f in _trees[id][1]:
			folds.append(c.shap(f, x, z))
		var cu: PackedFloat64Array = _cuts[id]
		res = Contrib.explain(main, folds, x, z, cu[2] - cu[1], roost(n) if id == "crane" else -1.0, _dirs[id], _land)
	_cache_set(_c_contrib, key, res)
	return res


func _base_x() -> PackedFloat64Array:
	_lock.lock()
	if _x_base.is_empty():
		_x_base = features(Contrib.BASE)
	var x := _x_base
	_lock.unlock()
	return x


func _hint(id: String, n: Dictionary) -> Variant:
	var L := level(score(id, n))
	if L == 2:
		return null
	var best = null
	var tries := []
	for T in add_targets(id):
		if not _ok_add(id, T):
			continue
		for k in range(1, 11):
			tries.append([T, k, false])
	for T in ["greenhouse", "wood"]:
		if not _ok_rm(id, T):
			continue
		for k in range(1, int(minf(10.0, g(n, T))) + 1):
			tries.append([T, k, true])
	for t in tries:
		if best != null and t[1] >= best.k:
			continue
		var m = remove_tiles(n, t[0], t[1]) if t[2] else add_tiles(id, n, t[0], t[1])
		if m == null:
			continue
		if level(score(id, m)) > L and not unknown_sp(id, m) and not uncertain_sp(id, m):
			best = {"T": t[0], "k": t[1], "L": L, "less": t[2], "m": m}
	if best == null:
		return null
	# 흔들리지 않는가: 지역 하나씩 뺀 학생 다섯 가운데 넷 이상이 같은 바꾸기로 점수가 오른다고 볼 때만 보여 줌
	var x0 := features(n)
	var x1 := features(best.m)
	var f0 := fold_logits(id, x0)
	var f1 := fold_logits(id, x1)
	var l0 := literature(id, n)
	var l1 := literature(id, best.m)
	var agree := 0
	for i in f0.size():
		if rank_score(id, f1[i]) * l1 > rank_score(id, f0[i]) * l0:
			agree += 1
	best.agree = agree
	best.stable = agree >= 4
	return best


## 두 칸을 더했을 때 가장 많이 오르는 칸(모자란 것), 두 칸을 뺐을 때 가장 많이 오르는 칸(많아 꺼리는 것). { lack, excess }
func lack_and_excess(id: String, n: Dictionary) -> Dictionary:
	var key := id + "|" + Rules.n_key(n)
	var v = _cache_get(_c_lae, key)
	if v == null:
		v = _lack_and_excess(id, n)
		_cache_set(_c_lae, key, v)
	return v


func _lack_and_excess(id: String, n: Dictionary) -> Dictionary:
	var x0 := _logit_n(id, n)
	var lack = null
	var excess = null
	if id == "crane" and roost(n) < 1:
		var mm = add_tiles(id, n, "marsh", 1)
		return {"lack": {"T": "marsh" if mm != null and not unknown_sp(id, mm) and not uncertain_sp(id, mm) else "water", "g": 1}, "excess": null}
	for T in add_targets(id):
		if not _ok_add(id, T):
			continue
		var m = add_tiles(id, n, T, 2)
		if m == null or unknown_sp(id, m):
			continue
		var gg := _logit_n(id, m) - x0
		if gg > GAIN and (lack == null or gg > lack.g):
			lack = {"T": T, "g": gg}
	for T in ["greenhouse", "wood", "grass", "paddy", "water", "marsh", "reedbed"]:
		if not _ok_rm(id, T):
			continue
		var m = remove_tiles(n, T, 2)
		if m == null:
			continue
		var gg := _logit_n(id, m) - x0
		if gg > GAIN and (excess == null or gg > excess.g):
			excess = {"T": T, "g": gg}
	return {"lack": lack, "excess": excess}


## 다른 이웃이 내려가는가(conflict 귀띔). h는 hint의 답에 n0을 더한 것
func conflict(id: String, h: Dictionary, ids: Array) -> Variant:
	for o in ids:
		if o == id or not has(o):
			continue
		if level(score(o, h.m)) < level(score(o, h.n0)):
			return o
	return null


# ---------- 판단 창구 (model/serve/judge.py와 같은 답) ----------

## 입력 { counts: {P 논, Q 물 댄 논, M 습지, W 물, R 갈대밭, F 숲, G 풀밭, V 집터, H 비닐하우스, S 볏짚 판 논}, signs: 푯말 수 }
static func to_counts(inp: Dictionary) -> Dictionary:
	var c: Dictionary = inp.get("counts", {})
	var n := {}
	for t in TNAME:
		n[t] = 0.0
	for k in c:
		if CODE2TILE.has(k):
			n[CODE2TILE[k]] += float(c[k])
	n["@watergate"] = float(c.get("Q", 0))
	n.sold = float(c.get("S", 0))
	n.soldable = float(c.get("P", 0)) + float(c.get("Q", 0)) + float(c.get("S", 0))
	n["@sign"] = float(inp.get("signs", 0))
	n.intruder = 1 if Num.truthy(inp.get("intruder")) else 0
	n.cells = 0.0
	for t in TNAME:
		n.cells += n[t]
	return n


static func _care_of(n: Dictionary) -> Dictionary:
	var c := 1.0 if g(n, "@sign") > 0 else 0.0
	var left := 1.0 - g(n, "sold") / g(n, "soldable") if Num.truthy(n.get("soldable")) else 0.0
	if g(n, "soldable") >= 2 and left >= 0.7:
		c += 1
	return {"ratio": minf(1.0, c / 3.0)}


func _judge_text(id: String, n: Dictionary, unk: bool) -> String:
	if unk or unknown_sp(id, n):
		return "이런 땅은 관찰 기록에 거의 없어요. 그래서 예보는 짐작하지 않고 모른다고 말해요."
	return _judge_text0(id, n) + (UNC if uncertain_sp(id, n) else "")


func _judge_text0(id: String, n: Dictionary) -> String:
	var nm: String = M.species[id].name
	if level(score(id, n)) == 2:
		return Text.josa(nm, "이/가") + " 올 가능성이 높아요. 그래도 매번 오는 건 아니에요. 머물게 하려면 조용히 지켜보고 돌봄 아이템을 놓아 보세요."
	var h = hint(id, n)
	if h != null and h.stable:
		return Text.josa(TNAME[h.T], "을/를") + " " + Num.js_str(h.k) + ("칸 줄이면 " if h.less else "칸 더 두면 ") + Text.josa(nm, "이/가") + " 올 가능성이 '" + LVN[h.L + 1] + "'으로 올라가요."
	var le := lack_and_excess(id, n)
	var r := Text.josa(nm, "은/는") + " 칸 몇 개로는 부족해요."
	if le.lack != null:
		r += " " + Text.josa(TNAME[le.lack.T], "이/가") + " 더 있으면 좋아요."
	if le.excess != null:
		r += " " + Text.josa(TNAME[le.excess.T], "이/가") + " 많아 꺼려요."
	return r


static func _r3(v: float) -> float:
	return Num.js_round(v * 1000.0) / 1000.0


## 판단 창구. 답의 꼴과 차례는 웹 판 FM.judge와 같음(Num.js_json으로 쓰면 글자까지 같음)
func judge(inp: Dictionary) -> Dictionary:
	var n := to_counts(inp)
	var d := dissimilarity(n)
	var unk := unknown(n)
	var out := {"zone": "field", "mode": mode, "unknown": unk, "distance": _r3(d), "species": {}}
	var care := _care_of(n)
	for id in species_ids:
		var c := score(id, n)
		var st := stay_score(id, n, care)
		var r := ratio(id, n)
		out.species[id] = {"name": M.species[id].name, "come": _r3(c), "comeLevel": LVN[level(c)], "stay": _r3(st), "stayLevel": LVN[level(st)],
			"unknown": r > H, "uncertain": r > 1 and r <= H, "distance": _r3(r), "text": _judge_text(id, n, unk), "basis": basis_of(id)}
	return out
