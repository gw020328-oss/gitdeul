extends TestCase
## 냇가 이웃의 움직임(G6): 물고기의 무리와 깊이와 흩어짐, 수달의 물과 뭍, 원앙. 대역 땅의 냇가(x -22~-17, 가운데가 깊은 소)에서 화면 없이 돎.

const U := 2.7
const DT := 0.1
const NOBODY := {"on": false}
const STREAM := Vector2(-19.5, 0.0)


func _rig() -> ActorsRoot:
	Game.new_game("", "")
	var root := ActorsRoot.new()
	root.anim_enabled = false
	root.throttle = false
	root.land = ActorLand.new(ActorsFakeWorld.new())
	add_node(root)
	return root


func _fish(root: ActorsRoot, sp: String, n: int, at: Vector2 = STREAM) -> Array[Actor]:
	var out: Array[Actor] = []
	for i in n:
		var a := root.spawn_one(sp, "fish", "swim", "0,0", i, 3)
		a.p = at + Vector2(0.2 * i, 0.3 * i)
		a.home = at
		a.spot = a.p
		a.tgt = a.p
		out.append(a)
	return out


func _P(x: float, z: float = 0.0, fast: bool = false, still: float = 0.0) -> Dictionary:
	return {"on": true, "x": x, "z": z, "still": still, "fast": fast, "hide": false, "k": 1.0}


func test_움직임_표() -> bool:
	eq(ActorCfg.move_of("otter", "mammal"), "amphibian", "수달은 물과 뭍을 오감")
	eq(ActorCfg.move_of("pirami", "fish"), "swim", "물고기는 헤엄")
	eq(ActorCfg.move_of("mandarin", "bird"), "floater", "원앙은 떠 있는 새(웹 판 그대로)")
	for id in ["eoreumchi", "gamdol", "otter", "mandarin", "ssogari", "ayu", "pirami", "galgyeoni", "beodeulchi"]:
		ok(Game.content.sp.has(id) and String(Game.content.sp[id].zone) == "stream", id + " 가 냇가 종")
		ok(ResourceLoader.exists("res://assets/animals/%s.glb" % id), id + " 모형이 있음")
	return true


func test_무리는_우두머리를_따라_돎() -> bool:
	var root := _rig()
	var fish := _fish(root, "pirami", 6)
	ok(fish[0].leader == null, "첫째가 우두머리")
	for k in range(1, 6):
		ok(fish[k].leader == fish[0], "%d째는 첫째를 따름" % k)
	var far_sum := 0.0
	var n := 0
	var seen := {}
	for t in 3000:
		root.update(DT, NOBODY)
		if t > 300:
			for k in range(1, 6):
				far_sum += fish[k].p.distance_to(fish[0].p)
				n += 1
		seen[fish[0].state] = true
	var mean := far_sum / n
	ok(mean < 2.5, "5 분 동안 무리가 우두머리 가까이 있음 (평균 %.2fm)" % mean)
	for a in fish:
		ok(a.land.is_water(a.p.x, a.p.y, ActorCfg.FISH_MIN_DEPTH), "%d째가 물 안에 있음" % a.i)
	ok(seen.has("swim") and seen.has("idle"), "헤엄치다 멈춤")
	ok(fish[0].p.distance_to(fish[0].home) < 0.55 * U + 0.5, "우두머리는 집 둘레에서 돎")
	# 무리 짓지 않는 종은 따로 돎
	var solo := _fish(root, "eoreumchi", 3, STREAM + Vector2(0, 5))
	ok(solo[1].leader == null and solo[2].leader == null, "어름치는 무리 짓지 않음")
	return true


func test_종마다_서는_깊이() -> bool:
	var root := _rig()
	var surf := _fish(root, "pirami", 1)[0]
	var bot := _fish(root, "eoreumchi", 1)[0]
	surf.p = STREAM
	bot.p = STREAM
	surf.place()
	bot.place()
	var wy := surf.land.water_y
	var bed := surf.land.sample(STREAM.x, STREAM.y)
	ok(surf.position.y > bot.position.y, "바닥에 사는 어름치가 피라미보다 깊이 있음 (%.3f 대 %.3f)" % [bot.position.y, surf.position.y])
	ok(bot.position.y >= bed + bot.size * 0.5 - 1e-3, "바닥을 뚫지 않음")
	ok(surf.position.y <= wy, "피라미는 물낯 아래")
	ok(wy - bot.position.y <= ActorCfg.FISH_MAX_SINK + bot.size, "보이는 깊이(%.2fm)까지만 가라앉음" % ActorCfg.FISH_MAX_SINK)
	# 아주 얕은 곳(가장자리 x -17.2, 깊이 0.07m)에서는 바닥 위로 뜨고 등이 물 위로 조금 나옴
	var shallow := Vector2(-17.3, 0.0)
	surf.p = shallow
	surf.place()
	ok(surf.position.y >= surf.land.sample(shallow.x, shallow.y) + surf.size * 0.5 - 0.02, "얕아도 바닥 아래로 안 내려감")
	return true


