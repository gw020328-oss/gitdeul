class_name WorldRoot
extends Node3D
## 땅, 물, 하늘, 빛, 흩뿌리기를 하나로 쥐는 뿌리 (world.tscn 의 World). 웹 판 world3d.js 의 W3 몫.
##
## 밖에서 쓰는 것 (자리는 모두 미터, 높이는 땅의 높이)
##   build(zone_id)                구역의 땅을 처음부터 지음. 구역마다 다른 것은 world/zones/<구역>/zone.gd(없으면 들녘). 칸은 Game.state 에서(없으면 처음 땅)
##   update_cells(keys)            칸이 바뀌었을 때. 닿은 꼭짓점과 그 칸과 이웃 칸의 흩뿌림만 다시 함. 걸린 ms 를 돌려줌
##   set_time(t)                   하루 가운데의 자리(0~1, 웹 판 clock / dayLen)
##   set_mode("tend" | "walk")     Bus.mode 를 받아 저절로 부름
##   height_at(x, z), snow_at(x, z), tile_at(x, z), in_zone(x, z), walkable(x, z), on_path(x, z), field_pace(x, z), hide_at(x, z)
##   solids_near(x, z)             걸어서 못 지나가는 것 Vector3(x, z, 반지름)
##   zone_radius(), field_radius(), board_extent()
## 알림: 다 지으면 Bus.built(zone_id). Bus.land 를 받아 칸을 다시 그리고, Bus.zone 을 받아 구역을 바꿔 다시 지음.


@export var zone_id := "field"
## 참이면 Game.state 의 clock 을 따라 하루의 빛을 바꿈. 찍기 도구는 끄고 set_time 을 직접 부름
@export var follow_clock := true

## 지금 구역이 땅에 주는 것(world/world_zone.gd. world/zones/<구역>/zone.gd)
var zone: WorldZone
## 구역이 덧붙인 노드(build_extra)를 담는 곳. 구역이 바뀌면 통째로 지워짐
var zone_extra: Node3D
var decor_props: DecorProps
## 규칙의 흔적과 폐비닐을 땅에 그림(GD-46)
var trace_marks: TraceMarks
var terrain: Terrain
var scatter: Scatter
var far: FarLand
var env: Environment
## 눈 오는 구역(env_values 의 snow)의 눈발. 없으면 null
var snowfall: Snowfall
var world_env: WorldEnvironment
var sun: DirectionalLight3D
var sky_mat: ShaderMaterial
var tier := "pc_mid"
## 화면 다듬기의 값(실사적인 대비, 자연스러운 그늘 깊이, 맑은 겨울 빛깔)
## amb: 하루 빛 표의 바닥 빛(ae)에 곱함(그늘이 들뜨지 않게). ex: 노출에 곱함. curve: 빛깔 곡선의 S 정도(0 직선). warm_r, warm_b: 붉은빛, 푸른빛의 곱
## glow: 번짐 세기, glow_from: 번지기 시작하는 밝기. vignette: 네 귀퉁이의 어둡기(0~1). fog: 구역의 안개 짙기에 곱함(멀리까지 또렷하게)
## 부드러운 빛(GD-0 look-soft, 참고 Bellwater): 그늘 안의 땅이 해 든 땅의 0.22배(선형)라 화면이 어둡고 거칠었음.
## 그 전에는 바닥 빛을 하늘에서만 받아서(ambient_light_sky_contribution 1) 고도가 ambient_light_energy(amb)를 쓰지 않았음(0 과 3 이 같은 그림).
## 이제 바닥 빛의 sky 몫(amb_sky)만 하늘 돔에서(위와 아래가 갈려 덩이의 꼴이 읽힘), 나머지는 표의 바닥 빛(amb) 한 빛깔 x 세기(ae x amb)에서 받음.
## 한 빛깔 몫은 반사에 들지 않아, 하늘 돔을 키울 때처럼 모든 면에 흰 막이 끼지 않음. amb_hor: 그 빛깔에 지평선 빛(hor)을 섞는 몫, amb_sat: 그 빛깔의 채도(1 이면 그대로. 세지면 그늘이 물들어 줄임)
## sun: 햇빛 세기에 곱함. 바닥 빛과 함께 그늘이 해 든 곳의 절반쯤이 되게 함.
## 이 셋(amb_sky, amb, sun)은 한낮에 다 걸리고 아침과 해 질 녘에는 soft_warm 만큼 덜, 밤에는 걸리지 않음(soft_weight. 때마다 달라 보이게)
## shadow_blur: 그림자 가장자리 흐림(탭 수는 그대로라 값이 커도 무거워지지 않음)
const GRADE := {"white": 2.8, "sat": 1.0, "amb": 4.5, "amb_sky": 0.5, "amb_sat": 0.6, "amb_hor": 0.5, "sun": 0.82, "soft_warm": 0.6, "ex": 0.86, "curve": 0.2, "warm_r": 1.015, "warm_b": 0.975, "glow": 0.28, "glow_from": 1.15, "vignette": 0.12, "fog": 0.52, "shadow_blur": 2.6}
var q: Dictionary = {}
## 품질 단계의 땅 쪽 값(world_tier.gd. 땅 그물의 촘촘함, 폰 땅 셰이더, 번짐, LOD 문턱, 가꾸는 화면을 가볍게)
var wt: Dictionary = {}
var mode := "tend"
var time_of_day := 0.36
var keys_now: Dictionary = {}
## 지금 화면 다듬기에 걸린 빛깔 곡선의 S 정도(구역이 env_values 의 curve 로 바꾸면 표를 다시 만듦)
var _lut_curve: float = GRADE["curve"]
var built_ms := 0.0


