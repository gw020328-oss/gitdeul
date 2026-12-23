class_name ForestTrees
extends RefCounted
## 숲의 나무와 풀 놓기(웹 판 world3d.js 의 genCell 의 tree, pine, boulder, stump 와 genFieldCell 의 forest 갈래, buildFar).
## 노드 없이 목록만 만들어 화면 없이 시험함. 물건은 [이름, Transform3D(미터), Color] 한 줄이고 Scatter 의 목록과 같은 꼴.
## 자리는 땅 단위로 정하고 미터로 바꿔 놓음(U = 2.7). 난수는 웹 판과 같은 씨앗(칸 열쇠)으로 돌려 같은 칸이 늘 같은 모습.
##
## 쓰는 법
##   var t := ForestTrees.new(land, tiles, items, density, Callable(terrain, "sample_u"), wl)
##   var cell := t.board_cell("0,1")      # {"list", "solids", "perches", "yaws"}
##   var ring := t.ring_cell(key)         # 둘레의 한 칸 (판 밖의 칸 열쇠)
##
## 앉을 자리(perches)는 Vector3(미터)이고 yaws 는 같은 차례의 가지 방향(라디안, 가지의 방향은 xz 에서 (cos yaw, -sin yaw), 나무를 Basis(UP, yaw)로 돌린 것과 같음).
## 줄기에 매달릴 자리(clings)는 Transform3D(미터): 자리는 줄기의 겉, y 축은 줄기에서 바깥, z 축은 줄기를 따라 위. 하늘다람쥐가 씀

const U := 2.7
## 같은 이름의 대역 물건(forest_props.gd)이거나 들녘의 glb(stone_big, stone_small, bird_hide, pavilion)
## 활엽 칸과 침엽 칸의 나무. 그림 방향 세션의 glb(assets/props/forest/). 모형 안의 앉을 자리(manifest 의 perches)는 미터
const OAK := "oak_tree"
const HORNBEAM := "hornbeam_tree"
const PINES := ["red_pine", "fir_tree"]
## 모형(배율 1)의 줄기 반지름과 앉을 자리(미터). 앉을 자리가 없으면 잎 가운데 쪽으로 어림
## cling 은 줄기에 매달리는 자리(모형의 미터와 도): 몸 가운데의 높이 h, 그 높이의 줄기 가운데 c(x, z)와 반지름 r, 줄기가 뻗은 쪽 up,
## 가지와 잎이 몸에 안 걸리는 쪽 ang(x 에서 z 로). 전나무는 잎이 낮게 드리워 매달릴 빈 줄기가 없음(skirt 는 그 잎의 반지름)
const TREE := {
	"oak_tree": {"trunk": 0.3, "perch": Vector3(1.45, 2.64, -0.11), "height": 6.99,
		"cling": {"h": 2.2, "c": Vector2(0.047, -0.025), "r": 0.247, "up": Vector3(0.105, 0.993, -0.047), "ang": [100, 120, 180, 200, 240, 260]}},
	"hornbeam_tree": {"trunk": 0.22, "perch": Vector3(0.9, 2.4, 0.0), "height": 8.01,
		"cling": {"h": 1.6, "c": Vector2(-0.002, -0.004), "r": 0.218, "up": Vector3.UP, "ang": [80, 120, 160, 200, 240, 280]}},
	"red_pine": {"trunk": 0.25, "perch": Vector3.ZERO, "height": 7.72,
		"cling": {"h": 2.2, "c": Vector2(0.126, -0.065), "r": 0.193, "up": Vector3(0.128, 0.990, -0.062), "ang": [0, 40, 80, 120, 160, 330]}},
	"fir_tree": {"trunk": 0.25, "skirt": 1.4, "perch": Vector3.ZERO, "height": 7.5},
	"dead_tree": {"trunk": 0.2, "perch": Vector3(0.66, 2.98, -0.37), "height": 4.56,
		"cling": {"h": 2.6, "c": Vector2(0.036, -0.045), "r": 0.228, "up": Vector3(-0.05, 0.997, -0.053), "ang": [40, 80, 120, 160, 200, 240, 280]}},
}
## 판의 나무는 칸(폭 2.9m)에 맞춰 줄임(판은 5km 풍경을 줄여 그린 것). 둘레의 나무는 모형 그대로의 키
const BOARD_K := 0.32