func test_걸어서_가까이_가면_무리가_함께_튐() -> bool:
	var root := _rig()
	var fish := _fish(root, "pirami", 5)
	for i in 20:
		root.update(DT, NOBODY)
	var heard := []
	var cb := func(sp: String) -> void: heard.append(sp)
	Bus.spooked.connect(cb)
	# 사람이 1m 거리(깃듦의 배율 0.7 을 나누면 1.43m, 달아나는 거리 2.3m 의 0.8배 = 1.84m 보다 가까움)
	var P := _P(fish[0].p.x + 1.0, fish[0].p.y)
	root.update(DT, P)
	eq(fish[0].state, "dart", "우두머리가 튐")
	root.update(DT, NOBODY)
	for k in range(1, 5):
		eq(fish[k].state, "dart", "%d째도 함께 튐" % k)
	eq(heard.size(), 0, "걸어서 다가갔을 때는 놀람 알림이 없음(웹 판은 뛸 때만)")
	var d0 := fish[0].p
	for i in 10:
		root.update(DT, NOBODY)
	ok(fish[0].p.x < d0.x - 0.5, "사람 반대쪽으로 빠르게 달아남 (%.2fm)" % (d0.x - fish[0].p.x))
	for i in 60:
		root.update(DT, NOBODY)
	ok(fish[0].state != "dart", "조용해지면 다시 헤엄침")
	Bus.spooked.disconnect(cb)
	return true


func test_뛰어서_다가오면_놀람_알림이_감() -> bool:
	var root := _rig()
	var fish := _fish(root, "pirami", 3)
	var heard := []
	var cb := func(sp: String) -> void: heard.append(sp)
	Bus.spooked.connect(cb)
	root.update(DT, _P(fish[0].p.x + 5.0, fish[0].p.y, true))  # 5m 밖
	eq(heard.size(), 0, "멀리서는 안 놀람")
	root.update(DT, _P(fish[0].p.x + 2.5, fish[0].p.y, true))  # 뛰어서 1.1 땅 단위(2.97m) 안
	eq(fish[0].state, "dart", "뛰어서 오면 튐")
	eq(heard, ["pirami"], "놀람 알림이 한 번")
	Bus.spooked.disconnect(cb)
	return true


func test_바닥에_사는_물고기는_바닥을_훑음() -> bool:
	var root := _rig()
	var bot := _fish(root, "eoreumchi", 1)[0]
	var pir := _fish(root, "pirami", 1, STREAM + Vector2(0, 6))[0]
	var states := {}
	var pstates := {}
	for t in 3000:
		root.update(DT, NOBODY)
		states[bot.state] = true
		pstates[pir.state] = true
	ok(states.has("feed"), "어름치가 바닥을 훑음")
	ok(not pstates.has("feed"), "표층에 사는 피라미는 안 훑음")
	return true


func test_물고기_몸짓과_걸음_빠르기() -> bool:
	var root := _rig()
	var a := _fish(root, "eoreumchi", 1)[0]
	a.state = "swim"
	a.tgt = a.p + Vector2(0, 3)
	a.t = 100.0
	root.update(DT, NOBODY)
	eq(a.mode, "move", "헤엄칠 때 move")
	near(a.mode_speed, 1.0, 1e-6, "느긋하게 헤엄칠 때 1배")
	root.update(DT, _P(a.p.x + 1.0, a.p.y))
	eq(a.state, "dart", "튐")
	ok(a.mode_speed > 3.0, "튈 때 몸짓이 빨라짐 (%.1f배)" % a.mode_speed)
	return true


func test_수달의_하루_물과_뭍을_오감() -> bool:
	var root := _rig()
	var o := root.spawn_one("otter", "mammal", "amphibian", "0,0", 0, 2)
	o.p = STREAM
	o.home = STREAM + Vector2(1.5, 0)
	o.spot = o.p
	o.tgt = o.p
	var states := {}
	var in_water := false
	var on_land := false
	for t in 12000:
		root.update(DT, NOBODY)
		states[o.state] = true
		if o.land.is_water(o.p.x, o.p.y, 0.03 * U):
			in_water = true
		else:
			on_land = true
	ok(states.has("swim") and states.has("feed"), "물에서 헤엄치고 먹이를 잡음")
	ok(states.has("haul") and (states.has("rest") or states.has("stroll")), "가끔 물가로 올라와 쉼이나 걸음")
	ok(in_water and on_land, "물과 뭍을 다 지남")
	ok(not o.gone, "사람이 없으면 사라지지 않음")
	return true


