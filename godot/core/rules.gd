class_name Rules
extends RefCounted
## AI 판단(웹 판 rules.js와, 그 위에 들녘 7종을 학생 모델로 바꾸는 field_model.js의 install).
## 판단은 칸 종류별 개수(counts)로 함. 칸의 자리는 쓰지 않음.
## - 들녘 7종: 학생 모델(FieldModel). 모델이 없으면 손으로 적은 임시 규칙(FIELD)
## - 다른 구역: 학생 모델 자리(models). data/student_<구역>.json 이 있으면 load_model 로 읽어 set_model 로 꽂음(GD-57).
##   어느 종을 모델로 볼지는 config.json 의 modelUse.<구역>(표가 없는 구역은 모델에 든 종 모두). 모델이 문헌 규칙보다 잘 맞힐 때만 model.
##   점수 = 모델 점수(둘레의 땅: 모델의 tile2land 에 든 칸) x 문헌 규칙 점수(땅 짝이 없는 칸과 아이템의 likes, dislikes만으로
##   지금 규칙을 셈한 것). 들녘 두루미의 "모델 x 잠잘 물가"와 같은 곱. 땅으로 셀 칸이 하나도 없는 판은 규칙으로 판단
## - 나머지 종: 자료의 likes, dislikes로 만든 규칙
##
##   var rl := Rules.new(content, store)       store는 지금 판(S)을 읽으려고 둠(흔적을 찾았는가)
##   var n := rl.counts("field")              칸 종류별 개수. 아이템은 "@id"
##   rl.score(id, n), rl.level(s), rl.stay_score(id, n, zone_id), rl.unknown(zone_id, n)
##   rl.explain(zone_id, id, n)               AI 패널의 한 줄(무거울 수 있음. Game.request_explain을 씀)

const NEED := {"strong": 5.0, "some": 3.0, "item": 2.0}
const WGT := {"strong": 2.0, "some": 1.0, "item": 0.6}
const PEN := {"strong": {"pen": 0.85, "free": 1.0, "span": 5.0}, "some": {"pen": 0.5, "free": 2.0, "span": 6.0}}
const FIELD_IDS := ["crane", "swan", "stork", "kestrel", "beangoose", "wfgoose", "mallard"]
const FIELD_OPTS := {
	"crane": ["paddy", "@watergate", "marsh"], "swan": ["water", "reedbed", "marsh"], "stork": ["marsh", "@watergate", "paddy"],
	"kestrel": ["grass", "paddy"], "beangoose": ["paddy", "water", "marsh"], "wfgoose": ["paddy"], "mallard": ["water", "marsh"],
}

var content: Content
var store: Store
## 구역마다의 학생 모델(구역 id -> FieldModel). 없는 구역은 규칙. 웹 판과 금본은 들녘 것만으로 셈
var models := {}
## 들녘의 학생 모델. null이면 손으로 적은 임시 규칙(models.field 와 같은 것)
var fm: FieldModel:
	get:
		return models.get("field")
	set(v):
		set_model("field", v)
var CFG: Dictionary


func _init(c: Content, st: Store = null, field_model: FieldModel = null) -> void:
	content = c
	store = st
	fm = field_model
	CFG = Cfg.d()


static func cl(v: float) -> float:
	return maxf(0.0, minf(1.0, v))


static func g(n: Dictionary, k: String) -> float:
	return float(n.get(k, 0.0))


## 칸 종류별 개수. 아이템은 '@id'로 셈(놓을 수 있는 칸에 놓인 것만)
func counts(zone_id: String, Zopt: Variant = null) -> Dictionary:
	var z: Dictionary = content.zone(zone_id)
	var Z: Dictionary = Zopt if Zopt != null else store.S.z[zone_id]
	var n := {"cells": 0, "sold": 0, "soldable": 0}
	for t in z.tiles:
		n[t.id] = 0
	for i in z.items:
		n["@" + i.id] = 0
	var small_on: Array = z.smallOn
	var items: Dictionary = Z.items
	var sold: Dictionary = Z.sold
	for k in Z.tiles:
		var t: String = Z.tiles[k]
		n[t] = n.get(t, 0) + 1
		n.cells += 1
		if t in small_on:
			n.soldable += 1
			if Num.truthy(sold.get(k)):
				n.sold += 1
		var it = items.get(k)
		if Num.truthy(it):
			for id in it:
				var def = z.item.get(id)
				if def != null and ("*" in def.placeOn or t in def.placeOn):
					n["@" + id] += 1
	n.intruder = 1 if Num.truthy(Z.intruder) else 0
	return n


