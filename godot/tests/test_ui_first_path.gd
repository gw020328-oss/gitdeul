extends TestCase
## 남은 창(G11의 첫 판 몫): 처음 온 사람이 밟는 길(웹 판 demo/README.md) 여덟 차례를 폰 배치에서 밟음.
## 시작 화면, 이름 짓기, 첫 아침 1~8, 둘째 아침. 그리고 도감, 설정, 한 해의 끝, 다른 구역과 "준비 중"이 안 보이는지.

const PHONE_INSETS := Rect2(162, 0, 162, 58)
## 첫 판에 보이면 안 되는 글(심사 지침 2.1, 2.2)
## "지도"는 "돌아오는지도"에 걸려서 지도로 가는 말만 찾음
const BANNED := ["준비 중", "봄 냇가", "여름 숲", "가을 바닷가", "냇가", "바닷가", "지도에서", "지도 보기", "지도(T)"]

var game: Node
var main: Node
var ui: GameUi
## 화면이 다시 지어지면 안내 노드도 새것이라 늘 GameUi 에서 읽음
var tut: UiTutorial:
	get:
		return ui.tutorial
var _size0: Vector2i
var _settings0: Variant


func _boot() -> void:
	game = tree.root.get_node("Game")
	_size0 = tree.root.size
	_settings0 = ShotKit.use_temp_settings(tree)
	UiLayout.override_kind = UiLayout.PHONE
	UiLayout.use_override_insets = true
	UiLayout.override_insets = PHONE_INSETS
	tree.root.size = Vector2i(1200, 540)
	main = add_node((load("res://main.tscn") as PackedScene).instantiate())
	ui = main.get_node("UI")
	await frames(2)
	game._set_input_kind(Game.INPUT_TOUCH)
	await frames(2)


func _done() -> void:
	UiLayout.override_kind = ""
	UiLayout.use_override_insets = false
	tree.root.size = _size0
	game._set_input_kind(Game.INPUT_PC)
	game.sim.clock_max = -1.0
	game.sim.paused = false
	ShotKit.restore_settings(tree, _settings0)


func _press(root: Node, nm: String) -> bool:
	var b := root.find_child(nm, true, false) as Button
	if b == null or not b.is_visible_in_tree():
		return false
	b.pressed.emit()
	return true


## 화면에 보이는 모든 글
func _visible_text() -> String:
	var out := PackedStringArray()
	for c in ui.root.find_children("*", "Control", true, false):
		var ctl := c as Control
		if not ctl.is_visible_in_tree():
			continue
		if ctl is Label:
			out.append(UiKit.plain((ctl as Label).text))
		elif ctl is Button:
			out.append((ctl as Button).text)
	return "\n".join(out)


func _no_banned(where: String) -> void:
	var t := _visible_text()
	for w in BANNED:
		ok(not t.contains(w), where + ": '" + w + "'이(가) 보이지 않음")


## 안내 한 줄이 화면(안전 영역) 안이고 도구 칸, 걷기 단추와 겹치지 않음
func _tut_fits(where: String) -> void:
	await frames(2)
	if not tut.visible:
		return
	var vp := tree.root.get_visible_rect().size
	var safe := Rect2(PHONE_INSETS.position.x, 0, vp.x - PHONE_INSETS.position.x - PHONE_INSETS.size.x, vp.y - PHONE_INSETS.size.y)
	var r := tut.get_global_rect()
	ok(safe.grow(0.5).encloses(r), where + ": 안내가 화면 안 " + str(r))
	for other in [ui.tools, ui.walkbar.buttons]:
		if (other as Control).is_visible_in_tree():
			ok(not r.grow(-0.5).intersects((other as Control).get_global_rect().grow(-0.5)), where + ": 안내가 " + str(other.name) + "와 겹치지 않음")


## 화면에 보이는 UI 글자 수(공백 뺌). 웹 판 README "화면의 글 줄이기" 표와 같은 셈
func _chars() -> int:
	return _visible_text().replace(" ", "").replace("\n", "").length()


## 이 차례에서 배우는 기호 카드(UiTutorialWords.GLYPHS)를 "다음"으로 넘김. 카드마다 짚는 곳에 고리, 두 줄 이하
var taught: Array = []


func _glyphs(where: String) -> void:
	for i in 12:
		tut.frame(0.1)
		var k := tut.teaching()
		if k == "":
			return
		await frames(2)
		taught.append(k)
		ok(tut.glyph_box.visible or tut.coach.target != null, where + ": 기호 " + k + "를 보이거나 짚음")
		ok(tut.line.get_line_count() <= 2, where + ": 기호 " + k + " 말이 두 줄 이하")
		ok(tut.act_btn.visible and tut.act_btn.text == UiTutorial.BTN_NEXT, where + ": 기호 " + k + "는 '다음'으로 넘김")
		tut.act_btn.pressed.emit()


