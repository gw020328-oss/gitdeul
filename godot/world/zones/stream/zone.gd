class_name StreamZone
extends WorldZone
## 봄 냇가(G12). 구역 약속(world/zones/README.md)대로 땅에 냇가를 끼움.
## 셈은 이 폴더의 클래스에 있음: StreamBrook(냇물), StreamLand(땅), StreamLooks(빛깔), StreamWater(물),
## StreamScatter(흩뿌림), StreamPetals(꽃잎), StreamLight(빛과 먼 산). 글은 README.md

var land: StreamLand
var _t: Terrain
var _world: Node3D
var _scatter: StreamScatter
var _water_mat: ShaderMaterial
var _board_water: MeshInstance3D
var _ring_water: MeshInstance3D
var _petals: StreamPetals
## 걷는 화면이 읽는 자리 이름(world.hide_at). 냇가의 "알아채지 않는 자리"는 탐조대가 아니라 수중 카메라
var hide_name := "water_cam"


# ---------------------------------------------------------------- 하늘과 빛

func light_keys() -> Array:
	return StreamLight.KEYS


func ridges() -> Array:
	return StreamLight.RIDGES


func plain_color() -> Color:
	return StreamLight.PLAIN


# ---------------------------------------------------------------- 땅

func looks() -> Dictionary:
	var out := {}
	for k in StreamLooks.LOOKS:
		var l: Dictionary = StreamLooks.LOOKS[k].duplicate()
		l["snow"] = -1.0
		out[k] = l
	return out


func fallback_look() -> String:
	return "bank"


func colors() -> Dictionary:
	return {"snow": Color("f0ebe3"), "bund": StreamLooks.FIELD_BUND, "far": StreamLooks.FAR}


func layout(t: Terrain) -> void:
	_t = t
	land = StreamLand.new(t.zone_r, t.wl, t.base_h)
	land.base_c = t.base_c
	land.field_r = t.field_r
	land.r_in = t.r_in
	t.view_a = 2.75  # 웹 판 layoutField 의 stream
	t.ca = cos(t.view_a)
	t.sa = sin(t.view_a)
	t.hides = land.hides
	_scatter = null


func field_at(t: Terrain, x: float, z: float) -> void:
	land.field_at(x, z)
	t.fo_h = land.fo_h
	t.fo_c = land.fo_c
	t.fo_snow = -1.0
	t.fo_path = land.fo_path
	t.fo_kind = land.fo_kind
	t.fo_fk = 0.0


func far_y(_t2: Terrain, x: float, z: float, d: float) -> float:
	return land.far_y(x, z, d)


func has_board_hook() -> bool:
	return true


func board_vertex(_t2: Terrain, x: float, z: float, v: Dictionary) -> void:
	var r := land.shape_vertex(x, z, v.h, v.c)
	v.h = r[0]
	v.c = r[1]
	v.sb = -1.0


func terrain_params(_t2: Terrain) -> Dictionary:
	return {"ruts": 0.0}


# ---------------------------------------------------------------- 물

## 땅의 기본 물은 짓지 않고 build_extra 가 냇물을 붙임
func replaces_water() -> bool:
	return true


func water(_t2: Terrain) -> Dictionary:
	return {"ring_ice": false}


## 한 자리의 물(땅 단위). color 는 그 자리 바닥 깊이의 물빛
func water_at(t: Terrain, x: float, z: float) -> Dictionary:
	var bed := t.sample_u(x, z)
	var dep := maxf(t.wl - bed, 0.0)
	var k := 1.0 - exp(-6.5 * dep)
	return {"level": t.wl, "bed": bed, "depth": dep, "color": StreamLooks.WATER_SHALLOW.lerp(StreamLooks.WATER_DEEP, k)}


## 걷기: 얕은 물줄기와 여울은 천천히 건너고, 깊은 소(0.43m 넘게)는 못 들어감
func walk_pace(t: Terrain, x: float, z: float) -> float:
	var dep := t.wl - t.sample_u(x, z)
	if dep <= 0.0:
		return 1.0
	if dep > 0.16:
		return 0.0
	return 1.0 - 0.6 * WorldNoise.sstep(0.02, 0.1, dep)


## 물고기의 물빛(미터). 이웃(G6)의 ActorLand.fish_look_fn 에 꽂히는 것. 냇가가 아닐 때는 빈 것
func fish_look(x_m: float, z_m: float, y_m: float) -> Dictionary:
	if _world == null or not is_instance_valid(_world) or _world.get("zone") != self:
		return {}
	return StreamWater.fish_look(land.brook, _t.height_at, x_m, z_m, y_m)