func _ready() -> void:
	tier = Game.quality_tier()
	q = Quality.values(tier)
	wt = WorldTier.values(tier)
	_setup_env()
	var sz: String = str(Game.state.get("zone", "")) if Game.state.has("zone") else ""
	build(sz if sz != "" else zone_id)
	if not Bus.zone.is_connected(_on_zone):
		Bus.zone.connect(_on_zone)
	if not Bus.mode.is_connected(set_mode):
		Bus.mode.connect(set_mode)
	if not Bus.land.is_connected(_on_land):
		Bus.land.connect(_on_land)
	if not Bus.settings_changed.is_connected(_on_settings):
		Bus.settings_changed.connect(_on_settings)
	# 구역을 완성하면 솟대가 섬
	if Game.get("sim") != null and not Game.sim.zone_done.is_connected(_on_zone_done):
		Game.sim.zone_done.connect(_on_zone_done)
	set_mode(Game.mode)
	set_time(time_of_day)


## 구름이 천천히 흐름(그래픽 올리기 9). 하늘 셰이더에 TIME 을 쓰면 하늘을 매 프레임 다시 그리므로 0.25초마다 값을 넣음(하루의 빛도 이만큼 자주 바뀜)
const CLOUD_SPEED := 0.006
var _cloud_t := 0.0
var _cloud_sent := -1.0


func _process(dt: float) -> void:
	_cloud_t += dt
	if sky_mat != null and _cloud_t - _cloud_sent > 0.25:
		_cloud_sent = _cloud_t
		sky_mat.set_shader_parameter("drift", _cloud_t * CLOUD_SPEED)
	_sync_zoom()
	if zone != null and zone_extra != null:
		zone.process(self, zone_extra, dt)
	if follow_clock and Game.state.has("clock"):
		var t := fmod(float(Game.state["clock"]) / Cfg.num("dayLen"), 1.0)
		if absf(t - time_of_day) > 0.0005:
			set_time(t)


## 시야를 좁히면(쌍안경, 망원 렌즈) 하늘의 구름 띠를 부드럽게 읽게 함(sky.gdshader 의 zoom).
## ZOOM_FROM 도보다 넓은 시야(맨눈 52도, 3인칭 35도, 가꾸기 29도)는 0이라 예전 그대로. 값이 바뀌면 하늘 반사도 다시 그리므로 여덟 걸음으로 끊어 바뀔 때만 넣음
const ZOOM_FROM := 28.0
const ZOOM_FULL := 22.0
var _zoom_sent := 0.0


static func sky_zoom(fov: float) -> float:
	return snappedf(clampf((ZOOM_FROM - fov) / (ZOOM_FROM - ZOOM_FULL), 0.0, 1.0), 0.125)


func _sync_zoom() -> void:
	var cam := get_viewport().get_camera_3d()
	if cam == null or sky_mat == null:
		return
	var z := sky_zoom(cam.fov)
	if z != _zoom_sent:
		_zoom_sent = z
		sky_mat.set_shader_parameter("zoom", z)


# ---------------------------------------------------------------- 하늘과 빛

func _setup_env() -> void:
	sky_mat = ShaderMaterial.new()
	sky_mat.shader = preload("res://world/sky.gdshader")
	var sky := Sky.new()
	sky.sky_material = sky_mat
	sky.radiance_size = Sky.RADIANCE_SIZE_64
	env = Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	# 바닥 빛과 PBR 반사를 sky.gdshader 의 AT_CUBEMAP_PASS(방향성 하늘·지평선·해·대지 돔)에서 함께 받음.
	# 때에 따라 갱신되어 낮·해 질 녘·밤마다 젖은 땅·눈·얼음·물건 표면의 반사가 자연스럽게 바뀜
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_sky_contribution = GRADE["amb_sky"]
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	# AgX 톤매핑: 밝은 겨울 눈과 햇빛이 누렇게 뜨지 않고 사진처럼 부드럽게 눌리며 깊은 대비를 냄
	env.tonemap_mode = Environment.TONE_MAPPER_AGX
	env.tonemap_white = GRADE["white"]
	# 화면 다듬기: 빛깔 곡선, 채도, 절제된 하이라이트 번짐, 부드러운 가장자리 비네팅
	env.adjustment_enabled = true
	env.adjustment_saturation = GRADE["sat"]
	env.adjustment_color_correction = grade_lut()
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_SOFTLIGHT
	env.glow_hdr_threshold = GRADE["glow_from"]
	env.glow_hdr_scale = 1.6
	env.glow_intensity = GRADE["glow"]
	env.glow_bloom = 0.04
	for i in 7:
		env.set("glow_levels/%d" % (i + 1), 1.0 if i + 1 in [3, 5] else 0.0)
	env.fog_enabled = true
	env.fog_mode = Environment.FOG_MODE_EXPONENTIAL
	env.fog_sky_affect = 0.0
	env.fog_aerial_perspective = 0.45
	world_env = WorldEnvironment.new()
	world_env.name = "Env"
	world_env.environment = env
	add_child(world_env)
	sun = DirectionalLight3D.new()
	sun.name = "Sun"
	# 직접 태양 정반사(specular)를 켜 눈 결정, 젖은 흙, 얼음, 나무·돌·비닐 표면에 햇빛 질감이 살게 함
	sun.light_specular = 1.0
	sun.shadow_enabled = bool(q.get("shadows", true))
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS if int(q.get("shadow_splits", 2)) >= 2 else DirectionalLight3D.SHADOW_ORTHOGONAL
	sun.shadow_blur = GRADE["shadow_blur"]
	sun.shadow_bias = 0.028
	sun.shadow_normal_bias = 0.92
	sun.directional_shadow_blend_splits = true
	add_child(sun)
	_add_vignette()
	_apply_grade_tier()