func _step() -> int:
	return int(game.state.tut.get("step", 0))


func test_처음_온_사람이_밟는_길() -> bool:
	await _boot()
	# 1 시작 화면
	ui.intro.show_intro()
	await frames(1)
	ok(ui.intro.visible, "시작 화면")
	var txt := _visible_text()
	ok(txt.contains("깃들") and txt.contains("사라져 가는 생명들이 깃드는 나만의 보호구역"), "제목과 부제")
	ok(game.sim.paused, "시작 화면 동안 시간이 멈춤")
	_no_banned("시작 화면")
	ok(_press(ui.intro, "Again") or _press(ui.intro, "Start"), "시작하기")
	if ui.intro.step == "title":
		_press(ui.intro, "Again")
	await frames(1)
	# 2 이름 짓기
	eq(ui.intro.step, "names", "이름 짓기")
	(ui.intro.find_child("Keeper", true, false) as LineEdit).text = "누리"
	(ui.intro.find_child("Park", true, false) as LineEdit).text = ""
	ui.intro._go()
	await frames(2)
	ok(not ui.intro.visible, "시작 화면이 닫힘")
	eq(game.state.keeper, "누리", "지킴이 이름")
	eq(game.state.park, "깃들 보호구역", "보호구역 이름은 비우면 기본")
	ok(game.state.z.field.here.has(UiTutorial.SP), "첫 아침에 쇠기러기가 와 있음")
	# 3 첫 아침 1: 둘러보기
	eq(_step(), 1, "첫 아침 1 둘러보기")
	eq(game.mode, Game.MODE_WALK, "걷는 화면에서 시작")
	tut.frame(0.1)
	eq(tut.teaching(), "mode", "먼저 걷기와 가꾸기 단추의 기호를 짚음")
	ok(tut.coach.target == ui.top.mode_btn, "왼쪽 위 단추에 고리")
	await _glyphs("둘러보기")
	ok(tut.visible and tut.said().contains("끌어"), "손가락 말로 안내: " + tut.said())
	await _tut_fits("둘러보기")
	var c1 := _chars()
	ok(c1 <= 66, "첫날 아침 안내의 화면 글자 %d <= 66(웹 판 표)" % c1)
	var w = ui.walk_node()
	w.yaw = float(w.yaw) + 0.6
	tut.frame(0.1)
	w.yaw = float(w.yaw) + 0.7
	tut.frame(0.1)
	eq(_step(), 2, "첫 아침 2 걷기")
	ok(game.sim.phase().id != "dawn", "걷기에서 날이 밝음")
	# 걷기: 쇠기러기 논 가까이로
	tut.frame(0.1)
	ok(tut.said().contains("눌러"), "걷기 안내(손가락): " + tut.said())
	var goose: Vector2 = tut._goose_spot()
	game.state.tut.px = goose.x + 30.0
	game.state.tut.pz = goose.y
	w.pos = goose + Vector2(3.0, 0)
	tut.frame(0.1)
	eq(_step(), 3, "첫 아침 3 다가가기")
	tut.frame(0.1)
	ok(tut.said().contains("잦은 발길"), "잦은 발길을 처음 알림: " + tut.said())
	tut.frame(5.0)
	eq(_step(), 4, "첫 아침 4 바라보기")
	await _glyphs("바라보기")
	ok(tut.said().contains("바라보세요"), "바라보기 안내")
	game.sim.record(UiTutorial.SP)
	await frames(1)
	tut.frame(0.1)
	eq(_step(), 5, "첫 아침 5 돌아오는 것")
	ok(float(game.state.rec.get(UiTutorial.SP, 0)) >= 1, "도감에 들름이 적힘")
	tut.frame(0.1)
	ok(tut.said().contains("도감"), "도감을 열어 보라는 안내: " + tut.said())
	await _tut_fits("도감")
	ok(_press(ui.top, "Screen_dex"), "위의 도감 단추")
	await frames(1)
	tut.frame(0.1)
	ui.dex.close()
	await frames(1)
	tut.frame(0.1)
	eq(_step(), 6, "첫 아침 6 가꾸기")
	tut.frame(0.1)
	ok(tut.said().contains("가꾸기"), "가꾸는 화면으로 가라는 안내: " + tut.said())
	# 걷는 화면으로 내려간 카메라 옮김(1.4초)이 끝나야 화면 바꾸기를 받음(WalkSwitch)
	for i in 600:
		if float(w.switch.tw) >= 1.0:
			break
		await frames(1)
	ok(_press(ui.top, "ModeButton"), "왼쪽 위 단추로 가꾸는 화면")
	await frames(2)
	eq(game.mode, Game.MODE_TEND, "가꾸는 화면")
	await frames(2)
	ok(UiToolBar.compact_on(), "첫 아침 동안은 글 줄인 칸 칩")
	ok(ui.tools.find_child("Icons", true, false) != null, "칸 칩 아래 이웃 기호 줄")
	await _glyphs("가꾸기")
	ok(tut.said().contains("칸 둘"), "칸 둘을 바꾸라는 안내")
	await _tut_fits("가꾸기")
	var tend = ui.tend_node()
	var keys: Array = game.state.z.field.tiles.keys()
	keys.sort()
	var n := 0
	for k in keys:
		if n >= 2:
			break
		if game.state.z.field.tiles[k] == "grass":
			if Num.truthy(game.sim.apply("field", k, {"t": "tile", "id": "marsh"}).get("ok")):
				n += 1
	eq(n, 2, "칸 둘을 바꿈")
	await _glyphs("돈")
	ok(tut.act_btn.visible and tut.act_btn.text == "남겨 둘게요", "볏짚: 남겨 둘게요")
	tut.act_btn.pressed.emit()
	tut.frame(0.1)
	ok(tut.said().contains("예보"), "예보를 눌러 보라는 안내")
	ui.ai._set_open(true)
	await frames(1)
	await _glyphs("예보 줄")
	ok(tut.said().contains("두루미"), "두루미를 눌러 보라는 안내")
	await _tut_fits("예보")
	ui.ai._pick("crane")
	await frames(1)
	await _glyphs("근거 도장")
	ok(_press(ui.ai, "Basis"), "근거 보기")
	await frames(1)
	tut.frame(0.1)
	ui.ai.basis.close()
	await frames(1)
	tut.frame(0.1)
	ok(tut.said().contains("문헌 규칙"), "모델과 문헌 규칙: " + tut.said())
	tut.act_btn.pressed.emit()
	tut.frame(0.1)
	ok(tut.said().contains("귀띔"), "귀띔 읽기")
	tut.act_btn.pressed.emit()
	tut.frame(0.1)
	eq(_step(), 7, "첫 아침 7 하루의 끝")
	# 7 하루의 끝: 해 질 녘, 결산, 잠
	ok(game.sim.can_sleep(), "해 질 녘으로 넘어감")
	tut.frame(0.1)
	ok(tut.said().contains("잠자리"), "잠자리 안내")
	ui.refresh()
	await frames(1)
	ok(_press(ui.top, "SleepButton"), "위의 잠자리 단추")
	await frames(1)
	ok(ui.settlement.visible, "결산 창")
	var c2 := _chars()
	ok(c2 <= 340, "결산의 화면 글자 %d <= 340(웹 판 표)" % c2)
	_no_banned("결산")
	var day0 := int(game.state.day)
	ok(_press(ui.settlement, "Sleep"), "잠자리에 들기")
	await frames(60)
	eq(int(game.state.day), day0 + 1, "둘째 날")
	tut.frame(0.1)
	eq(_step(), 8, "첫 아침 8 둘째 날 아침")
	_no_banned("둘째 아침")
	await _glyphs("둘째 아침")
	ok(tut.said().contains("머묾"), "세 단계 안내: " + tut.said())
	for g in UiTutorialWords.GLYPHS:
		# PC에서만 보이는 기호(글쇠 안내)는 손가락으로 밟는 이 길에서는 안 배움
		if bool(g.get("pc_only", false)) and UiLayout.touch():
			continue
		ok(str(g.key) in taught, "기호를 한 번 배움: " + str(g.key))
		ok(Num.truthy(game.state.tut.g.get(str(g.key))), "배운 기호를 저장: " + str(g.key))
	tut.act_btn.pressed.emit()
	await frames(2)
	ok(ui.tutorial.recap.visible, "정리 한 장")
	_no_banned("정리")
	ok(_press(ui.tutorial.recap, "Done"), "정리를 닫음")
	await frames(1)
	ok(Num.truthy(game.state.tut.done), "안내가 끝남")
	ok(not tut.visible or tut.skip_btn.visible == false, "안내 줄이 내려감")
	tut.frame(0.1)
	eq(UiToolBar.compact_on(), UiToolBar.compact, "끝나면 칸 칩은 스위치의 기본값대로(GD-67부터 켬)")
	_done()
	return true


