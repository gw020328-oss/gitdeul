extends TestCase
## 숲 이웃의 움직임(G6): 가지에 앉는 올빼미와 하늘다람쥐, 땅의 짐승의 버릇(노루 얼어붙기, 다람쥐 달리다 멈추기, 멧토끼 지그재그).
## 대역 땅(나무 위 앉는 자리 네 곳)에서 화면 없이 돎.

const U := 2.7
const DT := 0.1
const NOBODY := {"on": false}


func _rig() -> ActorsRoot:
	Game.new_game("", "")
	var root := ActorsRoot.new()
	root.anim_enabled = false
	root.throttle = false
	root.land = ActorLand.new(ActorsFakeWorld.new())
	add_node(root)
	return root


func _P(x: float, z: float, still: float = 0.0, fast: bool = false) -> Dictionary:
	return {"on": true, "x": x, "z": z, "still": still, "fast": fast, "hide": false, "k": 1.0}


func _bird(root: ActorsRoot, sp: String, stage: int) -> Actor:
	var a := root.spawn_one(sp, "bird" if sp != "flyingsquirrel" else "mammal", ActorCfg.move_of(sp, "bird"), "0,0", 0, stage)
	return a


func test_움직임_표와_버릇() -> bool:
	eq(ActorCfg.move_of("scopsowl", "bird"), "perch", "소쩍새는 가지에 앉음(웹 판 그대로)")
	eq(ActorCfg.move_of("hawkowl", "bird"), "perch", "솔부엉이")
	eq(ActorCfg.move_of("flyingsquirrel", "mammal"), "glider", "하늘다람쥐는 활공")
	for sp in ["badger", "roedeer", "chipmunk", "redsquirrel", "hare", "goral"]:
		eq(ActorCfg.move_of(sp, "mammal"), "ground", sp + " 는 땅의 짐승")
		ok(ActorCfg.TRAITS.has(sp), sp + " 의 버릇")
	return true


func test_올빼미는_나무_위에_앉아_고개를_돌리고_쉼() -> bool:
	var root := _rig()
	var o := _bird(root, "scopsowl", 2)
	ok(not is_nan(o.perch_y) and o.perch_y >= 5.0, "나무 위(가지 높이 %.1fm)에 앉음" % o.perch_y)
	ok(o.perches.size() >= 3, "옮겨 앉을 나무가 있음")
	var states := {}
	var modes := {}
	for t in 6000:
		root.update(DT, NOBODY)
		states[o.state] = true
		modes[o.mode] = true
	ok(states.has("idle") and states.has("look") and states.has("rest"), "앉아서 고개를 돌리고 쉼")
	ok(modes.has("idle") and modes.has("alert") and modes.has("rest"), "몸짓 idle, alert, rest")
	ok(not states.has("hop"), "머묾에서는 다른 나무로 안 옮김")
	return true


func test_깃듦의_올빼미는_가끔_다른_나무로_날아_옮김() -> bool:
	var root := _rig()
	var o := _bird(root, "scopsowl", 3)
	var start := o.p
	var hops := 0
	var was := false
	var fly_mode := false
	for t in 12000:
		root.update(DT, NOBODY)
		if o.state == "hop":
			if not was:
				hops += 1
			was = true
			fly_mode = fly_mode or o.mode == "fly"
		else:
			was = false
	ok(hops >= 2, "20분 동안 여러 번 옮김 (%d번)" % hops)
	ok(fly_mode, "옮길 때 날갯짓")
	var on_perch := false
	for p: Vector3 in o.perches:
		if Vector2(p.x, p.z).distance_to(o.p) < 0.01:
			on_perch = true
	ok(on_perch, "늘 어느 나무 위에 내려앉음")
	ok(o.p != start or hops > 0, "자리가 바뀜")
	return true


