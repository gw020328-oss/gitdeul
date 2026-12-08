class_name FieldZone
extends WorldZone
## 겨울 들녘(구역 id "field"). 약속(world/world_zone.gd)을 따르는 첫 구역이고, 구역 폴더가 비었을 때 물러날 곳.
## 웹 판 world3d.js 의 들녘 몫(layoutField, fieldAt 의 kd === 'field', genCell, genFieldCell, genFieldExtras, buildFar)과
## KEYS(하루의 빛), visuals.js 의 칸 표를 그림 방향대로 옮긴 것. 12월 2~3일에 world/ 의 각 파일에 있던 것을 그대로 모음(그림이 화소까지 같음).

const U := Terrain.U
const DIR := "res://assets/props/field/"

## 땅의 빛깔 (sRGB). 들녘 빛깔표(docs/그림_방향.md)의 볏짚 빛 둘레
const C_BUND := Color("b8a676")
const C_SNOW := Color("f0ebe3")
const C_PADDY := Color("c8a76c")
const C_FLOOD := Color("7d7262")
const C_BUND_F := Color("b4a175")
const C_DITCH := Color("7b6e58")
const C_ROAD := Color("ab9a7d")
const C_RUT := Color("8c7a60")
const C_FAR := Color("c6ae78")

## 하루의 빛. 해는 낮게, 그늘은 보랏빛, 해 질 녘은 웹 판보다 덜 붉게, 밤은 읽히게(world/README.md "하늘과 빛")
const KEYS := [
	{"t": 0.00, "el": 0.13, "az": -2.5, "sun": "ffc9a6", "si": 1.52, "amb": "8a7fb2", "ae": 0.55, "top": "8f9dc8", "hor": "efc9b8", "fog": "dcc6c2", "glow": 0.7, "cl": "ffe2d0", "cs": "a49ab8", "stars": 0.15, "ex": 1.0},
	{"t": 0.15, "el": 0.30, "az": -2.9, "sun": "ffe0c0", "si": 1.92, "amb": "8e86b4", "ae": 0.62, "top": "a9bdd8", "hor": "f1d8c0", "fog": "e5d5c6", "glow": 0.5, "cl": "fff6ec", "cs": "c2bccf", "stars": 0.0, "ex": 1.0},
	{"t": 0.40, "el": 0.46, "az": -3.5, "sun": "ffe9d2", "si": 2.08, "amb": "9088b4", "ae": 0.64, "top": "a9bdd8", "hor": "f1d8c0", "fog": "e5d5c6", "glow": 0.4, "cl": "fff8f0", "cs": "c6c1d2", "stars": 0.0, "ex": 1.0},
	{"t": 0.62, "el": 0.28, "az": -4.2, "sun": "ffdcb8", "si": 1.95, "amb": "8d84b2", "ae": 0.62, "top": "a6b8d6", "hor": "f2d4b8", "fog": "e6d2c0", "glow": 0.55, "cl": "fff0e0", "cs": "c4b9cc", "stars": 0.0, "ex": 1.0},
	{"t": 0.74, "el": 0.12, "az": -4.6, "sun": "ffc59c", "si": 2.08, "amb": "917fae", "ae": 0.62, "top": "9da2cc", "hor": "f0c2a2", "fog": "e2b39b", "glow": 0.85, "cl": "ffd8b8", "cs": "a58fb2", "stars": 0.0, "ex": 1.0},
	# 해 질 녘 끝(시안): 해가 지평선에 닿는 때의 푸른 보라. 해 질 녘(살구)에서 밤(남색)으로 곧장 섞으면 그 사이가 붉은 연보라가 되어 하나 넣음
	# 약한 시안은 sun e0b4bc, amb 7a70a0, top 5a5a8c, hor a88ea8, fog 9a8aa4, glow 0.5, cl c0a8c0, cs 625e88, stars 0.2, ex 1.06, acc_warm 0.5
	{"t": 0.78, "el": 0.0, "az": -4.6, "sun": "d0b0c8", "si": 0.35, "amb": "6e6c9c", "ae": 0.58, "top": "4a5088", "hor": "8a84b0", "fog": "7a78a4", "glow": 0.45, "cl": "a49cc4", "cs": "565a86", "stars": 0.25, "ex": 1.08, "acc_warm": 0.2},
	{"t": 0.82, "el": 0.42, "az": -1.2, "sun": "a8b8ea", "si": 0.67, "amb": "5a5c8c", "ae": 0.55, "top": "28305a", "hor": "4b4d78", "fog": "3e4268", "glow": 0.25, "cl": "5f6390", "cs": "3c3f66", "stars": 0.8, "ex": 1.15},
	{"t": 1.00, "el": 0.55, "az": -1.8, "sun": "a0b2e6", "si": 0.61, "amb": "4f5284", "ae": 0.5, "top": "1f2650", "hor": "3d406a", "fog": "353a60", "glow": 0.2, "cl": "4f5482", "cs": "33375e", "stars": 1.0, "ex": 1.15},
]