## 빛깔 곡선(채널마다 256칸 1D 표). 가운데를 조금 가파르게 해 대비를 주고(흰 곳과 검은 곳의 끝은 그대로), 붉은빛은 조금 올리고 푸른빛은 조금 내려 따뜻하게(웹 판 buildPost 의 1.035, 1, 0.95)
static func grade_lut(curve: float = GRADE["curve"]) -> ImageTexture:
	var img := Image.create(256, 1, false, Image.FORMAT_RGB8)
	for i in 256:
		var x := i / 255.0
		var y := lerpf(x, x * x * (3.0 - 2.0 * x), curve)
		img.set_pixel(i, 0, Color(minf(y * GRADE["warm_r"], 1.0), y, y * GRADE["warm_b"] + (1.0 - GRADE["warm_b"]) * 0.3 * (1.0 - y)))
	return ImageTexture.create_from_image(img)


## 가장자리 어둡게: 3D 위, 화면 틀(UI, 층 1) 아래에 둥근 그러데이션 한 장. 화면을 다시 읽지 않아 가벼움. 누름을 받지 않음
func _add_vignette() -> void:
	var layer := CanvasLayer.new()
	layer.name = "Vignette"
	layer.layer = 0
	var g := Gradient.new()
	g.set_color(0, Color(0.16, 0.1, 0.08, 0.0))
	g.set_color(1, Color(0.16, 0.1, 0.08, GRADE["vignette"]))
	g.add_point(0.62, Color(0.16, 0.1, 0.08, 0.0))
	var tex := GradientTexture2D.new()
	tex.gradient = g
	tex.fill = GradientTexture2D.FILL_RADIAL
	tex.fill_from = Vector2(0.5, 0.48)
	tex.fill_to = Vector2(1.18, 1.1)
	tex.width = 256
	tex.height = 256
	var r := TextureRect.new()
	r.texture = tex
	r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	r.stretch_mode = TextureRect.STRETCH_SCALE
	r.set_anchors_preset(Control.PRESET_FULL_RECT)
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(r)
	add_child(layer)


## 번짐은 폰에서 끔(world_tier.gd 의 glow. 화면을 몇 번 줄여 다시 그려서)
func _apply_grade_tier() -> void:
	env.glow_enabled = bool(wt.get("glow", true))


## 하루의 빛을 t(0~1)에 맞춤
func set_time(t: float) -> void:
	time_of_day = t
	var k := LightKeys.at(t, zone.light_keys() if zone != null else [])
	keys_now = k
	var sd: Vector3 = k["sun_dir"]
	sun.transform = Transform3D(Basis.looking_at(-sd, Vector3.UP if absf(sd.y) < 0.99 else Vector3.FORWARD), Vector3.ZERO)
	var zev: Dictionary = zone.env_values() if zone != null else {}
	# 구역이 부드러운 빛을 덜 걸 수 있음(env_values 의 soft. 들녘은 맑은 겨울의 또렷한 그림자를 조금 남김)
	var soft := soft_weight(k) * float(zev.get("soft", 1.0))
	sun.light_color = k["sun"]
	sun.light_energy = float(k["sun_energy"]) * lerpf(1.0, GRADE["sun"], soft)
	var amb: Color = k["amb"]
	# 한 빛깔 몫은 지평선 빛(구역마다 따뜻한 크림, 숲은 연두 크림)을 반쯤 섞음. 표의 푸른 보랏빛 그대로면 해 든 마른 풀과 흙까지 잿빛이 됨
	env.ambient_light_color = _desat(amb.lerp(k["hor"], GRADE["amb_hor"]), GRADE["amb_sat"])
	env.ambient_light_sky_contribution = lerpf(1.0, GRADE["amb_sky"], soft)
	sky_mat.set_shader_parameter("amb_top", amb.lerp(k["top"], 0.35) * 1.15)
	sky_mat.set_shader_parameter("amb_side", amb.lerp(k["hor"], 0.2) * 0.85)
	# 아래(땅에서 되비친 빛)는 낮에 덩이의 밑이 검게 죽지 않을 만큼(0.42 에서)
	sky_mat.set_shader_parameter("amb_bottom", amb.lerp(Color("6e563e"), 0.55) * lerpf(0.42, 0.55, soft))
	env.ambient_light_energy = k["ae"] * GRADE["amb"]
	env.tonemap_exposure = k["ex"] * GRADE["ex"] * float(zev.get("exposure", 1.0))
	# 구역마다 화면의 채도(env_values 의 sat. GD-0 look-soft. 화면 다듬기가 이미 켜져 있어 그리는 몫은 그대로)
	env.adjustment_saturation = GRADE["sat"] * float(zev.get("sat", 1.0))
	# 구역마다 빛깔 곡선의 S(env_values 의 curve. 들녘은 눈과 마른 풀의 대비를 살리려 부드럽게 하기 전의 0.34). 바뀔 때만 256칸 표를 다시 만듦
	var cv := float(zev.get("curve", GRADE["curve"]))
	if not is_equal_approx(cv, _lut_curve):
		_lut_curve = cv
		env.adjustment_color_correction = grade_lut(cv)
	var fog := _fog_now(k)
	env.fog_light_color = fog
	env.fog_sun_scatter = 0.32 * k["glow"]
	sky_mat.set_shader_parameter("top_color", k["top"])
	sky_mat.set_shader_parameter("horizon_color", k["hor"])
	sky_mat.set_shader_parameter("ground_color", fog)
	sky_mat.set_shader_parameter("sun_dir", sd)
	sky_mat.set_shader_parameter("sun_glow", (k["sun"] as Color).lerp(Color(1, 0.82, 0.62), 0.25))
	sky_mat.set_shader_parameter("glow_amt", k["glow"])
	sky_mat.set_shader_parameter("disk_amt", 1.0 if sd.y > -0.02 and float(k["stars"]) < 0.5 else 0.0)
	sky_mat.set_shader_parameter("cloud_lit", k["cl"])
	sky_mat.set_shader_parameter("cloud_shade", k["cs"])
	sky_mat.set_shader_parameter("stars", k["stars"])
	# 지평선의 뭉게구름 띠(GD-0 rich). 구역이 env_values 에 cloud_bank(0~1)를 주면 그 세기로(들녘만)
	sky_mat.set_shader_parameter("bank_amt", float(zev.get("cloud_bank", 0.0)))
	# 띠를 돌리는 몫(0~1). 지평선이 트인 구역이 구운 그림의 가파른 덩이 옆면을 자주 보는 쪽에서 비키게 함(없으면 0)
	sky_mat.set_shader_parameter("bank_turn", float(zev.get("cloud_turn", 0.0)))
	if float(zev.get("cloud_bank", 0.0)) > 0.0 and sky_mat.get_shader_parameter("cloud_bank") == null:
		sky_mat.set_shader_parameter("cloud_bank", load("res://assets/textures/rich/rich_cloud.png"))
	if far != null and far.mat != null:
		far.mat.set_shader_parameter("tl_haze_color", fog)
	if terrain:
		terrain.material.set_shader_parameter("fade_color", fog)
		terrain.material.set_shader_parameter("tl_haze_color", fog)
		terrain.material.set_shader_parameter("sun_dir", sd)
		terrain.material.set_shader_parameter("sun_color", k["sun"])
		terrain.material.set_shader_parameter("sun_energy", float(k["sun_energy"]) * (0.35 if float(k["stars"]) > 0.5 else 1.0))
		if mode != "walk":
			_sync_ring_material()
	if far != null and far.mat != null:
		# 먼 산의 공기 원근은 하늘 아래쪽 빛으로, 햇빛 테는 해 빛깔로. 밤에는 테가 거의 없음
		far.mat.set_shader_parameter("air_color", (k["hor"] as Color).lerp(k["fog"], 0.45))
		far.mat.set_shader_parameter("sky_top_color", k["top"])
		far.mat.set_shader_parameter("sun_dir", sd)
		far.mat.set_shader_parameter("sun_color", k["sun"])
		far.mat.set_shader_parameter("rim", 0.62 * clampf(float(k["sun_energy"]) / 1.8, 0.0, 1.0) * (1.0 - float(k["stars"])))
		# 먼 산이 푸르게 흐려지는 몫(GD-0 rich. 구역의 env_values 의 air_blue, air_boost. 없으면 예전 그대로)
		far.mat.set_shader_parameter("air_blue", float(zev.get("air_blue", 0.0)) * (1.0 - float(k["stars"])))
		far.mat.set_shader_parameter("air_boost", float(zev.get("air_boost", 0.0)))
		far.mat.set_shader_parameter("air_near", float(zev.get("air_near", 42.0)))
		far.mat.set_shader_parameter("mtn_snow_k", float(zev.get("mtn_snow_k", 1.0)))
		far.mat.set_shader_parameter("mtn_crisp", float(zev.get("mtn_crisp", 0.0)) * (1.0 if bool(wt.get("rich", true)) else 0.0))
	_water_light(k)
	if snowfall != null:
		snowfall.set_light(k)
	if zone != null and zone_extra != null:
		zone.time_changed(self, zone_extra, t)


