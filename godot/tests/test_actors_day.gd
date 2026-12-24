extends TestCase
## 이웃이 하루를 지내는 것(G6): 걷는 새, 떠 있는 새, 떠서 사냥하는 새, 기러기가 오고, 먹고, 쉬고, 떠남. 사람이 없을 때(걷는 화면이 아닐 때)의 움직임.
## 대역 땅에서 화면 없이 돎. 난수는 이웃마다 씨를 고정해서 시험이 늘 같은 길로 감.

const U := 2.7
const DT := 0.1
const POND := Vector2(12.0, 0.0)
const NOBODY := {"on": false}


func _rig() -> ActorsRoot:
	Game.new_game("", "")
	var root := ActorsRoot.new()
	root.anim_enabled = false
	root.throttle = false
	root.land = ActorLand.new(ActorsFakeWorld.new())
	add_node(root)
	return root


func _put(root: ActorsRoot, sp: String, kind: String, mv: String, stage: int, at: Vector2, i: int = 1) -> Actor:
	var a := root.spawn_one(sp, kind, mv, "0,0", i, stage)
	a.p = at
	a.home = at
	a.spot = at
	a.tgt = at
	return a


## 초 만큼 돌리며 지나간 상태와 몸짓을 모음
func _run(root: ActorsRoot, a: Actor, sec: float, P: Dictionary = NOBODY) -> Dictionary:
	var seen := {"states": {}, "modes": {}, "dist_max": 0.0, "alt_max": 0.0, "alt_min": 1e9}
	for i in int(sec / DT):
		root.update(DT, P)
		seen.states[a.state] = true
		seen.modes[a.mode] = true
		seen.dist_max = maxf(seen.dist_max, a.p.distance_to(a.home))
		seen.alt_max = maxf(seen.alt_max, a.alt)
		seen.alt_min = minf(seen.alt_min, a.alt)
	return seen


func test_두루미의_하루_먹고_살피고_걷고_춤춤() -> bool:
	var root := _rig()
	var a := _put(root, "crane", "bird", "walker", 3, Vector2(0, 0))
	var seen := _run(root, a, 600.0)  # 10분
	for st in ["feed", "stroll", "dance"]:
		ok(seen.states.has(st), "깃듦 두루미가 %s 를 함" % st)
	ok(seen.states.has("scan") or seen.states.has("look"), "고개를 들고 살핌")
	for m in ["feed", "move", "alert", "idle"]:
		ok(seen.modes.has(m), "몸짓 %s 를 부름" % m)
	ok(not seen.states.has("alert") and not seen.states.has("away"), "사람이 없으면 경계하지 않음")
	ok(seen.dist_max > 0.3, "자리를 옮겨 다님 (%.2fm)" % seen.dist_max)
	ok(seen.dist_max <= 0.7 * U + 0.4, "오는 칸 가까이에서 지냄 (%.2fm)" % seen.dist_max)
	ok(a.alt >= 0.0 and a.alt < 0.2, "춤을 춰도 땅에서 조금만 뜸")
	return true


func test_들름의_두루미는_춤추지_않고_자주_살핌() -> bool:
	var root := _rig()
	var a1 := _put(root, "crane", "bird", "walker", 1, Vector2(0, 0), 0)
	var a3 := _put(root, "crane", "bird", "walker", 3, Vector2(-6, 6), 2)
	var scans := {a1: 0, a3: 0}
	var was := {a1: "", a3: ""}
	var dance := false
	for i in 6000:
		root.update(DT, NOBODY)
		for a in [a1, a3]:
			if a.state == "scan" and was[a] != "scan":
				scans[a] += 1
			was[a] = a.state
		if a1.state == "dance":
			dance = true
	ok(not dance, "들름은 춤추지 않음(깃듦부터)")
	ok(scans[a1] > scans[a3], "들름이 깃듦보다 고개를 더 자주 듦 (%d 대 %d)" % [scans[a1], scans[a3]])
	return true


func test_황새는_머묾부터_걸으며_사냥함() -> bool:
	var root := _rig()
	var s1 := _put(root, "stork", "bird", "walker", 1, Vector2(0, 0), 0)
	var s2 := _put(root, "stork", "bird", "walker", 2, Vector2(-6, 6), 0)
	var st1 := _run(root, s1, 300.0)
	ok(not st1.states.has("stroll"), "들름의 황새는 걷지 않음")
	var st2 := {}
	for i in 3000:
		root.update(DT, NOBODY)
		st2[s2.state] = true
	ok(st2.has("stroll"), "머묾의 황새는 걸으며 사냥함")
	return true


