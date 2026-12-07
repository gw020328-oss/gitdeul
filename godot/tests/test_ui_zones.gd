extends TestCase
## 네 구역을 실제로 옮겨 다닐 때 화면이 그 구역 것으로 바뀌는지(출시 전 확인).
## 이 판의 설정은 시험 안에서만 "모두 열림"(Release.all_open())으로 바꿈. data/release.json은 건드리지 않음.
## 구역은 지도 창의 가기 단추로만 옮김(ui.go_zone, 덮는 막, World.build). 구역마다 다음을 봄:
##   위 띠의 구역 이름과 철과 기호, AI 판단 표의 이웃, 칸 고르기의 땅 종류, 도감, 오늘의 소식, 길잡이 한 줄

const ORDER := ["stream", "forest", "coast", "field"]

var game: Node
var main: Node
var ui: GameUi
var _release0: Release


func _text_of(n: Node) -> String:
	var out := PackedStringArray()
	for c in n.find_children("*", "Control", true, false):
		var ctl := c as Control
		if not ctl.is_visible_in_tree():
			continue
		if ctl is Label:
			out.append(UiKit.plain((ctl as Label).text))
		elif ctl is Button:
			out.append((ctl as Button).text)
		elif ctl is RichTextLabel:
			out.append((ctl as RichTextLabel).get_parsed_text())
	return "\n".join(out)


func _names(zid: String) -> Array:
	return GameUi.shown_species(zid).map(func(x): return str(x.name))


## 다른 구역 이웃의 이름 가운데 글에 나온 것(이 구역 이름에 들어 있는 이름은 뺌)
func _leaks(text: String, zid: String) -> Array:
	var mine: Array = _names(zid)
	var out := []
	for o in GameUi.shown_zone_ids():
		if o == zid:
			continue
		for nm in _names(o):
			if text.contains(nm) and not mine.any(func(x): return str(x).contains(nm)):
				out.append(nm)
	return out


func _wait_going() -> void:
	for i in 900:
		await frames(1)
		if not ui.going():
			return
	fail("구역 넘어가기가 끝나지 않음")


func _go_by_map(zid: String) -> void:
	ui.open_map()
	await frames(2)
	ok(ui.map.visible, zid + ": 지도가 뜸")
	var card: Node = ui.map.find_child("Zone_" + zid, true, false)
	var go: Button = card.find_child("Go", true, false) if card != null else null
	ok(go != null, zid + ": 지도 카드에 가기 단추")
	if go == null:
		return
	go.pressed.emit()
	await frames(1)
	await _wait_going()
	await frames(2)


