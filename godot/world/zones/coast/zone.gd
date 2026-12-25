class_name CoastZone
extends WorldZone
## 가을 바닷가(구역 id "coast"). 약속(world/world_zone.gd)을 따름. 계획은 계획.md.
## 서쪽이 바다. 판에서 서쪽으로 모래밭, 갯벌, 갯골 둘, 먼바다. 동쪽은 풀 덮인 갯벌 둑과 그 뒤 간척지.
## 물은 땅의 기본 물이 아니라 TideWater(물때에 따라 오르내림). 물때는 tide.gd.
## 웹 판 world3d.js 의 layoutField/fieldAt/genCell/genFieldCell/genFieldExtras 의 coast 몫, visuals.js 의 coast 칸 표를 옮김.

const U := Terrain.U
const DIR := "res://assets/props/coast/"
const FIELD_DIR := "res://assets/props/field/"

## 하루의 빛(가을). 들녘의 마디에서 하늘, 안개, 해 질 녘을 그림 방향 가을 바닷가 빛깔표로 옮김:
## 하늘 위 A9B9D2, 아래 F2CFA6, 안개 EAD3B9(낮)과 E6AD8E(해 질 녘), 그늘 6E6489. 해 질 녘이 길고 분홍
const KEYS := [
	{"t": 0.00, "el": 0.13, "az": -2.5, "sun": "ffc9a6", "si": 1.52, "amb": "857aa8", "ae": 0.55, "top": "98a8cc", "hor": "f2c7aa", "fog": "e3c8b8", "glow": 0.7, "cl": "ffe2d0", "cs": "a39ab5", "stars": 0.15, "ex": 1.0},
	{"t": 0.15, "el": 0.30, "az": -2.9, "sun": "ffe0c0", "si": 1.92, "amb": "8982ac", "ae": 0.62, "top": "a9b9d2", "hor": "f2cfa6", "fog": "ead3b9", "glow": 0.5, "cl": "fff6ec", "cs": "c0bacd", "stars": 0.0, "ex": 1.0},
	{"t": 0.40, "el": 0.46, "az": -3.5, "sun": "ffe9d2", "si": 2.08, "amb": "8b83ac", "ae": 0.64, "top": "a9b9d2", "hor": "f2cfa6", "fog": "ead3b9", "glow": 0.4, "cl": "fff8f0", "cs": "c4bfd0", "stars": 0.0, "ex": 1.0},
	{"t": 0.62, "el": 0.28, "az": -4.2, "sun": "ffdab4", "si": 1.95, "amb": "857caa", "ae": 0.62, "top": "a6b4d0", "hor": "f3caa0", "fog": "e8c8ae", "glow": 0.6, "cl": "fff0e0", "cs": "c2b6cb", "stars": 0.0, "ex": 1.0},
	{"t": 0.74, "el": 0.12, "az": -4.6, "sun": "ffbf94", "si": 2.08, "amb": "8478a4", "ae": 0.62, "top": "9fa2c8", "hor": "f2b898", "fog": "e6ad8e", "glow": 0.95, "cl": "ffd0b4", "cs": "a58db0", "stars": 0.0, "ex": 1.0},
	# 해 질 녘 끝(0.78): 해가 지평선에 닿는 때. 해 질 녘(살구)에서 밤(남보라)으로 곧장 섞으면 사이가 붉은 연보라가 되어 하나 넣음. 들녘에서 고른 값(12월 8일)이 해 질 녘과 밤의 가운데에서 벗어난 만큼을 이 구역의 가운데에 더함
	{"t": 0.78, "el": 0.0, "az": -4.6, "sun": "e0b1b8", "si": 0.35, "amb": "746c9b", "ae": 0.58, "top": "5b5a8a", "hor": "a989a3", "fog": "9c879e", "glow": 0.55, "cl": "c0a4be", "cs": "625d87", "stars": 0.2, "ex": 1.06, "acc_warm": 0.5},
	{"t": 0.82, "el": 0.42, "az": -1.2, "sun": "a8b8ea", "si": 0.67, "amb": "5a5c8c", "ae": 0.55, "top": "28305a", "hor": "4b4d78", "fog": "3e4268", "glow": 0.25, "cl": "5f6390", "cs": "3c3f66", "stars": 0.8, "ex": 1.15},
	{"t": 1.00, "el": 0.55, "az": -1.8, "sun": "a0b2e6", "si": 0.61, "amb": "4f5284", "ae": 0.5, "top": "1f2650", "hor": "3d406a", "fog": "353a60", "glow": 0.2, "cl": "4f5482", "cs": "33375e", "stars": 1.0, "ex": 1.15},
]