func test_큰고니의_하루_떠서_먹고_살피고_자리를_옮김() -> bool:
	var root := _rig()
	var sw := _put(root, "swan", "bird", "floater", 2, POND)
	var seen := _run(root, sw, 600.0)
	ok(seen.states.has("dip"), "머묾의 큰고니는 고개를 물에 묻고 먹음")
	ok(seen.states.has("float"), "떠 있음")
	ok(seen.modes.has("feed") and seen.modes.has("idle"), "먹기와 서기 몸짓")
	ok(sw.land.is_water(sw.p.x, sw.p.y), "늘 물 위에 있음")
	ok(seen.dist_max > 0.1, "물 위에서 조금씩 옮겨 다님")
	var s1 := _put(root, "swan", "bird", "floater", 1, POND + Vector2(1, 1), 0)
	var seen1 := _run(root, s1, 300.0)
	ok(not seen1.states.has("dip"), "들름의 큰고니는 아직 고개를 묻지 않음")
	return true


func test_청둥오리는_깃듦에서_물에서_쉼() -> bool:
	var root := _rig()
	var m3 := _put(root, "mallard", "bird", "floater", 3, POND)
	var seen := _run(root, m3, 900.0)
	ok(seen.states.has("rest"), "깃듦의 청둥오리는 물에서 쉼")
	ok(seen.modes.has("rest"), "쉬는 몸짓")
	var m2 := _put(root, "mallard", "bird", "floater", 2, POND, 0)
	var seen2 := _run(root, m2, 600.0)
	ok(not seen2.states.has("rest"), "머묾에서는 아직 쉬지 않음")
	return true


func test_황조롱이는_떠서_살피고_깃듦에서_내리꽂음() -> bool:
	var root := _rig()
	var k1 := _put(root, "kestrel", "bird", "hover", 1, Vector2(0, 0), 0)
	var s1 := _run(root, k1, 60.0)
	ok(s1.alt_max < 0.05, "들름은 앉아 있음")
	ok(s1.modes.has("idle") and not s1.modes.has("fly"), "앉아서 서기 몸짓")
	var k2 := _put(root, "kestrel", "bird", "hover", 2, Vector2(0, 6), 0)
	var s2 := _run(root, k2, 60.0)
	ok(s2.alt_min > 1.1 * U - 0.2 and s2.alt_max < 1.1 * U + 0.2, "머묾은 3m 높이에 떠 있음 (%.2f~%.2f)" % [s2.alt_min, s2.alt_max])
	ok(s2.modes.has("fly"), "떠 있을 때 날갯짓")
	var k3 := _put(root, "kestrel", "bird", "hover", 3, Vector2(0, -6), 0)
	var s3 := _run(root, k3, 60.0)
	ok(s3.alt_min < 1.1 * U * 0.4, "깃듦은 내리꽂음 (가장 낮은 %.2fm)" % s3.alt_min)
	ok(s3.alt_max > 1.1 * U - 0.2, "내리꽂기 전에는 높이 떠 있음")
	return true


func test_기러기는_먹고_걷고_머묾부터_쉼() -> bool:
	var root := _rig()
	var g1 := _put(root, "beangoose", "bird", "ground", 1, Vector2(-6, 0), 0)
	var s1 := _run(root, g1, 300.0)
	ok(s1.states.has("feed") and s1.states.has("stroll"), "들름의 기러기는 먹고 걸음")
	ok(not s1.states.has("rest"), "들름은 쉬지 않음")
	var g3 := _put(root, "beangoose", "bird", "ground", 3, Vector2(-6, 6), 0)
	var s3 := _run(root, g3, 600.0)
	ok(s3.states.has("rest"), "깃듦의 기러기는 쉼")
	ok(s3.modes.has("rest") and s3.modes.has("feed") and s3.modes.has("move"), "쉬기, 먹기, 걷기 몸짓")
	return true


