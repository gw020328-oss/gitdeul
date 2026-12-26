class_name PropLook
extends RefCounted
## 흩뿌린 물건의 실사적인 PBR 재질(world/prop.gdshader)을 만듦.
## SWAY: 이름 -> [꼭대기 폭(m), 휨, 빠르기, 끝 밝게]. 없는 물건은 움직이지 않음(돌, 집, 울타리, 볏단, 먼 나무)
## PBR: 이름 -> [rough, spec, norm_amt, norm_sx, norm_sy, frost, backlight, grain_tint, crown_grad, ao]

const PROP_SHADER := preload("res://world/prop.gdshader")
## 촘촘한 질감(GD-0 rich): 코드로 구운 재질 그림 묶음(tools/bake_tex/rich_tex.py)
const RICH_ALB := preload("res://assets/textures/rich/rich_alb.png")
const RICH_NRM := preload("res://assets/textures/rich/rich_nrm.png")
## 물건마다 재질 갈래(prop.gdshader 의 rich_kind): 1 집(지붕 있음), 2 볏짚, 3 돌, 4 나무, 5 콘크리트 기둥, 6 나무로 짠 것(지붕 없음), 7 비닐(여기까지 겨울 들녘),
## 8 냇돌, 9 잎나무(봄 냇가), 10 갯바위(가을 바닷가), 11 숲 바위(이끼 갓은 이끼 층, 여름 숲. GD-46 세 구역).
## [갈래, 그림 크기 배율, 지붕 빛깔]. 표에 없는 물건은 예전 그대로
const RICH := {
	"farm_hut": [1, 1.0, Color("8e3a26")],
	"bird_hide": [1, 1.0, Color("4a4f5c")],
	"pavilion": [1, 1.0, Color("55555c")],
	"straw_stack": [2, 1.0, Color()],
	"straw_sheaves": [2, 1.0, Color()],
	"bale_wrap": [7, 1.0, Color()],
	"greenhouse": [7, 1.0, Color()],
	"reed_blind": [6, 0.8, Color()],
	"stone_small": [3, 0.6, Color()],
	"stone_big": [3, 1.0, Color()],
	"stone_wall": [3, 0.8, Color()],
	"bare_tree": [4, 1.0, Color()],
	"snow_pine": [4, 1.0, Color()],
	"bush": [4, 0.7, Color()],
	"power_pole": [5, 1.0, Color()],
	"fence": [6, 0.8, Color()],
	"sign_post": [6, 0.6, Color()],
	"sotdae": [6, 0.7, Color()],
	"water_gate": [6, 1.0, Color()],
	# 봄 냇가(GD-46 세 구역): 8 냇돌, 9 잎나무. 마을 집은 지붕 빛깔을 모형 그대로(Color() 검정)
	"river_rock": [8, 0.5, Color()],
	"stepping_stone": [8, 0.5, Color()],
	"pebbles": [8, 0.25, Color()],
	"weir": [8, 0.6, Color()],
	"fishway": [8, 0.8, Color()],
	"willow": [9, 1.0, Color()],
	"cherry_tree": [9, 1.0, Color()],
	"spring_bush": [9, 0.7, Color()],
	"village_house": [1, 1.0, Color()],
	# 가을 바닷가(GD-46 세 구역): 곰솔은 나무(4), 갯바위 10, 나무 말뚝과 틀은 나무로 짠 것(6)
	"black_pine": [4, 1.0, Color()],
	"sea_rock": [10, 1.0, Color()],
	"seal_rock": [10, 1.0, Color()],
	"mud_stakes": [6, 0.6, Color()],
	"sand_fence": [6, 0.6, Color()],
	"farm_frame": [6, 0.8, Color()],
	"mud_sled": [6, 0.7, Color()],
	# 여름 숲(GD-46 세 구역): 활엽수와 덤불은 잎나무(잎 덩이와 껍질), 바늘잎나무와 죽은 나무, 그루터기는 나무(솔잎 덩이와 껍질), 바위는 숲 바위
	"oak_tree": [9, 1.0, Color()],
	"hornbeam_tree": [9, 1.0, Color()],
	"forest_bush": [9, 0.7, Color()],
	"red_pine": [4, 1.0, Color()],
	"fir_tree": [4, 1.0, Color()],
	"dead_tree": [4, 1.0, Color()],
	"stump": [4, 0.6, Color()],
	"mossy_rock": [11, 1.0, Color()],
	"stone_cairn": [11, 0.6, Color()],
	"nest_box": [6, 0.5, Color()],
}
## 볏짚 원통 펴기: 한 바퀴에 그림 몇 장(정수)
const STRAW_K := {"straw_stack": 7.0, "straw_sheaves": 4.0}

