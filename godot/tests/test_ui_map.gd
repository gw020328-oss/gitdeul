extends TestCase
## 지도와 구역 넘어가기(G7). 이 판의 설정(Game.release)을 시험 안에서만 바꿔 봄(data/release.json은 건드리지 않음).
## 1 한 구역 설정: 지도 단추도, T 키도, 지도 창도 없음
## 2 네 구역 설정: 들녘만 열려도 지도(안 열린 구역은 잠긴 카드와 여는 길), 어려운 발길이 처음 깃들면 다음 구역이 열렸다는 창, 지도 보기, 넘기기,
##   가기를 누르면 덮고 땅을 다시 지은 뒤 그 구역의 위 띠 기호, 도구 칸의 칸, AI 패널의 이웃, 도감의 구역 갈래가 바뀜
## 3 폰 두 크기와 PC 두 크기에서 지도, 열림 창, 갈래 있는 도감이 화면 안이고 잘린 글이 없음

const CASES := [
	[UiLayout.PHONE, Vector2i(1200, 540), true],
	[UiLayout.PHONE, Vector2i(1280, 720), true],
	[UiLayout.PC, Vector2i(1920, 1080), false],
	[UiLayout.PC, Vector2i(1280, 720), false],
]
const PHONE_INSETS := Rect2(162, 0, 162, 58)
const NOT_YET := ["여름 숲", "가을 바닷가", "준비 중"]

var game: Node
var main: Node
var ui: GameUi
var _release0: Release
var _size0: Vector2i
var _toasts := PackedStringArray()


func _use_release(r: Release) -> void:
	game = tree.root.get_node("Game")
	if _release0 == null:
		_release0 = game.release
	game.release = r
	game.sim.release = r


func _restore() -> void:
	if _release0 != null:
		game.release = _release0
		game.sim.release = _release0
	UiLayout.override_kind = ""
	UiLayout.use_override_insets = false
	if _size0 != Vector2i.ZERO:
		tree.root.size = _size0
	game._set_input_kind(Game.INPUT_PC)
	game.set_mode(Game.MODE_TEND)
	game.sim.paused = false


func _four() -> Release:
	var r := Release.all_open()
	r.on = true
	r.zones = Release.ALL_ZONES.duplicate()
	r.unlock_next = true
	r.map = true
	return r


func _boot() -> void:
	game = tree.root.get_node("Game")
	_size0 = tree.root.size
	main = add_node((load("res://main.tscn") as PackedScene).instantiate())
	ui = main.get_node("UI")
	await frames(2)
	ui.intro.start_new("누리", "")
	ui.tutorial.finish(true)
	ui.relayout()
	await frames(2)


func _text_of(n: Node) -> String:
	var out := PackedStringArray()
	for c in n.find_children("*", "Control", true, false):
		var ctl := c as Control
		if not ctl.is_visible_in_tree():
			continue
		# 지도의 옆 카드는 창 가장자리에 걸쳐 보이는 것이 뜻한 모양(넘기면 가운데로 옴)
		if sh is UiMap and (sh as UiMap).pager != null and (sh as UiMap).pager.is_ancestor_of(ctl):
			var cur: Control = (sh as UiMap).pager.current_card()
			if cur != null and ctl != cur and not cur.is_ancestor_of(ctl):
				continue
		if ctl is Label:
			out.append(UiKit.plain((ctl as Label).text))
		elif ctl is Button:
			out.append((ctl as Button).text)
	return "\n".join(out)


## 어려운 발길 한 종을 깃들게 함(이름 짓기 창은 그 이름으로 닫음)
func _settle_one(zid: String) -> String:
	var sp: Dictionary = game.content.zone(zid).hard[0]
	game.sim.ensure_here(zid, sp.id)
	for i in 3:
		game.sim.record(sp.id)
		await frames(1)
		while ui.name_spot.visible:
			(ui.name_spot.find_child("Name", true, false) as Button).pressed.emit()
			await frames(2)
	return str(sp.id)


func _wait_going() -> void:
	for i in 900:
		await frames(1)
		if not ui.going():
			return
	fail("구역 넘어가기가 끝나지 않음")


func _on_toast(msg: String, _sub: String, _ms: int) -> void:
	_toasts.append(msg)


