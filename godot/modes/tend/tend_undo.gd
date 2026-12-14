class_name TendUndo
extends RefCounted
## 가꾸는 화면의 되돌리기. 한 번 누르기나 한 번 끌기(한 붓)가 되돌리기 하나임.
## 붓을 시작하기 전에 판의 몫(돈, 칸, 아이템, 창고, 거둔 칸, 꾸밈, 오늘의 바꾼 기록, 누적 셈)을 떠 두고,
## 되돌리면 그대로 돌려놓음. 돈도 돌아옴(헐어서 받은 돈은 다시 빠짐).
## 돌려놓지 않는 것: 이웃이 자리를 비킨 것(here의 away, 오늘의 dug). 놀란 이웃은 되돌리지 않음.
## 날이 바뀌거나(아침) 구역이 바뀌면 쌓인 것을 비움. 아침에 이웃이 그 칸을 보고 왔을 수 있어서임.
## 붓 밖에서 판이나 돈이 바뀌어도 비움(땅 넓히기, 벌이, 손님, 불청객 걷기, 흔적, 다른 데서 칸 바꾸기 들).
## 그래서 마지막 붓을 끝낸 때의 판의 몫을 "도장"으로 찍어 두고, 지금 판이 도장과 다르면 기록이 낡은 것으로 봄(stale).

const LIMIT := 30

var stack: Array = []
var _open: Dictionary = {}
## 지금 붓이 바꾼 칸 수(화면에 "N칸 바뀜"으로 보임)
var stroke_count := 0
## 마지막 붓을 끝낸 뒤(또는 되돌린 뒤)의 판의 도장. 비어 있으면 모름(낡았다고 보지 않음)
var _after: Array = []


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


## 되돌리기가 건드리는 몫(돈, 둘레, 칸, 아이템, 창고, 거둔 칸, 꾸밈, 누적 셈)과 날짜를 줄인 도장
static func seal(s: Dictionary, zone_id: String) -> Array:
	if not s.has("z") or not s.z.has(zone_id):
		return []
	var Z: Dictionary = s.z[zone_id]
	var tl = s.get("tally")
	return [float(s.get("money", 0)), int(Z.get("rings", 0)), Z.tiles.hash(), Z.items.hash(), Z.stock.hash(), Z.sold.hash(), Z.decor.hash(),
		tl.hash() if tl is Dictionary else tl, s.get("year"), s.get("day")]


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


## 붓을 끝냄. 바뀐 것이 있으면 되돌리기 하나로 쌓음. s를 주면 끝낸 판의 도장을 찍어 둠
func end(s: Variant = null) -> void:
	if not _open.is_empty() and stroke_count > 0:
		stack.append(_open)
		if stack.size() > LIMIT:
			stack.pop_front()
		_after = seal(s, _open.zone) if s is Dictionary else []
	_open = {}


## 마지막 붓 뒤로 붓 밖에서 판이나 돈이 바뀌었는가(그러면 쌓인 것을 되돌리면 붓 밖의 일까지 뒤집힘)
func stale(s: Dictionary) -> bool:
	if stack.is_empty() or _after.is_empty():
		return false
	return seal(s, stack.back().zone) != _after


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
	# 되돌린 판이 앞 붓을 끝낸 판과 같음(그 사이 붓 밖의 일이 없었으므로)
	_after = seal(s, stack.back().zone) if not stack.is_empty() else []
	return {"zone": sn.zone, "keys": keys}


func clear() -> void:
	stack.clear()
	_open = {}
	_after = []
	stroke_count = 0
