class_name FieldZone
extends WorldZone
## 겨울 들녘(구역 id "field"). 약속(world/world_zone.gd)을 따르는 첫 구역이고, 구역 폴더가 비었을 때 물러날 곳.
## 웹 판 world3d.js 의 들녘 몫(layoutField, fieldAt 의 kd === 'field', genCell, genFieldCell, genFieldExtras, buildFar)과
## KEYS(하루의 빛), visuals.js 의 칸 표를 그림 방향대로 옮긴 것. 12월 2~3일에 world/ 의 각 파일에 있던 것을 그대로 모음(그림이 화소까지 같음).

const U := Terrain.U
const DIR := "res://assets/props/field/"

## 땅의 빛깔 (sRGB). 실제 겨울 한국 들녘의 차분한 볏짚 흙빛, 마른 논둑, 젖은 도랑 흙빛
const C_BUND := Color("9e8e68")
const C_SNOW := Color("eff2f7")
const C_PADDY := Color("b49664")
const C_FLOOD := Color("635c50")
const C_BUND_F := Color("9a8a66")
const C_DITCH := Color("645a4a")
const C_ROAD := Color("9c8d74")
const C_RUT := Color("786852")
const C_FAR := Color("b09c72")

## 하루의 빛. 맑고 서늘한 겨울 하늘빛과 선명한 낮은 햇빛, 자연스러운 푸른 그늘
const KEYS := [
	{"t": 0.00, "el": 0.13, "az": -2.5, "sun": "ffcba4", "si": 1.65, "amb": "7b80ae", "ae": 0.56, "top": "6880b8", "hor": "ecc2ad", "fog": "cbbfc8", "glow": 0.72, "cl": "ffe3ce", "cs": "8f8eb0", "stars": 0.15, "ex": 1.0},
	{"t": 0.15, "el": 0.30, "az": -2.9, "sun": "ffe4c6", "si": 2.15, "amb": "7a87b4", "ae": 0.62, "top": "7498c8", "hor": "ebd5be", "fog": "cdd2dc", "glow": 0.52, "cl": "fff7ee", "cs": "aeb6cb", "stars": 0.0, "ex": 1.0},
	{"t": 0.40, "el": 0.46, "az": -3.5, "sun": "ffeed8", "si": 2.32, "amb": "7c8ab4", "ae": 0.64, "top": "6c94c6", "hor": "eae0d2", "fog": "c2cddf", "glow": 0.42, "cl": "fffaf4", "cs": "b0bad0", "stars": 0.0, "ex": 1.0},
	{"t": 0.62, "el": 0.28, "az": -4.2, "sun": "ffdfb8", "si": 2.18, "amb": "7c84b0", "ae": 0.62, "top": "7090c2", "hor": "ecd0b4", "fog": "d2cfd6", "glow": 0.58, "cl": "fff0de", "cs": "aeb0c8", "stars": 0.0, "ex": 1.0},
	{"t": 0.74, "el": 0.12, "az": -4.6, "sun": "ffc498", "si": 2.25, "amb": "827ba8", "ae": 0.62, "top": "6c7bb4", "hor": "e9ba9a", "fog": "d8ae98", "glow": 0.88, "cl": "ffd6b4", "cs": "8e82a8", "stars": 0.0, "ex": 1.0},
	# 해 질 녘 끝(0.78): 해가 지평선에 닿는 때
	{"t": 0.78, "el": 0.0, "az": -4.6, "sun": "deb4be", "si": 0.36, "amb": "6c709e", "ae": 0.58, "top": "465288", "hor": "9c8aa6", "fog": "8c86a2", "glow": 0.50, "cl": "baa8c2", "cs": "585c84", "stars": 0.2, "ex": 1.06, "acc_warm": 0.5},
	{"t": 0.82, "el": 0.42, "az": -1.2, "sun": "a6baf0", "si": 0.72, "amb": "4e5888", "ae": 0.55, "top": "1f2b58", "hor": "3f4874", "fog": "353e66", "glow": 0.25, "cl": "586290", "cs": "353c64", "stars": 0.8, "ex": 1.15},
	{"t": 1.00, "el": 0.55, "az": -1.8, "sun": "9cb4ec", "si": 0.66, "amb": "444e80", "ae": 0.50, "top": "18224c", "hor": "323b66", "fog": "2c345a", "glow": 0.20, "cl": "4a5480", "cs": "2d345c", "stars": 1.0, "ex": 1.15},
]

## 칸의 생김새 가운데 규칙에 없는 것(흙빛, 자라는 것, 눈, 울퉁불퉁함). 높이(h)는 Content.vis_h
const LOOKS := {
	"paddy": {"c": "b69866", "veg": "stubble", "snow": -0.08},
	"paddy+watergate": {"c": "665946", "veg": "stubble", "snow": -1.0},
	"marsh": {"c": "8a855c", "veg": "marsh", "snow": -0.25, "rough": 0.13},
	"water": {"c": "565b54", "veg": "", "snow": -1.0, "rough": 0.05},
	"reedbed": {"c": "a08c62", "veg": "reed", "snow": -0.16, "rough": 0.04},
	"grass": {"c": "aa9a6c", "veg": "grass", "snow": 0.0},
	"wood": {"c": "767054", "veg": "pine", "snow": 0.1, "rough": 0.1},
	"house": {"c": "a69376", "veg": "yard", "snow": -0.02},
	"greenhouse": {"c": "978c76", "veg": "", "snow": -0.3},
	"path": {"c": "9f896c", "veg": "", "snow": -0.5},
	"pavilion": {"c": "9f906e", "veg": "yard", "snow": -0.3},
}

## 먼 산: 안쪽 반지름, 바깥 반지름, 가장 높은 곳(땅 단위), 씨앗, 아래 빛(소나무·바위), 위 빛(능선), 꼭대기 눈
## 촘촘한 질감 시안(GD-0 rich): 가까운 겹은 짙은 솔숲빛, 멀수록 푸르고 옅게(겹마다 한 단씩). 꼭대기 눈은 먼 겹일수록 많이
const RIDGES := [
	[12.5, 20.5, 2.1, 3, "3d473c", "5d6552", 0.04],
	[21.0, 32.0, 5.4, 1, "3b4846", "5c6866", 0.12],
	[34.0, 51.0, 11.2, 2, "4b5a74", "71809c", 0.3],
	[54.0, 77.0, 18.8, 5, "6d7fa2", "9aabc8", 0.5],
]

