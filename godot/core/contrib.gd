class_name Contrib
extends RefCounted
## 점수 기여표(사양은 저장소 밖 model/experiments/score_contrib/앱_사양.md, 기준 구현 contrib_ref.py).
## AI 판단 표에서 종을 펼치면, 처음 땅(기준 판 BASE)과 견주어 어느 땅이 그 종의 판단을 올리고 내렸는지를 말 두세 줄과 막대로 보임.
## 판단 숫자(점수, 단계, 머묾, 모름)는 바꾸지 않고 읽기만 함. 겨울 들녘의 학생 모델에만 있음(웹 판과 판단 서버에는 없음).
##
## 셈: 학생 모델의 로짓 위에서 기준 판 하나에 대한 정확한 섀플리 값(나무를 따라가는 셈). 기여의 합 = 로짓(판) - 로짓(기준).
## 1km와 5km의 같은 땅은 한 묶음(지금의 landscape에서는 늘 같은 값). 지역 뺀 학생 다섯도 같은 셈을 해서 부호가 같은 수(동의)를 셈.
## 더하기, 곱하기, 나누기, 견주기만 써서 운영체제에 기대지 않음. 곱하고 나누는 차례는 기준 구현과 같게 지킴(비트까지 같음).
##
## 화면은 Game.contrib(구역, 종)을 부름. 답의 꼴은 core/README.md "점수 기여표". 셈은 FieldModel.contrib가 하고 답을 기억함.

const NL := 8   ## 땅 수(논 마른들 숲 물 습지 건물 시설 바다). 학생 JSON의 land 차례
const NG := 11  ## 묶음 수: 땅 8 + 조사 조건 3(판과 기준이 늘 같아 기여 0)
const F := [1.0, 1.0, 2.0, 6.0, 24.0, 120.0, 720.0, 5040.0, 40320.0, 362880.0, 3628800.0, 39916800.0]
## 기준 판: 겨울 들녘의 처음 땅(논 14, 풀밭 15, 숲 7, 집 1)
const BASE := {"paddy": 14, "grass": 15, "wood": 7, "house": 1}
## 보일 땅: 한 단계 폭으로 나눈 기여가 이만큼 이상이고, 지역 뺀 학생 다섯 가운데 이만큼 이상이 같은 쪽
const SHOW := 0.10
const BIG := 0.50
const AGREE := 4
## 땅 차례(0~6)의 화면 이름. 습지는 습지와 갈대밭, 건물은 집터와 길과 정자
const NAME := ["논", "풀밭", "숲", "물", "습지", "건물", "비닐하우스"]
## "자세히" 끝에 붙이는 한 줄
const NOTE := "예보가 반응한 땅이에요. 땅이 새를 부른다는 뜻은 아니에요."
const NONE_LINE := "처음 땅과 견주어 판단을 크게 바꾼 땅은 아직 없어요."

var _gr := PackedInt64Array()
var _a := PackedByteArray()
var _b := PackedByteArray()
var _seen := PackedByteArray()
var _phi := PackedFloat64Array()
var _x: PackedFloat64Array
var _z: PackedFloat64Array


## nf: 입력 수(학생 JSON의 features 수). 셈 상자 하나는 한 일에서만 씀(따로 도는 일끼리 나누지 않음)
func _init(nf: int) -> void:
	for f in nf:
		_gr.append(f % NL if f < 2 * NL else NL + (f - 2 * NL))
	_a.resize(NG)
	_b.resize(NG)
	_seen.resize(NG)
	_phi.resize(NG)


## 보이지 않는 답(모름, 모델이 없는 종). 꼴은 explain의 답과 같음
static func empty() -> Dictionary:
	return {"shown": false, "phi": [], "agree": [], "lines": [], "bars": [], "note": ""}


## pm: FieldModel의 팩한 모델 [base, 나무들], x: 판의 입력, z: 기준의 입력. 돌려주는 것: 묶음 11개의 기여(앞의 7개가 판에 있는 땅)
func shap(pm: Array, x: PackedFloat64Array, z: PackedFloat64Array) -> PackedFloat64Array:
	_x = x
	_z = z
	_phi.fill(0.0)
	for tr in pm[1]:
		_a.fill(1)
		_b.fill(1)
		_seen.fill(0)
		_go(tr, 0)
	return _phi.duplicate()


