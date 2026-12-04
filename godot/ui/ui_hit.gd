class_name UiHit
extends RefCounted
## 화면의 한 점 위에 누르는 것을 받는 UI가 있는가. 손가락 사건은 UI가 받은 뒤에도 3D 쪽까지 내려가므로
## 가꾸는 화면(G3)과 걷는 화면(G4)이 손가락을 땅에 쓰기 전에 이것으로 거름.
## 약속(G4의 WalkTouch.ui_at 과 같음): 보이고, mouse_filter 가 STOP 인 Control. 화면의 60% 넘게 덮는 판은 치지 않음.
## 화면(G7)의 패널은 바탕까지 STOP 이라 패널 위를 눌러도 땅이 바뀌지 않음.

const BIG := 0.6


static func at(tree: SceneTree, pos: Vector2) -> Control:
	if tree == null:
		return null
	var vp := tree.root.get_visible_rect().size
	for layer in tree.root.find_children("*", "CanvasLayer", true, false):
		if not (layer as CanvasLayer).visible:
			continue
		for c in layer.find_children("*", "Control", true, false):
			var ctl := c as Control
			if ctl.mouse_filter != Control.MOUSE_FILTER_STOP or not ctl.is_visible_in_tree():
				continue
			var r := ctl.get_global_rect()
			if r.size.x * r.size.y > vp.x * vp.y * BIG:
				continue
			if r.has_point(pos):
				return ctl
	return null


static func blocks(tree: SceneTree, pos: Vector2) -> bool:
	return at(tree, pos) != null