func test_한_구역이면_지도가_없음() -> bool:
	game = tree.root.get_node("Game")
	var one := Release.all_open()
	one.on = true
	one.zones = ["field"]
	one.unlock_next = false
	one.map = false
	_use_release(one)
	await _boot()
	ok(not game.has_map(), "이 판은 지도를 두지 않음")
	ok(not ui.screens.has("map"), "지도 창 이름이 안 올라옴")
	ok(ui.top.find_child("Screen_map", true, false) == null, "위 띠에 지도 단추 없음")
	# 다른 구역이 열린 저장이어도
	for zid in game.state.z:
		game.state.z[zid].open = true
	ui.relayout()
	await frames(2)
	ok(not ui.map_available(), "다른 구역이 열린 저장에서도 지도 없음")
	ui.open_map()
	var ev := InputEventAction.new()
	ev.action = "open_map"
	ev.pressed = true
	Input.parse_input_event(ev)
	await frames(3)
	ok(not ui.map.visible, "지도 창이 안 뜸(T 키 포함)")
	_restore()
	return true


func test_네_구역이면_열리고_넘어감() -> bool:
	_use_release(_four())
	await _boot()
	Bus.toast.connect(_on_toast)
	ok(game.has_map(), "이 판은 지도를 둠")
	ok(ui.screens.has("map"), "지도 창 이름이 올라옴")
	ok(ui.map_available(), "들녘만 열려도 지도 단추가 보임(안 열린 구역은 잠긴 카드, GD-46)")
	ui.open_map()
	await frames(3)
	ok(ui.map.visible, "들녘만 열린 판의 지도")
	var locked: Node = ui.map.find_child("Zone_stream", true, false)
	ok(locked != null and locked.find_child("Go", true, false) == null, "잠긴 냇가 카드에는 가기 단추가 없음")
	ok(_text_of(locked).contains("겨울 들녘의 어려운 발길 이웃 하나가 깃들면 열려요."), "잠긴 카드가 여는 길을 말함")
	ok(locked.find_child("Keys", true, false) != null and locked.find_child("Keys", true, false).get_child_count() >= 1, "잠긴 카드에 열쇠 이웃 줄")
	ok(_text_of(ui.map.find_child("Zone_field", true, false)).contains("봄 냇가를 여는 열쇠"), "들녘 카드가 다음 구역의 열쇠를 말함")
	ui.map.close()
	await frames(1)
	# 들녘의 어려운 발길이 처음 깃들면 봄 냇가가 열림
	var spid := await _settle_one("field")
	await frames(2)
	ok(Num.truthy(game.state.z.stream.open), "냇가가 열림")
	ok(not Num.truthy(game.state.z.forest.open), "숲은 아직")
	ok(ui.zone_open.visible, "열렸다는 창")
	eq(ui.zone_open.title_lbl.text, Text.josa(str(game.content.zone("stream").name), "이/가") + " 열렸어요", "열림 창의 제목(웹 판 글)")
	var zt := _text_of(ui.zone_open)
	ok(zt.contains(Text.josa(str(game.content.sp[spid].name), "이/가") + " 깃들었어요. 깃듦이 다음 구역을 여는 열쇠예요."), "열림 창의 글(웹 판)")
	ok(zt.contains("날은 모든 구역에서 같이 가요. 돈도 하나로 써요."), "열림 창의 작은 글(웹 판)")
	(ui.zone_open.find_child("SeeMap", true, false) as Button).pressed.emit()
	await frames(3)
	ok(ui.map.visible, "지도 보기를 누르면 지도")
	var mt := _text_of(ui.map)
	ok(not mt.contains("준비 중"), "지도에 준비 중이 없음")
	eq(ui.map.find_child("Cards", true, false).get_child_count(), 4, "카드는 이 판의 구역 넷(안 열린 둘은 잠김)")
	for zid in ["forest", "coast"]:
		ok(ui.map.find_child("Zone_" + zid, true, false).find_child("Go", true, false) == null, "잠긴 카드에는 가기 단추 없음: " + zid)
	eq(ui.map.current_zone(), "field", "지도를 열면 지금 구역의 카드부터")
	ui.map.pager.step(1)
	await frames(20)
	eq(ui.map.current_zone(), "stream", "앞으로 한 장 넘김")
	ok(ui.map.find_child("Zone_field", true, false).find_child("Go", true, false) == null, "지금 구역에는 가기 단추 없음")
	var go: Button = ui.map.find_child("Zone_stream", true, false).find_child("Go", true, false)
	ok(go != null, "냇가 카드에 가기 단추")
	ok(ui.map_available(), "열린 구역이 둘이면 지도 단추")
	go.pressed.emit()
	await frames(2)
	ok(ui.going(), "넘어가는 중(덮는 막)")
	ok(ui.cover.visible, "덮는 막이 보임")
	await _wait_going()
	await frames(2)
	eq(ui.zone_id(), "stream", "지금 구역이 냇가")
	var w = main.get_node_or_null("World")
	ok(w != null and str(w.zone_id) == "stream", "땅이 냇가로 다시 섬")
	ok(not ui.cover.visible, "막을 걷음")
	ok(not game.sim.paused, "시간이 다시 감")
	ok(_toasts.has(str(game.content.zone("stream").name) + "에 왔어요"), "왔어요 알림(웹 판 글)")
	# 구역마다 달라지는 화면
	ok(ui.top.zmark.texture == UiKit.tex("drop"), "위 띠의 구역 기호가 냇가")
	ui.state.tab = "tile"
	ui.refresh()
	await frames(1)
	var want := PackedStringArray()
	for t in game.content.zone("stream").paintTiles:
		if not Num.truthy(t.get("money")):
			want.append("Chip_" + str(t.id))
	var got := PackedStringArray()
	for c in ui.tools.chips.get_children():
		got.append(str(c.name))
	eq(got, want, "도구 칸의 칸이 냇가의 칸")
	for t in game.content.zone("stream").paintTiles:
		ok(ui.swatch(str(t.id)) != Color("bbbbbb"), "냇가 칸의 견본 빛깔이 회색이 아님: " + str(t.id))
	var field_names: Array = GameUi.shown_species("field").map(func(x): return str(x.name))
	ui.state.ai_pc_open = true
	ui.state.ai_open = true
	ui.refresh()
	await frames(2)
	var at := _text_of(ui.ai)
	var leak := field_names.filter(func(n): return at.contains(n))
	eq(leak.size(), 0, "AI 패널에 들녘 이웃이 없음 " + str(leak))
	ok(GameUi.shown_species("stream").any(func(x): return at.contains(str(x.name))), "AI 패널에 냇가 이웃")
	ui.dex.open_dex()
	await frames(2)
	var tabs: Node = ui.dex.find_child("ZoneTabs", true, false)
	ok(tabs != null and tabs.get_child_count() == 2, "도감의 구역 갈래는 열린 둘")
	ok(ui.dex.find_child("Sp_" + str(GameUi.shown_species("stream")[0].id), true, false) != null, "도감은 지금 구역(냇가)부터")
	(ui.dex.find_child("ZoneTab_field", true, false) as Button).pressed.emit()
	await frames(2)
	ok(ui.dex.find_child("Sp_" + str(GameUi.shown_species("field")[0].id), true, false) != null, "들녘 갈래를 누르면 들녘 이웃")
	for wd in NOT_YET:
		ok(not _text_of(ui.dex).contains(wd), "도감에 안 열린 구역이 없음: " + wd)
	ui.dex.close()
	# 결산의 다른 구역 줄은 열린 구역만 셈
	ui.open_settlement(true)
	await frames(2)
	ok(_text_of(ui.settlement).contains("다른 구역에서 높음"), "결산에 다른 구역 줄")
	ui.settlement.visible = false
	# 지도로 들녘에 돌아감
	ui.open_map()
	await frames(2)
	(ui.map.find_child("Zone_field", true, false).find_child("Go", true, false) as Button).pressed.emit()
	await frames(1)
	await _wait_going()
	eq(ui.zone_id(), "field", "들녘으로 돌아옴")
	ok(ui.top.zmark.texture == UiKit.tex("snow"), "위 띠의 구역 기호가 들녘")
	Bus.toast.disconnect(_on_toast)
	_restore()
	return true


