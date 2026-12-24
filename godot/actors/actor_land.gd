class_name ActorLand
extends RefCounted
## 이웃이 땅을 묻는 곳. 웹 판 actors.js 의 isWater, isLand 와 W3.sample, tileAt, inZone.
## 자리는 미터. world 는 WorldRoot(world/world.gd) 또는 height_at, in_zone, tile_at, zone_radius 를 가진 것(시험의 대역).
## 길 위인가(on_path)와 나무 위 자리(perches)는 있으면 씀.

var world: Object
## 물낯의 높이(m). 땅 뿌리가 water_level() 을 내놓으면(바닷가는 물때로 -0.31 ~ +0.04m 오르내림) 그것을 읽고,
## 없으면 규칙(Content)의 값(웹 판 GD.vis.WL, 땅 단위)에 2.7 을 곱한 상수
var water_y: float:
	get:
		if world != null and world.has_method("water_level"):
			return world.water_level()
		return _fixed_wl
var _fixed_wl := Game.content.vis_wl() * ActorCfg.U


func _init(w: Object = null) -> void:
	world = w


func sample(x: float, z: float) -> float:
	return world.height_at(x, z)


func in_zone(x: float, z: float) -> bool:
	return world.in_zone(x, z)


func tile_at(x: float, z: float) -> String:
	return world.tile_at(x, z)


## 판의 반지름(m). 날아가는 이웃이 이만큼 + 9 땅 단위 넘게 나가면 사라짐
func zone_r() -> float:
	return world.zone_radius()


## 물인가: 판 안이고 땅이 물낯보다 depth(m) 넘게 낮음
func is_water(x: float, z: float, depth: float = 0.035 * ActorCfg.U) -> bool:
	return in_zone(x, z) and sample(x, z) < water_y - depth


## 마른땅인가: 판 안이고 물낯 아래 wade(m) 안쪽이며 집, 비닐하우스, 정자 칸이 아님
func is_land(x: float, z: float, wade: float = 0.02 * ActorCfg.U) -> bool:
	if not in_zone(x, z) or sample(x, z) < water_y - wade:
		return false
	var t := tile_at(x, z)
	return t != "house" and t != "greenhouse" and t != "pavilion"


## 판 밖의 둘레까지 갈 수 있는 자리인가(물범). 바닷가의 누울 바위와 바다는 판(in_zone) 밖에 있음. 집 칸은 뺌
func is_open(x: float, z: float) -> bool:
	if not in_zone(x, z) and not (world.has_method("walkable") and world.walkable(x, z)):
		return false
	var t := tile_at(x, z)
	return t != "house" and t != "greenhouse" and t != "pavilion"


## 이 자리에서 가장 가까운 나무 밑동이나 바위의 겉까지(m). 안이면 음수. 없거나 땅이 내놓지 않으면 INF
func trunk_gap(p: Vector2) -> float:
	var gap := INF
	if world != null and world.has_method("solids_near"):
		for s: Vector3 in world.solids_near(p.x, p.y):
			gap = minf(gap, p.distance_to(Vector2(s.x, s.y)) - s.z)
	return gap


## from 에서 to 까지 곧게 갈 때 반 미터 사이의 가장 가파른 기울기(높이/길이). 물 밑은 물낯으로 침
func steepest(from: Vector2, to: Vector2) -> float:
	var n := maxi(1, ceili(from.distance_to(to) / 0.25))
	var hs: Array[float] = []
	var worst := 0.0
	for k in n + 1:
		var q := from.lerp(to, float(k) / n)
		hs.append(maxf(sample(q.x, q.y), water_y))
		if k >= 2:
			worst = maxf(worst, absf(hs[k] - hs[k - 2]) / (from.distance_to(to) * 2.0 / n))
	return worst


## 나무 위에 앉는 자리들(칸 열쇠). 없으면 빈 배열. Vector3(x, 가지 높이, z)
func perches(cell: String) -> Array:
	if world != null and world.get("scatter") != null and world.scatter.get("perches") != null:
		return world.scatter.perches.get(cell, [])
	return []