## 칸의 생김새 가운데 규칙에 없는 것(흙빛, 자라는 것, 눈, 울퉁불퉁함). 높이(h)는 Content.vis_h
const LOOKS := {
	"paddy": {"c": "c9a86e", "veg": "stubble", "snow": -0.08},
	"paddy+watergate": {"c": "7a6a52", "veg": "stubble", "snow": -1.0},
	"marsh": {"c": "a09a68", "veg": "marsh", "snow": -0.25, "rough": 0.13},
	"water": {"c": "6a6c62", "veg": "", "snow": -1.0, "rough": 0.05},
	"reedbed": {"c": "b59c6a", "veg": "reed", "snow": -0.16, "rough": 0.04},
	"grass": {"c": "c2b07a", "veg": "grass", "snow": 0.0},
	"wood": {"c": "8a8160", "veg": "pine", "snow": 0.1, "rough": 0.1},
	"house": {"c": "bba684", "veg": "yard", "snow": -0.02},
	"greenhouse": {"c": "a99c82", "veg": "", "snow": -0.3},
	"path": {"c": "b09674", "veg": "", "snow": -0.5},
	"pavilion": {"c": "b2a27a", "veg": "yard", "snow": -0.3},
}

## 먼 산: 안쪽 반지름, 바깥 반지름, 가장 높은 곳(땅 단위), 씨앗, 아래 빛, 위 빛, 꼭대기 눈
const RIDGES := [
	[12.5, 20.0, 2.0, 3, "9c8a7c", "bca99c", 0.0],
	[21.0, 31.0, 6.0, 1, "9a8698", "b9a6b6", 0.3],
	[34.0, 50.0, 13.0, 2, "8f7ea2", "c2b4cc", 0.55],
	[54.0, 76.0, 22.0, 5, "a99cbc", "ddd5e4", 0.85],
]

const PROPS := {  # 이름 -> 멀리서 끄는 거리의 갈래(vis), 그림자. 자리는 DIR + 이름 + ".glb" (wire 는 가는 상자)
	"grass_tuft": {"vis": "small", "shadow": false},
	"stone_small": {"vis": "small", "shadow": false},
	"bush": {"vis": "mid", "shadow": true},
	"reed_clump": {"vis": "mid", "shadow": true},
	"straw_sheaves": {"vis": "mid", "shadow": true},
	"straw_sheaves_b": {"vis": "mid", "shadow": true},
	"straw_sheaves_c": {"vis": "mid", "shadow": true},
	"straw_sheaves_d": {"vis": "mid", "shadow": true},
	"water_gate": {"vis": "mid", "shadow": true},
	"sign_post": {"vis": "mid", "shadow": true},
	"fence": {"vis": "mid", "shadow": true},
	"stone_big": {"vis": "big", "shadow": true},
	"bale_wrap": {"vis": "big", "shadow": true},
	"straw_stack": {"vis": "big", "shadow": true},
	"straw_stack_b": {"vis": "big", "shadow": true},
	"straw_stack_c": {"vis": "big", "shadow": true},
	"bare_tree": {"vis": "big", "shadow": true},
	"snow_pine": {"vis": "big", "shadow": true},
	"power_pole": {"vis": "big", "shadow": true},
	"bird_hide": {"vis": "big", "shadow": true},
	"farm_hut": {"vis": "big", "shadow": true},
	"greenhouse": {"vis": "big", "shadow": true},
	"pavilion": {"vis": "big", "shadow": true},
	"sotdae": {"vis": "big", "shadow": true},
	"pine_far": {"vis": "far", "shadow": false},
	"wire": {"vis": "big", "shadow": false},
}

