class_name ForestLand
extends RefCounted
## 여름 숲의 둘레의 땅(웹 판 world3d.js 의 layoutField 와 fieldAt 의 forest 갈래). 노드 없이 셈만 하므로 화면 없이 시험함.
## 자리는 모두 땅 단위(웹 판과 같은 잡음이 같은 자리에 같은 무늬를 내게). 미터로 바꾸는 것은 밖(Terrain.U = 2.7).
##
## 쓰는 법
##   var fl := ForestLand.new()
##   fl.layout(zone_r, base_h, base_c, wl)        구역을 정함(판의 겹 수로 정해진 zone_r)
##   fl.sample(x, z)                              결과는 fo_h, fo_c, fo_snow, fo_path, fo_kind, fo_fk 에
##
## fo_kind: meadow(풀밭), forest(숲 바닥, 나무가 서는 곳), trail(샛길과 고리 길), far(들의 끝에서 먼 들로 섞이는 곳은 그 위 종류 그대로)
## fo_fk: 숲 밀도 0~1. 나무는 fo_fk 가 클수록 빽빽이 섬. 길 둘레(0.95 땅 단위 = 2.6m 안)는 0.
##
## 들녘의 Terrain.field_at 과 같은 값의 꼴이라 이음매가 구역마다 이 함수를 불러 fo_ 값에 옮기면 됨.

const U := 2.7
const SQ3 := 1.7320508075688772
## 숲이 바라보는 쪽(웹 판 layoutField 의 A.forest = 0.9)
const VIEW_A := 0.9
## 빛깔표(docs/그림_방향.md 여름 숲)와 웹 판의 값을 맞춘 것(sRGB).
## GD-0 look-soft: 풀밭과 숲 바닥을 조금 밝고 연두 쪽으로(풀밭 6c9a4c, 이끼 5a7a3c, 낙엽 77603a 에서). Bellwater 의 옅은 연두 풀밭 쪽
const C_MEADOW := Color("80a45a")
const C_FLOOR_MOSS := Color("6a8646")
const C_FLOOR_LITTER := Color("846e46")
const C_TRAIL := Color("8a7650")
const C_FAR := Color("7d9a5e")

var zone_r := 0.0
var field_r := 0.0
var r_in := 0.0
var rt := 0.0  # 고리 길의 반지름(땅 단위, 판의 둘레)
var a2 := 0.0  # 둘째 샛길이 향하는 쪽
var view_a := VIEW_A
var ca := 0.0
var sa := 0.0
var base_h := 0.12
var base_c := C_MEADOW
var wl := -0.05
var hides: Array[Vector2] = []
## 나무 위 관찰대 자리(땅 단위). 고리 길 바깥 숲 가장자리, 두 탐조대와 떨어진 쪽. 판 가운데를 봄
var tree_hide := Vector2.ZERO
const TREE_HIDE_A := 3.4  # view_a 에서 더하는 각
const TREE_HIDE_OUT := 1.0  # 고리 길 가운데에서 바깥으로(땅 단위, 2.7m)

# sample 의 결과
var fo_h := 0.0
var fo_c := Color()
var fo_snow := 0.0
var fo_path := 0.0
var fo_kind := ""
var fo_fk := 0.0


## zone_r 는 판 반지름(SQ3 * R * (rings + 0.5)). 걸을 수 있는 둘레는 max(11.5, zone_r + 7.7)
func layout(zr: float, bh: float, bc: Color, water_level: float) -> void:
	zone_r = zr
	field_r = maxf(11.5, zr + 7.7)
	r_in = field_r + 1.6
	base_h = bh
	base_c = bc
	wl = water_level
	view_a = VIEW_A
	ca = cos(view_a)
	sa = sin(view_a)
	rt = zr + 1.3
	a2 = view_a + 2.5
	hides = [_ring_spot(view_a - 1.25), _ring_spot(view_a + 1.9)]
	tree_hide = _ring_spot(view_a + TREE_HIDE_A, TREE_HIDE_OUT)


## 고리 길의 반지름은 각도에 따라 조금 굽음
func ring_r(ang: float) -> float:
	return rt + 0.5 * sin(ang * 2.0 + 1.0) + 0.3 * sin(ang * 5.0 + 2.0)


func _ring_spot(a: float, out := 0.45) -> Vector2:
	var rr := ring_r(a) + out
	return Vector2(cos(a) * rr, sin(a) * rr)


func _lift(x: float, z: float, r: float) -> float:
	return (WorldNoise.fbm(x * 0.16 + 4.0, z * 0.16 + 9.0) - 0.5) * 0.26 * WorldNoise.sstep(zone_r + 1.2, field_r, r)


## 멀리 보이는 너른 들의 높이(들의 끝이 이것과 같아져 이음매가 안 보임)
func far_y(x: float, z: float, d: float) -> float:
	return base_h - 0.012 + (WorldNoise.fbm(x * 0.15 + 2.0, z * 0.15) - 0.5) * 0.3 * WorldNoise.sstep(r_in + 1.0, r_in + 8.0, d)