## 부드러운 빛(GRADE 의 amb_sky, amb, sun)이 걸리는 몫. 한낮 1, 아침과 해 질 녘은 1 - soft_warm 쯤, 밤 0
static func soft_weight(k: Dictionary) -> float:
	var day := clampf(float(k["sun_energy"]) / 1.8, 0.0, 1.0) * (1.0 - clampf(float(k["stars"]) * 2.0, 0.0, 1.0))
	return day * (1.0 - GRADE["soft_warm"] * clampf(float(k.get("warm", 0.0)), 0.0, 1.0))


## 빛깔의 채도를 amt 만큼만 남김(밝기는 그대로)
static func _desat(c: Color, amt: float) -> Color:
	var l := c.r * 0.2126 + c.g * 0.7152 + c.b * 0.0722
	return Color(lerpf(l, c.r, amt), lerpf(l, c.g, amt), lerpf(l, c.b, amt), c.a)


## 안개 빛. 가꾸는 화면에서는 안개 빛이 곧 바탕이라, 구역이 tend_bg 를 주면 낮일수록 그 빛으로 기움(들녘: 따뜻한 아이보리, GD-0)
func _fog_now(k: Dictionary) -> Color:
	var fog: Color = k["fog"]
	if mode == "walk" or zone == null:
		return fog
	var ev := zone.env_values()
	if not ev.has("tend_bg"):
		return fog
	var day := clampf(float(k["sun_energy"]) / 1.8, 0.0, 1.0) * (1.0 - float(k["stars"]))
	return fog.lerp(ev["tend_bg"], day * float(ev.get("tend_bg_amt", 0.7)))


## 물(Terrain.WATER_GROUP 무리)의 재질에 하늘빛과 해를 넣음. 물 셰이더가 반사 방향의 하늘빛과 해 반짝임을 직접 셈(water_common.gdshaderinc)
## 밤에는 해 대신 달(light_keys 의 sun_dir 이 달 쪽)이라 반짝임이 옅고 푸름
func _water_light(k: Dictionary) -> void:
	var mats := _water_mats()
	var sd: Vector3 = k["sun_dir"]
	var se := float(k["sun_energy"])
	var detail := 0.0 if tier == "phone_low" else 1.0
	for m: ShaderMaterial in mats:
		m.set_shader_parameter("sky_top", k["top"])
		m.set_shader_parameter("sky_hor", k["hor"])
		m.set_shader_parameter("sun_dir", sd)
		m.set_shader_parameter("sun_col", (k["sun"] as Color).lerp(Color(1, 0.85, 0.7), 0.2))
		m.set_shader_parameter("sun_amt", se * (0.35 if float(k["stars"]) > 0.5 else 1.0))
		m.set_shader_parameter("water_detail", detail)
		m.set_shader_parameter("tl_haze_color", _fog_now(k))


