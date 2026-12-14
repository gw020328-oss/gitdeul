extends TestCase
## 설정 창의 바깥 주소 단추. 아이폰에서 눌러도 아무것도 안 열리던 것(TestFlight 1.0.7)을 지킴:
## 1 내보내기 설정이 주소의 scheme을 LSApplicationQueriesSchemes에 선언함(고도 iOS의 shell_open은 canOpenURL을 먼저 물음)
## 2 누르면 주소가 화면에 나오고, 못 열면 못 열었다고 함. 진짜로 열지 않고 여는 손(UiSettings.opener)을 바꿔 끼움

var _asked := []


func test_내보내기_설정에_주소의_scheme이_선언됨() -> bool:
	var cfg := ConfigFile.new()
	eq(cfg.load("res://export_presets.cfg"), OK, "export_presets.cfg 읽기")
	var plist := str(cfg.get_value("preset.0.options", "application/additional_plist_content", ""))
	var at := plist.find("<key>LSApplicationQueriesSchemes</key>")
	ok(at >= 0, "추가 plist에 LSApplicationQueriesSchemes")
	var list := plist.substr(maxi(at, 0)).get_slice("</array>", 0)
	var r: Release = tree.root.get_node("Game").release
	for url in [r.privacy_url, r.support_url]:
		ok(list.contains("<string>%s</string>" % url.get_slice(":", 0)), "scheme 선언: " + url)
	return true


func test_누르면_주소를_보여_줌() -> bool:
	var game := tree.root.get_node("Game")
	var main := add_node((load("res://main.tscn") as PackedScene).instantiate())
	var ui: GameUi = main.get_node("UI")
	await frames(2)
	ui.intro.start_new("누리", "")
	ui.tutorial.finish(true)
	await frames(2)
	_asked.clear()
	var code := [ERR_CANT_OPEN]
	ui.settings.opener = func(u: String) -> int:
		_asked.append(u)
		return code[0]
	ui.settings.open()
	await frames(2)
	for pair in [["Privacy", UiSettings.privacy_url()], ["Support", UiSettings.support_url()]]:
		var nm: String = pair[0]
		var url: String = pair[1]
		var btn := ui.settings.find_child(nm, true, false) as Button
		var note := ui.settings.find_child(nm + "Note", true, false) as Label
		ok(btn != null and note != null, nm + " 단추와 안내 줄")
		if btn == null or note == null:
			continue
		ok(not note.visible, nm + ": 누르기 전에는 안내 없음")
		code[0] = ERR_CANT_OPEN
		btn.pressed.emit()
		await frames(3)
		eq(_asked.back(), url, nm + ": 그 주소를 열려고 함")
		ok(note.is_visible_in_tree() and note.text.begins_with("열지 못했어요") and note.text.ends_with(url), nm + ": 못 열면 주소가 보임")
		ok(note.size.x <= ui.settings.scroll.size.x + 1.0, nm + ": 긴 주소가 창 폭을 넘지 않음 %s %s" % [note.size.x, ui.settings.scroll.size.x])
		code[0] = OK
		btn.pressed.emit()
		await frames(2)
		ok(note.is_visible_in_tree() and note.text == "주소:\n" + url, nm + ": 열렸다고 해도 주소는 남음")
	ui.settings.close()
	game.sim.paused = false
	return true