## 칸 생김새(규칙에 없는 것). 높이는 Content.vis_h. veg 는 board_cell 이 읽는 이름. 빛깔은 빛깔표 안으로
## 땅 셰이더가 꼭짓점 빛깔의 밝기로 칸 종류를 가르니(모래 0.78 위, 섞인 바닥 0.6~0.68, 펄 0.5 아래) 빛깔을 바꿀 때 이 띠를 지킴.
## GD-0 look-soft: 펄은 붉은 갈색(7e6b5c)에서 서늘하고 어두운 회갈색으로, 모래와 언덕은 조금 더 노랗고 밝게. 칸끼리 더 갈리게
const LOOKS := {
	"mud": {"c": "6f6659", "veg": "mud", "snow": -1.0},
	"mixed": {"c": "b5a184", "veg": "mixed", "snow": -1.0},
	"sand": {"c": "e8d2a0", "veg": "sand", "snow": -1.0},
	"channel": {"c": "5f7476", "veg": "", "snow": -1.0},
	"creek": {"c": "5f7476", "veg": "", "snow": -1.0},
	"dune": {"c": "efdfae", "veg": "dune", "snow": -1.0, "rough": 0.1},
	"farmflat": {"c": "7a8584", "veg": "farmflat", "snow": -1.0},
	"saltpan": {"c": "dcdedb", "veg": "", "snow": -1.0},
}

## 이름 -> 멀리서 끄는 거리의 갈래, 그림자, 자리. 이 구역의 물건은 DIR, 들녘에서 가져다 쓰는 것은 FIELD_DIR
const PROPS := {
	"saltwort": {"vis": "small", "shadow": false},
	"saltwort_b": {"vis": "small", "shadow": false},
	"saltwort_c": {"vis": "small", "shadow": false},
	"saltwort_mat": {"vis": "small", "shadow": false},
	"glasswort": {"vis": "small", "shadow": false},
	"glasswort_b": {"vis": "small", "shadow": false},
	"sea_aster": {"vis": "small", "shadow": false},
	"dune_grass": {"vis": "small", "shadow": false},
	"crab_hole": {"vis": "small", "shadow": false},
	"crab_hole_b": {"vis": "small", "shadow": false},
	"crab_hole_c": {"vis": "small", "shadow": false},
	"coast_reed": {"vis": "mid", "shadow": true},
	"mud_stakes": {"vis": "mid", "shadow": true},
	"net_floats": {"vis": "mid", "shadow": true},
	"salt_pile": {"vis": "mid", "shadow": true},
	"sand_fence": {"vis": "mid", "shadow": true},
	"mud_sled": {"vis": "mid", "shadow": true},
	"farm_frame": {"vis": "big", "shadow": true},
	"sea_rock": {"vis": "big", "shadow": true},
	"seal_rock": {"vis": "big", "shadow": true},
	"black_pine": {"vis": "big", "shadow": true},
	"black_pine_far": {"vis": "far", "shadow": false, "path": DIR + "black_pine.glb"},
	"grass_tuft": {"vis": "small", "shadow": false, "path": FIELD_DIR + "grass_tuft.glb"},
	"stone_small": {"vis": "small", "shadow": false, "path": FIELD_DIR + "stone_small.glb"},
	"bird_hide": {"vis": "big", "shadow": true, "path": FIELD_DIR + "bird_hide.glb"},
	"farm_hut": {"vis": "big", "shadow": true, "path": FIELD_DIR + "farm_hut.glb"},
}

## 갯골과 바다의 물빛. GD-0 look-soft: 하늘빛 청록(6c97a2)에서 탁한 갯물의 청록으로(더 회색이면 가꾸는 화면에서 갯골 칸이 덜 읽힘)
const C_DEEP := Color("4c787a")