## 물(Terrain.WATER_GROUP 무리)의 재질들. 구역의 물(냇물, 바닷물)도 이 무리에 듦
func _water_mats() -> Dictionary:
	var mats := {}
	if terrain:
		mats[terrain.water_material] = true
		mats[terrain.ice_material] = true
	if is_inside_tree():
		for n in get_tree().get_nodes_in_group(Terrain.WATER_GROUP):
			if is_ancestor_of(n) and n is GeometryInstance3D and (n as GeometryInstance3D).material_override is ShaderMaterial:
				mats[(n as GeometryInstance3D).material_override] = true
	return mats


# ---------------------------------------------------------------- 짓기

## 구역과 칸의 내용(G1). Game 이 만든 것을 씀. 없으면(땅만 띄운 시험) 새로 만듦
func content() -> Content:
	if Game.content == null:
		if _own_content == null:
			_own_content = Content.new()
		return _own_content
	return Game.content


var _own_content: Content = null


func _tiles_from_state() -> Array:
	var z: Dictionary = Game.state.get("z", {}).get(zone_id, {}) if Game.state.has("z") else {}
	var tiles: Dictionary = z.get("tiles", {})
	if tiles.is_empty():
		tiles = TileLooks.start_tiles(content(), zone_id)
	var items: Dictionary = z.get("items", {})
	return [tiles, items]


## zn 을 주면 그 구역 객체로 지음(시험과 대역 장면용). 없으면 world/zones/<zid>/zone.gd(없으면 들녘)
func build(zid: String, zn: WorldZone = null) -> void:
	var t0 := Time.get_ticks_usec()
	zone_id = zid
	if wt.is_empty():
		wt = WorldTier.values(tier)
	for nm in ["Terrain", "Scatter", "Far", "ZoneExtra", "Snowfall", "DecorProps", "TraceMarks"]:
		var old := get_node_or_null(nm)
		if old:
			old.free()
	zone = zn if zn != null else WorldZone.load_zone(zid)
	terrain = Terrain.new()
	terrain.name = "Terrain"
	terrain.ring_sectors = int(wt["ring_sectors"])
	terrain.ring_split = bool(wt["ring_split"])
	add_child(terrain)
	var ti := _tiles_from_state()
	terrain.build(content(), zid, ti[0], ti[1], int(wt["sub"]), zone)
	# 촘촘한 질감(GD-0 rich)은 품질 단계가 끌 수 있음(폰 낮음)
	if not bool(wt.get("rich", true)):
		terrain.material.set_shader_parameter("rich_ground", 0.0)
		terrain.water_material.set_shader_parameter("rich_ice", 0.0)
		terrain.water_material.set_shader_parameter("rich_ripple", 0.0)
	# 폰 단계는 같은 재질에 셰이더만 폰 땅으로(넓은 빛깔 변화와 얼룩을 꼭짓점에서 셈. GD-0 폰 단계 되돌리기). 구역이 제 땅 셰이더를 쓰면(바닷가) 그대로
	if wt["ground"] == "phone" and terrain.material.shader == TERRAIN_SHADER:
		terrain.material.shader = TERRAIN_PHONE_SHADER
	# 땅의 잔결(그래픽 올리기 8): 폰 낮음은 가까운 결을 끔. 얼룩은 모든 단계
	terrain.material.set_shader_parameter("grain", 0.0 if tier == Quality.PHONE_LOW else 1.0)
	_apply_lod_threshold()
	scatter = Scatter.new()
	scatter.name = "Scatter"
	add_child(scatter)
	scatter.setup(terrain, q.merged(wt))
	scatter.clearings = TraceMarks.with_clearings(DecorProps.clearings(content(), zid, DecorProps.forest_sotdae(self)), zid)
	scatter.build_all()
	far = FarLand.new()
	far.name = "Far"
	far.merge_ridges = bool(wt["merge_static"])
	add_child(far)
	far.build(terrain)
	zone_extra = Node3D.new()
	zone_extra.name = "ZoneExtra"
	add_child(zone_extra)
	zone.build_extra(self, zone_extra)
	# 구역마다 놓는 것과 완성의 솟대(world/decor_props.gd)
	decor_props = DecorProps.new()
	decor_props.name = "DecorProps"
	add_child(decor_props)
	decor_props.setup(self)
	# 규칙의 흔적과 폐비닐(world/trace_marks.gd)
	trace_marks = TraceMarks.new()
	add_child(trace_marks)
	trace_marks.setup(self)
	snowfall = null
	if bool(zone.env_values().get("snow", false)):
		snowfall = Snowfall.new()
		snowfall.setup(tier)
		add_child(snowfall)
	built_ms = (Time.get_ticks_usec() - t0) / 1000.0
	set_mode(mode)
	set_time(time_of_day)
	Bus.built.emit(zid)


## 칸이 바뀌었을 때. changed 가 비면 Game.state 에서 keys 의 칸을 읽음
func update_cells(keys: PackedStringArray, changed: Dictionary = {}) -> float:
	var t0 := Time.get_ticks_usec()
	var ch := changed
	if ch.is_empty():
		var ti := _tiles_from_state()
		terrain.items = ti[1]
		for k in keys:
			ch[k] = ti[0].get(k, terrain.tiles.get(k, "grass"))
	terrain.update_cells(ch)
	scatter.clearings = TraceMarks.with_clearings(DecorProps.clearings(content(), zone_id, DecorProps.forest_sotdae(self)), zone_id)
	scatter.update_board(keys)
	zone.cells_changed(self, zone_extra, keys)
	if decor_props != null:
		decor_props.rebuild()
	return (Time.get_ticks_usec() - t0) / 1000.0


## 칸이 바뀜. 판 전체(all)면 그 구역으로 다시 지음. 다른 구역의 칸 몇 개는 지금 보이지 않으니 건너뜀
func _on_land(zid: String, keys: PackedStringArray, all: bool) -> void:
	if all:
		build(zid)
	elif zid == zone_id:
		update_cells(keys)


