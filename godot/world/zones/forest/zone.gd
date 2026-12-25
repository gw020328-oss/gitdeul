class_name ForestZone
extends WorldZone
## 여름 숲(구역 id "forest"). 약속(world/world_zone.gd)을 따름. 셈은 같은 폴더의 순수한 클래스가 하고 이 파일은 그것을 부르는 얇은 겉임.
## ForestLand(둘레의 땅), ForestLooks(칸 생김새), ForestLight(하루의 빛), ForestTrees(나무 놓기), ForestShafts(빛줄기), ForestProps(대역 물건),
## ForestTraces(이웃의 흔적).
## 글은 계획.md 와 README.md.

const U := Terrain.U
const DIR := "res://assets/props/forest/"
const FIELD_DIR := "res://assets/props/field/"

## 땅 셰이더의 따뜻한 빛과 서늘한 빛: 숲은 초록이 도는 쪽으로
const WARM := Color(1.0, 0.97, 0.88)
const COOL := Color(0.9, 0.95, 0.98)

## 물건 이름 -> 멀리서 끄는 거리의 갈래(vis), 그림자, 둘레 조각 크기(m). glb 는 DIR + 이름 + ".glb"
const PROPS := {
	"oak_tree": {"vis": "big", "shadow": true, "chunk": 24.0},
	"hornbeam_tree": {"vis": "big", "shadow": true, "chunk": 24.0},
	"red_pine": {"vis": "big", "shadow": true, "chunk": 24.0},
	"fir_tree": {"vis": "big", "shadow": true, "chunk": 24.0},
	"dead_tree": {"vis": "big", "shadow": true, "chunk": 24.0},
	"forest_bush": {"vis": "mid", "shadow": true, "chunk": 24.0},
	"fern": {"vis": "small", "shadow": false},
	"stump": {"vis": "mid", "shadow": true},
	"mossy_rock": {"vis": "big", "shadow": true},
	"stone_cairn": {"vis": "mid", "shadow": true},
	"nest_box": {"vis": "mid", "shadow": true},
	"path_block": {"vis": "mid", "shadow": true},
}
## 들녘의 물건을 그대로 씀
const FIELD_PROPS := {
	"stone_small": {"vis": "small", "shadow": false},
	"bird_hide": {"vis": "big", "shadow": true},
	"pavilion": {"vis": "big", "shadow": true},
}
## 먼 숲은 가까이 보일 일이 없어 낮은 판의 대역을 씀(forest_props.gd). 걷는 화면의 들 끝(약 31m) 너머에만 섬
const FAR_PROPS := ["oak_mid", "fir_mid"]
## 코드로 지은 물건(glb 가 아직 없음): 나무 위 관찰대
const CODE_PROPS := {"tree_hide": {"vis": "big", "shadow": true}}
## 나무 위 관찰대에 서면 world.hide_at 이 이 이름(탐조대와 같은 규칙: 이웃이 알아채지 않고 멀리까지 바라봄). 마루 반폭(1.05m) 안
const TREE_HIDE := "tree_hide"
const TREE_HIDE_R := 1.0

var land := ForestLand.new()
var shafts: ForestShafts = null
## 와 있는 이웃의 흔적(들름, 머묾, 깃듦)
var traces: ForestTraces = null
var _trees: ForestTrees = null
var _trees_for: Scatter = null


func light_keys() -> Array:
	return ForestLight.KEYS


## 촘촘한 질감(GD-46 세 구역): 지평선의 큰 뭉게구름 띠(숲 틈과 빈터에서 보임), 먼 산이 겹마다 푸르게 흐려짐(far_land 의 air_*)
func env_values() -> Dictionary:
	var e: Dictionary = ForestLight.ENV.duplicate()
	e["cloud_bank"] = 1.0
	e["air_blue"] = 0.7
	e["air_boost"] = 0.4
	e["air_near"] = 26.0
	e["mtn_snow_k"] = 0.0
	return e


func looks() -> Dictionary:
	return ForestLooks.looks()


func fallback_look() -> String:
	return ForestLooks.FALLBACK


func colors() -> Dictionary:
	return {"snow": Color("f0ebe3"), "bund": Color("6a7a48"), "far": ForestLand.C_FAR}


func ridges() -> Array:
	return ForestLight.RIDGES


func plain_color() -> Color:
	return ForestLand.C_FAR


