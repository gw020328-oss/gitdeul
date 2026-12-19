class_name WorldTier
extends RefCounted
## 품질 단계마다 땅(world/)이 그리는 값을 한 곳에 모음(GD-0 폰 단계 되돌리기).
## 단계의 바탕 값(해 그림자를 켤지, 그림자 지도 크기와 갈래, 3D 배율, 흩뿌림 양, 먼 것의 거리)은 core/quality.gd 의 TIERS 이고,
## 여기는 땅 쪽에서만 읽는 값임. 두 표를 합친 것은 world/README.md 의 "품질 단계마다"에 있음.
##
##   sub          칸 반지름을 몇 조각으로 나누나(땅 그물의 촘촘함. 둘레까지 같은 간격)
##   ground       땅 셰이더. "full" terrain.gdshader, "phone" terrain_phone.gdshader(넓은 빛깔 변화와 얼룩을 꼭짓점에서 셈)
##   glow         번짐(밝은 곳이 둘레로 은은히 번짐). 폰은 끔. 걷는 화면에서 화소 차가 16(255 가운데)을 넘는 곳이 없고 한 장면이 0.05ms 쯤 줆
##   ring_sectors 둘레의 땅을 몇 방향으로 나누나. ring_split 이 참이면 방향마다 가까움과 멂 두 조각.
##                폰은 6 방향에 나누지 않음(16조각이 6. 걷는 화면에서 그리기 7번쯤 줆, 세모는 1만쯤 늚), PC 는 8 방향에 나눔
##   merge_static 움직이지 않는 것을 재질이 같은 것끼리 그물 하나로(먼 산줄기 넷이 하나, 시내의 수중 카메라 조각 16개가 4개. 그림은 같음)
##   shadow_merge 둘레의 큰 것(나무, 집, 큰 바위)의 그림자를 12~24m 조각마다가 아니라 물건마다 판 가운데서 본 방향 몇 덩이로 그림(scatter.gd).
##                0 이면 끔. 숲의 그림자 그리기가 30번쯤 줆. 덩이가 클수록 그리기는 줄고 그림자 그물을 셈하는 몫은 늚(셋이 알맞음)
##   lod_px       모형 LOD 를 고르는 문턱(화소. Viewport.mesh_lod_threshold). 고도의 기본은 1
##   tend_lite    가꾸는 화면을 가볍게(둘레의 가벼운 땅 셰이더, 먼 들 안 그림, 둘레의 작은 것과 그림자 없음)
##   cover        세 구역의 땅(GD-0)이 더한 땅 위의 작은 것(냇가의 풀 융단과 들꽃 무리, 숲 바닥의 낙엽 더미, 바닷가의 조개껍데기)의 양(0~1).
##                흩뿌림 양(scatter)에 또 곱함. 폰은 0(그리기와 세모를 늘리지 않음. 땅 셰이더의 무늬로만 올림)
##   rich         촘촘한 질감(GD-0 rich): 물건의 겉에 코드로 구운 재질 그림(기와, 판자, 회벽, 볏짚, 돌, 껍질, 눈)을 입힘. 폰 낮음은 끔
##   tend_trees   가꾸는 화면에서 둘레에 판과 같은 크기로 줄인 나무를 세우나(숲. WorldZone.tend_extras). 폰과 PC 낮음은 안 함
const TIERS := {
	Quality.PHONE_LOW: {"sub": 3, "ground": "phone", "glow": false, "ring_sectors": 6, "ring_split": false, "merge_static": true, "shadow_merge": 3, "lod_px": 2.0, "tend_lite": true, "cover": 0.0, "tend_trees": false, "rich": false},
	Quality.PHONE_MID: {"sub": 4, "ground": "phone", "glow": false, "ring_sectors": 6, "ring_split": false, "merge_static": true, "shadow_merge": 3, "lod_px": 2.0, "tend_lite": true, "cover": 0.0, "tend_trees": false, "rich": true},
	Quality.PC_LOW: {"sub": 4, "ground": "full", "glow": true, "ring_sectors": 8, "ring_split": true, "merge_static": false, "shadow_merge": 0, "lod_px": 1.0, "tend_lite": true, "cover": 0.5, "tend_trees": false, "rich": true},
	Quality.PC_MID: {"sub": 5, "ground": "full", "glow": true, "ring_sectors": 8, "ring_split": true, "merge_static": false, "shadow_merge": 0, "lod_px": 1.0, "tend_lite": false, "cover": 1.0, "tend_trees": true, "rich": true},
	Quality.PC_HIGH: {"sub": 6, "ground": "full", "glow": true, "ring_sectors": 8, "ring_split": true, "merge_static": false, "shadow_merge": 0, "lod_px": 1.0, "tend_lite": false, "cover": 1.0, "tend_trees": true, "rich": true},
}


static func values(tier: String) -> Dictionary:
	return TIERS[Quality.resolve(tier)]
