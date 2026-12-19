extends TestCase
## 도감의 "이렇게 하면 찾아와요" 카드 뼈대(GD-46, ui/dialogs/dex/invite_card.gd).
## 자료에 있는 종은 좋아하는 땅의 첫 기호가 뜨고, 없는 종은 안 뜨고, 자료 파일이 비어도 도감이 열림.
## 나영이 카드를 채우면 이 시험에 확인을 더함(README.md).

const EMPTY := "user://test_invite_cards_empty.json"

var main: Node
var ui: GameUi
var game: Node
var _size0: Vector2i
var _path0 := ""


## 카드 하나를 도감 없이 바로 만들어 봄
func test_자료에_있는_종은_기호가_뜸() -> bool:
	var card := UiInviteCard.new().setup("wfgoose")
	ok(card.visible, "쇠기러기 카드가 보임")
	var mark := card.find_child("Like_paddy", true, false)
	ok(mark is UiKit.Swatch, "좋아하는 땅의 첫 기호(논)")
	eq(card.find_children("Like_*", "", true, false).size(), 1, "뼈대는 기호 하나만")
	ok(mark != null and (mark as UiKit.Swatch).color == TendMode.swatch("paddy"), "칩과 같은 논의 빛깔")
	card.free()
	var fish := UiInviteCard.new().setup("eoreumchi")
	ok(fish.find_child("Like_riffle", true, false) != null, "어름치는 여울")
	fish.free()
	return true


func test_자료에_없는_종은_안_뜸() -> bool:
	var card := UiInviteCard.new().setup("seal")
	ok(not card.visible, "자료에 없는 점박이물범은 숨음")
	eq(card.get_child_count(), 0, "기호가 없음")
	card.free()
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
		var det: Control = ui.dex.find_child("Detail", true, false)
		ok(card != null and det != null and card.get_global_rect().end.x <= det.get_global_rect().end.x + 0.5, tag + ": 카드가 상세 칸 안")
		ui.dex.close()
		await _open("swan", false)
		card = ui.dex.find_child("InviteCard", true, false)
		eq(ui.dex.find_child("Picture", true, false).get_meta("look"), "silhouette", tag + ": 못 만난 고니는 실루엣")
		ok(card != null and card.find_child("Like_water", true, false) != null, tag + ": 못 만난 이웃에도 물 기호(실마리)")
		await _done()
	return true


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
