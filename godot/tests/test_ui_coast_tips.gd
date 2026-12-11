extends TestCase
## 바닷가의 처음 한 번 안내(3차 회의 준형 1번, 3번): 처음 들어가면 하는 법 네 줄, 영국갯끈풀이 처음 뜨면 무엇인지 한 줄.
## 한 번 본 것은 state.seen 에 남아 다시 뜨지 않음.

var game: Node
var main: Node
var ui: GameUi
var _settings0: Variant
var tut: UiTutorial:
	get:
		return ui.tutorial


func _boot() -> void:
	game = tree.root.get_node("Game")
	_settings0 = ShotKit.use_temp_settings(tree)
	main = add_node((load("res://main.tscn") as PackedScene).instantiate())
	ui = main.get_node("UI")
	await frames(2)
	ui.intro.start_new("지킴이", "깃들 보호구역")
	tut.finish(false)
	for k in ["news", "trash", "trace", "guest", "intruder", "care", "watergate", "stay", "settled"]:
		game.state.seen[k] = 1


func test_바닷가_처음_안내() -> bool:
	await _boot()
	tut.frame(0.6)
	ok(not tut.visible or not tut.line.text.contains("물이 빠져야"), "들녘에서는 안 뜸")
	game.state.z["coast"].open = true
	game.state.zone = "coast"
	tut.frame(11.0)
	tut.frame(0.6)
	ok(tut.visible and tut.line.text.contains("물이 빠져야 게가 나와요"), "바닷가에 처음 오면 하는 법")
	for w in ["앉아서 쌍안경으로", "밤에만 나오는 이웃", "펄과 모래는"]:
		ok(tut.line.text.contains(w), "네 줄: " + w)
	ok(not tut.line.text.contains("AI"), "'AI'라는 말 없음")
	ok(Num.truthy(game.state.seen.get("coast_intro")), "본 것으로 적음(저장에 남음)")
	tut.frame(17.0)
	ok(not tut.visible, "읽을 틈 뒤 내려감")
	tut.frame(0.6)
	ok(not tut.visible, "다시 안 뜸")
	# 영국갯끈풀이 처음 뜸
	game.state.z["coast"].intruder = {"id": "spartina", "days": 0}
	game.state.seen.erase("intruder")
	tut.frame(0.6)
	ok(tut.visible and tut.line.text.contains("밖에서 들어온 풀이에요"), "영국갯끈풀이 무엇인지 한 줄")
	ok(tut.line.text.contains("날마다 이웃의 편안함이 깎여요"), "두면 생기는 일(규칙대로)")
	tut.frame(11.0)
	tut.frame(0.6)
	ok(not tut.visible, "같은 불청객에 일반 안내를 또 띄우지 않음")
	game.state.z["coast"].intruder = null
	game.state.z["coast"].open = false
	game.state.zone = "field"
	return true
