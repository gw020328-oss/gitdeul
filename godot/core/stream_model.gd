class_name StreamModel
extends RefCounted
## 봄 냇가의 학생 모델(GD-32 첫 판, model/export/student_stream.json의 복사본 data/student_stream.json).
## 들녘의 FieldModel(core/field_model.gd)을 본떠 만듦. 파일의 꼴이 같아서 셈도 같음.
## 냇가에서 모델이 있는 일곱 종(어름치, 감돌고기, 쏘가리, 은어, 피라미, 참갈겨니, 버들치)의 "올 가능성"을 셈함.
## 수달, 원앙처럼 모델이 없는 종은 여기 없음(has()가 false). 그 종은 지금처럼 임시 규칙으로 돎.
##
##   var sm := StreamModel.shared()           한 번 읽어 같이 씀
##   sm.score("eoreumchi", n)                 오는가 점수(0~1). n은 칸 개수 {riffle=2, bankwood=3, ...}
##   sm.unknown_sp("eoreumchi", n)            이런 판은 기록에 거의 없어 모름인가
##
## 들녘과 다른 점
## - 칸: 물가 숲(bankwood) 숲, 논밭(farm) 농경지, 마을(village) 건물, 보(weir) 물(짐작).
##   여울(riffle), 깊은 물(pool), 둔치(bank)는 땅 지도에 짝이 없어 세지 않음(파일의 tileNoLand)
## - 땅 칸이 하나도 없는 판(여울과 깊은 물만 있는 판)은 모델이 볼 것이 없으므로 모름으로 봄
## - 문헌 규칙(들녘 두루미의 잠자리 같은 것)은 아직 없음. 모든 종의 근거가 "모델". GD-45에서 정함

const PATH := "res://data/student_stream.json"
## 귀띔을 셀 때 쓰는 냇가 칸(땅 지도에 짝이 있는 것만)
const PAINT := ["bankwood", "farm", "village", "weir"]
## 늘린 칸 자리를 내주는 빈 땅
const FILLER := "bank"
const UNC := " 다만 이런 땅은 기록이 드물어 덜 확실해요."
const GAIN := 0.2
const TNAME := {"riffle": "여울", "pool": "깊은 물", "bankwood": "물가 숲", "farm": "논밭", "village": "마을", "weir": "보", "bank": "둔치"}

static var _shared: StreamModel = null

var M: Dictionary
var H := 3.0                      ## 기록과의 거리가 이것을 넘으면 "아직 모름"
var species_ids: Array = []
var _nl := 0                      ## 땅 가짓수(6)
var _t2l_keys: Array = []         ## tile2land의 칸 id
var _t2l_idx := PackedInt64Array() ## 그 칸의 땅 번호
var _std := PackedFloat64Array()  ## 땅 뒤에 붙는 고정 입력(조사 차례 1)
var _trees := {}                  ## id -> [모델, 접은 모델 다섯]
var _cuts := {}                   ## id -> 점수로 늘일 때 쓰는 로짓 네 개
var _aoa := {}                    ## id -> [ref1*w, ref5*w, e1, e5]
var _mu1: PackedFloat64Array
var _sd1: PackedFloat64Array
var _mu5: PackedFloat64Array
var _sd5: PackedFloat64Array

## 같은 판의 답을 기억함(값은 바뀌지 않음). 여러 일꾼이 함께 써도 되게 잠금
var _lock := Mutex.new()
var _c_logit := {}
var _c_ratio := {}
const CACHE_MAX := 200000


## 꼭 맞게 읽음(Num.parse_json의 exact). 냇가 나무의 문턱은 반올림하지 않은 17자리 숫자라서
## 빠른 길로 읽으면 끝자리(1 ulp)가 달라져 갈림이 바뀜(조사 지점 44번째의 어름치 로짓이 0.013 어긋났음). 읽기가 0.25초쯤 더 걸림
static func shared() -> StreamModel:
	if _shared == null:
		_shared = StreamModel.new(Num.parse_json(FileAccess.get_file_as_string(PATH), true))
	return _shared


