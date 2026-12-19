class_name StreamLand
extends RefCounted
## 봄 냇가의 땅: 배치, 판 꼭짓점 다듬기, 둘레의 들. 웹 판 world3d.js(615df0a)의
## brookLayout, computeLand 의 T.brook 몫, fieldAt 의 kd === 'stream' 몫을 옮김.
##
## 땅(Terrain)에 기대지 않는 셈이라 시험과 대역 장면에서 따로 부를 수 있음. 구역 약속(zone.gd)은 이 셈을 땅에 이어 줌.
## 자리와 높이는 웹 판의 땅 단위(1 = 2.7m), 빛깔은 sRGB.
##
## 웹 판과 다르게 한 것
## - 들의 얼룩(jit)을 넓고 옅게(G2가 들녘에서 한 것과 같음. 웹 판 값은 털 결처럼 보였음)
## - 봄 논밭의 고랑 줄(sin(wv * 30))을 빼고 밭마다 빛깔을 조금 달리함(그림 방향: 잔무늬 없음)

var brook: StreamBrook
var zone_r := 3.759
var field_r := 11.5
var r_in := 13.1
var base_h := 0.04
var base_c := StreamLooks.MEADOW
var wl := -0.05

# 배치 (웹 판 brookLayout)
var lc := 0.0  # 냇물의 가운데 선에서 둑까지
## 수중 카메라 자리 둘(탐조대 대신. 규원 12월 10일: 수중 카메라는 냇가에 원래 있는 것). 걷는 화면의 탐조대 규칙(world.hide_at)이
## 이 자리를 읽어 이웃이 알아채지 않고 바라보기가 빨리 참. 판 안 물줄기 곁(여울 칸 -1,0 과 깊은 물 칸 0,0 의 처음 자리)의 둑
var hides: Array[Vector2] = []
## 카메라마다 {stand 사람이 서는 둑(땅 단위), water 물속 렌즈 자리, look 렌즈가 보는 쪽(단위), cell 처음 곁의 칸}
var cams: Array[Dictionary] = []
const CAM_CELLS := ["-1,0", "0,0"]
var village := {}  # 둑 너머 마을 {a 방향, r 거리, n 채 수}
var stones := Vector2.ZERO  # 판 밖 첫 여울의 징검다리 가운데

# field_at 의 결과 (땅의 fo_ 값과 같은 뜻)
var fo_h := 0.0
var fo_c := Color()
var fo_path := 0.0
var fo_kind := ""


func _init(zr: float = 3.759, water_level: float = -0.05, bh: float = 0.04) -> void:
	setup(zr, water_level, bh)


func setup(zr: float, water_level: float, bh: float) -> void:
	zone_r = zr
	wl = water_level
	base_h = bh
	field_r = maxf(11.5, zr + 7.7)
	r_in = field_r + 1.6
	brook = StreamBrook.new(zr, water_level)
	_layout()


func _layout() -> void:
	lc = zone_r + 1.5
	_cam_layout()
	village = {"a": 1.78, "r": field_r - 1.3, "n": 4}
	# 징검다리: 판에서 내려간 첫 여울을 건넘
	var bx := zone_r + 1.8
	var best := -9.0
	var x := zone_r + 1.2
	while x < zone_r + 5.0:
		var b := brook.at(x, brook.z_at(x))
		if b.rif > best + 0.01:
			best = b.rif
			bx = x
		x += 0.1
	stones = Vector2(bx, brook.z_at(bx))


## 판에서 멀수록 살짝 오르내림(땅의 und 와 같은 셈)
func und(x: float, z: float, r: float) -> float:
	return (WorldNoise.fbm(x * 0.16 + 4.0, z * 0.16 + 9.0) - 0.5) * 0.26 * WorldNoise.sstep(zone_r + 1.2, field_r, r)


## 들 너머 너른 들의 높이(웹 판 farY)
func far_y(x: float, z: float, d: float) -> float:
	return base_h - 0.012 + (WorldNoise.fbm(x * 0.15 + 2.0, z * 0.15) - 0.5) * 0.3 * WorldNoise.sstep(r_in + 1.0, r_in + 8.0, d)