## 볏단과 낟가리의 여러 꼴(12월 7일 모형 다시 만들기). 칸의 씨앗 난수로 고르고, 줄지어 놓는 곳은 이웃끼리 다른 꼴
const SHEAVES := ["straw_sheaves", "straw_sheaves_b", "straw_sheaves_c", "straw_sheaves_d"]
const STACKS := ["straw_stack", "straw_stack_b", "straw_stack_c"]

## 둘째 둑길의 자리(땅 단위). layout 에서 정함
var ub := 0.0


func light_keys() -> Array:
	return KEYS


## 겨울 들녘은 눈이 내림(웹 판 content.js 의 snow). 안개와 밝기는 바탕 값 그대로
func env_values() -> Dictionary:
	var e := super()
	e["snow"] = true
	return e


func looks() -> Dictionary:
	return LOOKS


func colors() -> Dictionary:
	return {"snow": C_SNOW, "bund": C_BUND, "far": C_FAR}


func ridges() -> Array:
	return RIDGES


func plain_color() -> Color:
	return C_FAR


func props() -> Dictionary:
	var out := {}
	for nm in PROPS:
		var p: Dictionary = PROPS[nm].duplicate()
		if nm != "wire":
			p["path"] = DIR + nm + ".glb"
		out[nm] = p
	return out


func terrain_params(t: Terrain) -> Dictionary:
	return {"ruts": 1.0, "road_u": ub, "view_ca": t.ca, "view_sa": t.sa}


## 둑길 둘과 탐조대 둘 (웹 판 layoutField 의 field)
func layout(t: Terrain) -> void:
	t.view_a = -0.6
	t.ca = cos(t.view_a)
	t.sa = sin(t.view_a)
	ub = t.zone_r + 2.5
	t.hides = [uv(t, road_u(1.9) - 0.75, 1.9), uv(t, -(t.zone_r + 1.7), road_v(-(t.zone_r + 1.7)) - 0.78)]


## 바라보는 쪽 좌표(u 앞, v 옆)에서 땅 자리로
func uv(t: Terrain, u: float, v: float) -> Vector2:
	return Vector2(u * t.ca - v * t.sa, u * t.sa + v * t.ca)


## 첫째 둑길(바라보는 쪽을 따라 감)
func road_v(u: float) -> float:
	return 0.55 * sin(u * 0.16 + 0.7) + 0.25 * sin(u * 0.37 + 2.0) - 0.55 * sin(0.7) - 0.25 * sin(2.0)


## 둘째 둑길(옆으로 감)
func road_u(v: float) -> float:
	return ub + 0.4 * sin(v * 0.21 + 1.0)


func far_y(t: Terrain, x: float, z: float, d: float) -> float:
	return t.base_h - 0.012 + (WorldNoise.fbm(x * 0.15 + 2.0, z * 0.15) - 0.5) * 0.3 * WorldNoise.sstep(t.r_in + 1.0, t.r_in + 8.0, d)