func _safe() -> Rect2:
	var vp := tree.root.get_visible_rect().size
	var ins: Rect2 = PHONE_INSETS if UiLayout.use_override_insets else Rect2()
	return Rect2(ins.position.x, ins.position.y, vp.x - ins.position.x - ins.size.x, vp.y - ins.position.y - ins.size.y)


func _check_sheet(tag: String, sh: UiSheet) -> void:
	var safe := _safe()
	var r := sh.sheet.get_global_rect()
	ok(safe.grow(0.5).encloses(r), tag + ": 창이 화면 안 " + str(r) + " / " + str(safe))
	var clipped := ""
	var short_btn := ""
	var min_btn: int = UiLayout.MIN_BTN[UiLayout.metrics().kind]
	for c in sh.find_children("*", "Control", true, false):
		var ctl := c as Control
		if not ctl.is_visible_in_tree():
			continue
		# 지도의 옆 카드는 창 가장자리에 걸쳐 보이는 것이 뜻한 모양(넘기면 가운데로 옴)
		if sh is UiMap and (sh as UiMap).pager != null and (sh as UiMap).pager.is_ancestor_of(ctl):
			var cur: Control = (sh as UiMap).pager.current_card()
			if cur != null and ctl != cur and not cur.is_ancestor_of(ctl):
				continue
		if ctl is Label:
			var l := ctl as Label
			if l.autowrap_mode == TextServer.AUTOWRAP_OFF and l.text != "" and l.get_minimum_size().x > l.size.x + 1.0:
				clipped += " " + l.text
		if ctl is Button:
			if ctl.size.y < min_btn - 0.5:
				short_btn += " " + str(ctl.name)
			if not sh.scroll.get_global_rect().grow(0.5).encloses(ctl.get_global_rect()) and not sh.btn_row.is_ancestor_of(ctl) and str(ctl.name) != "Close":
				# 굴림 칸 밖으로 나간 단추는 굴려서 보이면 됨. 가로로 넘치는 것만 잘림으로 셈
				var gr := ctl.get_global_rect()
				if gr.position.x < r.position.x - 0.5 or gr.end.x > r.end.x + 0.5:
					clipped += " [단추 " + str(ctl.name) + "]"
	ok(clipped == "", tag + ": 잘린 글 없음." + clipped)
	ok(short_btn == "", tag + ": 누르는 것의 높이." + short_btn)
	for b in sh.btn_row.get_children():
		ok(r.grow(0.5).encloses((b as Control).get_global_rect()), tag + ": 아래 단추가 창 안 " + str(b.name))


