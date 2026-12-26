class_name CoastField
extends RefCounted
## 가을 바닷가 둘레의 한 자리 셈(웹 판 world3d.js fieldAt의 kd === 'coast' 몫, layoutField의 coast 줄, seaX, farY의 바다 쪽).
## 순수 셈이라 땅(Terrain) 없이 시험함. 이음매가 오면 zone.gd의 field_at이 이것을 부름.
## 자리와 높이는 웹 판의 땅 단위. 서쪽(-x)이 바다고 동쪽(+x)이 뭍. 웹 판도 u,v(바라보는 쪽 좌표)가 아니라 x,z를 그대로 씀.
## 빛깔은 sRGB. 그림 방향의 가을 바닷가 빛깔표(갯벌 8B7768, 모래 E5CD9E, 칠면초 B4544A, 갈대 D8B67A) 쪽으로 맞춤.
##
## 판 p의 열쇠(Dictionary):
##   zr       구역 반지름   field_r  걸을 수 있는 둘레   r_in  너른 들이 시작되는 곳
##   base_h   바탕 칸의 높이   base_c  바탕 칸 빛깔   wl  물높이(땅 단위)
##   und      Callable(x, z, r) -> 판에서 멀수록 살짝 오르내림(땅의 und)
## 결과: {h, c, kind, path}. kind: sand, flat, salt, creek, sea, reclaim, dike

const C_SAND := Color("e5cd9e")
const C_GREEN := Color("9a9a66")      # 갯벌 둑 앞 풀 덮인 모래
const C_FLAT := Color("6a5f54")       # 젖은 갯벌(8B7768을 젖은 만큼 어둡게)
const C_SALT := Color("a8644f")       # 칠면초 띠(B4544A를 땅빛으로 낮춤)
const C_CREEK := Color("5f6f72")      # 갯골 바닥
const C_RECLAIM := Color("c9ae8a")    # 둑 뒤 간척지
const C_DIKE_LO := Color("a39a69")
const C_DIKE_HI := Color("c9bd91")
const C_PATH := Color("d6bf94")       # 밟힌 길
const C_FAR := Color("c7b38a")        # 들 끝(구역의 farColor 0.78, 0.7, 0.54 쪽)


## 갯벌 둑의 자리 x (웹 판 seaX). xd0 = zr + 1.6
static func sea_x(z: float, xd0: float) -> float:
	return xd0 + 0.3 * sin(z * 0.25 + 0.6)


## 들 너머 너른 들의 높이. 서쪽(바다 쪽)은 아래로 꺼짐 (웹 판 farY의 sea 몫)
static func far_y(p: Dictionary, x: float, z: float, d: float) -> float:
	var r_in: float = p["r_in"]
	var sk := WorldNoise.sstep(-r_in * 0.35, -r_in - 0.5, x)
	var base: float = p["base_h"] - 0.012 + (WorldNoise.fbm(x * 0.15 + 2.0, z * 0.15) - 0.5) * 0.3 * WorldNoise.sstep(r_in + 1.0, r_in + 8.0, d)
	return base * (1.0 - sk) - 0.7 * sk


## 첫째 갯골의 자리 x (땅 단위)
static func creek_x1(z: float, zr: float) -> float:
	return -(zr + 0.1) + 0.5 * sin(z * 0.42 + 0.5) + 0.2 * sin(z * 1.05 + 2.0)


## 탐조대 자리 둘(땅 단위. 웹 판 layoutField coast 줄)
static func hides(zr: float) -> Array[Vector2]:
	var xd0 := zr + 1.6
	return [Vector2(sea_x(2.0, xd0), 2.0), Vector2(cos(1.75) * (zr + 1.2), sin(1.75) * (zr + 1.2))]


## 갯벌 카메라 자리(땅 단위): 판의 남서쪽 가장자리 바로 밖 갯벌. 펄과 섞인 칸이 모인 판 쪽을 봄. 썰물에만 걸어 들어감
static func mud_cam(zr: float) -> Vector2:
	return Vector2.from_angle(-2.2) * (zr + 0.35)


## 먼 마을 자리: 각, 거리, 채 수 (웹 판 FL.village)
static func village(field_r: float) -> Dictionary:
	return {"a": -0.35, "r": field_r - 1.3, "n": 5}


static func _mix(c: Color, rgb: Color, t: float) -> Color:
	return Color(lerpf(c.r, rgb.r, t), lerpf(c.g, rgb.g, t), lerpf(c.b, rgb.b, t), 1.0)