## 둘레의 들의 한 자리(땅 단위): 높이, 빛깔, 눈, 길인지, 무엇인지. 결과는 fo_ 값들에 (웹 판 fieldAt의 들녘 몫)
func field_at(t: Terrain, x: float, z: float) -> void:
	var r := sqrt(x * x + z * z)
	var u := x * t.ca + z * t.sa
	var v := -x * t.sa + z * t.ca
	var zr := t.zone_r
	# 웹 판의 0.94~1.06 얼룩(지름 1.2m)은 털 결처럼 보여서 넓고 옅게 바꿈
	var jit := 0.975 + 0.05 * WorldNoise.vnoise(x * 0.8, z * 0.8)
	var away := WorldNoise.sstep(zr + 0.5, zr + 3.2, r)
	var fade := WorldNoise.sstep(t.field_r + 1.9, t.field_r + 0.3, r)
	var lift := t.und(x, z, r)
	var ground := maxf(t.base_h + lift, t.wl + 0.03)
	var h := ground
	var c := t.base_c * jit
	var sn := t.base_snow
	var path := 0.0
	var kind := "plain"
	# 겨울 논: 살짝 휜 논배미. 배미마다 높이가 조금 달라 둑이 낮은 계단이 됨
	var wu := u + (WorldNoise.fbm(x * 0.2 + 3.0, z * 0.2) - 0.5) * 1.7 + (WorldNoise.fbm(x * 0.55, z * 0.55 + 6.0) - 0.5) * 0.35
	var wv := v + (WorldNoise.fbm(x * 0.19 + 8.0, z * 0.19 + 1.0) - 0.5) * 1.5 + (WorldNoise.fbm(x * 0.6 + 2.0, z * 0.6) - 0.5) * 0.3
	var PU := 2.7
	var PV := 1.9
	var pu := wu + 0.4
	var pv := wv + 0.2
	var iu := floorf(pu / PU)
	var iv := floorf(pv / PV)
	var fu := pu - iu * PU
	var fv := pv - iv * PV
	var keep_u := WorldNoise.hash2(iu if fu < PU / 2.0 else iu + 1.0, iv + 50.0) > 0.22
	var keep_v := WorldNoise.hash2(iu + 70.0, iv if fv < PV / 2.0 else iv + 1.0) > 0.22
	var bd := minf(minf(fu, PU - fu) if keep_u else 9.0, minf(fv, PV - fv) if keep_v else 9.0)
	var cu := (iu + 0.5) * PU - 0.4
	var cv := (iv + 0.5) * PV - 0.2
	var pcx := cu * t.ca - cv * t.sa
	var pcz := cu * t.sa + cv * t.ca
	var floor_h := maxf(t.base_h + t.und(pcx, pcz, sqrt(pcx * pcx + pcz * pcz)) - 0.012, t.wl + 0.025)
	# 배미마다 아주 조금 다른 볏짚 빛 (줄무늬 대신 넓은 빛깔 차이)
	var tone := 0.96 + 0.08 * WorldNoise.hash2(iu + 11.0, iv + 3.0)
	kind = "paddy"
	h = lerpf(h, floor_h, away)
	c = c.lerp(C_PADDY * Color(tone * jit, tone * jit, tone * jit), away)
	sn = lerpf(sn, -0.06, away)
	var frozen := WorldNoise.hash2(iu, iv) < 0.16 and floor_h < t.wl + 0.09
	if frozen:
		var tf := WorldNoise.sstep(0.07, 0.16, bd) * away * fade
		h = lerpf(h, t.wl - 0.022, tf)
		c = c.lerp(C_FLOOD, tf)
		sn = lerpf(sn, -1.0, tf)
		if tf > 0.5:
			kind = "flood"
	var bt := (1.0 - WorldNoise.sstep(0.03, 0.085, bd)) * away * fade
	h += 0.04 * bt
	c = c.lerp(C_BUND_F, bt)
	sn = lerpf(sn, -0.12, bt)
	if bt > 0.6:
		kind = "bund"
	# 작은 물길: 둘째 둑길 옆을 굽이쳐 흐름
	var dc := absf(u - road_u(v) - 0.9 - 0.28 * sin(v * 0.43))
	var ct := (1.0 - WorldNoise.sstep(0.09, 0.19, dc)) * away * fade
	if ct > 0.0:
		h = lerpf(h, t.wl - 0.06, ct)
		c = c.lerp(C_DITCH, ct)
		sn = lerpf(sn, -1.0, ct)
		if ct > 0.5:
			kind = "ditch"
	# 둑길 둘: 살짝 굽은 흙길. 판까지 이어짐. 바퀴 자국은 셰이더가 그림(꼭짓점보다 가늘어서)
	var da := absf(v - road_v(u))
	var db := absf(u - road_u(v))
	var rt := maxf(WorldNoise.dike(da, 0.26, 0.2), WorldNoise.dike(db, 0.24, 0.18)) * fade
	if rt > 0.0:
		var top := ground + 0.045 * away
		h = lerpf(h, top, rt)
		c = c.lerp(C_ROAD, rt)
		sn = lerpf(sn, -0.45, rt)
		if rt > 0.6:
			kind = "road"
	path = maxf(1.0 - WorldNoise.sstep(0.24, 0.3, da), 1.0 - WorldNoise.sstep(0.22, 0.28, db)) * fade
	# 들의 끝: 멀리 보이는 너른 들의 높이와 빛깔로 섞음
	if fade < 1.0:
		var t2 := 1.0 - fade
		h = lerpf(h, far_y(t, x, z, maxf(r, t.r_in)) + 0.006, t2)
		c = c.lerp(C_FAR, t2)
	c.a = 1.0
	t.fo_h = h
	t.fo_c = c
	t.fo_snow = sn
	t.fo_path = path
	t.fo_kind = kind


# ---------------------------------------------------------------- 흩뿌림

