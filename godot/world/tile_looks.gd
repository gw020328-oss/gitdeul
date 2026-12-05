class_name TileLooks
extends RefCounted
## 칸의 생김새 가운데 규칙에 없는 것(흙빛, 자라는 것, 눈, 울퉁불퉁함). 웹 판 visuals.js 의 c, veg, snow, rough.
## 칸의 높이(h)와 물의 높이(WL), 구역의 처음 땅과 바탕은 규칙과 겹치므로 G1의 Content 에서만 읽음(vis_h, vis_wl, zone).
## 빛깔(c)은 그림 방향의 겨울 들녘 빛깔표 쪽으로 옮긴 것(sRGB 글).

const OUT_H := 0.03  # 구역 바깥 땅의 높이(땅 단위). 웹 판 visuals.js OUT_H. 규칙은 쓰지 않음



## 칸의 생김새에 높이(h)를 붙여 줌. 높이는 Content 에서. 모르는 칸은 풀밭의 생김새(높이는 Content 가 이름으로 어림)
static func look(content: Content, tile: String, table: Dictionary = {}, fallback: String = "grass") -> Dictionary:
	# 표는 구역이 줌(zone.looks()). 비면 들녘의 표(실행 때 읽음. 상수로 물면 클래스끼리 물고 돌아 컴파일이 깨짐)
	var tb: Dictionary = table if not table.is_empty() else (load("res://world/zones/field/zone.gd") as GDScript).new().looks()
	var l: Dictionary = tb.get(tile, tb.get(fallback, {"c": "c2b07a", "veg": "", "snow": 0.0})).duplicate()
	l["h"] = content.vis_h(tile)
	return l


## 처음 판의 칸 전부("q,r"에서 칸 id). 저장(Store.new_zone)과 같은 셈을 씀
static func start_tiles(content: Content, zone_id: String) -> Dictionary:
	return Store.new(content).new_zone(content.zone(zone_id), true)["tiles"]