static func at(p: Dictionary, x: float, z: float) -> Dictionary:
	var zr: float = p["zr"]
	var fr: float = p["field_r"]
	var wl: float = p["wl"]
	var r := sqrt(x * x + z * z)
	var jit := 0.975 + 0.05 * WorldNoise.vnoise(x * 0.8, z * 0.8)
	var away := WorldNoise.sstep(zr + 0.5, zr + 3.2, r)
	var fade := WorldNoise.sstep(fr + 1.9, fr + 0.3, r)
	var lift: float = (p["und"] as Callable).call(x, z, r)
	var ground := maxf(float(p["base_h"]) + lift, wl + 0.03)
	var h := ground
	var c: Color = (p["base_c"] as Color) * jit
	var kind := "sand"
	var path := 0.0
	var shore := -zr * 0.5 + (WorldNoise.fbm(z * 0.4, 3.3) - 0.5) * 0.6
	# 갯벌이 끝나고 바다가 트이는 곳. 웹 판은 둘레 끝(fr-1.6)이었으나 그림에서 바다로 안 읽혀 판 바로 옆으로 당김(zr+1.0). 가꾸는 화면에 바다가 들어옴
	var flat_end := -(zr + 1.0)
	var xd0 := zr + 1.6
	var xd := sea_x(z, xd0)
	c = _mix(c, C_SAND * jit, away)
	if x > shore + 1.2:
		var g := WorldNoise.sstep(shore + 1.2, shore + 3.0, x) * (1.0 - WorldNoise.sstep(xd - 0.6, xd - 0.3, x)) * WorldNoise.sstep(0.35, 0.55, WorldNoise.fbm(x * 0.5, z * 0.5 + 3.0))
		c = _mix(c, C_GREEN * jit, g * away)
	if x < shore:
		# 갯벌: 물가에서 서쪽으로 평평하고 젖음. 위쪽에 칠면초 띠, 갯골 둘, 끝에 바다
		var b := WorldNoise.sstep(shore, shore - 0.8, x)
		var wetk := 0.9 + 0.2 * WorldNoise.vnoise(x * 0.6, z * 0.6)
		h = lerpf(h, wl + 0.006 + 0.003 * sin(z * 14.0 + x * 3.0), b)
		c = _mix(c, C_FLAT * wetk, b)
		if b > 0.5:
			kind = "flat"
		var salt := WorldNoise.sstep(0.5, 0.62, WorldNoise.fbm(x * 1.4 + 5.0, z * 1.4)) * WorldNoise.sstep(shore - 2.6, shore - 1.4, x) * (1.0 - WorldNoise.sstep(shore - 0.4, shore - 0.1, x)) * 0.75
		if salt > 0.0:
			c = _mix(c, C_SALT, salt * 0.8 * fade)
			if salt > 0.4 and kind == "flat":
				kind = "salt"
		var cx1 := creek_x1(z, zr)
		var cx2 := -(zr + 5.6) + 0.9 * sin(z * 0.5 + 1.7)  # 바다 안으로 들어가 거의 안 보임
		var dc := minf(absf(x - cx1), absf(x - cx2) * 1.3)
		var ck := (1.0 - WorldNoise.sstep(0.16, 0.36, dc)) * b * fade
		if ck > 0.0:
			h = lerpf(h, wl - 0.11, ck)
			c = _mix(c, C_CREEK, ck)
			if ck > 0.5:
				kind = "creek"
		var sea := WorldNoise.sstep(flat_end, flat_end - 1.2, x)
		if sea > 0.0:
			h = lerpf(h, wl - 0.42, sea)
			if sea > 0.5:
				kind = "sea"
	if x > xd + 0.4:
		var rc := WorldNoise.sstep(xd + 0.4, xd + 1.0, x)
		c = _mix(c, C_RECLAIM * jit, rc)
		if rc > 0.5:
			kind = "reclaim"
	# 갯벌 둑: 위는 평평하고 옆은 비탈
	var dw := absf(x - xd)
	var dk := WorldNoise.dike(dw, 0.26, 0.36) * fade
	if dk > 0.0:
		h = lerpf(h, ground + 0.11, dk)
		var top := 1.0 - WorldNoise.sstep(0.18, 0.26, dw)
		c = _mix(c, C_DIKE_LO.lerp(C_DIKE_HI, top), dk)
		if dk > 0.6:
			kind = "dike"
	# 모래밭 위 밟힌 길 한 줄과 둑 위의 길
	var sp := (1.0 - WorldNoise.sstep(0.15, 0.21, absf(z - 0.25 * sin(x * 0.6)))) * (1.0 if (x > 0.0 and x < xd) else 0.0) * fade
	if sp > 0.0:
		c = _mix(c, C_PATH, sp * 0.8)
	path = maxf(sp, (1.0 - WorldNoise.sstep(0.18, 0.26, dw)) * fade)
	# 들의 끝: 멀리 보이는 너른 들(서쪽은 바다)의 높이와 빛깔로 섞음
	if fade < 1.0:
		var t2 := 1.0 - fade
		h = lerpf(h, far_y(p, x, z, maxf(r, float(p["r_in"]))) + 0.006, t2)
		c = _mix(c, C_FAR, t2)
	return {"h": h, "c": c, "kind": kind, "path": path}
