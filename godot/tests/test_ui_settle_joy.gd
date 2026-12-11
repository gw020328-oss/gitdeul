extends TestCase
## 깃듦 축하와 이름(3차 회의 준형 "깃듦 성공했는데 생각보다 기쁘지 않다", 규원: 깃든 종에서 처음 온 한 마리에게 이름).
## 축하는 화면 가득: 이웃의 모습, 이름, 무엇이 맞아서 깃들었는지 한 줄. 새와 젖먹이동물은 이웃 이름, 물고기와 게와 풀은 자리 이름.
## 이름은 Game.state.names[종].name, 꼴은 names[종].kind. 꼴이 없는 옛 저장은 자리 이름으로 읽음.

var game: Node
var main: Node
var ui: GameUi
var _release0
var _size0: Vector2i


func _boot() -> void:
	_size0 = tree.root.size
	game = tree.root.get_node("Game")
	_release0 = game.release
	var r := Release.all_open()
	game.release = r
	game.sim.release = r
	UiLayout.override_kind = UiLayout.PHONE
	main = add_node((load("res://main.tscn") as PackedScene).instantiate())
	ui = main.get_node("UI")
	await frames(2)
	ui.intro.start_new("누리", "")
	ui.tutorial.finish(true)
	for zid in Release.ALL_ZONES:
		game.state.z[zid].open = true
	tree.root.size = Vector2i(1200, 540)
	ui.relayout()
	await frames(2)


func _done() -> void:
	UiLayout.override_kind = ""
	tree.root.size = _size0
	game.release = _release0
	game.sim.release = _release0
	main.queue_free()
	await frames(2)


## 그 종을 깃듦까지 적고 축하 창의 정보를 돌려줌
func _settle(sp: String) -> Dictionary:
	game.sim.ensure_here(str(game.content.sp[sp].zone), sp)
	var out := {}
	while float(game.state.rec.get(sp, 0)) < 3:
		game.state.comfort[sp] = 999.0
		game.state.today.recToday = {}
		out = game.sim.record(sp)
	return out


func test_새가_깃들면_화면_가득_축하와_이웃_이름() -> bool:
	await _boot()
	var out := _settle("crane")
	ok(out.get("name") is Dictionary, "깃듦에 이름을 물음")
	ui.name_spot.ask(out)
	await frames(3)
	var ns: UiNameSpot = ui.name_spot
	ok(ns.find_child("Portrait", true, false) is UiPortrait, "이웃의 모습")
	var hl: Label = ns.find_child("Headline", true, false)
	ok(hl != null and hl.text.contains("두루미"), "큰 이름 줄")
	ok(hl.get_theme_font_size("font_size") > int(ui.m.big), "글씨가 보통 큰 글씨보다 큼")
	var why: Label = ns.find_child("Why", true, false)
	ok(why != null and why.text.length() > 3, "까닭 한 줄: " + (why.text if why else ""))
	ok(ns.sheet.size.x > float(tree.root.size.x) * 0.6, "화면 가득(작은 창이 아님) " + str(ns.sheet.size))
	eq(ns.edit.text, "", "이웃 이름은 비워 두고 보기 이름을 깔아 둠")
	ns.edit.text = "하늘이"
	ns._go()
	await frames(2)
	eq(str(game.state.names.crane.name), "하늘이", "저장의 names[종].name")
	eq(str(game.state.names.crane.kind), "neighbor", "새는 이웃 이름")
	eq(game.sim.neighbor_name("crane"), "하늘이", "바라볼 때 쓰는 이름")
	ui.dex.open_dex("crane")
	await frames(3)
	var gn: Label = ui.dex.find_child("GivenName", true, false)
	var gt := gn.text.replace(UiKit.WJ, "") if gn != null else ""
	ok(gt.contains("하늘이") and gt.contains("이웃"), "도감에 이웃 이름: " + gt)
	ui.dex.close()
	await _done()
	return true


func test_물고기는_자리_이름이고_옛_저장은_자리_이름() -> bool:
	await _boot()
	var out := _settle("ssogari")
	ui.name_spot.ask(out)
	await frames(2)
	ok(ui.name_spot.edit.text != "", "자리 이름은 전처럼 미리 채움")
	ui.name_spot._go()
	await frames(2)
	ok(not (game.state.names.ssogari as Dictionary).has("kind"), "물고기는 자리 이름(꼴 없음, 웹 판과 같은 꼴)")
	eq(game.sim.neighbor_name("ssogari"), "", "이웃 이름이 아님")
	# 꼴이 없는 옛 저장(12월 10일 전): 자리 이름으로 읽음
	game.state.names["swan"] = {"zone": "field", "cell": "0,0", "name": "고니 못", "y": 1, "d": 3}
	eq(game.sim.neighbor_name("swan"), "", "옛 저장의 이름은 자리 이름")
	ui.dex.open_dex("swan")
	await frames(3)
	var gn: Label = ui.dex.find_child("GivenName", true, false)
	ok(gn != null and gn.text.replace(UiKit.WJ, "").contains("자리"), "도감도 자리 이름으로 보임")
	ui.dex.close()
	# 비워 두고 지으면 새는 보기 이름
	eq(game.sim.name_neighbor("crane", ""), "첫 두루미", "빈 이름이면 보기 이름")
	await _done()
	return true