## 칸 개수의 열쇠(답을 기억할 때)
static func n_key(n: Dictionary) -> String:
	var parts := PackedStringArray()
	for k in n:
		parts.append(k + "=" + Num.js_str(n[k]))
	return ";".join(parts)


# ---------- 들녘의 임시 규칙 (학생 모델이 없을 때) ----------

static func _f(n: Dictionary) -> Dictionary:
	return {"P": g(n, "paddy"), "Q": g(n, "@watergate"), "M": g(n, "marsh"), "W": g(n, "water"), "R": g(n, "reedbed"),
		"F": g(n, "wood"), "G": g(n, "grass"), "H": g(n, "greenhouse"), "S": g(n, "sold"), "N": g(n, "cells") if Num.truthy(n.get("cells")) else 37.0}


static func _open(a: Dictionary) -> float:
	return 1.0 - cl((a.F - 5.0) / 8.0)


static func _hk(a: Dictionary) -> float:
	return 1.0 - 0.85 * cl((a.H - 2.0) / 6.0)


static func _fed(a: Dictionary) -> float:
	return a.P - 0.6 * a.S


static func _tail(a: Dictionary, s: String) -> String:
	if a.H > 2:
		s += " 비닐하우스가 많아 내려앉기를 꺼려요."
	if a.F > 5:
		s += " 숲이 넓어 시야가 막히는 건 불리해요."
	return s


static func _r1(x: float) -> String:
	return Num.js_str(Num.js_round(x * 10.0) / 10.0)


static func field_score(id: String, n: Dictionary) -> float:
	var a := _f(n)
	match id:
		"crane":
			var food := cl(_fed(a) / 8.0)
			var roost := cl((a.Q + 0.5 * a.M) / 3.0)
			return (0.55 * food + 0.45 * roost) * (0.4 + 0.6 * _open(a)) * _hk(a)
		"swan":
			var w := cl(a.W / 6.0)
			var e := cl((a.M + a.R) / 3.0)
			return w * (0.6 + 0.4 * e) * (0.5 + 0.5 * _open(a)) * _hk(a)
		"stork":
			var sh := cl((a.M + a.Q) / 5.0)
			var fd := cl(a.P / 6.0)
			return sh * (0.7 + 0.3 * fd) * (0.5 + 0.5 * _open(a)) * _hk(a)
		"kestrel":
			var hunt := cl((a.G + 0.4 * a.P) / 12.0)
			var perch := 0.75 + 0.25 * cl(a.F / 2.0)
			return hunt * perch * (1.0 - 0.6 * cl((a.H - 2.0) / 6.0)) * (1.0 - cl((a.F - 8.0) / 8.0))
		"beangoose":
			var food := cl(_fed(a) / 7.0)
			var roost := cl((a.W + a.M + 0.5 * a.Q) / 3.0)
			return (0.6 * food + 0.4 * roost) * (0.5 + 0.5 * _open(a)) * _hk(a)
		"wfgoose":
			return cl(_fed(a) / 5.0) * (0.5 + 0.5 * _open(a)) * _hk(a)
		"mallard":
			return cl((a.W + 0.6 * a.M + 0.6 * a.Q) / 3.0) * (1.0 - 0.5 * cl((a.H - 3.0) / 6.0))
	return 0.0


