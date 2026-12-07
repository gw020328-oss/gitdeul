class_name WalkBody
extends RefCounted
## 걷는 사람의 몸: 서는 자리, 막힘, 빠르기. 웹 판 walk.js 의 canStand, clear, pace, tryMove 와 world3d.js 의 pushOut.
## 자리는 미터(x, z). 땅은 world 에 묻고(WorldRoot 또는 같은 함수를 가진 것), 노드에 기대지 않아 화면 없이 시험함.
##
## - 둘레의 들 밖과 깊은 물(0.45m 넘게)에는 서지 못함. 얕은 물은 깊을수록 느림. 갯벌과 습지도 조금 느림
## - 집, 비닐하우스, 나무 줄기, 바위는 world.solids_near 의 둥근 막힘. 부딪히면 밀려나 벽을 따라 미끄러짐
## - 들의 끝에 가까울수록 느려지다가(world.field_pace) 끝에서 멈춤(world.walkable)
## - 물 높이는 구역마다 다름(world.water_level. 바닷가는 물때로 오르내림). 구역이 못 들어간다고 정한 곳(field_pace 0: 깊은 소, 갯골)에도 못 섬
## - 물이 차올라 선 자리가 잠기면, 가장 가까운 설 자리 쪽으로만 천천히 걸어 나올 수 있음
## - 나무 곁에서는 눈높이에 퍼진 가지 둘레까지 막음(WalkLeaves). 눈이 잎 속에 들어가지 않게
## - 땅이 막힘을 두지 않은 구조물(탐조대의 벽, 정자 기둥, 울타리, 볏단 등)은 WalkWalls 의 선분 막힘. 탐조대는 뒤로만 드나듦

const WADE_PACE := 0.35  # 물이 차올라 갇혔을 때 걸어 나오는 빠르기 배율

var world  # WorldRoot (height_at, walkable, solids_near, tile_at, field_pace, water_level)
var cfg: WalkCfg
## 지금의 물 높이(미터). sync_water 가 world.water_level() 에서 채움(장면마다, 길 찾기 격자를 지을 때)
var water_y := Terrain.WL * Terrain.U
## 눈높이의 가지 둘레(없으면 줄기만 막음)
var leaves: WalkLeaves
## 구조물의 벽과 기둥(없으면 땅의 둥근 막힘만)
var walls: WalkWalls
var pos := Vector2.ZERO
## 물에 갇혔을 때 걸어 나갈 곳(없으면 INF)
var _escape := Vector2.INF
## 걸음을 막는 이웃의 자리(미터). 걷는 쪽이 장면마다 채움
var blockers: Array[Vector2] = []


func _init(w, c: WalkCfg) -> void:
	world = w
	cfg = c
	sync_water()


## 물 높이를 땅에서 다시 읽음. 바뀐 만큼(미터)을 돌려줌
func sync_water() -> float:
	var before := water_y
	if world != null and world.has_method("water_level"):
		water_y = float(world.water_level())
	else:
		water_y = Terrain.WL * Terrain.U
	return absf(water_y - before)


## 그 자리의 물 깊이(미터. 물이 아니면 0 이하)
func depth(x: float, z: float) -> float:
	return water_y - world.height_at(x, z)


func ground(x: float, z: float) -> float:
	return maxf(world.height_at(x, z), water_y)


## 설 수 있는가: 둘레의 들 안이고, 깊은 물이 아니고, 구역이 막은 곳(field_pace 0)이 아님
func can_stand(x: float, z: float) -> bool:
	return world.walkable(x, z) and depth(x, z) <= cfg.deep and float(world.field_pace(x, z)) > 0.0


## 막힌 것(나무, 바위, 집)에 몸이 닿지 않는가
func clear(x: float, z: float) -> bool:
	return push_out(x, z).distance_to(Vector2(x, z)) < 1e-4


## 막힌 것 안으로 들어간 자리를 가장 가까운 바깥으로 밀어냄(두 번 돎. 웹 판 pushOut)
func push_out(x: float, z: float, r: float = -1.0) -> Vector2:
	var pr := cfg.body if r < 0.0 else r
	var p := Vector2(x, z)
	for _pass in 2:
		for s: Vector3 in world.solids_near(p.x, p.y):
			p = _out_of(p, s, pr)
		if leaves != null:
			for s: Vector3 in leaves.near(p.x, p.y, pr + 0.1):
				p = _out_of(p, s, pr)
		if walls != null:
			for seg in walls.near(p.x, p.y, pr + 0.1):
				p = WalkWalls.push(p, seg, pr)
	return p


## 구조물의 벽에 몸(과 extra)이 닿는가. 길 찾기 격자(0.5m)가 얇은 벽을 비스듬히 넘지 않게 WalkNav 가 씀
func near_wall(x: float, z: float, extra: float) -> bool:
	if walls == null:
		return false
	var p := Vector2(x, z)
	var pr := cfg.body + extra
	for seg in walls.near(x, z, pr + 0.1):
		if p.distance_to(WalkWalls.closest(p, seg[0], seg[1])) < float(seg[2]) + pr:
			return true
	return false


