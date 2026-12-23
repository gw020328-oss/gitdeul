extends TestCase
## 만든 사람과 출처 화면의 모형 줄: 받은 Meshy 모형의 이름은 이 판에서 보이는 이웃만 붙음

const FIRST := "res://tests/fixtures/core/release_first.json"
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
