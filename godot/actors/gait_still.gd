class_name GaitStill
extends RefCounted
## 가만히 있는 이웃: 나무에 앉는 이웃(올빼미, 하늘다람쥐), 누워 쉬는 이웃(물범), 풀, 구경꾼(사람). 웹 판 updStill.
## 앉은 이웃은 머묾부터 쉼. 구경꾼은 가끔 고개를 듦(alert).


static func update(a: Actor, _dt: float) -> void:
	if a.kind == "person":
		a.mode = "alert" if sin(a.clock * 0.4) > 0.3 else "idle"
	else:
		a.mode = "rest" if a.state == "rest" else "idle"
	if a.t <= 0.0:
		a.t = 6.0 + a.rand() * 6.0
		a.state = "idle" if a.state == "rest" or (a.stage < 2 and a.kind != "person") else "rest"
	a.mode_speed = 1.0
