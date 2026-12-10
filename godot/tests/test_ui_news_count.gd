extends TestCase
## 폰 소식 단추의 숫자(GD-46, 3차 회의 민영 "알림창 숫자가 이전 날 꺼 계속 쌓임 ... 읽었으면 지워져야함").
## 숫자는 오늘 이 구역에 온 이웃 수이고 날마다 새로 셈. 소식을 펼쳐 보면 그날은 지우고, 다음 날 새로 온 수로 다시 보임.

var main: Node
var ui: GameUi


func _boot() -> void:
	UiLayout.override_kind = UiLayout.PHONE
	main = add_node((load("res://main.tscn") as PackedScene).instantiate())
	ui = main.get_node("UI")
	await frames(2)
	ui.intro.start_new("누리", "")
	ui.tutorial.finish(true)
	Game._set_input_kind(Game.INPUT_TOUCH)
	ui.state.news_open = false
	ui.relayout()
	await frames(2)


func _done() -> void:
	UiLayout.override_kind = ""
	ui.state.news_open = false
	main.queue_free()
	await frames(2)


func _came() -> int:
	return (Game.state.today.came.get(ui.zone_id(), []) as Array).size()


func test_숫자는_그날_온_수이고_펼쳐_보면_지움() -> bool:
	await _boot()
	ok(_came() > 0, "첫 아침에는 이웃이 옴")
	eq(ui.news.head_btn.text, Num.js_str(_came()), "펼치기 전에는 오늘 온 수")
	ui.news._toggle()
	await frames(2)
	ui.news._toggle()
	await frames(2)
	eq(ui.news.head_btn.text, "", "펼쳐 본 뒤 접으면 숫자를 지움")
	ui.relayout()
	await frames(2)
	eq(ui.news.head_btn.text, "", "다시 지어도 지운 채")
	# 며칠을 넘겨도 숫자는 그날 온 수(앞날 것이 쌓이지 않음)
	for d in 3:
		Game.sim.next_morning()
		ui.relayout()
		await frames(2)
		var want := Num.js_str(_came()) if _came() > 0 else ""
		eq(ui.news.head_btn.text, want, str(Game.state.day) + "일째: 새 아침에는 그날 온 수로 다시 보임")
	await _done()
	return true
