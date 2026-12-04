class_name TendUndo
extends RefCounted
## 가꾸는 화면의 되돌리기. 한 번 누르기나 한 번 끌기(한 붓)가 되돌리기 하나임.
## 붓을 시작하기 전에 판의 몫(돈, 칸, 아이템, 창고, 거둔 칸, 꾸밈, 오늘의 바꾼 기록, 누적 셈)을 떠 두고,
## 되돌리면 그대로 돌려놓음. 돈도 돌아옴(헐어서 받은 돈은 다시 빠짐).
## 돌려놓지 않는 것: 이웃이 자리를 비킨 것(here의 away, 오늘의 dug). 놀란 이웃은 되돌리지 않음.
## 날이 바뀌거나(아침) 구역이 바뀌면 쌓인 것을 비움. 아침에 이웃이 그 칸을 보고 왔을 수 있어서임.

const LIMIT := 30

var stack: Array = []
var _open: Dictionary = {}
## 지금 붓이 바꾼 칸 수(화면에 "N칸 바뀜"으로 보임)
var stroke_count := 0


static func _today_part(T: Dictionary) -> Dictionary:
	var out := {}
	for f in ["paint", "item", "decor", "sold", "soldMoney"]:
		if T.has(f):
			out[f] = T[f].duplicate(true) if T[f] is Dictionary else T[f]
	return out


## 지금 판을 떠 둠
static func snap(s: Dictionary, zone_id: String) -> Dictionary:
	var Z: Dictionary = s.z[zone_id]
	return {
		"zone": zone_id,
		"money": s.money,
		"tiles": Z.tiles.duplicate(true),
		"items": Z.items.duplicate(true),
		"stock": Z.stock.duplicate(true),
		"sold": Z.sold.duplicate(true),
		"decor": Z.decor.duplicate(true),
		"today": _today_part(s.today),
		"tally": s.get("tally", {}).duplicate(true) if s.get("tally") is Dictionary else s.get("tally"),
	}


## 떠 둔 것을 판에 돌려놓음. 바뀐 칸 열쇠를 돌려줌
static func restore(s: Dictionary, sn: Dictionary) -> PackedStringArray:
	var Z: Dictionary = s.z[sn.zone]
	var changed := PackedStringArray()
	for k in sn.tiles:
		if Z.tiles.get(k) != sn.tiles[k]:
			changed.append(k)
	for k in sn.items:
		if not changed.has(k) and Z.items.get(k) != sn.items[k]:
			changed.append(k)
	for k in Z.items:
		if not changed.has(k) and not sn.items.has(k):
			changed.append(k)
	s.money = sn.money
	for f in ["tiles", "items", "stock", "sold", "decor"]:
		var d: Dictionary = Z[f]
		d.clear()
		d.merge(sn[f].duplicate(true))
	var T: Dictionary = s.today
	for f in sn.today:
		T[f] = sn.today[f].duplicate(true) if sn.today[f] is Dictionary else sn.today[f]
	if sn.tally == null:
		s.erase("tally")
	else:
		s.tally = sn.tally.duplicate(true) if sn.tally is Dictionary else sn.tally
	return changed


## 붓을 시작함(아직 아무것도 쌓지 않음)
func begin(s: Dictionary, zone_id: String) -> void:
	_open = snap(s, zone_id)
	stroke_count = 0


## 붓 안에서 칸 하나가 바뀜
func changed_one() -> void:
	stroke_count += 1


## 붓을 끝냄. 바뀐 것이 있으면 되돌리기 하나로 쌓음
func end() -> void:
	if not _open.is_empty() and stroke_count > 0:
		stack.append(_open)
		if stack.size() > LIMIT:
			stack.pop_front()
	_open = {}


func in_stroke() -> bool:
	return not _open.is_empty()


func can_undo() -> bool:
	return not stack.is_empty()


## 마지막 붓을 되돌림. 바뀐 칸 열쇠(구역은 zone_of_last)를 돌려줌. 쌓인 것이 없으면 빈 것
func undo(s: Dictionary) -> Dictionary:
	if stack.is_empty():
		return {}
	var sn: Dictionary = stack.pop_back()
	var keys := restore(s, sn)
	return {"zone": sn.zone, "keys": keys}


func clear() -> void:
	stack.clear()
	_open = {}
	stroke_count = 0
