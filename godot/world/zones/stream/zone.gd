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


## 노출을 조금 내림(GD-0 look-soft. 그늘이 밝아진 뒤 둔치의 새 풀빛이 고르게 밝아 옅게 떴음)
func env_values() -> Dictionary:
	var e := super()
	e["exposure"] = 0.94
	# 촘촘한 질감(GD-46 세 구역): 지평선의 큰 뭉게구름 띠(sky.gdshader 의 bank_amt), 먼 산이 겹마다 푸르게 흐려짐(far_land 의 air_*).
	# 봄이라 산의 눈은 없음(mtn_snow_k 0, 또렷한 봉우리 눈 mtn_crisp 도 끔). 빛깔은 들녘보다 덜 짙게(봄의 연한 빛)
	e["cloud_bank"] = 1.0
	e["air_blue"] = 0.8
	e["air_boost"] = 0.45
	e["air_near"] = 26.0
	e["mtn_snow_k"] = 0.0
	e["sat"] = 1.08
	e["curve"] = 0.3
	return e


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
	var g: float = FIELD_GRASS.get(land.fo_kind, 0.9) * (1.0 - 0.75 * land.fo_path)
	t.fo_c = _dress(land.fo_c, g, x, z)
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
	v.sb = -1.0
	# 풀이 덮는 정도는 칸마다(이웃 칸과 둥글게 섞음). 판 밖과 닿는 곳은 둘레의 셈
	var rr := WorldHex.R * 0.42
	var g := 0.0
	var have_out := false
	var out_g := 0.0
	for d in _disc:
		var cell = _grass.get(WorldHex.at(x + d.x * rr, z + d.y * rr))
		if cell == null:
			if not have_out:
				land.field_at(x, z)
				out_g = FIELD_GRASS.get(land.fo_kind, 0.9) * (1.0 - 0.75 * land.fo_path)
				have_out = true
			g += out_g
		else:
			g += float(cell)
	v.c = _dress(r[1], g / float(_disc.size()), x, z)


func board_hook_wide() -> bool:
	return true


var _grass := {}
var _disc: Array[Vector2] = []


func board_begin(t: Terrain) -> void:
	_grass.clear()
	for k in t.tiles:
		_grass[WorldHex.parse(k)] = float(StreamLooks.LOOKS.get(t.tiles[k], StreamLooks.LOOKS["bank"]).get("grass", 0.9))
	if _disc.is_empty():
		_disc.append(Vector2.ZERO)
		for i in 6:
			_disc.append(Vector2.from_angle(TAU * i / 6.0) * 0.5)
		for i in 6:
			_disc.append(Vector2.from_angle(TAU * (i + 0.5) / 6.0))


# ---------------------------------------------------------------- 땅의 바닥 (GD-0 세 구역의 땅)

## 둘레의 한 자리가 무엇이냐(StreamLand.fo_kind)에 따라 풀이 덮는 정도(꼭짓점 알파). 길(fo_path)은 덜 덮음
const FIELD_GRASS := {"meadow": 0.92, "levee": 0.86, "gravel": 0.04, "river": 0.0, "barley": 0.5, "tilled": 0.14, "flood": 0.14}
## 물가의 젖은 흙과 자갈(sRGB)
const WET_SOIL := Color("5e5140")
const SHORE_GRAVEL := Color("b4a68e")


func keep_alpha() -> bool:
	return true