## 판의 꼭짓점 하나를 냇물 모양대로 파고 젖은 바닥 빛을 입힘(웹 판 computeLand 의 T.brook 몫).
## 둘레의 꼭짓점에 불러도 됨(이미 파였으면 높이는 그대로이고 물에 잠긴 곳만 짙어짐). 돌려주는 것 [높이, 빛깔]
func shape_vertex(x: float, z: float, h: float, c: Color) -> Array:
	var b := brook.at(x, z)
	var tgt := brook.carve(b)
	if tgt < h:
		var t := StreamBrook.bed_mix(b) * 0.85
		h = tgt
		c = c.lerp(StreamLooks.BED, t)
	if h < wl:
		# 물에 잠긴 바닥은 젖어서 짙음
		var w := 1.0 - 0.3 * WorldNoise.sstep(wl, wl - 0.06, h)
		c = Color(c.r * w, c.g * w * 1.02, c.b * w * 0.98)
	return [h, c]


## 물가에 자갈이 드러난 자리(0~1, 1.3m 남짓의 덩이. GD-0 세 구역의 땅). 땅의 빛깔(zone.gd _dress)과 PC 의 물가 자갈(stream_scatter.gd)이 같은 셈을 씀
static func shore_stones(x: float, z: float) -> float:
	return WorldNoise.sstep(0.38, 0.56, WorldNoise.vnoise(x * 2.1 + 5.0, z * 2.1 + 1.0))


## 둘레의 들 한 자리. 결과는 fo_ 값들에
func field_at(x: float, z: float) -> void:
	var r := sqrt(x * x + z * z)
	var zr := zone_r
	var jit := 0.975 + 0.05 * WorldNoise.vnoise(x * 0.8, z * 0.8)
	var away := WorldNoise.sstep(zr + 0.5, zr + 3.2, r)
	var fade := WorldNoise.sstep(field_r + 1.9, field_r + 0.3, r)
	var ground := maxf(base_h + und(x, z, r), wl + 0.03)
	var h := ground
	var c := base_c * jit
	c.a = 1.0
	var kind := "meadow"
	var b := brook.at(x, z)
	var lv := WorldNoise.sstep(zr + 0.25, zr + 1.1, r) * fade
	c = c.lerp(StreamLooks.MEADOW * jit, away)
	# 자갈밭: 굽이 안쪽과 여울 곁. 판 가까이에는 없음
	var inner := 1.0 if b.d * b.curv > 0.0 else 0.0
	var gw: float = b.out * ((0.12 + 0.75 * inner * WorldNoise.sstep(0.02, 0.2, absf(b.curv))) + 0.35 * b.rif)
	var gt: float = (1.0 - WorldNoise.sstep(b.hw + gw - 0.12, b.hw + gw + 0.08, b.ad)) * WorldNoise.sstep(0.05, 0.3, gw) * fade
	if gt > 0.0:
		var gh := wl + 0.012 + 0.014 * WorldNoise.vnoise(x * 6.0, z * 6.0)
		var gk := 0.92 + 0.12 * WorldNoise.vnoise(x * 3.0, z * 3.0)
		h = lerpf(h, gh, gt)
		c = c.lerp(StreamLooks.GRAVEL * gk, gt)
		if gt > 0.5:
			kind = "gravel"
	# 냇물: 판 안의 물줄기와 같은 셈이라 판 가장자리에서 이어짐
	var bank := brook.carve(b)
	if bank < h:
		var t := StreamBrook.bed_mix(b)
		h = bank
		c = c.lerp(StreamLooks.BED, t * 0.85)
		if t > 0.5:
			kind = "river"
	# 둑: 냇물 양쪽. 위는 흙길, 비탈은 풀
	var lz := StreamBrook.lev_z(x)
	var dl := minf(absf(z - lz - lc), absf(z - lz + lc))
	var lev := WorldNoise.dike(dl, 0.26, 0.34) * lv
	var top := 1.0 - WorldNoise.sstep(0.16, 0.23, dl)
	if lev > 0.0:
		h = lerpf(h, ground + 0.11, lev)
		c = c.lerp(StreamLooks.LEVEE_SLOPE.lerp(StreamLooks.LEVEE_TOP, top), lev)
		if lev > 0.6:
			kind = "levee"
	# 둑 너머: 봄 논밭. 보리밭, 갈아 놓은 밭, 물을 댄 논, 풀밭이 조각조각
	var fm := WorldNoise.sstep(lc + 0.45, lc + 0.85, absf(z - lz)) * lv
	if fm > 0.0:
		var wu := x + (WorldNoise.fbm(x * 0.2 + 3.0, z * 0.2) - 0.5) * 1.6
		var wv := z + (WorldNoise.fbm(x * 0.19 + 8.0, z * 0.19 + 1.0) - 0.5) * 1.3
		var PU := 2.3
		var PV := 1.6
		var iu := floorf(wu / PU)
		var iv := floorf(wv / PV)
		var fu := wu - iu * PU
		var fv := wv - iv * PV
		var bd := minf(minf(fu, PU - fu), minf(fv, PV - fv))
		var ty := WorldNoise.hash2(iu + 31.0, iv + 17.0)
		var tone := 0.95 + 0.1 * WorldNoise.hash2(iu + 5.0, iv + 9.0)
		if ty < 0.38:
			c = c.lerp(StreamLooks.BARLEY * tone, fm)
			kind = "barley"
		elif ty < 0.68:
			c = c.lerp(StreamLooks.TILLED * tone, fm)
			kind = "tilled"
		elif ty < 0.84:
			var t := WorldNoise.sstep(0.08, 0.16, bd) * fm
			h = lerpf(h, wl - 0.02, t)
			c = c.lerp(StreamLooks.FLOOD, t)
			if t > 0.5:
				kind = "flood"
		var bt := (1.0 - WorldNoise.sstep(0.03, 0.08, bd)) * fm
		h += 0.03 * bt
		c = c.lerp(StreamLooks.FIELD_BUND, bt)
	# 길: 둑 위, 그리고 판에서 둑으로 건너가는 둔치의 오솔길 둘
	var tp := absf(x - 1.35 - 0.18 * sin(z * 1.3))
	var tq := absf(x + 1.7 + 0.18 * sin(z * 1.1 + 1.0))
	var sa := 1.0 - WorldNoise.sstep(0.11, 0.17, tp) if z > 0.0 and z < lz + lc else 0.0
	var sb := 1.0 - WorldNoise.sstep(0.11, 0.17, tq) if z < 0.0 and z > lz - lc else 0.0
	var sp := maxf(sa, sb) * WorldNoise.sstep(zr - 0.3, zr + 0.4, absf(z)) * fade * (0.0 if bank < wl + 0.01 else 1.0)
	if sp > 0.0:
		c = c.lerp(StreamLooks.TRAIL, sp)
		h -= 0.004 * sp
	var path := maxf(sp, top * lev)
	# 들의 끝: 멀리 보이는 너른 들의 높이와 빛깔로 섞음
	if fade < 1.0:
		var t2 := 1.0 - fade
		h = lerpf(h, far_y(x, z, maxf(r, r_in)) + 0.006, t2)
		c = c.lerp(StreamLooks.FAR, t2)
	if h < wl:
		# 물에 잠긴 바닥은 젖어서 짙음(판의 shape_vertex 와 같은 셈)
		var w := 1.0 - 0.3 * WorldNoise.sstep(wl, wl - 0.06, h)
		c = Color(c.r * w, c.g * w * 1.02, c.b * w * 0.98)
	c.a = 1.0
	fo_h = h
	fo_c = c
	fo_path = path
	fo_kind = kind


