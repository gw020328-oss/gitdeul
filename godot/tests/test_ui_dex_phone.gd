extends TestCase
## 도감 다듬기(GD-15, 영현이 넘긴 넷). 폰(1200x540, 1280x720)과 PC(1920x1080)에서 봄.
## 1. 이웃 목록의 칸이 이름 줄(단계 기호, 이름, ⛰, 눈)을 다 담음. 긴 이름(넓적부리도요, 점박이물범)도
## 2. 단계 기록의 "자세히"만 테두리 있는 기본 단추. 구역 갈래와 목록 칸은 그대로 Flat/ChipOn
## 3. 창의 굴림 칸은 넘친 쪽 끝에 그늘(scroll_hint_mode)
## 4. 폰의 근거 도장과 "올", "머묾"은 본문 크기. PC는 그대로 Small
## 이 판의 설정은 시험 안에서만 "모두 열림"으로 바꿈.

var main: Node
var ui: GameUi
var game: Node
var _release0: Release
var _size0: Vector2i


func _boot(kind: String, size: Vector2i) -> void:
	_size0 = tree.root.size
	game = tree.root.get_node("Game")
	_release0 = game.release
	var r := Release.all_open()
	game.release = r
	game.sim.release = r
	UiLayout.override_kind = kind
	UiLayout.use_override_insets = kind == UiLayout.PHONE
	UiLayout.override_insets = Rect2(162, 0, 162, 58) if kind == UiLayout.PHONE else Rect2()
	main = add_node((load("res://main.tscn") as PackedScene).instantiate())
	ui = main.get_node("UI")
	await frames(2)
	ui.intro.start_new("누리", "")
	ui.tutorial.finish(true)
	for zid in Release.ALL_ZONES:
		game.state.z[zid].open = true
		game.state.flags["opened_" + zid] = true
	game._set_input_kind(Game.INPUT_TOUCH if kind == UiLayout.PHONE else Game.INPUT_PC)
	tree.root.size = size
	ui.relayout()
	await frames(2)


func _done() -> void:
	ui.dex.close()
	UiLayout.use_override_insets = false
	UiLayout.override_insets = Rect2()
	UiLayout.override_kind = ""
	tree.root.size = _size0
	game.release = _release0
	game.sim.release = _release0
	main.queue_free()
	await frames(2)


func _open(sp: String) -> void:
	while float(game.state.rec.get(sp, 0)) < 2:
		game.sim.record(sp)
	ui.dex.open_dex(sp)
	await frames(3)


## 목록 칸마다 안의 줄이 칸 안에 듦(오른쪽 끝이 칸의 오른쪽 끝을 넘지 않음)
func _rows_fit(tag: String) -> void:
	var lst: Control = ui.dex.find_child("List", true, false)
	ok(lst != null, tag + ": 목록")
	if lst == null:
		return
	for b in lst.get_children():
		var box: Control = b.get_child(0)
		var need := box.offset_left + box.get_combined_minimum_size().x
		ok(need <= (b as Control).size.x + 0.5, tag + " " + str(b.name) + ": 줄 폭 " + str(need) + " <= 칸 폭 " + str((b as Control).size.x))


func test_목록_칸이_긴_이름을_담음() -> bool:
	for c in [[UiLayout.PHONE, Vector2i(1200, 540)], [UiLayout.PHONE, Vector2i(1280, 720)], [UiLayout.PC, Vector2i(1920, 1080)]]:
		await _boot(c[0], c[1])
		var tag := str(c[0]) + str(c[1])
		await _open("spoonbillsandpiper")
		_rows_fit(tag + " 바닷가")
		ok(ui.dex.find_child("Sp_seal", true, false) != null, tag + ": 점박이물범 칸")
		await _open("flyingsquirrel")
		_rows_fit(tag + " 숲")
		await _done()
	return true


func test_자세히만_기본_단추() -> bool:
	for c in [[UiLayout.PHONE, Vector2i(1200, 540)], [UiLayout.PC, Vector2i(1920, 1080)]]:
		await _boot(c[0], c[1])
		var tag := str(c[0])
		await _open("wfgoose")
		var more: Button = ui.dex.find_child("More1", true, false)
		ok(more != null, tag + ": 들름 칸의 자세히")
		if more != null:
			eq(more.theme_type_variation, &"", tag + ": 자세히는 기본 단추(테두리)")
			eq(more.text, "자세히", tag + ": 글은 그대로")
		var tab: Button = ui.dex.find_child("ZoneTab_stream", true, false)
		ok(tab != null and tab.theme_type_variation == &"Flat", tag + ": 고르지 않은 구역 갈래는 그대로 Flat")
		var row: Button = ui.dex.find_child("Sp_crane", true, false)
		ok(row != null and row.theme_type_variation == &"Flat", tag + ": 고르지 않은 목록 칸은 그대로 Flat")
		await _done()
	return true