func _on_zone_done(zid: String) -> void:
	# 숲은 솟대 둘레의 나무도 비움
	var at := DecorProps.forest_sotdae(self)
	if zid == zone_id and at != Vector2.INF:
		update_cells(PackedStringArray([WorldHex.at_k(at.x / Terrain.U, at.y / Terrain.U)]))
		return
	if decor_props != null:
		decor_props.rebuild()


## 구역을 옮김(Bus.zone). 땅이 그 구역으로 다시 섬
func _on_zone(zid: String) -> void:
	if zid != zone_id or terrain == null:
		build(zid)


func _on_settings(key: String, _v: Variant) -> void:
	if key == "graphics/quality":
		apply_quality(Game.quality_tier())


## 품질 단계를 바꿈: 그림자, 흩뿌림, 땅 그물의 촘촘함이 달라지므로 다시 지음
func apply_quality(t: String) -> void:
	tier = t
	q = Quality.values(t)
	wt = WorldTier.values(t)
	sun.shadow_enabled = bool(q.get("shadows", true))
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS if int(q.get("shadow_splits", 2)) >= 2 else DirectionalLight3D.SHADOW_ORTHOGONAL
	_apply_grade_tier()
	build(zone_id)


## 가꾸는 화면의 땅(GD-0 넓은 땅 위의 가꿀 구역). 규원이 고를 만한 값은 여기에 모음
##   line: 칸의 금 진하기(0~1). rim: 구역 테두리 진하기. line_w, rim_w: 금과 테두리의 반폭(m. 화소 하나보다 가늘면 옅어짐)
##   out_dim: 구역 밖을 어둡게(0~1). out_desat: 구역 밖의 빛깔을 뺌(0~1). out_ramp: 테두리에서 밖으로 가라앉기까지의 폭(m)
##   glow: 구역 안 테두리 가까이를 밝게(0~1). glow_w: 그 폭(m)
##   haze_max: 둘레가 걸을 수 있는 들의 끝에서 안개 빛에 잠기는 정도(0~1. 폰의 가벼운 단계는 1이고 먼 들을 그리지 않음). haze_from: 구역 테두리 밖 이만큼(m)부터 잠기기 시작
##   fog_max: 가장 먼 곳의 안개 진하기(0~1). fog_from: 판의 반지름에 곱해 카메라가 보는 곳 너머 이만큼부터 안개. fog_len: 안개가 다 차는 데까지의 거리(m)
const TEND_LAND := {"line": 0.4, "rim": 0.9, "line_w": 0.035, "rim_w": 0.08, "out_dim": 0.26, "out_desat": 0.5, "out_ramp": 1.4,
	"glow": 0.08, "glow_w": 1.2, "haze_max": 0.8, "haze_from": 4.0, "fog_max": 0.62, "fog_from": 0.9, "fog_len": 80.0}
## 가꾸는 화면 카메라에서 보는 곳(판 가운데)까지의 거리(m). 가꾸는 화면(modes/tend)이 카메라를 옮길 때마다 알려 줌
var tend_view_dist := 60.0


## 가꾸는 화면에서 둘레의 땅 조각(과 들녘의 너른 들)이 쓰는 가벼운 땅 재질(tend_ring.gdshader). 구역이 제 땅 셰이더를 쓰면(바닷가) 없음
var ring_material: ShaderMaterial = null
const TERRAIN_SHADER := preload("res://world/terrain.gdshader")
## 폰 단계의 땅(world_tier.gd 의 ground "phone"). 재질과 값은 판의 것 그대로이고 셰이더만 다름
const TERRAIN_PHONE_SHADER := preload("res://world/terrain_phone.gdshader")
const RING_SHADER := preload("res://world/tend_ring.gdshader")
## 눈이 있는 구역(땅 값 snow_soft 가 0 보다 큼, 들녘)의 둘레. 눈에만 요철 무늬 한 장을 더 읽음
const RING_SNOW_SHADER := preload("res://world/tend_ring_snow.gdshader")


## 가꾸는 화면을 가볍게 그리는 단계인가(world_tier.gd 의 tend_lite: 폰과 PC 낮음. 둘레의 가벼운 땅, 먼 들 안 그림, 둘레의 그림자 없음).
## 가꾸는 화면은 둘레를 가벼운 재질로, 걷는 화면은 예전대로 판과 같은 재질로 그림. PC 보통과 높음은 가꾸는 화면도 판과 같은 재질(잔결과 요철이 보임)
func _tend_lite() -> bool:
	return mode != "walk" and bool(wt.get("tend_lite", false))


## 모형 LOD 를 고르는 문턱(world_tier.gd 의 lod_px). 창(Viewport) 하나에 걸리므로 단계를 바꿀 때마다 다시 씀
func _apply_lod_threshold() -> void:
	if is_inside_tree():
		get_viewport().mesh_lod_threshold = float(wt.get("lod_px", 1.0))


func _ring_material(walk: bool) -> void:
	var lite := not walk and terrain.material.shader in [TERRAIN_SHADER, TERRAIN_PHONE_SHADER] and bool(wt.get("tend_lite", false))
	if lite and ring_material == null:
		ring_material = ShaderMaterial.new()
		ring_material.shader = RING_SHADER
	if lite:
		ring_material.shader = RING_SNOW_SHADER if float(terrain.material.get_shader_parameter("snow_soft")) > 0.0 else RING_SHADER
		_sync_ring_material()
	var m: Material = ring_material if lite else terrain.material
	for mi in terrain.ring_chunks:
		mi.material_override = m
	var plain := far.get_node_or_null("Plain") as MeshInstance3D if far != null else null
	if plain != null and (plain.material_override == terrain.material or plain.material_override == ring_material):
		plain.material_override = m


## 판의 땅 재질의 값을 둘레의 가벼운 재질에 그대로 옮김(구역의 값, 하루의 빛, 가꾸는 화면의 값)
func _sync_ring_material() -> void:
	if ring_material == null or terrain == null:
		return
	for u in RING_SHADER.get_shader_uniform_list():
		var nm: String = u["name"]
		ring_material.set_shader_parameter(nm, terrain.material.get_shader_parameter(nm))