func terrain_params(_t: Terrain) -> Dictionary:
	# 짙은 풀밭이 한 빛깔로 보이지 않게 얼룩을 조금 더(그래픽 올리기 8).
	# GD-0 세 구역의 땅: 풀밭은 들녘의 풀 깔개를 새 풀빛으로(thatch), 숲 바닥은 낙엽과 이끼와 흙(zone_floor 1, 꼭짓점 알파가 풀이 덮는 정도).
	# 너른 들은 먼 들 셰이더 그대로(plain_ground. 폰 걷는 화면의 값을 늘리지 않게)
	return {"ruts": 0.0, "warm_tint": WARM, "cool_tint": COOL, "detail": 1.5, "thatch": 1.0, "plain_ground": false, "straw_lite": 0.0, "zone_floor": 1.0,
		"thatch_tone0": Vector3(0.84, 0.96, 0.82), "thatch_tone1": Vector3(1.08, 1.04, 0.74), "thatch_lo": 0.6, "thatch_hi": 1.28,
		# 촘촘한 질감(GD-46 세 구역, 12월 20일): 가까운 땅(16~36m 안). 숲 바닥은 낙엽(층 17)과 이끼 방석(층 18), 드러난 흙은 흙 층을 옅게.
		# 풀밭은 들녘의 풀 포기 층을 반쯤만 섞고 빛깔은 여름의 짙은 풀빛과 새 잎(냇가보다 짙고 덜 누렇게)
		"rich_ground": 1.0, "rich_forest": 1.0, "rich_soil_pow": 0.6, "rich_soil_tone": Vector3(0.92, 0.8, 0.66),
		"rich_litter_tone": Vector3(1.0, 0.97, 0.92),
		"rich_tuft_dark": Vector3(0.6, 0.76, 0.56), "rich_tuft_light": Vector3(0.9, 1.06, 0.6), "rich_tuft_pale": Vector3(1.04, 1.0, 0.74),
		"rich_soil_mix": 0.2, "rich_soil_dark": 0.8, "rich_blade": Vector2(0.8, 1.2), "rich_foot": 0.3, "rich_tuft_k": 0.5}


# ---------------------------------------------------------------- 땅의 바닥 (GD-0 세 구역의 땅)

## 둘레의 알파(풀이 덮는 정도)를 땅 셰이더에 넘김
func keep_alpha() -> bool:
	return true


func has_board_hook() -> bool:
	return true


## 칸의 바닥을 이웃 칸과 둥글게 섞으므로 칸을 바꾸면 이웃 칸의 꼭짓점도 다시 셈
func board_hook_wide() -> bool:
	return true


var _floor := {}
var _disc: Array[Vector2] = []
const FLOOR_BLEND := 0.42  # 칸의 바닥을 섞는 원의 반지름(칸 반지름에 곱함)


func board_begin(t: Terrain) -> void:
	_board_roots(t)
	_floor.clear()
	for k in t.tiles:
		var f: Dictionary = ForestLooks.FLOOR.get(t.tiles[k], ForestLooks.FLOOR[ForestLooks.FALLBACK])
		_floor[WorldHex.parse(k)] = [Color(f["c"]), float(f["grass"])]
	if _disc.is_empty():
		_disc.append(Vector2.ZERO)
		for i in 6:
			_disc.append(Vector2.from_angle(TAU * i / 6.0) * 0.5)
		for i in 6:
			_disc.append(Vector2.from_angle(TAU * (i + 0.5) / 6.0))


## 판 꼭짓점의 빛깔을 칸의 바닥 빛으로(둘레와 닿는 곳은 둘레의 빛), 알파는 풀이 덮는 정도. 높이와 물은 그대로
func board_vertex(_t: Terrain, x: float, z: float, v: Dictionary) -> void:
	var rr := WorldHex.R * FLOOR_BLEND
	var acc := Color(0, 0, 0, 0)
	var have_out := false
	var out_c := Color()
	for d in _disc:
		var info = _floor.get(WorldHex.at(x + d.x * rr, z + d.y * rr))
		if info == null:
			if not have_out:
				land.sample(x, z)
				out_c = land.fo_c
				have_out = true
			acc += out_c
			continue
		var fc: Color = info[0]
		acc += Color(fc.r, fc.g, fc.b, info[1])
	var n := float(_disc.size())
	var c := Color(acc.r / n, acc.g / n, acc.b / n, clampf(acc.a / n, 0.0, 1.0))
	v["c"] = _with_roots(_with_roots(c, x, z, _roots_board), x, z, _roots_ring)