const SWAY := {
	# 풀: 가볍게 자주
	"grass_tuft": [0.045, 1.6, 1.0, 0.18],
	"river_grass": [0.05, 1.6, 1.0, 0.18],
	"wildflower": [0.05, 1.6, 1.0, 0.12],
	"fern": [0.03, 1.6, 0.9, 0.12],
	"dune_grass": [0.06, 1.6, 1.1, 0.18],
	"saltwort": [0.02, 1.8, 0.9, 0.08],
	"glasswort": [0.015, 1.8, 0.9, 0.06],
	"sea_aster": [0.04, 1.6, 1.0, 0.12],
	"bank_sedge": [0.07, 1.8, 1.0, 0.15],
	# 갈대: 크게 천천히
	"reed_clump": [0.16, 2.2, 0.8, 0.16],
	"coast_reed": [0.16, 2.2, 0.8, 0.16],
	# 덤불
	"bush": [0.025, 2.0, 0.8, 0.04],
	"spring_bush": [0.03, 2.0, 0.8, 0.04],
	"forest_bush": [0.03, 2.0, 0.8, 0.04],
	# 나무: 잎 덩이만 느리게
	"willow": [0.14, 2.5, 0.55, 0.0],
	"cherry_tree": [0.06, 3.0, 0.5, 0.0],
	"oak_tree": [0.07, 3.0, 0.5, 0.0],
	"hornbeam_tree": [0.07, 3.0, 0.5, 0.0],
	"red_pine": [0.05, 3.0, 0.45, 0.0],
	"fir_tree": [0.05, 3.0, 0.45, 0.0],
	"black_pine": [0.05, 3.0, 0.45, 0.0],
	"snow_pine": [0.04, 3.0, 0.45, 0.0],
	"bare_tree": [0.05, 3.0, 0.5, 0.0],
	"dead_tree": [0.03, 3.0, 0.5, 0.0],
}

