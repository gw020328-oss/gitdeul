extends TestCase
## 예보 창의 "내 땅" 표시, 까닭 창의 줄(ui/ai_panel/land_mark.gd, GD-46). 표시가 붙어도 막대와 줄의 폭이 그대로인가

var main: Node
var ui: GameUi
var _size0: Vector2i


func _boot(kind: String, size: Vector2i, zid: String = "field") -> void:
	_size0 = tree.root.size
	UiLayout.override_kind = kind
	GameUi.test_bars_folded = 0
	UiLayout.use_override_insets = kind == UiLayout.PHONE
	UiLayout.override_insets = Rect2(162, 0, 162, 58) if kind == UiLayout.PHONE else Rect2()
	LandLearn.test_on = 1
	main = add_node((load("res://main.tscn") as PackedScene).instantiate())
	ui = main.get_node("UI")
	await frames(2)
	Game.new_game("", "")
	Game.state.tut = {"done": true, "step": 0}
	Game.state.z[zid].open = true
	if zid != "field":
		Game.sim.set_zone(zid)
	Game.set_mode(Game.MODE_TEND)
	tree.root.size = size
	ui.state.ai_open = true
	ui.state.ai_pc_open = true
	ui.relayout()
	await frames(4)


func _done() -> void:
	LandLearn.test_on = -1
	GameUi.test_bars_folded = -1
	UiLayout.use_override_insets = false
	UiLayout.override_insets = Rect2()
	UiLayout.override_kind = ""
	tree.root.size = _size0
	main.queue_free()
	await frames(2)


func _find(n: String) -> Node:
	return ui.ai.find_child(n, true, false)


func test_표시와_줄() -> bool:
	for c in [[UiLayout.PHONE, Vector2i(1200, 540)], [UiLayout.PHONE, Vector2i(1280, 720)], [UiLayout.PC, Vector2i(1920, 1080)]]:
		await _boot(c[0], c[1])
		var at := str(c[1])
		ok(_find("LandMark") == null, at + ": 살펴본 날이 없으면 표시가 없음")
		var levels := {}
		for sp in GameUi.shown_species("field"):
			levels[sp.id] = _find("Row_" + sp.id).find_child("Meter", true, false).get("lv")
		var w0 := ui.ai.sheet.size.x
		# 모든 이웃에게 표시가 뜬, 가장 좁은 때
		for sp in GameUi.shown_species("field"):
			Game.state.comfort[sp.id] = 40
			Game.state.met[sp.id] = true
			Game.state.land.ev[sp.id] = {"n": [9, 9, 9], "k": [9, 9, 9]}
		ui.refresh()
		await frames(4)
		eq(ui.ai.sheet.size.x, w0, at + ": 창의 너비가 그대로")
		for sp in GameUi.shown_species("field"):
			var row: Control = _find("Row_" + sp.id)
			var mark: Label = row.find_child("LandMark", true, false)
			var meter: Control = row.find_child("Meter", true, false)
			ok(mark != null and mark.text == "이 땅엔 자주", at + " " + sp.id + ": 표시")
			ok(meter.get_global_rect().end.x <= row.get_global_rect().end.x + 0.5, at + " " + sp.id + ": 막대가 줄 안에 있음")
			ok(mark.get_global_rect().end.x <= meter.get_global_rect().position.x + 0.5, at + " " + sp.id + ": 막대와 겹치지 않음")
			eq(meter.get("lv"), levels[sp.id], at + " " + sp.id + ": 막대는 그대로")
		await _done()
	return true


func test_긴_이름의_구역() -> bool:
	for zid in ["stream", "forest", "coast"]:
		await _boot(UiLayout.PHONE, Vector2i(1200, 540), zid)
		var w0 := ui.ai.sheet.size.x
		for sp in GameUi.shown_species(zid):
			Game.state.comfort[sp.id] = 40
			Game.state.met[sp.id] = true
			if LandLearn.has_bias(sp):
				Game.state.land.ev[sp.id] = {"n": [9, 9, 9], "k": [9, 9, 9]}
		ui.refresh()
		await frames(4)
		eq(ui.ai.sheet.size.x, w0, zid + ": 창의 너비가 그대로")
		for sp in GameUi.shown_species(zid):
			var row: Control = _find("Row_" + sp.id)
			var meter: Control = row.find_child("Meter", true, false)
			var mark: Label = row.find_child("LandMark", true, false)
			eq(mark != null, LandLearn.has_bias(sp) and not bool(meter.get("silent")), sp.id + ": 풀과 모름에는 표시가 없음")
			if mark != null:
				# 더 긴 글로 바꿔도 줄이 넓어지지 않아야 함
				mark.text = LandLearn.mark_text(-1)
				await frames(2)
				eq(ui.ai.sheet.size.x, w0, sp.id + ": 드물게여도 창의 너비가 그대로")
				ok(mark.get_global_rect().end.x <= meter.get_global_rect().position.x + 0.5, sp.id + ": 막대와 겹치지 않음")
			ok(meter.get_global_rect().end.x <= row.get_global_rect().end.x + 0.5, sp.id + ": 막대가 줄 안에 있음")
		await _done()
	return true


func test_까닭_창() -> bool:
	await _boot(UiLayout.PHONE, Vector2i(1200, 540))
	Game.state.land.ev["stork"] = {"n": [0, 9, 0], "k": [0, 8, 0]}
	ui.ai.open_basis("stork")
	await frames(2)
	var b: Node = ui.ai.basis
	eq(UiKit.plain(b.find_child("LandWhy", true, false).text), "내가 살펴본 9일 가운데 8일 왔어요. 이 땅에는 예보보다 자주 오는 편이에요.", "그 이웃의 한 줄")
	eq(UiKit.plain(b.find_child("LandZone0", true, false).text), "내 땅에 자주 오는 이웃: 황새", "모아 보기")
	ui.ai.open_basis("crane")
	await frames(2)
	ok(b.find_child("LandWhy", true, false) == null, "뚜렷하지 않은 이웃에는 줄이 없음")
	LandLearn.test_on = 0
	ui.ai.open_basis("stork")
	ui.refresh()
	await frames(2)
	ok(b.find_child("LandWhy", true, false) == null, "꺼 두면 줄이 없음")
	ok(b.find_child("LandZone0", true, false) == null, "꺼 두면 모아 보기도 없음")
	ok(_find("LandMark") == null, "꺼 두면 표시도 없음")
	b.close()
	await _done()
	return true
