class_name WorldZone
extends RefCounted
## 구역 하나가 땅에 주는 것(약속). 구역 폴더의 `world/zones/<구역 id>/zone.gd`가 이것을 extends 함.
## 땅(terrain.gd), 흩뿌림(scatter.gd), 먼 땅(far_land.gd), 하늘과 빛(world.gd)은 구역마다 다른 것을 모두 여기서 물음.
## 구역 폴더가 없거나 zone.gd가 없으면 들녘(world/zones/field/zone.gd, FieldZone)으로 물러남(load_zone).
## 글은 world/zones/README.md.
##
## 자리와 높이는 모두 웹 판의 땅 단위(1 = 2.7m, Terrain.U)로 셈함. 미터로 바꾸는 것은 땅 쪽이 함.
## 빛깔은 sRGB 값(Color("cda769") 꼴)으로 줌.
## 아래 함수의 몸은 기본값이고, 구역이 고쳐 쓸 것만 다시 씀. 들녘(FieldZone)을 extends 해서 조금만 고쳐 써도 됨.

## 구역 id(웹 판과 같은 "field", "stream", "forest", "coast")
var id := "field"


## 구역 id에 맞는 구역을 만듦. 그 폴더에 zone.gd가 없으면 들녘으로 물러남
static func load_zone(zone_id: String) -> WorldZone:
	var path := "res://world/zones/%s/zone.gd" % zone_id
	var z: WorldZone = null
	if ResourceLoader.exists(path):
		var scr := load(path) as GDScript
		if scr != null and scr.can_instantiate():
			z = scr.new() as WorldZone
	if z == null:
		z = (load("res://world/zones/field/zone.gd") as GDScript).new()
		z.fallback_from = zone_id
	z.id = zone_id
	return z


## 들녘으로 물러났을 때 원래 묻던 구역 id(물러나지 않았으면 "")
var fallback_from := ""


# ---------------------------------------------------------------- 하늘과 빛

## 하루의 빛 마디들(LightKeys.at 이 섞음). 꼴은 world/zones/field/zone.gd 의 KEYS 를 봄
func light_keys() -> Array:
	return []


## 안개와 밝기. walk_fog, tend_fog: 안개 짙기(미터당). 웹 판 ZCFG 의 exposure 는 exposure
## exposure: 노출에 곱함. sat: 화면의 채도에 곱함(없으면 1). soft: 부드러운 빛(WorldRoot.GRADE 의 amb_sky, amb, sun)을 거는 몫(없으면 1). curve: 빛깔 곡선의 S(없으면 GRADE 의 curve)
func env_values() -> Dictionary:
	return {"walk_fog": 0.0033, "tend_fog": 0.0012, "exposure": 1.0}


# ---------------------------------------------------------------- 칸의 생김새

## 칸 id -> {c 흙빛(sRGB 글), veg 자라는 것, snow 눈이 쌓이는 정도, rough 울퉁불퉁함}. 높이(h)는 두지 않음(Content.vis_h)
func looks() -> Dictionary:
	return {}


## 표에 없는 칸이 쓸 생김새의 칸 id
func fallback_look() -> String:
	return "grass"


# ---------------------------------------------------------------- 땅

## 땅의 빛깔 가운데 셈에 쓰는 것: snow 눈, bund 판의 논둑(이웃 칸이 논일 때), far 들의 끝과 먼 들
func colors() -> Dictionary:
	return {"snow": Color("f0ebe3"), "bund": Color("b8a676"), "far": Color("c6ae78")}


## 둘레의 들을 놓음. t.view_a(구역이 바라보는 쪽)와 t.hides(탐조대 자리, 땅 단위)를 정함. 길 같은 구역만의 값은 구역에 둠
func layout(t: Terrain) -> void:
	t.view_a = 0.0
	t.hides = []


