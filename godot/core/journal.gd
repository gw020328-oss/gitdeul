class_name Journal
extends RefCounted
## 관찰 일지의 규칙(GD-46). 집에서 하루에 한 번 씀. 한 쪽은 그날 일어난 일(Game.state.today)로 저절로 채워짐. 노드 없음.
## 저장: state.journal = {"pages": [쪽, ...]}. 고도만의 것이고, 첫 쪽을 쓸 때 생김(안 쓴 판의 저장은 웹 판과 그대로 같음).
## 쪽: {y, d, zone, seen: [이웃 id], new: [처음 적은 이웃 id], up: [[이웃 id, 단계]], m: 받은 돈, g: 지원금(받은 쪽에만)}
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


## 오늘의 쪽을 씀. 쓴 쪽을 돌려줌. 오늘 이미 썼으면 빈 것. 저장은 부르는 쪽이 함
static func write(state: Dictionary) -> Dictionary:
	if written_today(state):
		return {}
	var pg := draft(state)
	if pages(state).is_empty():
		state.journal = {"pages": []}
	var all := pages(state)
	all.append(pg)
	if all.size() % int(cfg().every) == 0:
		pg.g = float(cfg().grant)
	state.money += pg.m + pg.get("g", 0.0)
	state.today.journal = pg.m + pg.get("g", 0.0)
	return pg