## 줄기에 매달릴 자리들(칸 열쇠). 숲의 나무에만 있음. Transform3D: 자리는 줄기의 겉, y 축은 바깥, z 축은 위
func clings(cell: String) -> Array:
	if world != null and world.get("scatter") != null and world.scatter.get("clings") != null:
		return world.scatter.clings.get(cell, [])
	return []


## 물의 깊이(m). 물이 아니면 0
func depth(x: float, z: float) -> float:
	return maxf(0.0, water_y - sample(x, z))


## 가까운 물(깊이 min_depth 넘는 곳)의 자리. 16방향으로 step m 씩 max_r 까지 살핌. 없으면 Vector2.INF. open 이면 판 밖의 둘레도 봄
func nearest_water(p: Vector2, max_r: float, min_depth: float = 0.1, step: float = 0.75, open: bool = false) -> Vector2:
	var best := Vector2.INF
	var best_d := INF
	for k in 16:
		var dir := Vector2.from_angle(TAU * k / 16.0)
		var d := step
		while d <= max_r and d < best_d:
			var q := p + dir * d
			if (is_open(q.x, q.y) if open else in_zone(q.x, q.y)) and depth(q.x, q.y) > min_depth:
				best = q
				best_d = d
				break
			d += step
	return best


## 이 자리가 물에서 얼마나 떨어졌나(m). max_r 안에 물이 없으면 max_r
func water_distance(p: Vector2, max_r: float) -> float:
	var w := nearest_water(p, max_r)
	return p.distance_to(w) if w != Vector2.INF else max_r


## 물때를 알려 주는 함수(0 썰물 ~ 1 밀물). 바닷가 땅 쪽이 서면 그 값을 꽂음(예: Tide.level). 없으면 아래 어림
var tide_fn := Callable()


## 지금의 물때 0(썰물) ~ 1(밀물). 어림은 바닷가 계획(2/3일마다 한 번 드나듦, 첫날 한낮에 썰물)을 따름
func tide_level() -> float:
	if tide_fn.is_valid():
		return clampf(float(tide_fn.call()), 0.0, 1.0)
	var day := float(Game.state.get("day", 1)) if Game.state != null else 1.0
	var clock := float(Game.state.get("clock", 0.0)) if Game.state != null else 0.0
	var t := (day - 1.0) * 420.0 + clock
	return 0.5 - 0.5 * cos(TAU * (t - 168.0) / 280.0)


## 물고기의 물빛을 묻는 함수 (x, z, y 미터) -> {tint: Color, amount: 0~0.75, visible: bool, ...}. 냇가 땅 쪽이 서면 꽂음
## (냇가 세션의 StreamWater.fish_look(brook, height_fn, x, z, y)를 감싼 것). 없으면 물빛을 섞지 않음
var fish_look_fn := Callable()


func fish_look(x: float, z: float, y: float) -> Dictionary:
	if fish_look_fn.is_valid():
		return fish_look_fn.call(x, z, y)
	return {}


## 이 칸의 게 구멍 자리들(미터). 바닷가 땅(zone.crab_holes)이 주고, 없으면 빈 배열
func crab_holes(cell: String) -> Array:
	var z: Variant = world.get("zone") if world != null else null
	if z != null and z.get("crab_holes") != null:
		return z.crab_holes.get(cell, [])
	return []


## 물범이 누울 바위 자리들 Vector3(x, z, 방향)(미터). 바닷가 땅(zone.seal_spots)이 주고, 없으면 빈 배열
func seal_spots() -> Array:
	var z: Variant = world.get("zone") if world != null else null
	if z != null and z.get("seal_spots") != null:
		return z.seal_spots
	return []


## 물범 바위의 윗면 높이(m). 바위 밖이거나 땅이 내놓지 않으면 NAN
func rock_top(x: float, z: float) -> float:
	var zn: Variant = world.get("zone") if world != null else null
	return zn.rock_top(x, z) if zn != null and zn.has_method("rock_top") else NAN


## 그 자리가 지금 물에 잠겼는가(밀물에 구멍이나 바위가 잠김)
func covered(p: Vector2, min_depth: float = 0.03) -> bool:
	return depth(p.x, p.y) > min_depth