func test_굴림_칸에_그늘() -> bool:
	await _boot(UiLayout.PHONE, Vector2i(1200, 540))
	await _open("wfgoose")
	eq(ui.dex.scroll.scroll_hint_mode, ScrollContainer.SCROLL_HINT_MODE_ALL, "도감(창 틀)의 굴림 칸")
	ui.dex.close()
	ui.settings.open()
	await frames(2)
	eq(ui.settings.scroll.scroll_hint_mode, ScrollContainer.SCROLL_HINT_MODE_ALL, "설정의 굴림 칸")
	ui.settings.close()
	ui.settlement.open(false)
	await frames(2)
	var sc: ScrollContainer = ui.settlement.find_child("Scroll", true, false)
	ok(sc != null and sc.scroll_hint_mode == ScrollContainer.SCROLL_HINT_MODE_ALL, "결산의 굴림 칸")
	ui.settlement.close()
	await _done()
	return true


func test_폰의_근거_도장은_본문_크기() -> bool:
	for c in [[UiLayout.PHONE, Vector2i(1200, 540), &""], [UiLayout.PC, Vector2i(1920, 1080), &"Small"]]:
		await _boot(c[0], c[1])
		var tag := str(c[0])
		await _open("wfgoose")
		var bl: Control = ui.dex.find_child("Basis", true, false)
		ok(bl != null, tag + ": 근거 줄")
		if bl != null:
			var labels := bl.find_children("*", "Label", true, false)
			ok(labels.size() >= 4, tag + ": 올, 머묾, 도장 글")
			for l in labels:
				eq((l as Label).theme_type_variation, c[2], tag + ": " + (l as Label).text + "의 글 꼴")
			# 줄이 상세 칸 폭 안에 듦
			var det: Control = ui.dex.find_child("Detail", true, false)
			ok(bl.get_combined_minimum_size().x <= det.size.x, tag + ": 근거 줄이 상세 칸 안")
		await _done()
	return true


## 위의 도감 단추로 열면 마지막에 적은 이웃을 골라 엶. 적은 이웃이 없으면 고르라는 말(마지막 점검)
func test_방금_적은_이웃을_골라_엶() -> bool:
	await _boot(UiLayout.PHONE, Vector2i(1200, 540))
	for id in game.state.rec:
		game.state.rec[id] = 0
	game.state.recInfo.clear()
	ui.state.erase("dex_last")
	ui.state.erase("dex_fresh")
	ui.open_screen("dex")
	await frames(2)
	eq(ui.dex.sel, "", "적은 이웃이 없으면 고르지 않음")
	ui.dex.close()
	game.sim.record("kestrel")
	game.sim.record("wfgoose")
	await frames(2)
	ui.open_screen("dex")
	await frames(2)
	eq(ui.dex.sel, "wfgoose", "마지막에 적은 이웃")
	ok(ui.dex.find_child("Pick", true, false) == null, "고르라는 말이 없음")
	# 다른 이웃을 고르고 닫았다 열면 고른 것 그대로, 새로 적으면 그 이웃
	ui.dex.sel = "crane"
	ui.dex.close()
	ui.open_screen("dex")
	await frames(1)
	eq(ui.dex.sel, "crane", "손으로 고른 이웃은 그대로")
	ui.dex.close()
	game.sim.record("stork")
	ui.open_screen("dex")
	await frames(1)
	eq(ui.dex.sel, "stork", "새로 적으면 그 이웃")
	ui.dex.close()
	# 다시 켠 것처럼: 저장의 가장 늦은 날
	ui.state.erase("dex_last")
	ui.dex.sel = ""
	game.state.recInfo.kestrel[0].day = 5
	ui.open_screen("dex")
	await frames(1)
	eq(ui.dex.sel, "kestrel", "저장에서 가장 늦게 적은 이웃")
	ui.dex.close()
	# 다른 구역에 가면 그 구역의 도감. 거기서 적은 이웃이 없으면 고르지 않음
	game.sim.set_zone("stream")
	ui.open_screen("dex")
	await frames(1)
	ok(ui.dex.find_child("Pick", true, false) != null, "냇가에서는 아직 적은 이웃이 없어 고르라는 말")
	ui.dex.close()
	game.sim.record("pirami")
	ui.state.erase("dex_fresh")
	ui.open_screen("dex")
	await frames(1)
	eq(ui.dex.sel, "pirami", "냇가에서 적은 이웃(들녘에서 고른 이웃이 남아 있어도)")
	ui.dex.close()
	game.sim.set_zone("field")
	await _done()
	return true


## 이름을 비우고 시작하면 도감 제목에 "지킴이"가 한 번만 나옴(마지막 점검)
func test_도감_제목의_지킴이_이름() -> bool:
	await _boot(UiLayout.PHONE, Vector2i(1200, 540))
	game.state.park = "깃들 보호구역"
	game.state.keeper = UiIntro.KEEPER
	eq(ui.dex.title(), "깃들 보호구역 도감 · 지킴이", "이름을 비움")
	game.state.keeper = "누리"
	eq(ui.dex.title(), "깃들 보호구역 도감 · 지킴이 누리", "이름을 지음")
	# 설정에서 이름을 지웠을 때의 알림도 같음
	eq(UiIntro.keeper_line(""), "지킴이", "빈 이름")
	await _done()
	return true