static func field_why(id: String, n: Dictionary) -> String:
	var a := _f(n)
	match id:
		"crane":
			var food: float = _fed(a) / 8.0
			var roost: float = (a.Q + 0.5 * a.M) / 3.0
			var s := ""
			if food >= 1 and roost >= 1:
				s = "먹이를 찾을 논도, 밤에 쉴 얕은 물도 넉넉해요."
			elif food < 1 and food <= roost + 0.3:
				s = "논은 넓은데, 볏짚을 판 논이 많아 먹이가 모자라요." if a.P >= 8 else "낟알을 주워 먹을 논이 아직 모자라요."
			else:
				s = "논은 있는데, 밤에 쉴 얕은 물이 모자라요. 논에 물꼬를 놓아 보세요."
			return _tail(a, s)
		"swan":
			var s := ""
			if a.W == 0:
				s = "내려앉을 넓은 물이 없어요."
			elif a.W < 6:
				s = "물이 있지만 아직 좁아요."
			elif a.M + a.R < 3:
				s = "물은 넓은데, 물가에 습지나 갈대가 적어요."
			else:
				s = "넓은 물과 물가 풀숲이 다 있어요."
			return _tail(a, s)
		"stork":
			var sh: float = a.M + a.Q
			var s := ""
			if sh < 3:
				s = "먹이를 잡을 얕은 물가가 거의 없어요."
			elif sh < 5:
				s = "얕은 물가가 생겼지만 아직 좁아요."
			elif a.P < 2:
				s = "얕은 물가는 넉넉한데, 곁에 논이 적어요."
			else:
				s = "얕은 물가와 논이 함께 있어요."
			return _tail(a, s)
		"kestrel":
			if a.G + 0.4 * a.P < 8:
				return "들쥐를 잡을 트인 풀밭이 모자라요."
			if a.F < 1:
				return "풀밭은 넓은데, 앉아서 살필 나무가 없어요."
			if a.F > 8:
				return "숲이 넓어 사냥할 트인 땅이 줄었어요."
			return "사냥할 풀밭과 앉을 나무가 있어요."
		"beangoose":
			var food: float = _fed(a) / 7.0
			var roost: float = (a.W + a.M + 0.5 * a.Q) / 3.0
			var s := ""
			if food >= 1 and roost >= 1:
				s = "먹을 논과 밤을 날 물가가 다 있어요."
			elif food < roost:
				s = "낟알을 주워 먹을 논이 모자라요."
			else:
				s = "논은 있는데, 밤을 날 물가가 모자라요."
			return _tail(a, s)
		"wfgoose":
			var s := ""
			if _fed(a) >= 5:
				s = "낟알이 남은 논이 넉넉해요."
			elif _fed(a) >= 3.5:
				s = "낟알이 남은 논이 있어요. 조금 더 넓으면 좋아요."
			elif a.P >= 5:
				s = "논은 있는데, 볏짚을 판 논이 많아 먹이가 모자라요."
			else:
				s = "낟알을 주워 먹을 논이 모자라요."
			return _tail(a, s)
		"mallard":
			if a.W + 0.6 * a.M + 0.6 * a.Q >= 3:
				return "떠서 쉴 물이 넉넉해요."
			if a.W + a.M + a.Q == 0:
				return "떠서 쉴 물이 없어요."
			return "물가가 생겼지만 아직 좁아요."
	return ""


static func field_parts(id: String, n: Dictionary) -> String:
	var a := _f(n)
	match id:
		"crane":
			return "먹이가 되는 논 " + Num.js_str(maxf(0.0, Num.js_round(_fed(a) * 10.0) / 10.0)) + " / 8, 쉴 얕은 물 " + Num.js_str(a.Q + 0.5 * a.M) + " / 3"
		"swan":
			return "물 " + Num.js_str(a.W) + " / 6, 물가의 습지와 갈대 " + Num.js_str(a.M + a.R) + " / 3"
		"stork":
			return "얕은 물가(습지와 물 댄 논) " + Num.js_str(a.M + a.Q) + " / 5, 논 " + Num.js_str(a.P) + " / 6"
		"kestrel":
			return "트인 풀밭과 논 " + _r1(a.G + 0.4 * a.P) + " / 12, 앉을 숲 " + Num.js_str(a.F) + " / 2"
		"beangoose":
			return "먹이가 되는 논 " + Num.js_str(maxf(0.0, Num.js_round(_fed(a) * 10.0) / 10.0)) + " / 7, 밤을 날 물가 " + Num.js_str(a.W + a.M + 0.5 * a.Q) + " / 3"
		"wfgoose":
			return "먹이가 되는 논 " + Num.js_str(maxf(0.0, Num.js_round(_fed(a) * 10.0) / 10.0)) + " / 5"
		"mallard":
			return "물과 얕은 물가 " + _r1(a.W + 0.6 * a.M + 0.6 * a.Q) + " / 3"
	return ""


# ---------- 자료로 만드는 규칙 (냇가, 숲, 바닷가) ----------

static func _cnt(n: Dictionary, id: String) -> float:
	return float(n["@" + id]) if n.has("@" + id) else g(n, id)


## 좋아하는 칸과 좋아하는 아이템을 한 줄로 세움. 아이템은 한두 개면 넉넉함
func like_list(sp: Dictionary) -> Array:
	var z: Dictionary = content.zone(sp.zone)
	var out: Array = sp.likes.duplicate()
	for l in sp.get("itemLikes", []):
		if z.item.has(l.item) and l.item != "sign":
			out.append({"tile": l.item, "weight": "item", "why": l.get("why")})
	return out