# ---------------------------------------------------------------- 밑동 둘레의 흙 (GD-0 세 구역의 땅)

## 나무 밑동 둘레는 풀이 없고 드러난 흙(꼭짓점 빛깔과 알파. 폰에서도 값이 들지 않음).
## 나무 자리는 흩뿌림과 같은 셈(ForestTrees)으로 미리 얻음. 둘레는 흩뿌림 양 1(가장 많은 나무)로 셈해서, 낮은 단계에서 빠진 나무 자리에도 흙이 남음(그루터기 자리처럼 보임)
## 1 땅 단위 격자 -> [Vector3(x, z, 반지름) 땅 단위]
var _roots_ring := {}
var _roots_board := {}
const ROOT_SOIL := Color("4e3f2c")
const ROOT_TREES := ["oak_tree", "hornbeam_tree", "red_pine", "fir_tree", "dead_tree"]


func _root_list(into: Dictionary, list: Array, rad_k: float) -> void:
	for it in list:
		if not str(it[0]) in ROOT_TREES:
			continue
		var xf: Transform3D = it[1]
		var p := Vector2(xf.origin.x, xf.origin.z) / U
		var k := Vector2i(floori(p.x), floori(p.y))
		if not into.has(k):
			into[k] = []
		into[k].append(Vector3(p.x, p.y, rad_k * xf.basis.get_scale().x))


func _ring_roots(t: Terrain) -> void:
	_roots_ring.clear()
	var ft := ForestTrees.new(land, t.tiles, t.items, 1.0, Callable(), t.wl)
	var reach := ceili((land.field_r + 2.0) / (1.5 * WorldHex.R)) + 1
	for c in WorldHex.disk(reach):
		if WorldHex.dist(c.x, c.y) <= t.rings:
			continue
		_root_list(_roots_ring, ft.ring_cell(WorldHex.key(c.x, c.y))["list"], 0.5)


func _board_roots(t: Terrain) -> void:
	_roots_board.clear()
	var ft := ForestTrees.new(land, t.tiles, t.items, 1.0, Callable(), t.wl)
	for k in t.tiles:
		_root_list(_roots_board, ft.board_cell(k)["list"], 0.62)


## 가장 가까운 밑동의 흙(0~1)을 빛깔에 섞고 풀을 걷어 냄. 둘레가 굽이지게 거리를 잡음으로 흔듦
func _with_roots(c: Color, x: float, z: float, roots: Dictionary) -> Color:
	if roots.is_empty():
		return c
	var cx := floori(x)
	var cz := floori(z)
	var k := 0.0
	var wob := 1.0 + (WorldNoise.vnoise(x * 3.1 + 2.0, z * 3.1) - 0.5) * 0.6
	for dz in range(-1, 2):
		for dx in range(-1, 2):
			var arr = roots.get(Vector2i(cx + dx, cz + dz))
			if arr == null:
				continue
			for v: Vector3 in arr:
				var d := Vector2(x - v.x, z - v.y).length() * wob
				k = maxf(k, 1.0 - WorldNoise.sstep(v.z * 0.35, v.z, d))
	if k <= 0.0:
		return c
	var a := c.a * (1.0 - 0.95 * k)
	var out := c.lerp(ROOT_SOIL, k * 0.6)
	out.a = a
	return out


## 가꾸는 화면(PC 보통과 높음)에서만: 둘레 숲 쪽에 판과 같은 크기로 줄인 나무를 세워 판이 숲속에 있게 보임.
## 둘레의 실제 크기 나무는 가꾸는 화면에서 숨김(판이 장난감처럼 보이고 앞쪽 나무가 칸을 가림). 이 나무는 판의 나무와 같은 크기(BOARD_K)라
## 고리 길 바깥(구역 가운데에서 14m 넘게, 판 끝 모서리에서 2.5m 넘게)에만 서고 키가 3m 아래여서, 기본 카메라(50도 남짓)에서 칸을 가리지 않음.
## 안개에 잠기기 전(구역 가운데에서 24m 안)까지만 세움. 걸을 수 있는 자리와 막힘에는 넣지 않음(걷는 화면에는 없음)
const TEND_TREE_STEP := 0.6  # 땅 단위(1.6m). 판의 활엽 칸(칸마다 셋)과 비슷한 촘촘함
const TEND_TREE_OUT := 4.8  # 구역 반지름에서 이만큼(땅 단위)까지