# ---------- 1. 파일 읽기 ----------

func _init(m: Dictionary) -> void:
	M = m
	var land: Array = M.land
	_nl = land.size()
	for t in M.tile2land:
		_t2l_keys.append(t)
		_t2l_idx.append(land.find(M.tile2land[t]))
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
			folds.append(FieldModel._pack_model(f))
		_trees[id] = [FieldModel._pack_model(s.model), folds]
		_cuts[id] = PackedFloat64Array(s.cuts)
		var e: Dictionary = A.species[id]
		_aoa[id] = [FieldModel._flat(A.ref1, e["1"].w), FieldModel._flat(A.ref5, e["5"].w), e["1"], e["5"]]


static func g(n: Dictionary, k: String) -> float:
	return float(n.get(k, 0.0))


func has(id: String) -> bool:
	return M.species.has(id)


# ---------- 2. 칸 개수 -> 모델 입력 ----------

## 땅 지도에 짝이 있는 칸의 수
func land_count(n: Dictionary) -> float:
	var tot := 0.0
	for t in _t2l_keys:
		tot += maxf(0.0, g(n, t))
	return tot


## 땅 여섯 가지의 비율(합 1). 땅 칸이 없으면 모두 0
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


## 모델 입력 13개: 1km 창의 땅 비율 6, 5km 창의 땅 비율 6(냇가는 판이 둘레 5km까지를 그린 것이라 둘이 같음), 조사 차례 1
func features(n: Dictionary) -> PackedFloat64Array:
	var sh := shares(n)
	var x := PackedFloat64Array()
	for w in M.windows:
		x.append_array(sh)
	x.append_array(_std)
	return x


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


func clear_cache() -> void:
	_lock.lock()
	_c_logit.clear()
	_c_ratio.clear()
	_lock.unlock()


# ---------- 3. 나무 따라가기 ----------

## 로짓(점수로 늘이기 전의 값). 나무 따라가기는 FieldModel._run과 같은 걸음
func logit(id: String, x: PackedFloat64Array) -> float:
	return FieldModel._run(_trees[id][0], x)


func fold_logits(id: String, x: PackedFloat64Array) -> Array:
	var out := []
	for f in _trees[id][1]:
		out.append(FieldModel._run(f, x))
	return out


func _logit_n(id: String, n: Dictionary) -> float:
	var k := id + "|" + _land_key(n)
	var v = _cache_get(_c_logit, k)
	if v == null:
		v = logit(id, features(n))
		_cache_set(_c_logit, k, v)
	return v


# ---------- 4. 점수 ----------

## 로짓을 실제 조사 지점들 사이의 순위에 맞춰 0~1로 늘임. 하위 50%가 0.4 아래(낮음), 상위 10%가 0.7 위(높음)
func rank_score(id: String, z: float) -> float:
	var c: PackedFloat64Array = _cuts[id]
	var a := [0.0, 0.4, 0.7, 1.0]
	if z <= c[0]:
		return 0.0
	for k in 3:
		if z <= c[k + 1]:
			return a[k] + (a[k + 1] - a[k]) * (z - c[k]) / (c[k + 1] - c[k])
	return 1.0


## 오는가 점수(0~1). 지금은 모델만(문헌 규칙 없음)
func score(id: String, n: Dictionary) -> float:
	return rank_score(id, _logit_n(id, n))


static func level(s: float) -> int:
	return 2 if s >= 0.7 else (1 if s >= 0.4 else 0)


func basis_of(_id: String) -> Dictionary:
	return {"come": "모델", "stay": "모델과 문헌 규칙"}


# ---------- 5. 아직 모름 ----------

