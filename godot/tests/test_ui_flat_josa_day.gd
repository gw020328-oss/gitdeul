extends TestCase
## 12월 26일에 오늘 밤 판을 해 보며 찾은 작은 것 넷.
## 1. 글이 있는 Flat 단추를 누르는 동안 글이 잘림("까닭 보기" -> "까닭", "40 사기" -> "40", 구역 갈래, 설정의 판 번호)
## 2. 손가락을 뗀 뒤에도 흰 네모와 잘린 글이 남음(설정의 판 번호 "깃들 1.")
##    둘 다 테마(ui/theme/notebook_theme.gd)의 Flat 에서 한 번에: 모든 꼴의 안 여백이 같고, 손가락일 때는 올려놓은 꼴을 그리지 않음
## 3. 숫자 뒤의 조사("지금 9이에요"): Text.josa 가 끝자리를 읽는 소리로 가름
## 4. 해 넘김 창이 떠 있는 동안 위 띠에 "15일째": 보이는 날만 한 해의 날 수에서 멈춤(저장 값은 그대로)

const STATES := ["hover", "pressed", "hover_pressed", "disabled"]
const SIDES := [SIDE_LEFT, SIDE_TOP, SIDE_RIGHT, SIDE_BOTTOM]

var main: Node
var ui: GameUi
var _size0: Vector2i
var _kind0: String
var _toasts := []


func _boot(kind: String, size: Vector2i, touch: bool) -> void:
	_size0 = tree.root.size
	_kind0 = Game.input_kind
	UiLayout.override_kind = kind
	UiLayout.use_override_insets = kind == UiLayout.PHONE
	UiLayout.override_insets = Rect2(162, 0, 162, 58) if kind == UiLayout.PHONE else Rect2()
	main = add_node((load("res://main.tscn") as PackedScene).instantiate())
	ui = main.get_node("UI")
	await frames(2)
	Game.new_game("", "")
	Game.state.tut = {"done": true, "step": 0}
	for zid in Game.state.z:
		Game.state.z[zid].open = true
	Game._set_input_kind(Game.INPUT_TOUCH if touch else Game.INPUT_PC)
	Game.set_mode(Game.MODE_TEND)
	Game.sim.paused = true
	tree.root.size = size
	ui.relayout()
	await frames(4)


func _done() -> void:
	UiLayout.use_override_insets = false
	UiLayout.override_insets = Rect2()
	UiLayout.override_kind = ""
	tree.root.size = _size0
	Game._set_input_kind(_kind0)
	Game.sim.paused = false
	if is_instance_valid(main):
		main.queue_free()
	await frames(2)


func _flats(node: Node, into: Array) -> void:
	if node is Button and (node as Button).theme_type_variation == &"Flat" and (node as Button).is_visible_in_tree():
		into.append(node)
	for c in node.get_children():
		_flats(c, into)


func _text_w(b: Button) -> float:
	return b.get_theme_font("font").get_string_size(b.text, HORIZONTAL_ALIGNMENT_LEFT, -1, b.get_theme_font_size("font_size")).x


## 보이는 Flat 단추마다: 어느 꼴이든 안 여백이 보통 꼴과 같음(글 자리가 줄지 않음). 센 단추 수를 돌려줌
func _same_room(where: String, node: Node) -> int:
	var list := []
	_flats(node, list)
	var texts := 0
	for b: Button in list:
		var base := b.get_theme_stylebox("normal")
		for st in STATES:
			var sb := b.get_theme_stylebox(st)
			var same := true
			for side in SIDES:
				same = same and is_equal_approx(sb.get_margin(side), base.get_margin(side))
			if not same:
				fail("%s의 %s '%s': %s 꼴의 안 여백이 보통 꼴과 다름(누르면 글 자리가 줄어 글이 잘림)" % [where, b.name, b.text, st])
		if b.text != "":
			texts += 1
	ok(texts > 0, where + ": 글이 있는 Flat 단추를 봄(" + str(texts) + "개)")
	return texts