var _p := {}                  # 둘레 셈에 넘기는 판(CoastField)
var _tide: TideWater
var _far: CoastFar
var _cam: MudCam
var _traces: CrabTraces
var _last_level := 1e9
var _last_walk := false
var _tend_rings: Variant = null   # 물 면에 옮겨 넣은 칸 겹 수(가꾸는 화면의 금)
## 시험과 그림 찍기가 물높이를 붙박는 값(땅 단위). NAN 이면 Tide.level_now()
var fixed_level := NAN
## G6이 읽는 자리(미터): 칸 열쇠 -> 게 구멍 자리 목록. board_cell 이 채움
var crab_holes := {}
## 물범이 눕는 바위 자리(미터)와 바라볼 방향(라디안)
var seal_spots: Array[Vector3] = []
## 물범 바위의 놓인 자리(미터)와 겉 모양. rock_top 이 씀
var _seal_rocks: Array[Transform3D] = []
var _seal_rock_tris: TriangleMesh
## 물범이 눕는 자리: 바위 가운데에서 평평한 윗면의 가운데까지(바위의 긴 쪽 x, 짧은 쪽 z. 미터)
const SEAL_LIE := Vector3(0.12, 0.0, 0.12)


func light_keys() -> Array:
	return KEYS


func env_values() -> Dictionary:
	# GD-0 look-soft: 가을 낮은 해의 따뜻한 빛과 젖은 펄의 윤기가 살게 부드러운 빛을 6할만, 빛깔 곡선 0.3(공통 0.2)으로 대비를 조금 세움.
	# 땅 빛깔을 서로 더 갈라 채도가 오른 만큼 화면 채도 0.92배, 그만큼 어두워진 것을 노출 1.05배로
	# 촘촘한 질감(GD-46 세 구역): 지평선의 큰 뭉게구름 띠(sky.gdshader 의 bank_amt). 먼 섬은 CoastFar 가 따로 지어 공기 원근 값(air_*)을 받지 않음
	# 띠는 0.67 바퀴 돌림(cloud_turn): 구운 그림의 가파른 덩이 옆면 두 곳이 바다 쪽(서쪽) 지평선에 오지 않게
	return {"walk_fog": 0.0028, "tend_fog": 0.0012, "exposure": 1.05, "soft": 0.6, "curve": 0.3, "sat": 0.92, "cloud_bank": 1.0, "cloud_turn": 0.67}


func looks() -> Dictionary:
	return LOOKS


func fallback_look() -> String:
	return "sand"


func colors() -> Dictionary:
	return {"snow": Color("f0ebe3"), "bund": Color("c9bd91"), "far": CoastField.C_FAR}


func plain_color() -> Color:
	return CoastField.C_FAR


## 먼 산은 코스트팔(CoastFar)이 바다 쪽을 빼고 따로 지음
func ridges() -> Array:
	return []


func props() -> Dictionary:
	var out := {}
	for nm in PROPS:
		var p: Dictionary = PROPS[nm].duplicate()
		if not p.has("path"):
			p["path"] = DIR + nm + ".glb"
		out[nm] = p
	return out


# ---------------------------------------------------------------- 땅

func layout(t: Terrain) -> void:
	t.view_a = 2.9
	# 가꾸는 화면에서 둘레가 안개로 사라지는 거리를 넓힘: 서쪽 바다가 보이도록
	t.fade0 = t.zone_r * 1.5
	t.fade1 = t.zone_r * 2.4
	t.hides = CoastField.hides(t.zone_r)
	_p = {
		"zr": t.zone_r, "field_r": t.field_r, "r_in": t.r_in, "base_h": t.base_h, "base_c": t.base_c, "wl": t.wl,
		"und": Callable(t, "und"),
	}


func field_at(t: Terrain, x: float, z: float) -> void:
	if _p.is_empty():
		layout(t)
	var o := CoastField.at(_p, x, z)
	t.fo_h = o["h"]
	t.fo_c = o["c"]
	t.fo_snow = 0.0
	t.fo_path = o["path"]
	t.fo_kind = o["kind"]


func far_y(t: Terrain, x: float, z: float, d: float) -> float:
	if _p.is_empty():
		layout(t)
	return CoastField.far_y(_p, x, z, d)


func terrain_shader() -> Shader:
	return preload("res://world/zones/coast/coast_terrain.gdshader")


## 촘촘한 질감(GD-46 세 구역): 가까운 땅의 모래(층 14)와 펄(층 15). 폰 낮음은 world.gd 가 rich_ground 를 끔
func terrain_params(_t: Terrain) -> Dictionary:
	return {"rich_ground": 1.0}