func test_오고_떠남_내려앉고_날아서_사라짐() -> bool:
	var root := _rig()
	var g := _put(root, "wfgoose", "bird", "ground", 2, Vector2(-6, 0), 0)
	var home := g.p
	# 오기: 멀리서 날아와 내려앉음
	ActorMove.start_land(g)
	eq(g.state, "land", "내려앉기 시작")
	ok(not g.visible or g.land_info.t < 0.0, "처음에는 안 보임(날아오는 중)")
	ok(g.p.distance_to(home) > 3.0 * U - 0.01, "멀리서 시작")
	var was_fly := false
	var guard := 0
	while g.state == "land" and guard < 200:
		root.update(DT, NOBODY)
		if g.state == "land" and g.mode == "fly":
			was_fly = true
		guard += 1
	ok(was_fly, "내려앉는 동안 날갯짓")
	eq(g.state, "idle", "내려앉고 나면 서 있음")
	ok(guard * DT > 3.0 and guard * DT < 5.0, "내려앉는 데 3~5초 (%.1f초)" % (guard * DT))
	near(g.alt, 0.0, 1e-9, "땅에 닿음")
	ok(g.p.distance_to(home) < 0.01, "제자리에 내려앉음")
	ok(g.visible, "보임")
	# 떠남: 날아서 사라지고, 나올 때가 지난 새는 돌아오지 않음
	ActorMove.start_fly(g, Vector2(1, 0), true)
	eq(g.state, "fly", "날아오름")
	for i in 100:
		root.update(DT, NOBODY)
	ok(g.alt > 2.0, "하늘로 오름 (%.1fm)" % g.alt)
	for i in 100:
		root.update(DT, NOBODY)
	ok(g.gone and not g.visible, "날아서 떠남")
	ok(not g.returns, "떠나는 새는 돌아오지 않음")
	for i in 400:
		root.update(DT, NOBODY)
	ok(g.gone, "40초가 지나도 안 돌아옴")
	return true


func test_놀라서_날아간_새는_조용해지면_돌아옴() -> bool:
	var root := _rig()
	var g := _put(root, "wfgoose", "bird", "ground", 2, Vector2(-6, 0), 0)
	var P := {"on": true, "x": -5.0, "z": 0.0, "still": 0.0, "fast": false, "hide": false, "k": 1.0}
	root.update(DT, P)
	eq(g.state, "fly", "가까이 가면 날아오름")
	var quiet := {"on": true, "x": 8.0, "z": 0.0, "still": 5.0, "fast": false, "hide": false, "k": 1.0}
	var guard := 0
	while not g.gone and guard < 400:
		root.update(DT, quiet)
		guard += 1
	ok(g.gone, "날아가 버림")
	ok(g.returns, "놀라서 간 새는 돌아올 수 있음")
	var t := 0.0
	while g.gone and t < 30.0:
		root.update(DT, quiet)
		t += DT
	ok(not g.gone, "조용하면 돌아옴")
	ok(t >= 13.0 and t <= 15.0, "날아가 사라진 지 14초쯤 뒤에 돌아옴 (%.1f초)" % t)
	for i in 80:
		root.update(DT, NOBODY)
	ok(g.state != "land" and not g.gone, "내려앉은 뒤에는 다시 지냄")
	ok(g.p.distance_to(g.spot) < 2.0, "제자리 둘레에서 지냄")
	# 사람이 가까이 서 있으면(움직이는 채로) 돌아오지 않음
	var h := _put(root, "wfgoose", "bird", "ground", 2, Vector2(-10, 5), 0)
	root.update(DT, {"on": true, "x": -9.0, "z": 5.0, "still": 0.0, "fast": false, "hide": false, "k": 1.0})
	for i in 200:
		root.update(DT, {"on": true, "x": -9.0, "z": 5.0, "still": 0.0, "fast": false, "hide": false, "k": 1.0})
	ok(h.gone, "곁에서 계속 움직이면 돌아오지 않음")
	return true


func test_그림에서_만든_새는_날아가면_돌아오지_않음() -> bool:
	var root := _rig()
	var a := _put(root, "crane", "bird", "walker", 2, Vector2(2, 0))
	ok(a.meshy, "처음에는 그림에서 만든 모형")
	root.update(DT, {"on": true, "x": 4.0, "z": 0.0, "still": 0.0, "fast": true, "hide": false, "k": 1.0})
	eq(a.state, "fly", "뛰어오면 날아오름")
	ok(a.meshy and not a.swapped, "받은 몸 그대로 날음")
	for i in 200:
		root.update(DT, NOBODY)
	ok(a.gone and not a.returns, "날아간 새는 다음 아침까지 돌아오지 않음(웹 판과 같음)")
	return true