func test_테마의_Flat은_꼴마다_안_여백이_같음() -> bool:
	var kind0: String = Game.input_kind
	for kind in [UiLayout.PHONE, UiLayout.PC]:
		UiLayout.override_kind = kind
		for touch in [true, false]:
			Game._set_input_kind(Game.INPUT_TOUCH if touch else Game.INPUT_PC)
			var tag := "%s%s" % [kind, " 손가락" if touch else " 마우스"]
			var m := UiLayout.metrics()
			var t := NotebookTheme.build(m)
			var base := t.get_stylebox("normal", "Flat")
			for st in STATES:
				ok(t.has_stylebox(st, "Flat"), tag + ": Flat 에 " + st + " 꼴이 있음(없으면 Button 의 꼴로 넘어가 안 여백이 생김)")
				var sb := t.get_stylebox(st, "Flat")
				for side in SIDES:
					near(sb.get_margin(side), base.get_margin(side), 1e-6, "%s: %s 꼴의 안 여백(%d)이 보통 꼴과 같음" % [tag, st, side])
			ok(t.get_stylebox("pressed", "Flat") is StyleBoxFlat, tag + ": 누르는 동안의 상자는 그대로 보임")
			if touch:
				ok(t.get_stylebox("hover", "Flat") is StyleBoxEmpty, tag + ": 손가락은 뗀 뒤에 올려놓은 꼴이 남으므로 그리지 않음")
			else:
				ok(t.get_stylebox("hover", "Flat") is StyleBoxFlat, tag + ": 마우스는 올려놓으면 상자가 보임")
			# 글 단추의 크기는 글의 너비 그대로(안 여백을 더해 자리를 밀지 않음)
			var holder := Control.new()
			holder.theme = t
			add_node(holder)
			var b := Button.new()
			b.theme_type_variation = "Flat"
			b.text = "까닭 보기"
			holder.add_child(b)
			await frames(1)
			near(b.get_minimum_size().x, ceilf(_text_w(b)), 1.01, tag + ": 글 단추의 너비는 글의 너비 그대로")
			holder.queue_free()
			await frames(1)
	UiLayout.override_kind = ""
	Game._set_input_kind(kind0)
	return true


func test_화면의_Flat_글_단추는_눌러도_글_자리가_그대로() -> bool:
	for c in [[UiLayout.PHONE, Vector2i(1200, 540), true], [UiLayout.PC, Vector2i(1920, 1080), false]]:
		await _boot(c[0], c[1], c[2])
		var tag: String = "%s: " % c[0]
		ui.open_album()
		await frames(6)
		_same_room(tag + "사진첩", ui.album)
		var buy: Button = ui.album.find_child("Buy_tele", true, false)
		ok(buy != null and buy.theme_type_variation == &"Flat", tag + "'40 사기'는 Flat")
		var tab: Button = ui.album.find_child("ZoneTab_coast", true, false)
		ok(tab != null and tab.theme_type_variation == &"Flat", tag + "고르지 않은 구역 갈래는 Flat")
		ui.album.close()
		await frames(2)
		ui.open_dex()
		await frames(6)
		_same_room(tag + "도감", ui.dex)
		ui.dex.close()
		await frames(2)
		ui.settings.open()
		await frames(6)
		_same_room(tag + "설정", ui.settings)
		var ver: Button = ui.settings.find_child("Version", true, false)
		ok(ver != null and ver.theme_type_variation == &"Flat", tag + "판 번호는 Flat")
		if ver != null:
			# 손가락을 뗀 뒤에 남는 꼴(올려놓은 꼴): 글 자리가 글보다 좁지 않고, 손가락이면 상자도 없음
			var hov := ver.get_theme_stylebox("hover")
			ok(ver.size.x - hov.get_margin(SIDE_LEFT) - hov.get_margin(SIDE_RIGHT) >= _text_w(ver) - 1.0, tag + "판 번호: 올려놓은 꼴에서도 글이 다 들어감")
			if c[2]:
				ok(hov is StyleBoxEmpty, tag + "판 번호: 손가락을 뗀 뒤에 흰 네모가 남지 않음")
		ui.settings.close()
		await frames(2)
		await _done()
	return true


func test_숫자_뒤의_조사() -> bool:
	# 끝자리를 읽는 소리: 영 일 삼 육 칠 팔은 받침이 있음. 이 사 오 구는 없음
	for n in ["0", "1", "3", "6", "7", "8", "10", "40", "100", "33", "2.6"]:
		eq(Text.josa(n, "이에요/예요"), n + "이에요", n + ": 받침 있음")
	for n in ["2", "4", "5", "9", "12", "29", "104", "7.5"]:
		eq(Text.josa(n, "이에요/예요"), n + "예요", n + ": 받침 없음")
	eq(Text.josa("9", "이/가"), "9가", "구가")
	eq(Text.josa("3", "을/를"), "3을", "삼을")
	# ㄹ 받침(일 칠 팔)은 "로"
	eq(Text.josa("1", "으로/로"), "1로", "일로")
	eq(Text.josa("7", "으로/로"), "7로", "칠로")
	eq(Text.josa("8", "으로/로"), "8로", "팔로")
	eq(Text.josa("3", "으로/로"), "3으로", "삼으로")
	eq(Text.josa("40", "으로/로"), "40으로", "사십으로")
	eq(Text.josa("9", "으로/로"), "9로", "구로")
	# 한글은 예전 그대로
	eq(Text.josa("두루미", "이/가"), "두루미가", "받침 없음")
	eq(Text.josa("논", "이/가"), "논이", "받침")
	eq(Text.josa("물", "으로/로"), "물로", "ㄹ 받침")
	return true