# ---------------------------------------------------------------- 물

func replaces_water() -> bool:
	return true


## 지금의 물높이(땅 단위): 물때
func water_level(_t: Terrain) -> float:
	return fixed_level if not is_nan(fixed_level) else Tide.level_now()


func water_at(t: Terrain, x: float, z: float) -> Dictionary:
	var lv := water_level(t)
	var bed := t.sample_u(x, z)
	return {"level": lv, "bed": bed, "depth": maxf(lv - bed, 0.0), "color": C_DEEP}


## 깊은 물(갯골과 바다)에는 못 들어가고, 얕은 물은 천천히 걸음
func walk_pace(t: Terrain, x: float, z: float) -> float:
	var depth := water_level(t) - t.sample_u(x, z)
	if depth > 0.1:
		return 0.0
	if depth > 0.03:
		return 0.6
	return 1.0


func build_extra(world: Node3D, parent: Node3D) -> void:
	var t: Terrain = world.terrain
	_last_level = 1e9
	_tide = TideWater.new()
	parent.add_child(_tide)
	var xd0 := t.zone_r + 1.6
	var x_max := (xd0 + 0.3 + 0.25) * U
	var edge := (t.r_in + 2.0) * U
	var fr := (t.field_r + 0.6) * U
	var clip := func(x: float, z: float) -> bool:
		return x * x + z * z < fr * fr or x < -0.55 * edge
	_tide.build(func(x: float, z: float) -> float: return t.height_at(x, z), -edge, x_max, edge, 1.35, clip)
	_tide.set_colors(C_DEEP, Color(0.80, 0.84, 0.90))
	# 가꾸는 화면은 판만 흙 덩어리로 보이므로 바다도 판 안만 그림(그래픽 올리기 7)
	var tm := _tide.material_override as ShaderMaterial
	tm.set_shader_parameter("cut_rings", float(t.rings))
	tm.set_shader_parameter("cut_unit", U)
	# 촘촘한 질감(GD-46 세 구역): 잔물결 층(12)을 뭍 쪽으로 흘림. 폰 낮음은 끔(품질 단계의 rich)
	var wt: Dictionary = world.get("wt") if world.get("wt") is Dictionary else {}
	if bool(wt.get("rich", false)):
		tm.set_shader_parameter("rich_on", 1.0)
		tm.set_shader_parameter("rich_alb", PropLook.RICH_ALB)
		tm.set_shader_parameter("rich_nrm", PropLook.RICH_NRM)
	_far = CoastFar.new()
	_far.name = "CoastFar"
	parent.add_child(_far)
	_far.build(t)
	_cam = MudCam.new()
	parent.add_child(_cam)
	_cam.build(world, CoastField.mud_cam(t.zone_r) * U)
	_traces = CrabTraces.new()
	parent.add_child(_traces)
	_apply(world, true)


func cells_changed(world: Node3D, _parent: Node3D, _keys: PackedStringArray) -> void:
	if _tide != null:
		_tide.refresh_ground()
		_apply(world, true)


func time_changed(world: Node3D, parent: Node3D, t: float) -> void:
	if _tide != null:
		# 하늘빛에 맞춰 물이 하늘빛을 섞음
		var k: Dictionary = world.keys_now
		if k.has("hor"):
			_tide.set_colors(C_DEEP, (k["hor"] as Color).lerp(k["top"], 0.4))


func process(world: Node3D, _parent: Node3D, _dt: float) -> void:
	_apply(world, false)
	if _cam != null:
		_cam.update(world)
	if _traces != null:
		_traces.update(world)


## 갯벌 카메라의 자리(미터)
func mud_cam_m() -> Vector2:
	return _cam.spot if _cam != null else Vector2.INF


## 갯벌 카메라 자리에 서 있으면 "mud_cam"(world.hide_at 이 탐조대 다음에 물음)
func watch_spot_at(_world: Node3D, x: float, z: float) -> String:
	return "mud_cam" if _cam != null and _cam.at(x, z) else ""