func test_올빼미는_가까이_가면_바라보고_더_가면_날아가고_조용하면_돌아옴() -> bool:
	var root := _rig()
	var o := _bird(root, "scopsowl", 2)
	var at := o.p
	o.state = "idle"
	o.t = 100.0
	root.update(DT, _P(at.x + 2.2, at.y))  # 알아채는 거리 1.35*0.7*2.7=2.55m 안
	eq(o.state, "alert", "고개를 돌려 바라봄")
	eq(o.mode, "alert", "alert 몸짓")
	root.update(DT, _P(at.x + 1.2, at.y))  # 달아나는 거리 0.85*0.8*2.7=1.84m 안
	eq(o.state, "fly", "더 가까이 가면 날아감")
	for i in 150:
		root.update(DT, _P(at.x + 20.0, at.y, 5.0))
	ok(o.gone, "날아가 사라짐")
	var t := 0.0
	while o.gone and t < 40.0:
		root.update(DT, _P(at.x + 20.0, at.y, 5.0))
		t += DT
	ok(not o.gone, "조용하면 돌아옴")
	return true


func test_하늘다람쥐는_사람에게서_가장_먼_나무로_미끄러짐() -> bool:
	var root := _rig()
	var s := _bird(root, "flyingsquirrel", 2)
	ok(not s.flies(), "하늘다람쥐는 날개가 아니라 활공(fly 몸짓이 없음)")
	var perches: Array = s.perches
	var me := s.p + Vector2(1.0, 0.0)
	root.update(DT, _P(me.x, me.y))
	eq(s.state, "hop", "놀라면 옮김")
	eq(s.mode, "glide", "활공은 glide 몸짓(없는 모형은 move 로 대신함)")
	var far := Vector3.INF
	var bd := -1.0
	for p: Vector3 in perches:
		if Vector2(p.x, p.z).distance_to(s.p) > 1.0 and Vector2(p.x, p.z).distance_to(me) > bd:
			bd = Vector2(p.x, p.z).distance_to(me)
			far = p
	near(s.hop.x1, far.x, 1e-6, "가장 먼 나무로 (x)")
	var pitched := false
	for i in 60:
		root.update(DT, NOBODY)
		pitched = pitched or s.pitch < -0.05
	ok(pitched, "활공하며 몸이 기움")
	ok(s.state != "hop", "내려앉음")
	return true


func test_하늘다람쥐는_줄기에_매달리고_옮길_때만_활공함() -> bool:
	var root := _rig()
	var up := Basis(Vector3(0, 0, 1).cross(Vector3.UP), Vector3(0, 0, 1), Vector3.UP)
	var spots := [Transform3D(up, Vector3(3, 2, 3)), Transform3D(up.rotated(Vector3.UP, 1.0), Vector3(-6, 1.5, 2))]
	(root.land.world.scatter as ActorsFakeWorld.FakeScatter).clings = {"0,0": spots}
	var s := _bird(root, "flyingsquirrel", 2)
	ok(s.cling >= 0, "줄기에 매달림")
	var from: int = s.cling
	root.update(DT, NOBODY)
	ok(s.mode == "cling", "쥐는 몸짓(%s)" % s.mode)
	near(s.basis.z.y, 1.0, 1e-4, "머리가 위로")
	near(s.basis.y.dot((spots[from] as Transform3D).basis.y), 1.0, 1e-4, "배가 줄기 쪽")
	var me := s.p + Vector2(1.0, 0.0)
	root.update(DT, _P(me.x, me.y))
	eq(s.state, "hop", "놀라면 옮김")
	var lain := 1.0
	var jump := 0.0
	var was := s.position
	for i in 100:
		root.update(DT, NOBODY)
		if s.state == "hop":
			lain = minf(lain, absf(s.basis.z.y))
		jump = maxf(jump, s.position.distance_to(was))
		was = s.position
	ok(lain < 0.35, "가운데에서는 몸을 눕혀 활공 (%.2f)" % lain)
	ok(jump < 1.0, "자리가 튀지 않음 (%.2fm)" % jump)
	eq(s.cling, 1 - from, "다른 줄기에 매달림")
	near(s.basis.z.y, 1.0, 1e-4, "다시 머리가 위로")
	var o := _bird(root, "scopsowl", 2)
	eq(o.cling, -1, "올빼미는 가지에 앉은 그대로")
	ok(o.perches.size() == 4, "올빼미의 자리는 그대로")
	return true


