extends TestCase
## tools/compare.py를 PNG 몇 장으로 돌려 봄. python3와 numpy, Pillow가 있어야 하고 없으면 건너뜀(출력에 알림).

## 다른 작업 사본이 같은 때 확인 명령을 돌려도 부딪치지 않게 프로세스 번호를 붙임(user://는 사본끼리 함께 씀)
var DIR := "user://test_tools_compare_%d" % OS.get_process_id()
var _python := ""


func _find_python() -> String:
	for p in ["python3", "python"]:
		var out := []
		if OS.execute(p, ["-c", "import numpy, PIL"], out, true) == 0:
			return p
	return ""


func _png(path: String, color: Color, w := 64, h := 32, dot := Vector2i(-1, -1)) -> void:
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	img.fill(color)
	if dot.x >= 0:
		img.set_pixelv(dot, Color.WHITE)
	img.save_png(path)


func _run(args: Array) -> Dictionary:
	var out := []
	var script := ProjectSettings.globalize_path("res://tools/compare.py")
	var code := OS.execute(_python, [script] + args, out, true)
	return {"code": code, "text": "".join(out)}


func _abs(rel: String) -> String:
	return ProjectSettings.globalize_path(DIR.path_join(rel))


func _setup() -> void:
	DirAccess.make_dir_recursive_absolute(DIR + "/a")
	DirAccess.make_dir_recursive_absolute(DIR + "/b")


func _teardown() -> void:
	_rm(DIR)


func _rm(dir: String) -> void:
	for d in DirAccess.get_directories_at(dir):
		_rm(dir.path_join(d))
	for f in DirAccess.get_files_at(dir):
		DirAccess.remove_absolute(dir.path_join(f))
	DirAccess.remove_absolute(dir)


func test_같은_그림과_다른_그림() -> bool:
	_python = _find_python()
	if _python == "":
		skip("python3와 numpy, Pillow가 없음(compare.py를 못 돌림)")
		return true
	_setup()
	_png(DIR + "/a/same.png", Color("cda769"))
	_png(DIR + "/b/same.png", Color("cda769"))
	_png(DIR + "/a/dot.png", Color("cda769"))
	_png(DIR + "/b/dot.png", Color("cda769"), 64, 32, Vector2i(10, 10))
	_png(DIR + "/a/size.png", Color("cda769"))
	_png(DIR + "/b/size.png", Color("cda769"), 32, 32)
	_png(DIR + "/a/only_a.png", Color.RED)

	# 같은 그림만: --exact도 통과하고 0으로 끝남
	var same := _run([_abs("a/same.png"), _abs("b/same.png"), _abs("out_same"), "--exact", "--quiet"])
	eq(same["code"], 0, "같은 그림은 --exact에서 0")
	var js: Array = JSON.parse_string(FileAccess.get_file_as_string(DIR + "/out_same/견준_결과.json"))
	eq(js[0]["changed"], 0, "다른 화소 0")
	near(js[0]["mean"], 0.0, 1e-9, "평균 차이 0")

	# 한 화소만 다름: 숫자가 그것을 잡고, --exact는 1, 차이 그림이 남음
	var dot := _run([_abs("a"), _abs("b"), _abs("out"), "--exact", "--quiet"])
	eq(dot["code"], 1, "다른 것이 있으면 --exact는 1")
	var rows: Array = JSON.parse_string(FileAccess.get_file_as_string(DIR + "/out/견준_결과.json"))
	var by := {}
	for r in rows:
		by[r["name"]] = r
	eq(by["dot"]["changed"], 1, "다른 화소 한 개")
	eq(by["dot"]["pixels"], 64 * 32, "화소 수")
	ok(by["dot"]["maxdiff"] > 0, "가장 큰 채널 차이")
	ok(by["size"].has("note") and str(by["size"]["note"]).contains("크기가 다르다"), "크기가 다르면 알림")
	ok(by["only_a"].has("note"), "한쪽에만 있으면 알림")
	ok(by["same"]["changed"] == 0, "같은 것은 그대로 0")
	ok(FileAccess.file_exists(DIR + "/out/dot_diff.png"), "차이 그림")
	ok(FileAccess.file_exists(DIR + "/out/dot_sheet.png"), "앞뒤 나란히 붙인 그림")
	var sheet := Image.load_from_file(_abs("out/dot_sheet.png"))
	eq(sheet.get_size(), Vector2i(96, 16), "붙인 그림은 반 크기 셋(32x16 x 3)")
	var diff := Image.load_from_file(_abs("out/dot_diff.png"))
	eq(diff.get_size(), Vector2i(64, 32), "차이 그림은 원래 크기")
	ok(diff.get_pixel(10, 10).r > 0.0, "다른 화소가 밝게 남음")
	eq(diff.get_pixel(0, 0), Color.BLACK, "같은 화소는 검정")

	# 기본(--exact 없음)은 달라도 0으로 끝남. 평균 기준을 어기면 1
	var soft := _run([_abs("a/dot.png"), _abs("b/dot.png"), _abs("out_soft"), "--quiet"])
	eq(soft["code"], 0, "기본은 다르다고 실패하지 않음")
	var hard := _run([_abs("a/same.png"), _abs("b/same.png"), _abs("out_hard"), "--max-mean=0.5", "--quiet"])
	eq(hard["code"], 0, "기준 안이면 0")
	# 읽지 못하면 2
	var gone := _run([_abs("없는폴더"), _abs("b"), _abs("out_gone"), "--quiet"])
	eq(gone["code"], 2, "없는 폴더는 2")
	_teardown()
	return true