## 물높이와 땅의 젖은 정도, 먼 풍경의 보임을 맞춤
func _apply(world: Node3D, force: bool) -> void:
	if _tide == null:
		return
	var t: Terrain = world.terrain
	var lv := water_level(t)
	if force or absf(lv - _last_level) > 0.0002:
		_last_level = lv
		_tide.set_level(lv)
		t.material.set_shader_parameter("water_level", lv * U)
	var walk: bool = world.mode == "walk"
	if _far != null and (force or walk != _last_walk):
		# 먼 바다와 갯벌은 두 화면 모두 보임(GD-0 가꾸는 화면도 넓은 땅 위의 가꿀 구역). 판 밖 바다를 잘라 내던 cut_on 은 끔
		_far.visible = true
		(_tide.material_override as ShaderMaterial).set_shader_parameter("cut_on", 0.0)
	# 가꾸는 화면의 값은 world.gd 가 땅 재질에 넣은 뒤에 옮김(처음 지을 때는 아직 없음. 칸 겹 수가 바뀌어도 다시)
	var zr: Variant = t.material.get_shader_parameter("zone_rings")
	if force or walk != _last_walk or zr != _tend_rings:
		_tend_rings = zr
		_tend_lines(t)
	_last_walk = walk


## 가꾸는 화면의 칸 금과 테두리 값을 땅 재질에서 물 면 재질로 옮김. 물에 잠긴 칸의 금은 물 면이 그음(GD-0)
func _tend_lines(t: Terrain) -> void:
	var tm := _tide.material_override as ShaderMaterial
	tm.set_shader_parameter("tend_lines", 1.0)
	for k in TEND_KEYS:
		var v: Variant = t.material.get_shader_parameter(k)
		if v != null:
			tm.set_shader_parameter(k, v)


const TEND_KEYS := ["zone_rings", "hex_r", "tl_line", "tl_rim", "tl_line_w", "tl_rim_w", "tl_out_dim", "tl_out_desat",
	"tl_out_ramp", "tl_glow", "tl_glow_w"]


# ---------------------------------------------------------------- 흩뿌림

func _sink(s: Scatter, p: Vector2) -> float:
	return s.h_at(p) - 0.004


## 같은 물건의 여러 꼴(12월 7일 모형 다시 만들기) 가운데 하나. 칸마다의 씨앗 난수로 골라 다시 열어도 같은 자리에 같은 꼴
const SALTWORTS := ["saltwort", "saltwort_b", "saltwort_c"]
const GLASSWORTS := ["glasswort", "glasswort_b"]
const CRAB_HOLES := ["crab_hole", "crab_hole_b", "crab_hole_c"]


static func _pick(r: WorldNoise.NoiseRng, names: Array) -> String:
	return names[mini(int(r.next() * names.size()), names.size() - 1)]


## 칠면초 무리: 낮은 무더기(saltwort_mat)를 바닥에 촘촘히 깔고 그 사이에 떨기를 세움. 갯벌이 붉게 덮인 모습(실제 칠면초는 무릎 아래의 낮은 풀)
## p 둘레 r_u(땅 단위) 안에 무더기 mats 개, 떨기 tufts 개
func _saltwort_patch(s: Scatter, list: Array, r: WorldNoise.NoiseRng, p: Vector2, r_u: float, mats: int, tufts: int) -> void:
	for i in mats + tufts:
		var a := r.next() * TAU
		var d := sqrt(r.next()) * r_u
		var q := p + Vector2(cos(a), sin(a)) * d
		var tint := Color(0.94 + r.next() * 0.12, 0.92 + r.next() * 0.08, 0.95)
		if i < mats:
			var ms := 1.0 + r.next() * 0.5
			s.put(list, "saltwort_mat", q.x, _sink(s, q), q.y, r.next() * TAU, Vector3(ms, ms * (0.8 + r.next() * 0.4), ms), tint)
		else:
			var sc := 1.2 + r.next() * 0.8
			s.put(list, _pick(r, SALTWORTS), q.x, _sink(s, q), q.y, r.next() * TAU, Vector3(sc, sc * (0.8 + r.next() * 0.4), sc), tint)


