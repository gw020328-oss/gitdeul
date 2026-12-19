extends TestCase
## godot/data/의 복사본이 저장소의 원본과 같은가(설계 2장). 다르면 python3 godot/tools/sync_data.py
## 고도를 저장소 밖에서 돌릴 때(내보낸 판)는 원본이 없으므로 보지 않음.

const COPIES := [
	["game/demo_content/zones.json", "data/content/zones.json"],
	["game/demo_content/species.json", "data/content/species.json"],
	["game/demo_content/news.json", "data/content/news.json"],
	["model/export/student_field.json", "data/student_field.json"],
	["model/export/student_stream.json", "data/student_stream.json"],
	["model/export/student_forest.json", "data/student_forest.json"],
]


func test_복사본이_원본과_같음() -> bool:
	var repo := ProjectSettings.globalize_path("res://").path_join("..").simplify_path()
	if not FileAccess.file_exists(repo.path_join("game/demo_content/zones.json")):
		print("  저장소 밖이라 건너뜀")
		return true
	for p in COPIES:
		var a := FileAccess.get_file_as_bytes(repo.path_join(p[0]))
		var b := FileAccess.get_file_as_bytes("res://" + p[1])
		ok(a.size() > 0 and a == b, p[1] + "가 " + p[0] + "와 같음")
	return true


func test_내용이_웹_판과_같은_꼴() -> bool:
	var c := Content.new()
	eq(c.zones.map(func(z): return z.id), ["field", "stream", "forest", "coast"], "구역")
	eq(c.allsp.size(), 36, "서른여섯 종")
	eq(c.zone("field").paintTiles.map(func(t): return t.id), ["paddy", "marsh", "water", "reedbed", "grass", "wood"], "들녘의 칸 바꾸기")
	eq(c.zone("field").hard.map(func(s): return s.id), ["crane", "stork", "swan"], "들녘의 어려운 발길")
	eq(c.news_text(["visitors_coming", "guest"], "field") != "", true, "소식 글")
	ok(c.vis_h("pool") < c.vis_wl() - 0.03, "웅덩이는 물 칸")
	return true