var land: ForestLand
var tiles: Dictionary
var items: Dictionary
var density := 1.0
var height_fn: Callable
var wl := -0.05
## 나무의 개수는 밀도를 그대로 따르지 않고 0.65 에서 1 사이로만 따름(숲이 듬성해 보이지 않게)
var tree_density := 1.0
## 웹 판의 시도 둘 가운데 이만큼만 세움(폰 예산: 둘레 나무 300그루 안팎, 계획.md 4장). 시험이 개수를 지킴
## 나무 위 관찰대 둘레에 다른 나무를 두지 않는 반지름(땅 단위)과 뒤에 선 참나무까지의 거리
const TREE_HIDE_CLEAR := 1.25
const TREE_HIDE_OAK := 0.95
const RING_THIN := 0.58
var stats := {"ring_trees": 0, "board_trees": 0, "ferns": 0}


func _init(l: ForestLand, t: Dictionary, it: Dictionary, dens: float, h_fn: Callable, water_level: float) -> void:
	land = l
	tiles = t
	items = it
	density = dens
	height_fn = h_fn
	wl = water_level
	tree_density = lerpf(0.65, 1.0, clampf(dens, 0.0, 1.0))


# ---------------------------------------------------------------- 도우미

func _h(p: Vector2) -> float:
	return height_fn.call(p) if height_fn.is_valid() else land.base_h


func _put(list: Array, nm: String, p: Vector2, y: float, yaw: float, sc: Vector3, col := Color(1, 1, 1)) -> void:
	list.append([nm, Transform3D(Basis(Vector3.UP, yaw) * Basis.from_scale(sc), Vector3(p.x * U, y * U, p.y * U)), col])


## 칸 안의 아무 곳(웹 판 rndIn, Scatter.rnd_in 과 같음)
static func rnd_in(key: String, r: WorldNoise.NoiseRng, margin := 0.06) -> Vector2:
	var c := WorldHex.center_k(key)
	var k := 1.0 - margin
	for i in 12:
		var dx := (r.next() * 2.0 - 1.0) * WorldHex.R * 0.866
		var dz := (r.next() * 2.0 - 1.0) * WorldHex.R
		if WorldHex.at_k(c.x + dx / k, c.y + dz / k) == key:
			return Vector2(c.x + dx, c.y + dz)
	return c


func _tone(r: WorldNoise.NoiseRng, spread := 0.14) -> Color:
	var t := 1.0 - spread * 0.5 + r.next() * spread
	return Color(t, t, t * 1.01)


## 나무 한 그루를 놓고 막힘과 앉을 자리를 채움. s 는 배율, 앉을 자리가 모형에 있으면 yaw 만큼 돌려 월드의 자리로
func _tree(out: Dictionary, nm: String, p: Vector2, yaw: float, s: float, col: Color) -> void:
	var h := _h(p)
	var spec: Dictionary = TREE[nm]
	_put(out["list"], nm, p, h - 0.01, yaw, Vector3.ONE * s, col)
	out["solids"].append(Vector3(p.x * U, p.y * U, float(spec["trunk"]) * s))
	var pr: Vector3 = spec["perch"]
	if pr != Vector3.ZERO:
		var off := Basis(Vector3.UP, yaw) * (pr * s)
		out["perches"].append(Vector3(p.x * U + off.x, h * U + off.y, p.y * U + off.z))
		out["yaws"].append(yaw)
	if spec.has("skirt"):
		out["skirts"].append(Vector3(p.x * U, p.y * U, float(spec["skirt"]) * s))
	var cl: Dictionary = spec.get("cling", {})
	if cl.is_empty():
		return
	var turn := Basis(Vector3.UP, yaw)
	var up: Vector3 = (cl["up"] as Vector3).normalized()
	var root := Vector3(p.x * U, (h - 0.01) * U, p.y * U)
	for deg in cl["ang"]:
		var o := Vector3(cos(deg_to_rad(deg)), 0.0, sin(deg_to_rad(deg)))
		o = (o - up * o.dot(up)).normalized()
		var at := (Vector3(cl["c"].x, cl["h"], cl["c"].y) + o * float(cl["r"])) * s
		out["clings"].append(Transform3D(turn * Basis(o.cross(up), o, up), root + turn * at))