func board_cell(s: Scatter, key: String) -> Array:
	var list := []
	var tile: String = s.terrain.tiles.get(key, "mixed")
	var veg: String = str(s.terrain.look(tile).get("veg", ""))
	var r := WorldNoise.NoiseRng.new(WorldNoise.hash_str(key) * 31 + 5)
	var d := s.density
	var c := WorldHex.center_k(key)
	var solids: Array[Vector3] = []
	var holes: Array[Vector3] = []
	match veg:
		"mud":
			for i in roundi(7 * d):
				_saltwort_patch(s, list, r, s.rnd_in(key, r, 0.08), 0.17, 5, 3)
			for i in 3:
				var p := s.rnd_in(key, r, 0.12)
				var hs := 1.2 + r.next() * 0.4
				s.put(list, _pick(r, CRAB_HOLES), p.x, _sink(s, p), p.y, r.next() * TAU, Vector3(hs, hs, hs))
				holes.append(Vector3(p.x * U, s.h_at(p) * U, p.y * U))
			if r.next() < 0.4:
				var p := s.rnd_in(key, r, 0.2)
				s.put(list, _pick(r, GLASSWORTS), p.x, _sink(s, p), p.y, r.next() * TAU, Vector3.ONE * (1.2 + r.next() * 0.8))
		"mixed":
			for i in roundi(4 * d):
				s.stone(list, s.rnd_in(key, r, 0.08), r, 0.6)
			for i in 1:
				var p := s.rnd_in(key, r, 0.12)
				var hs := 1.1 + r.next() * 0.3
				s.put(list, _pick(r, CRAB_HOLES), p.x, _sink(s, p), p.y, r.next() * TAU, Vector3(hs, hs, hs))
				holes.append(Vector3(p.x * U, s.h_at(p) * U, p.y * U))
			if r.next() < 0.5:
				var p := s.rnd_in(key, r, 0.2)
				s.put(list, _pick(r, GLASSWORTS), p.x, _sink(s, p), p.y, r.next() * TAU, Vector3.ONE * (1.2 + r.next() * 0.8))
		"sand":
			for i in roundi(3 * d):
				var p := s.rnd_in(key, r)
				var sc := 1.3 + r.next() * 0.7
				s.put(list, "dune_grass", p.x, _sink(s, p), p.y, r.next() * TAU, Vector3(sc, sc, sc))
			for i in 2:
				var p := s.rnd_in(key, r, 0.12)
				var hs := 1.0 + r.next() * 0.3
				s.put(list, _pick(r, CRAB_HOLES), p.x, _sink(s, p), p.y, r.next() * TAU, Vector3(hs, hs, hs))
				holes.append(Vector3(p.x * U, s.h_at(p) * U, p.y * U))
			if s.terrain.items.has(key) and s.terrain.items[key].get("sandfence", false):
				s.put(list, "sand_fence", c.x, _sink(s, c), c.y, 1.0 + r.next(), Vector3.ONE * 1.1)
		"dune":
			for i in roundi(9 * d):
				var p := s.rnd_in(key, r, 0.04)
				var sc := 1.4 + r.next() * 0.9
				s.put(list, "dune_grass", p.x, _sink(s, p), p.y, r.next() * TAU, Vector3(sc, sc * (0.9 + r.next() * 0.5), sc), Color(0.95 + r.next() * 0.1, 0.97, 0.9))
			for i in 2:
				var p := s.rnd_in(key, r, 0.15)
				var sc := 2.0 + r.next() * 1.0
				s.put(list, "sea_aster", p.x, _sink(s, p), p.y, r.next() * TAU, Vector3(sc, sc, sc))
			if s.terrain.items.has(key) and s.terrain.items[key].get("sandfence", false):
				s.put(list, "sand_fence", c.x, _sink(s, c), c.y, 0.6 + r.next(), Vector3.ONE * 1.1)
		"farmflat":
			s.put(list, "farm_frame", c.x, _sink(s, c), c.y, 0.5 * PI, Vector3.ONE * 0.9)
			solids.append(Vector3(c.x * U, c.y * U, 1.0))
			for i in 2:
				var p := s.rnd_in(key, r, 0.25)
				s.put(list, "mud_stakes", p.x, _sink(s, p), p.y, r.next() * TAU, Vector3.ONE * 0.9)
			if r.next() < 0.5:
				var p := s.rnd_in(key, r, 0.3)
				s.put(list, "net_floats", p.x, _sink(s, p), p.y, r.next() * TAU, Vector3.ONE * 0.8)
	s.board_solids[key] = solids
	s.perches[key] = []
	crab_holes[key] = holes
	return list