func test_웹판과_같은_숫자() -> bool:
	_python = _find_python()
	if _python == "":
		skip("python3와 numpy, Pillow가 없음")
		return true
	_setup()
	# 회색 100과 110: 세 채널이 모두 10 어두워/밝아짐 -> 평균 차이 10, 크게 다른 화소(12 초과) 0%, 빨강 초록 파랑 +10, 밝기 100과 110
	_png(DIR + "/a/g.png", Color8(100, 100, 100))
	_png(DIR + "/b/g.png", Color8(110, 110, 110))
	_png(DIR + "/a/h.png", Color8(100, 100, 100))
	_png(DIR + "/b/h.png", Color8(130, 100, 100))   # 평균 차이 10, 크게 다른 화소 없음. 빨강만 +30
	_png(DIR + "/a/i.png", Color8(100, 100, 100))
	_png(DIR + "/b/i.png", Color8(140, 140, 140))   # 평균 차이 40, 크게 다른 화소 100%
	var r := _run([_abs("a"), _abs("b"), _abs("out"), "--quiet"])
	eq(r["code"], 0, "견줌을 마침")
	var rows: Array = JSON.parse_string(FileAccess.get_file_as_string(DIR + "/out/견준_결과.json"))
	var by := {}
	for row in rows:
		by[row["name"]] = row
	near(by["g"]["mean"], 10.0, 1e-9, "평균 차이 10")
	near(by["g"]["big"], 0.0, 1e-9, "10은 12 이하라 크게 다른 화소 0%")
	near(by["g"]["dr"], 10.0, 1e-9, "빨강 +10")
	near(by["g"]["lumA"], 100.0, 1e-6, "밝기 A")
	near(by["g"]["lumB"], 110.0, 1e-6, "밝기 B")
	near(by["h"]["mean"], 10.0, 1e-9, "빨강만 30: 평균 (30+0+0)/3")
	near(by["h"]["dr"], 30.0, 1e-9, "빨강 +30")
	near(by["h"]["dg"], 0.0, 1e-9, "초록 0")
	near(by["i"]["mean"], 40.0, 1e-9, "평균 차이 40")
	near(by["i"]["big"], 100.0, 1e-9, "크게 다른 화소 100%")
	_teardown()
	return true