func test_수달은_놀라면_물로_들어가_잠수하고_조용하면_다시_나옴() -> bool:
	var root := _rig()
	var o := root.spawn_one("otter", "mammal", "amphibian", "0,0", 0, 2)
	o.p = Vector2(-14.0, 0.0)  # 뭍. 물(냇가 가장자리 -17)까지 3m
	o.home = o.p
	o.spot = o.p
	o.tgt = o.p
	o.state = "stroll"
	o.t = 100.0
	var P := _P(-11.5, 0.0)  # 사람이 뭍 쪽 2.5m. 달아나는 거리(2.3m)보다 조금 멀어 먼저 경계
	root.update(DT, P)
	eq(o.state, "alert", "먼저 경계")
	P = _P(-12.5, 0.0)
	root.update(DT, P)
	eq(o.state, "flee", "가까이 오면 물로 달아남")
	var guard := 0
	while not o.gone and guard < 400:
		root.update(DT, P)
		guard += 1
	ok(o.gone and not o.visible, "물에 들어가 잠수해 사라짐")
	ok(o.land.is_water(o.spot.x, o.spot.y, 0.03 * U), "잠수한 자리가 물")
	ok(o.p.x < -14.5, "물 쪽으로 달려갔음 (x %.1f)" % o.p.x)
	var quiet := _P(-5.0, 0.0, false, 5.0)
	var t := 0.0
	while o.gone and t < 40.0:
		root.update(DT, quiet)
		t += DT
	ok(not o.gone and o.visible, "조용하면 다시 나옴 (%.1f초)" % t)
	ok(t >= 7.0 and t <= 15.0, "8~14초쯤 뒤 (%.1f초)" % t)
	ok(o.land.is_water(o.p.x, o.p.y, 0.03 * U), "물에서 나옴")
	return true


func test_수달이_물에서는_등만_물낯_위() -> bool:
	var root := _rig()
	root.meshy_on = false  # 간단한 모형
	var o := root.spawn_one("otter", "mammal", "amphibian", "0,0", 0, 2)
	o.p = STREAM
	o.place()
	ok(absf(o.position.y - (o.land.water_y - o.size * 0.3)) < 0.02, "물에서는 몸이 잠겨 등만 보임")
	o.p = Vector2(-10.0, 0.0)
	o.place()
	ok(absf(o.position.y - o.land.sample(-10.0, 0.0)) < 0.05, "뭍에서는 땅 위")
	return true


## 받은 모형은 몸통이 더 두꺼워(등 높이 0.30m) 더 깊이 가라앉음. 얕은 물에서는 바닥을 디딤
func test_받은_수달도_물에서는_등만_물낯_위() -> bool:
	var root := _rig()
	root.meshy_on = true
	var o := root.spawn_one("otter", "mammal", "amphibian", "0,0", 0, 2)
	ok(not o.rig.is_empty(), "받은 모형")
	o.p = STREAM
	o.place()
	var back := o.position.y + 0.30 - o.land.water_y
	ok(back > 0.05 and back < 0.2, "등이 물낯 위로 조금 나옴(%.2f m)" % back)
	ok(o.position.y > o.land.sample(o.p.x, o.p.y) - 0.02, "바닥에 묻히지 않음")
	o.p = Vector2(-10.0, 0.0)
	o.place()
	ok(absf(o.position.y - o.land.sample(-10.0, 0.0)) < 0.05, "뭍에서는 땅 위")
	return true