func field_cell(s: Scatter, key: String, bag: Dictionary) -> void:
	var c := WorldHex.center_k(key)
	var rc := c.length()
	var t := s.terrain
	if rc > t.field_r + 1.4:
		return
	var r := WorldNoise.NoiseRng.new(WorldNoise.hash_str(key) * 17 + 3)
	var zr := t.zone_r
	var dens := s.density * (1.0 - 0.6 * WorldNoise.sstep(zr + 2.0, t.field_r, rc))
	var tmp := []
	var xd := CoastField.sea_x(c.y, zr + 1.6)
	for i in roundi(10 * dens):
		var p := s.rnd_in(key, r)
		t.field_at(p.x, p.y)
		var kd := t.fo_kind
		if kd == "sand" and r.next() < 0.4:
			var sc := 1.2 + r.next() * 0.6
			s.put(tmp, "dune_grass", p.x, _sink(s, p), p.y, r.next() * TAU, Vector3(sc, sc, sc))
		elif kd == "salt":
			_saltwort_patch(s, tmp, r, p, 0.2, 5, 2)
		elif kd == "flat" and r.next() < 0.12:
			var sc3 := 1.2 + r.next() * 0.8
			s.put(tmp, _pick(r, GLASSWORTS), p.x, _sink(s, p), p.y, r.next() * TAU, Vector3(sc3, sc3, sc3))
		elif kd == "reclaim" and r.next() < 0.5:
			var rs := 0.45 + r.next() * 0.35
			s.put(tmp, "coast_reed", p.x, _sink(s, p), p.y, r.next() * TAU, Vector3(rs, rs, rs))
		elif kd == "dike" and p.x < xd - 0.15 and r.next() < 0.5:
			s.stone(tmp, p, r, 1.1)
		elif kd == "dike" and r.next() < 0.5:
			s.tuft(tmp, p, r, "dry")
	# 둑 뒤 간척지의 해송
	if rc > zr + 2.0 and c.x > xd + 2.6 and r.next() < 0.25:
		var p2 := s.rnd_in(key, r, 0.25)
		var ps := 0.85 + r.next() * 0.35
		s.put(tmp, "black_pine", p2.x, s.h_at(p2) - 0.01, p2.y, r.next() * TAU, Vector3(ps, ps, ps))
		s.ring_solids.append(Vector3(p2.x * U, p2.y * U, 0.4 * ps))
		s.perches[key] = [Vector3(p2.x * U, (s.h_at(p2) + 0.5) * U + 3.0 * ps, p2.y * U)]
	for it in tmp:
		var tr: Transform3D = it[1]
		var ch: float = float(s.props.get(it[0], {}).get("chunk", Scatter.CHUNK))
		var k := "%s|%d|%d" % [it[0], floori(tr.origin.x / ch), floori(tr.origin.z / ch)]
		if not bag.has(k):
			bag[k] = []
		bag[k].append(it)


