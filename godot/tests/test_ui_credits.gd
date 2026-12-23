extends TestCase
## 만든 사람과 출처 화면의 모형 줄: 받은 Meshy 모형의 이름은 이 판에서 보이는 이웃만 붙음.
## 예보가 배운 기록의 줄: 이 판에 든 구역의 자료가 모두 나오고, 들녘만 든 판에는 다른 구역의 것이 없음

const FIRST := "res://tests/fixtures/core/release_first.json"
## 만든 곳이 쓰라고 한 글 그대로(esa-worldcover.org/en/data-access). 해만 넣음
const WORLDCOVER := "© ESA WorldCover project 2021 / Contains modified Copernicus Sentinel data (2021) processed by ESA WorldCover consortium"
const FARMLAND := "농림수산식품교육문화정보원의 팜맵(2025년)과 국립생태원의 내륙습지 지도"
const BASE := "두루미, 황새, 큰고니"


func _model_line() -> String:
	for mo in UiCredits.data().get("models", []):
		if mo.has("received"):
			return UiCredits.model_names(mo)
	return ""


func test_네_구역_판에는_아홉_종이_다_나옴() -> bool:
	var was: Release = Game.release
	Game.release = Release.load_file()
	eq(_model_line(), BASE + ", 수달, 산양, 하늘다람쥐, 달랑게, 넓적부리도요, 점박이물범 모형", "모형 줄의 이름")
	Game.release = was
	return true


func test_들녘만_든_판에는_들녘의_이웃만() -> bool:
	var was: Release = Game.release
	Game.release = Release.load_file(FIRST)
	eq(_model_line(), BASE + " 모형", "다른 구역의 이웃 이름이 없음")
	Game.release = was
	return true


## 출처 화면을 정말 열어 보이는 글을 모음
func _screen_text(r: Release) -> String:
	var was: Release = Game.release
	var settings0: Variant = ShotKit.use_temp_settings(tree)
	Game.release = r
	UiLayout.override_kind = UiLayout.PHONE
	var main: Node = add_node((load("res://main.tscn") as PackedScene).instantiate())
	var ui: GameUi = main.get_node("UI")
	await frames(2)
	ui.credits.open()
	await frames(2)
	var out := PackedStringArray()
	for c in ui.credits.find_children("*", "Label", true, false):
		if (c as Control).is_visible_in_tree():
			out.append(UiKit.plain((c as Label).text))
	ui.credits.close()
	await frames(2)
	UiLayout.override_kind = ""
	Game.release = was
	ShotKit.restore_settings(tree, settings0)
	return "\n".join(out)


func _aef() -> Dictionary:
	return JSON.parse_string(FileAccess.get_file_as_string("res://data/student_coast.json")).embedding


func test_네_구역_판에는_구역마다_배운_자료가_나옴() -> bool:
	var t := await _screen_text(Release.load_file())
	var aef := _aef()
	ok(str(aef.credit).contains("AlphaEarth"), "학생 파일에 위성 자료의 출처 글이 있음")
	ok(t.contains(str(aef.credit)), "위성 자료의 출처 글이 글자 그대로 나옴")
	ok(t.contains("위성 자료는 %d년 것을 간추려 썼어요. CC BY 4.0." % int(aef.year)), "위성 자료의 해와 이용 조건")
	for w in ["겨울 들녘의 예보는", "봄 냇가 몇몇 이웃의 예보는", "여름 숲 몇몇 이웃의 예보는", "가을 바닷가 몇몇 이웃의 예보는",
			"doi.org/10.15468/dl.mkjcs3", "국립환경과학원 물환경정보시스템의 생물측정망 하천 어류 조사(2011~2025)", "국립생태원 전국자연환경조사(4차, 5차)",
			"국립공원공단 국립공원 생물자원 현황(2002~2024년 조사). 공공누리 제1유형", WORLDCOVER, FARMLAND, "국가해양생태계종합조사 갯벌생태조사(2015~2023)"]:
		ok(t.contains(w), "화면에 나옴: " + w)
	return true


func test_들녘만_든_판에는_들녘의_자료만() -> bool:
	var t := await _screen_text(Release.load_file(FIRST))
	ok(t.contains("겨울 들녘의 예보는") and t.contains("doi.org/10.15468/dl.mkjcs3"), "들녘의 줄은 그대로")
	ok(t.contains(WORLDCOVER) and t.contains("땅 지도에서 읽었어요. CC BY 4.0."), "땅 지도의 출처 글은 들녘만 든 판에도 나옴")
	ok(t.contains(FARMLAND), "들녘의 논과 습지 지도")
	for w in [str(_aef().credit), "AlphaEarth", "냇가", "여름 숲", "바닷가", "생물측정망", "전국자연환경조사", "국립공원", "갯벌"]:
		ok(not t.contains(w), "다른 구역의 자료가 없음: " + w)
	return true
