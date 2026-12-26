class_name ActorsRoot
extends Node3D
## 판 위의 이웃을 세우고 움직이는 뿌리(웹 판 actors.js 의 A). main.tscn 에 World 와 Modes 사이에 놓음(바라는 줄은 actors/README.md).
##
## 누가 와 있는지는 규칙(Game.sim, Game.state)이 정함. 여기는 그 이웃을 판 위에 세우고(sync) 날마다 움직임(update).
## 다시 세우는 때: Bus.actors(와 있는 이웃이 바뀜), Bus.phase 와 Bus.morning(새로 온 새는 날아와 내려앉고 나올 때가 지난 새는 날아서 떠남),
## Bus.zone 과 Bus.built(구역이 바뀜).
## 사람(걷는 화면의 observer())을 알아채는 것은 이웃 하나하나의 몫(gait_*.gd).
## 폰이 목표라 가볍게: 멀거나 화면 밖인 이웃은 덜 자주 셈하고 몸짓도 멈춤(_process).

## 걷는 새가 경계를 시작함. 소리(audio/)가 받아 두루미 울음을 그 자리에서 틀음
signal alerted(sp_id: String, pos: Vector3)

const U := ActorCfg.U
## 가까운 이웃은 매 장면, 먼 이웃은 몇 장면에 한 번 셈함(거리 m)
const NEAR_M := 18.0
const FAR_M := 45.0
const PLAYER_NEAR_M := 16.0

var cfg: ActorCfg
var land: ActorLand
var list: Array[Actor] = []
var zone_id := ""
## 걷는 화면이 아닌 구역(board)에서는 이웃을 더 크게 보임
var board_zone := false
## 그림에서 만든 무거운 모형(두루미, 황새, 큰고니)을 쓸지. phone_low 단계는 간단한 모형만
var meshy_on := true
var anim_enabled := true
## 거짓이면 모든 이웃을 매 장면 셈함(시험)
var throttle := true
## 위에서 볼 때(가꾸는 화면) 걷는 화면이 있는 구역의 이웃을 보일지. 웹 판은 숨김
var show_in_tend := false
## 사람의 상태를 돌려주는 함수. 비면 그룹 "walk_mode" 의 observer() 를 씀
var observer_fn := Callable()

var _frame := 0
var _hide_in := -1.0
var _walk: Node = null


func _ready() -> void:
	add_to_group("actors_root")
	cfg = ActorCfg.current()
	meshy_on = Game.quality_tier() != Quality.PHONE_LOW
	if land == null:
		var w := _find_world()
		if w != null:
			land = ActorLand.new(w)
	Bus.actors.connect(_on_actors)
	Bus.phase.connect(_on_phase)
	Bus.morning.connect(_on_morning)
	Bus.zone.connect(_on_zone)
	Bus.built.connect(_on_zone)
	Bus.mode.connect(_on_mode)
	_apply_visibility(Game.mode, true)
	if Num.truthy(Game.state.get("started")):
		sync()


## 땅(World)을 찾음: main.tscn 의 /root/Main/World, 그룹 world_root, 위쪽 이웃 노드 World 차례
func _find_world() -> Node:
	var w := get_node_or_null("/root/Main/World")
	if w == null:
		for n in get_tree().get_nodes_in_group("world_root"):
			w = n
	var p := get_parent()
	while w == null and p != null:
		w = p.get_node_or_null("World")
		p = p.get_parent()
	return w


## 땅을 묻는 곳을 바꿈(시험이 대역을 줄 때)
func bind(world: Object) -> void:
	land = ActorLand.new(world)


# ---------------------------------------------------------------- 세우기

func clear(keep: Array = []) -> void:
	for a in list.duplicate():
		if keep.has(a):
			continue
		list.erase(a)
		if a.is_inside_tree():
			a.queue_free()
		else:
			a.free()