const PROPS := {  # 이름 -> 멀리서 끄는 거리의 갈래(vis), 그림자. 자리는 DIR + 이름 + ".glb" (wire 는 가는 상자)
	"grass_tuft": {"vis": "small", "shadow": false, "chunk": 24.0},
	"stone_small": {"vis": "small", "shadow": false, "chunk": 24.0},
	"bush": {"vis": "mid", "shadow": true, "chunk": 18.0},
	"reed_clump": {"vis": "mid", "shadow": true, "chunk": 18.0},
	"straw_sheaves": {"vis": "mid", "shadow": true, "chunk": 18.0},
	"straw_sheaves_b": {"vis": "mid", "shadow": true, "chunk": 18.0},
	"straw_sheaves_c": {"vis": "mid", "shadow": true, "chunk": 18.0},
	"straw_sheaves_d": {"vis": "mid", "shadow": true, "chunk": 18.0},
	"water_gate": {"vis": "mid", "shadow": true},
	"sign_post": {"vis": "mid", "shadow": true},
	"fence": {"vis": "mid", "shadow": true, "chunk": 24.0},
	"stone_big": {"vis": "big", "shadow": true},
	"bale_wrap": {"vis": "big", "shadow": true, "chunk": 24.0},
	"straw_stack": {"vis": "big", "shadow": true, "chunk": 24.0},
	"straw_stack_b": {"vis": "big", "shadow": true, "chunk": 24.0},
	"straw_stack_c": {"vis": "big", "shadow": true, "chunk": 24.0},
	"bare_tree": {"vis": "big", "shadow": true, "chunk": 24.0},
	"snow_pine": {"vis": "big", "shadow": true},
	"power_pole": {"vis": "big", "shadow": true, "chunk": 32.0},
	"bird_hide": {"vis": "big", "shadow": true},
	"farm_hut": {"vis": "big", "shadow": true},
	"greenhouse": {"vis": "big", "shadow": true},
	"pavilion": {"vis": "big", "shadow": true},
	"sotdae": {"vis": "big", "shadow": true},
	"pine_far": {"vis": "far", "shadow": false, "chunk": 42.0},
	"wire": {"vis": "big", "shadow": false, "chunk": 32.0},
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
	# 가꾸는 화면의 바탕(안개 빛)을 낮에는 따뜻한 아이보리 쪽으로(GD-0. 실사 시안에서 잿빛이 되었던 것을 되돌림). world.gd 가 읽음
	e["tend_bg"] = Color("eee0c8")
	e["tend_bg_amt"] = 0.8
	# 부드러운 빛을 2.5할만(GD-0 look-soft). 맑은 겨울 낮은 해의 또렷한 그림자, 눈의 흰빛과 마른 풀의 대비가 들녘다움이라 많이 남김.
	# 7.5할에서는 그늘이 들떠 화면이 바래고, 그늘에 선 주인공이 사방에서 고른 빛을 받아 옅어졌음.
	# 부드러운 빛을 덜 걸면 공통 노출(GRADE ex 0.86)로는 어두워서 노출 1.04배, 빛깔 곡선은 부드럽게 하기 전의 0.34
	e["soft"] = 0.25
	e["exposure"] = 1.04
	e["curve"] = 0.34
	# 촘촘한 질감 시안(GD-0 rich): 겨울 빛깔 안에서 더 짙고 또렷하게(눈의 흰빛, 볏짚의 금빛, 지붕의 빛깔이 갈리게)
	e["sat"] = 1.14
	e["curve"] = 0.42
	e["exposure"] = 1.0
	# 지평선의 큰 뭉게구름 띠(GD-0 rich, sky.gdshader 의 bank_amt)
	e["cloud_bank"] = 1.0
	# 먼 산이 겹마다 푸르게 흐려짐(far_land.gdshader 의 air_blue, air_boost)
	e["air_blue"] = 1.0
	e["air_boost"] = 0.6
	e["air_near"] = 24.0
	e["mtn_snow_k"] = 0.4
	# 먼 높은 산의 봉우리에 또렷한 흰 눈(far_land.gdshader 의 mtn_crisp, 둘째 판)
	e["mtn_crisp"] = 1.0
	return e


func looks() -> Dictionary:
	return LOOKS


func colors() -> Dictionary:
	return {"snow": C_SNOW, "bund": C_BUND, "far": C_FAR}


func ridges() -> Array:
	return RIDGES


func plain_color() -> Color:
	return C_FAR


const GRASS_SHADER := preload("res://world/winter_grass.gdshader")


func props() -> Dictionary:
	var out := {}
	for nm in PROPS:
		var p: Dictionary = PROPS[nm].duplicate()
		if nm != "wire":
			p["path"] = DIR + nm + ".glb"
		out[nm] = p
	# 초저폴리곤 절차적 겨울 들풀·억새·논 그루터기(가늘고 부드럽게 휘어진 겨울 밀짚·마른 억새 잎 다발)
	# 작은 풀은 "grass" 갈래(scatter.gd: 품질 단계마다 끄는 거리)와 16m 조각. 셰이더가 끄는 거리 앞에서 풀을 땅으로 눌러 사라지게 함(fade)
	out["winter_grass"] = {"mesh": _grass_mesh(11, 0.30, 0.032, 0.25, 2, Color("8a7858"), Color("d4c094"), 0.060, 0.56), "vis": "grass", "shadow": false, "chunk": 16.0, "fade": true}
	out["tall_sedge"] = {"mesh": _grass_mesh(11, 0.68, 0.036, 0.30, 3, Color("807254"), Color("dfd0a8"), 0.12, 0.64), "vis": "mid", "shadow": false, "chunk": 24.0}
	out["paddy_stub"] = {"mesh": _grass_mesh(9, 0.20, 0.026, 0.17, 1, Color("8e7b56"), Color("cbb382"), 0.024, 0.36), "vis": "grass", "shadow": false, "chunk": 16.0, "fade": true}
	# 위에서 본 풀 융단(GD-0): 낮게 눕고 엉킨 마른 풀 무더기. 잎 하나가 세모 하나라 가벼움(무더기 하나 18세모)
	out["grass_mat"] = {"mesh": _grass_mesh(18, 0.15, 0.05, 0.24, 1, Color("8c7b5a"), Color("d2bd8e"), 0.03, 0.5, 2.1), "vis": "grass", "shadow": false, "chunk": 16.0, "fade": true}
	return out


## 곡선으로 휘어 끝이 뾰족해지는 겨울 풀·억새 다발 그물(코드 생성, 바깥 파일 없음)
static func _grass_mesh(blades: int, height: float, width: float, radius: float, segs: int, c_root: Color, c_tip: Color, sway_v: float, back_v: float, lie := 1.0) -> ArrayMesh:
	var pos := PackedVector3Array()
	var nor := PackedVector3Array()
	var col := PackedColorArray()
	var uv := PackedVector2Array()
	var idx := PackedInt32Array()
	var r := WorldNoise.NoiseRng.new(blades * 97 + int(height * 1000.0))
	for b in blades:
		var ang := (float(b) / blades) * TAU + (r.next() - 0.5) * 0.55
		var dist := radius * (0.2 + 0.8 * r.next())
		var ox := cos(ang) * dist
		var oz := sin(ang) * dist
		var dir_x := cos(ang + (r.next() - 0.5) * 0.8)
		var dir_z := sin(ang + (r.next() - 0.5) * 0.8)
		var side_x := -dir_z
		var side_z := dir_x
		var bh := height * (0.68 + 0.52 * r.next())
		var bw := width * (0.76 + 0.42 * r.next())
		var bend := bh * (0.32 + 0.46 * r.next()) * lie
		var tone := 0.90 + 0.20 * r.next()
		var base := pos.size()
		for s in segs + 1:
			var t := float(s) / segs
			var w := bw * (1.0 - t * 0.88)
			var arch := t * t * bend
			var y := bh * t - t * t * bend * 0.18
			var cx := ox + dir_x * arch
			var cz := oz + dir_z * arch
			var cc := c_root.lerp(c_tip, pow(t, 0.85)) * tone
			cc.a = 1.0
			var nrm := Vector3(dir_x * 0.35, 0.92, dir_z * 0.35).normalized()
			if s == segs:
				pos.append(Vector3(cx, y, cz))
				nor.append(nrm)
				col.append(cc)
				uv.append(Vector2(0.5, 1.0))
			else:
				pos.append(Vector3(cx - side_x * w * 0.5, y, cz - side_z * w * 0.5))
				pos.append(Vector3(cx + side_x * w * 0.5, y, cz + side_z * w * 0.5))
				nor.append(nrm)
				nor.append(nrm)
				col.append(cc)
				col.append(cc)
				uv.append(Vector2(0.0, t))
				uv.append(Vector2(1.0, t))
		for s in segs:
			var i0 := base + s * 2
			if s == segs - 1:
				var tip_i := base + segs * 2
				idx.append_array([i0, i0 + 1, tip_i])
			else:
				idx.append_array([i0, i0 + 1, i0 + 2, i0 + 1, i0 + 3, i0 + 2])
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = pos
	arr[Mesh.ARRAY_NORMAL] = nor
	arr[Mesh.ARRAY_COLOR] = col
	arr[Mesh.ARRAY_TEX_UV] = uv
	arr[Mesh.ARRAY_INDEX] = idx
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	var mat := ShaderMaterial.new()
	mat.shader = GRASS_SHADER
	mat.set_shader_parameter("sway", sway_v)
	mat.set_shader_parameter("backlight_amt", back_v)
	mat.set_shader_parameter("root_dark", 1.0)
	m.surface_set_material(0, mat)
	return m


func terrain_params(t: Terrain) -> Dictionary:
	# plain_snow, plain_cover: 너른 들(far_land.gd)이 땅 셰이더로 그릴 때의 눈 치우침과 풀이 덮는 정도(들의 끝과 같게)
	return {"ruts": 1.0, "road_u": ub, "view_ca": t.ca, "view_sa": t.sa, "thatch": 1.0, "snow_soft": 1.0, "plain_snow": -0.06, "plain_cover": 0.85, "rich_ground": 1.0}


## 물: 둘레는 얼음(바탕 값). 판의 물은 가장자리에 살얼음(water.gdshader 의 shore_ice)
func water(t: Terrain) -> Dictionary:
	# 촘촘한 질감(GD-0 rich 둘째 판): 물 댄 논이 가장자리부터 넓게 얼고 가운데에 얼음판이 뜸. 살얼음 층의 금과 기포
	return {"ring_ice": t.snowy, "shore_ice": 1.0, "ice_reach": 2.2, "ice_plates": 0.6, "rich_ice": 1.0, "rich_alb": PropLook.RICH_ALB}


# ---------------------------------------------------------------- 판 꼭짓점 다듬기 (위에서 본 땅, GD-0)

## 풀이 땅을 덮는 정도(꼭짓점 알파. terrain.gdshader 의 마른 풀 깔개가 읽음). 칸의 자라는 것(veg)으로 정함
const COVER := {"stubble": 0.8, "grass": 1.0, "yard": 0.55, "marsh": 0.85, "reed": 0.9, "pine": 0.6}
const COVER_BARE := 0.14   # 길, 비닐하우스처럼 자라는 것이 없는 칸: 흙 위에 풀 부스러기만
const COVER_OUT := 0.9     # 판 밖(둘레의 들)을 볼 때
## 둥근 물가와 부드러운 눈: 꼭짓점 둘레 원(반지름 SHORE_R x 칸 크기) 안의 칸들로 물가와 눈 치우침을 다시 셈.
## 칸의 규칙(어느 칸이 물인가)은 그대로이고 보이는 꼴만 둥글어짐. 원 안에서 물 칸의 몫이 0.5 인 곳이 물가
const SHORE_R := 0.95
const SHORE_K := 0.62   # 물가 비탈(땅 단위): 몫 0.5 에서 물 높이, 몫 0 이면 물 높이 + SHORE_K / 2
## 물 쪽 비탈은 가파르게: 몫 0.62 쯤에서 걷는 사람이 못 들어가는 깊이(WalkCfg.DEEP_U 0.165)에 닿음.
## 완만하면 얕은 물이 칸 가운데까지 넓어져 걸어 들어가게 됨(칸의 규칙이 바뀜)
const SHORE_KW := 1.4
var _cells := {}        # 칸 자리(Vector2i) -> [물인가, 높이, 빛깔, 눈 치우침, 덮는 정도]
var _disc: Array[Vector2] = []


func has_board_hook() -> bool:
	return true


func board_hook_wide() -> bool:
	return true


func board_begin(t: Terrain) -> void:
	_cells.clear()
	for k in t.tiles:
		var tile: String = t.tiles[k]
		var lk := tile
		if tile == "paddy" and t.items.has(k) and t.items[k].get("watergate", false):
			lk = "paddy+watergate"
		var l := t.look(lk)
		var h: float = l["h"]
		var water := h < t.wl - 0.1
		var cov: float = 0.0 if water else float(COVER.get(l.get("veg", ""), COVER_BARE))
		_cells[WorldHex.parse(k)] = [water, h, Color(l["c"]), float(l["snow"]), cov]
	if _disc.is_empty():
		_disc.append(Vector2.ZERO)
		for i in 6:
			_disc.append(Vector2.from_angle(TAU * i / 6.0) * 0.5)
		for i in 6:
			_disc.append(Vector2.from_angle(TAU * (i + 0.5) / 6.0))


func board_vertex(t: Terrain, x: float, z: float, v: Dictionary) -> void:
	var rr := WorldHex.R * SHORE_R
	# 원의 가운데를 조금 흔들어 물가와 눈의 경계가 굽이지게
	var jx := (WorldNoise.vnoise(x * 1.7 + 11.0, z * 1.7) - 0.5) * 0.5 * WorldHex.R
	var jz := (WorldNoise.vnoise(x * 1.7, z * 1.7 + 5.0) - 0.5) * 0.5 * WorldHex.R
	var h0: float = v["h"]
	var n := _disc.size()
	var nw := 0
	var cov := 0.0
	var sb := 0.0
	var wh := 0.0
	var lh := 0.0
	var lc := Color(0, 0, 0, 0)
	var nl := 0
	for d in _disc:
		var info = _cells.get(WorldHex.at(x + jx + d.x * rr, z + jz + d.y * rr))
		if info == null:
			# 판 밖(둘레의 들): 물이 아닌 땅. 높이와 빛깔과 눈은 이 꼭짓점의 것
			cov += COVER_OUT
			sb += float(v["sb"])
			lh += maxf(h0, t.wl + 0.03)
			lc += v["c"]
			nl += 1
			continue
		cov += info[4]
		sb += info[3]
		if info[0]:
			nw += 1
			wh = minf(wh, info[1])
		else:
			lh += info[1]
			lc += info[2]
			nl += 1
	# 눈 치우침은 원 안의 평균(칸 꼴의 곧은 눈 경계가 사라짐). 논둑의 치우침(-0.05)은 조금 남김
	v["sb"] = lerpf(float(v["sb"]), sb / n, 0.85)
	var c: Color = v["c"]
	if nw > 0 and nw < n:
		# 몫을 흔들어 곧은 변도 굽이지게(넓은 굽이 + 잔 굽이)
		var wob := (WorldNoise.vnoise(x * 2.6 + 3.0, z * 2.6) - 0.5) * 0.36 + (WorldNoise.vnoise(x * 6.0, z * 6.0 + 2.0) - 0.5) * 0.1
		var fw := clampf(float(nw) / n + wob, 0.0, 1.0)
		var ramp := t.wl + (0.5 - fw) * (SHORE_K if fw < 0.5 else SHORE_KW)
		if h0 >= t.wl:
			v["h"] = minf(h0, maxf(ramp, wh))
		else:
			var nh := maxf(h0, minf(ramp, lh / nl))
			if nh >= t.wl:
				# 물 칸의 모서리가 땅이 됨: 이웃 땅의 빛깔
				c = lc / nl
			v["h"] = nh
	c.a = clampf(cov / n, 0.0, 1.0)
	v["c"] = c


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
	var cov := COVER_OUT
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
	cov = lerpf(cov, COVER["stubble"], away)
	sn = lerpf(sn, -0.06, away)
	var frozen := WorldNoise.hash2(iu, iv) < 0.16 and floor_h < t.wl + 0.09
	if frozen:
		var tf := WorldNoise.sstep(0.07, 0.16, bd) * away * fade
		h = lerpf(h, t.wl - 0.022, tf)
		c = c.lerp(C_FLOOD, tf)
		cov = lerpf(cov, 0.0, tf)
		sn = lerpf(sn, -1.0, tf)
		if tf > 0.5:
			kind = "flood"
	var bt := (1.0 - WorldNoise.sstep(0.03, 0.085, bd)) * away * fade
	h += 0.04 * bt
	c = c.lerp(C_BUND_F, bt)
	cov = lerpf(cov, 0.95, bt)
	sn = lerpf(sn, -0.12, bt)
	if bt > 0.6:
		kind = "bund"
	# 작은 물길: 둘째 둑길 옆을 굽이쳐 흐름
	var dc := absf(u - road_u(v) - 0.9 - 0.28 * sin(v * 0.43))
	var ct := (1.0 - WorldNoise.sstep(0.09, 0.19, dc)) * away * fade
	if ct > 0.0:
		h = lerpf(h, t.wl - 0.06, ct)
		c = c.lerp(C_DITCH, ct)
		cov = lerpf(cov, 0.3, ct)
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
		cov = lerpf(cov, COVER_BARE, rt)
		sn = lerpf(sn, -0.45, rt)
		if rt > 0.6:
			kind = "road"
	path = maxf(1.0 - WorldNoise.sstep(0.24, 0.3, da), 1.0 - WorldNoise.sstep(0.22, 0.28, db)) * fade
	# 들의 끝: 멀리 보이는 너른 들의 높이와 빛깔로 섞음
	if fade < 1.0:
		var t2 := 1.0 - fade
		h = lerpf(h, far_y(t, x, z, maxf(r, t.r_in)) + 0.006, t2)
		c = c.lerp(C_FAR, t2)
		cov = lerpf(cov, 0.85, t2)
	c.a = cov
	t.fo_h = h
	t.fo_c = c
	t.fo_snow = sn
	t.fo_path = path
	t.fo_kind = kind


# ---------------------------------------------------------------- 흩뿌림

## 빽빽한 절차적 겨울 들풀/억새/그루터기 한 포기 놓기
func _blade(list: Array, nm: String, s: Scatter, p: Vector2, r: WorldNoise.NoiseRng, sc_min: float, sc_max: float, col: Color) -> void:
	var h := s.h_at(p)
	if h < s.terrain.wl + 0.01:
		return
	var sc := sc_min + r.next() * (sc_max - sc_min)
	s.put(list, nm, p.x, h - 0.006, p.y, r.next() * TAU, Vector3(sc, sc * (0.8 + r.next() * 0.45), sc), col, Vector2((r.next() - 0.5) * 0.22, (r.next() - 0.5) * 0.22))


## 둘레의 잔돌: Scatter.stone 과 같은 난수 차례(넷)를 써서 다른 물건의 자리는 그대로. 크기에 맞춰 땅에 반쯤 묻음
func _stone(list: Array, s: Scatter, p: Vector2, r: WorldNoise.NoiseRng, k: float) -> void:
	var sc := (0.5 + r.next() * 0.9) * k
	var t := 0.9 + r.next() * 0.2
	s.put(list, "stone_small", p.x, s.h_at(p) - 0.01 - 0.035 * sc, p.y, r.next() * TAU, Vector3(sc, sc * (0.7 + r.next() * 0.5), sc), Color(t, t, t * 1.02))


## 위에서 본 풀 융단(GD-0): 칸 하나에 낮은 풀 무더기 n 개. 따로 둔 난수(rm)라 다른 물건의 자리는 그대로.
## 눈이 짙은 곳과 물에는 두지 않고, 눈 가장자리에서는 작아짐. tint 는 칸의 갈래 빛(논은 밝은 짚, 습지는 올리브)
func _mats(list: Array, s: Scatter, key: String, n: int, tint: Color, sc_min := 0.8, sc_max := 1.45) -> void:
	var rm := WorldNoise.NoiseRng.new(WorldNoise.hash_str(key) * 61 + 23)
	# 촘촘한 질감(둘째 판): 네댓 무더기씩 한 포기로 모아 심어 포기 사이로 언 흙과 검불이 드러나게(무더기 수는 0.8배)
	var p0 := Vector2.ZERO
	for i in roundi(n * 0.8):
		if i % 4 == 0:
			p0 = s.rnd_in(key, rm, 0.0)
		var ang := rm.next() * TAU
		var p := p0 + Vector2(cos(ang), sin(ang)) * (0.06 + rm.next() * 0.2)
		var sn := s.terrain.snow_at_u(p.x, p.y)
		var k := rm.next()
		var silver := rm.next()
		if sn > 0.78:
			continue
		var tone := 0.86 + k * 0.26
		var col := Color(tint.r * tone, tint.g * tone, tint.b * tone).lerp(Color(0.86, 0.86, 0.84), silver * silver * 0.35)
		_blade(list, "grass_mat", s, p, rm, sc_min * (1.0 - sn * 0.4), sc_max * (1.0 - sn * 0.45), col)


## 물가(GD-0): 물 칸과 그 이웃 칸의 물 높이 둘레에 반쯤 묻힌 돌, 마른 사초, 드문 갈대. 따로 둔 난수(rs)
func _shore(list: Array, s: Scatter, key: String, d: float) -> void:
	var t := s.terrain
	var shore: bool = t.tiles.get(key, "") == "water"
	if not shore:
		for nb in WorldHex.neighbors(key):
			if t.tiles.get(nb, "") == "water":
				shore = true
				break
	if not shore:
		return
	var rs := WorldNoise.NoiseRng.new(WorldNoise.hash_str(key) * 71 + 29)
	for i in roundi(30 * maxf(d, 0.5)):
		var p := s.rnd_in(key, rs, 0.0)
		var above := s.h_at(p) - t.wl
		var roll := rs.next()
		var yaw := rs.next() * TAU
		var k := rs.next()
		var k2 := rs.next()
		if above < -0.04 or above > 0.07:
			continue
		if above > 0.004 and roll < 0.34:
			var sc := 0.4 + k * 0.5
			s.put(list, "stone_small", p.x, t.wl + above * 0.4 - 0.01, p.y, yaw, Vector3(sc, sc * (0.55 + k2 * 0.35), sc), Color(0.94, 0.91, 0.86))
		elif roll < 0.88:
			var sc := 0.55 + k * 0.4
			s.put(list, "tall_sedge", p.x, maxf(t.wl + above, t.wl) - 0.006, p.y, yaw, Vector3(sc, sc * (0.8 + k2 * 0.4), sc), Color(0.96, 0.90, 0.76))
		elif above > -0.02 and k2 < 0.5:
			s.put(list, "reed_clump", p.x, maxf(t.wl + above, t.wl) - 0.02, p.y, yaw, Vector3.ONE * (0.42 + k * 0.25), Color(1.0, 0.97, 0.9))


## 논의 그루터기 줄(GD-0 rich). 줄 사이 0.3m, 포기 사이 0.22m. 줄은 둘레 논고랑과 같은 쪽(view_ca, view_sa).
## 흩뿌림 양(d)만큼 솎음. 눈이 짙은 곳은 건너뜀
func _stub_rows(list: Array, s: Scatter, key: String, d: float) -> void:
	var rr := WorldNoise.NoiseRng.new(WorldNoise.hash_str(key) * 53 + 17)
	var c := WorldHex.center_k(key)
	var t := s.terrain
	var ru := Vector2(t.ca, t.sa)
	var rv := Vector2(-t.sa, t.ca)
	var row := 0.30 / U
	var step := 0.22 / U
	var ext := WorldHex.R * 1.05
	var nr := int(ext / row)
	var ns := int(ext / step)
	var off := rr.next() * row
	for j in range(-nr, nr + 1):
		for i in range(-ns, ns + 1):
			var k := rr.next()
			var jx := rr.next()
			var jz := rr.next()
			if k > d:
				continue
			var p := c + rv * (j * row + off) + ru * (i * step + (jz - 0.5) * step * 0.4) + rv * (jx - 0.5) * row * 0.18
			if WorldHex.at_k(p.x, p.y) != key or WorldHex.at_k(p.x * 1.06 - c.x * 0.06, p.y * 1.06 - c.y * 0.06) != key:
				continue
			var sn := t.snow_at_u(p.x, p.y)
			if sn > 0.6:
				continue
			var g := 1.08 + k * 0.22
			_blade(list, "paddy_stub", s, p, rr, 1.05 * (1.0 - sn * 0.5), 1.45 * (1.0 - sn * 0.5), Color(g, g * 0.93, g * 0.7))


## 누운 볏짚 줄(GD-0 rich 둘째 판): 그루터기 줄과 나란히 1.5m 마다. 땅 셰이더(terrain_body 의 논)가 같은 자리에 짚 줄을 그림.
## 따로 둔 난수(rw)라 다른 물건의 자리는 그대로
func _windrows(list: Array, s: Scatter, key: String, d: float) -> void:
	var rw := WorldNoise.NoiseRng.new(WorldNoise.hash_str(key) * 89 + 7)
	var c := WorldHex.center_k(key)
	var t := s.terrain
	var ru := Vector2(t.ca, t.sa)
	var rv := Vector2(-t.sa, t.ca)
	var gap := 1.5 / U
	var step := 0.2 / U
	var ext := WorldHex.R * 1.05
	var v0 := c.dot(rv)
	var k0 := ceili((v0 - ext) / gap - 0.5)
	var k1 := floori((v0 + ext) / gap - 0.5)
	for k in range(k0, k1 + 1):
		var vline := (k + 0.5) * gap
		var ns := int(ext / step)
		for i in range(-ns, ns + 1):
			var keep := rw.next()
			var jx := rw.next()
			var ju := rw.next()
			if keep > 0.85 * d:
				continue
			var p := c + ru * (i * step + (ju - 0.5) * step * 0.5) + rv * (vline - v0 + (jx - 0.5) * 0.12 / U)
			if WorldHex.at_k(p.x, p.y) != key:
				continue
			if t.snow_at_u(p.x, p.y) > 0.55:
				continue
			var g := 1.04 + keep * 0.12
			_blade(list, "grass_mat", s, p, rw, 0.75, 1.1, Color(g, g * 0.95, g * 0.76))


## 땅 위의 잔것(GD-0 rich): 눈 가장자리의 작은 눈 덩이, 흙 위의 잔돌. 칸마다 몇 개. 물 칸은 없음. 따로 둔 난수(rc)
func _crumbs(list: Array, s: Scatter, key: String, tile: String, d: float) -> void:
	if tile == "water" or tile == "greenhouse":
		return
	var rc := WorldNoise.NoiseRng.new(WorldNoise.hash_str(key) * 67 + 41)
	var t := s.terrain
	for i in roundi(14 * d):
		var p := s.rnd_in(key, rc, 0.02)
		var sn := t.snow_at_u(p.x, p.y)
		var k := rc.next()
		var yaw := rc.next() * TAU
		var h := s.h_at(p)
		if h < t.wl + 0.01:
			continue
		if sn > 0.3 and sn < 0.75:
			# 눈 덩이: 잔돌 그물을 희게 납작하게(물건 셰이더가 흰 꼭짓점을 눈으로 그림)
			var sc := 0.45 + k * 0.75
			s.put(list, "stone_small", p.x, h - 0.012, p.y, yaw, Vector3(sc * 1.3, sc * 0.45, sc), Color(2.35, 2.35, 2.42))
		elif sn < 0.25 and k < 0.55:
			var sc2 := 0.22 + k * 0.4
			var tn := 0.85 + rc.next() * 0.3
			s.put(list, "stone_small", p.x, h - 0.006, p.y, yaw, Vector3(sc2, sc2 * 0.8, sc2), Color(tn * 1.04, tn, tn * 0.9))


func board_cell(s: Scatter, key: String) -> Array:
	var list := []
	var tile: String = s.terrain.tiles.get(key, "grass")
	var look := s.terrain.look(tile)
	var veg: String = look.get("veg", "")
	var r := WorldNoise.NoiseRng.new(WorldNoise.hash_str(key) * 31 + 5)
	var rg := WorldNoise.NoiseRng.new(WorldNoise.hash_str(key) * 43 + 11)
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
			# 빽빽한 수확 논 그루터기(별도 난수 rg 로 기존 물건 자리는 그대로 유지)
			# 둘째 판: 흩뿌린 그루터기는 줄여 줄이 드러나게(48 에서 18. 볏단과 다른 물건은 다른 난수 r 이라 자리 그대로)
			for i in roundi(18 * d):
				var p := s.rnd_in(key, rg, 0.02)
				if s.terrain.snow_at_u(p.x, p.y) > 0.65:
					continue
				_blade(list, "paddy_stub", s, p, rg, 0.90, 1.45, Color(0.96 + rg.next() * 0.12, 0.92 + rg.next() * 0.08, 0.80))
			# 그루터기 줄(GD-0 rich): 모를 줄지어 심었던 자리가 그대로 남은 수확 논. 따로 둔 난수(rr)라 다른 물건 자리는 그대로
			_stub_rows(list, s, key, d)
			_windrows(list, s, key, d)
			# 볏단 세움: 웹 판의 작은 볏짚 더미 넷을 두 무더기로
			var si := int(r.next() * SHEAVES.size())
			for i in 2:
				var p := s.rnd_in(key, r, 0.3)
				si = (si + 1 + int(r.next() * 2.0)) % SHEAVES.size()
				s.put(list, SHEAVES[si], p.x, maxf(s.h_at(p), s.terrain.wl) - 0.01, p.y, r.next() * TAU, Vector3.ONE * (0.6 + r.next() * 0.15))
				# 볏단 밑동 둘레에 마른 풀을 둘러 접지감 강화
				for g in roundi(4 * d):
					var gp := p + Vector2((rg.next() - 0.5) * 0.22, (rg.next() - 0.5) * 0.22)
					_blade(list, "winter_grass", s, gp, rg, 0.70, 1.15, Color(0.95, 0.90, 0.78))
			if s.terrain.items.has(key) and s.terrain.items[key].get("watergate", false):
				s.put(list, "water_gate", c.x + 0.3, s.h_at(Vector2(c.x + 0.3, c.y)), c.y, PI / 2, Vector3.ONE)
		"grass", "yard":
			for i in roundi((18 if veg == "grass" else 8) * d):
				s.tuft(list, s.rnd_in(key, r), r, "dry")
			# 벨워터 스타일: 땅을 거의 덮는 촘촘한 겨울 들풀 카펫(칸 경계도 자연스럽게 이어짐)
			for i in roundi((60 if veg == "grass" else 22) * d):
				var p := s.rnd_in(key, rg, 0.01)
				if s.terrain.snow_at_u(p.x, p.y) > 0.68:
					continue
				var warm := 0.88 + rg.next() * 0.18
				_blade(list, "winter_grass", s, p, rg, 0.82, 1.48, Color(warm, warm * 0.96, warm * 0.85))
			if veg == "grass":
				for i in roundi(9 * d):
					var p := s.rnd_in(key, rg, 0.05)
					if s.terrain.snow_at_u(p.x, p.y) < 0.62:
						_blade(list, "tall_sedge", s, p, rg, 0.68, 1.12, Color(0.94, 0.90, 0.80))
			for i in 2:
				if r.next() < 0.6:
					s.stone(list, s.rnd_in(key, r), r)
			if veg == "grass" and r.next() < 0.35:
				var p := s.rnd_in(key, r, 0.2)
				s.put(list, "bush", p.x, s.h_at(p) - 0.01, p.y, r.next() * TAU, Vector3.ONE * (0.8 + r.next() * 0.4), Color(1.0, 0.97, 0.94))
		"marsh":
			for i in roundi(12 * d):
				s.tuft(list, s.rnd_in(key, r), r, "marsh")
			for i in roundi(22 * d):
				_blade(list, "tall_sedge", s, s.rnd_in(key, rg, 0.04), rg, 0.7, 1.2, Color(0.88, 0.90, 0.72))
			for i in 3:
				var p := s.rnd_in(key, r, 0.1)
				s.put(list, "reed_clump", p.x, maxf(s.h_at(p), s.terrain.wl) - 0.02, p.y, r.next() * TAU, Vector3.ONE * (0.6 + r.next() * 0.35))
		"reed":
			for i in roundi(9 * maxf(d, 0.6)):
				var p := s.rnd_in(key, r, 0.04)
				s.put(list, "reed_clump", p.x, maxf(s.h_at(p), s.terrain.wl) - 0.02, p.y, r.next() * TAU, Vector3.ONE * (0.75 + r.next() * 0.4), Color(1.0 + r.next() * 0.05, 1.0, 0.95))
			for i in roundi(20 * d):
				_blade(list, "tall_sedge", s, s.rnd_in(key, rg, 0.03), rg, 0.85, 1.35, Color(0.98, 0.92, 0.78))
		"pine":
			# 웹 판(world3d.js genCell 의 pine)처럼 한 칸에 다섯 그루, 키 1.9~2.8m(땅 단위 0.8 x 0.9~1.3).
			# 칸의 폭이 2.9m라 이보다 크면 가꾸는 화면에서 뒤 칸을 가림. glb(키 6.66m)를 줄이고 옆으로 조금 넓혀 두툼하게
			for i in 5:
				var p := s.rnd_in(key, r, 0.22)
				var ps := 0.8 * (0.9 + r.next() * 0.4) * U / 6.66
				var h := s.h_at(p)
				var pt := 0.88 + r.next() * 0.20
				s.put(list, "snow_pine", p.x, h - 0.01, p.y, r.next() * TAU, Vector3(ps * 1.3, ps, ps * 1.3), Color(pt * 0.95, pt, pt * 0.97))
				solids.append(Vector3(p.x * U, p.y * U, 0.2))
				trees.append(Vector3(p.x * U, h * U + 6.66 * ps * 0.42, p.y * U))
			if r.next() < 0.5:
				var p := s.rnd_in(key, r, 0.15)
				s.put(list, "bush", p.x, s.h_at(p) - 0.01, p.y, r.next() * TAU, Vector3.ONE * (0.7 + r.next() * 0.3))
			for i in roundi(5 * d):
				s.tuft(list, s.rnd_in(key, r), r, "dry", 0.9)
			for i in roundi(14 * d):
				_blade(list, "winter_grass", s, s.rnd_in(key, rg, 0.04), rg, 0.65, 1.15, Color(0.84, 0.84, 0.74))
	# 위에서 본 풀 융단: 칸의 갈래마다 다른 양과 빛(가꾸는 화면에서도 논, 풀밭, 습지가 갈려 보이게)
	match veg:
		"grass":
			_mats(list, s, key, roundi(78 * d), Color(0.97, 0.92, 0.80))
		"stubble":
			_mats(list, s, key, roundi(14 * d), Color(1.0, 0.95, 0.82), 0.7, 1.2)
		"yard":
			_mats(list, s, key, roundi(30 * d), Color(0.95, 0.90, 0.80), 0.7, 1.2)
		"marsh":
			_mats(list, s, key, roundi(52 * d), Color(0.86, 0.88, 0.70))
		"reed":
			_mats(list, s, key, roundi(36 * d), Color(0.95, 0.90, 0.76))
		"pine":
			_mats(list, s, key, roundi(26 * d), Color(0.82, 0.80, 0.70), 0.7, 1.2)
	_shore(list, s, key, d)
	_crumbs(list, s, key, tile, d)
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


## 둘레의 들 한 칸 (웹 판 genFieldCell 의 들녘 몫 + 빽빽한 겨울 풀·억새·논 그루터기)
func field_cell(s: Scatter, key: String, bag: Dictionary) -> void:
	var c := WorldHex.center_k(key)
	var rc := c.length()
	if rc > s.terrain.field_r + 1.4:
		return
	var r := WorldNoise.NoiseRng.new(WorldNoise.hash_str(key) * 17 + 3)
	var rg := WorldNoise.NoiseRng.new(WorldNoise.hash_str(key) * 53 + 19)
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
			_stone(tmp, s, p, r, 0.85)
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
	# 논둑의 겨울나무(기존 난수 차례와 확률 그대로 유지해 보행 막힘 경로 보존)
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
	# 추가 겨울 식생(별도 난수 rg): 논 그루터기·논둑 들풀·물가 억새와 잔돌(충돌 없음)
	var gdens := s.density * (1.0 - 0.55 * WorldNoise.sstep(zr + 2.5, s.terrain.field_r, rc))
	for i in roundi(22 * gdens):
		var p := s.rnd_in(key, rg)
		s.terrain.field_at(p.x, p.y)
		if s.terrain.fo_kind != "paddy" or s.terrain.snow_at_u(p.x, p.y) > 0.60:
			continue
		if rg.next() < 0.32:
			_blade(tmp, "winter_grass", s, p, rg, 0.72, 1.25, Color(0.92 + rg.next() * 0.12, 0.88 + rg.next() * 0.08, 0.76))
		else:
			_blade(tmp, "paddy_stub", s, p, rg, 0.90, 1.50, Color(0.96 + rg.next() * 0.1, 0.91 + rg.next() * 0.08, 0.78))
	for i in roundi(28 * gdens):
		var p := s.rnd_in(key, rg)
		s.terrain.field_at(p.x, p.y)
		var fk := s.terrain.fo_kind
		if fk == "bund" or fk == "plain":
			if s.terrain.snow_at_u(p.x, p.y) < 0.68:
				var is_tall := rg.next() < 0.22
				_blade(tmp, "tall_sedge" if is_tall else "winter_grass", s, p, rg, 0.78 if is_tall else 0.88, 1.32 if is_tall else 1.62, Color(0.92 + rg.next() * 0.12, 0.89 + rg.next() * 0.08, 0.78))
		elif fk == "ditch":
			_blade(tmp, "tall_sedge", s, p, rg, 0.90, 1.55, Color(0.92, 0.88, 0.75))
			if rg.next() < 0.28:
				_stone(tmp, s, p, rg, 0.75)
	# 위에서 본 풀 융단(GD-0): 논, 논둑, 풀밭을 낮은 풀 무더기로 덮음. 들의 끝으로 가도 덜 줄여 판 밖이 맨땅으로 보이지 않게
	var rm := WorldNoise.NoiseRng.new(WorldNoise.hash_str(key) * 67 + 31)
	var mdens := s.density * (1.0 - 0.3 * WorldNoise.sstep(zr + 2.5, s.terrain.field_r + 1.0, rc))
	# 자리 하나를 물어(field_at 은 무거움) 가까이 두 포기씩 놓음. 무더기가 뭉쳐 나서 더 자연스러움
	for i in roundi(26 * mdens):
		var p0 := s.rnd_in(key, rm, 0.0)
		var keep := rm.next()
		s.terrain.field_at(p0.x, p0.y)
		var fk := s.terrain.fo_kind
		var want := 1.0 if (fk == "bund" or fk == "plain") else (0.8 if fk == "paddy" else (0.3 if fk == "ditch" else (0.05 if fk == "road" else 0.0)))
		if keep > want:
			continue
		for j in 2:
			var p := p0 + Vector2(rm.next() - 0.5, rm.next() - 0.5) * 0.24 * j
			var sn := s.terrain.snow_at_u(p.x, p.y)
			if sn > 0.78:
				continue
			var tone := 0.86 + rm.next() * 0.26
			_blade(tmp, "grass_mat", s, p, rm, 0.8 * (1.0 - sn * 0.4), 1.45 * (1.0 - sn * 0.45), Color(0.98 * tone, 0.93 * tone, 0.80 * tone))
	s.bag_add(bag, tmp)


## 둘레의 큰 것: 전봇대와 전깃줄, 먼 마을, 탐조대, 솟대와 푯말, 울타리 + 길가·물건 밑동 풀숲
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
	var rg := WorldNoise.NoiseRng.new(8821)
	var verge := []
	for i in poles.size():
		var p = poles[i]
		if p == null:
			continue
		var pp: Vector2 = p
		var h := s.h_at(pp) - 0.01
		s.bag_put(bag, "power_pole", pp.x, h, pp.y, -ry, Vector3.ONE)
		s.ring_solids.append(Vector3(pp.x * U, pp.y * U, 0.2))
		# 전봇대 밑동 마른 풀·억새
		for g in roundi(5 * s.density):
			var a := rg.next() * TAU
			var rad := 0.09 + rg.next() * 0.16
			_blade(verge, "winter_grass" if g % 2 == 0 else "tall_sedge", s, pp + Vector2(cos(a), sin(a)) * rad, rg, 0.7, 1.2, Color(0.95, 0.90, 0.78))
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
				var ch := float(s.props.get("wire", {}).get("chunk", Scatter.CHUNK))
				var k := "wire|%d|%d" % [floori(m.x / ch), floori(m.z / ch)]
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
	# 탐조대: 판을 바라보게 길가에 + 주변 억새·들풀로 바닥 접지
	for hd in t.hides:
		s.bag_put(bag, "bird_hide", hd.x, s.h_at(hd) - 0.005, hd.y, atan2(-hd.x, -hd.y), Vector3.ONE)
		for g in roundi(10 * s.density):
			var a := rg.next() * TAU
			var rad := 0.42 + rg.next() * 0.28
			_blade(verge, "tall_sedge" if rg.next() < 0.45 else "winter_grass", s, hd + Vector2(cos(a), sin(a)) * rad, rg, 0.75, 1.25, Color(0.94, 0.88, 0.76))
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
		# 울타리 밑동 풀숲
		for g in roundi(6 * s.density):
			var fp := s.uv(uu + (rg.next() - 0.5) * 0.72, road_v(uu) - 0.48 + (rg.next() - 0.5) * 0.24)
			_blade(verge, "tall_sedge" if rg.next() < 0.35 else "winter_grass", s, fp, rg, 0.75, 1.35, Color(0.98, 0.92, 0.78))
	# 둑길 양쪽 갓길에 우거진 마른 풀·키 큰 억새·잔돌(길과 눈·논의 경계를 벨워터처럼 자연스럽게 녹임)
	var step_u := lerpf(0.55, 0.22, clampf(s.density, 0.0, 1.0))
	var ru_cur := -t.field_r + 0.8
	while ru_cur <= t.field_r - 0.8:
		var rv_c := road_v(ru_cur)
		for side_s in [-1.0, 1.0]:
			for layer in 2:
				var off := (0.28 + rg.next() * 0.20) if layer == 0 else (0.46 + rg.next() * 0.42)
				var p := s.uv(ru_cur + (rg.next() - 0.5) * 0.24, rv_c + side_s * off)
				var rr_p := p.length()
				if rr_p < zr + 0.30 or rr_p > t.field_r - 0.2:
					continue
				t.field_at(p.x, p.y)
				if t.fo_kind == "road" or t.fo_kind == "flood":
					continue
				if t.snow_at_u(p.x, p.y) > 0.72:
					continue
				var tall := (layer == 1 and rg.next() < 0.38) or (layer == 0 and rg.next() < 0.16)
				_blade(verge, "tall_sedge" if tall else "winter_grass", s, p, rg, 0.72 if tall else 0.85, 1.32 if tall else 1.58, Color(0.92 + rg.next() * 0.12, 0.88 + rg.next() * 0.09, 0.76))
				if layer == 0 and rg.next() < 0.14:
					# 길가 돌: 걷는 눈앞을 가리지 않게 작게, 반쯤 묻음(GD-0: 폰 보통의 걷는 화면 앞 큰 바위)
					_stone(verge, s, p, rg, 0.42)
		ru_cur += step_u
	# 둘째 둑길(옆으로 가로지르는 길)과 옆 물길 가장자리에도 마른 들풀·억새 띠를 이어 줌
	var rv_cur := -t.field_r * 0.85
	while rv_cur <= t.field_r * 0.85:
		var ru_c := road_u(rv_cur)
		for side_s in [-1.0, 1.0]:
			var p := s.uv(ru_c + side_s * (0.27 + rg.next() * 0.28), rv_cur + (rg.next() - 0.5) * 0.25)
			var rr_p := p.length()
			if rr_p < zr + 0.35 or rr_p > t.field_r - 0.2:
				continue
			t.field_at(p.x, p.y)
			if t.fo_kind == "road" or t.fo_kind == "flood" or t.snow_at_u(p.x, p.y) > 0.72:
				continue
			var tall := t.fo_kind == "ditch" or rg.next() < 0.24
			_blade(verge, "tall_sedge" if tall else "winter_grass", s, p, rg, 0.74 if tall else 0.85, 1.32 if tall else 1.52, Color(0.92 + rg.next() * 0.11, 0.88 + rg.next() * 0.08, 0.76))
		rv_cur += step_u * 1.25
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
	s.bag_add(bag, verge)


## 들 너머의 먼 숲: 야산 기슭에 자연스레 뭉친 겨울 소나무 군락(안개빛을 머금은 차분한 침엽수 색조)
func far(s: Scatter, bag: Dictionary) -> void:
	var t := s.terrain
	var r := WorldNoise.NoiseRng.new(123)
	var n := roundi(lerpf(90.0, 320.0, clampf(s.density, 0.0, 1.0)))
	var placed := 0
	var tries := 0
	while placed < n and tries < n * 8:
		tries += 1
		var a := r.next() * TAU
		var grove := WorldNoise.fbm(cos(a) * 2.8 + 5.0, sin(a) * 2.8 + 1.0)
		if r.next() > WorldNoise.sstep(0.36, 0.62, grove):
			continue
		var d := t.r_in + 5.5 + pow(r.next(), 0.75) * 30.0
		var x := cos(a) * d
		var z := sin(a) * d
		var ts := 0.62 + r.next() * 0.68
		var y := far_y(t, x, z, d) - 0.04
		var tone := 0.66 + r.next() * 0.20
		# 먼 소나무 군락이 붕 뜨는 콘처럼 보이지 않게 옆으로 퍼뜨리고 겨울 솔빛을 차분히 눌러 줌
		s.bag_put(bag, "pine_far", x, y, z, r.next() * TAU, Vector3(ts * (1.05 + r.next() * 0.45), ts * (0.75 + r.next() * 0.40), ts * (1.05 + r.next() * 0.45)), Color(tone * 0.84, tone * 0.88, tone * 0.92))
		placed += 1
	# 멀리 잎 진 겨울나무 군락
	for i in roundi(24 * s.density):
		var a := r.next() * TAU
		var d := t.r_in + 1.2 + r.next() * 9.5
		var x := cos(a) * d
		var z := sin(a) * d
		var sc := 0.80 + r.next() * 0.55
		s.bag_put(bag, "bare_tree", x, far_y(t, x, z, d) - 0.02, z, r.next() * TAU, Vector3.ONE * sc, Color(0.84, 0.82, 0.80))
	# 판 바깥 너른 들의 풀(GD-0): 걸을 수 있는 끝 너머에도 같은 풀 무더기를 이어 판의 끝이 드러나지 않게. 바깥으로 갈수록 성기게
	var ro := WorldNoise.NoiseRng.new(5813)
	var r0 := t.field_r + 1.2
	var r1 := t.field_r + 9.0
	var step := 0.42 / sqrt(clampf(s.density, 0.2, 1.0))
	var gx := -r1
	while gx <= r1:
		var gz := -r1
		while gz <= r1:
			var x := gx + (ro.next() - 0.5) * step
			var z := gz + (ro.next() - 0.5) * step
			var keep := ro.next()
			gz += step
			var d := sqrt(x * x + z * z)
			if d < r0 or d > r1 or keep > 0.92 * (1.0 - WorldNoise.sstep(r0 + 1.0, r1, d)):
				continue
			var sn := WorldNoise.sstep(0.45, 0.62, WorldNoise.fbm(x * 0.21 + 3.0, z * 0.21 + 7.0)) if d >= t.r_in else s.terrain.snow_at_u(x, z)
			if sn > 0.5:
				continue
			var y := far_y(t, x, z, d) if d >= t.r_in else s.h_at(Vector2(x, z))
			var nm := "winter_grass" if keep < 0.22 else "grass_mat"
			var sc := (0.8 + ro.next() * 0.6) * (1.0 - sn * 0.5)
			var tone := 0.86 + ro.next() * 0.26
			s.bag_put(bag, nm, x, y - 0.006, z, ro.next() * TAU, Vector3(sc, sc * (0.8 + ro.next() * 0.4), sc), Color(0.98 * tone, 0.93 * tone, 0.80 * tone))
		gx += step