## 재질별 PBR 프로파일: [rough, spec, norm_amt, norm_sx, norm_sy, frost, backlight, grain_tint, crown_grad, ao]
const PBR := {
	# 마른 풀·갈대: 따스한 역광 투과, 은은한 마른 줄기 광택, 강한 밑동 접지 음영
	"grass_tuft": [0.60, 0.40, 0.16, 3.5, 1.2, 0.06, 0.42, 0.10, 0.18, 0.55],
	"reed_clump": [0.58, 0.42, 0.18, 4.0, 1.0, 0.05, 0.48, 0.12, 0.22, 0.55],
	"bush": [0.80, 0.26, 0.28, 3.4, 2.6, 0.18, 0.18, 0.14, 0.20, 0.52],
	# 볏단·낟가리: 거친 세로 짚 섬유 결, 겨울 서리, 묵직한 접지 음영
	"straw_sheaves": [0.90, 0.22, 0.36, 5.6, 1.1, 0.10, 0.10, 0.18, 0.18, 0.58],
	"straw_stack": [0.92, 0.20, 0.36, 5.0, 1.2, 0.12, 0.06, 0.18, 0.16, 0.60],
	# 곤포 사일리지: 반질한 흰 비닐 랩 광택 + 감긴 주름 노멀(눈 자동분기 끔)
	"bale_wrap": [0.30, 0.66, 0.20, 2.6, 2.6, 0.04, 0.04, 0.10, 0.10, 0.54],
	# 나무(소나무, 겨울 활엽수, 먼 소나무): 바늘잎 역광 투과, 포슬한 눈, 거친 껍질·잔가지 서리
	"snow_pine": [0.74, 0.28, 0.24, 3.2, 2.8, 0.06, 0.36, 0.14, 0.26, 0.50],
	"bare_tree": [0.86, 0.24, 0.36, 3.8, 1.2, 0.18, 0.06, 0.16, 0.18, 0.50],
	"pine_far": [0.88, 0.16, 0.18, 2.0, 2.0, 0.10, 0.22, 0.10, 0.22, 0.40],
	# 돌·돌담: 각진 암석 노멀, 윗면 서리, 단단한 접지 음영
	"stone_small": [0.78, 0.34, 0.38, 3.4, 3.4, 0.14, 0.0, 0.18, 0.14, 0.58],
	"stone_big": [0.80, 0.32, 0.40, 2.6, 2.6, 0.16, 0.0, 0.20, 0.16, 0.60],
	"stone_wall": [0.82, 0.30, 0.40, 2.8, 2.6, 0.16, 0.0, 0.20, 0.16, 0.60],
	# 목재·구조물(울타리, 탐조대, 농막, 정자, 푯말, 솟대, 전봇대, 수문, 갈대 가림막)
	"fence": [0.82, 0.28, 0.36, 4.0, 0.9, 0.12, 0.0, 0.20, 0.14, 0.56],
	"bird_hide": [0.82, 0.28, 0.34, 3.6, 1.0, 0.10, 0.0, 0.20, 0.16, 0.58],
	"farm_hut": [0.78, 0.32, 0.30, 3.0, 1.2, 0.08, 0.0, 0.16, 0.14, 0.56],
	"pavilion": [0.78, 0.32, 0.30, 3.0, 1.1, 0.10, 0.0, 0.16, 0.14, 0.54],
	"sign_post": [0.80, 0.30, 0.34, 3.8, 0.9, 0.12, 0.0, 0.18, 0.12, 0.54],
	"sotdae": [0.82, 0.28, 0.36, 4.0, 0.9, 0.12, 0.0, 0.18, 0.12, 0.52],
	"power_pole": [0.84, 0.26, 0.34, 3.2, 1.2, 0.06, 0.0, 0.18, 0.10, 0.52],
	"water_gate": [0.68, 0.42, 0.32, 3.2, 2.0, 0.10, 0.0, 0.16, 0.12, 0.54],
	"reed_blind": [0.88, 0.22, 0.36, 5.4, 1.0, 0.12, 0.14, 0.18, 0.16, 0.56],
	# 비닐하우스: 반짝이는 반투명 비닐 반사 + 주름 노멀
	"greenhouse": [0.24, 0.72, 0.14, 2.4, 2.2, 0.06, 0.16, 0.08, 0.10, 0.50],
	# ---- 여름 숲: 서리 0.0, 잎 역광 투과, 거친 나무껍질과 화강암 노멀 ----
	"oak_tree": [0.76, 0.26, 0.24, 3.0, 2.4, 0.0, 0.42, 0.14, 0.24, 0.52],
	"hornbeam_tree": [0.74, 0.28, 0.22, 3.2, 2.2, 0.0, 0.45, 0.13, 0.24, 0.50],
	"red_pine": [0.76, 0.26, 0.26, 3.2, 2.4, 0.0, 0.36, 0.15, 0.24, 0.52],
	"fir_tree": [0.74, 0.28, 0.24, 3.2, 2.8, 0.0, 0.38, 0.14, 0.26, 0.52],
	"oak_mid": [0.86, 0.16, 0.16, 2.0, 2.0, 0.0, 0.26, 0.10, 0.22, 0.40],
	"fir_mid": [0.86, 0.16, 0.18, 2.0, 2.0, 0.0, 0.24, 0.10, 0.22, 0.40],
	"dead_tree": [0.88, 0.22, 0.38, 4.0, 1.1, 0.0, 0.04, 0.18, 0.16, 0.54],
	"stump": [0.86, 0.24, 0.36, 3.8, 1.2, 0.0, 0.04, 0.18, 0.14, 0.58],
	"forest_bush": [0.78, 0.24, 0.24, 3.0, 2.6, 0.0, 0.26, 0.14, 0.20, 0.54],
	"fern": [0.68, 0.30, 0.18, 3.2, 2.4, 0.0, 0.30, 0.12, 0.18, 0.54],
	"mossy_rock": [0.80, 0.30, 0.38, 2.8, 2.6, 0.0, 0.0, 0.20, 0.16, 0.60],
	"stone_cairn": [0.78, 0.32, 0.38, 3.2, 3.0, 0.0, 0.0, 0.18, 0.14, 0.56],
	"nest_box": [0.80, 0.28, 0.34, 3.6, 1.0, 0.0, 0.0, 0.18, 0.14, 0.52],
	"path_block": [0.82, 0.26, 0.36, 3.8, 1.0, 0.0, 0.0, 0.18, 0.12, 0.54],
	# ---- 봄 냇가: 서리 0.0, 버드나무·벚꽃 역광 투과, 젖은 물돌·콘크리트·마을 집 ----
	"willow": [0.72, 0.28, 0.22, 3.0, 2.6, 0.0, 0.34, 0.12, 0.22, 0.50],
	"cherry_tree": [0.70, 0.26, 0.18, 2.8, 2.4, 0.0, 0.32, 0.10, 0.20, 0.48],
	"spring_bush": [0.76, 0.26, 0.24, 3.0, 2.4, 0.0, 0.26, 0.13, 0.20, 0.52],
	"river_grass": [0.66, 0.30, 0.16, 3.6, 1.2, 0.0, 0.24, 0.10, 0.16, 0.54],
	"wildflower": [0.66, 0.28, 0.14, 3.0, 1.6, 0.0, 0.22, 0.08, 0.14, 0.50],
	"bank_sedge": [0.64, 0.32, 0.18, 4.0, 1.0, 0.0, 0.26, 0.12, 0.18, 0.54],
	"pebbles": [0.70, 0.40, 0.32, 3.4, 3.4, 0.0, 0.0, 0.16, 0.12, 0.54],
	"river_rock": [0.72, 0.38, 0.36, 2.8, 2.8, 0.0, 0.0, 0.18, 0.16, 0.58],
	"stepping_stone": [0.72, 0.38, 0.36, 3.0, 3.0, 0.0, 0.0, 0.18, 0.14, 0.56],
	"weir": [0.80, 0.30, 0.34, 2.8, 2.0, 0.0, 0.0, 0.16, 0.12, 0.58],
	"fishway": [0.74, 0.36, 0.36, 3.0, 2.8, 0.0, 0.0, 0.18, 0.14, 0.56],
	"village_house": [0.80, 0.28, 0.30, 3.0, 1.2, 0.0, 0.0, 0.16, 0.14, 0.56],
	"rest_post": [0.82, 0.26, 0.36, 3.8, 1.0, 0.0, 0.0, 0.18, 0.12, 0.54],
	# ---- 가을 바닷가: 서리 0.0, 해송·갈대 역광 투과, 젖은 갯바위·어구·소금 결정 ----
	"black_pine": [0.76, 0.26, 0.26, 3.2, 2.4, 0.0, 0.32, 0.15, 0.24, 0.52],
	"black_pine_far": [0.86, 0.16, 0.18, 2.0, 2.0, 0.0, 0.22, 0.10, 0.20, 0.40],
	"sea_rock": [0.72, 0.38, 0.40, 2.6, 2.6, 0.0, 0.0, 0.20, 0.16, 0.60],
	"seal_rock": [0.70, 0.40, 0.38, 2.4, 2.6, 0.0, 0.0, 0.18, 0.16, 0.60],
	"coast_reed": [0.62, 0.34, 0.18, 4.0, 1.0, 0.0, 0.38, 0.12, 0.22, 0.54],
	"dune_grass": [0.66, 0.30, 0.16, 3.6, 1.2, 0.0, 0.26, 0.10, 0.18, 0.52],
	"saltwort": [0.70, 0.34, 0.20, 3.2, 2.4, 0.0, 0.22, 0.12, 0.18, 0.52],
	"saltwort_mat": [0.72, 0.32, 0.22, 3.2, 2.4, 0.0, 0.18, 0.12, 0.16, 0.52],
	"glasswort": [0.64, 0.40, 0.18, 3.0, 2.4, 0.0, 0.24, 0.10, 0.18, 0.50],
	"sea_aster": [0.68, 0.28, 0.16, 3.0, 2.0, 0.0, 0.24, 0.10, 0.16, 0.50],
	"sand_fence": [0.84, 0.24, 0.36, 4.4, 1.0, 0.0, 0.08, 0.18, 0.14, 0.54],
	"mud_stakes": [0.80, 0.30, 0.38, 3.8, 1.1, 0.0, 0.0, 0.18, 0.14, 0.58],
	"farm_frame": [0.80, 0.30, 0.34, 3.6, 1.2, 0.0, 0.0, 0.18, 0.14, 0.58],
	"net_floats": [0.68, 0.42, 0.30, 3.2, 3.2, 0.0, 0.0, 0.16, 0.14, 0.56],
	"mud_sled": [0.76, 0.34, 0.32, 3.6, 1.2, 0.0, 0.0, 0.16, 0.12, 0.56],
	"salt_pile": [0.62, 0.46, 0.30, 4.2, 4.2, 0.0, 0.04, 0.12, 0.14, 0.50],
	"crab_hole": [0.68, 0.42, 0.34, 3.6, 3.6, 0.0, 0.0, 0.16, 0.10, 0.54],
}