## 오늘 와 있고 지금 볼 수 있는 이웃을 세움. reason 이 "arrive" 면(아침, 때가 바뀔 때) 새로 온 새는 날아와 내려앉고,
## 나올 때가 지난 새는 날아서 떠남
func sync(reason: String = "") -> void:
	if land == null or Game.sim == null or not Num.truthy(Game.state.get("started")):
		return
	if cfg == null:
		cfg = ActorCfg.current()
	var zid := String(Game.state.zone)
	var zc: Dictionary = Game.content.zone(zid)
	var Z: Dictionary = Game.state.z[zid]
	zone_id = zid
	board_zone = not Num.truthy(zc.get("hasWalk"))
	var arrive := reason == "arrive" and not board_zone
	var prev := {}
	for a in list:
		if not a.gone and a.zone == zid:
			prev[a.sp] = true
	var leaving: Array = []
	if arrive:
		for a in list:
			if not a.gone and a.zone == zid and a.state != "fly" and a.flies() and not a.intruder and not Game.sim.visible(zid, a.sp):
				leaving.append(a)
	clear(leaving)
	var rng := RandomNumberGenerator.new()
	rng.seed = Num.hash_str(zid) + int(Game.state.day)
	for a: Actor in leaving:
		var ang := atan2(a.p.y, a.p.x) + (rng.randf() - 0.5) * 1.2
		ActorMove.start_fly(a, Vector2(cos(ang), sin(ang)), true)
	for sp_id in Z.here:
		if not Game.sim.visible(zid, sp_id):
			continue
		var sp: Dictionary = Game.content.sp[sp_id]
		var hh: Dictionary = Z.here[sp_id]
		var stage := maxi(1, Game.sim.stage(sp_id))
		var mv := ActorCfg.move_of(sp_id, String(sp.kind))
		var n := ActorCfg.count_of(sp_id, String(sp.kind), stage)
		for i in n:
			var a := spawn_one(sp_id, String(sp.kind), mv, String(hh.cell), i, stage)
			if arrive and not prev.has(sp_id) and not a.meshy and a.flies() and mv in ["ground", "floater", "walker"]:
				ActorMove.start_land(a)
	# 불청객과 손님
	var intr: Variant = Z.get("intruder")
	if intr is Dictionary and Game.content.intruder.has(String(intr.id)):
		var it: Dictionary = Game.content.intruder[String(intr.id)]
		var cells: Array = Z.tiles.keys()
		var r := Rng.new(Num.hash_str(String(it.id)) + int(Game.state.day))
		var want: Array = {"fish": ["pool", "weir", "riffle"], "mammal": ["clearing"], "plant": ["mud", "mixed"]}.get(String(it.kind), [])
		var cell := ""
		for w in want:
			var cs := cells.filter(func(k: String) -> bool: return String(Z.tiles[k]) == w)
			if not cs.is_empty():
				cell = cs[int(r.next() * cs.size())]
				break
		if cell == "" and not cells.is_empty():
			cell = cells[int(r.next() * cells.size())]
		if cell != "":
			for i in (5 if it.kind == "plant" else 2):
				spawn_one(String(it.id), String(it.kind), String(ActorCfg.KIND_MOVE.get(it.kind, "ground")), cell, i, 1, {"intruder": true})
	var guest: Variant = Z.get("guest")
	if guest is Dictionary and String(guest.get("state", "")) != "sent":
		var hk := ""
		for k in Z.tiles:
			if String(Z.tiles[k]) == "house":
				hk = k
				break
		if hk == "":
			hk = WorldHex.key(int(Z.rings), -int(Z.rings))
		var nb: Array = []
		for k in WorldHex.neighbors(hk):
			if Z.tiles.has(k) and String(Z.tiles[k]) != "water":
				nb.append(k)
		if not nb.is_empty():
			for i in 2:
				spawn_one("visitors", "person", "stand", String(nb[0]), i, 1, {"guest": true})
	_apply_visibility(Game.mode, true)
	Bus.actors_ready.emit()