## 둘레의 들 한 자리(웹 판 fieldAt 의 그 구역 몫). t.fo_h(높이), t.fo_c(빛깔), t.fo_snow(눈 정도), t.fo_path(길 0~1), t.fo_kind(무엇인지),
## t.fo_fk(숲 밀도 0~1, 웹 판 fk)를 채움
func field_at(t: Terrain, x: float, z: float) -> void:
	var r := sqrt(x * x + z * z)
	var fade := WorldNoise.sstep(t.field_r + 1.9, t.field_r + 0.3, r)
	t.fo_h = lerpf(far_y(t, x, z, maxf(r, t.r_in)) + 0.006, maxf(t.base_h + t.und(x, z, r), t.wl + 0.03), fade)
	t.fo_c = t.base_c.lerp(colors()["far"], 1.0 - fade)
	t.fo_snow = t.base_snow
	t.fo_path = 0.0
	t.fo_kind = "plain"
	t.fo_fk = 0.0


## 들 너머 너른 들의 높이(웹 판 farY)
func far_y(t: Terrain, x: float, z: float, d: float) -> float:
	return t.base_h - 0.012 + (WorldNoise.fbm(x * 0.15 + 2.0, z * 0.15) - 0.5) * 0.3 * WorldNoise.sstep(t.r_in + 1.0, t.r_in + 8.0, d)


## 참이면 판의 꼭짓점마다 board_vertex 를 부름(판을 지나는 냇물처럼 칸 높이를 고칠 때)
func has_board_hook() -> bool:
	return false


## 판 꼭짓점 하나를 고침(칸 셈 뒤, 눈 셈 앞). v: {"h": 높이, "c": 빛깔(sRGB), "sb": 눈이 쌓이는 정도}. 고친 값을 v 에 다시 넣음
## 빛깔의 알파는 땅 셰이더가 쓸 수 있음(들녘: 풀이 덮는 정도). 기본은 1
func board_vertex(_t: Terrain, _x: float, _z: float, _v: Dictionary) -> void:
	pass


## board_vertex 를 부르기 전에 한 번(칸이 바뀐 뒤에도). 칸마다의 값을 미리 모아 둘 때
func board_begin(_t: Terrain) -> void:
	pass


## 참이면 board_vertex 가 이웃 칸까지 봄(둥근 물가처럼). 칸을 바꿀 때 이웃 칸의 꼭짓점도 다시 셈
func board_hook_wide() -> bool:
	return false


## 참이면 꼭짓점 빛깔의 알파(둘레 field_at 의 fo_c.a 와 판 꼭짓점 다듬기의 v.c.a)를 그대로 땅 셰이더에 넘김(GD-0 세 구역의 땅).
## 거짓이면(들녘, 바닷가) 예전처럼 둘레의 알파는 1. 숲과 냇가는 풀이 덮는 정도(1 풀밭, 0 숲 바닥이나 자갈)로 씀
func keep_alpha() -> bool:
	return false

## 땅 셰이더. 들녘은 world/terrain.gdshader(둑길 바퀴 자국)
func terrain_shader() -> Shader:
	return preload("res://world/terrain.gdshader")


## 땅 셰이더에 넣을 값(이름 -> 값). world/terrain.gdshader 라면: ruts(둑길 바퀴 자국 0 또는 1), road_u, view_ca, view_sa,
## snow_color, warm_tint, cool_tint, wet_color. 주지 않은 것은 셰이더의 기본값(들녘의 값)
func terrain_params(_t: Terrain) -> Dictionary:
	return {"ruts": 0.0}


# ---------------------------------------------------------------- 물

## 물. ring_ice 가 참이면 둘레의 물이 얼음. 그 밖의 열쇠는 물 셰이더(world/water.gdshader)의 값으로 넣음:
## deep_color(물빛), ice_color, sky_mix. 주지 않으면 셰이더의 기본값
func water(t: Terrain) -> Dictionary:
	return {"ring_ice": t.snowy}


## 참이면 땅의 기본 물(판의 물, 둘레의 물과 얼음)을 짓지 않음. 구역이 build_extra 로 제 물을 붙일 때(냇물, 물때의 바다)
func replaces_water() -> bool:
	return false


## 지금의 물 높이(땅 단위). 물때처럼 때에 따라 바뀌면 구역이 다시 씀. 기본은 Content.vis_wl()
## 걷기와 이웃은 Terrain.WL 대신 WorldRoot.water_level() 로 읽음
func water_level(t: Terrain) -> float:
	return t.wl