const DEFAULT_PBR := [0.76, 0.34, 0.24, 2.6, 1.6, 0.10, 0.08, 0.13, 0.15, 0.48]

## 풀이 바닥에 녹아들게(GD-0 look-soft, 참고 Bellwater). 이름 -> [땅 빛깔을 이어받는 몫, 법선을 위로 기울이는 몫].
## 땅 빛깔: Scatter._write 가 놓인 자리의 땅 빛깔 쪽으로 인스턴스 빛깔을 기울임(짓는 때 한 번. 그리는 몫은 그대로).
## 법선: 포기가 땅과 같은 쪽을 보고 빛을 받아 바닥보다 짙게 점처럼 찍혀 보이지 않게 함. 이 풀들은 밑동 그늘(ao)도 GRASS_AO 로 줄임.
## 들녘(grass_tuft)은 마른 풀 깔개 위의 마른 풀이라 가장 가까워 조금만. 바닷가의 붉은 칠면초와 퉁퉁마디는 땅과 다른 빛깔이 뜻이라 빛깔은 그대로
const GROUND := {
	"river_grass": [0.45, 0.45],
	"bank_sedge": [0.45, 0.45],
	"fern": [0.4, 0.4],
	"wildflower": [0.2, 0.35],
	"grass_tuft": [0.2, 0.3],
	"dune_grass": [0.3, 0.35],
	"sea_aster": [0.15, 0.3],
	"saltwort": [0.0, 0.3],
	"saltwort_mat": [0.0, 0.3],
	"glasswort": [0.0, 0.3],
}
const GRASS_AO := 0.24
## 물건 모두의 밑동 그늘(ao)과 아래쪽 그늘(crown_grad)에 곱함. 바닥 빛이 밝아진 땅 위에서 바위와 덤불의 밑이 짙은 잿빛 띠로 따로 놀지 않게
const AO_K := 0.7
const CROWN_K := 0.75