func _out_of(p: Vector2, s: Vector3, pr: float) -> Vector2:
	var rr := s.z + pr
	var d := p - Vector2(s.x, s.y)
	var l := d.length()
	if l < rr:
		return Vector2(s.x, s.y) + (d / l * rr if l > 1e-5 else Vector2(rr, 0.0))
	return p


## 이 자리의 걷는 빠르기 배율 (웹 판 pace)
func pace(x: float, z: float) -> float:
	var dp := depth(x, z)
	var k := 1.0 - 0.5 * minf(1.0, dp / cfg.deep) if dp > 0.01 * Terrain.U else 1.0
	var t: String = world.tile_at(x, z)
	var tk := 0.72 if t == "mud" else (0.86 if t == "marsh" or t == "mixed" else 1.0)
	var p := k * tk * float(world.field_pace(x, z))
	if p <= 0.0 and world.walkable(x, z):
		return WADE_PACE  # 물이 차올라 갇힘: 걸어 나올 만큼
	return p


func ok_spot(x: float, z: float) -> bool:
	return can_stand(x, z) and clear(x, z)


## 한 걸음. step 은 이번 장면에 갈 거리(m), dir 은 바라는 방향(길이 1).
## 곧장 못 가면 x 쪽만, z 쪽만 가 봄(벽 따라 미끄러지기). 움직였으면 참
func move(dir: Vector2, step: float) -> bool:
	if dir.length_squared() < 1e-8 or step <= 0.0:
		return false
	var d := dir.normalized() * step
	return _try(pos + d, step) or _try(pos + Vector2(d.x, 0.0), step) or _try(pos + Vector2(0.0, d.y), step)


func _try(n: Vector2, step: float) -> bool:
	var q := push_out(n.x, n.y)
	if q.distance_to(pos) < step * 0.05:
		return false
	if not can_stand(q.x, q.y) and not _wading_out(q):
		return false
	for b in blockers:
		var d1 := b.distance_to(q)
		if d1 < cfg.actor_gap and d1 < b.distance_to(pos):
			return false
	pos = q
	return true


## 선 자리가 물에 잠겨(물때) 설 수 없게 되었을 때: 가장 가까운 설 자리(30m 안)에 가까워지는 걸음만 받음
func _wading_out(q: Vector2) -> bool:
	if can_stand(pos.x, pos.y):
		_escape = Vector2.INF
		return false
	if not world.walkable(q.x, q.y):
		return false
	if _escape.x == INF or not ok_spot(_escape.x, _escape.y):
		_escape = nearest_ok(pos, 30.0)
	if _escape.x == INF:
		return depth(q.x, q.y) < depth(pos.x, pos.y) - 1e-4
	return q.distance_to(_escape) < pos.distance_to(_escape) - 1e-4


## 물에 갇혔다면 걸어 나갈 곳(갇히지 않았으면 INF)
func escape_spot() -> Vector2:
	if can_stand(pos.x, pos.y):
		return Vector2.INF
	if _escape.x == INF or not ok_spot(_escape.x, _escape.y):
		_escape = nearest_ok(pos, 30.0)
	return _escape


## 지금 자리가 설 수 없으면 가까운 바깥으로 밀거나 false
func ensure() -> bool:
	if not can_stand(pos.x, pos.y):
		return false
	if not clear(pos.x, pos.y):
		var p := push_out(pos.x, pos.y)
		if can_stand(p.x, p.y):
			pos = p
		else:
			return false
	return true


## 처음 서는 자리: 구역의 spawn 칸에 가장 가까운, 설 수 있고 물 위가 아닌 칸의 가운데 (웹 판 toSpawn)
func spawn_spot(tile_keys: Array, want_key: String) -> Vector2:
	var want := WorldHex.center_k(want_key) * Terrain.U
	var best := want
	var bd := INF
	for k in tile_keys:
		var c := WorldHex.center_k(String(k)) * Terrain.U
		if not ok_spot(c.x, c.y) or depth(c.x, c.y) > -0.01 * Terrain.U:
			continue
		var d := c.distance_to(want)
		if d < bd:
			bd = d
			best = c
	return best


## 누른 곳이 설 수 없을 때 가장 가까운 설 수 있는 자리(둘레를 넓혀 가며). 못 찾으면 Vector2(INF, INF)
func nearest_ok(target: Vector2, max_r: float = 8.0) -> Vector2:
	if ok_spot(target.x, target.y):
		return target
	var step := 0.3
	var r := step
	while r <= max_r:
		var n := maxi(8, int(TAU * r / step))
		var best := Vector2(INF, INF)
		var bd := INF
		for i in n:
			var a := TAU * i / n
			var p := target + Vector2(cos(a), sin(a)) * r
			if ok_spot(p.x, p.y):
				var d := p.distance_to(pos)  # 같은 둘레면 사람에게 가까운 쪽
				if d < bd:
					bd = d
					best = p
		if bd < INF:
			return best
		r += step
	return Vector2(INF, INF)