func test_매달릴_자리가_하나뿐인_칸이면_이웃_칸으로도_활공함() -> bool:
	var root := _rig()
	var up := Basis(Vector3(0, 0, 1).cross(Vector3.UP), Vector3(0, 0, 1), Vector3.UP)
	var next: String = WorldHex.neighbors("0,0")[2]
	(root.land.world.scatter as ActorsFakeWorld.FakeScatter).clings = {
		"0,0": [Transform3D(up, Vector3(3, 2, 3))], next: [Transform3D(up, Vector3(-6, 1.5, 2)), Transform3D(up, Vector3(-5, 1.5, 4))]}
	var s := _bird(root, "flyingsquirrel", 2)
	eq(s.clings.size(), 3, "이웃 칸의 자리까지")
	eq(s.cling, 0, "처음에는 제 칸의 줄기에")
	eq((root.land.clings("0,0") as Array).size(), 1, "땅의 표는 그대로")
	root.update(DT, _P(s.p.x + 1.0, s.p.y))
	eq(s.state, "hop", "놀라면 옮김")
	return true


func test_노루는_얼어붙었다가_달아남() -> bool:
	var root := _rig()
	var r := root.spawn_one("roedeer", "mammal", "ground", "0,0", 0, 2)
	r.p = Vector2(0, 0)
	r.state = "feed"
	r.t = 100.0
	var p := _P(2.0, 0.0)  # 달아나는 거리 2.3m 안
	root.update(DT, p)
	eq(r.state, "alert", "먼저 얼어붙어 바라봄")
	var t := 0.0
	while r.state == "alert" and t < 5.0:
		root.update(DT, p)
		t += DT
	ok(t >= 1.8 and t <= 2.3, "2초쯤 얼어붙음 (%.1f초)" % t)
	eq(r.state, "away", "그 뒤 달아남")
	var x0 := r.p.x
	for i in 10:
		root.update(DT, _P(r.p.x + 2.0, 0.0))  # 사람이 따라붙음
	ok(x0 - r.p.x > 3.5, "빠르게 달아남 (1초에 %.1fm)" % (x0 - r.p.x))
	return true


func test_다람쥐는_달리다_멈추기를_되풀이() -> bool:
	var root := _rig()
	var c := root.spawn_one("chipmunk", "mammal", "ground", "0,0", 0, 2)
	c.p = Vector2(0, 0)
	c.home = c.p
	c.state = "stroll"
	c.tgt = Vector2(15, 0)
	c.t = 100.0
	var run := 0
	var stand := 0
	var last := c.p
	for t in 100:
		root.update(DT, NOBODY)
		if c.p.distance_to(last) > 1e-4:
			run += 1
		else:
			stand += 1
		last = c.p
		c.t = 100.0
		c.state = "stroll"
	ok(run > 20 and stand > 30, "달리는 장면 %d, 멈춘 장면 %d" % [run, stand])
	var b := root.spawn_one("badger", "mammal", "ground", "0,0", 0, 2)
	b.p = Vector2(0, 5)
	b.home = b.p
	b.state = "stroll"
	b.tgt = Vector2(15, 5)
	b.t = 100.0
	var x0 := b.p.x
	for t in 50:
		root.update(DT, NOBODY)
		b.t = 100.0
		b.state = "stroll"
	var v := (b.p.x - x0) / 5.0
	near(v, 0.13 * U * 0.7, 0.05, "오소리는 느리게 걸음 (%.2f m/s)" % v)
	return true


func test_멧토끼는_지그재그로_달아남() -> bool:
	var root := _rig()
	var h := root.spawn_one("hare", "mammal", "ground", "0,0", 0, 2)
	h.p = Vector2(0, 0)
	h.state = "feed"
	h.t = 100.0
	h.fear = 10.0  # 얼어붙는 시간을 넘김
	var zs := []
	for t in 40:
		root.update(DT, _P(h.p.x + 1.5, h.p.y))
		zs.append(h.p.y)
	var lo: float = zs.min()
	var hi: float = zs.max()
	ok(hi - lo > 0.3, "옆으로 지그재그 (폭 %.2fm)" % (hi - lo))
	ok(h.p.x < -2.0, "사람 반대쪽으로 달아남 (x %.1f)" % h.p.x)
	return true
