extends TestCase
## 이웃의 얼굴 그림(UiPortrait: 도감, 정리, 일지, 흔적 카드, 이름 짓기)에서 몸이 틀에 닿지 않음(GD-46).
## 자료의 모든 종을 idle 몸짓의 여러 때로 봄. 새 종이 들어와도 저절로 걸림.
## 화면 없이는 화소가 없어서 꼭짓점이 놓이는 자리로 봄. 화소로 세는 것은 ui/dev/portrait_shots.gd

const EDGE_MAX := 0.95


func test_모든_종의_몸이_틀에_닿지_않고_작지도_않음() -> bool:
	var bad := PackedStringArray()
	var slow := 0
	for sp in Game.content.sp:
		var p := UiPortrait.make(sp, 120.0)
		var t0 := Time.get_ticks_usec()
		add_node(p)
		slow = maxi(slow, Time.get_ticks_usec() - t0)
		var inst := p.find_child("Model", true, false) as Node3D
		if inst == null:
			fail("%s 모형이 없음" % sp)
			continue
		var cam := p.find_children("*", "Camera3D", true, false)[0] as Camera3D
		# 맞출 때 본 때와 다른 때도 보려고 더 촘촘히
		var b := UiPortrait.frame_box(cam, UiPortrait.idle_points(inst, 13))
		if not Rect2(-EDGE_MAX, -EDGE_MAX, EDGE_MAX * 2, EDGE_MAX * 2).encloses(b):
			bad.append(sp)
		ok(maxf(b.size.x, b.size.y) > 1.5, "%s 몸이 틀의 4분의 3은 참 %s" % [sp, b])
		ok(b.get_center().length() < 0.1, "%s 가운데에 있음 %s" % [sp, b])
		ok(cam.near < -(cam.transform.affine_inverse() * Vector3.ZERO).z * 0.5, "%s 카메라 앞면이 몸을 자르지 않음" % sp)
	print("  얼굴 그림 하나를 처음 맞추는 데 가장 길게 %.1fms" % (slow / 1000.0))
	eq(bad.size(), 0, "틀에 닿는 종 " + ", ".join(bad))
	return true


## 재는 길이 정말 몸짓을 따라가는지: 여러 때를 보면 한 때보다 넓어야 함.
## 어름치는 뼈대가 아니라 모양 바꿈으로 움직임. 두루미, 황새, 큰고니의 idle 은 원래 움직임이 없어 여기 넣지 않음
func test_몸짓을_따라_잼() -> bool:
	for sp in ["wfgoose", "heron", "otter", "eoreumchi"]:
		var p := UiPortrait.make(sp, 120.0)
		add_node(p)
		var inst := p.find_child("Model", true, false) as Node3D
		var still := _box(UiPortrait.idle_points(inst, 1))
		var moving := _box(UiPortrait.idle_points(inst, 8))
		ok(moving.size.length() > still.size.length() * 1.002, "%s 몸짓만큼 넓어짐 %s, %s" % [sp, still.size, moving.size])
	return true


func _box(pts: PackedVector3Array) -> AABB:
	var b := AABB(pts[0], Vector3.ZERO)
	for q in pts:
		b = b.expand(q)
	return b