## 잎 덩이가 각진 면마다 따로 빛을 받지 않게, 덩이 가운데에서 바깥쪽(구)으로 법선을 기울임. 이름 -> [몫, 가운데의 높이(그물 높이의 몫)].
## 초록 잎에만 걸고 줄기, 꽃, 눈은 그대로(prop.gdshader). 꼴은 그대로
const SOFT := {
	"bush": [0.45, 0.5],
	"forest_bush": [0.6, 0.45],
	"spring_bush": [0.6, 0.45],
	"oak_tree": [0.5, 0.72],
	"hornbeam_tree": [0.5, 0.72],
	"oak_mid": [0.5, 0.7],
	"willow": [0.45, 0.68],
	"red_pine": [0.35, 0.78],
	"black_pine": [0.35, 0.78],
	"fir_tree": [0.3, 0.6],
	"fir_mid": [0.3, 0.6],
	"snow_pine": [0.25, 0.6],
}


## 여러 꼴(이름_b, _c, _d)은 첫째 꼴의 이름
static func base_name(nm: String) -> String:
	var base := nm
	for suf in ["_b", "_c", "_d"]:
		if base.ends_with(suf):
			base = base.trim_suffix(suf)
	return base


## 땅 빛깔을 이어받는 몫(0 이면 그대로). Scatter._write 가 씀
static func ground_tint(nm: String) -> float:
	var g: Array = GROUND.get(nm, GROUND.get(base_name(nm), [0.0, 0.0]))
	return g[0]

