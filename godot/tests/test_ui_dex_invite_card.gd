extends TestCase
## 도감의 "이렇게 하면 찾아와요" 카드(GD-46, ui/dialogs/dex/invite_card.gd).
## 좋아하는 땅과 꺼리는 것이 센 것부터 두 줄로 뜨고, 없는 종은 안 뜨고, 자료 파일이 비어도 도감이 열림.
## 못 만난 이웃은 흐리게. 올려놓거나 길게 누르면 문장 하나, 떼거나 밀면 닫힘.

const EMPTY := "user://test_invite_cards_empty.json"

var main: Node
var ui: GameUi
var game: Node
var _size0: Vector2i
var _path0 := ""


## 줄 하나의 칸 id 목록(왼쪽부터)
func _tiles(card: Node, row: String) -> Array:
	var r := card.get_node_or_null(row)
	return [] if r == null else r.get_children().filter(func(c): return c.has_meta("tile")).map(func(c): return c.get_meta("tile"))


## 카드 하나를 도감 없이 바로 만들어 봄
func test_두_줄과_세모() -> bool:
	var card := UiInviteCard.new().setup("eoreumchi")
	ok(card.visible, "어름치 카드가 보임")
	eq(_tiles(card, "Likes"), ["riffle", "pool", "bankwood"], "좋아하는 땅을 모두, 센 것부터")
	eq(_tiles(card, "Dislikes"), ["weir", "village", "farm"], "꺼리는 것을 모두, 센 것부터")
	var up := card.get_node("Likes").get_child(-1)
	var down := card.get_node("Dislikes").get_child(-1)
	ok(up is UiTileIcons.Tri and up.up, "좋아하는 줄 끝은 위 세모")
	ok(down is UiTileIcons.Tri and not down.up, "꺼리는 줄 끝은 아래 세모")
	eq(card.find_children("*", "Label", true, false).size(), 0, "늘 떠 있는 글자는 없음")
	card.free()
	var goose := UiInviteCard.new().setup("wfgoose")
	ok((goose.find_child("Like_paddy", true, false) as UiKit.Swatch).color == TendMode.swatch("paddy"), "칩과 같은 논의 빛깔")
	goose.free()
	return true


func test_한쪽만_있는_종은_한_줄() -> bool:
	var seal := UiInviteCard.new().setup("seal")
	ok(seal.visible and seal.get_node_or_null("Likes") == null, "점박이물범은 좋아하는 땅 줄이 없음")
	eq(_tiles(seal, "Dislikes"), ["farmflat"], "꺼리는 것만")
	seal.free()
	var hare := UiInviteCard.new().setup("hare")
	ok(hare.visible and hare.get_node_or_null("Dislikes") == null, "멧토끼는 꺼리는 것 줄이 없음")
	hare.free()
	return true


func test_자료에_없는_종은_안_뜸() -> bool:
	var card := UiInviteCard.new().setup("없는_종")
	ok(not card.visible, "숨음")
	eq(card.get_child_count(), 0, "기호가 없음")
	card.free()
	return true


## 자료 파일이 species.json 과 어긋나지 않음(어긋나면 tools/invite_cards/pick.gd 를 다시 돌림)
func test_모든_종의_자료() -> bool:
	var g: Node = tree.root.get_node("Game")
	var cards := UiInviteCard.load_all()
	for sp in g.content.allsp:
		if Num.truthy(sp.stub):
			continue
		var id := str(sp.id)
		ok(cards.has(id), id + ": 자료가 있음")
		for key in ["likes", "dislikes"]:
			var want: Array = sp[key].filter(func(l): return l is Dictionary).map(func(l): return str(l.tile))
			var got: Array = cards.get(id, {}).get(key, []).duplicate()
			want.sort()
			got.sort()
			eq(got, want, id + ": " + key + "가 species.json과 같음")
			for t in got:
				ok(UiInviteCard.tile_color(t) != Color("bbbbbb"), id + ": " + t + "의 빛깔이 있음")
				ok(UiInviteCard.line_of(id, key, t).contains(": "), id + ": " + t + "의 문장이 있음")
	return true


func test_자료_파일이_비거나_없어도_됨() -> bool:
	_path0 = UiInviteCard.data_path
	var f := FileAccess.open(EMPTY, FileAccess.WRITE)
	f.store_string("")
	f.close()
	UiInviteCard.data_path = EMPTY
	eq(UiInviteCard.load_all().size(), 0, "빈 파일은 빈 자료")
	UiInviteCard.data_path = "res://data/없는_파일.json"
	eq(UiInviteCard.load_all().size(), 0, "없는 파일도 빈 자료")
	# 빈 파일로 도감을 엶
	UiInviteCard.data_path = EMPTY
	await _boot(UiLayout.PC, Vector2i(1920, 1080))
	await _open("wfgoose", true)
	ok(ui.dex.visible, "도감이 열림")
	ok(ui.dex.find_child("Picture", true, false) != null, "그림 칸은 그대로")
	var card: Control = ui.dex.find_child("InviteCard", true, false)
	ok(card != null and not card.visible, "카드는 숨음")
	await _done()
	UiInviteCard.data_path = _path0
	DirAccess.remove_absolute(ProjectSettings.globalize_path(EMPTY))
	return true