func board_cell(s: Scatter, key: String) -> Array:
	var list := []
	var tile: String = s.terrain.tiles.get(key, "grass")
	var look := s.terrain.look(tile)
	var veg: String = look.get("veg", "")
	var r := WorldNoise.NoiseRng.new(WorldNoise.hash_str(key) * 31 + 5)
	var d := s.density
	var c := WorldHex.center_k(key)
	var solids: Array[Vector3] = []
	var trees: Array[Vector3] = []
	var face := 0.677  # 가꾸는 화면의 처음 카메라 쪽(웹 판 TD.az)을 바라봄
	match veg:
		"stubble":
			for i in roundi(24 * d):
				var p := s.rnd_in(key, r)
				if s.terrain.snow_at_u(p.x, p.y) > 0.55:
					r.next()
					continue
				s.tuft(list, p, r, "stub")
			# 볏단 세움: 웹 판의 작은 볏짚 더미 넷을 두 무더기로
			var si := int(r.next() * SHEAVES.size())
			for i in 2:
				var p := s.rnd_in(key, r, 0.3)
				si = (si + 1 + int(r.next() * 2.0)) % SHEAVES.size()
				s.put(list, SHEAVES[si], p.x, maxf(s.h_at(p), s.terrain.wl) - 0.01, p.y, r.next() * TAU, Vector3.ONE * (0.6 + r.next() * 0.15))
			if s.terrain.items.has(key) and s.terrain.items[key].get("watergate", false):
				s.put(list, "water_gate", c.x + 0.3, s.h_at(Vector2(c.x + 0.3, c.y)), c.y, PI / 2, Vector3.ONE)
		"grass", "yard":
			for i in roundi((18 if veg == "grass" else 8) * d):
				s.tuft(list, s.rnd_in(key, r), r, "dry")
			for i in 2:
				if r.next() < 0.6:
					s.stone(list, s.rnd_in(key, r), r)
			if veg == "grass" and r.next() < 0.35:
				var p := s.rnd_in(key, r, 0.2)
				s.put(list, "bush", p.x, s.h_at(p) - 0.01, p.y, r.next() * TAU, Vector3.ONE * (0.8 + r.next() * 0.4), Color(1.0, 0.97, 0.94))
		"marsh":
			for i in roundi(12 * d):
				s.tuft(list, s.rnd_in(key, r), r, "marsh")
			for i in 3:
				var p := s.rnd_in(key, r, 0.1)
				s.put(list, "reed_clump", p.x, maxf(s.h_at(p), s.terrain.wl) - 0.02, p.y, r.next() * TAU, Vector3.ONE * (0.6 + r.next() * 0.35))
		"reed":
			for i in roundi(9 * maxf(d, 0.6)):
				var p := s.rnd_in(key, r, 0.04)
				s.put(list, "reed_clump", p.x, maxf(s.h_at(p), s.terrain.wl) - 0.02, p.y, r.next() * TAU, Vector3.ONE * (0.75 + r.next() * 0.4), Color(1.0 + r.next() * 0.05, 1.0, 0.95))
		"pine":
			# 웹 판(world3d.js genCell 의 pine)처럼 한 칸에 다섯 그루, 키 1.9~2.8m(땅 단위 0.8 x 0.9~1.3).
			# 칸의 폭이 2.9m라 이보다 크면 가꾸는 화면에서 뒤 칸을 가림. glb(키 6.66m)를 줄이고 옆으로 조금 넓혀 두툼하게
			for i in 5:
				var p := s.rnd_in(key, r, 0.22)
				var ps := 0.8 * (0.9 + r.next() * 0.4) * U / 6.66
				var h := s.h_at(p)
				s.put(list, "snow_pine", p.x, h - 0.01, p.y, r.next() * TAU, Vector3(ps * 1.3, ps, ps * 1.3), Color(0.95 + r.next() * 0.1, 0.95 + r.next() * 0.1, 0.95 + r.next() * 0.1))
				solids.append(Vector3(p.x * U, p.y * U, 0.2))
				trees.append(Vector3(p.x * U, h * U + 6.66 * ps * 0.42, p.y * U))
			if r.next() < 0.5:
				var p := s.rnd_in(key, r, 0.15)
				s.put(list, "bush", p.x, s.h_at(p) - 0.01, p.y, r.next() * TAU, Vector3.ONE * (0.7 + r.next() * 0.3))
			for i in roundi(5 * d):
				s.tuft(list, s.rnd_in(key, r), r, "dry", 0.9)
	match tile:
		"house":
			s.put(list, "farm_hut", c.x, s.h_at(c) - 0.01, c.y, face, Vector3.ONE * 0.8)
			solids.append(Vector3(c.x * U, c.y * U, 1.4))
		"greenhouse":
			s.put(list, "greenhouse", c.x, s.h_at(c) - 0.01, c.y, face, Vector3.ONE * 0.9)
			solids.append(Vector3(c.x * U, c.y * U, 1.3))
		"pavilion":
			s.put(list, "pavilion", c.x, s.h_at(c) - 0.01, c.y, face, Vector3.ONE * 0.75)
		"path":
			for i in 6:
				s.stone(list, s.rnd_in(key, r, 0.1), r, 0.6)
	s.board_solids[key] = solids
	s.perches[key] = trees
	return list


