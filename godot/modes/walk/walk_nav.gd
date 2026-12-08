class_name WalkNav
extends RefCounted
## 누른 곳으로 걷기의 길 찾기. 둘레의 들 전체를 0.5m 격자로 나눠, 설 수 없는 곳(깊은 물, 집, 나무 줄기, 바위, 구조물의 벽, 들 밖)을 막고
## 고도의 AStarGrid2D(C++)로 길을 찾음. 얕은 물과 갯벌처럼 느린 곳은 그만큼 멀게 침.
##
## 격자 짓기는 장면 몇 개에 나눠 함(build_some). 다 짓기 전에 누르면 곧장 걸어가고 막히면 멈춤.
## 칸이 바뀌면(Bus.land) 다시 지음. 물때로 물 높이가 REBUILD_WL 넘게 바뀌어도 다시 지음(WalkMode.step).

const CELL := 0.5
const PER_STEP := 2500  # 한 장면에 살필 격자 수
const REBUILD_WL := 0.05  # 물 높이가 이만큼(m) 바뀌면 다시 지음
const WALL_PAD := 0.2  # 구조물의 얇은 벽은 이만큼 두껍게 막음(격자가 비스듬히 넘지 않게. 0.5m 격자의 대각 반)

var body: WalkBody
var grid := AStarGrid2D.new()
var half := 0  # 격자 반 폭(칸 수)
var ready := false
var _next := 0
var _total := 0
## 지을 때의 물 높이(미터)
var built_wl := 0.0


func _init(b: WalkBody) -> void:
	body = b


## 처음부터 다시 지음(구역이 바뀌거나 칸이 바뀌면)
func reset() -> void:
	var r: float = body.world.field_radius()
	half = int(ceil(r / CELL)) + 1
	grid = AStarGrid2D.new()
	grid.region = Rect2i(-half, -half, half * 2 + 1, half * 2 + 1)
	grid.cell_size = Vector2(CELL, CELL)
	grid.offset = Vector2.ZERO
	grid.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	grid.default_compute_heuristic = AStarGrid2D.HEURISTIC_OCTILE
	grid.default_estimate_heuristic = AStarGrid2D.HEURISTIC_OCTILE
	grid.update()
	ready = false
	_next = 0
	body.sync_water()
	built_wl = body.water_y
	_total = (half * 2 + 1) * (half * 2 + 1)


## 격자를 조금 지음. 다 지으면 참
func build_some(n: int = PER_STEP) -> bool:
	if ready:
		return true
	if _total == 0:
		reset()
	var w := half * 2 + 1
	var end := mini(_total, _next + n)
	for i in range(_next, end):
		var c := Vector2i(i % w - half, i / w - half)
		var p := to_world(c)
		if not body.ok_spot(p.x, p.y) or body.near_wall(p.x, p.y, WALL_PAD):
			grid.set_point_solid(c, true)
		else:
			var pc: float = body.pace(p.x, p.y)
			if pc < 0.99:
				grid.set_point_weight_scale(c, 1.0 / maxf(pc, 0.2))
	_next = end
	ready = _next >= _total
	return ready


## 지은 뒤 물 높이가 많이 바뀌었는가(물때)
func stale() -> bool:
	return absf(body.water_y - built_wl) > REBUILD_WL


func build_all() -> void:
	while not build_some(1 << 20):
		pass


func to_cell(p: Vector2) -> Vector2i:
	return Vector2i(roundi(p.x / CELL), roundi(p.y / CELL))


func to_world(c: Vector2i) -> Vector2:
	return Vector2(c.x * CELL, c.y * CELL)


func _inside(c: Vector2i) -> bool:
	return grid.region.has_point(c)


func _open(c: Vector2i) -> bool:
	return _inside(c) and not grid.is_point_solid(c)


## 막히지 않은 가장 가까운 격자(사람이 막힘 가장자리에 서 있을 때)
func _open_near(c: Vector2i) -> Vector2i:
	if _open(c):
		return c
	for r in range(1, 5):
		for dx in range(-r, r + 1):
			for dy in [-r, r]:
				var a := c + Vector2i(dx, dy)
				if _open(a):
					return a
				var b := c + Vector2i(dy, dx)
				if _open(b):
					return b
	return Vector2i(1 << 20, 0)


## from 에서 to 까지 걸을 자리들(미터). 첫 자리는 빼고 끝은 to 그대로. 길이 없으면 빈 배열
func route(from: Vector2, to: Vector2) -> PackedVector2Array:
	var out := PackedVector2Array()
	if not ready:
		return out
	var a := _open_near(to_cell(from))
	var b := _open_near(to_cell(to))
	if not _inside(a) or not _inside(b):
		return out
	var ids := grid.get_id_path(a, b)
	if ids.is_empty():
		return out
	# 줄이기: 앞의 자리에서 곧장 보이는 가장 먼 자리로 건너뜀
	var pts: Array[Vector2] = [from]
	for c in ids:
		pts.append(to_world(c))
	pts.append(to)
	var i := 0
	while i < pts.size() - 1:
		var j := pts.size() - 1
		while j > i + 1 and not line_open(pts[i], pts[j]):
			j -= 1
		out.append(pts[j])
		i = j
	return out


## 두 자리 사이를 곧장 걸을 수 있는가(격자를 0.25m마다 살핌. 느린 곳은 막힘으로 치지 않음)
func line_open(a: Vector2, b: Vector2) -> bool:
	var n := maxi(1, int(a.distance_to(b) / (CELL * 0.5)))
	for k in range(1, n + 1):
		var c := to_cell(a.lerp(b, float(k) / n))
		if not _open(c):
			return false
	return true