## 물가를 풀어 줌: 물줄기 가장자리에서 0.3 땅 단위(0.8m) 안쪽은 젖은 흙, 군데군데 자갈밭, 그 사이 물가 풀.
## 가장자리의 폭을 잡음으로 흔들어 곧은 띠가 아니게 함. 높이와 물(걷는 규칙)은 그대로이고 빛깔과 풀이 덮는 정도만 바꿈.
## 들의 풀밭에는 군데군데 풀이 성긴 자리(흙이 비침)를 둠
func _dress(c: Color, grass: float, x: float, z: float) -> Color:
	var b := land.brook.at(x, z)
	var e: float = float(b.ad) - float(b.hw)
	var out := c
	var g := grass
	if e < 0.6:
		var wob := (WorldNoise.vnoise(x * 3.3 + 1.0, z * 3.3) - 0.5) * 0.3 + (WorldNoise.vnoise(x * 9.0, z * 9.0 + 4.0) - 0.5) * 0.08
		var band := 1.0 - WorldNoise.sstep(0.02, 0.42, e + wob)
		var stones := StreamLand.shore_stones(x, z)
		var wet := 1.0 - WorldNoise.sstep(-0.03, 0.16, e + wob * 0.6)
		if e >= 0.0:
			out = out.lerp(SHORE_GRAVEL, band * stones * 0.8)
			out = out.lerp(WET_SOIL, wet * (1.0 - stones) * 0.6)
			g *= 1.0 - band * (0.4 + 0.6 * stones)
		else:
			# 물에 잠긴 물가: 자갈밭이 얕은 물 속으로 이어져 물가의 선이 굽이지게 보임
			var shallow := 1.0 - WorldNoise.sstep(0.0, 0.14, -e - wob * 0.4)
			out = out.lerp(SHORE_GRAVEL * 0.82, stones * shallow * 0.7)
			g = 0.0
	var bald := WorldNoise.sstep(0.58, 0.78, WorldNoise.fbm(x * 1.1 + 9.0, z * 1.1 + 2.0))
	g *= 1.0 - 0.35 * bald * WorldNoise.sstep(0.3, 0.6, grass)
	out.a = clampf(g, 0.0, 1.0)
	return out


## 풀밭은 들녘의 풀 깔개를 봄 풀빛으로(thatch), 물가의 자갈과 들꽃 무리(zone_floor 2, bloom). 너른 들은 먼 들 셰이더 그대로
## GD-0 look-soft: 풀 깔개를 덜 누렇게(tone1 1.1, 1.06, 0.72 에서)와 결의 대비를 낮춰(0.62~1.26 에서) 융단처럼 고르게
func terrain_params(_t2: Terrain) -> Dictionary:
	return {"ruts": 0.0, "thatch": 1.0, "plain_ground": false, "straw_lite": 0.0, "zone_floor": 2.0, "bloom": 1.0,
		"thatch_tone0": Vector3(0.84, 0.99, 0.8), "thatch_tone1": Vector3(1.02, 1.07, 0.74), "thatch_lo": 0.7, "thatch_hi": 1.2,
		# 촘촘한 질감(GD-46 세 구역): 가까운 땅에 봄 풀 포기(짙은 풀빛, 새 연두, 지난해의 마른 풀), 그 사이의 젖은 흙,
		# 물가와 냇바닥의 냇돌 자갈, 물에 닿는 젖은 띠, 둑 비탈의 흙(terrain_body 의 rich_*). 폰 낮음은 world.gd 가 끔
		"rich_ground": 1.0, "rich_stream": 1.0, "rich_soil_pow": 0.7, "rich_soil_tone": Vector3(0.95, 0.82, 0.66),
		"rich_tuft_dark": Vector3(0.66, 0.78, 0.6), "rich_tuft_light": Vector3(0.95, 1.05, 0.55), "rich_tuft_pale": Vector3(1.12, 1.0, 0.72),
		"rich_soil_mix": 0.2, "rich_soil_dark": 0.82, "rich_blade": Vector2(0.8, 1.22), "rich_foot": 0.3, "rich_tuft_k": 0.5}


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
	var wt: Dictionary = world.get("wt") if world.get("wt") is Dictionary else {}
	_water_mat = StreamWater.material(str(world.get("tier")) != "phone_low", bool(wt.get("rich", false)))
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
	# 둘레의 냇물은 두 화면 모두 보임(GD-0 가꾸는 화면도 넓은 땅 위의 가꿀 구역)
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
	_scatter.cover = s.cover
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
