extends TestCase
## 폰의 아침 띠가 다 읽힘(12월 8일 폰 시험: "2일째 아침 · 두루미, 황..."에서 잘렸음).
## 위 띠 줄의 빈자리에 작은 글 두 줄. 위 띠의 단추가 늘고 팀 열쇠 꼬리표가 붙어도 잘리지 않고, 위 띠의 종이와 단추에 겹치지 않음.

var main: Node
var ui: GameUi
var _size0: Vector2i
var _team0: bool


func _boot(team: bool) -> void:
	_size0 = tree.root.size
	UiLayout.override_kind = UiLayout.PHONE
	UiLayout.use_override_insets = true
	UiLayout.override_insets = Rect2(162, 0, 162, 58)
	main = add_node((load("res://main.tscn") as PackedScene).instantiate())
	ui = main.get_node("UI")
	await frames(2)
	Game.new_game("", "")
	Game.state.tut = {"done": true, "step": 0}
	_team0 = Game.release.team_tools
	Game.release.team_tools = true
	Game.test_team_key = 1 if team else 0
	# 구역 둘을 열어 지도 단추까지 보이게(단추가 가장 많은 위 띠)
	Game.state.z.stream.open = true
	Game.set_mode(Game.MODE_TEND)
	tree.root.size = Vector2i(1200, 540)
	ui.relayout()
	await frames(3)


func _done() -> void:
	Game.test_team_key = -1
	Game.release.team_tools = _team0
	UiLayout.use_override_insets = false
	UiLayout.override_insets = Rect2()
	UiLayout.override_kind = ""
	tree.root.size = _size0
	Game.sim.paused = false
	main.queue_free()
	await frames(2)


func _check(tag: String, text: String) -> void:
	ui.toasts.push(text, "", 60000, "morning")
	await frames(4)
	var cards: Array = ui.toasts.get_children().filter(func(c): return not c.is_queued_for_deletion())
	var card: Control = cards[-1]
	var head: Label = card.find_child("Msg", true, false)
	ok(head != null, tag + ": 머리글")
	if head == null:
		return
	var lines := head.get_line_count()
	ok(lines <= 2, tag + ": 두 줄 안 (" + str(lines) + "줄)")
	eq(head.get_visible_line_count(), lines, tag + ": 줄이 모두 보임")
	ok(not head.clip_text, tag + ": 잘라 내지 않음")
	var r := card.get_global_rect()
	var info: Rect2 = ui.top.info.get_global_rect()
	var right: Rect2 = ui.top.right.get_global_rect()
	ok(not r.intersects(info) and not r.intersects(right), tag + ": 위 띠의 종이, 단추와 겹치지 않음 " + str(r) + " " + str(info) + " " + str(right))
	var row_end := info.end.y + float(ui.toasts.m.gap) * 0.5
	ok(r.end.y <= row_end, tag + ": 위 띠 줄 안에서 끝남 " + str(r.end.y) + " <= " + str(row_end))


func test_폰_아침_띠가_다_읽힘() -> bool:
	for team in [false, true]:
		await _boot(team)
		var tag := "팀 열쇠 " + ("켬" if team else "끔")
		ok(ui.top.screen_btns.has("map") and (ui.top.screen_btns.map as Button).visible, tag + ": 지도 단추까지 있는 위 띠")
		ok((ui.top.team_tag != null and ui.top.team_tag.visible) == team, tag + ": 꼬리표")
		var came := ["crane", "stork", "wfgoose"]
		await _check(tag + " 셋", "2일째 아침 · " + ui.morning_head(came))
		await _check(tag + " 둘", "2일째 아침 · " + ui.morning_head(["crane", "stork"]))
		await _done()
	return true