## 이웃 한 마리를 세움. extra 의 intruder, guest 는 그대로 이웃에 넣음
func spawn_one(sp_id: String, kind: String, mv: String, cell: String, i: int, stage: int, extra: Dictionary = {}) -> Actor:
	var day := int(Game.state.get("day", 0)) if Game.state != null else 0
	var r := Rng.new(Num.hash_str(sp_id + cell) + i * 7 + day)
	var a := Actor.new()
	a.name = "%s_%d" % [sp_id, i]
	a.sp = sp_id
	a.kind = kind
	a.move = mv
	a.cell = cell
	a.i = i
	a.stage = stage
	a.zone = zone_id
	a.cfg = cfg
	a.land = land
	a.wary = float(cfg.wary[stage]) if stage < cfg.wary.size() else 1.0
	a.t = 1.0 + r.next() * 4.0
	a.clock = r.next() * 5.0
	a.yaw = r.next() * TAU
	a.rng.seed = Num.hash_str(sp_id + cell + "#" + str(i)) + day
	for k in extra:
		a.set(k, extra[k])
	# 자리 잡기: 칸 가운데에서 가까운 자리 가운데 마른땅(또는 물)인 곳
	var c := WorldHex.center_k(cell) * U
	var x := c.x
	var z := c.y
	for k in 14:
		var ang := r.next() * TAU
		var d := ((0.12 + r.next() * 0.34) if k < 10 else r.next() * 0.15) * U * (1.0 if i != 0 else 0.5)
		var px := c.x + cos(ang) * d
		var pz := c.y + sin(ang) * d
		if a.ok(px, pz) and _roomy(a, px, pz):
			x = px
			z = pz
			break
	# 물에 뜨는 새가 물 없는 칸(냇가의 물가 숲 따위)에 오면 가까운 물로 옮겨 띄우고 그 물을 집으로 삼음(G12가 찾음).
	# 2칸 안에 물이 없으면 칸 가운데에 두고 Actor.place() 가 땅 위에 세움
	if mv == "floater" and not a.ok(x, z):
		var wp := land.nearest_water(c, 2.0 * U, 0.035 * U + 0.03, 0.1 * U)
		if wp != Vector2.INF:
			x = wp.x
			z = wp.y
			c = wp
	# 수달(amphibian)도 집 칸이 물가 숲이면 나무 그늘 밑 뭍에 서서 가꾸는 화면에서는 우듬지에 가려 안 보였음(1.0.6 피드백).
	# 2칸 안의 가까운 물을 집으로 삼아 물과 그 물가를 오가게 함. 물이 없으면 그대로
	if mv == "amphibian":
		var wp2 := land.nearest_water(c, 2.0 * U, 0.035 * U + 0.03, 0.1 * U)
		if wp2 != Vector2.INF:
			x = wp2.x
			z = wp2.y
			c = wp2
	a.p = Vector2(x, z)
	a.home = c
	a.tgt = a.p
	a.spot = a.p
	# 바닷가 땅이 주는 구멍(게)과 누울 바위(물범)가 있으면 그 자리를 씀
	if mv == "burrower":
		var holes := land.crab_holes(cell)
		if not holes.is_empty():
			var at := i + int(r.next() * holes.size())
			var h: Variant = holes[at % holes.size()]
			var hv := Vector2(h.x, h.y if h is Vector2 else h.z)
			var mates := 0  # 그 구멍을 먼저 차지한 달랑게의 수
			if sp_id == "ghostcrab":  # 둘이 한 자리에 서면 받은 모형에서는 눈 넷 달린 게로 보임. 빈 구멍을 차례로 찾음
				for k in holes.size():
					h = holes[(at + k) % holes.size()]
					hv = Vector2(h.x, h.y if h is Vector2 else h.z)
					mates = list.filter(func(o: Actor) -> bool: return o.sp == sp_id and o.spot.distance_to(hv) < 0.3).size()
					if mates == 0:
						break
			a.p = hv + Vector2.from_angle(2.4 * mates) * (0.5 if mates > 0 else 0.0)  # 구멍이 모자라면 곁에 떨어져 섬
			a.spot = hv
			a.tgt = a.p
	elif mv == "lounger":
		var rocks := _free_rocks(land.seal_spots(), c)
		if not rocks.is_empty():
			var rk: Vector3 = rocks[0]
			a.p = Vector2(rk.x, rk.y)  # 바위 자리 Vector3(x, z, 방향)
			a.spot = a.p
			a.tgt = a.p
			a.yaw = rk.z
	_model(a)
	# 나무 위에 앉는 이웃: 그 칸이나 이웃 칸의 나무에 앉힘. 나무가 없으면 땅에 앉음
	if mv == "perch" or mv == "glider":
		var ts := land.perches(cell)
		if ts.is_empty():
			for nk in WorldHex.neighbors(cell):
				ts = land.perches(nk)
				if not ts.is_empty():
					break
		a.perches = ts.duplicate()
		if not ts.is_empty():
			var tr: Vector3 = ts[int(r.next() * ts.size())]
			a.p = Vector2(tr.x, tr.z)
			a.perch_y = tr.y
			a.yaw = r.next() * TAU
		if mv == "glider":
			_cling(a, cell)
	if ActorCfg.SCHOOL.has(sp_id):  # 무리 짓는 물고기는 같은 칸의 첫째를 따름
		for o in list:
			if o.sp == sp_id and o.cell == cell and o != a:
				a.leader = o.leader if o.leader != null else o
				break
	a.alerted.connect(_on_actor_alerted.bind(a))
	add_child(a)
	a.build_model(anim_enabled)
	list.append(a)
	a.place()
	return a