## 밑동 그늘 기본값
const AO := 0.48
const AO_LEN := 0.38


## glb 의 재질 하나를 실사 PBR 셰이더로 바꿈. prop_nm_tex 를 공유하면 텍스처 생성을 아낌
static func material(src: BaseMaterial3D, nm: String, aabb: AABB, prop_nm_tex: Texture2D = null) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = PROP_SHADER
	m.set_shader_parameter("albedo", src.albedo_color)
	m.set_shader_parameter("vc_srgb", 1.0 if src.vertex_color_is_srgb else 0.0)
	m.set_shader_parameter("h0", aabb.position.y)
	m.set_shader_parameter("h1", aabb.size.y)
	m.set_shader_parameter("prop_nm", prop_nm_tex if prop_nm_tex != null else WorldTex.prop_normal())
	# 여러 꼴(이름_b, _c, _d)은 첫째 꼴의 값을 씀
	var base := base_name(nm)
	var s: Array = SWAY.get(nm, SWAY.get(base, [0.0, 2.0, 1.0, 0.0]))
	m.set_shader_parameter("sway", s[0])
	m.set_shader_parameter("bend_pow", s[1])
	m.set_shader_parameter("sway_speed", s[2])
	m.set_shader_parameter("tip", s[3])
	var p: Array = PBR.get(nm, PBR.get(base, DEFAULT_PBR))
	m.set_shader_parameter("rough_val", p[0])
	m.set_shader_parameter("spec_val", p[1])
	m.set_shader_parameter("norm_amt", p[2])
	m.set_shader_parameter("norm_scale", Vector2(p[3], p[4]))
	m.set_shader_parameter("frost_amt", p[5])
	m.set_shader_parameter("backlight_amt", p[6])
	m.set_shader_parameter("grain_tint", p[7])
	m.set_shader_parameter("crown_grad", p[8] * CROWN_K)
	var g: Array = GROUND.get(nm, GROUND.get(base, []))
	m.set_shader_parameter("ao", minf(p[9], GRASS_AO) if not g.is_empty() else p[9] * AO_K)
	if not g.is_empty():
		m.set_shader_parameter("ground_n", g[1])
	var sf: Array = SOFT.get(nm, SOFT.get(base, []))
	if not sf.is_empty():
		m.set_shader_parameter("soft_n", sf[0])
		m.set_shader_parameter("soft_c", sf[1])
	m.set_shader_parameter("ao_len", minf(AO_LEN, aabb.size.y * 0.65))
	var rk: Array = RICH.get(nm, RICH.get(base, []))
	if not rk.is_empty():
		m.set_shader_parameter("rich_kind", int(rk[0]))
		m.set_shader_parameter("rich_tile", float(rk[1]))
		if int(rk[0]) == 1:
			m.set_shader_parameter("roof_color", rk[2])
		m.set_shader_parameter("straw_k", float(STRAW_K.get(base, 6.0)))
		m.set_shader_parameter("rich_alb", RICH_ALB)
		m.set_shader_parameter("rich_nrm", RICH_NRM)
	if base in ["snow_pine", "pine_far", "bare_tree", "bush",
			"oak_tree", "hornbeam_tree", "red_pine", "fir_tree", "oak_mid", "fir_mid", "forest_bush", "fern",
			"willow", "spring_bush",
			"black_pine", "black_pine_far"]:
		m.set_shader_parameter("foliage_mode", 1.0)
	if base in ["bale_wrap",
			"oak_tree", "hornbeam_tree", "red_pine", "fir_tree", "oak_mid", "fir_mid",
			"dead_tree", "stump", "forest_bush", "fern", "mossy_rock", "stone_cairn", "nest_box", "path_block",
			"willow", "cherry_tree", "spring_bush", "river_grass", "wildflower", "bank_sedge",
			"pebbles", "river_rock", "stepping_stone", "weir", "fishway", "village_house", "rest_post",
			"black_pine", "black_pine_far", "sea_rock", "seal_rock", "coast_reed", "dune_grass",
			"saltwort", "saltwort_mat", "glasswort", "sea_aster", "sand_fence", "mud_stakes",
			"farm_frame", "net_floats", "mud_sled", "salt_pile", "crab_hole"]:
		m.set_shader_parameter("no_snow_auto", 1.0)
	return m


