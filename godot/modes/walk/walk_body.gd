class_name WalkBody
extends RefCounted
## 걷는 사람의 몸: 서는 자리, 막힘, 빠르기. 웹 판 walk.js 의 canStand, clear, pace, tryMove 와 world3d.js 의 pushOut.
## 자리는 미터(x, z). 땅은 world 에 묻고(WorldRoot 또는 같은 함수를 가진 것), 노드에 기대지 않아 화면 없이 시험함.
##
## - 둘레의 들 밖과 깊은 물(0.45m 넘게)에는 서지 못함. 얕은 물은 깊을수록 느림. 갯벌과 습지도 조금 느림
## - 집, 비닐하우스, 나무 줄기, 바위는 world.solids_near 의 둥근 막힘. 부딪히면 밀려나 벽을 따라 미끄러짐
## - 들의 끝에 가까울수록 느려지다가(world.field_pace) 끝에서 멈춤(world.walkable)

var world  # WorldRoot (height_at, walkable, solids_near, tile_at, field_pace)
var cfg: WalkCfg
var water_y := Terrain.WL * Terrain.U
var pos := Vector2.ZERO
## 걸음을 막는 이웃의 자리(미터). 걷는 쪽이 장면마다 채움
var blockers: Array[Vector2] = []


func _init(w, c: WalkCfg) -> void:
	world = w
	cfg = c


func ground(x: float, z: float) -> float:
	return maxf(world.height_at(x, z), water_y)


## 설 수 있는가: 둘레의 들 안이고 깊은 물이 아님
func can_stand(x: float, z: float) -> bool:
	return world.walkable(x, z) and world.height_at(x, z) >= water_y - cfg.deep


## 막힌 것(나무, 바위, 집)에 몸이 닿지 않는가
func clear(x: float, z: float) -> bool:
	return push_out(x, z).distance_to(Vector2(x, z)) < 1e-4


## 막힌 것 안으로 들어간 자리를 가장 가까운 바깥으로 밀어냄(두 번 돎. 웹 판 pushOut)
func push_out(x: float, z: float, r: float = -1.0) -> Vector2:
	var pr := cfg.body if r < 0.0 else r
	var p := Vector2(x, z)
	for _pass in 2:
		for s: Vector3 in world.solids_near(p.x, p.y):
			var rr := s.z + pr
			var d := p - Vector2(s.x, s.y)
			var l := d.length()
			if l < rr:
				p = Vector2(s.x, s.y) + (d / l * rr if l > 1e-5 else Vector2(rr, 0.0))
	return p


## 이 자리의 걷는 빠르기 배율 (웹 판 pace)
func pace(x: float, z: float) -> float:
	var depth: float = water_y - world.height_at(x, z)
	var k := 1.0 - 0.5 * minf(1.0, depth / cfg.deep) if depth > 0.01 * Terrain.U else 1.0
	var t: String = world.tile_at(x, z)
	var tk := 0.72 if t == "mud" else (0.86 if t == "marsh" or t == "mixed" else 1.0)
	return k * tk * float(world.field_pace(x, z))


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
	if not can_stand(q.x, q.y) or q.distance_to(pos) < step * 0.05:
		return false
	for b in blockers:
		var d1 := b.distance_to(q)
		if d1 < cfg.actor_gap and d1 < b.distance_to(pos):
			return false
	pos = q
	return true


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
		if not ok_spot(c.x, c.y) or world.height_at(c.x, c.y) < water_y + 0.01 * Terrain.U:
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
