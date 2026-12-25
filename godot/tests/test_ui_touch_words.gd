extends TestCase
## 손가락 입력의 화면에 글쇠 글자(V, Space, M 따위)가 없음(GD-46 밤 점검: 사진첩의 도움말에 "V 로 ... Space 로 찍어요"가 폰에도 나왔음).
## 창과 화면을 하나씩 열어 보이는 글(Label, Button, RichTextLabel 따위의 text)을 모두 모아 찾음. 굴려야 보이는 글도 듦.
## 못 보는 것: 직접 그리는 글(draw_string), 그림 속의 글자, 올려놓으면 나오는 풀이(tooltip). 출처 창은 곡과 글꼴의 이름에 낱글자가 있어 뺌.

## 낱글자 I 는 "멸종위기 I급"에 쓰여 뺌
const KEYS := "(?<![A-Za-z])([A-HJ-Z]|Esc|ESC|Tab|Shift|Space|Ctrl|Alt|Enter|WASD)(?![A-Za-z])|스페이스|시프트|마우스|클릭|글쇠|자판|키보드|키 안내"

var main: Node
var ui: GameUi
var _rx := RegEx.create_from_string(KEYS)
var _seen := 0


func _boot() -> Dictionary:
	var old := {"size": tree.root.size, "release": Game.release, "input": Game.input_kind}
	var r := Release.all_open()
	Game.release = r
	Game.sim.release = r
	UiLayout.override_kind = UiLayout.PHONE
	tree.root.size = Vector2i(1200, 540)
	main = add_node((load("res://main.tscn") as PackedScene).instantiate())
	ui = main.get_node("UI")
	await frames(2)
	Game._set_input_kind(Game.INPUT_TOUCH)
	ui.relayout()
	await frames(2)
	return old


func _done(old: Dictionary) -> void:
	PhotoAlbum.reset_dir()
	UiLayout.override_kind = ""
	UiTutorial.test_walk_mode = ""
	Game._set_input_kind(old.input)
	Game.set_mode(Game.MODE_TEND)
	Game.sim.set_zone("field")
	Game.release = old.release
	Game.sim.release = old.release
	tree.root.size = old.size
	main.queue_free()
	await frames(2)


## 보이는 글 가운데 글쇠 글자가 든 것들. 낱말 안의 잇는 글자(UiKit.WJ)는 빼고 봄
func _hits(n: Node) -> PackedStringArray:
	var out := PackedStringArray()
	if (n is CanvasItem and not (n as CanvasItem).is_visible_in_tree()) or (n is CanvasLayer and not (n as CanvasLayer).visible):
		return out
	var s := ""
	if n is RichTextLabel:
		s = (n as RichTextLabel).get_parsed_text()
	elif n is Control and "text" in n:
		s = str(n.get("text"))
	s = s.replace(UiKit.WJ, "").strip_edges()
	if s != "":
		_seen += 1
		if _rx.search(s) != null:
			out.append(s.left(80))
	for c in n.get_children():
		out.append_array(_hits(c))
	return out


func _clean(where: String) -> void:
	await frames(2)
	var h := _hits(main)
	ok(h.is_empty(), "%s: 글쇠 글자 %s" % [where, h])


func test_사진첩의_도움말은_입력을_따라감() -> bool:
	var old := await _boot()
	ui.intro.start_new("누리", "")
	ui.tutorial.finish(true)
	PhotoAlbum.use_scratch_dir("test_touch_words")
	PhotoAlbum.forget()
	ui.open_album()
	await _clean("사진첩")
	var help := func() -> String: return str(ui.album.find_child("Help", true, false).get("text")).replace(UiKit.WJ, "")
	ok(help.call().begins_with("걷기 화면에서 '사진기'를 누르면"), "손가락 글")
	# 창을 연 채 입력이 바뀌면 글도 바뀜. 이때는 글쇠 글자를 찾아냄(찾는 법이 헛돌지 않는지도 봄)
	Game._set_input_kind(Game.INPUT_PC)
	await frames(2)
	ok(ui.album.visible, "사진첩이 열린 그대로")
	ok(help.call().begins_with("V 로 사진기를 들고 누르거나 Space 로 찍어요."), "PC 글은 그대로")
	ok(not _hits(ui.album).is_empty(), "PC 글에서는 글쇠 글자를 찾음")
	Game._set_input_kind(Game.INPUT_TOUCH)
	await _clean("다시 손가락으로 바뀐 사진첩")
	ok(help.call().begins_with("걷기 화면에서"), "다시 손가락 글")
	await _done(old)
	return true