## 지붕과 창턱에 눈이 따로 얹힌 겨울 들녘의 모형. 눈은 저마다 떨어진 흰 조각이라 떼어 내도 밑의 지붕이 그대로 있음
const SNOW_CAPS := ["bird_hide", "farm_hut", "pavilion"]


## 눈이 없는 구역(여름 숲, 가을 바닷가)이 들녘의 물건을 빌려 쓸 때: 얹힌 눈 조각을 떼고, 윗면의 서리와 흰 데를 눈으로 바꾸는 셈을 끔
static func bare(mesh: ArrayMesh, nm: String) -> ArrayMesh:
	var out := mesh
	if base_name(nm) in SNOW_CAPS:
		out = ArrayMesh.new()
		for i in mesh.get_surface_count():
			var arr := mesh.surface_get_arrays(i)
			arr[Mesh.ARRAY_INDEX] = _no_snow(arr[Mesh.ARRAY_INDEX], arr[Mesh.ARRAY_COLOR])
			out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
			out.surface_set_material(i, mesh.surface_get_material(i))
	for i in out.get_surface_count():
		var m := out.surface_get_material(i) as ShaderMaterial
		if m != null:
			m.set_shader_parameter("frost_amt", 0.0)
			m.set_shader_parameter("no_snow_auto", 1.0)
	return out


## 세 꼭짓점이 모두 눈빛인 세모를 뺀 차례
static func _no_snow(idx: PackedInt32Array, col: PackedColorArray) -> PackedInt32Array:
	var out := PackedInt32Array()
	for t in range(0, idx.size(), 3):
		if not (is_snow(col[idx[t]]) and is_snow(col[idx[t + 1]]) and is_snow(col[idx[t + 2]])):
			out.append_array([idx[t], idx[t + 1], idx[t + 2]])
	return out


## 눈빛인가(밝고 빛깔이 옅음). 회벽(0.8, 0.65, 0.47)과 주춧돌(0.48)은 아님
static func is_snow(c: Color) -> bool:
	var lum := c.r * 0.299 + c.g * 0.587 + c.b * 0.114
	return lum > 0.5 and maxf(c.r, maxf(c.g, c.b)) - minf(c.r, minf(c.g, c.b)) < lum * 0.2


## 품질 단계가 촘촘한 질감을 켜고 끔(WorldTier 의 rich. 폰 낮음은 끔). 그물의 재질에 씀
static func set_rich(mesh: Mesh, on: bool) -> void:
	if mesh == null:
		return
	for i in mesh.get_surface_count():
		var mat := mesh.surface_get_material(i) as ShaderMaterial
		if mat != null and mat.shader == PROP_SHADER:
			mat.set_shader_parameter("rich_on", 1.0 if on else 0.0)