## 한 자리의 물(땅 단위): {level 물 높이, bed 바닥 높이, depth 깊이(0 이면 물 아님), color 물빛(sRGB, 물고기에 섞을 빛)}
## 물고기(G6)와 걷기(G4)가 WorldRoot.water_at(x, z)(미터)로 읽음
func water_at(t: Terrain, x: float, z: float) -> Dictionary:
	var lv := water_level(t)
	var bed := t.sample_u(x, z)
	return {"level": lv, "bed": bed, "depth": maxf(lv - bed, 0.0), "color": Color(0.36, 0.50, 0.53)}


## 걷는 빠르기에 곱할 값(0 이면 못 들어감. 깊은 소 따위). WorldRoot.field_pace 가 곱함
func walk_pace(_t: Terrain, _x: float, _z: float) -> float:
	return 1.0


## 땅이 다 선 뒤 덧붙일 것(판을 지나는 냇물, 물때의 바다, 구역만의 연출). parent 아래에 노드를 붙임. 구역이 바뀌면 parent 째 지워짐
func build_extra(_world: Node3D, _parent: Node3D) -> void:
	pass


## 칸이 바뀐 뒤(build_extra 로 붙인 것을 맞출 때)
func cells_changed(_world: Node3D, _parent: Node3D, _keys: PackedStringArray) -> void:
	pass


## 하루의 빛이 바뀔 때(t: 0~1)
func time_changed(_world: Node3D, _parent: Node3D, _t: float) -> void:
	pass


## 장면마다(물때, 흐르는 물). 걷는 화면이 아닐 때도 불림
func process(_world: Node3D, _parent: Node3D, _dt: float) -> void:
	pass


## 구역만의 "알아채지 않는 자리"(world.hide_at 이 탐조대 다음에 물음). 자리 이름(바닷가 "mud_cam") 또는 "". x, z 는 미터
func watch_spot_at(_world: Node3D, _x: float, _z: float) -> String:
	return ""


# ---------------------------------------------------------------- 흩뿌림

## 흩뿌릴 물건: 이름 -> {path glb 자리 또는 mesh 코드로 지은 Mesh, vis "small"|"mid"|"big"|"far", shadow 그림자를 드리우나,
## chunk 둘레 조각의 한 변(m, 없으면 12), begin 이보다 가까우면 끔(m), end 이보다 멀면 끔(m, 없으면 vis 갈래의 거리)}.
## 이름이 "wire" 면 glb 대신 가는 상자(전깃줄)
func props() -> Dictionary:
	return {}


## 판의 칸 하나에 놓을 것: [[물건 이름, Transform3D(미터), Color(곱할 빛깔)], ...]. s.board_solids[key], s.perches[key]도 채움.
## 앉을 자리에 가지 방향이 있으면 s.perch_yaw[key] 에 perches[key] 와 같은 차례로 방향(라디안)을 넣음(없으면 아무 쪽)
func board_cell(_s: Scatter, key: String) -> Array:
	return []


## 둘레의 들 한 칸(판 밖의 칸 열쇠). s.bag_put 이나 s.bag_add 로 bag 에 넣음
func field_cell(_s: Scatter, _key: String, _bag: Dictionary) -> void:
	pass


## 둘레의 큰 것(길가의 전봇대, 먼 마을, 탐조대 따위). 칸과 상관없이 한 번
func extras(_s: Scatter, _bag: Dictionary) -> void:
	pass


## 가꾸는 화면에서만 보이는 둘레의 것(GD-0 세 구역의 땅. 숲: 판과 같은 크기로 줄인 나무가 판을 두름). 걷는 화면에서는 숨김.
## 품질 단계의 tend_trees 가 참일 때만 땅이 부름(PC 보통과 높음. 폰은 그리기를 늘리지 않음)
func tend_extras(_s: Scatter, _bag: Dictionary) -> void:
	pass


## 들 너머의 먼 숲 따위. 걷는 화면에서만 보임
func far(_s: Scatter, _bag: Dictionary) -> void:
	pass


# ---------------------------------------------------------------- 먼 땅

## 먼 산 겹들: [안쪽 반지름, 바깥 반지름, 가장 높은 곳(땅 단위), 씨앗, 아래 빛(sRGB 글), 위 빛, 꼭대기 눈 0~1]. 비면 산이 없음
func ridges() -> Array:
	return []


## 들 너머 너른 들의 빛깔. 비우면 colors()["far"]
func plain_color() -> Color:
	return colors()["far"]