## 가꾸는 화면 카메라가 옮겨짐(당기기와 밀기). 안개가 판 너머부터 차게 맞춤
func set_tend_view(dist_m: float) -> void:
	tend_view_dist = dist_m
	if mode != "walk" and env != null:
		_apply_tend_fog()


func _apply_tend_fog() -> void:
	var r := zone_radius() if terrain != null else 10.0
	env.fog_depth_begin = tend_view_dist + r * float(TEND_LAND["fog_from"])
	env.fog_depth_end = env.fog_depth_begin + float(TEND_LAND["fog_len"])
	env.fog_depth_curve = 1.0


## 땅 셰이더에 구역의 칸 겹 수와 테두리, 금, 둘레 안개의 값을 넣음. 먼 들(far_land)과 물은 둘레 안개만 씀
func _tend_land_params() -> void:
	var tend := 0.0 if mode == "walk" else 1.0
	var m := terrain.material
	m.set_shader_parameter("tend_on", tend)
	m.set_shader_parameter("zone_rings", float(terrain.rings))
	m.set_shader_parameter("hex_r", WorldHex.R)
	for k in ["line", "rim", "line_w", "rim_w", "out_dim", "out_desat", "out_ramp", "glow", "glow_w"]:
		m.set_shader_parameter("tl_" + k, float(TEND_LAND[k]))
	# 둘레 안개: 구역의 테두리 조금 밖에서 시작해 걸을 수 있는 들의 끝(먼 들이 시작하는 곳)에서 다 참
	var r0 := zone_radius() + float(TEND_LAND["haze_from"])
	var r1 := (terrain.field_r + 1.4) * Terrain.U
	var mats: Array = [m, far.mat if far != null else null]
	mats.append_array(_water_mats().keys())
	for mat: ShaderMaterial in mats:
		if mat == null:
			continue
		mat.set_shader_parameter("tend_on", tend)
		mat.set_shader_parameter("tl_haze_r0", r0)
		mat.set_shader_parameter("tl_haze_r1", maxf(r1, r0 + 1.0))
		mat.set_shader_parameter("tl_haze_max", 1.0 if _tend_lite() else float(TEND_LAND["haze_max"]))


## 가꾸는 화면(GD-0 넓은 땅 위의 가꿀 구역): 걷는 화면과 같은 넓은 땅(둘레의 들, 흩뿌림, 먼 들과 산)이 화면 끝까지 이어지고,
## 가꿀 구역은 땅 셰이더가 얇은 테두리와 칸의 금으로 보이게 함. 구역 밖은 조금 가라앉고(TEND_LAND), 멀어질수록 옅은 안개로 물러남(set_tend_view).
## 예전의 흙 덩어리(흙 단면, 바닥 그늘, 테두리 선)는 이제 짓지 않음(terrain.gd). 걷는 화면은 그대로
func set_mode(m: String) -> void:
	mode = m
	if terrain == null:
		return
	var walk := m == "walk"
	# 둘레를 바탕빛으로 지우던 것(fade_on, 예전 가꾸는 화면)은 이제 쓰지 않음. 걷는 화면은 예전에도 0
	terrain.material.set_shader_parameter("fade_on", 0.0)
	terrain.material.set_shader_parameter("fade_r0", terrain.fade0 * Terrain.U)
	terrain.material.set_shader_parameter("fade_r1", terrain.fade1 * Terrain.U)
	terrain.material.set_shader_parameter("tend_on", 0.0 if walk else 1.0)
	for mi in terrain.ring_chunks:
		mi.visible = true
	_ring_material(walk)
	if terrain.ring_water:
		terrain.ring_water.visible = true
	scatter.ring_root.visible = true
	# 폰(가벼운 단계)의 가꾸는 화면: 먼 들과 산, 먼 숲은 그리지 않고 둘레가 들의 끝에서 안개 빛에 다 잠김(그리기 횟수를 줄임)
	scatter.far_root.visible = walk or not _tend_lite()
	scatter.set_walk(walk)
	scatter.set_ring_big(walk, bool(wt.get("tend_lite", false)))
	far.visible = walk or not _tend_lite()
	# 걷는 화면은 공기 원근과 들판 낮은 안개. 가꾸는 화면은 카메라에서 판 너머로 갈수록 짙어지는 안개(깊이 안개, set_tend_view)
	var ev := zone.env_values()
	env.fog_mode = Environment.FOG_MODE_EXPONENTIAL if walk else Environment.FOG_MODE_DEPTH
	env.fog_density = float(ev.get("walk_fog", 0.0033)) * GRADE["fog"] if walk else float(TEND_LAND["fog_max"])
	env.fog_sky_affect = 0.0 if walk else 0.88
	env.fog_aerial_perspective = 0.48 if walk else 0.0
	env.fog_height = -1.5
	env.fog_height_density = 0.032 if walk else 0.0
	if not walk:
		_apply_tend_fog()
	sun.directional_shadow_max_distance = 56.0 if walk else 86.0
	sun.directional_shadow_split_1 = 0.22 if walk else 0.45
	_tend_land_params()
	# 바탕(안개 빛)이 화면마다 다를 수 있음(_fog_now)
	if not keys_now.is_empty():
		var fog := _fog_now(keys_now)
		env.fog_light_color = fog
		sky_mat.set_shader_parameter("ground_color", fog)
		terrain.material.set_shader_parameter("fade_color", fog)
		terrain.material.set_shader_parameter("tl_haze_color", fog)
		if far != null and far.mat != null:
			far.mat.set_shader_parameter("tl_haze_color", fog)
	if not walk:
		_sync_ring_material()


# ---------------------------------------------------------------- 묻기 (미터)

