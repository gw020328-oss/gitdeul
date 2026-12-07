class_name WalkView
extends RefCounted
## 걷기를 시작할 때 눈앞이 트였는가. 처음 자리(WalkMode.to_spawn)를 고를 때 씀(12월 7일 그림: 숲에서 줄기와 가지가 앞을 가림).
## 땅의 막힘(줄기, 바위, 집: Scatter 의 board_solids, ring_solids)과 눈높이 가지(WalkLeaves), 구조물의 벽(WalkWalls)을 위에서 본 원으로 보고,
## 눈높이에서 화면의 가로 시야(±41도, 16:9 화면에서 세로 52도)를 1도씩 나눠 VIEW(7m) 안의 원이 가리는 몫을 셈.
## 나무를 치우지 않고 서는 자리와 보는 쪽만 고름. 숲은 둘레에 나무가 그대로 보임.

const HALF_FOV := 41.0  # 도
const VIEW := 7.0  # 이 거리 안의 것만 앞을 가린다고 봄(m)
const NEAR := 3.0  # 가운데(±15도)에 이보다 가까운 것이 있으면 답답함
const NEAR_HALF := 15.0
const OK_BLOCKED := 0.25  # 가로 시야의 이 몫까지 가려도 트였다고 봄
const SEARCH := 6.75  # 처음 칸 가운데에서 이만큼 안을 찾음(m)

## 둘레의 막힘 원(x, z, r 미터) 전부
static func obstacles(body: WalkBody) -> Array[Vector3]:
	var out: Array[Vector3] = []
	var sc = body.world.get("scatter") if body.world != null else null
	if sc != null:
		var bs = sc.get("board_solids")
		if bs is Dictionary:
			for k in bs:
				for s: Vector3 in bs[k]:
					out.append(s)
		var rs = sc.get("ring_solids")
		if rs is Array:
			for s: Vector3 in rs:
				out.append(s)
	if body.leaves != null:
		if body.leaves.dirty:
			body.leaves.rebuild()
		for k in body.leaves.grid:
			for s: Vector3 in body.leaves.grid[k]:
				out.append(s)
	if body.walls != null:
		out.append_array(body.walls.circles())
	return out


## p 에서 yaw 쪽을 볼 때: {blocked: 가린 몫 0~1, near: 가운데의 가장 가까운 것(m, 없으면 INF)}
static func measure(p: Vector2, yaw: float, obs: Array[Vector3]) -> Dictionary:
	var n := int(HALF_FOV * 2.0)
	var bins := PackedByteArray()
	bins.resize(n)
	var fwd := Vector2(-sin(yaw), -cos(yaw))
	var near := INF
	for s in obs:
		var c := Vector2(s.x, s.y) - p
		var d := c.length()
		if d - s.z > VIEW:
			continue
		var b := rad_to_deg(fwd.angle_to(c))
		var w := 180.0 if d <= s.z else rad_to_deg(asin(clampf(s.z / d, 0.0, 1.0)))
		if absf(b) - w > HALF_FOV:
			continue
		if absf(b) - w < NEAR_HALF:
			near = minf(near, maxf(0.0, d - s.z))
		var i0 := clampi(int(floor(b - w + HALF_FOV)), 0, n - 1)
		var i1 := clampi(int(ceil(b + w + HALF_FOV)) - 1, 0, n - 1)
		for i in range(i0, i1 + 1):
			bins[i] = 1
	var blocked := 0
	for v in bins:
		blocked += v
	return {"blocked": float(blocked) / n, "near": near}


static func is_open(m: Dictionary) -> bool:
	return float(m.blocked) <= OK_BLOCKED and float(m.near) >= NEAR


## base(구역의 처음 칸 가운데) 둘레 SEARCH(6.75m) 안에서 눈앞이 가장 트인 자리와 보는 쪽. [자리, yaw]
## 보는 쪽은 판 가운데를 바라보는 쪽에서 ±60도 안(보호구역이 눈에 들어오게). 같으면 처음 칸에 가깝고 가운데를 보는 쪽
static func best_start(body: WalkBody, base: Vector2) -> Array:
	var all := obstacles(body)
	var obs: Array[Vector3] = []
	for s in all:
		if Vector2(s.x, s.y).distance_to(base) - s.z < SEARCH + VIEW:
			obs.append(s)
	var cands: Array[Vector2] = [base]
	for ring in range(1, int(SEARCH / 0.75) + 1):
		var r := ring * 0.75
		var k := 8 + ring * 4
		for i in k:
			cands.append(base + Vector2.from_angle(TAU * i / k + ring * 0.37) * r)
	var best := [base, atan2(base.x, base.y)]
	var best_score := INF
	for p in cands:
		if not body.ok_spot(p.x, p.y) or body.depth(p.x, p.y) > -0.01 * Terrain.U:
			continue
		if body.world.has_method("hide_at") and String(body.world.hide_at(p.x, p.y)) != "":
			continue
		var y0 := atan2(p.x, p.y) if p.length() > 0.5 else atan2(base.x, base.y)
		var mine: Array[Vector3] = []
		for s in obs:
			if Vector2(s.x, s.y).distance_to(p) - s.z < VIEW:
				mine.append(s)
		for off in [0, -15, 15, -30, 30, -45, 45, -60, 60]:
			var yaw := y0 + deg_to_rad(float(off))
			var m := measure(p, yaw, mine)
			var score := float(m.blocked) + (0.0 if float(m.near) >= NEAR else 0.5 + (NEAR - float(m.near)) * 0.2) \
					+ p.distance_to(base) * 0.01 + absf(float(off)) * 0.0008
			if score < best_score:
				best_score = score
				best = [p, yaw]
	return best
