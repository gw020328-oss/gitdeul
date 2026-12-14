extends TestCase
## 탐조대 벽 안 어디에 서도 탐조대 안(world.hide_at)으로 셈(3차 회의: 탐조대 안에 서 있는데 "너무 가까이 갔어요").
## 전에는 가운데 0.69m 원만 봐서 창가와 옆벽 가(벽 안 바닥의 절반쯤)에서는 이웃이 알아챘음. 벽 밖은 그대로 탐조대 밖.

const SIDE := 1.11 - 0.05 - 0.25  # 옆벽 안쪽에서 몸 반지름을 뺀 자리
const FRONT := 0.945 - 0.06 - 0.25  # 창 난 앞벽 안쪽


func _count(world, h: Vector2) -> Array:
	var yaw := atan2(-h.x, -h.y)
	var inside := 0
	var miss := 0
	for i in range(-10, 11):
		for j in range(-10, 10):
			var l := Vector2(i * 0.1, j * 0.1)
			if absf(l.x) > SIDE or l.y < -0.95 or l.y > FRONT:
				continue
			inside += 1
			var w := h + l.rotated(-yaw)
			if world.hide_at(w.x, w.y) == "":
				miss += 1
	return [inside, miss]


func test_탐조대_벽_안은_모두_탐조대() -> bool:
	for zid in ["field", "coast"]:
		var main: Node = add_node((load("res://main.tscn") as PackedScene).instantiate())
		Game.new_game("", "")
		await frames(2)
		Game.state.z[zid].open = true
		Game.sim.set_zone(zid)
		var world = main.get_node("World")
		if str(world.zone_id) != zid:
			world.build(zid)
		for h: Vector2 in world.hide_spots():
			var r := _count(world, h)
			eq(r[1], 0, "%s 탐조대 %s: 벽 안 %d점이 모두 탐조대 안" % [zid, h, r[0]])
			var fwd := -h.normalized()
			ok(world.hide_at(h.x + fwd.x * 1.6, h.y + fwd.y * 1.6) == "", "%s: 창 밖 1.6m는 탐조대 밖" % zid)
			ok(world.hide_at(h.x - fwd.x * 1.5, h.y - fwd.y * 1.5) == "", "%s: 뒤 문 밖 1.5m는 탐조대 밖" % zid)
			var lat := Vector2(-fwd.y, fwd.x)
			ok(world.hide_at(h.x + lat.x * 1.4, h.y + lat.y * 1.4) == "", "%s: 옆벽 밖 1.4m는 탐조대 밖" % zid)
		main.queue_free()
		await frames(2)
	Game.new_game("", "")
	return true