## 놓을 칸이 하나도 없는 아이템(보가 없을 때의 물고기 길)은 세지 않음
func _usable(sp: Dictionary, l: Dictionary, n: Dictionary) -> bool:
	if l.weight != "item":
		return true
	var it = content.zone(sp.zone).item.get(l.tile)
	if it == null or "*" in it.placeOn:
		return true
	return it.placeOn.any(func(id): return g(n, id) > 0)


func _like_parts(sp: Dictionary, n: Dictionary) -> Array:
	var out := []
	for l in like_list(sp):
		if _usable(sp, l, n):
			out.append({"l": l, "part": cl(_cnt(n, l.tile) / float(NEED.get(l.weight, 3.0))), "w": float(WGT.get(l.weight, 1.0))})
	return out


func generic_score(sp: Dictionary, n: Dictionary) -> float:
	var ps := _like_parts(sp, n)
	var s := 0.5
	if ps.size() > 0:
		var a := 0.0
		var b := 0.0
		for p in ps:
			a += p.w * p.part
			b += p.w
		s = a / b
	for d in sp.dislikes:
		var p: Dictionary = PEN.get(d.weight, PEN.some)
		s *= 1.0 - p.pen * cl((_cnt(n, d.tile) - p.free) / p.span)
	return s


func _tile_name(sp: Dictionary, id: String) -> String:
	var z: Dictionary = content.zone(sp.zone)
	if z.tile.has(id):
		return z.tile[id].name
	if z.item.has(id):
		return z.item[id].name
	return id


## 꺼림과 같은 꼴의 몫(0~pen): 칸이 free를 넘으면 span에 걸쳐 pen까지 오름. 불청객이 더 잘 오는 몫에도 씀(웹 판 RL.overPart)
static func over_part(weight: String, c: float) -> float:
	var p: Dictionary = PEN.get(weight, PEN.some)
	return p.pen * cl((c - p.free) / p.span)


## 가장 모자란 것 하나. 강하게 좋아하는 땅이 있는 이웃은 조금만 좋아하는 땅(weight some)을 맨 뒤로 미룸.
## 전에는 칠게(펄과 섞인 바닥을 강하게, 모래를 조금 좋아함)에게 "모래가 없어요"라고 했음(3차 회의 8번). 아이템과 나머지 차례는 그대로.
## 글과 절충 말에만 쓰고 점수에는 쓰지 않음
func lacking(sp: Dictionary, n: Dictionary) -> Variant:
	var ps := _like_parts(sp, n).filter(func(p): return p.part < 1)
	var has_strong: bool = sp.likes.any(func(l): return l.weight == "strong")
	var late := func(p: Dictionary) -> float: return 1.0 if has_strong and p.l.weight == "some" else 0.0
	Num.stable_sort(ps, func(a, b):
		var dl: float = late.call(a) - late.call(b)
		if dl != 0.0:
			return dl
		var d: float = a.part - b.part
		return d if d != 0.0 else b.w - a.w)
	return ps[0] if ps.size() > 0 else null


func _too_much(sp: Dictionary, n: Dictionary) -> Variant:
	for d in sp.dislikes:
		var p: Dictionary = PEN.get(d.weight, PEN.some)
		if _cnt(n, d.tile) > p.free:
			return d
	return null


func generic_why(sp: Dictionary, n: Dictionary) -> String:
	if sp.stub:
		return "아직 내용 자료가 없는 이웃이에요."
	var lk = lacking(sp, n)
	var dk = _too_much(sp, n)
	var s := ""
	if lk != null:
		var soft: bool = lk.l.weight == "some" and sp.likes.any(func(l): return l.weight == "strong")
		if soft:  # 강하게 좋아하는 땅은 넉넉하고, 조금만 좋아하는 땅이 남음
			s = _tile_name(sp, lk.l.tile) + "도 있으면 조금 더 좋아해요."
		else:
			s = Text.josa(_tile_name(sp, lk.l.tile), "이/가") + (" 없어요." if lk.part == 0 else " 모자라요.")
		s += (" (" + lk.l.why + ")" if Num.truthy(lk.l.get("why")) else "")
	else:
		s = "바라는 땅이 갖춰졌어요." if sp.likes.size() > 0 else "바라는 땅을 아직 몰라요."
	if dk != null:
		s += " " + Text.josa(_tile_name(sp, dk.tile), "이/가") + " 많아 꺼려요."
	return s


# ---------- 밖에서 쓰는 것 ----------

## 구역의 학생 모델 파일을 읽음. data/student_<구역>.json 이 없으면 null. 들녘은 FieldModel.shared() 와 같은 것
static func load_model(zone_id: String) -> FieldModel:
	if zone_id == "field":
		return FieldModel.shared()
	var path := "res://data/student_%s.json" % zone_id
	return FieldModel.shared_at(path) if FileAccess.file_exists(path) else null