## 도감 안에서: 만난 이웃과 못 만난 이웃, 폰과 PC
func test_도감에_붙은_카드() -> bool:
	for c in [[UiLayout.PHONE, Vector2i(1200, 540)], [UiLayout.PC, Vector2i(1920, 1080)]]:
		var tag := str(c[0])
		await _boot(c[0], c[1])
		await _open("wfgoose", true)
		var card: Control = ui.dex.find_child("InviteCard", true, false)
		ok(card != null and card.visible, tag + ": 만난 쇠기러기의 카드")
		ok(card != null and card.find_child("Like_paddy", true, false) != null, tag + ": 논 기호")
		eq(card.get_meta("look"), "color", tag + ": 만난 이웃은 제 빛깔")
		var det: Control = ui.dex.find_child("Detail", true, false)
		ok(card != null and det != null and card.get_global_rect().end.x <= det.get_global_rect().end.x + 0.5, tag + ": 카드가 상세 칸 안")
		ui.dex.close()
		await _open("swan", false)
		card = ui.dex.find_child("InviteCard", true, false)
		eq(ui.dex.find_child("Picture", true, false).get_meta("look"), "silhouette", tag + ": 못 만난 고니는 실루엣")
		ok(card != null and card.find_child("Like_water", true, false) != null, tag + ": 못 만난 이웃에도 물 기호(실마리)")
		ok(card != null and card.get_node("Likes").modulate.a < 1.0, tag + ": 못 만난 이웃은 흐리게")
		await _done()
	return true


## 길게 누르면 문장 하나. 짧게 누르거나 밀면 안 뜨고, 떼면 닫힘
func test_길게_누르면_말풍선() -> bool:
	await _boot(UiLayout.PHONE, Vector2i(1200, 540))
	await _open("wfgoose", true)
	var card: UiInviteCard = ui.dex.find_child("InviteCard", true, false)
	var at := _at(card, "Like_paddy")
	eq(card._get_tooltip(at), "논: 낟알을 먹는다.", "올려놓으면 논의 문장")
	eq(card._get_tooltip(card.size + Vector2(500, 500)), "", "기호에서 멀면 없음")
	_button(card, at, true)
	ok(_balloon() == null, "누르자마자는 안 뜸")
	await _wait_long()
	ok(_balloon() != null, "길게 누르면 뜸")
	if _balloon() != null:
		eq((_balloon().get_child(0) as Label).text, "논: 낟알을 먹는다.", "말풍선의 문장")
		var r := _balloon().get_global_rect()
		ok(ui.dex.get_global_rect().encloses(r), "말풍선이 화면 안")
	_button(card, at, false)
	ok(_balloon() == null, "떼면 닫힘")
	_button(card, at, true)
	_button(card, at, false)
	await _wait_long()
	ok(_balloon() == null, "짧게 누르면 안 뜸")
	_button(card, at, true)
	var mv := InputEventMouseMotion.new()
	mv.button_mask = MOUSE_BUTTON_MASK_LEFT
	mv.position = at + Vector2(0, 60)
	mv.global_position = card.get_global_transform() * mv.position
	card._gui_input(mv)
	await _wait_long()
	ok(_balloon() == null, "밀면 안 뜸")
	# 누른 채 도감이 다시 지어지면 말풍선도 오류 줄도 없음
	_button(card, at, true)
	ui.dex.rebuild()
	await _wait_long()
	ok(_balloon() == null, "다시 지어지면 안 뜸")
	card = ui.dex.find_child("InviteCard", true, false)
	at = _at(card, "Like_paddy")
	# 말풍선이 뜬 채 창을 닫아도 남지 않음
	_button(card, at, true)
	await _wait_long()
	ok(_balloon() != null, "다시 뜸")
	ui.dex.close()
	await frames(1)
	ok(_balloon() == null, "창을 닫으면 닫힘")
	await _done()
	return true


func _at(card: Control, mark: String) -> Vector2:
	var c: Control = card.find_child(mark, true, false)
	return card.get_global_transform().affine_inverse() * c.get_global_rect().get_center()


func _button(card: UiInviteCard, at: Vector2, pressed: bool) -> void:
	var e := InputEventMouseButton.new()
	e.button_index = MOUSE_BUTTON_LEFT
	e.pressed = pressed
	e.position = at
	e.global_position = card.get_global_transform() * at
	card._gui_input(e)


func _wait_long() -> void:
	await tree.create_timer(UiTileIcons.LONG_SEC + 0.1).timeout
	await frames(1)


func _balloon() -> Control:
	return ui.dex.get_node_or_null("Balloon")


func _boot(kind: String, size: Vector2i) -> void:
	_size0 = tree.root.size
	game = tree.root.get_node("Game")
	UiLayout.override_kind = kind
	main = add_node((load("res://main.tscn") as PackedScene).instantiate())
	ui = main.get_node("UI")
	await frames(2)
	ui.intro.start_new("누리", "")
	ui.tutorial.finish(true)
	tree.root.size = size
	ui.relayout()
	await frames(2)


## met 이면 두 단계까지 적고, 아니면 만난 적 없게 지우고 엶
func _open(sp: String, met: bool) -> void:
	if met:
		while float(game.state.rec.get(sp, 0)) < 2:
			game.sim.record(sp)
	else:
		game.state.met.erase(sp)
		game.state.rec[sp] = 0
	ui.dex.open_dex(sp)
	await frames(3)


func _done() -> void:
	ui.dex.close()
	UiLayout.override_kind = ""
	tree.root.size = _size0
	main.queue_free()
	await frames(2)