func tend_extras(s: Scatter, bag: Dictionary) -> void:
	var r := WorldNoise.NoiseRng.new(4242)
	var lim := land.zone_r + TEND_TREE_OUT
	var n := ceili(lim / TEND_TREE_STEP)
	for gz in range(-n, n + 1):
		for gx in range(-n, n + 1):
			var p := Vector2(gx + (r.next() - 0.5) * 0.8, gz + (r.next() - 0.5) * 0.8) * TEND_TREE_STEP
			var roll := r.next()
			var kind_roll := r.next()
			var sz := r.next()
			var yaw := r.next() * TAU
			var rad := p.length()
			var rin := land.ring_r(atan2(p.y, p.x))
			if rad > lim or rad < rin + 1.0:
				continue
			# 숲 밀도(fk)는 둘레 나무의 규칙이라 그대로 두고, 가꾸는 화면의 나무는 고리 길 바로 바깥부터 덩이로 모여 섬
			var grove := 0.55 + 0.45 * WorldNoise.sstep(0.35, 0.6, WorldNoise.fbm(p.x * 0.5 + 3.0, p.y * 0.5 + 8.0))
			if roll > WorldNoise.sstep(rin + 1.0, rin + 1.8, rad) * grove:
				continue
			if land.trail_dist(p.x, p.y) < 0.35:
				continue
			if s.h_at(p) < s.terrain.wl + 0.02:
				continue
			var nm := ForestTrees.OAK
			if kind_roll < 0.22:
				nm = ForestTrees.PINES[0] if kind_roll < 0.11 else ForestTrees.PINES[1]
			elif kind_roll < 0.6:
				nm = ForestTrees.HORNBEAM
			var k := (0.85 + sz * 0.4) * ForestTrees.BOARD_K
			# 멀수록 조금 밝고 옅게(땅의 둘레 안개와 어울리게. 물건 셰이더는 그 안개를 셈하지 않음)
			var t := (0.93 + sz * 0.12) * (1.0 + 0.4 * WorldNoise.sstep(rin + 1.5, lim, rad))
			s.bag_put(bag, nm, p.x, s.h_at(p) - 0.01, p.y, yaw, Vector3.ONE * k, Color(t, t, t * 1.03), Vector2.ZERO, 400.0)


## 판을 두른 고리 길과 바라보는 쪽 샛길(웹 판 layoutField 의 forest)
func layout(t: Terrain) -> void:
	land.layout(t.zone_r, t.base_h, t.base_c, t.wl)
	t.view_a = land.view_a
	t.ca = land.ca
	t.sa = land.sa
	t.hides = land.hides.duplicate()
	_ring_roots(t)


func far_y(_t: Terrain, x: float, z: float, d: float) -> float:
	return land.far_y(x, z, d)


func field_at(t: Terrain, x: float, z: float) -> void:
	land.sample(x, z)
	t.fo_h = land.fo_h
	t.fo_c = _with_roots(land.fo_c, x, z, _roots_ring)
	t.fo_snow = land.fo_snow
	t.fo_path = land.fo_path
	t.fo_kind = land.fo_kind
	t.fo_fk = land.fo_fk


func props() -> Dictionary:
	var out := {}
	for nm in PROPS:
		var p: Dictionary = PROPS[nm].duplicate()
		p["path"] = DIR + nm + ".glb"
		out[nm] = p
	for nm in FIELD_PROPS:
		var p: Dictionary = FIELD_PROPS[nm].duplicate()
		p["path"] = FIELD_DIR + nm + ".glb"
		out[nm] = p
	for nm in CODE_PROPS:
		var p: Dictionary = CODE_PROPS[nm].duplicate()
		p["mesh"] = ForestProps.get_mesh(nm)
		out[nm] = p
	for nm in FAR_PROPS:
		out[nm] = {"vis": "far", "shadow": false, "chunk": 48.0, "mesh": ForestProps.get_mesh(nm)}
	return out


## 칸 셈을 한 번 만들어 둠. Scatter 가 바뀌거나 칸이 바뀌면 다시 만듦
func _trees_of(s: Scatter) -> ForestTrees:
	if _trees == null or _trees_for != s:
		_trees = ForestTrees.new(land, s.terrain.tiles, s.terrain.items, s.density, Callable(s, "h_at"), s.terrain.wl)
		_trees_for = s
	else:
		_trees.tiles = s.terrain.tiles
		_trees.items = s.terrain.items
	return _trees