func set_model(zone_id: String, m: FieldModel) -> void:
	if m == null:
		models.erase(zone_id)
	else:
		models[zone_id] = m


## 구역의 학생 모델(없으면 null)
func model(zone_id: String) -> FieldModel:
	return models.get(zone_id)


## 이 종을 학생 모델이 판단하는가. 모델에 들어 있고, config.json modelUse.<구역> 이 "model" 일 때.
## 표가 없는 구역(들녘)은 모델에 든 종 모두
func uses_model(id: String) -> bool:
	if not content.sp.has(id):
		return false
	var zid := String(content.sp[id].zone)
	var m := model(zid)
	if m == null or not m.has(id):
		return false
	var use: Dictionary = CFG.get("modelUse", {})
	return not use.has(zid) or str(use[zid].get(id, "rule")) == "model"


## 근거의 갈래 한 낱말: 모델이 판단하면 "model", 모델이 있는 구역에서 규칙이 판단하면 "literature", 모델이 없는 구역은 "temp"
func basis_kind(id: String) -> String:
	if uses_model(id):
		return "model"
	return "literature" if content.sp.has(id) and model(String(content.sp[id].zone)) != null else "temp"


## 들녘 학생 모델이 맡는 종인가(들녘 7종). 들녘은 모델 위에 기여표, 계획, 본 적 없는 땅까지 얹혀 있어 따로 셈
func is_f(id: String) -> bool:
	return uses_model(id) and content.sp[id].zone == "field"


## 들녘 밖에서 모델이 맡는 종인가
func is_m(id: String) -> bool:
	return uses_model(id) and content.sp[id].zone != "field"


func _zm(id: String) -> FieldModel:
	return model(String(content.sp[id].zone))


## 이 판을 그 구역 모델이 판단하는가(모델의 땅으로 셀 칸이 하나라도 있을 때)
func _m_on(id: String, n: Dictionary) -> bool:
	return is_m(id) and not _zm(id).no_land(n)


func _base_score(id: String, n: Dictionary) -> float:
	if id in FIELD_IDS:
		return cl(field_score(id, n))
	return cl(generic_score(content.sp[id], n))


func score(id: String, n: Dictionary) -> float:
	if is_f(id):
		return fm.score(id, n)
	if _m_on(id, n):
		return _zm(id).model_score(id, n) * lit_part(id, n)
	return _base_score(id, n)


func level(s: float) -> int:
	return 2 if s >= float(CFG.levelCut[1]) else (1 if s >= float(CFG.levelCut[0]) else 0)


func _base_why(id: String, n: Dictionary) -> String:
	return field_why(id, n) if id in FIELD_IDS else generic_why(content.sp[id], n)


func why(id: String, n: Dictionary) -> String:
	if _m_on(id, n):
		var wsp := _lit_sp(id)
		return model_why(id) + (" " + generic_why(wsp, n) if lacking(wsp, n) != null else "")
	if not is_f(id):
		return _base_why(id, n)
	var le := fm.lack_and_excess(id, n)
	var s := Text.josa(_fname(le.lack.T), "이/가") + " 더 있으면 좋아요." if le.lack != null else "지금 땅에서 더 바랄 것이 뚜렷하지 않아요."
	if le.excess != null:
		s += " " + Text.josa(_fname(le.excess.T), "이/가") + " 많아 꺼려요."
	return s


## 종의 자료에서 그 구역 모델의 땅(tile2land)에 든 칸을 뺀 것: 땅 짝이 없는 칸(물속 칸 등)과 아이템만 남음
func _lit_sp(id: String) -> Dictionary:
	var sp: Dictionary = content.sp[id].duplicate()
	var land: Dictionary = _zm(id).M.tile2land
	sp.likes = sp.likes.filter(func(l): return not land.has(l.tile))
	sp.dislikes = sp.dislikes.filter(func(d): return not land.has(d.tile))
	return sp


## 문헌 규칙의 몫(0~1): 지금 규칙(generic_score)을 땅 짝 없는 칸과 아이템만으로 셈. 크기(NEED, WGT, PEN)는 규칙 그대로.
## 남는 바람이 없으면 1(곱해도 바뀌지 않음)
func lit_part(id: String, n: Dictionary) -> float:
	var sp := _lit_sp(id)
	var s := generic_score(sp, n) if _like_parts(sp, n).size() > 0 else _dislike_only(sp, n)
	return cl(s)