## 다른 줄기나 바위에 바짝 붙거나 전나무 잎 속에 드는 매달릴 자리를 뺌(몸이 걸리거나 안 보임)
func _free_clings(out: Dictionary) -> void:
	out["clings"] = (out["clings"] as Array[Transform3D]).filter(func(t: Transform3D) -> bool:
		var body := t.origin + t.basis.y * 0.15
		for v: Vector3 in out["solids"]:
			var d := Vector2(v.x, v.y).distance_to(Vector2(body.x, body.z))
			if d < v.z + 0.12:
				return false
		for v: Vector3 in out["skirts"]:
			if Vector2(v.x, v.y).distance_to(Vector2(body.x, body.z)) < v.z + 0.1:
				return false
		return true)


func _empty() -> Dictionary:
	return {"list": [], "solids": [] as Array[Vector3], "perches": [] as Array[Vector3], "yaws": [] as Array[float], "clings": [] as Array[Transform3D], "skirts": [] as Array[Vector3]}


# ---------------------------------------------------------------- 판의 칸

## 판 칸 하나의 물건. 반환: {list, solids, perches, yaws, clings}
func board_cell(key: String) -> Dictionary:
	var out := _empty()
	var tile: String = tiles.get(key, ForestLooks.FALLBACK)
	var look: Dictionary = ForestLooks.LOOKS.get(tile, ForestLooks.LOOKS[ForestLooks.FALLBACK])
	var veg: String = look.get("veg", "")
	var r := WorldNoise.NoiseRng.new(WorldNoise.hash_str(key) * 31 + 5)
	var c := WorldHex.center_k(key)
	var list: Array = out["list"]
	var first_tree := Vector2.ZERO
	var has_tree := false
	match veg:
		"tree":
			for i in 3:
				var p := rnd_in(key, r, 0.28)
				var s := (0.9 + r.next() * 0.4) * BOARD_K
				var yaw := r.next() * TAU
				var tone := _tone(r)
				var pick := r.next()
				if _h(p) < wl:
					continue
				_tree(out, OAK if pick < 0.7 else HORNBEAM, p, yaw, s, tone)
				stats["board_trees"] += 1
				if not has_tree:
					first_tree = p
					has_tree = true
			_ferns(list, key, r, roundi(4 * density), 0.4)
		"fir":
			for i in 5:
				var p := rnd_in(key, r, 0.22)
				var s := (0.85 + r.next() * 0.3) * BOARD_K
				var yaw := r.next() * TAU
				var tone := _tone(r)
				var pick := r.next()
				if _h(p) < wl:
					continue
				_tree(out, PINES[0] if pick < 0.5 else PINES[1], p, yaw, s, tone)
				# 하늘다람쥐가 줄기에 붙는 높이
				out["perches"].append(Vector3(p.x * U, _h(p) * U + 5.0 * s, p.y * U))
				out["yaws"].append(yaw)
				stats["board_trees"] += 1
				if not has_tree:
					first_tree = p
					has_tree = true
			_ferns(list, key, r, roundi(3 * density), 0.35)
		"creek":
			for i in 4:
				var p := rnd_in(key, r, 0.08)
				var s := 0.45 + r.next() * 0.6
				_put(list, "stone_small", p, maxf(_h(p), wl) - 0.01, r.next() * TAU, Vector3(s, s * (0.7 + r.next() * 0.5), s), _tone(r, 0.2))
			if r.next() < 0.55:
				var q := rnd_in(key, r, 0.25)
				var s2 := 0.5 + r.next() * 0.3
				_put(list, "mossy_rock", q, maxf(_h(q), wl) - 0.05, r.next() * TAU, Vector3.ONE * s2, Color(0.95, 1.0, 0.95))
				out["solids"].append(Vector3(q.x * U, q.y * U, 0.7 * s2))
		"crag":
			for i in 4:
				var p := rnd_in(key, r, 0.22)
				var s := 0.7 + r.next() * 0.6
				_put(list, "mossy_rock", p, _h(p) - 0.05, r.next() * TAU, Vector3(s * 1.1, s, s * 1.1), _tone(r, 0.16))
				out["solids"].append(Vector3(p.x * U, p.y * U, 0.7 * s))
			_ferns(list, key, r, roundi(2 * density), 0.35)
		"cut":
			for i in 5:
				var p := rnd_in(key, r, 0.2)
				var s := 0.4 + r.next() * 0.25
				_put(list, "stump", p, _h(p) - 0.01, r.next() * TAU, Vector3.ONE * s, _tone(r, 0.12))
				out["solids"].append(Vector3(p.x * U, p.y * U, 0.6 * s))
		"path":
			for i in 5:
				var p := rnd_in(key, r, 0.1)
				var s := 0.35 + r.next() * 0.3
				_put(list, "stone_small", p, _h(p) - 0.01, r.next() * TAU, Vector3(s, s * 0.7, s), _tone(r, 0.2))
			if r.next() < 0.6:
				_put(list, "stone_cairn", c, _h(c) - 0.01, r.next() * TAU, Vector3.ONE * 0.9)
		"yard":
			_put(list, "pavilion", c, _h(c) - 0.01, 0.677, Vector3.ONE * 0.75)
	# 아이템: 둥지 상자는 활엽과 침엽 칸의 첫 나무 줄기에, 샛길 막이는 칸 가운데에
	var it: Dictionary = items.get(key, {})
	if it.get("nestbox", false) and has_tree:
		_put(list, "nest_box", first_tree + Vector2(0.12, 0.0), _h(first_tree) - 0.01, 0.0, Vector3.ONE * 0.6)
	if it.get("pathblock", false):
		_put(list, "path_block", c, _h(c) - 0.01, 0.4, Vector3.ONE * 0.8)
		out["solids"].append(Vector3(c.x * U, c.y * U, 0.9))
	_free_clings(out)
	return out