func test_건너뛰기() -> bool:
	await _boot()
	ui.intro.start_new("지킴이", "깃들 보호구역")
	await frames(1)
	tut.frame(0.1)
	ok(tut.skip_btn.visible, "건너뛰기 단추")
	tut.skip_btn.pressed.emit()
	ok(not Num.truthy(game.state.tut.done), "한 번 누르면 확인을 물음")
	tut.skip_btn.pressed.emit()
	ok(Num.truthy(game.state.tut.done), "두 번 누르면 끝")
	eq(game.sim.clock_max, -1.0, "붙든 시간을 놓음")
	_done()
	return true


func test_처음_마주칠_때_한_줄() -> bool:
	await _boot()
	ui.intro.start_new("지킴이", "깃들 보호구역")
	tut.finish(false)
	for k in ["news", "trash", "trace", "guest", "intruder", "watergate", "stay", "settled"]:
		game.state.seen[k] = 1
	game.state.seen.erase("care")
	game.state.flags.careOpen = true
	tut.frame(0.6)
	ok(tut.visible and tut.said().contains("돌봄"), "돌봄이 열린 것을 한 번 알림")
	ok(Num.truthy(game.state.seen.get("care")), "본 것으로 적음")
	tut.frame(11.0)
	ok(not tut.visible, "열 초 뒤 내려감")
	_done()
	return true