func test_네_구역을_옮기면_화면이_그_구역_것() -> bool:
	game = tree.root.get_node("Game")
	_release0 = game.release
	var r := Release.all_open()
	game.release = r
	game.sim.release = r
	main = add_node((load("res://main.tscn") as PackedScene).instantiate())
	ui = main.get_node("UI")
	await frames(2)
	ui.intro.start_new("누리", "")
	ui.tutorial.finish(true)
	for zid in Release.ALL_ZONES:
		game.state.z[zid].open = true
		game.state.flags["opened_" + zid] = true
	ui.relayout()
	await frames(2)
	ok(game.has_map() and ui.map_available(), "모두 열림 판에서 지도가 있음")
	eq(GameUi.open_zone_ids().size(), 4, "열린 구역 넷")
	for zid in ORDER:
		await _go_by_map(zid)
		var z: Dictionary = game.content.zone(zid)
		eq(ui.zone_id(), zid, zid + ": 게임 상태의 구역")
		var w = main.get_node_or_null("World")
		ok(w != null and str(w.zone_id) == zid, zid + ": 땅이 그 구역")
		# 위 띠: 구역 이름, 철, 기호
		ok(ui.top.ttl.text.begins_with(str(z.name)), zid + ": 위 띠의 구역 이름 " + ui.top.ttl.text)
		ok(ui.top.day.tooltip_text.contains(str(z.season)), zid + ": 위 띠의 철 " + ui.top.day.tooltip_text)
		ok(ui.top.zmark.texture == UiKit.tex(UiKit.ZONE_ICON[zid]), zid + ": 위 띠의 구역 기호")
		eq(ui.top.zmark.tooltip_text, str(z.name), zid + ": 구역 기호의 풀이")
		# AI 판단 표
		ui.state.ai_pc_open = true
		ui.state.ai_open = true
		ui.refresh()
		await frames(2)
		var at := _text_of(ui.ai)
		var lk := _leaks(at, zid)
		eq(lk.size(), 0, zid + ": AI 판단 표에 다른 구역 이웃 없음 " + str(lk))
		var miss: Array = _names(zid).filter(func(n): return not at.contains(n))
		eq(miss.size(), 0, zid + ": AI 판단 표에 이 구역 이웃이 모두 " + str(miss))
		# 칸 고르기
		ui.state.tab = "tile"
		ui.refresh()
		await frames(1)
		var want := PackedStringArray()
		for t in z.paintTiles:
			if not Num.truthy(t.get("money")):
				want.append("Chip_" + str(t.id))
		var got := PackedStringArray()
		for c in ui.tools.chips.get_children():
			got.append(str(c.name))
		eq(got, want, zid + ": 칸 고르기가 그 구역의 땅 종류")
		var tt := _text_of(ui.tools)
		for t in z.paintTiles:
			if not Num.truthy(t.get("money")):
				ok(tt.contains(str(t.name)), zid + ": 칸 이름 " + str(t.name))
		# 도감(지금 구역부터)
		ui.dex.open_dex()
		await frames(2)
		var dmiss: Array = GameUi.shown_species(zid).filter(func(sp): return ui.dex.find_child("Sp_" + str(sp.id), true, false) == null).map(func(sp): return sp.id)
		eq(dmiss.size(), 0, zid + ": 도감에 이 구역 이웃 " + str(dmiss))
		var other := []
		for o in GameUi.shown_zone_ids():
			if o != zid:
				for sp in GameUi.shown_species(o):
					if ui.dex.find_child("Sp_" + str(sp.id), true, false) != null:
						other.append(sp.id)
		eq(other.size(), 0, zid + ": 도감 첫 갈래에 다른 구역 이웃 없음 " + str(other))
		ui.dex.close()
		await frames(1)
		# 오늘의 소식: 그 구역에서 다시 만든 소식
		var news: Array = game.state.today.get("news", [])
		var fresh: Array = game.sim.make_news()
		eq(news.map(func(x): return str(x.text)), fresh.map(func(x): return str(x.text)), zid + ": 오늘의 소식이 그 구역 것")
		ui.state.news_idx = 0
		ui.refresh()
		await frames(1)
		if news.size() > 0:
			eq(ui.news.line.text, str(news[0].text), zid + ": 소식 칸의 글")
		var nt := ""
		for x in news:
			nt += str(x.text) + "\n"
		nt += ui.news.who.text
		var nl := _leaks(nt, zid)
		eq(nl.size(), 0, zid + ": 소식에 다른 구역 이웃 없음 " + str(nl))
		# 길잡이 한 줄: 물꼬는 들녘에서만, 머묾/깃듦 알림은 지금 구역 이웃으로 셈
		ui.tutorial.care_tab = true
		var wg: Array = ui.tutorial._tip_list().filter(func(tp): return tp[0] == "watergate")
		eq(bool((wg[0][1] as Callable).call(game.state, game.state.z[zid])), zid == "field", zid + ": 물꼬 길잡이는 들녘에서만")
		ui.tutorial.care_tab = false
	game.release = _release0
	game.sim.release = _release0
	game.sim.paused = false
	return true


func _morning_toasts() -> Array:
	return ui.toasts.get_children().filter(func(c): return not c.is_queued_for_deletion() and not c.get_meta("dying", false) and str(c.get_meta("kind", "")) == "morning")