func _ferns(list: Array, key: String, r: WorldNoise.NoiseRng, n: int, size: float) -> void:
	for i in n:
		var p := rnd_in(key, r, 0.1)
		if _h(p) < wl + 0.012:
			r.next()
			continue
		var s := (0.8 + r.next() * 0.5) * size
		_put(list, "fern", p, _h(p) - 0.005, r.next() * TAU, Vector3(s, s * (0.8 + r.next() * 0.4), s), _tone(r, 0.2))
		stats["ferns"] += 1


# ---------------------------------------------------------------- 둘레의 칸

## 둘레의 들 한 칸(판 밖의 칸 열쇠). 반환: {list, solids, perches, yaws, clings}. 숲 가장자리와 안쪽에 나무, 덤불, 고사리
func ring_cell(key: String) -> Dictionary:
	var out := _empty()
	var c := WorldHex.center_k(key)
	var rc := c.length()
	if rc > land.field_r + 1.4:
		return out
	var r := WorldNoise.NoiseRng.new(WorldNoise.hash_str(key) * 17 + 3)
	var list: Array = out["list"]
	var far := rc > land.field_r - 0.5
	land.sample(c.x, c.y)
	var fk_c := land.fo_fk
	# 큰 나무: 시도 둘. 숲 밀도가 크고 길과 탐조대에서 먼 곳에만
	for a in 2:
		var p := rnd_in(key, r, 0.2)
		var roll := r.next()
		var kind_roll := r.next()
		var sz := r.next()
		var yaw := r.next() * TAU
		var tone := _tone(r)
		land.sample(p.x, p.y)
		var fk := land.fo_fk
		if fk <= 0.45 or roll >= 0.6 + 0.35 * fk or r.next() > tree_density * RING_THIN:
			continue
		if _near_hide(p):
			continue
		var k := 0.8 + sz * 0.55 * (0.75 + 0.25 * fk)  # 모형 키의 0.8~1.35배
		if _h(p) < wl + 0.02:
			continue
		var nm := OAK
		if kind_roll < 0.22:
			nm = PINES[0] if kind_roll < 0.11 else PINES[1]
		elif kind_roll < 0.62:
			nm = HORNBEAM
		elif kind_roll > 0.97:
			nm = "dead_tree"
		_tree(out, nm, p, yaw, k, tone)
		stats["ring_trees"] += 1
	# 숲 가장자리의 덤불
	land.sample(c.x, c.y)
	if land.fo_fk > 0.2 and land.fo_fk < 0.6 and r.next() < 0.4 and not far:
		var p := rnd_in(key, r, 0.2)
		if _h(p) > wl + 0.02:
			_put(list, "forest_bush", p, _h(p) - 0.01, r.next() * TAU, Vector3.ONE * (0.8 + r.next() * 0.5), _tone(r, 0.2))
	# 숲 바닥의 고사리: 숲이 짙은 곳에서만, 길 위에는 두지 않음
	if fk_c > 0.3 and not far:
		for i in roundi(3 * density):
			var p := rnd_in(key, r, 0.08)
			land.sample(p.x, p.y)
			if land.fo_kind == "trail" or land.fo_fk < 0.25 or _h(p) < wl + 0.012:
				continue
			var s := 0.8 + r.next() * 0.5
			_put(list, "fern", p, _h(p) - 0.005, r.next() * TAU, Vector3(s, s * (0.8 + r.next() * 0.4), s), _tone(r, 0.2))
			stats["ferns"] += 1
	_free_clings(out)
	return out