func test_도감은_들녘_일곱_종() -> bool:
	await _boot()
	ui.intro.start_new("누리", "")
	tut.finish(true)
	await frames(1)
	ok(ui.top.find_child("Screen_dex", true, false) != null, "위 띠에 도감 단추")
	ok(_press(ui.top, "Screen_dex"), "도감 열기")
	await frames(1)
	ok(ui.dex.visible, "도감")
	var lst: Node = ui.dex.find_child("List", true, false)
	eq(lst.get_child_count(), 7, "들녘 일곱 종")
	ok(ui.dex.title_lbl.text.contains("도감") and ui.dex.title_lbl.text.contains("누리"), "제목: " + ui.dex.title_lbl.text)
	_no_banned("도감")
	game.sim.record("wfgoose")
	game.sim.record("wfgoose")
	(lst.find_child("Sp_wfgoose", true, false) as Button).pressed.emit()
	await frames(1)
	ok(ui.dex.find_child("Name", true, false) != null, "고른 이웃의 표지")
	var c3 := _chars()
	ok(c3 <= 421, "도감 카드의 화면 글자 %d <= 421(웹 판 표)" % c3)
	ok(_press(ui.dex, "StoryButton"), "머묾을 적어 실제 이야기가 열림")
	await frames(1)
	var st: Label = ui.dex.find_child("StoryText", true, false)
	ok(st != null and UiKit.plain(st.text) == str(game.content.sp.wfgoose.story.text), "실제 이야기 글은 내용 그대로")
	var r := (ui.dex.sheet as Control).get_global_rect()
	var vp := tree.root.get_visible_rect().size
	ok(Rect2(Vector2.ZERO, vp).grow(0.5).encloses(r), "도감이 화면 안")
	ui.dex.close()
	_done()
	return true


func test_설정의_걷는_방식() -> bool:
	await _boot()
	ui.intro.start_new("지킴이", "깃들 보호구역")
	tut.finish(true)
	ui.open_screen("settings")
	await frames(1)
	ok(ui.settings.visible, "설정")
	eq(game.settings.walk_mode(), Settings.WALK_TAP, "처음은 누른 곳으로 걷기")
	ok(_press(ui.settings, "WalkMode_" + Settings.WALK_STICKS), "막대로 걷기를 고름")
	eq(game.settings.walk_mode(), Settings.WALK_STICKS, "걷는 방식이 바뀜")
	ok(_press(ui.settings, "WalkMode_" + Settings.WALK_TAP), "다시 누른 곳으로")
	eq(game.settings.walk_mode(), Settings.WALK_TAP, "되돌아옴")
	(ui.settings.find_child("Keeper", true, false) as LineEdit).text = "하늘"
	ok(_press(ui.settings, "Names"), "이름 바꾸기")
	eq(game.state.keeper, "하늘", "지킴이 이름이 바뀜")
	_no_banned("설정")
	ok(_press(ui.settings, "Tutorial"), "첫 아침 다시 보기")
	eq(_step(), 1, "다시 첫 차례")
	ok(game.state.z.field.here.has(UiTutorial.SP), "쇠기러기가 와 있음")
	tut.finish(true)
	_done()
	return true


func test_한_해의_끝() -> bool:
	await _boot()
	ui.intro.start_new("지킴이", "깃들 보호구역")
	tut.finish(true)
	game.sim.record("wfgoose")
	var y0 := int(game.state.year)
	Bus.year_end.emit(game.sim.year_summary())
	await frames(2)
	ok(ui.year_end.visible, "한 해의 끝 창")
	ok(ui.year_end.title_lbl.text.ends_with("해째가 끝났어요"), "제목")
	ok(_visible_text().contains("쇠기러기"), "이번 해에 만난 이웃")
	_no_banned("한 해의 끝")
	ok(_press(ui.year_end, "NextYear"), "다음 해로")
	await frames(1)
	ok(not ui.year_end.visible, "닫힘")
	eq(int(game.state.year), y0 + 1, "새 해")
	_done()
	return true