func test_불청객_물고기만_크고_물낯에_올라와_물살을_냄() -> bool:
	var root := _rig()
	for sp in ["bass", "bluegill"]:
		var tame := root.spawn_one(sp, "fish", "swim", "0,0", 0, 1)  # 불청객 표시가 없으면 예전 모습
		var it := root.spawn_one(sp, "fish", "swim", "0,0", 1, 1, {"intruder": true})
		ok(tame.show_fish == null and it.show_fish != null, sp + ": 불청객일 때만 모습을 바꿈")
		near(it.model_scale, tame.model_scale * float(ActorCfg.INTRUDER_FISH[sp].grow), 1e-4, sp + ": 조금 큼")
		it.p = STREAM
		tame.p = STREAM
		it.mode = "move"
		it.clock += 1.0
		it.place()
		tame.place()
		var wy := it.land.water_y
		ok(it.position.y + it.size > tame.position.y + tame.size, sp + ": 등이 물낯 쪽으로 더 올라옴")
		ok(it.position.y < wy and it.position.y + it.size > wy, sp + ": 배는 잠기고 등은 물낯에 닿음")
		var wake := it.show_fish.wake
		near(wake.global_position.y, wy, 0.03, sp + ": 물살은 물낯에 있음")
		near(wake.global_basis.y.y, 1.0, 1e-4, sp + ": 물살은 납작함")
		var tail := Vector2(-sin(it.yaw), -cos(it.yaw))
		ok((Vector2(wake.global_position.x, wake.global_position.z) - it.p).dot(tail) > 0.0, sp + ": 물살은 꼬리 쪽으로 김")
		ok(wake.global_basis.z.dot(Vector3(tail.x, 0.0, tail.y)) > 0.99, sp + ": 물살의 뒤가 꼬리 쪽")
		ok(it.show_fish.go > 0.0, sp + ": 헤엄치면 꼬리 물살이 생김")
		ok(it.show_fish.body.render_priority > StreamWater.material(false).render_priority, sp + ": 물보다 나중에 그림")
	for sp in ["eoreumchi", "gamdol", "ssogari", "ayu", "pirami", "galgyeoni", "beodeulchi"]:
		var a := root.spawn_one(sp, "fish", "swim", "0,0", 0, 1)
		a.place()
		ok(a.show_fish == null and a.find_child("Wake", true, false) == null, sp + ": 토종 물고기는 그대로")
	return true


func test_물빛_함수를_꽂으면_물고기_재질에_섞음() -> bool:
	var root := _rig()
	var a := _fish(root, "pirami", 1)[0]
	var calls := []
	a.land.fish_look_fn = func(x: float, z: float, y: float) -> Dictionary:
		calls.append(Vector3(x, y, z))
		return {"tint": Color(0.2, 0.5, 0.6), "amount": 0.5, "visible": true}
	a.place()
	ok(calls.size() == 1, "자리를 놓을 때 물빛을 물음")
	var mats := a._tint_mats
	ok(mats.size() > 0, "재질을 이웃마다 복제함")
	var c: Color = mats[0].albedo_color
	near(c.r, lerpf(1.0, 0.2, 0.5), 1e-3, "빛깔을 섞음(r)")
	a.place()
	eq(calls.size(), 1, "0.4초 안에는 다시 묻지 않음")
	a.clock += 1.0
	a.place()
	eq(calls.size(), 2, "0.4초 뒤에는 다시 물음")
	a.land.fish_look_fn = Callable()
	var b := _fish(root, "pirami", 1, STREAM + Vector2(0, 8))[0]
	b.place()
	eq(b._tint_mats.size(), 0, "물빛 함수가 없으면 섞지 않음")
	return true


## 실제 냇가 땅(StreamZone)에서 규칙(pick_cell)이 앉힌 칸마다 원앙을 세워 몸이 땅에 묻히지 않는지 본다(G12가 찾은 일).
func test_원앙이_실제_냇가_땅에_묻히지_않음() -> bool:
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
	var z: Dictionary = Game.content.zone("stream")
	var Z: Dictionary = Game.state.z.stream
	var sp: Dictionary = Game.content.sp["mandarin"]
	var cells := {}
	for seed_i in 60:
		var c: Variant = Game.sim.pick_cell(z, Z, sp, Rng.new(seed_i * 31 + 7), {})
		if c != null:
			cells[String(c)] = true
	ok(cells.size() > 0, "원앙이 앉는 칸이 있음 (%s)" % [cells.keys()])
	cells["-3,3"] = true  # 판 가장자리 칸도
	var on_water := 0
	for cell in cells:
		for i in 3:
			var a := root.spawn_one("mandarin", "bird", "floater", String(cell), i, 2)
			a.place()
			var ground: float = w.height_at(a.p.x, a.p.y)
			ok(a.position.y >= ground - 0.01, "%s 칸 %d째가 땅 밑에 묻히지 않음 (몸 %.3f, 땅 %.3f)" % [cell, i, a.position.y, ground])
			if root.land.is_water(a.p.x, a.p.y):
				on_water += 1
	ok(on_water > 0, "물이 가까운 칸에서는 물 위에 뜸 (%d마리)" % on_water)
	for i in 600:  # 10초 지내도 묻히지 않음
		root.update(0.1, {"on": false})
	for a in root.list:
		ok(a.position.y >= w.height_at(a.p.x, a.p.y) - 0.01, "지내는 동안에도 묻히지 않음 (%s)" % a.name)
	return true