## 실제 놀이: 아침 띠(위 가운데 알림)와 왼쪽 오늘의 소식은 같은 자료(오늘 그 구역에 온 이웃)를 읽음.
## 다른 구역으로 옮기면 앞 구역의 아침 띠는 걷음(옮긴 구역의 소식과 서로 다른 말을 하지 않게)
func test_아침_띠와_소식이_같은_말() -> bool:
	game = tree.root.get_node("Game")
	_release0 = game.release
	var r := Release.all_open()
	game.release = r
	game.sim.release = r
	main = add_node((load("res://main.tscn") as PackedScene).instantiate())
	ui = main.get_node("UI")
	await frames(2)
	ui.intro.start_new("누리", "")
	ui.tutorial.finish(true)
	for zid in Release.ALL_ZONES:
		game.state.z[zid].open = true
		game.state.flags["opened_" + zid] = true
	ui.relayout()
	await frames(2)
	for zid in ORDER:
		await _go_by_map(zid)
		eq(_morning_toasts().size(), 0, zid + ": 옮기면 앞 구역의 아침 띠가 없음")
		# 그 구역에서 잠들어 아침을 맞음
		ui.sleep_to_morning()
		for i in 120:
			await frames(1)
			if ui.fade.color.a <= 0.01 and _morning_toasts().size() > 0:
				break
		var mt: Array = _morning_toasts()
		ok(mt.size() == 1, zid + ": 아침 띠 하나")
		if mt.size() == 0:
			continue
		var head := str(mt[-1].get_meta("msg"))
		ui.state.news_open = true
		ui.refresh()
		await frames(1)
		var who: String = ui.news.who.text
		var came: Array = game.state.today.get("came", {}).get(zid, [])
		if came.is_empty():
			ok(head.ends_with("아무도 오지 않았어요"), zid + ": 아무도 안 왔으면 띠도 그 말 " + head)
			eq(who, "아무도 오지 않았어요", zid + ": 소식도 그 말")
		else:
			ok(not head.ends_with("아무도 오지 않았어요"), zid + ": 이웃이 왔으면 띠도 왔다고 " + head)
			ok(who.ends_with("왔어요") and not who.begins_with("아무도"), zid + ": 소식도 왔다고 " + who)
			for id in came:
				ok(who.contains(str(game.content.sp[id].name)) or who.contains(" 외 "), zid + ": 소식에 온 이웃 " + str(id))
		var lk := _leaks(head + "\n" + who, zid)
		eq(lk.size(), 0, zid + ": 띠와 소식에 다른 구역 이웃 없음 " + str(lk))
	game.release = _release0
	game.sim.release = _release0
	game.sim.paused = false
	return true


## 찍기 차림(ui_shots, G8의 zone_view가 부름)의 아침 띠도 실제 놀이와 같은 머리글: 오늘 그 구역에 온 이웃으로 지어 소식과 같은 말
func test_찍기_차림의_아침_띠도_소식과_같은_말() -> bool:
	game = tree.root.get_node("Game")
	_release0 = game.release
	main = add_node((load("res://main.tscn") as PackedScene).instantiate())
	ui = main.get_node("UI")
	await frames(2)
	var speed0 = game.sim.speed
	var setup = (load("res://ui/dev/ui_shots.gd") as GDScript).new()
	for zid in ORDER:
		await setup.call("shot_setup", main, {"zone": zid, "args": {"layout": "pc", "input": "pc", "zones": ["stream", "forest", "coast"], "here": zid, "open": ["news"]}})
		await frames(1)
		eq(ui.zone_id(), zid, zid + ": 찍기 차림이 그 구역에 감")
		var mt: Array = _morning_toasts()
		ok(mt.size() >= 1, zid + ": 아침 띠가 뜸")
		if mt.is_empty():
			continue
		var head := str(mt[-1].get_meta("msg"))
		ui.refresh()
		await frames(1)
		var who: String = ui.news.who.text
		var came: Array = game.state.today.get("came", {}).get(zid, [])
		ok(head.begins_with(Num.js_str(game.state.day) + "일째 아침 · "), zid + ": 띠의 날 " + head)
		if came.is_empty():
			ok(head.ends_with("아무도 오지 않았어요") and who == "아무도 오지 않았어요", zid + ": 띠와 소식이 모두 아무도 " + head + " / " + who)
		else:
			ok(not head.ends_with("아무도 오지 않았어요") and not who.begins_with("아무도"), zid + ": 띠와 소식이 모두 왔다고 " + head + " / " + who)
			for id in came.slice(0, 3):
				var nm := str(game.content.sp[id].name)
				ok(head.contains(nm) and who.contains(nm), zid + ": 띠와 소식에 같은 이웃 " + nm)
		var lk := _leaks(head + "\n" + who, zid)
		eq(lk.size(), 0, zid + ": 다른 구역 이웃 없음 " + str(lk))
	UiLayout.override_kind = ""
	UiLayout.use_override_insets = false
	game.sim.speed = speed0
	game.release = _release0
	game.sim.release = _release0
	game.sim.paused = false
	return true