func _near_hide(p: Vector2) -> bool:
	for hd in land.hides:
		if hd.distance_to(p) < 0.9:
			return true
	return land.tree_hide.distance_to(p) < TREE_HIDE_CLEAR


## 판을 두른 길가의 탐조대 둘(들녘의 bird_hide)과 나무 위 관찰대(tree_hide). 관찰대 뒤에는 기대어 선 큰 참나무 한 그루.
## 반환의 solids 는 그 참나무 줄기(둘레의 막힘에 더함)
func extras() -> Dictionary:
	var out := _empty()
	for hd in land.hides:
		_put(out["list"], "bird_hide", hd, _h(hd) - 0.005, atan2(-hd.x, -hd.y), Vector3.ONE)
	var th := land.tree_hide
	var yaw := atan2(-th.x, -th.y)
	_put(out["list"], "tree_hide", th, _h(th) - 0.01, yaw, Vector3.ONE)
	var back := th + th.normalized() * TREE_HIDE_OAK  # 판 반대쪽(사다리 너머)
	_tree(out, OAK, back, yaw + 0.6, 1.15, Color(1, 1, 1))
	return out


## 들 너머의 먼 숲 덩어리. 덩어리로 모이게 각도에 잡음을 씀. 낮은 판의 나무(oak_mid, fir_mid)를 씀
func far() -> Dictionary:
	var out := _empty()
	var r := WorldNoise.NoiseRng.new(123)
	var n := roundi(lerpf(70.0, 230.0, clampf(density, 0.0, 1.0)))
	var placed := 0
	var tries := 0
	while placed < n and tries < n * 8:
		tries += 1
		var a := r.next() * TAU
		var grove := WorldNoise.fbm(cos(a) * 2.2 + 5.0, sin(a) * 2.2 + 1.0)
		if r.next() > WorldNoise.sstep(0.3, 0.55, grove):
			continue
		var d := land.r_in + 3.0 + pow(r.next(), 0.8) * 24.0
		var p := Vector2(cos(a) * d, sin(a) * d)
		var s := 0.9 + r.next() * 0.7
		var y := land.far_y(p.x, p.y, d) - 0.01
		var tone := _tone(r, 0.2)
		_put(out["list"], "fir_mid" if r.next() < 0.3 else "oak_mid", p, y, r.next() * TAU, Vector3(s, s * (0.9 + r.next() * 0.3), s), tone)
		placed += 1
	return out
