extends TestCase
## 가꾸는 화면의 도구 칸에서 값이 바로 보임(12월 9일). 전에는 풍선 도움말에만 있어 폰에서는 안 보였음.
## 칩마다 숫자와 동전 기호, 땅 넓히기도. 값은 Game.sim의 tile_cost, item_cost, expand_cost 그대로.
## 칠한 뒤에는 되돌리기 옆에 이번 붓에 쓴 돈. 폰 1200x540, PC 1920x1080에서 띠가 화면 안이고 칩이 굴림에 가리지 않음.

var main: Node
var ui: GameUi
var _size0: Vector2i


func _boot(kind: String, size: Vector2i) -> void:
	_size0 = tree.root.size
	UiLayout.override_kind = kind
	GameUi.test_bars_folded = 0
	UiLayout.use_override_insets = kind == UiLayout.PHONE
	UiLayout.override_insets = Rect2(162, 0, 162, 58) if kind == UiLayout.PHONE else Rect2()
	main = add_node((load("res://main.tscn") as PackedScene).instantiate())
	ui = main.get_node("UI")
	await frames(2)
	Game.new_game("", "")
	Game.state.tut = {"done": true, "step": 0}
	Game.set_mode(Game.MODE_TEND)
	tree.root.size = size
	ui.state.ai_open = false
	ui.relayout()
	await frames(2)


func _done() -> void:
	GameUi.test_bars_folded = -1
	UiLayout.use_override_insets = false
	UiLayout.override_insets = Rect2()
	UiLayout.override_kind = ""
	tree.root.size = _size0
	Game.sim.paused = false
	main.queue_free()
	await frames(2)


func _want(tab: String, id: String) -> Variant:
	var zid := ui.zone_id()
	if id == "expand":
		return Game.sim.expand_cost(zid)
	if tab == "care":
		return Game.sim.item_cost(zid, id)
	return Game.sim.tile_cost(zid, id)


func _check(tag: String) -> void:
	var vp: Vector2 = ui.tools.get_viewport_rect().size
	var safe := Rect2(Vector2.ZERO, vp)
	for tab in ["tile", "care", "earn"]:
		ui.state.tab = tab
		ui.refresh()
		await frames(2)
		var bar: Rect2 = ui.tools.get_global_rect()
		ok(safe.grow(1.0).encloses(bar), tag + " " + tab + ": 띠가 화면 안 " + str(bar))
		var priced := 0
		for c in ui.tools.chips.get_children():
			var b := c as Button
			if b == null or not b.has_meta("price"):
				continue
			var id := str(b.name).trim_prefix("Chip_")
			var want = _want(tab, id)
			eq(Num.js_str(b.get_meta("price")), Num.js_str(want), tag + " " + id + ": 값은 sim의 값")
			ok(UiKit.plain(b.text).contains(Num.js_str(want)), tag + " " + id + ": 칩 글에 값 (" + b.text.strip_edges() + ")")
			ok(b.icon != null, tag + " " + id + ": 동전 기호")
			ok(b.is_visible_in_tree(), tag + " " + id + ": 보임")
			# 굴림 칸에 가리지 않고 화면 안
			ok(ui.tools.scroll.get_global_rect().grow(1.0).encloses(b.get_global_rect()), tag + " " + id + ": 칩이 굴림 칸 안에 다 보임")
			priced += 1
		ok(priced >= 1, tag + " " + tab + ": 값이 붙은 칩 " + str(priced))
		if tab == "earn":
			var ex: Button = ui.tools.chips.find_child("Chip_expand", false, false)
			ok(ex != null and (ex.has_meta("price") or ex.disabled), tag + ": 땅 넓히기에 값")


func _stroke(tag: String) -> void:
	ui.state.tab = "tile"
	var t = ui.tend_node()
	t.set_tool_dict({"t": "tile", "id": "marsh"})
	Game.state.money = 60
	var before := float(Game.state.money)
	t._begin_stroke()
	var k := 0
	var keys: Array = Game.state.z.field.tiles.keys()
	keys.sort()
	for key in keys:
		if k >= 3:
			break
		if Game.state.z.field.tiles[key] == "paddy" and t.use_cell(key).get("ok", false):
			k += 1
	t._end_stroke()
	ui.refresh()
	await frames(2)
	var spent := before - float(Game.state.money)
	ok(spent > 0.0, tag + ": 칠하면 돈이 듦")
	eq(float(ui.tools.spent()), spent, tag + ": 이번 붓에 쓴 돈")
	var info := UiKit.plain(ui.tools.info.text)
	ok(ui.tools.info.visible and info.contains("이번에 " + Num.js_str(spent) + " 씀"), tag + ": 되돌리기 옆에 보임 (" + info + ")")
	ok(Rect2(Vector2.ZERO, ui.tools.get_viewport_rect().size).grow(1.0).encloses(ui.tools.get_global_rect()), tag + ": 칠한 뒤에도 띠가 화면 안")
	for c in ui.tools.chips.get_children():
		if c is Button and (c as Button).has_meta("price"):
			ok(ui.tools.scroll.get_global_rect().grow(1.0).encloses((c as Button).get_global_rect()), tag + " " + str(c.name) + ": 칠한 뒤에도 칩이 다 보임")
	t.undo_last()
	ui.refresh()
	await frames(2)
	eq(float(Game.state.money), before, tag + ": 되돌리면 돈도 돌아옴")


func test_폰_값이_보임() -> bool:
	await _boot(UiLayout.PHONE, Vector2i(1200, 540))
	await _check("폰")
	await _stroke("폰")
	await _done()
	return true


func test_PC_값이_보임() -> bool:
	await _boot(UiLayout.PC, Vector2i(1920, 1080))
	await _check("PC")
	await _stroke("PC")
	await _done()
	return true