## 뿌리에서 깊이 우선, 왼쪽(x <= thr) 먼저. 묶음마다 a(판이 이 길을 따름), b(기준이 따름), seen
func _go(tr: Array, i: int) -> void:
	var feat: PackedInt64Array = tr[0]
	var f := feat[i]
	if f < 0:
		_leaf(tr[4][i])
		return
	var thr: float = tr[1][i]
	var g := _gr[f]
	var xl := _x[f] <= thr
	var zl := _z[f] <= thr
	var oa := _a[g]
	var ob := _b[g]
	var os := _seen[g]
	for side in [true, false]:
		var na := 1 if (oa == 1 and xl == side) else 0
		var nb := 1 if (ob == 1 and zl == side) else 0
		if na == 0 and nb == 0:
			continue
		_a[g] = na
		_b[g] = nb
		_seen[g] = 1
		_go(tr, tr[2][i] if side else tr[3][i])
	_a[g] = oa
	_b[g] = ob
	_seen[g] = os


func _leaf(v: float) -> void:
	var p := 0
	var q := 0
	for g in NG:
		if _seen[g] == 1:
			if _a[g] == 1 and _b[g] == 0:
				p += 1
			elif _b[g] == 1 and _a[g] == 0:
				q += 1
	if p + q == 0:
		return
	var wp := 0.0
	var wn := 0.0
	if p > 0:
		wp = v * F[p - 1] * F[q] / F[p + q]
	if q > 0:
		wn = v * F[p] * F[q - 1] / F[p + q]
	for g in NG:
		if _seen[g] == 1:
			if _a[g] == 1 and _b[g] == 0:
				_phi[g] += wp
			elif _b[g] == 1 and _a[g] == 0:
				_phi[g] -= wn


## 파이썬 round와 같은 반올림(같으면 짝수 쪽)
static func round_even(v: float) -> float:
	var r := floorf(v)
	var d := v - r
	if d > 0.5 or (d == 0.5 and fmod(r, 2.0) != 0.0):
		r += 1.0
	return r


## 말과 막대. main: 본 모델의 기여, folds: 지역 뺀 학생 다섯의 기여, x, z: 판과 기준의 입력, unit: 한 단계 폭(cuts[2] - cuts[1]),
## roost: 두루미면 잠자리 값(FieldModel.roost), 아니면 -1, dirs: 학생 JSON의 문헌 방향(땅 이름 -> 값), lands: 땅 이름 차례
static func explain(main: PackedFloat64Array, folds: Array, x: PackedFloat64Array, z: PackedFloat64Array, unit: float, roost: float,
		dirs: Dictionary, lands: Array) -> Dictionary:
	var agree := []
	var items := []
	for g in 7:
		var k := 0
		for f in folds:
			var fv: float = f[g]
			if fv != 0.0 and (fv > 0.0) == (main[g] > 0.0):
				k += 1
		agree.append(k)
		var s := main[g] / unit
		if absf(s) < SHOW or k < AGREE:
			continue
		items.append({"land": g, "s": s, "more": x[g] > z[g], "big": absf(s) >= BIG})
	# 줄: |s| 큰 차례(같으면 땅 번호 작은 쪽)에서 처음 나오는 올림 하나와 내림 하나, 올림 먼저
	var by_abs := items.duplicate()
	by_abs.sort_custom(func(p, q): return absf(p.s) > absf(q.s) or (absf(p.s) == absf(q.s) and p.land < q.land))
	var up = null
	var dn = null
	for it in by_abs:
		if up == null and it.s > 0:
			up = it
		if dn == null and it.s < 0:
			dn = it
	var lines := []
	for it in [up, dn]:
		if it == null:
			continue
		var w: String = Text.josa(NAME[it.land], "이/가") + (" 늘어 " if it.more else " 줄어 ") + ("크게 " if it.big else "") + ("올렸어요." if it.s > 0 else "내렸어요.")
		lines.append(w if lines.size() > 0 else "처음 땅보다 " + w)
	if lines.is_empty():
		lines.append(NONE_LINE)
	if roost >= 0.0:
		if roost >= 1.0:
			lines.append("잠잘 물가(습지나 물)가 있어 올렸어요.")
		elif roost == 0.0:
			lines.append("잠잘 물가(습지나 물)가 모자라 낮춰 봤어요.")
		else:
			lines.append("잠잘 물가(습지나 물)가 조금 있어 덜 낮췄어요.")
	# 막대: s 큰 차례(같으면 땅 번호)
	var by_s := items.duplicate()
	by_s.sort_custom(func(p, q): return p.s > q.s or (p.s == q.s and p.land < q.land))
	var bars := []
	for it in by_s:
		var d = dirs.get(lands[it.land], 0)
		bars.append({"land": it.land, "name": NAME[it.land], "dir": "up" if it.s > 0 else "down", "change": "more" if it.more else "less",
			"len": round_even(minf(1.0, absf(it.s) / 1.5) * 20.0) / 20.0, "lit": d != null and float(d) != 0.0})
	var phi := []
	for g in 7:
		phi.append(main[g])
	return {"shown": true, "phi": phi, "agree": agree, "lines": lines, "bars": bars, "note": NOTE}
