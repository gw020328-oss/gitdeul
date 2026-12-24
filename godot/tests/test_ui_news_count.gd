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


## 오늘 온 이웃의 줄: 적은 이웃에 눈 기호, 못 본 이웃은 귀띔, 날이 바뀌면 그날 온 이웃으로 새로(GD-46)
func test_오늘_온_이웃_줄() -> bool:
	await _boot()
	var came: Array = Game.state.today.came.get(ui.zone_id(), [])
	ok(came.size() > 0, "첫 아침에는 이웃이 옴")
	ui.state.news_open = true
	ui.refresh()
	await frames(2)
	eq(ui.news.came_box.get_children().filter(func(c): return str(c.name).begins_with("Came_")).size(), came.size(), "온 이웃마다 한 줄")
	var first := str(came[0])
	ok(ui.news.came_box.get_node("Came_" + first).find_child("NotYet", true, false) != null, "아직 안 본 이웃")
	ok(str((ui.news.came_box.get_node("Came_" + first).find_child("Hint", true, false) as Label).text) != "", "못 본 이웃의 귀띔")
	Game.sim.record(first)
	ui.refresh()
	await frames(2)
	ok(ui.news.came_box.get_node("Came_" + first).find_child("Seen", true, false) != null, "오늘 적은 이웃에 눈 기호")
	ok(UiNewsBox.seen_today(first), "오늘 적음")
	Game.sim.next_morning()
	ui.refresh()
	await frames(2)
	ok(not UiNewsBox.seen_today(first), "새 날에는 다시 안 본 것")
	var came2: Array = Game.state.today.came.get(ui.zone_id(), [])
	eq(ui.news.came_box.get_children().filter(func(c): return str(c.name).begins_with("Came_")).size(), came2.size(), "새 날의 줄은 그날 온 이웃만")
	ui.state.news_open = false
	await _done()
	return true


## 어제 적은 이웃을 오늘 지켜봐도 오늘 본 이웃으로 셈. 지켜본 그때 상자가 스스로 다시 그림(12월 14일 준형)
func test_지켜본_이웃도_오늘_본_이웃() -> bool:
	await _boot()
	var zid := ui.zone_id()
	var first := str((Game.state.today.came.get(zid, []) as Array)[0])
	Game.sim.record(first)
	Game.sim.next_morning()
	Game.state.today.came[zid] = [first]
	ui.state.news_open = true
	ui.refresh()
	await frames(2)
	ok(not UiNewsBox.seen_today(first), "어제 적은 것은 오늘 본 것이 아님")
	# 글 줄인 화면(GD-67 기본)은 눈 기호와 "0 / 1"이라 문장은 풀이(tooltip)에서 봄
	eq((ui.news.came_box.get_node("SeenCount") as Control).tooltip_text, "오늘 본 이웃 0 / 1", "지켜보기 전")
	ok(Game.sim.watched(first), "오늘 지켜봄")
	await frames(2)
	ok(UiNewsBox.seen_today(first), "지켜본 이웃은 오늘 본 것")
	eq((ui.news.came_box.get_node("SeenCount") as Control).tooltip_text, "오늘 본 이웃 1 / 1", "지켜본 그때 숫자가 오름")
	var row: Node = ui.news.came_box.get_node("Came_" + first)
	ok(row.find_child("Seen", true, false) != null, "눈 표시가 켜짐")
	eq((row.find_child("Hint", true, false) as Label).text, "오늘 지켜봤어요", "적지 않고 지켜본 것의 말")
	Game.sim.next_morning()
	await frames(2)
	ok(not UiNewsBox.seen_today(first), "날이 바뀌면 다시 안 본 것")
	ui.state.news_open = false
	await _done()
	return true


## 못 본 이웃의 귀띔: 어느 이웃이든 때를 말함. 밤에만 나오는 이웃도 " · 모래 근처"처럼 점으로 시작하지 않음(마지막 점검)
func test_귀띔에_때가_빠지지_않음() -> bool:
	await _boot()
	var n := 0
	for z: Dictionary in Game.content.zones:
		var Z: Dictionary = Game.state.z[z.id]
		var cell := str((Z.tiles as Dictionary).keys()[0]) if not (Z.tiles as Dictionary).is_empty() else ""
		for sp: Dictionary in z.species:
			n += 1
			var had = Z.here.get(sp.id)
			for at_cell: bool in [false, true]:
				Z.here.erase(sp.id)
				if at_cell:
					Z.here[sp.id] = {"cell": cell}
				var h := UiNewsBox.hint_of(str(sp.id), str(z.id))
				ok(h != "" and not h.begins_with(" ") and not h.begins_with("·"), "%s: %s" % [sp.name, h])
				var parts: Array = sp.dayPart
				if "night" in parts and not h.begins_with("하루 내내"):
					ok(h.contains("밤"), "%s: 밤을 말함 %s" % [sp.name, h])
				if h.begins_with("하루 내내"):
					ok("dawn" in parts and "day" in parts and "dusk" in parts, "%s: 아침부터 저녁까지 나올 때만 하루 내내" % sp.name)
			Z.here.erase(sp.id)
			if had != null:
				Z.here[sp.id] = had
	eq(n, 36, "서른여섯 종을 모두 봄")
	await _done()
	return true
