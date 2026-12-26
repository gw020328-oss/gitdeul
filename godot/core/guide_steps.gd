class_name GuideSteps
extends RefCounted
## 길잡이를 쓰는 값, 발자국의 규칙(GD-46). 노드 없음. 화면은 UiAiPanel(쓰기)과 UiStepGain(얻는 순간).
##   쓰기: 길잡이를 한 번 열 때 cost 개. 길을 찾은 뒤에만 씀. 그날 연 이웃은 다 칠하거나(finish) 날이 바뀔 때까지 닫았다 열어도 다시 쓰지 않음
##   얻기: 흔적 조사 기록을 낼 때(Survey.submit) 하나. 하루 perDay 개까지, 모아 두는 것은 max 개까지
## 저장: state.guide = {"n": 가진 수, "gotDay": "해-날", "gotN": 그날 얻은 수, "openDay": "해-날", "open": [그날 연 이웃, ...]}
##   survey 처럼 처음 쓰거나 얻을 때 생기고, 없으면 start 개를 가진 것으로 읽음(1.0, 1.1의 저장도 같음. 지난 기록은 소급하지 않음).
## 숫자는 data/config.json 의 guide


static func cfg() -> Dictionary:
	return Cfg.d().get("guide", {"start": 1, "perDay": 1, "max": 3, "cost": 1})


static func top() -> int:
	return int(float(cfg().max))


static func _data(state: Dictionary) -> Dictionary:
	var v = state.get("guide")
	return v if v is Dictionary else {}


static func _today(state: Dictionary) -> String:
	return Survey.day_key(state.get("year", 1), state.get("day", 1))


static func count(state: Dictionary) -> int:
	return clampi(int(float(_data(state).get("n", cfg().start))), 0, top())


## 오늘 이미 연 이웃인가(다시 열어도 쓰지 않음)
static func opened(state: Dictionary, id: String) -> bool:
	var g := _data(state)
	return str(g.get("openDay", "")) == _today(state) and g.get("open") is Array and (g.open as Array).has(id)


static func can_open(state: Dictionary, id: String) -> bool:
	return opened(state, id) or count(state) >= int(float(cfg().cost))


## 길잡이를 엶. 모자라면 거짓(아무것도 바꾸지 않음). gift 면 모자라도 있는 만큼만 쓰고 엶(처음 해 보는 안내). 저장은 부르는 쪽이 함
static func open(state: Dictionary, id: String, gift: bool = false) -> bool:
	if opened(state, id):
		return true
	if not gift and not can_open(state, id):
		return false
	var g := _own(state)
	g.n = maxi(0, count(state) - int(float(cfg().cost)))
	if str(g.get("openDay", "")) != _today(state) or not (g.get("open") is Array):
		g.openDay = _today(state)
		g.open = []
	g.open.append(id)
	return true


## 다 칠함. 같은 날 다시 열면 새로 씀
static func finish(state: Dictionary, id: String) -> void:
	if opened(state, id):
		(state.guide.open as Array).erase(id)


## 흔적 조사 기록을 냄. {got 얻은 수, n 가진 수, full 가득 차서 못 얻었거나 이번에 가득 참}
static func earn(state: Dictionary) -> Dictionary:
	var n := count(state)
	var g := _data(state)
	var had := int(float(g.get("gotN", 0))) if str(g.get("gotDay", "")) == _today(state) else 0
	if n >= top():
		return {"got": 0, "n": n, "full": true}
	if had >= int(float(cfg().perDay)):
		return {"got": 0, "n": n, "full": false}
	g = _own(state)
	g.n = n + 1
	g.gotDay = _today(state)
	g.gotN = had + 1
	return {"got": 1, "n": n + 1, "full": n + 1 >= top()}


static func _own(state: Dictionary) -> Dictionary:
	if not (state.get("guide") is Dictionary):
		state.guide = {"n": count(state)}
	return state.guide