func build_extra(world: Node3D, parent: Node3D) -> void:
	_world = world
	_water_mat = StreamWater.material(str(world.get("tier")) != "phone_low")
	_board_water = null
	_ring_water = null
	_rebuild_water(parent, true)
	_petals = StreamPetals.new()
	var q: Dictionary = world.get("q") if world.get("q") is Dictionary else {}
	_petals.setup(land.brook, _t.field_r, float(q.get("scatter", 1.0)))
	_petals.visible = str(world.get("mode")) == "walk"
	parent.add_child(_petals)
	var cam := StreamCam.new()
	cam.setup(land, world)
	parent.add_child(cam)
	var tr := StreamTraces.new()
	tr.setup(land, world)
	parent.add_child(tr)
	if _ring_water != null:
		_ring_water.visible = _petals.visible
	_plug_fish()


func _rebuild_water(parent: Node3D, ring_too: bool) -> void:
	if _board_water != null and is_instance_valid(_board_water):
		_board_water.free()
	_board_water = _water_node(parent, "BrookBoard", StreamWater.build_mesh(land.brook, _t.vx, _t.vz, _t.vh, _t.in_idx))
	if not ring_too:
		return
	if _ring_water != null and is_instance_valid(_ring_water):
		_ring_water.free()
	var ring := PackedInt32Array(_t.out_idx)
	for i in range(_t.in_idx.size(), _t.board_tris.size()):
		ring.append(_t.board_tris[i])
	_ring_water = _water_node(parent, "BrookRing", StreamWater.build_mesh(land.brook, _t.vx, _t.vz, _t.vh, ring))


func _water_node(parent: Node3D, nm: String, m: ArrayMesh) -> MeshInstance3D:
	if m == null:
		return null
	var mi := MeshInstance3D.new()
	mi.name = nm
	mi.mesh = m
	mi.material_override = _water_mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.add_to_group(Terrain.WATER_GROUP)  # 하늘빛과 해는 world.gd 의 set_time 이 넣음
	parent.add_child(mi)
	return mi


## 이웃(G6)의 물고기가 물빛을 읽게 꽂음. 이웃 쪽 ActorLand 가 늦게 서면 process 에서 다시 해 봄
func _plug_fish() -> void:
	if _world == null or not _world.is_inside_tree():
		return
	var ar := _world.get_tree().get_first_node_in_group("actors_root")
	if ar == null:
		return
	var al = ar.get("land")
	if al != null and al.get("fish_look_fn") != null and not (al.fish_look_fn as Callable).is_valid():
		al.fish_look_fn = fish_look


func cells_changed(_world2: Node3D, parent: Node3D, _keys: PackedStringArray) -> void:
	_rebuild_water(parent, false)  # 둘레의 물은 칸과 상관없음


var _plug_t := 0.0


func process(world: Node3D, _parent: Node3D, dt: float) -> void:
	_plug_t -= dt
	if _plug_t <= 0.0:
		_plug_t = 1.0
		_plug_fish()
	if _petals == null or not is_instance_valid(_petals):
		return
	_petals.visible = str(world.get("mode")) == "walk"
	# 둘레의 냇물은 걷는 화면에서만(가꾸는 화면은 판만 흙 덩어리로 보임, 그래픽 올리기 7)
	if _ring_water != null and is_instance_valid(_ring_water):
		_ring_water.visible = _petals.visible
	if _petals.visible:
		_petals.step(dt)


# ---------------------------------------------------------------- 흩뿌림

func props() -> Dictionary:
	return StreamScatter.props()


func _sc(s: Scatter) -> StreamScatter:
	if _scatter == null:
		# 땅의 메서드를 바로 넘김(람다는 이 구역을 쥐어 구역과 흩뿌림이 서로 붙드는 고리가 됨)
		_scatter = StreamScatter.new(land, _t.sample_u, s.density)
	_scatter.density = s.density
	return _scatter


func board_cell(s: Scatter, key: String) -> Array:
	var sc := _sc(s)
	var it = _t.items.get(key, {})
	var list := sc.board_cell(key, _t.tiles.get(key, "bank"), it if it is Dictionary else {})
	s.board_solids[key] = sc.solids.get(key, [])
	if sc.perches.has(key):
		s.perches[key] = sc.perches[key]
	else:
		s.perches.erase(key)
	return list


func field_cell(s: Scatter, key: String, bag: Dictionary) -> void:
	var sc := _sc(s)
	s.bag_add(bag, sc.field_cell(key))
	for v in sc.solids.get(key, []):
		s.ring_solids.append(v)
	if sc.perches.has(key):
		s.perches[key] = sc.perches[key]
	sc.solids.erase(key)


func extras(s: Scatter, bag: Dictionary) -> void:
	var sc := _sc(s)
	s.bag_add(bag, sc.extras())
	for v in sc.solids.get("ring", []):
		s.ring_solids.append(v)
	sc.solids.erase("ring")