## 판의 땅 비율이 조사 지점들과 얼마나 먼가(종마다). r <= 1 기록 범위 안, 1 < r <= H 덜 확실, r > H 아직 모름.
## 땅 칸이 하나도 없으면 INF(모름)
func ratio(id: String, n: Dictionary) -> float:
	if land_count(n) <= 0:
		return INF
	var k := id + "|" + _land_key(n)
	var v = _cache_get(_c_ratio, k)
	if v != null:
		return v
	var sh := shares(n)
	var a: Array = _aoa[id]
	var r := maxf(FieldModel._dist(a[0], _nl, _mu1, _sd1, a[2], sh), FieldModel._dist(a[1], _nl, _mu5, _sd5, a[3], sh))
	_cache_set(_c_ratio, k, r)
	return r


func unknown_sp(id: String, n: Dictionary) -> bool:
	return ratio(id, n) > H


func uncertain_sp(id: String, n: Dictionary) -> bool:
	var r := ratio(id, n)
	return r > 1 and r <= H


## 모든 종이 모름일 때만 판 전체를 모름으로 봄
func unknown(n: Dictionary) -> bool:
	for id in species_ids:
		if not unknown_sp(id, n):
			return false
	return true


# ---------- 6. 모자란 것(냇가 AI는 "무엇이 모자란지만 말해 준다") ----------

## 문헌 방향(파일의 dirs). +1 늘수록 좋음, -1 늘수록 나쁨, 0 안 묶음
func dir_of(id: String, t: String) -> float:
	var land = M.tile2land.get(t)
	if land == null:
		return 0.0
	return float(M.species[id].dirs.get(land, 0))


func likes(id: String, t: String) -> bool:
	return dir_of(id, t) > 0


## T 칸을 k개 늘림. 자리는 둔치부터, 그다음 이 종이 바라지 않는 칸 가운데 많은 것부터 내줌
func add_tiles(id: String, n: Dictionary, T: String, k: int) -> Variant:
	var m := n.duplicate()
	m[T] = g(m, T) + k
	var left := float(k)
	var rest := PAINT.duplicate()
	Num.stable_sort(rest, func(a, b): return g(m, b) - g(m, a))
	for D in [FILLER] + rest:
		if D == T or likes(id, D):
			continue
		var t := minf(left, g(m, D))
		m[D] = g(m, D) - t
		left -= t
		if left == 0:
			break
	return null if left != 0 else m


## T 칸을 k개 빼고 둔치로 돌림
static func remove_tiles(n: Dictionary, T: String, k: int) -> Variant:
	if g(n, T) < k:
		return null
	var m := n.duplicate()
	m[T] = g(m, T) - k
	m[FILLER] = g(m, FILLER) + k
	return m


## 두 칸을 더했을 때 로짓이 가장 많이 오르는 칸(lack), 두 칸을 뺐을 때 가장 많이 오르는 칸(excess). { lack, excess }
## 귀띔은 문헌 방향이 있는 땅만 권함(hintRule "literature"): 늘리라는 말은 +, 줄이라는 말은 -인 칸만
func lack_and_excess(id: String, n: Dictionary) -> Dictionary:
	var x0 := _logit_n(id, n)
	var lack = null
	var excess = null
	for T in PAINT:
		if dir_of(id, T) <= 0:
			continue
		var m = add_tiles(id, n, T, 2)
		if m == null or unknown_sp(id, m):
			continue
		var gg := _logit_n(id, m) - x0
		if gg > GAIN and (lack == null or gg > lack.g):
			lack = {"T": T, "g": gg}
	for T in PAINT:
		if dir_of(id, T) >= 0:
			continue
		var m = remove_tiles(n, T, 2)
		if m == null or unknown_sp(id, m):
			continue
		var gg := _logit_n(id, m) - x0
		if gg > GAIN and (excess == null or gg > excess.g):
			excess = {"T": T, "g": gg}
	return {"lack": lack, "excess": excess}