func height_at(x: float, z: float) -> float:
	return terrain.height_at(x, z)


func snow_at(x: float, z: float) -> float:
	return terrain.snow_at_u(x / Terrain.U, z / Terrain.U)


## 그 자리의 칸 id. 판 밖이면 ""
func tile_at(x: float, z: float) -> String:
	return terrain.tiles.get(WorldHex.at_k(x / Terrain.U, z / Terrain.U), "")


func cell_key_at(x: float, z: float) -> String:
	return WorldHex.at_k(x / Terrain.U, z / Terrain.U)


func in_zone(x: float, z: float) -> bool:
	return terrain.in_zone_u(x / Terrain.U, z / Terrain.U)


## 걸을 수 있는 곳: 둘레의 들까지 (웹 판 W3.walkable)
func walkable(x: float, z: float) -> bool:
	var r := terrain.field_r * Terrain.U
	return x * x + z * z < r * r


## 길 위인가: 판의 길 칸, 둘레의 둑길 (웹 판 W3.onPath)
func on_path(x: float, z: float) -> bool:
	if tile_at(x, z) == "path":
		return true
	if in_zone(x, z):
		return false
	terrain.field_at(x / Terrain.U, z / Terrain.U)
	return terrain.fo_path > 0.5


## 둘레의 들에서 걷는 빠르기 배율. 들의 끝에 가까울수록 느려지다가 멈춤 (웹 판 W3.fieldPace)
func field_pace(x: float, z: float) -> float:
	var zp := zone.walk_pace(terrain, x / Terrain.U, z / Terrain.U)
	if in_zone(x, z):
		return zp
	var r := Vector2(x, z).length() / Terrain.U
	return zp * (1.0 - 0.8 * WorldNoise.sstep(terrain.field_r - 1.4, terrain.field_r, r))


## 지금의 물 높이(미터). 바닷가처럼 물때가 있으면 때에 따라 바뀜. 걷기와 이웃은 Terrain.WL 대신 이것을 씀
func water_level() -> float:
	return zone.water_level(terrain) * Terrain.U


## 한 자리의 물(미터): {level, bed, depth(0 이면 물 아님), color 물빛}. 물고기(G6)가 깊이와 물빛을 읽음
func water_at(x: float, z: float) -> Dictionary:
	var w := zone.water_at(terrain, x / Terrain.U, z / Terrain.U)
	return {"level": float(w["level"]) * Terrain.U, "bed": float(w["bed"]) * Terrain.U, "depth": float(w["depth"]) * Terrain.U, "color": w["color"]}


## 둘레의 들의 그 자리가 무엇인가: 구역의 field_at 이 정한 fo_kind 그대로(들녘은 paddy, flood, bund, ditch, road, plain. 이름은 구역마다 다름)
func field_kind_at(x: float, z: float) -> String:
	terrain.field_at(x / Terrain.U, z / Terrain.U)
	return terrain.fo_kind


## 탐조대 안인가: "pavilion", "hide", 구역만의 자리(zone.watch_spot_at. 바닷가 "mud_cam"), "" (웹 판 W3.hideAt. hideR 0.3 땅 단위)
func hide_at(x: float, z: float) -> String:
	var r := 0.3 * Terrain.U
	# 구역이 제 자리 이름을 두면(냇가 수중 카메라 "water_cam") 그 이름. 셈은 탐조대와 같음
	var nm = zone.get("hide_name") if zone != null else null
	if nm != null:
		for h in terrain.hides:
			if Vector2(x, z).distance_to(h * Terrain.U) < r * 0.85:
				return String(nm)
	if tile_at(x, z) == "pavilion":
		var c := WorldHex.center_k(cell_key_at(x, z)) * Terrain.U
		if Vector2(x, z).distance_to(c) < r:
			return "pavilion"
	for h in terrain.hides:
		var hm: Vector2 = h * Terrain.U
		if Vector2(x, z).distance_to(hm) < r * 0.85 or _in_hide_floor(Vector2(x, z), hm):
			return "hide"
	if zone != null:
		return zone.watch_spot_at(self, x, z)  # 구역만의 자리(바닷가 갯벌 카메라 "mud_cam")
	return ""


## 탐조대 벽 안의 바닥(모형 bird_hide: 옆벽 ±1.11m, 창 난 앞벽 +0.945m, 뒤는 트임). 탐조대는 늘 판 가운데를 봄(yaw = atan2(-x, -z)).
## 가운데 0.69m 원만 보면 창가나 옆벽 가에 선 사람은 이웃이 알아챘음(3차 회의, 탐조대 안인데 놀람). 몸 반지름을 빼고 뒤는 문턱까지
static func _in_hide_floor(p: Vector2, hm: Vector2) -> bool:
	if hm.length() < 1e-4:
		return false
	var fwd := -hm.normalized()  # 창 쪽(판 가운데)
	var d := p - hm
	var along := d.dot(fwd)
	var side := absf(d.x * fwd.y - d.y * fwd.x)
	return side < 0.85 and along > -0.95 and along < 0.7


## 탐조대 자리(미터)
func hide_spots() -> Array[Vector2]:
	var out: Array[Vector2] = []
	for h in terrain.hides:
		out.append(h * Terrain.U)
	return out


func solids_near(x: float, z: float) -> Array[Vector3]:
	var out: Array[Vector3] = []
	var k := cell_key_at(x, z)
	for kk in [k] + Array(WorldHex.neighbors(k)):
		out.append_array(scatter.board_solids.get(kk, []))
	for s in scatter.ring_solids:
		if absf(s.x - x) < 6.0 and absf(s.y - z) < 6.0:
			out.append(s)
	return out


func zone_radius() -> float:
	return terrain.zone_r * Terrain.U


func field_radius() -> float:
	return terrain.field_r * Terrain.U


func board_extent() -> float:
	return WorldHex.extent(terrain.rings) * Terrain.U + 0.6 * Terrain.U
