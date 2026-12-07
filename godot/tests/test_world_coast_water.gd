extends TestCase
## 바닷가 물 면(바닷가 세션). 화면 없이: 지어지는가, 물높이를 따라 오르내리는가, 땅 높이가 꼭짓점에 들어가는가.


func _ground(x: float, z: float) -> float:
	return -0.1 + 0.01 * x  # 서쪽으로 낮아지는 비탈


func test_짓기와_물높이() -> bool:
	var w := TideWater.new()
	w.build(Callable(self, "_ground"), -30.0, 5.0, 20.0)
	ok(w.mesh != null, "그물이 있음")
	ok(w.tris > 1000 and w.tris < 8000, "세모 수가 예산 안: %d" % w.tris)
	w.set_level(0.015)
	near(w.position.y, 0.015 * 2.7, 1e-5, "물높이가 면의 높이")
	w.set_level(-0.115)
	near(w.position.y, -0.115 * 2.7, 1e-5, "썰물")
	w.free()
	return true


func test_꼭짓점에_땅_높이() -> bool:
	var w := TideWater.new()
	w.build(Callable(self, "_ground"), -30.0, 5.0, 20.0)
	var arr := (w.mesh as ArrayMesh).surface_get_arrays(0)
	var pos: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	var uv: PackedVector2Array = arr[Mesh.ARRAY_TEX_UV]
	near(uv[0].x, _ground(pos[0].x, pos[0].z), 1e-5, "첫 꼭짓점의 땅 높이")
	near(uv[100].x, _ground(pos[100].x, pos[100].z), 1e-5, "백째 꼭짓점의 땅 높이")
	w.free()
	return true


func test_면이_위를_봄() -> bool:
	# 고도는 시계 방향이 앞면. 위에서 볼 때 모든 세모가 시계 방향이 아니면 컬링되어 물이 통째로 안 보임(12월 7일에 겪음)
	var w := TideWater.new()
	w.build(Callable(self, "_ground"), -30.0, 5.0, 20.0)
	var f := (w.mesh as ArrayMesh).get_faces()
	var bad := 0
	for i in range(0, f.size(), 3):
		var n := (f[i + 1] - f[i]).cross(f[i + 2] - f[i])  # 고도: 앞면의 법선은 이 곱의 반대 쪽
		if n.y > 0.0:
			bad += 1
	eq(bad, 0, "뒷면으로 깔린 세모 수")
	w.free()
	return true
