extends TestCase
## 세 구역의 이웃이 덜 자주 셈해도(한 번에 0.2초까지 쌓인 시간) 튀거나 깨지지 않고, 가까운 것만 자주 셈하는 길이 그대로 되는지(G6).

const SPECIES := [
	["pirami", "fish", Vector2(-19.5, 0)], ["eoreumchi", "fish", Vector2(-19.5, 4)], ["otter", "mammal", Vector2(-19.5, -4)],
	["scopsowl", "bird", Vector2(0, 0)], ["flyingsquirrel", "mammal", Vector2(1, 1)], ["roedeer", "mammal", Vector2(-6, 6)], ["hare", "mammal", Vector2(6, 6)],
	["fiddler", "crab", Vector2(0, 20)], ["seal", "mammal", Vector2(3, 22)], ["spoonbill", "bird", Vector2(-3, 21)], ["heron", "bird", Vector2(6, 21)],
]


func _rig(throttle: bool) -> ActorsRoot:
	Game.new_game("", "")
	var root := ActorsRoot.new()
	root.anim_enabled = false
	root.throttle = throttle
	root.show_in_tend = true
	root.land = ActorLand.new(ActorsFakeWorld.new())
	add_node(root)
	return root


func _spawn(root: ActorsRoot) -> Array[Actor]:
	var out: Array[Actor] = []
	for e in SPECIES:
		var a := root.spawn_one(e[0], e[1], ActorCfg.move_of(e[0], e[1]), "0,0", 0, 3)
		a.p = e[2]
		a.home = e[2]
		a.spot = e[2]
		a.tgt = e[2]
		out.append(a)
	return out


func test_한_번에_0점2초씩_셈해도_안_튐() -> bool:
	for dt: float in [0.033, 0.1, 0.2]:
		var root := _rig(false)
		var list := _spawn(root)
		var prev: Array[Vector2] = []
		var prev_vis: Array[bool] = []
		for a in list:
			prev.append(a.p)
			prev_vis.append(true)
		var worst := 0.0
		for t in int(600.0 / dt):
			# 사람이 둘레를 천천히 돌며 다가옴
			var ang := t * dt * 0.3
			root.update(dt, {"on": true, "x": cos(ang) * 8.0, "z": 10.0 + sin(ang) * 8.0, "still": 0.0, "fast": t % 400 > 380, "hide": false, "k": 1.0})
			for k in list.size():
				var a: Actor = list[k]
				ok(is_finite(a.p.x) and is_finite(a.p.y), "%s 의 자리가 셈 가능" % a.sp)
				# 안 보이던 이웃이 다시 나타나는 것(구멍에서 나옴, 날아와 내려앉음)은 튄 것이 아님
				if a.visible and prev_vis[k] and not a.gone:
					worst = maxf(worst, a.p.distance_to(prev[k]) / dt)
				prev[k] = a.p
				prev_vis[k] = a.visible
		ok(worst < 40.0, "dt %.3f: 한 장면에 튄 가장 빠른 속도 %.1f m/s (날아오르는 새 포함)" % [dt, worst])
		root.free()
	return true


func test_구역_이웃도_먼_것은_덜_자주_셈함() -> bool:
	var root := _rig(true)
	var cam := Camera3D.new()
	root.add_child(cam)
	cam.look_at_from_position(Vector3(0, 1.5, 12), Vector3(0, 1.5, 30))
	cam.current = true
	await frames(2)
	var near_c := root.spawn_one("fiddler", "crab", "burrower", "0,0", 0, 2)
	near_c.p = Vector2(0, 20)
	var far_o := root.spawn_one("otter", "mammal", "amphibian", "0,0", 0, 2)
	far_o.p = Vector2(-19.5, 0)  # 카메라 뒤쪽 멀리
	root.observer_fn = func() -> Dictionary: return {"on": false}
	for i in 120:
		root._process(1.0 / 60.0)
	ok(near_c.ticks >= 110, "가까운 게는 거의 매 장면 (%d)" % near_c.ticks)
	ok(far_o.ticks <= 30, "멀고 화면 밖의 수달은 덜 자주 (%d)" % far_o.ticks)
	return true