func test_손가락_입력의_창과_화면에_글쇠_글자가_없음() -> bool:
	var old := await _boot()
	ui.intro.show_intro()
	await _clean("시작 창")
	ui.intro.step = "names"
	ui.intro.open()
	await _clean("이름 창")
	ui.intro.start_new("누리", "")
	# 첫 아침의 차례마다. 걷는 방식 둘 다
	for mode in [Settings.WALK_TAP, Settings.WALK_STICKS]:
		UiTutorial.test_walk_mode = mode
		for m in [Game.MODE_TEND, Game.MODE_WALK]:
			Game.set_mode(m)
			for i in range(1, 9):
				# learned: 기호를 다 배워 안내 줄이 보이는 판, 아니면 기호 카드가 보이는 판
				for learned in [true, false]:
					var tu: Dictionary = Game.state.tut
					tu.merge({"done": false, "step": i, "fc": 0 if i == 6 else -1, "g": {}}, true)
					if learned:
						for g in UiTutorialWords.GLYPHS:
							tu.g[str(g.key)] = 1
					ui.state.tut_band = ui.tutorial.chapter()
					ui.tutorial._enter(i)
					ui.tutorial.frame(0.1)
					ui.tutorial.t = 60.0  # 귀띔까지
					ui.tutorial.frame(0.1)
					await _clean("첫 아침 %d(%s, %s)" % [i, mode, m])
	ui.tutorial.finish(true)
	Game.state.tut.done = true
	for z in Release.ALL_ZONES:
		Game.state.z[z].open = true
		Game.state.flags["opened_" + z] = true
	PhotoAlbum.use_scratch_dir("test_touch_words")
	PhotoAlbum.forget()
	for z: String in Release.ALL_ZONES:
		Game.sim.set_zone(z)
		Game.set_mode(Game.MODE_TEND)
		ui.state.ai_open = true
		ui.state.news_open = true
		ui.relayout()
		await _clean("가꾸기 " + z)
		Game.set_mode(Game.MODE_WALK)
		var w: WalkMode = main.get_node("Modes/Walk")
		await _clean("걷기 " + z)
		w.set_binoc(true)
		await _clean("쌍안경 " + z)
		w.set_binoc(false)
		w.set_cam(true)
		await _clean("사진기 " + z)
		w.set_cam(false)
		w.set_sit(true)
		await _clean("기다리기 " + z)
		w.set_sit(false)
	Game.set_mode(Game.MODE_TEND)
	var opens := {
		"도감": ui.screens.dex, "설정": ui.screens.settings, "지도": ui.screens.map, "사진첩": ui.screens.album, "연말": ui.screens.year_end,
		"꾸미기": func() -> void: ui.settings.open_look(), "마침": func() -> void: ui.ending.show_done("field"), "구역 열림": func() -> void: ui.zone_open.show_open("stream", "crane"),
		"이름 짓기": func() -> void: ui.name_spot.ask({"sp": "crane", "name": {"suggest": "두루미 쉼터"}}), "결산": func() -> void: ui.open_settlement(true),
	}
	for k in opens:
		ui.relayout()
		await frames(1)
		(opens[k] as Callable).call()
		await frames(1)
		ok(ui.root.get_children().any(func(c: Node) -> bool: return (c is UiSheet or c is UiSettlement) and c.visible), k + " 창이 열림")
		await _clean(k)
		for s in ui.root.get_children():
			if s is UiSheet or s is UiSettlement:
				(s as Control).visible = false
	ok(_seen > 1000, "모은 글 %d" % _seen)
	await _done(old)
	return true
