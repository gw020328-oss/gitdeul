class_name Survey
extends RefCounted
## 흔적 조사의 규칙(GD-46, 1.1). 살핀 흔적을 수첩에 기록하고, 탐조대(world.hide_at 이 잡는 자리)나 들녘의 집(일지를 쓸 때)에서 냄. 노드 없음.
## 일지 규칙(core/journal.gd)과 같은 꼴: 고도만의 것이고 저장 열쇠 하나(state.survey). 첫 기록을 할 때 생기고, 없으면 빈 것으로 읽음.
##   그래서 1.0의 저장은 그대로 열리고, store.gd 의 기본 꼴과 판 번호는 그대로임. 금본 비교와 균형 모의의 사람은 sim.find_trace 만 부르고 내지 않으므로 값이 같음.
## 저장: state.survey = {"notes": [기록, ...], "sent": 낸 기록 수(모두), "paidAll": 값을 받은 기록 수(모두), "paidDay": "해-날", "paidN": 그날 값을 받은 기록 수}
## 기록: {sp, what(흔적 종류), type(passed 다녀간, hidden 숨은 이웃), zone, y, d}
## 돈의 숫자는 data/config.json 의 survey: pay(기록 하나), perDay(같은 날 찾은 기록 가운데 값을 받는 수), every(값을 받은 기록 몇 장마다), grant(지원금).
##   하루의 상한은 기록을 찾은 날로 셈. 그래서 그날 안 내고 다음 날 내도 잃는 것이 없음. 상한을 넘긴 기록은 값이 없고 지원금 셈에도 들지 않음(설계의 모의값과 같음). 낸 수(sent)에는 듦.
##   time(살피는 초), reach(살필 수 있는 거리 m)는 걷는 화면(modes/walk/walk_survey.gd)이 씀


static func cfg() -> Dictionary:
	return Cfg.d().get("survey", {"pay": 1, "perDay": 2, "every": 5, "grant": 2, "time": 1.5, "reach": 3})


static func data(state: Dictionary) -> Dictionary:
	var v = state.get("survey")
	return v if v is Dictionary else {}


## 아직 안 낸 기록
static func notes(state: Dictionary) -> Array:
	var n = data(state).get("notes")
	return n if n is Array else []


static func pending(state: Dictionary) -> int:
	return notes(state).size()


## 지금까지 낸 기록 수
static func sent(state: Dictionary) -> int:
	return int(float(data(state).get("sent", 0)))


## 지금까지 값을 받은 기록 수(지원금은 이것의 every 장마다)
static func paid_all(state: Dictionary) -> int:
	return int(float(data(state).get("paidAll", 0)))


static func day_key(y: Variant, d: Variant) -> String:
	return "%d-%d" % [int(float(y)), int(float(d))]


## 살핀 흔적 하나를 수첩에 적음. trace 는 Z.traces 의 한 칸(sim.find_trace 가 돌려준 out.trace). 적은 기록을 돌려줌. 저장은 부르는 쪽이 함
static func add(state: Dictionary, trace: Dictionary, zone_id: String) -> Dictionary:
	if not (state.get("survey") is Dictionary):
		state.survey = {"notes": [], "sent": 0}
	var sv: Dictionary = state.survey
	if not (sv.get("notes") is Array):
		sv.notes = []
	var note := {"sp": str(trace.get("sp", "")), "what": str(trace.get("what", "")), "type": str(trace.get("type", "")),
		"zone": zone_id, "y": state.get("year", 1), "d": state.get("day", 1)}
	sv.notes.append(note)
	return note


## 지금 안 낸 기록을 모두 내면 받을 것: {n 낼 기록 수, paid 값을 받는 기록 수, m 기록의 값, g 지원금, sent 낸 뒤의 모두, paidAll 낸 뒤의 값 받은 모두}. 상태는 바꾸지 않음
static func quote(state: Dictionary) -> Dictionary:
	var c := cfg()
	var sv := data(state)
	var list := notes(state)
	var per := int(float(c.perDay))
	var used := {}
	if sv.has("paidDay"):
		used[str(sv.paidDay)] = int(float(sv.get("paidN", 0)))
	var paid := 0
	for nt in list:
		var k := day_key(nt.get("y", 0), nt.get("d", 0))
		var u := int(used.get(k, 0))
		if u < per:
			used[k] = u + 1
			paid += 1
	var before := paid_all(state)
	var after := before + paid
	var every := maxi(1, int(float(c.every)))
	var grants := int(after / every) - int(before / every)
	return {"n": list.size(), "paid": paid, "m": float(paid) * float(c.pay), "g": float(grants) * float(c.grant),
		"sent": sent(state) + list.size(), "paidAll": after, "used": used}


## 안 낸 기록을 모두 냄. 받은 것(quote 의 꼴)을 돌려줌. 낼 것이 없으면 n 이 0. 저장은 부르는 쪽이 함
## 돈은 state.money 에, 오늘 받은 돈은 state.today.survey 에, 오늘 낸 수는 state.today.surveyN 에 더함(결산의 돈 줄은 낸 날에만 생김)
static func submit(state: Dictionary) -> Dictionary:
	var q := quote(state)
	if int(q.n) == 0:
		return q
	var sv: Dictionary = state.survey
	sv.notes = []
	sv.sent = q.sent
	sv.paidAll = q.paidAll
	# 다음에 낼 기록은 오늘이나 그 뒤에 찾은 것뿐이므로, 오늘 값을 받은 수만 남김
	var today := day_key(state.get("year", 1), state.get("day", 1))
	sv.paidDay = today
	sv.paidN = int(q.used.get(today, 0))
	var got: float = float(q.m) + float(q.g)
	state.money = float(state.get("money", 0)) + got
	var T = state.get("today")
	if T is Dictionary:
		T.survey = float(T.get("survey", 0)) + got
		T.surveyN = int(float(T.get("surveyN", 0))) + int(q.n)
	q.erase("used")
	# 길잡이에 쓰는 발자국(core/guide_steps.gd)
	q.step = GuideSteps.earn(state)
	return q


## 지금 서 있는 자리에서 낼 수 있는가: 탐조대(world.hide_at 이 돌려준 이름이 있음)이고 안 낸 기록이 있음
static func can_submit_at(state: Dictionary, hide_name: String) -> bool:
	return hide_name != "" and pending(state) > 0
