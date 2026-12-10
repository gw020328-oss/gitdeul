class_name TendText
extends RefCounted
## 가꾸는 화면의 글(3차 회의 피드백). 규칙은 바꾸지 않고 Sim.apply와 같은 조건을 읽기만 함.
##   preview(zid, k, tool)   그 칸에 든 도구를 쓰면 드는 돈, 돌아오는 돈, 안 되면 그 까닭
##   item_desc(zid, id)      돌봄 도구 풀이: 무엇을 하는지, 어디에 놓는지, 어느 이웃이 좋아하는지
##   tile_desc(zid, id)      땅 칸 풀이: 누가 좋아하는지, 한 칸에 드는 돈

## 돌봄이 무엇인지 한 줄(가꾸는 화면에서 '돌봄'이 무엇을 뜻하는지 모르겠다는 말이 나옴)
const CARE_LINE := "하나만 놓아도 이 구역 이웃 모두가 날마다 더 편안해져요."


static func _zone(zid: String) -> Dictionary:
	return Game.content.zone(zid)


static func _names(zid: String, ids: Array) -> String:
	var z := _zone(zid)
	var out := PackedStringArray()
	for id in ids:
		out.append(str(z.tile[id].name) if z.tile.has(id) else str(id))
	return ", ".join(out)


## 헐 때 돌아오는 돈을 읽는 곳은 refund_at 하나임. 규칙(G1, 가지 fix/GD-46-initial-money-tile-refund)이 "처음부터 놓여 있던 돈 되는 칸은
## 돌려주지 않고, 지은 칸만 절반"으로 바뀌면 그 함수를 refund_at 안에서만 부름
const NO_REFUND_LINE := "이 칸은 헐어도 돈이 돌아오지 않아요. 날마다 들어오던 수입이 사라져요."


## k 칸을 헐면 돌아오는 돈(돈 되는 칸이 아니면 0)
static func refund_at(zid: String, k: String) -> float:
	if Game.state.is_empty() or not Game.state.z[zid].tiles.has(k):
		return 0.0
	return refund(zid, str(Game.state.z[zid].tiles[k]))


## 그 종류의 칸을 지었다 헐면 돌아오는 돈(돈 되는 칸만). 규칙의 값(CFG.bigRefund)을 그대로 읽음
static func refund(zid: String, tile_id: String) -> float:
	var z := _zone(zid)
	var t: Dictionary = z.tile.get(tile_id, {})
	if not Num.truthy(t.get("money")):
		return 0.0
	return float(Num.js_round(Game.sim.tile_cost(zid, tile_id) * float(Game.cfg.get("bigRefund", 0))))


## 그 칸에 도구를 쓰면 어떻게 되나. state: pay(돈 냄) free(돈 안 듦) take(거둠) earn(돈 받음) poor(돈 모자람) block(안 됨) same(바뀌는 것 없음)
## text는 칸 위에 띄우는 짧은 글, cost 드는 돈, back 돌아오는 돈, net 바뀌는 돈(+면 받음)
static func preview(zid: String, k: String, tool: Dictionary) -> Dictionary:
	var out := {"state": "same", "cost": 0.0, "back": 0.0, "net": 0.0, "text": ""}
	if tool.is_empty() or Game.state.is_empty():
		return out
	var z := _zone(zid)
	var Z: Dictionary = Game.state.z[zid]
	if not Z.tiles.has(k):
		return out
	var cur: String = Z.tiles[k]
	var curT: Dictionary = z.tile.get(cur, {})
	var money := float(Game.state.money)
	var tt := str(tool.get("t", ""))
	var id := str(tool.get("id", ""))
	match tt:
		"tile":
			if not z.tile.has(id):
				return out
			if Num.truthy(curT.get("fixed")):
				return _block(out, Text.josa(curT.name, "은/는") + " 바꿀 수 없어요")
			if cur == id:
				out.text = "이미 " + str(z.tile[id].name)
				return out
			var cost := Game.sim.tile_cost(zid, id)
			var back := refund_at(zid, k)
			out.cost = cost
			out.back = back
			out.net = back - cost
			if money < cost:
				return _poor(out, cost, money)
			out.state = "pay"
			out.text = str(curT.name) + " → " + str(z.tile[id].name) + " · 돈 " + Num.js_str(cost)
			if back > 0:
				out.text += "\n헐면 " + Num.js_str(back) + " 돌아와요"
			elif Num.truthy(curT.get("money")):
				out.text += "\n" + NO_REFUND_LINE
		"item":
			var def = z.item.get(id)
			if def == null:
				return out
			if Num.truthy(Z.items.get(k, {}).get(id)):
				out.state = "take"
				out.text = str(def.name) + " 거두기 · 돈 안 듦\n다시 놓을 때도 돈이 들지 않아요"
				return out
			if Num.truthy(curT.get("fixed")) or (Num.truthy(curT.get("money")) and not cur in def.placeOn):
				return _block(out, "여기에는 놓을 수 없어요")
			if not "*" in def.placeOn and not cur in def.placeOn:
				return _block(out, Text.josa(def.name, "은/는") + " " + _names(zid, def.placeOn) + "에만 놓아요")
			if not Game.sim.item_open(zid, id):
				return _block(out, "아직 살 수 없어요\n어려운 발길의 이웃을 처음 도감에 적으면 열려요")
			if float(Z.stock.get(id, 0)) > 0:
				out.state = "free"
				out.text = str(def.name) + " 놓기 · 가진 것으로, 돈 안 듦"
				return out
			var cost := Game.sim.item_cost(zid, id)
			out.cost = cost
			out.net = -cost
			if money < cost:
				return _poor(out, cost, money)
			out.state = "pay"
			out.text = str(def.name) + " 놓기 · 돈 " + Num.js_str(cost)
		"small":
			var sm = z.get("earn", {}).get("small")
			var nm: String = str(sm.name) if sm is Dictionary else "작은 벌이"
			if not cur in z.smallOn:
				return _block(out, nm + "는 " + _names(zid, z.smallOn) + "에서만 해요")
			if Num.truthy(Z.sold.get(k)):
				return _block(out, "이 칸은 올해 이미 거뒀어요")
			var inc := float(Game.cfg.income.small)
			out.state = "earn"
			out.back = inc
			out.net = inc
			out.text = nm + " · 돈 +" + Num.js_str(inc) + "\n이 칸의 먹이가 줄어요"
	return out