## 하늘다람쥐는 가지에 앉지 않고 줄기에 매달림. 매달릴 자리도 앉을 자리처럼 그 칸, 없으면 이웃 칸에서 찾음. 없으면 가지에 앉은 그대로
func _cling(a: Actor, cell: String) -> void:
	var cs := land.clings(cell).duplicate()
	var own := cs.size()
	for nk in WorldHex.neighbors(cell):
		if cs.size() < 2:  # 바늘잎나무 칸은 잎이 줄기를 가려 자리가 하나뿐일 때가 많음. 이웃 칸까지 봐야 옮겨 갈 데가 있음
			cs.append_array(land.clings(nk))
	if cs.is_empty():
		return
	a.clings = cs
	a.perches = cs.map(func(t: Transform3D) -> Vector3: return t.origin)
	a.hold(int(a.rand() * (own if own > 0 else cs.size())))


## 아직 다른 물범이 안 쓰는 바위 자리 가운데 칸 가운데에서 가까운 순서(칸이 없는 바위도 씀)
func _free_rocks(spots: Array, c: Vector2) -> Array:
	var free: Array = []
	for rk: Vector3 in spots:
		var taken := false
		for o in list:
			if o.move == "lounger" and o.spot.distance_to(Vector2(rk.x, rk.y)) < 0.5:
				taken = true
		if not taken:
			free.append(rk)
	free.sort_custom(func(a: Vector3, b: Vector3) -> bool: return Vector2(a.x, a.y).distance_to(c) < Vector2(b.x, b.y).distance_to(c))
	return free


## 같은 칸에 먼저 선 이웃과 몸이 겹치지 않는 자리인가(웹 판에는 없던 것. 기러기 서넛이 한 덩이로 겹쳐 보였음).
## 몸 크기는 모형이 정해지기 전이라 종 표의 어림(0.5m)으로 봄. 14번 찾아도 없으면 겹쳐도 그 자리에 섬
func _roomy(a: Actor, px: float, pz: float) -> bool:
	if a.move == "swim":
		return true  # 물고기는 무리로 붙어 헤엄침
	for o in list:
		if o.cell == a.cell and not o.gone and o.p.distance_to(Vector2(px, pz)) < 0.55 * (1.0 + 0.8 * float(a.kind == "bird" and a.move == "walker")):
			return false
	return true