func extras(s: Scatter, bag: Dictionary) -> void:
	var t := s.terrain
	var zr := t.zone_r
	seal_spots.clear()
	_seal_rocks.clear()
	_seal_rock_tris = (s.meshes["seal_rock"] as Mesh).generate_triangle_mesh() if s.meshes.has("seal_rock") else null
	# 먼 마을: 동쪽 들 끝에 농막 다섯 채
	var rr := WorldNoise.NoiseRng.new(77 + 5)
	var v := CoastField.village(t.field_r)
	for i in v["n"]:
		var a: float = float(v["a"]) + (rr.next() - 0.5) * 0.3
		var dd: float = float(v["r"]) + (rr.next() - 0.5) * 1.2
		var x := cos(a) * dd
		var z := sin(a) * dd
		t.field_at(x, z)
		if t.fo_kind == "sea" or t.fo_kind == "creek" or t.fo_h < t.wl + 0.02:
			continue
		s.bag_put(bag, "farm_hut", x, s.h_at(Vector2(x, z)) - 0.02, z, atan2(-x, -z) + (rr.next() - 0.5) * 0.4, Vector3.ONE * 0.9)
		s.ring_solids.append(Vector3(x * U, z * U, 1.8))
	# 탐조대 둘
	for hd in t.hides:
		s.bag_put(bag, "bird_hide", hd.x, s.h_at(hd) - 0.005, hd.y, atan2(-hd.x, -hd.y), Vector3.ONE)
	# 물범이 눕는 바위: 첫째 갯골 가의 갯벌 둘. 썰물에 드러남
	for zz: float in [-4.5, 5.5]:
		var p := Vector2(CoastField.creek_x1(zz, zr) + 0.9, zz)
		var yaw := PI * 0.5 + zz * 0.1
		s.bag_put(bag, "seal_rock", p.x, s.h_at(p) - 0.01, p.y, yaw, Vector3.ONE)
		s.ring_solids.append(Vector3(p.x * U, p.y * U, 1.3))
		var rock := Transform3D(Basis(Vector3.UP, yaw), Vector3(p.x, s.h_at(p) - 0.01, p.y) * U)
		_seal_rocks.append(rock)
		var lie := rock * SEAL_LIE
		seal_spots.append(Vector3(lie.x, lie.z, yaw + PI * 0.5))  # (x, z, 방향) 미터. 이웃(actors)이 읽는 꼴. 몸을 바위의 긴 쪽에 맞춤
	# 갯바위와 뻘배, 어구 더미
	var rs := WorldNoise.NoiseRng.new(4242)
	for i in 3:
		var p2 := Vector2(-(zr + 6.5 + rs.next() * 2.0), -7.0 + rs.next() * 14.0)
		s.bag_put(bag, "sea_rock", p2.x, s.h_at(p2) - 0.01, p2.y, rs.next() * TAU, Vector3.ONE * (0.8 + rs.next() * 0.5))
		s.ring_solids.append(Vector3(p2.x * U, p2.y * U, 0.9))
	var sl := Vector2(-(zr + 1.4), -3.2)
	s.bag_put(bag, "mud_sled", sl.x, s.h_at(sl) - 0.01, sl.y, 0.4, Vector3.ONE)
	var nf := Vector2(CoastField.sea_x(-2.0, zr + 1.6) - 0.5, -2.0)
	s.bag_put(bag, "net_floats", nf.x, s.h_at(nf) - 0.01, nf.y, 1.2, Vector3.ONE)
	# 모래밭 위 소금 더미 하나
	var sp := Vector2(zr + 0.6, 2.6)
	s.bag_put(bag, "salt_pile", sp.x, s.h_at(sp) - 0.01, sp.y, 0.8, Vector3.ONE * 0.9)


## 그 자리(미터)의 물범 바위 윗면 높이. 바위 밖이면 NAN. 이웃(ActorLand.rock_top)이 물범을 바위 위에 올릴 때 읽음
func rock_top(x: float, z: float) -> float:
	if _seal_rock_tris == null:
		return NAN
	for rock in _seal_rocks:
		if Vector2(rock.origin.x, rock.origin.z).distance_to(Vector2(x, z)) > 1.7:
			continue
		var inv := rock.affine_inverse()
		var hit := _seal_rock_tris.intersect_ray(inv * Vector3(x, rock.origin.y + 5.0, z), Vector3.DOWN)
		if not hit.is_empty():
			return (rock * (hit["position"] as Vector3)).y
	return NAN


## 들 너머의 먼 해송 숲: 동쪽(뭍)에만
func far(s: Scatter, bag: Dictionary) -> void:
	var t := s.terrain
	var r := WorldNoise.NoiseRng.new(123)
	var n := roundi(lerpf(40.0, 140.0, clampf(s.density, 0.0, 1.0)))
	var placed := 0
	var tries := 0
	while placed < n and tries < n * 8:
		tries += 1
		var a := r.next() * TAU
		if cos(a) < 0.15:
			continue
		var grove := WorldNoise.fbm(cos(a) * 2.2 + 5.0, sin(a) * 2.2 + 1.0)
		if r.next() > WorldNoise.sstep(0.35, 0.6, grove):
			continue
		var d := t.r_in + 4.0 + pow(r.next(), 0.8) * 26.0
		var x := cos(a) * d
		var z := sin(a) * d
		var ts := 0.9 + r.next() * 0.6
		var y := far_y(t, x, z, d) - 0.01
		var tone := 0.9 + r.next() * 0.2
		s.bag_put(bag, "black_pine_far", x, y, z, r.next() * TAU, Vector3(ts, ts * (0.9 + r.next() * 0.3), ts), Color(tone, tone, tone))
		placed += 1