## 둘레의 들 한 칸 (웹 판 genFieldCell 의 들녘 몫)
func field_cell(s: Scatter, key: String, bag: Dictionary) -> void:
	var c := WorldHex.center_k(key)
	var rc := c.length()
	if rc > s.terrain.field_r + 1.4:
		return
	var r := WorldNoise.NoiseRng.new(WorldNoise.hash_str(key) * 17 + 3)
	var zr := s.terrain.zone_r
	var far_cell := rc > s.terrain.field_r - 0.5
	var dens := s.density * (1.0 - 0.6 * WorldNoise.sstep(zr + 2.0, s.terrain.field_r, rc))
	var tmp := []
	for i in roundi(9 * dens):
		var p := s.rnd_in(key, r)
		s.terrain.field_at(p.x, p.y)
		if s.terrain.fo_kind != "paddy" or s.terrain.snow_at_u(p.x, p.y) > 0.5:
			continue
		s.tuft(tmp, p, r, "stub")
	for i in roundi(6 * dens):
		var p := s.rnd_in(key, r)
		s.terrain.field_at(p.x, p.y)
		if s.terrain.fo_kind == "bund" or s.terrain.fo_kind == "plain" or (s.terrain.fo_kind == "ditch" and r.next() < 0.5):
			s.tuft(tmp, p, r, "dry")
	for i in roundi(2 * dens):
		var p := s.rnd_in(key, r)
		s.terrain.field_at(p.x, p.y)
		if s.terrain.fo_kind == "ditch":
			s.put(tmp, "reed_clump", p.x, maxf(s.h_at(p), s.terrain.wl) - 0.02, p.y, r.next() * TAU, Vector3.ONE * (0.55 + r.next() * 0.3))
	if r.next() < 0.35 * dens:
		var p := s.rnd_in(key, r)
		s.terrain.field_at(p.x, p.y)
		if s.terrain.fo_kind != "road" and s.terrain.fo_kind != "flood" and s.terrain.fo_kind != "ditch":
			s.stone(tmp, p, r, 1.2)
	s.terrain.field_at(c.x, c.y)
	var ck := s.terrain.fo_kind
	if r.next() < 0.07 and ck == "bund":
		var p := s.rnd_in(key, r, 0.2)
		s.put(tmp, "bush", p.x, s.h_at(p) - 0.01, p.y, r.next() * TAU, Vector3.ONE * (0.8 + r.next() * 0.5), Color(1.0, 0.96, 0.92))
	var near_hide := false
	for hd in s.terrain.hides:
		if hd.distance_to(c) < 1.6:
			near_hide = true
	# 곤포 사일리지 무더기 (실제 지름 1.2m)
	# 둑길에서 1.2(땅 단위) 안쪽에는 두지 않음: 길을 걷는 눈앞을 가리지 않게
	var cu := c.x * s.terrain.ca + c.y * s.terrain.sa
	var cv := -c.x * s.terrain.sa + c.y * s.terrain.ca
	var road_d := minf(absf(cv - road_v(cu)), absf(cu - road_u(cv)))
	var off_road := road_d > 1.6
	if not far_cell and not near_hide and off_road and rc > zr + 1.5 and ck == "paddy" and r.next() < 0.035:
		for i in 3 + int(r.next() * 3):
			var p := Vector2(c.x + (r.next() - 0.5) * 0.7, c.y + (r.next() - 0.5) * 0.7)
			s.terrain.field_at(p.x, p.y)
			if s.terrain.fo_kind != "paddy":
				continue
			var yaw := r.next() * TAU
			s.put(tmp, "bale_wrap", p.x, s.h_at(p) - 0.005, p.y, yaw, Vector3.ONE, Color(1, 1, 1), Vector2(PI / 2 if r.next() < 0.5 else 0.0, 0))
			s.ring_solids.append(Vector3(p.x * U, p.y * U, 0.7))
	# 볏짚 낟가리: 논 가운데 드문드문
	if not far_cell and not near_hide and off_road and rc > zr + 1.8 and ck == "paddy" and r.next() < 0.02:
		var p := s.rnd_in(key, r, 0.3)
		s.put(tmp, STACKS[mini(int(r.next() * STACKS.size()), STACKS.size() - 1)], p.x, s.h_at(p) - 0.01, p.y, r.next() * TAU, Vector3.ONE * (0.85 + r.next() * 0.2))
		s.ring_solids.append(Vector3(p.x * U, p.y * U, 0.9))
	# 논둑의 겨울나무
	if rc > zr + 2.2 and r.next() < 0.035 and road_d > 1.0:
		var p := s.rnd_in(key, r, 0.25)
		s.terrain.field_at(p.x, p.y)
		if s.terrain.fo_kind == "bund" or s.terrain.fo_kind == "paddy":
			var ts := 0.85 + r.next() * 0.35
			s.put(tmp, "bare_tree", p.x, s.h_at(p) - 0.01, p.y, r.next() * TAU, Vector3.ONE * ts)
			s.ring_solids.append(Vector3(p.x * U, p.y * U, 0.22 * ts))
			if not s.perches.has(key):
				s.perches[key] = []
			s.perches[key].append(Vector3(p.x * U, (s.h_at(p) + 1.6) * U, p.y * U))
	for it in tmp:
		var t: Transform3D = it[1]
		var cx := floori(t.origin.x / Scatter.CHUNK)
		var cz := floori(t.origin.z / Scatter.CHUNK)
		var k := "%s|%d|%d" % [it[0], cx, cz]
		if not bag.has(k):
			bag[k] = []
		bag[k].append(it)


