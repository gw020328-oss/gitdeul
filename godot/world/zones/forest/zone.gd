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


func env_values() -> Dictionary:
	return ForestLight.ENV.duplicate()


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
	return {"ruts": 0.0, "warm_tint": WARM, "cool_tint": COOL, "detail": 1.5}  # 짙은 풀밭이 한 빛깔로 보이지 않게 얼룩을 조금 더(그래픽 올리기 8)


## 판을 두른 고리 길과 바라보는 쪽 샛길(웹 판 layoutField 의 forest)
func layout(t: Terrain) -> void:
	land.layout(t.zone_r, t.base_h, t.base_c, t.wl)
	t.view_a = land.view_a
	t.ca = land.ca
	t.sa = land.sa
	t.hides = land.hides.duplicate()


func far_y(_t: Terrain, x: float, z: float, d: float) -> float:
	return land.far_y(x, z, d)


func field_at(t: Terrain, x: float, z: float) -> void:
	land.sample(x, z)
	t.fo_h = land.fo_h
	t.fo_c = land.fo_c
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
	return cell["list"]


func field_cell(s: Scatter, key: String, bag: Dictionary) -> void:
	var cell := _trees_of(s).ring_cell(key)
	s.ring_solids.append_array(cell["solids"])
	if not (cell["perches"] as Array).is_empty():
		var old: Array = s.perches.get(key, [])
		s.perches[key] = old + cell["perches"]
		var oy: Array = s.perch_yaw.get(key, [])
		s.perch_yaw[key] = oy + cell["yaws"]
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
func water(_t: Terrain) -> Dictionary:
	return {"ring_ice": false, "sky_mix": 0.7, "wind": 0.7, "deep_color": Color(0.14, 0.30, 0.30), "shallow_color": Color(0.36, 0.48, 0.36),
		"reflect_tint": Color(0.22, 0.36, 0.20, 0.6)}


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
