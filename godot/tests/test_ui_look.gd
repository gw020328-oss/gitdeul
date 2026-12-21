extends TestCase
## 주인공 꾸미기 창(ui/dialogs/look/look.gd, GD-67): 열면 받은 값이 표시됨, 견본을 누르면 picked 가 바뀐 값 전체로 옴,
## 빈 값으로 열면 첫 값, 폰 크기에서 견본이 창 밖으로 나가지 않음. 설정 창의 "주인공 꾸미기"와 "1인칭으로 걷기" 단추

var game: Node
var main: Node
var ui: GameUi
var _size0: Vector2i


func _boot() -> void:
	_size0 = tree.root.size
	game = tree.root.get_node("Game")
	main = add_node((load("res://main.tscn") as PackedScene).instantiate())
	ui = main.get_node("UI")
	await frames(2)
	# 시작 화면과 첫 아침을 지나 둠(창이 하나 열려 있으면 다른 창이 안 열림)
	ui.intro.start_new("누리", "")
	ui.tutorial.finish(true)
	game.set_mode(Game.MODE_TEND)
	await frames(2)
	ok(not ui.modal_open(), "열린 창이 없음")


func _phone() -> void:
	UiLayout.override_kind = UiLayout.PHONE
	tree.root.size = Vector2i(1200, 540)
	game._set_input_kind(Game.INPUT_TOUCH)
	ui.relayout()
	await frames(2)


func _done() -> void:
	if ui.look_dlg != null and ui.look_dlg.visible:
		ui.look_dlg.close()
	if ui.settings != null and ui.settings.visible:
		ui.settings.close()
	UiLayout.override_kind = ""
	tree.root.size = _size0
	game._set_input_kind(Game.INPUT_PC)
	await frames(1)


func _swatch(dlg: UiLook, part: String, hex: String) -> Button:
	return dlg.find_child("Swatch_" + part + "_" + hex.trim_prefix("#"), true, false) as Button


func test_열면_받은_값이_표시됨() -> bool:
	await _boot()
	var dlg: UiLook = ui.look_dlg
	ok(dlg != null, "꾸미기 창이 화면 틀에 있음")
	var v := {"hat": "#9C8BC4", "coat": "#557F45", "bag": "#49474C"}
	dlg.open_with(v)
	await frames(1)
	ok(dlg.visible, "열림")
	eq(dlg.look, v, "받은 값을 지님")
	for part in v:
		var b := _swatch(dlg, part, v[part])
		ok(b != null and bool(b.get_meta("on")), part + " 칸에 받은 빛깔이 골라져 있음")
	var first := _swatch(dlg, "hat", Store.LOOK_FIRST.hat)
	ok(first != null and not bool(first.get_meta("on")), "다른 견본은 안 골라짐")
	await _done()
	return true


func test_견본을_누르면_바뀐_값_전체가_옴() -> bool:
	await _boot()
	var dlg: UiLook = ui.look_dlg
	var got: Array = []
	var cb := func(l: Dictionary): got.append(l)
	dlg.picked.connect(cb)
	dlg.open_with({})
	await frames(1)
	var b := _swatch(dlg, "coat", "#6E8FA8")
	ok(b != null, "옷 견본이 있음")
	b.pressed.emit()
	await frames(1)
	eq(got.size(), 1, "한 번 누르면 한 번 옴")
	if got.size() > 0:
		eq(got[0].keys().size(), 3, "세 열쇠가 다 있음")
		eq(got[0].coat, "#6E8FA8", "바꾼 옷")
		eq(got[0].hat, Store.LOOK_FIRST.hat, "모자는 그대로")
		eq(got[0].bag, Store.LOOK_FIRST.bag, "가방은 그대로")
	ok(bool(_swatch(dlg, "coat", "#6E8FA8").get_meta("on")), "누른 견본이 골라진 꼴로 바뀜")
	dlg.picked.disconnect(cb)
	await _done()
	return true


func test_빈_값으로_열면_첫_값() -> bool:
	await _boot()
	var dlg: UiLook = ui.look_dlg
	dlg.open_with({})
	await frames(1)
	eq(dlg.look, Store.LOOK_FIRST, "첫 값")
	for part in Store.LOOK_FIRST:
		eq(UiLook.SWATCHES[part][0], Store.LOOK_FIRST[part], part + " 견본의 첫째가 첫 값")
		ok(bool(_swatch(dlg, part, Store.LOOK_FIRST[part]).get_meta("on")), part + " 첫 견본이 골라져 있음")
	await _done()
	return true


func test_폰에서_견본이_창_밖으로_안_나감() -> bool:
	await _boot()
	await _phone()
	var dlg: UiLook = ui.look_dlg
	dlg.open_with({})
	await frames(3)
	var sheet := dlg.sheet.get_global_rect()
	var vp: Rect2 = ui.get_viewport().get_visible_rect()
	var n := 0
	for part in UiLook.SWATCHES:
		for hex in UiLook.SWATCHES[part]:
			var b := _swatch(dlg, part, hex)
			var r := b.get_global_rect()
			n += 1
			ok(sheet.grow(1.0).encloses(r) and vp.grow(1.0).encloses(r), "견본 %s %s 이 창과 화면 안" % [part, hex])
			ok(r.size.x >= float(ui.m.btn) - 1.0 and r.size.y >= float(ui.m.btn) - 1.0, "견본 %s %s 이 단추 크기" % [part, hex])
	eq(n, 21, "견본 스물하나")
	await _done()
	return true


func test_설정의_단추로_열고_저장에_남음() -> bool:
	await _boot()
	ui.open_screen("settings")
	await frames(1)
	var lb := ui.settings.find_child("Dress", true, false) as Button
	ok(lb != null, "설정에 주인공 꾸미기 단추")
	lb.pressed.emit()
	await frames(1)
	ok(not ui.settings.visible, "설정은 닫힘(창은 겹치지 않음)")
	ok(ui.look_dlg.visible, "꾸미기 창이 열림")
	_swatch(ui.look_dlg, "bag", "#5F7A7E").pressed.emit()
	await frames(1)
	eq(Game.store.avatar_look().bag, "#5F7A7E", "고른 가방 빛깔이 판에 남음")
	await _done()
	return true


func test_1인칭으로_걷기_단추() -> bool:
	await _boot()
	var before := WalkMode.first_person()
	ui.open_screen("settings")
	await frames(1)
	var fb := ui.settings.find_child("WalkFirst", true, false) as Button
	ok(fb != null, "설정에 1인칭으로 걷기 단추")
	eq(bool(fb.get_meta("on")), before, "단추가 지금 값을 보임")
	fb.pressed.emit()
	await frames(1)
	eq(WalkMode.first_person(), not before, "누르면 바뀜")
	var fb2 := ui.settings.find_child("WalkFirst", true, false) as Button
	eq(bool(fb2.get_meta("on")), not before, "다시 지은 단추도 바뀐 값")
	fb2.pressed.emit()
	await frames(1)
	eq(WalkMode.first_person(), before, "다시 누르면 처음대로")
	await _done()
	return true