## 들녘 청둥오리도 같은 시험: 습지 칸에서 물 높이와 땅이 같아도 땅 밑으로 안 감
func test_청둥오리가_들녘_땅에_묻히지_않음() -> bool:
	Game.new_game("", "")
	var w = (load("res://world/world.tscn") as PackedScene).instantiate()
	w.follow_clock = false
	add_node(w)
	await frames(1)
	var root := ActorsRoot.new()
	root.anim_enabled = false
	root.throttle = false
	root.land = ActorLand.new(w)
	root.zone_id = "field"
	add_node(root)
	var z: Dictionary = Game.content.zone("field")
	var Z: Dictionary = Game.state.z.field
	var cells := {}
	for sp_id in ["mallard", "swan"]:
		for seed_i in 60:
			var c: Variant = Game.sim.pick_cell(z, Z, Game.content.sp[sp_id], Rng.new(seed_i * 17 + 3), {})
			if c != null:
				cells[String(c)] = true
	for cell in cells:
		var a := root.spawn_one("mallard", "bird", "floater", String(cell), 0, 2)
		a.place()
		ok(a.position.y >= w.height_at(a.p.x, a.p.y) - 0.01, "청둥오리가 %s 칸에서 땅 밑에 묻히지 않음" % cell)
	return true


## 물가(x -17)에 나무 밑동이 줄지어 있고 z 0 보다 아래쪽은 1m 둑이 솟은 냇가
class BankWorld:
	extends ActorsFakeWorld
	var trunks: Array[Vector3] = []

	func _init() -> void:
		for k in 7:
			trunks.append(Vector3(-15.8, -3.0 + k, 0.25))

	func solids_near(_x: float, _z: float) -> Array[Vector3]:
		return trunks

	func height_at(x: float, z: float) -> float:
		if z < -0.2 and x > STREAM_X.y and x < -10.0:
			return 0.9 * smoothstep(-17.0, -16.4, x)
		if x >= STREAM_X.y and x < -16.5:
			return lerpf(-0.2, 0.0, (x + 17.0) / 0.5)
		return super(x, z)


func test_수달은_나무_밑동과_가파른_둑을_피해_오름() -> bool:
	var root := _rig()
	root.land = ActorLand.new(BankWorld.new())
	var o := root.spawn_one("otter", "mammal", "amphibian", "0,0", 0, 2)
	o.p = Vector2(-17.6, 0.5)
	o.home = Vector2(-16.6, 0.5)
	o.tgt = o.p
	var land := o.land
	var nearest := INF
	var rests := 0
	var bad_rest := 0
	var steep_rest := 0
	var was := ""
	for t in 20000:
		root.update(DT, NOBODY)
		nearest = minf(nearest, land.trunk_gap(o.p))
		if o.state == "rest" and was != "rest":
			rests += 1
			bad_rest += int(land.trunk_gap(o.p) < 0.45)
			steep_rest += int(o.p.y < -0.5)
		was = o.state
	ok(rests > 10, "뭍에 올라 쉼 (%d번)" % rests)
	ok(nearest > GaitAmphibian.CLEAR - 0.05, "나무 밑동에 몸이 안 겹침 (가장 가까움 %.2fm)" % nearest)
	eq(bad_rest, 0, "밑동에 붙어 쉬지 않음")
	ok(steep_rest * 5 < rests, "가파른 둑 위에서는 거의 쉬지 않음 (%d / %d)" % [steep_rest, rests])
	return true


func test_받은_수달은_둑에서_몸을_땅에_맞춰_기울임() -> bool:
	var root := _rig()
	root.meshy_on = true
	root.land = ActorLand.new(BankWorld.new())
	var o := root.spawn_one("otter", "mammal", "amphibian", "0,0", 0, 2)
	o.yaw = PI / 2  # 물에서 뭍(+x)을 봄
	var prev := NAN
	var jump := 0.0
	for k in 200:
		o.p = Vector2(-18.5 + k * 0.02, 2.0)
		o.place()
		if not is_nan(prev):
			jump = maxf(jump, absf(o.position.y - prev))
		prev = o.position.y
	ok(jump < 0.03, "물에서 뭍으로 높이가 이어짐 (한 걸음 2cm 에 가장 큰 옮김 %.3fm)" % jump)
	near(o.rotation.x, 0.0, 0.01, "평평한 뭍에서는 안 기움")
	o.p = Vector2(-16.7, -2.0)
	o.place()
	ok(o.rotation.x < -0.4, "둑을 오를 때 머리를 듦 (%.2f)" % o.rotation.x)
	return true