## 둘레의 큰 것: 전봇대와 전깃줄, 먼 마을, 탐조대, 솟대와 푯말, 울타리 (웹 판 genFieldExtras)
func extras(s: Scatter, bag: Dictionary) -> void:
	var t := s.terrain
	var zr := t.zone_r
	var poles: Array = []
	var u := -t.field_r
	while u <= t.field_r:
		var p := s.uv(u, road_v(u) + 0.78)
		var rr := p.length()
		poles.append(null if (rr > t.field_r + 0.4 or rr < zr + 0.8) else p)
		u += 4.6
	var ry := t.view_a
	for i in poles.size():
		var p = poles[i]
		if p == null:
			continue
		var pp: Vector2 = p
		var h := s.h_at(pp) - 0.01
		s.bag_put(bag, "power_pole", pp.x, h, pp.y, -ry, Vector3.ONE)
		s.ring_solids.append(Vector3(pp.x * U, pp.y * U, 0.2))
		if i + 1 < poles.size() and poles[i + 1] != null:
			var q: Vector2 = poles[i + 1]
			var hq := s.h_at(q) - 0.01
			var a := Vector3(pp.x * U, h * U + 7.4, pp.y * U)
			var b := Vector3(q.x * U, hq * U + 7.4, q.y * U)
			var side := Vector3(cos(ry + PI / 2), 0, sin(ry + PI / 2))
			for off in [-0.55, 0.55]:
				var m: Vector3 = (a + b) / 2.0 + side * off - Vector3(0, 0.25, 0)
				var l := a.distance_to(b)
				var yaw := atan2(b.x - a.x, b.z - a.z)
				var bs := Basis(Vector3.UP, yaw) * Basis.from_scale(Vector3(0.025, 0.025, l))
				var k := "wire|%d|%d" % [floori(m.x / Scatter.CHUNK), floori(m.z / Scatter.CHUNK)]
				if not bag.has(k):
					bag[k] = []
				bag[k].append(["wire", Transform3D(bs, m), Color(1, 1, 1)])
	# 먼 마을: 판을 바라보는 쪽 들 끝에 농막과 비닐하우스 몇 채
	var rr2 := WorldNoise.NoiseRng.new(77 + 5)
	var va := t.view_a + 0.5
	var vr := t.field_r - 1.4
	for i in 5:
		var a := va + (rr2.next() - 0.5) * 0.3
		var d := vr + (rr2.next() - 0.5) * 1.2
		var x := cos(a) * d
		var z := sin(a) * d
		t.field_at(x, z)
		if t.fo_kind == "road" or t.fo_kind == "ditch" or t.fo_h < s.terrain.wl + 0.02:
			continue
		var nm := "farm_hut" if i % 2 == 0 else "greenhouse"
		s.bag_put(bag, nm, x, s.h_at(Vector2(x, z)) - 0.02, z, atan2(-x, -z) + (rr2.next() - 0.5) * 0.4, Vector3.ONE * 0.9)
		s.ring_solids.append(Vector3(x * U, z * U, 1.8))
	# 탐조대: 판을 바라보게 길가에
	for hd in t.hides:
		s.bag_put(bag, "bird_hide", hd.x, s.h_at(hd) - 0.005, hd.y, atan2(-hd.x, -hd.y), Vector3.ONE)
	# 판으로 들어오는 둑길 어귀에 솟대와 푯말, 길을 따라 울타리 몇 칸
	var ent := s.uv(zr + 0.9, road_v(zr + 0.9) - 0.45)
	s.bag_put(bag, "sotdae", ent.x, s.h_at(ent) - 0.01, ent.y, -ry + PI / 2, Vector3.ONE)
	var sg := s.uv(zr + 1.3, road_v(zr + 1.3) + 0.42)
	s.bag_put(bag, "sign_post", sg.x, s.h_at(sg) - 0.01, sg.y, -ry - PI / 2, Vector3.ONE)
	for i in 5:
		var uu := zr + 3.2 + i * 0.74
		var f := s.uv(uu, road_v(uu) - 0.5)
		var f2 := s.uv(uu + 0.74, road_v(uu + 0.74) - 0.5)
		s.bag_put(bag, "fence", f.x, s.h_at(f) - 0.01, f.y, atan2(f2.x - f.x, f2.y - f.y) + PI / 2, Vector3.ONE)
	# 길가의 볏단 몇 무더기
	var rs := WorldNoise.NoiseRng.new(4242)
	var s0 := int(rs.next() * SHEAVES.size())
	for i in 6:
		var uu := zr + 5.5 + rs.next() * (t.field_r - zr - 6.0)
		var p := s.uv(uu, road_v(uu) + (1.15 if rs.next() < 0.5 else -1.15) + (rs.next() - 0.5) * 0.3)
		t.field_at(p.x, p.y)
		if t.fo_kind == "ditch" or t.fo_kind == "flood":
			continue
		s.bag_put(bag, SHEAVES[(s0 + i) % SHEAVES.size()], p.x, s.h_at(p) - 0.01, p.y, rs.next() * TAU, Vector3.ONE * (0.8 + rs.next() * 0.3))