func test_네_크기에서_지도와_열림_창() -> bool:
	_use_release(_four())
	await _boot()
	# 네 구역이 다 열린 판(지도 카드가 가장 많을 때)
	for zid in ["stream", "forest", "coast"]:
		game.state.z[zid].open = true
		game.state.flags["opened_" + zid] = true
	for cs in CASES:
		UiLayout.override_kind = cs[0]
		UiLayout.use_override_insets = cs[2]
		UiLayout.override_insets = PHONE_INSETS if cs[2] else Rect2()
		tree.root.size = cs[1]
		game._set_input_kind(Game.INPUT_TOUCH if cs[0] == UiLayout.PHONE else Game.INPUT_PC)
		ui.relayout()
		await frames(2)
		ui.relayout()
		await frames(2)
		var tag := "%s %dx%d" % [cs[0], cs[1].x, cs[1].y]
		# 위 띠: 지도 단추가 보이고 화면 안, 정보 종이와 겹치지 않음
		var mb: Button = ui.top.find_child("Screen_map", true, false)
		ok(mb != null and mb.is_visible_in_tree(), tag + ": 지도 단추 보임")
		ok(_safe().grow(0.5).encloses(ui.top.right.get_global_rect()), tag + ": 위 띠 오른쪽 단추들이 화면 안")
		ok(not ui.top.info.get_global_rect().grow(-0.5).intersects(ui.top.right.get_global_rect().grow(-0.5)), tag + ": 위 띠의 종이와 단추가 안 겹침")
		ui.open_map()
		await frames(3)
		ok(ui.map.visible, tag + ": 지도")
		eq(ui.map.find_child("Cards", true, false).get_child_count(), 4, tag + ": 카드 넷")
		var art: Control = ui.map.find_child("Zone_field", true, false).find_child("Art", true, false)
		ok(art.size.x > 100 and art.size.y > 50, tag + ": 구역 그림의 크기 " + str(art.size))
		var cur: Control = ui.map.pager.current_card()
		ok(ui.map.sheet.get_global_rect().grow(0.5).encloses(cur.get_global_rect()), tag + ": 지금 카드가 창 안")
		_check_sheet(tag + " 지도", ui.map)
		ui.map.close()
		ui.zone_open.show_open("stream", str(game.content.zone("field").hard[0].id))
		await frames(3)
		_check_sheet(tag + " 열림 창", ui.zone_open)
		ok(ui.zone_open.sheet.get_global_rect().size.y < tree.root.get_visible_rect().size.y * 0.9, tag + ": 열림 창은 내용만큼")
		ui.zone_open.close()
		ui.dex.open_dex()
		await frames(3)
		_check_sheet(tag + " 도감", ui.dex)
		ui.dex.close()
		await frames(1)
	_restore()
	return true