## 문헌 규칙 몫(lit_part)에 실제로 드는 칸과 아이템의 id(근거 글에 씀)
func lit_keys(id: String) -> Array:
	var sp := _lit_sp(id)
	var out := []
	for l in like_list(sp):
		if not l.tile in out:
			out.append(l.tile)
	for d in sp.dislikes:
		if not d.tile in out:
			out.append(d.tile)
	return out


func _dislike_only(sp: Dictionary, n: Dictionary) -> float:
	var s := 1.0
	for d in sp.dislikes:
		var p: Dictionary = PEN.get(d.weight, PEN.some)
		s *= 1.0 - p.pen * cl((_cnt(n, d.tile) - p.free) / p.span)
	return s


## 모델의 까닭: 모델이 배운 땅의 방향(dirs. 문헌으로 정한 방향 묶음)을 말함
func model_why(id: String) -> String:
	var z: Dictionary = content.zone(content.sp[id].zone)
	var M: Dictionary = _zm(id).M
	var up := PackedStringArray()
	var down := PackedStringArray()
	for t in M.tile2land:
		var d = M.species[id].dirs.get(M.tile2land[t])
		if d == null or not z.tile.has(t):
			continue
		if float(d) > 0:
			up.append(z.tile[t].name)
		elif float(d) < 0:
			down.append(z.tile[t].name)
	var s := ""
	if up.size() > 0:
		s = "모델은 둘레에 " + Text.josa(", ".join(up), "이/가") + " 많을수록 오기 쉽다고 봐요."
	if down.size() > 0:
		s += (" " if s != "" else "") + "모델은 " + Text.josa(", ".join(down), "이/가") + " 많으면 덜 온다고 봐요."
	return s if s != "" else "모델이 둘레의 땅으로 판단해요."


func _fname(t: String) -> String:
	var z: Dictionary = content.zone("field")
	return z.tile[t].name if z.tile.has(t) else t


func _base_parts(id: String, n: Dictionary) -> String:
	if id in FIELD_IDS:
		return field_parts(id, n)
	var sp: Dictionary = content.sp[id]
	var out := PackedStringArray()
	for l in like_list(sp):
		out.append(_tile_name(sp, l.tile) + " " + Num.js_str(_cnt(n, l.tile)) + " / " + Num.js_str(NEED.get(l.weight, 3.0)))
	return ", ".join(out)


func parts(id: String, n: Dictionary) -> String:
	if not is_f(id):
		return _base_parts(id, n)
	var out := PackedStringArray()
	for t in FieldModel.PAINT:
		if fm.likes(id, t):
			out.append(_fname(t) + " " + Num.js_str(g(n, t)) + "칸")
	return ", ".join(out) if out.size() > 0 else "바라는 칸을 모델이 따로 꼽지 않았어요"


## 돌봄이 얼마나 돼 있는가(0~1). 푯말, 가림막, 쉴 자리, 남겨 둔 먹이
func care(zone_id: String, n: Dictionary) -> Dictionary:
	var z: Dictionary = content.zone(zone_id)
	var c := 0.0
	var list := []
	for i in z.items:
		if i.id != "watergate" and g(n, "@" + i.id) > 0:
			c += 1
			list.append(i.name)
	var left := 1.0 - g(n, "sold") / g(n, "soldable") if Num.truthy(n.get("soldable")) else 0.0
	if g(n, "soldable") >= 2 and left >= 0.7:
		c += 1
		list.append("남겨 둔 먹이")
	return {"ratio": cl(c / 3.0), "list": list, "foodLeft": left}


## 머무는가: 오는 조건이 넉넉하고, 돌봄이 돼 있고, 불청객이 없을수록 머묾
func stay_score(id: String, n: Dictionary, zone_id: String = "") -> float:
	if is_f(id):
		return fm.stay_score(id, n, care(zone_id if zone_id != "" else "field", n))
	var c := care(zone_id if zone_id != "" else String(content.sp[id].zone), n)
	return cl(score(id, n) * (0.74 + 0.26 * c.ratio) * (0.8 if Num.truthy(n.get("intruder")) else 1.0))


## 본 적 없는 땅: 들녘은 학생 모델(모든 종이 모름일 때), 다른 구역은 한 종류가 땅을 거의 다 덮으면
func unknown(zone_id: String, n: Dictionary) -> bool:
	if zone_id == "field" and fm != null:
		return fm.unknown(n)
	var N := g(n, "cells") if Num.truthy(n.get("cells")) else 37.0
	if zone_id == "field":
		var a := _f(n)
		return a.W > 0.33 * N or a.M > 0.28 * N or a.W + a.M + a.Q > 0.55 * N or a.F > 0.5 * N
	var z: Dictionary = content.zone(zone_id)
	return z.paintTiles.any(func(t): return t.id != z.base and g(n, t.id) > 0.6 * N)


