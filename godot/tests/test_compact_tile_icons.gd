extends TestCase
## 글 줄인 화면(GD-46 초안, GD-67에서 기본으로 켬): 끄면 1.0 그대로, 켜면 칸 칩에 아이콘 한 줄과 문장 하나(goodFor). 시험마다 끝에 기본값(켬)으로 되돌림

var game: Node
var main: Node
var ui: GameUi
var tend: Node


func _boot(on: bool) -> void:
	UiToolBar.compact = on
	game = tree.root.get_node("Game")
	main = add_node((load("res://main.tscn") as PackedScene).instantiate())
	ui = main.get_node("UI")
	tend = main.get_node("Modes/Tend")
	await frames(2)
	game.new_game()
	game.set_mode(Game.MODE_TEND)
	ui.state.tab = "tile"
	ui.refresh()
	await frames(2)


func _chip() -> Button:
	return ui.tools.find_child("Chip_paddy", true, false)


func test_꺼져_있으면_지금_그대로() -> bool:
	await _boot(false)
	var c := _chip()
	ok(c != null, "논 칩이 있음")
	ok(not c.has_meta("compact"), "아이콘 줄 표시가 없음")
	ok(c.find_child("Icons", true, false) == null, "아이콘 노드가 없음")
	ok(c.tooltip_text == TendText.tile_desc("field", "paddy"), "풀이는 지금 그대로")
	UiToolBar.compact = true
	return true


func test_켜면_아이콘_한_줄() -> bool:
	await _boot(true)
	var c := _chip()
	ok(c.has_meta("compact"), "아이콘 줄")
	var nb := UiTileIcons.neighbours("field", "paddy")
	eq(c.get_meta("up").size(), nb.up.size(), "좋아하는 이웃 수가 자료와 같음")
	ok("crane" in c.get_meta("up"), "두루미는 논을 좋아함")
	ok(c.find_child("TriUp", true, false) != null, "위 세모")
	ok(c.has_meta("price"), "드는 돈 숫자는 그대로")
	var t: Dictionary = game.content.zone("field").tile.paddy
	ok(c.tooltip_text.contains(str(t.goodFor).trim_suffix(".")), "올려놓으면 goodFor 문장")
	ok(not c.tooltip_text.contains("\n"), "문장은 하나")
	UiToolBar.compact = true
	return true


func test_말풍선이_뜨고_닫힘() -> bool:
	await _boot(true)
	var c := _chip()
	UiTileIcons.show_balloon(c, str(c.get_meta("line")), ui.m, ui.tools)
	ok(ui.tools.get_parent().get_node_or_null("Balloon") != null, "말풍선이 뜸")
	UiTileIcons.hide_balloon(ui.tools)
	ok(ui.tools.get_parent().get_node_or_null("Balloon") == null, "떼면 닫힘")
	UiToolBar.compact = true
	return true


## 칸 칩의 견본은 칸 기호(GD-68). 이름 글자와 칸 빛깔은 그대로, 기호가 없는 것은 육각형 견본
func test_칸_기호와_이웃_종류_기호() -> bool:
	await _boot(true)
	var c := _chip()
	var mk: UiTileIcons.Mark = null
	for n in c.get_children():
		if n is UiTileIcons.Mark:
			mk = n
	ok(mk != null, "논 칩에 칸 기호")
	if mk != null:
		eq(mk.tile, "paddy", "논 기호")
		eq(mk.color, ui.swatch("paddy"), "칸 빛깔은 그대로")
	ok(c.text.contains("논"), "이름 글자는 그대로")
	ok(not UiTileIcons.has_mark("no_such_tile"), "그림이 없는 칸은 육각형 견본")
	for k in UiTileIcons.KIND_ICON:
		ok(ResourceLoader.exists(UiKit.ICON_DIR + UiTileIcons.KIND_ICON[k] + ".svg"), k + " 기호 파일")
	UiToolBar.compact = true
	return true


## 숫자와 동전은 늘 붙어 있음: 아이콘 줄이 이름보다 넓은 칩(폰 바닷가의 "펄")은 남는 너비가 오른쪽 여백으로 감
func test_숫자와_동전이_붙어_있음() -> bool:
	UiLayout.override_kind = "phone"
	await _boot(true)
	ui.relayout()
	var r := Release.all_open()
	r.on = true
	game.release = r
	game.sim.release = r
	var wide := 0
	for zid in ["field", "stream", "forest", "coast"]:
		game.state.z[zid].open = true
		game.state.flags["opened_" + zid] = true
		game.sim.set_zone(zid)
		for tab in ["tile", "earn"]:
			ui.state.tab = tab
			ui.refresh()
			await frames(2)
			for c: Button in ui.tools.chips.get_children():
				if not c.has_meta("compact"):
					continue
				var spare := c.size.x - c.get_minimum_size().x
				ok(absf(spare) < 1.0, "%s %s: 글과 동전 사이에 남는 너비 없음 (%.1f)" % [zid, c.name, spare])
				var row: Control = c.get_node("Icons")
				ok(row.position.x + row.size.x <= c.size.x + 0.5, "%s %s: 아이콘 줄이 칩 안" % [zid, c.name])
				if c.get_theme_stylebox("normal").content_margin_right > c.get_theme_stylebox("normal").content_margin_left + 1.0:
					wide += 1
	ok(wide > 0, "아이콘 줄이 더 넓은 칩이 있음(폰의 펄)")
	UiLayout.override_kind = ""
	return true
