extends TestCase
## 폰 AI 판단 창에서 펼친 줄이 길어도 그 줄의 머리(이름 줄과 "올 가능성" 줄)가 보임(12월 9일, GD-50 영현).
## 긴 "모름" 뒤 문장 셋과 절충 한 줄, 계획 답이 나온 뒤에 굴림이 줄의 아래 끝에 맞춰져 이름이 위로 잘렸음.
## 견본 긴 글은 UiAiPanel.test_more로 넣음(게임의 글은 그대로).

const LONG := {
	"unknown": [
		"철원 동송읍의 논과 닮았어요. 물을 댄 논이 넓고 둘레에 갈대밭이 있는 곳이에요.",
		"숲이 이렇게 많은 들녘은 기록에 거의 없어서 AI에게 낯설어요.",
		"판단의 출처: 모델이 배운 것이 아니라 문헌 규칙(겨울 철새 서식지 조사)이에요.",
	],
	"tradeoff": "이 변화는 쇠기러기와 큰기러기에게 불리해요. 논이 줄면 겨울에 먹을 낟알이 줄어요.",
}

var main: Node
var ui: GameUi
var _size0: Vector2i


func _boot(kind: String, size: Vector2i) -> void:
	_size0 = tree.root.size
	UiLayout.override_kind = kind
	GameUi.test_bars_folded = 0
	UiAiPanel.test_more = LONG
	UiLayout.use_override_insets = kind == UiLayout.PHONE
	UiLayout.override_insets = Rect2(162, 0, 162, 58) if kind == UiLayout.PHONE else Rect2()
	main = add_node((load("res://main.tscn") as PackedScene).instantiate())
	ui = main.get_node("UI")
	await frames(2)
	Game.new_game("", "")
	Game.state.tut = {"done": true, "step": 0}
	Game._set_input_kind(Game.INPUT_TOUCH if kind == UiLayout.PHONE else Game.INPUT_PC)
	Game.set_mode(Game.MODE_TEND)
	tree.root.size = size
	ui.state.ai_open = true
	ui.state.ai_pc_open = true
	ui.relayout()
	await frames(2)


func _done() -> void:
	UiAiPanel.test_more = {}
	GameUi.test_bars_folded = -1
	UiLayout.use_override_insets = false
	UiLayout.override_insets = Rect2()
	UiLayout.override_kind = ""
	tree.root.size = _size0
	Game.sim.paused = false
	ui.ai._plan = {"key": "", "busy": false, "res": null}
	main.queue_free()
	await frames(2)


func _wait_busy() -> void:
	for i in 300:
		await frames(1)
		if ui.ai.find_child("Busy", true, false) == null:
			break
	await frames(6)


func _paint(id: String, k: int) -> void:
	Game.state.money = 500
	var n := 0
	var keys: Array = Game.state.z.field.tiles.keys()
	keys.sort()
	for key in keys:
		if n >= k:
			break
		if Game.state.z.field.tiles[key] == "paddy":
			if Game.sim.apply("field", key, {"t": "tile", "id": id}).get("ok", false):
				n += 1


## 펼친 줄의 이름 줄과 올 가능성 줄이 굴림 칸 안에 보임
func _head_visible(tag: String, id: String) -> void:
	var row: Control = ui.ai.find_child("Row_" + id, true, false)
	ok(row != null, tag + ": 줄이 있음")
	if row == null:
		return
	var v: Control = row.get_child(0)
	var l1: Control = v.get_child(0)
	var l2: Control = v.get_child(1)
	var sr: Rect2 = ui.ai.scroll.get_global_rect().grow(1.0)
	ok(sr.encloses(l1.get_global_rect()), tag + ": 이름 줄이 보임 " + str(l1.get_global_rect()) + " / " + str(sr))
	# 둘째 줄(할 것 한 문장의 머리). 12월 11일부터 올 가능성 낱말은 근거 창에 있고, 둘째 칸은 귀띔과 계획을 담아 길 수 있어 머리만 봄
	var l2r := l2.get_global_rect()
	l2r.size.y = minf(l2r.size.y, float(ui.ai.m.btn))
	ok(sr.encloses(l2r), tag + ": 둘째 줄의 머리가 보임 " + str(l2r) + " / " + str(sr))
	var sheet: Rect2 = ui.ai.sheet.get_global_rect()
	ok(Rect2(Vector2.ZERO, ui.ai.sheet.get_viewport_rect().size).grow(1.0).encloses(sheet), tag + ": 창이 화면 안")
	if ui.tools.visible:
		ok(not sheet.intersects(ui.tools.get_global_rect()), tag + ": 창이 도구 칸과 겹치지 않음")


