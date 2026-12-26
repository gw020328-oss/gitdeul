class_name Journal
extends RefCounted
## 관찰 일지의 규칙(GD-46). 집에서 하루에 한 번 씀. 한 쪽은 그날 일어난 일(Game.state.today)로 저절로 채워짐. 노드 없음.
## 저장: state.journal = {"pages": [쪽, ...]}. 고도만의 것이고, 첫 쪽을 쓸 때 생김(안 쓴 판의 저장은 웹 판과 그대로 같음).
## 쪽: {y, d, zone, seen: [이웃 id], new: [처음 적은 이웃 id], up: [[이웃 id, 단계]], m: 받은 돈, g: 지원금(받은 쪽에만)}
##   뒤에 더한 열쇠(없는 옛 쪽도 그대로 읽힘): memo 직접 남긴 한 줄, sv 그날 낸 흔적 조사 기록 수, sm 그 기록을 일지와 함께 내고 받은 돈
## 돈의 숫자는 data/config.json의 journal: per(본 이웃 한 종), perMax(몇 종까지), first(처음 본 이웃이 있으면), up(단계가 오른 이웃이 있으면),
## max(하루에 많아야), every(몇 쪽마다), grant(지원금). 지원금은 이어 쓴 날이 아니라 쌓인 쪽 수로 세고 max에 들지 않음


static func cfg() -> Dictionary:
	return Cfg.d().journal


static func pages(state: Dictionary) -> Array:
	var j = state.get("journal")
	return j.pages if j is Dictionary and j.get("pages") is Array else []


static func written_today(state: Dictionary) -> bool:
	var p := pages(state)
	return not p.is_empty() and float(p[-1].y) == float(state.year) and float(p[-1].d) == float(state.day)


## 오늘의 쪽(아직 안 쓴 것). 처음 본 이웃은 도감에 첫 단계를 적은 이웃, 단계가 오른 이웃은 둘째 단계부터(한 이웃을 두 번 세지 않음)
static func draft(state: Dictionary) -> Dictionary:
	var T: Dictionary = state.today
	var seen: Array = T.get("watched", {}).keys()
	var fresh := []
	var up := []
	for r in T.get("recs", []):
		if not r.sp in seen:
			seen.append(r.sp)
		if int(r.k) == 1:
			fresh.append(r.sp)
		else:
			up.append([r.sp, int(r.k)])
	var pg := {"y": state.year, "d": state.day, "zone": state.zone, "seen": seen, "new": fresh, "up": up}
	pg.m = pay(pg)
	return pg


static func pay(pg: Dictionary) -> float:
	var c := cfg()
	var v := minf(pg.seen.size(), float(c.perMax)) * float(c.per)
	if not pg.new.is_empty():
		v += float(c.first)
	if not pg.up.is_empty():
		v += float(c.up)
	return minf(v, float(c.max))


## 직접 남기는 한 줄의 길이
const MEMO_MAX := 30


## 오늘의 쪽을 씀. 쓴 쪽을 돌려줌. 오늘 이미 썼으면 빈 것. 저장은 부르는 쪽이 함. memo 는 직접 남긴 한 줄(비면 열쇠를 만들지 않음)
static func write(state: Dictionary, memo: String = "") -> Dictionary:
	if written_today(state):
		return {}
	var pg := draft(state)
	var line := memo.strip_edges().left(MEMO_MAX)
	if line != "":
		pg.memo = line
	if pages(state).is_empty():
		state.journal = {"pages": []}
	var all := pages(state)
	all.append(pg)
	if all.size() % int(cfg().every) == 0:
		pg.g = float(cfg().grant)
	state.money += pg.m + pg.get("g", 0.0)
	state.today.journal = pg.m + pg.get("g", 0.0)
	return pg


## 일지와 함께 낸 흔적 조사(Survey.submit 이 돌려준 것)를 쪽에 적음. 기록 수는 그날 탐조대에서 먼저 낸 것까지. 없으면 열쇠를 만들지 않음
static func note_survey(state: Dictionary, pg: Dictionary, got: Dictionary) -> void:
	var n := int(float(state.today.get("surveyN", 0)))
	if n > 0:
		pg.sv = n
	var v := float(got.get("m", 0)) + float(got.get("g", 0))
	if v > 0.0:
		pg.sm = v


## 쪽에 적히는 글(쪽의 값만으로 지음. 옛 쪽도 됨). sp 는 종 사전(Content.sp), zone_name 은 구역 id -> 이름
static func lines(pg: Dictionary, sp: Dictionary, zone_name: Callable) -> Array[String]:
	var out: Array[String] = []
	var seen: Array = pg.seen
	if seen.is_empty():
		out.append("%s에서 조용한 하루를 보냈어요. 만난 이웃은 없어요." % zone_name.call(str(pg.zone)))
	else:
		# 하루에 여러 구역을 다녔으면 이웃이 사는 구역을 모두 적음
		var zs := []
		for id in seen:
			var z := str(sp[id].zone) if sp.has(id) else str(pg.zone)
			if not z in zs:
				zs.append(z)
		out.append("%s에서 %s 만났어요." % [Text.join_names(zs.map(func(z): return zone_name.call(z))), Text.josa(_names(seen, sp), "을/를")])
	if not (pg.new as Array).is_empty():
		out.append("처음 본 이웃은 %s." % Text.josa(_names(pg.new, sp), "이에요/예요"))
	if int(float(pg.get("sv", 0))) > 0:
		out.append("흔적 조사 기록을 %d장 냈어요." % int(float(pg.sv)))
	return out


## 넷까지는 이름을 모두, 그보다 많으면 셋과 나머지 수
static func _names(ids: Array, sp: Dictionary) -> String:
	var ns := ids.map(func(id): return str(sp[id].name) if sp.has(id) else str(id))
	if ns.size() <= 4:
		return Text.join_names(ns)
	return ", ".join(ns.slice(0, 3)) + " 외 %d종" % (ns.size() - 3)
