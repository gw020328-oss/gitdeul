extends TestCase
## 냇가 물고기가 놀라 튈 때 물가(둑)로 가 박히지 않는가(3차 회의, 나영: "다가가면 벽으로 박음").
## 실제 냇가 땅에서 물고기마다 여덟 쪽에서 사람이 다가가 튀게 하고, 튄 끝을 셈.

const DT := 0.1


func _world() -> Array:
	Game.new_game("", "")
	var w = (load("res://world/world.tscn") as PackedScene).instantiate()
	w.follow_clock = false
	w.zone_id = "stream"
	add_node(w)
	await frames(1)
	w.build("stream")
	await frames(1)
	var root := ActorsRoot.new()
	root.anim_enabled = false
	root.throttle = false
	root.land = ActorLand.new(w)
	root.zone_id = "stream"
	add_node(root)
	return [w, root]


## 판 안의 물 칸 가운데 물고기가 설 만큼 깊은 곳
func _spots(root: ActorsRoot) -> Array[Vector2]:
	var out: Array[Actor] = []
	var spots: Array[Vector2] = []
	var Z: Dictionary = Game.state.z.stream
	for k in Z.tiles:
		var a := root.spawn_one("pirami", "fish", "swim", String(k), 0, 1)
		if root.land.is_water(a.p.x, a.p.y, ActorCfg.FISH_MIN_DEPTH):
			spots.append(a.p)
		out.append(a)
	for a in out:
		root.list.erase(a)
		a.queue_free()
	return spots


func test_튄_물고기는_물가에_박히지_않음() -> bool:
	var wr: Array = await _world()
	var root: ActorsRoot = wr[1]
	var spots := _spots(root)
	ok(spots.size() >= 3, "물고기가 설 물 칸이 있음 (%d)" % spots.size())
	var darts := 0
	var blocked := 0
	var dry_tgt := 0
	var out_water := 0
	for sp in ["pirami", "eoreumchi", "gamdol"]:
		for si in spots.size():
			for dir_i in 8:
				var a := root.spawn_one(sp, "fish", "swim", "0,0", 0, 1)
				a.leader = null
				a.p = spots[si]
				a.home = a.p
				a.tgt = a.p
				a.state = "swim"
				a.t = 5.0
				var d := Vector2.from_angle(dir_i * TAU / 8.0)
				var P := {"on": true, "x": a.p.x - d.x * 1.2, "z": a.p.y - d.y * 1.2, "still": 0.0, "fast": false, "hide": false, "k": 1.0}
				GaitSwim.update(a, DT, P)
				if a.state != "dart":
					root.list.erase(a)
					a.queue_free()
					continue
				darts += 1
				if not a.ok(a.tgt.x, a.tgt.y):
					dry_tgt += 1
				for i in 40:
					var before := a.state
					a.t -= DT
					GaitSwim.update(a, DT, {"on": false})
					if not root.land.is_water(a.p.x, a.p.y, ActorCfg.FISH_MIN_DEPTH):
						out_water += 1
					if before == "dart" and a.state == "swim" and is_equal_approx(a.t, 0.5):
						blocked += 1  # 앞이 막혀 멈춤
					if a.state != "dart":
						break
				root.list.erase(a)
				a.queue_free()
	print("  튐 %d, 튀는 끝이 뭍 %d, 막혀 멈춤 %d, 물 밖 %d" % [darts, dry_tgt, blocked, out_water])
	ok(darts > 50, "튀는 일이 충분히 있음 (%d)" % darts)
	eq(out_water, 0, "물 밖으로 나가지 않음")
	ok(dry_tgt <= darts / 20, "튀는 끝이 거의 늘 물 안 (뭍 %d / %d)" % [dry_tgt, darts])
	ok(blocked <= darts / 20, "물가에 막혀 멈추는 일이 드묾 (%d / %d)" % [blocked, darts])
	return true


func test_혼자_헤엄칠_때도_목표가_물_안() -> bool:
	var wr: Array = await _world()
	var root: ActorsRoot = wr[1]
	var spots := _spots(root)
	var picks := 0
	var dry := 0
	for si in spots.size():
		var a := root.spawn_one("eoreumchi", "fish", "swim", "0,0", 0, 1)
		a.leader = null
		a.p = spots[si]
		a.home = a.p
		a.tgt = a.p
		var last := a.tgt
		for i in 600:
			a.t -= DT
			a.clock += DT
			GaitSwim.update(a, DT, {"on": false})
			if a.tgt != last:
				picks += 1
				if not a.ok(a.tgt.x, a.tgt.y):
					dry += 1
				last = a.tgt
		root.list.erase(a)
		a.queue_free()
	print("  헤엄 목표 %d, 뭍 %d" % [picks, dry])
	ok(picks > 20, "목표를 여러 번 고름 (%d)" % picks)
	ok(dry <= picks / 20, "헤엄 목표가 거의 늘 물 안 (뭍 %d / %d)" % [dry, picks])
	return true