func test_굴림_자리_셈() -> bool:
	eq(UiAiPanel.row_scroll(0, 100, 50, 300), 0, "다 보이면 그대로")
	eq(UiAiPanel.row_scroll(0, 400, 50, 300), 150, "아래에 있으면 아래 끝을 맞춤")
	eq(UiAiPanel.row_scroll(200, 100, 50, 300), 100, "위에 있으면 위를 맞춤")
	eq(UiAiPanel.row_scroll(0, 100, 500, 300), 100, "칸보다 길면 위를 맞춤(아래 끝이 아님)")
	return true


func test_폰_긴_줄을_펼쳐도_이름이_보임() -> bool:
	await _boot(UiLayout.PHONE, Vector2i(1200, 540))
	# 아는 종 + 긴 절충 한 줄, 그리고 계획 답
	var ids: Array = GameUi.shown_species("field").map(func(s): return s.id)
	var planned := false
	for id in ids:
		ui.state.sel_sp = ""
		ui.ai._pick(id)
		await _wait_busy()
		_head_visible("절충 " + id, id)
		if not planned and UiAiPanel.plan_available("field", id):
			ui.ai._plan = {"key": ui.ai._plan_key("field", id, Game.rules.counts("field")), "busy": false, "res": {"ok": false, "reason": "no_valid"}}
			ui.refresh()
			await frames(6)
			planned = ui.ai.find_child("PlanAnswer", true, false) != null
			_head_visible("계획 답 " + id, id)
	ok(planned, "계획 답이 나온 판을 지남")
	# "모름" 종: 습지를 많이 칠해 기록에 없는 땅으로
	ui.ai._plan = {"key": "", "busy": false, "res": null}
	_paint("marsh", 12)
	ui.refresh()
	await frames(2)
	var unk := 0
	for id in ids:
		ui.state.sel_sp = ""
		ui.ai._pick(id)
		await _wait_busy()
		var u: Label = ui.ai.find_child("Say", true, false)
		if u != null and UiKit.plain(u.text).contains("본 적이 없어요"):
			unk += 1
			_head_visible("모름 " + id, id)
	ok(unk >= 1, "모름 종을 지남 " + str(unk))
	await _done()
	return true


func test_PC도_이름이_보임() -> bool:
	await _boot(UiLayout.PC, Vector2i(1920, 1080))
	_paint("marsh", 12)
	ui.refresh()
	await frames(2)
	for id in GameUi.shown_species("field").map(func(s): return s.id):
		ui.state.sel_sp = ""
		ui.ai._pick(id)
		await _wait_busy()
		_head_visible("PC " + id, id)
	await _done()
	return true


## "모름"의 글: 한 가지 땅에 치우친 판에서만 다른 땅을 섞어 보라고 함(마지막 점검)
func test_한_땅에_치우친_모름은_섞어_보라고_함() -> bool:
	await _boot(UiLayout.PHONE, Vector2i(1200, 540))
	const OLD := "이런 땅은 본 적이 없어요."
	const MIX := "이런 땅은 본 적이 없어요. 다른 땅도 섞어 보세요."
	var base: Dictionary = Game.rules.counts("field").duplicate()
	var r := {"unk": false, "usp": true}
	var rows := [
		["습지 24", {"marsh": 24, "paddy": 6, "grass": 6, "wood": 0}, MIX],
		["논 32", {"paddy": 32, "grass": 4, "wood": 0}, MIX],
		["습지 12(절반이 안 됨)", {"marsh": 12, "paddy": 9, "grass": 9, "wood": 6}, OLD],
		["습지 19와 갈대밭 12", {"marsh": 19, "reedbed": 12, "paddy": 5, "grass": 0, "wood": 0}, OLD],
		["습지 21과 비닐하우스 6", {"marsh": 21, "greenhouse": 6, "paddy": 9, "grass": 0, "wood": 0}, OLD],
	]
	for row: Array in rows:
		var n := base.duplicate()
		n.merge(row[1], true)
		ok(Game.rules.unknown_sp("stork", n) or str(row[0]).begins_with("논"), str(row[0]) + ": 황새가 모름인 판")
		eq(ui.ai._why_of(r, "stork", n), str(row[2]), str(row[0]))
	ok(UiAiPanel.one_land("stream", {}), "들녘 밖의 모름은 늘 한 땅이 열에 여섯을 넘은 것")
	# 화면에서: 습지만 칠한 판
	Game.state.money = 500
	for key in Game.state.z.field.tiles.keys():
		if Game.rules.counts("field").marsh < 22:
			Game.sim.apply("field", key, {"t": "tile", "id": "marsh"})
			Game.state.money = 500
	ui.refresh()
	await frames(2)
	ui.state.sel_sp = ""
	ui.ai._pick("stork")
	await _wait_busy()
	var say: Label = ui.ai.find_child("Say", true, false)
	ok(say != null and UiKit.plain(say.text) == MIX, "화면의 글: " + (UiKit.plain(say.text) if say != null else "없음"))
	if say != null:
		ok(say.get_line_count() <= 2, "두 줄 안")
		_head_visible("섞어 보라는 말", "stork")
	await _done()
	return true