static func _block(out: Dictionary, why: String) -> Dictionary:
	out.state = "block"
	out.text = why
	return out


static func _poor(out: Dictionary, cost: float, money: float) -> Dictionary:
	out.state = "poor"
	out.text = poor_text(cost, money)
	return out


## 돈이 모자랄 때의 까닭 한 줄
static func poor_text(cost: float, money: float) -> String:
	return "돈이 모자라요 · " + Num.js_str(cost) + " 들어요, 지금 " + Num.js_str(money)


## 땅 칸 풀이(고르는 단추에 씀)
static func tile_desc(zid: String, id: String) -> String:
	var z := _zone(zid)
	var t: Dictionary = z.tile.get(id, {})
	if t.is_empty():
		return ""
	var s := str(t.name) + ": " + str(t.get("goodFor", "")).trim_suffix(".") + "."
	s += " 한 칸에 돈 " + Num.js_str(Game.sim.tile_cost(zid, id)) + "."
	if Num.truthy(t.get("money")):
		s += " 매일 +" + Num.js_str(Game.cfg.income.big) + "."
		var back := refund(zid, id)
		s += (" 지은 칸은 헐면 " + Num.js_str(back) + "이 돌아와요.") if back > 0 else " 헐어도 돈은 돌아오지 않아요."
	return s


## 이 도구를 좋아하는 이웃의 이름(자료의 itemLikes)
static func item_likers(zid: String, id: String) -> PackedStringArray:
	var out := PackedStringArray()
	for sp in _zone(zid).species:
		if Num.truthy(sp.get("stub")):
			continue
		for l in sp.get("itemLikes", []):
			if l is Dictionary and str(l.get("item", "")) == id:
				out.append(str(sp.name))
				break
	return out


## 알림의 첫 줄(폰은 첫 줄만 보이고 누르면 풀이가 펼쳐짐): "물꼬 · 논에 놓아요"
static func item_head(zid: String, id: String) -> String:
	var def = _zone(zid).item.get(id)
	if def == null:
		return ""
	return str(def.name) + " · " + ("아무 칸에나 놓아요" if "*" in def.placeOn else _names(zid, def.placeOn) + "에 놓아요")


## 돌봄 도구 풀이: 무엇을 하는지, 어디에 놓는지, 누구에게 좋은지, 돈. 여러 줄
static func item_desc(zid: String, id: String) -> String:
	var z := _zone(zid)
	var def = z.item.get(id)
	if def == null:
		return ""
	var lines := PackedStringArray()
	var does := str(def.get("does", "")).trim_suffix(".")
	if does != "":
		lines.append(does + ".")
	var where := "아무 칸에나 놓아요." if "*" in def.placeOn else _names(zid, def.placeOn) + " 칸에 놓아요."
	lines.append(where)
	var likers := item_likers(zid, id)
	if id == "watergate":
		lines.append("물꼬를 놓은 논은 얕은 물가처럼 쳐져요." + ((" " + Text.josa(Text.join_names(Array(likers)), "이/가") + " 좋아해요.") if likers.size() > 0 else ""))
	else:
		lines.append(CARE_LINE + ((" 특히 " + Text.josa(Text.join_names(Array(likers)), "이/가") + " 좋아해요.") if likers.size() > 0 else ""))
	var cost := Game.sim.item_cost(zid, id)
	var st := float(Game.state.z[zid].stock.get(id, 0)) if not Game.state.is_empty() and Game.state.z.has(zid) else 0.0
	lines.append(("가진 것 " + Num.js_str(st) + "개. 놓을 때 돈이 들지 않아요.") if st > 0 else ("하나에 돈 " + Num.js_str(cost) + ". 거두면 가진 것이 돼요."))
	if not Game.sim.item_open(zid, id):
		lines.append("어려운 발길의 이웃을 처음 도감에 적으면 살 수 있어요.")
	return "\n".join(lines)
