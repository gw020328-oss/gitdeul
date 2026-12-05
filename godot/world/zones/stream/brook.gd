class_name StreamBrook
extends RefCounted
## 봄 냇가의 냇물 한 줄기. 웹 판 world3d.js(615df0a)의 BRK, brookZ, brookAt 을 옮김.
##
## - 냇물의 가운데 선은 판의 가운데 줄(r = 0, 처음 땅의 여울 둘과 깊은 물 하나가 놓인 줄)을 따라 x 쪽으로 감
## - 판 안에서는 그 줄 안에서 살짝 휘는 좁은 물줄기(반폭 0.23, 약 0.6m)이고, 판 밖으로 나가면 넓어지며 굽이치고
##   여울(얕고 넓음)과 소(좁고 깊음)가 번갈아 옴. x 가 커지는 쪽이 아래(흐르는 쪽)
## - 물줄기는 칸이 아니라 풍경. 규칙(모델 판단, 돈, 칸)에 들지 않음
## - 셈은 모두 웹 판의 땅 단위(1 = 2.7m). 상태 없는 셈이라 어디서 불러도 됨
## 웹 판과 같은 값이 나오는지 tests/zone_stream/test_stream_brook.gd 가 dev/brook_golden.json 으로 지킴

const HW_B := 0.23  # 판 안 물줄기의 반폭
const D_B := 0.065  # 판 안 물줄기의 가운데 깊이
## 빛깔(웹 판 BRK. 0~1 값 그대로, 땅의 꼭짓점 빛깔처럼 sRGB 로 씀)
const MEADOW := Color(0.58, 0.67, 0.35)
const GRAVEL := 0.64
const BED := Color(0.56, 0.5, 0.37)

var zone_r := 3.759  # 구역 반지름(땅 단위). 웹 판 W3.zoneR
var wl := -0.05  # 물의 높이(땅 단위). Content.vis_wl()


func _init(zr: float = 3.759, water_level: float = -0.05) -> void:
	zone_r = zr
	wl = water_level


## 둑의 가운데 선(웹 판 BRK.levZ)
static func lev_z(x: float) -> float:
	return 0.25 * sin(x * 0.17 + 0.4)


## 냇물의 가운데 선의 z (웹 판 brookZ)
func z_at(x: float) -> float:
	var o := WorldNoise.sstep(zone_r - 0.4, zone_r + 3.6, absf(x))
	var bend := 1.05 * sin(x * 0.29 - 1.2) + 0.98 if x < 0.0 else 1.2 * sin(x * 0.27 + 2.1) - 1.03
	return 0.13 * sin(x * 1.05 + 0.5) + o * bend


## 그 자리의 냇물 (웹 판 brookAt). 돌려주는 것
##   d    가운데 선에서 그 자리까지(부호 있음, 선에 수직)    ad  그 절댓값
##   hw   반폭      dc  가운데 깊이      bed 그 자리 바닥 높이(물줄기 안일 때의 높이)
##   out  판 밖일수록 1     rif 여울     pol 소     curv 선의 굽음
##   fx, fz  흐르는 쪽(단위 벡터)     sp  빠르기 0~1
func at(x: float, z: float) -> Dictionary:
	var z0 := z_at(x)
	var zm := z_at(x - 0.05)
	var zp := z_at(x + 0.05)
	var dzx := (zp - zm) / 0.1
	var k := 1.0 / sqrt(1.0 + dzx * dzx)
	var out := WorldNoise.sstep(zone_r - 0.25, zone_r + 2.4, absf(x))
	var rp := sin(x * 0.62 + 1.7)
	var rif := WorldNoise.sstep(0.25, 0.75, rp) * out
	var pol := WorldNoise.sstep(0.25, 0.75, -rp) * out
	var d := (z - z0) * k
	var hw := lerpf(HW_B, 0.56, out) * (1.0 + 0.3 * rif - 0.14 * pol)
	var dc := lerpf(D_B, 0.13, out) * (1.0 - 0.6 * rif) + 0.2 * pol
	var e := d / hw
	return {
		"d": d, "ad": absf(d), "out": out, "rif": rif, "pol": pol,
		"curv": (zp + zm - 2.0 * z0) / 0.0025,
		"hw": hw, "dc": dc, "bed": wl - dc * maxf(0.0, 1.0 - e * e),
		"fx": k, "fz": dzx * k, "sp": lerpf(0.75, 1.0, rif) * (1.0 - 0.7 * pol),
	}


## 냇물이 파 내린 땅의 높이: 물줄기 안이면 바닥, 밖이면 물가에서 0.55 기울기로 올라옴 (웹 판 computeLand 와 fieldAt 의 bank)
func carve(b: Dictionary) -> float:
	var ad: float = b.ad
	var hw: float = b.hw
	return b.bed if ad < hw else wl + (ad - hw) * 0.55


## 젖은 바닥 빛을 섞는 양(물줄기 안이 1 쪽)
static func bed_mix(b: Dictionary) -> float:
	return 1.0 - WorldNoise.sstep(b.hw - 0.06, b.hw + 0.1, b.ad)


## 물 그물의 꼭짓점에 굽는 빠르기: 물가에서 줄고, 깊을수록 줄음 (웹 판 brookWaterMesh)
static func water_speed(b: Dictionary, depth: float) -> float:
	var near := 1.0 - WorldNoise.sstep(b.hw + 0.35, b.hw + 1.3, b.ad)
	return b.sp * near * (1.0 - 0.65 * WorldNoise.sstep(0.07, 0.3, depth))
