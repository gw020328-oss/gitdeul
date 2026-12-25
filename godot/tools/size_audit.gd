extends SceneTree
## 걷는 화면에 실제로 세워지는 크기를 잼(GD-46 점검). 화면 없이 돎. 아무것도 고치지 않음.
##   godot --headless --no-header --path godot --script res://tools/size_audit.gd > 크기.txt
## 이웃: 서른여섯 종을 ActorsRoot 가 게임에서처럼 세우게 하고(머묾, 앞의 셋까지), 뼈나 모양 키를 놓은 첫 자세의 꼭짓점을 세계 자리로 옮겨 상자를 잼.
## 물건: 구역의 board_cell(판)과 field_cell, extras(둘레)가 놓는 그대로의 변환을 그물 상자에 곱함. 값은 미터.
## 줄: ACTOR 구역 id 마리 키 길이(수평 긴 쪽) 배율 파일의키 파일의길이 / PROP 구역 판|둘레 이름 수 키(가장 작음, 가운데, 가장 큼) 폭(가운데)

## 재는 몸통은 size_audit_body.gd. 자동 로드(Game)를 쓰는 코드라 나무가 선 뒤에 읽음


func _initialize() -> void:
	await process_frame
	await (load("res://tools/size_audit_body.gd") as GDScript).new().run(self)
	quit(0)