## 들 너머의 먼 숲 (웹 판 buildFar 의 소나무 몫). 덩어리로 모이게 각도에 잡음을 씀
func far(s: Scatter, bag: Dictionary) -> void:
	var t := s.terrain
	var r := WorldNoise.NoiseRng.new(123)
	var n := roundi(lerpf(60.0, 220.0, clampf(s.density, 0.0, 1.0)))
	var placed := 0
	var tries := 0
	while placed < n and tries < n * 8:
		tries += 1
		var a := r.next() * TAU
		var grove := WorldNoise.fbm(cos(a) * 2.2 + 5.0, sin(a) * 2.2 + 1.0)
		if r.next() > WorldNoise.sstep(0.35, 0.6, grove):
			continue
		var d := t.r_in + 4.0 + pow(r.next(), 0.8) * 26.0  # 들 바로 뒤에 벽처럼 서지 않게 멀리 흩음
		var x := cos(a) * d
		var z := sin(a) * d
		var ts := 0.8 + r.next() * 0.6
		var y := far_y(t, x, z, d) - 0.01
		var tone := 0.9 + r.next() * 0.2
		s.bag_put(bag, "pine_far", x, y, z, r.next() * TAU, Vector3(ts, ts * (0.9 + r.next() * 0.3), ts), Color(tone, tone, tone))
		placed += 1
	# 멀리 잎 진 나무 몇 그루
	for i in roundi(18 * s.density):
		var a := r.next() * TAU
		var d := t.r_in + 0.5 + r.next() * 6.0
		var x := cos(a) * d
		var z := sin(a) * d
		s.bag_put(bag, "bare_tree", x, far_y(t, x, z, d) - 0.01, z, r.next() * TAU, Vector3.ONE * (0.9 + r.next() * 0.5))