func unknown_sp(id: String, n: Dictionary) -> bool:
	return fm.unknown_sp(id, n) if is_f(id) else false


func uncertain_sp(id: String, n: Dictionary) -> bool:
	return fm.uncertain_sp(id, n) if is_f(id) else false


## AI가 이 종에 대해 모른다고 말하는가(구역의 aiDetail과 종의 근거에 따라)
func silent(id: String) -> bool:
	var sp: Dictionary = content.sp[id]
	var z: Dictionary = content.zone(sp.zone)
	if Num.truthy(store.S.traceRec.get(id)):
		return false
	return (z.aiDetail == "unknown" and sp.tier == "hard") or sp.stub


## 무엇을 몇 칸 바꾸면 한 단계 오르는가. { T, k, L, less } 또는 null
func hint(id: String, n: Dictionary, zone_id: String = "") -> Variant:
	if is_f(id):
		var h = fm.hint(id, n)
		if h == null or not h.stable:
			return null
		h = h.duplicate()
		h.n0 = n
		return h
	return _base_hint(id, n, zone_id)


func _base_hint(id: String, n: Dictionary, zone_id: String) -> Variant:
	var sp: Dictionary = content.sp[id]
	var z: Dictionary = content.zone(zone_id if zone_id != "" else String(sp.zone))
	var L := level(score(id, n))
	if L == 2:
		return null
	var custom: bool = id in FIELD_IDS
	var opts := []
	if custom:
		opts = FIELD_OPTS[id]
	else:
		for l in like_list(sp):
			opts.append("@" + l.tile if z.item.has(l.tile) else l.tile)
	var best = null
	var donors: Array = z.paintTiles.map(func(t): return t.id)
	for T in opts:
		for k in range(1, 11):
			var m := n.duplicate()
			if T[0] == "@":
				var def = z.item.get(T.substr(1))
				if def == null:
					break
				var room := 0.0
				if "*" in def.placeOn:
					room = g(m, "cells")
				else:
					for pid in def.placeOn:
						room += g(m, pid)
				if g(m, T) + k > room:
					break
				m[T] = g(m, T) + k
			else:
				if not z.tile.has(T) or z.tile[T].money:
					break
				m[T] = m[T] + k
				var left := k
				var order := [z.base] + donors.filter(func(d): return d != z.base)
				for D in order:
					if D == T:
						continue
					var likes: bool = sp.likes.any(func(l): return l.tile == D) or (custom and D in FIELD_OPTS[id])
					if likes:
						continue
					var t := mini(left, int(g(m, D)))
					m[D] = g(m, D) - t
					left -= t
					if left == 0:
						break
				if left != 0:
					break
			if level(score(id, m)) > L:
				if best == null or k < best.k:
					best = {"T": T, "k": k, "L": L}
				break
	# 꺼리는 칸을 줄이는 길
	var bad := []
	for t in (["greenhouse", "wood"] if custom else sp.dislikes.map(func(d): return d.tile)):
		if z.tile.has(t):
			bad.append(t)
	for T in bad:
		for k in range(1, int(g(n, T)) + 1):
			var m := n.duplicate()
			m[T] = g(m, T) - k
			m[z.base] = g(m, z.base) + k
			if level(score(id, m)) > L:
				if best == null or k <= best.k:
					best = {"T": T, "k": k, "L": L, "less": true}
				break
	return best


func hint_text(id: String, h: Dictionary, zone_id: String = "") -> String:
	var sp: Dictionary = content.sp[id]
	var z: Dictionary = content.zone(zone_id if zone_id != "" else String(sp.zone))
	var to: String = content.words.LV[int(h.L) + 1]
	var end := Text.josa(sp.name, "이/가") + " 올 가능성이 '" + to + "'으로 올라가요."
	var T: String = h.T
	if T[0] == "@":
		var it: Dictionary = z.item[T.substr(1)]
		var on: String = "칸" if "*" in it.placeOn else z.tile[it.placeOn[0]].name
		return on + " " + Num.js_str(h.k) + "칸에 " + Text.josa(it.name, "을/를") + " 놓으면 " + end
	var nm: String = z.tile[T].name
	return Text.josa(nm, "을/를") + " " + Num.js_str(h.k) + ("칸 줄이면 " if Num.truthy(h.get("less")) else "칸 더 두면 ") + end