## 모형과 크기를 정함. 그림에서 만든 모형은 웹 판의 배율(키)에 맞추고, 간단한 모형은 작은 이웃이 보이도록 키움
func _model(a: Actor) -> void:
	var use_meshy := meshy_on and not board_zone and ActorCfg.MESHY_H.has(a.sp) and ActorModels.has_meshy(a.sp)
	if use_meshy:
		var info := ActorModels.info(ActorModels.path_for(a.sp, true))
		var hs: Array = ActorCfg.MESHY_H[a.sp]
		a.meshy = true
		a.h = float(hs[a.i % hs.size()]) * U
		a.size = a.h * 1.6 if a.sp == "swan" else a.h
		a.pending = {"info": info, "scale": a.h / float(info.height)}
		return
	var path := ActorModels.path_for(a.sp, false, a.stage if a.kind == "plant" else 0)
	var info := ActorModels.info(path)
	var hgt: float = info.get("height", float(ActorCfg.BLOB.get(a.kind, ActorCfg.BLOB.bird)[0]))
	var sz := maxf(maxf(hgt, float(info.get("length", 0.0))), 0.02)
	var sc := 1.0
	var mn := ((0.5 if a.kind == "fish" else 0.4) if board_zone else (0.22 if a.kind == "fish" else (0.1 if a.kind == "crab" else 0.15))) * U
	if sz * sc < mn:
		sc = mn / sz
	if board_zone and a.kind != "plant":
		sc = maxf(sc, minf(0.55 * U / sz, 1.6))
	if ActorIntruderFish.fits(a):
		sc *= float(ActorCfg.INTRUDER_FISH[a.sp].grow)
	a.size = maxf(hgt, 0.03) * sc
	a.pending = {"info": info, "scale": sc}
	if meshy_on and not board_zone and ActorModels.has_rig(a.sp):
		a.rig = ActorModels.info(ActorModels.path_for(a.sp, true))  # 크기는 위에서 간단한 모형으로 정한 그대로
		a.wear_rig(true)


# ---------------------------------------------------------------- 움직임

## 한 번에 모든 이웃을 셈함(시험과 찍기 도구가 장면을 맞출 때). P 는 사람(observer() 의 꼴)
func update(dt: float, P: Dictionary) -> void:
	for a in list:
		a.tick(dt, P)


func _observer() -> Dictionary:
	if observer_fn.is_valid():
		return observer_fn.call()
	if _walk == null or not is_instance_valid(_walk):
		_walk = get_tree().get_first_node_in_group("walk_mode")
	if _walk != null and _walk.has_method("observer"):
		return _walk.observer()
	return {"on": false}


func _process(dt: float) -> void:
	if _hide_in >= 0.0:
		_hide_in -= dt
		if _hide_in < 0.0:
			_hide_in = -1.0
			visible = false
	if list.is_empty():
		return
	_frame += 1
	var P := _observer()
	var me := ActorMove.person(P)
	var player_on := bool(P.get("on", false))
	var cam := get_viewport().get_camera_3d()
	var step_dt := minf(dt, 0.2)
	for k in list.size():
		var a := list[k]
		a.acc += step_dt
		var every := 1
		var far := false
		if throttle and cam != null and not (player_on and me.distance_to(a.p) < PLAYER_NEAR_M):
			var seen := visible and is_visible_in_tree() and cam.is_position_in_frustum(a.position + Vector3(0.0, 0.3, 0.0))
			if not seen:
				every = 6
				far = true
			else:
				var dist := cam.global_position.distance_to(a.position)
				every = 4 if dist > FAR_M else (2 if dist > NEAR_M else 1)
		a.set_far(far)
		if every == 1 or (_frame + k) % every == 0:
			a.tick(a.acc, P)
			a.acc = 0.0


## 한 종이 지금 보이는가(달아나지 않았는가)
func present(sp_id: String) -> bool:
	for a in list:
		if a.sp == sp_id and not a.gone:
			return true
	return false


func of_species(sp_id: String) -> Array[Actor]:
	var out: Array[Actor] = []
	for a in list:
		if a.sp == sp_id:
			out.append(a)
	return out


# ---------------------------------------------------------------- 보이기
# 걷는 화면이 있는 구역에서는 위에서 볼 때 이웃을 보이지 않음(웹 판). 걷는 화면으로 갈 때는 곧 보이고, 가꾸는 화면으로 갈 때는 1.4초 옮김이 끝나고 숨김.

func _on_actor_alerted(a: Actor) -> void:
	alerted.emit(a.sp, Vector3(a.p.x, a.y0, a.p.y))  # 몸을 놓기 전이어도 셈한 자리를 줌


func _on_actors() -> void:
	sync()


func _on_phase(_id: String) -> void:
	sync("arrive")


func _on_morning() -> void:
	sync("arrive")


func _on_zone(_z: String) -> void:
	sync()


func _on_mode(m: String) -> void:
	_apply_visibility(m, false)


func _apply_visibility(m: String, instant: bool) -> void:
	if show_in_tend or board_zone or m == Game.MODE_WALK:
		_hide_in = -1.0
		visible = true
	elif instant:
		visible = false
	else:
		_hide_in = 1.4
