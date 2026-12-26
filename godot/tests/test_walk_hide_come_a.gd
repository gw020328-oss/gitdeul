extends "res://tests/walk_hide_rig.gd"
## 숨는 자리에서 15초 가만히 있으면 와 있는 이웃 하나가 제 걸음으로 창 앞에 옴(들녘, 냇가).


func test_기다리면_다가옴_들녘() -> bool:
	await _coming("field", "hide")
	return true


func test_기다리면_다가옴_냇가() -> bool:
	await _coming("stream", "water_cam")
	return true