## 세 길까지의 거리(땅 단위)의 가장 작은 값: 고리 길, 바라보는 쪽 샛길, 둘째 샛길
func trail_dist(x: float, z: float) -> float:
	var r := sqrt(x * x + z * z)
	var ang := atan2(z, x)
	var u := x * ca + z * sa
	var v := -x * sa + z * ca
	var u2 := x * cos(a2) + z * sin(a2)
	var v2 := -x * sin(a2) + z * cos(a2)
	var d_ring := absf(r - ring_r(ang))
	var d1 := absf(v - 0.3 * sin(u * 0.5)) if u > 0.0 else 9.0
	var d2 := absf(v2 - 0.3 * sin(u2 * 0.45 + 1.0)) if u2 > 0.0 else 9.0
	return minf(d_ring, minf(d1, d2))


## 둘레의 한 자리(땅 단위)
func sample(x: float, z: float) -> void:
	var r := sqrt(x * x + z * z)
	var ang := atan2(z, x)
	var jit := 0.975 + 0.05 * WorldNoise.vnoise(x * 0.8, z * 0.8)  # 들녘과 같은 넓고 옅은 얼룩
	var away := WorldNoise.sstep(zone_r + 0.5, zone_r + 3.2, r)
	var fade := WorldNoise.sstep(field_r + 1.9, field_r + 0.3, r)
	var ground := maxf(base_h + _lift(x, z, r), wl + 0.03)
	var h := ground
	var c := base_c * jit
	c.a = 1.0
	var kind := "meadow"
	# 판 둘레의 풀밭에서 숲 가장자리로 천천히 짙어짐
	var fm := WorldNoise.sstep(rt + 0.9, rt + 2.8, r)
	var leaf := WorldNoise.sstep(0.42, 0.62, WorldNoise.fbm(x * 1.3 + 2.0, z * 1.3))
	var floor_c := C_FLOOR_MOSS.lerp(C_FLOOR_LITTER, leaf) * jit
	# 보이는 숲 바닥(GD-0 세 구역의 땅)은 고리 길 바로 바깥에서 시작(숲 밀도 fk 와 나무 자리는 예전 fm 그대로)
	var fv := WorldNoise.sstep(rt + 0.25, rt + 1.7, r)
	c = c.lerp(C_MEADOW * jit, away)
	c = c.lerp(floor_c, fv * fade)
	c.a = 1.0
	# 풀이 덮는 정도: 판 둘레의 풀밭에도 군데군데 낙엽과 이끼가 비침
	var bald := WorldNoise.sstep(0.5, 0.72, WorldNoise.fbm(x * 0.9 + 7.0, z * 0.9 + 3.0))
	var grass := (0.86 - 0.4 * bald) * (1.0 - fv * fade * (0.8 + 0.2 * leaf))
	# 길: 고리 길과 샛길 둘
	var u := x * ca + z * sa
	var v := -x * sa + z * ca
	var u2 := x * cos(a2) + z * sin(a2)
	var v2 := -x * sin(a2) + z * cos(a2)
	var d_ring := absf(r - ring_r(ang))
	var d1 := absf(v - 0.3 * sin(u * 0.5)) if u > 0.0 else 9.0
	var d2 := absf(v2 - 0.3 * sin(u2 * 0.45 + 1.0)) if u2 > 0.0 else 9.0
	var tr := maxf(1.0 - WorldNoise.sstep(0.14, 0.22, d_ring), maxf(1.0 - WorldNoise.sstep(0.13, 0.21, d1), 1.0 - WorldNoise.sstep(0.12, 0.2, d2))) * fade
	if tr > 0.0:
		# 샛길(GD-0 세 구역의 땅): 밟힌 흙이 군데군데 풀에 덮이게. 위에서 보면 고리가 덜 도드라짐(걷는 규칙의 fo_path 는 그대로)
		var worn := tr * (0.5 + 0.2 * WorldNoise.vnoise(x * 2.3 + 4.0, z * 2.3))
		c = c.lerp(C_TRAIL, worn)
		grass = lerpf(grass, 0.5, tr)
		h -= 0.005 * tr
		if tr > 0.5:
			kind = "trail"
	fo_path = tr
	# 숲 밀도: 길에서 멀고 숲 쪽일수록, 큰 덩이로 모임
	var near := minf(d_ring, minf(d1, d2))
	var fk := fm * WorldNoise.sstep(0.35, 0.8, near) * WorldNoise.sstep(0.3, 0.45, WorldNoise.fbm(x * 0.38 + 11.0, z * 0.38 + 4.0))
	if fk > 0.5:
		kind = "forest"
	# 들의 끝: 멀리 보이는 너른 들의 높이와 빛깔로 섞음
	if fade < 1.0:
		var t2 := 1.0 - fade
		h = lerpf(h, far_y(x, z, maxf(r, r_in)) + 0.006, t2)
		c = c.lerp(C_FAR, t2)
		fk *= fade
		grass = lerpf(grass, 0.8, t2)
	c.a = clampf(grass, 0.0, 1.0)
	fo_h = h
	fo_c = c
	fo_snow = 0.0  # 눈 없음(여름 숲은 구역 설정의 snow 가 거짓이라 땅이 눈을 셈하지 않음)
	fo_kind = kind
	fo_fk = fk