func board_cell(s: Scatter, key: String) -> Array:
	var cell := _trees_of(s).board_cell(key)
	s.board_solids[key] = cell["solids"]
	s.perches[key] = cell["perches"]
	s.perch_yaw[key] = cell["yaws"]
	s.clings[key] = cell["clings"]
	return cell["list"]


func field_cell(s: Scatter, key: String, bag: Dictionary) -> void:
	var cell := _trees_of(s).ring_cell(key)
	s.ring_solids.append_array(cell["solids"])
	if not (cell["perches"] as Array).is_empty():
		var old: Array = s.perches.get(key, [])
		s.perches[key] = old + cell["perches"]
		var oy: Array = s.perch_yaw.get(key, [])
		s.perch_yaw[key] = oy + cell["yaws"]
	if not (cell["clings"] as Array).is_empty():
		s.clings[key] = (s.clings.get(key, []) as Array) + cell["clings"]
	s.bag_add(bag, cell["list"])


func extras(s: Scatter, bag: Dictionary) -> void:
	var ex := _trees_of(s).extras()
	s.bag_add(bag, ex["list"])
	s.ring_solids.append_array(ex["solids"])


## 나무 위 관찰대 자리(미터)
func tree_hide_m() -> Vector2:
	return land.tree_hide * U


## 나무 위 관찰대 마루에 서 있으면 "tree_hide"(world.hide_at 이 탐조대 다음에 물음)
func watch_spot_at(_world: Node3D, x: float, z: float) -> String:
	return TREE_HIDE if Vector2(x, z).distance_to(tree_hide_m()) < TREE_HIDE_R else ""


func far(s: Scatter, bag: Dictionary) -> void:
	s.bag_add(bag, _trees_of(s).far()["list"])


# ---------------------------------------------------------------- 물

## 계곡과 연못: 나무 그늘 아래라 하늘빛이 덜 비치고 물빛이 짙은 초록빛 청색. 바람이 덜 들어 잔물결이 작음(12월 7일 그래픽 올리기)
## GD-0 look-soft: 가꾸는 화면에서 하늘빛이 비쳐 옅은 잿빛 파랑으로 떠서 하늘 비침 0.5(0.7 에서), 얕은 물을 조금 풀빛으로
func water(_t: Terrain) -> Dictionary:
	return {"ring_ice": false, "sky_mix": 0.5, "wind": 0.7, "deep_color": Color(0.14, 0.30, 0.28), "shallow_color": Color(0.40, 0.50, 0.36),
		"reflect_tint": Color(0.22, 0.36, 0.20, 0.6),
		# 촘촘한 질감(GD-46 세 구역): 가까운 물에 잔물결 층(폰 낮음은 world.gd 가 끔)
		"rich_ripple": 1.0, "rich_alb": PropLook.RICH_ALB, "rich_nrm": PropLook.RICH_NRM}


# ---------------------------------------------------------------- 빛줄기

func build_extra(world: Node3D, parent: Node3D) -> void:
	shafts = ForestShafts.new()
	var dens := 1.0
	if "q" in world and world.q is Dictionary:
		dens = float(world.q.get("scatter", 1.0))
	shafts.build(parent, land, dens)
	_sync_shafts(world)
	traces = ForestTraces.new()
	traces.setup(world)
	parent.add_child(traces)


func time_changed(world: Node3D, _parent: Node3D, _t: float) -> void:
	_sync_shafts(world)


func process(world: Node3D, _parent: Node3D, _dt: float) -> void:
	if shafts != null and shafts.mmi != null:
		var walk: bool = "mode" in world and world.mode == "walk"
		if not walk:
			shafts.mmi.visible = false
		elif not shafts.mmi.visible:
			_sync_shafts(world)


## 빛줄기는 걷는 화면의 낮과 해 질 녘에만. 해 방향을 따르고 해가 약하거나 밤이면 꺼짐
func _sync_shafts(world: Node3D) -> void:
	if shafts == null or shafts.mmi == null:
		return
	var k: Dictionary = world.keys_now if "keys_now" in world else {}
	if k.is_empty():
		return
	var walk: bool = "mode" in world and world.mode == "walk"
	var strength := clampf(float(k.get("sun_energy", 0.0)) / 2.0, 0.0, 1.0) * (1.0 - clampf(float(k.get("stars", 0.0)) * 1.4, 0.0, 1.0))
	shafts.update(k.get("sun_dir", Vector3.UP), strength if walk else 0.0)