## 수중 카메라: 칸 가운데의 x 에서 물줄기 가운데 선 위(+z) 둑에 섬. 렌즈는 물가 바로 안쪽 물속에서 비스듬히 물줄기를 따라 봄
func _cam_layout() -> void:
	cams = []
	hides = []
	for i in CAM_CELLS.size():
		var off := 0.25 if i == 0 else 0.42  # 깊은 물 칸은 판의 물이 넓어 더 물러섬
		# 사람이 그 칸 안의 둑에 서도록 칸 가운데에서 x 를 조금씩 옮겨 봄
		var x := 0.0
		for dx: float in [0.18, 0.0, 0.28, 0.08, -0.08, 0.38, -0.18]:
			x = WorldHex.center_k(CAM_CELLS[i]).x + dx
			var b0 := brook.at(x, brook.z_at(x))
			var st0 := Vector2(x, brook.z_at(x) + float(b0.hw) + off)
			if WorldHex.at_k(st0.x, st0.y) == CAM_CELLS[i]:
				break
		var b := brook.at(x, brook.z_at(x))
		var hw: float = b.hw
		var n := Vector2(-float(b.fz), float(b.fx))  # 흐름에 수직(+z 쪽)
		if n.y < 0.0:
			n = -n
		var c := Vector2(x, brook.z_at(x))
		var stand: Vector2 = c + n * (hw + off)
		var water: Vector2 = c + n * (hw * 0.55)
		var flow := Vector2(float(b.fx), float(b.fz))
		# 렌즈는 물줄기를 따라 그 칸 가운데 쪽(물고기가 머무는 곳)을 봄
		var to_c: Vector2 = WorldHex.center_k(CAM_CELLS[i]) - water
		var sgn := 1.0 if flow.dot(to_c) >= 0.0 else -1.0
		var look := (flow * sgn - n * 0.35).normalized()
		cams.append({"stand": stand, "water": water, "look": look, "cell": CAM_CELLS[i], "flow": flow, "normal": n})
		hides.append(stand)