func _on_toast(msg: String, sub: String, _ms: int) -> void:
	_toasts.append([msg, sub])


func test_돈이_모자랄_때의_글() -> bool:
	await _boot(UiLayout.PC, Vector2i(1920, 1080), false)
	var tend: Node = main.get_node("Modes/Tend")
	tend.undo.clear()
	tend._touch_zoom_set = true
	_toasts = []
	Bus.toast.connect(_on_toast)
	# 가꾸기: 가진 돈(끝자리가 받침 없이 읽히는 9, 5, 4, 2)으로는 못 하는 칸 바꾸기를 찾아 함
	var had := -1.0
	for money in [9.0, 5.0, 4.0, 2.0]:
		if had >= 0.0:
			break
		Game.state.money = money
		for id in (Game.content.zone("field").tile as Dictionary).keys():
			if had >= 0.0:
				break
			tend.set_tool(str(id))
			for k in Game.state.z.field.tiles.keys():
				if TendText.preview("field", k, tend.tool).state == "poor":
					tend._begin_stroke()
					tend.use_cell(k)
					tend._end_stroke()
					had = money
					break
	tend.set_tool("")
	Bus.toast.disconnect(_on_toast)
	ok(had >= 0.0, "가진 돈으로는 못 하는 칸 바꾸기가 있음")
	var sub := ""
	for t in _toasts:
		if str(t[0]) == "돈이 모자라요":
			sub = str(t[1])
	var n := Num.js_str(had)
	ok(sub.contains("지금 " + n + "예요."), "가꾸기: '지금 " + n + "예요'(받은 글: " + sub + ")")
	ok(not sub.contains(n + "이에요"), "가꾸기: '" + n + "이에요'가 아님")
	near(float(Game.state.money), had, 1e-9, "돈은 그대로")
	# 사진기 렌즈: 값의 끝자리대로. 지금 값(40, 100)은 "이에요"가 맞음
	Game.state.money = 9.0
	var no: Dictionary = PhotoLens.buy("tele")
	var cost := Num.js_str(float(PhotoCfg.lens("tele").cost))
	ok(not bool(no.get("ok")), "렌즈: 돈이 모자라면 못 삼")
	ok(str(no.get("sub", "")).ends_with(" " + Text.josa(cost, "이에요/예요") + "."), "렌즈: 값 뒤의 조사는 끝자리대로(받은 글: " + str(no.get("sub", "")) + ")")
	await _done()
	return true


func test_위_띠의_날은_한_해를_넘지_않음() -> bool:
	await _boot(UiLayout.PHONE, Vector2i(1200, 540), true)
	var last := float(Game.cfg.yearDays)
	near(UiTopBar.shown_day(1.0), 1.0, 1e-9, "첫날은 그대로")
	near(UiTopBar.shown_day(last), last, 1e-9, "마지막 날은 그대로")
	near(UiTopBar.shown_day(last + 1.0), last, 1e-9, "해 넘김 창이 떠 있는 동안(저장 값은 하루 더)은 마지막 날")
	var top: UiTopBar = ui.top
	Game.state.day = last
	top.refresh()
	eq(top.day.text, Num.js_str(last) + "일째", "마지막 날")
	Game.state.day = last + 1.0
	top.refresh()
	eq(top.day.text, Num.js_str(last) + "일째", "해 넘김 사이에도 마지막 날로 보임")
	ok(not top.day.tooltip_text.contains(Num.js_str(last + 1.0) + "일째"), "풀이 글에도 넘은 날이 없음")
	near(float(Game.state.day), last + 1.0, 1e-9, "저장 값은 건드리지 않음")
	Game.state.day = 1.0
	Game.state.year = float(Game.state.year) + 1.0
	top.refresh()
	eq(top.day.text, "1일째", "새해에는 1일째")
	await _done()
	return true
