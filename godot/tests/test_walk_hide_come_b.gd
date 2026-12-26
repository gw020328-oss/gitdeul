extends "res://tests/walk_hide_rig.gd"
## 숨는 자리에서 15초 가만히 있으면 와 있는 이웃 하나가 제 걸음으로 창 앞에 옴(숲, 바닷가).


func test_기다리면_다가옴_숲() -> bool:
	await _coming("forest", "hide")
	await _coming("forest", "tree_hide")
	return true


func test_기다리면_다가옴_바닷가() -> bool:
	await _coming("coast", "hide")
	await _coming("coast", "mud_cam")
	return true