## 설명: 구역마다 말해 주는 범위가 다름(자료의 aiDetail). 흔적을 찾은 종은 한 단계 더 자세히 말해 줌
func explain(zone_id: String, id: String, n: Dictionary) -> String:
	if not is_f(id) or unknown(zone_id, n):
		return _base_explain(zone_id, id, n)
	if fm.unknown_sp(id, n):
		return content.sp[id].name + "에게는 이런 땅이 관찰 기록에 거의 없어요. 그래서 예보는 짐작하지 않고 모른다고 말해요."
	return _base_explain(zone_id, id, n) + (FieldModel.UNC if fm.uncertain_sp(id, n) else "")


func _base_explain(zone_id: String, id: String, n: Dictionary) -> String:
	var z: Dictionary = content.zone(zone_id)
	var sp: Dictionary = content.sp[id]
	var traced := Num.truthy(store.S.traceRec.get(id))
	if unknown(zone_id, n):
		return "이런 땅은 관찰 기록에 거의 없어요. 그래서 예보는 짐작하지 않고 모른다고 말해요."
	if silent(id):
		return Text.josa(sp.name, "은/는") + (" 아직 내용 자료가 없어요." if sp.stub else " 관찰 기록이 없어서 예보가 아직 몰라요. 흔적을 찾으면 조금 더 알 수 있어요.")
	var L := level(score(id, n))
	var detail: String = z.aiDetail
	if traced:
		detail = "lack" if detail == "unknown" else "count"
	if L == 2:
		return Text.josa(sp.name, "이/가") + " 올 가능성이 높아요. 그래도 매번 오는 건 아니에요. 머물게 하려면 조용히 지켜보고 돌봄 아이템을 놓아 보세요."
	var s := ""
	if detail == "count":
		var h = hint(id, n, zone_id)
		s = hint_text(id, h, zone_id) if h != null else Text.josa(sp.name, "은/는") + " 칸 몇 개로는 부족해요. 땅을 더 크게 바꿔야 해요."
		if traced:
			s += " 지금은 " + parts(id, n) + "이에요."
	else:
		s = sp.name + ": " + why(id, n)
	if z.aiDetail == "conflict":
		var c := conflict(zone_id, id, n)
		if c != "":
			s += " " + c
	return s


## 한 이웃이 바라는 것을 늘리면 다른 이웃이 바라는 것이 줄어드는가
func conflict(zone_id: String, id: String, n: Dictionary) -> String:
	var z: Dictionary = content.zone(zone_id)
	var sp: Dictionary = content.sp[id]
	var lk = lacking(sp, n)
	if lk == null:
		return ""
	var A: String = lk.l.tile
	for o in z.species:
		if o.id == id or o.stub:
			continue
		var hates: bool = o.dislikes.any(func(d): return d.tile == A)
		var want = null
		for l in o.likes:
			if l.weight == "strong" and l.tile != A and not sp.likes.any(func(x): return x.tile == l.tile):
				want = l
				break
		if hates:
			return Text.josa(_tile_name(sp, A), "을/를") + " 늘리면 " + Text.josa(o.name, "이/가") + " 꺼려요."
		if want != null and Num.truthy(n.get("cells")) and g(n, z.base) < 3:
			return Text.josa(_tile_name(sp, A), "을/를") + " 늘리려면 " + Text.josa(o.name, "이/가") + " 바라는 " + Text.josa(_tile_name(sp, want.tile), "을/를") + " 줄여야 해요."
	return ""


# ---------- 무거운 셈을 따로 돌리기 (설계 10장) ----------

## 이 판의 설명을 곧바로 만들 수 있는가(무거운 셈의 답이 기억에 있는가)
func explain_ready(_zone_id: String, id: String, n: Dictionary) -> bool:
	return not is_f(id) or fm.explain_ready(id, n)


## 설명에 드는 무거운 셈을 미리 돌려 기억에 넣음. 따로 도는 일(WorkerThreadPool)에서 부름. 지금 판(S)은 읽지 않음
func warm(_zone_id: String, id: String, n: Dictionary) -> void:
	if is_f(id):
		fm.warm(id, n)


## 점수 기여표(core/contrib.gd): 처음 땅과 견준 땅마다의 기여와 말, 막대. 들녘 7종만. 그 밖과 모름은 Contrib.empty()
func contrib(_zone_id: String, id: String, n: Dictionary) -> Dictionary:
	return fm.contrib(id, n) if is_f(id) else Contrib.empty()
