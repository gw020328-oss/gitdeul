extends TestCase
## 예보 창의 깃듦 조건 기호와 글 줄인 꼴(GD-66).
## 조건이 켜지면 어려운 발길 줄의 편안함 막대 아래에 기호(그림과 채워지는 칸이나 점)가 있고, 글은 누르면 말풍선으로 나옴. 꺼지면 없음.
## 글 줄인 꼴(UiToolBar.compact)이면 고르지 않은 줄에 문장이 없고 고른 줄에는 하나까지. 끄면 1.0의 글 그대로.
## 켜는 것은 Sim.settle_force 와 UiToolBar.compact 로(자료 파일과 기본값은 그대로 두고, 끝나면 되돌림)

var main: Node
var ui: GameUi
var _size0: Vector2i
var _compact0 := false


func _boot(kind: String, size: Vector2i, settle: bool, compact: bool) -> void:
	_size0 = tree.root.size
	_compact0 = UiToolBar.compact
	UiToolBar.compact = compact
	Sim.settle_force = settle
	UiLayout.override_kind = kind
	GameUi.test_bars_folded = 0
	UiAiPanel.test_more = {}
	UiLayout.use_override_insets = kind == UiLayout.PHONE
	UiLayout.override_insets = Rect2(162, 0, 162, 58) if kind == UiLayout.PHONE else Rect2()
	main = add_node((load("res://main.tscn") as PackedScene).instantiate())
	ui = main.get_node("UI")
	await frames(2)
	Game.new_game("", "")
	Game.state.tut = {"done": true, "step": 0}
	Game._set_input_kind(Game.INPUT_TOUCH if kind == UiLayout.PHONE else Game.INPUT_PC)
	Game.set_mode(Game.MODE_TEND)
	Game.sim.paused = true
	tree.root.size = size
	ui.state.ai_open = true
	ui.state.ai_pc_open = true
	ui.relayout()
	await frames(2)


func _done() -> void:
	if is_instance_valid(ui) and ui.ai != null:
		ui.ai.close_tip()
		if is_instance_valid(ui.ai.basis) and ui.ai.basis.visible:
			ui.ai.basis.close()
		ui.ai._plan = {"key": "", "busy": false, "res": null}
	Sim.settle_force = null
	UiToolBar.compact = _compact0
	UiAiPanel.test_more = {}
	GameUi.test_bars_folded = -1
	UiLayout.use_override_insets = false
	UiLayout.override_insets = Rect2()
	UiLayout.override_kind = ""
	tree.root.size = _size0
	Game.sim.paused = false
	main.queue_free()
	await frames(2)


func _wait_busy() -> void:
	for i in 300:
		await frames(1)
		if ui.ai.find_child("Busy", true, false) == null:
			break
	await frames(6)


func _row(id: String) -> Control:
	return ui.ai.find_child("Row_" + id, true, false)


func _need(id: String) -> Button:
	var row := _row(id)
	return (row.find_child("Need", true, false) as Button) if row != null else null


func _pips(id: String) -> UiAiNeed.Pips:
	var nb := _need(id)
	return (nb.find_child("Pips", true, false) as UiAiNeed.Pips) if nb != null else null


## 볏짚 남긴 논이 left 칸만 남게 팖. 돌려주는 것은 볏짚을 파는 칸 모두
func _leave(left: int) -> Array:
	var z: Dictionary = Game.content.zone("field")
	var Z: Dictionary = Game.state.z.field
	var keys := []
	for k in Z.tiles:
		if Z.tiles[k] in z.smallOn:
			keys.append(k)
	keys.sort()
	Z.sold = {}
	for i in maxi(0, keys.size() - left):
		Z.sold[keys[i]] = 1
	return keys


## 두루미(편안함 100, 볏짚 남긴 논 3칸), 황새(80, 물꼬 없음), 큰고니(100, 어제 놀라게 함)
func _unmet() -> void:
	var S: Dictionary = Game.state
	S.day = 6
	for id in ["crane", "stork", "swan"]:
		S.met[id] = 1
		S.rec[id] = 2
		S.firstDay[id] = {"y": 1, "d": 1, "t": {}}
	S.comfort.crane = 100
	S.comfort.stork = 80
	S.comfort.swan = 100
	S.calmFrom = {"swan": {"y": 1, "d": 5}}
	S.z.field.items = {}
	var keys := _leave(3)
	ok(keys.size() >= 5, "볏짚을 파는 논이 다섯 칸은 있음")
	ui.state.sel_sp = ""
	ui.ai.refresh()
	await frames(3)


## 한 줄 안에서 보이는 글 가운데 문장(이름, 칸 수 글, 단추 글이 아닌 것)
func _sentences(row: Control, sp_name: String) -> PackedStringArray:
	var out := PackedStringArray()
	for l in row.find_children("*", "Label", true, false):
		var lab := l as Label
		if not lab.is_visible_in_tree():
			continue
		var t := UiKit.plain(lab.text).replace(UiKit.WJ, "").strip_edges()
		if t == "" or t == sp_name or lab.name == &"PlanBudget" or lab.name == &"Busy" or lab.name == &"PlanBusy":
			continue
		out.append(t)
	return out


## 글 줄인 꼴에서 계획의 답으로 밖에 보이는 글: 답의 한 문장, 찾았으면 드는 돈 한 줄
func _plan_shown(res: Dictionary, lines: Array) -> Array:
	var out := [UiKit.plain(str(lines[UiAiPanel.plan_one(res, lines)])).replace(UiKit.WJ, "")]
	var ci := UiAiPanel.plan_cost(res, lines)
	if ci >= 0:
		out.append(UiKit.plain(str(lines[ci])).replace(UiKit.WJ, ""))
	return out


func _tip_texts() -> PackedStringArray:
	var out := PackedStringArray()
	if not is_instance_valid(ui.ai.tip_box):
		return out
	for l in ui.ai.tip_box.find_children("*", "Label", true, false):
		# 근거 도장(종이 안의 글)은 줄로 치지 않음
		if l.get_parent() is PanelContainer and l.get_parent() != ui.ai.tip_box:
			continue
		out.append(UiKit.plain((l as Label).text).replace(UiKit.WJ, ""))
	return out


## 말풍선 안의 근거 도장 글
func _tip_stamps() -> PackedStringArray:
	var out := PackedStringArray()
	if not is_instance_valid(ui.ai.tip_box):
		return out
	for l in ui.ai.tip_box.find_children("*", "Label", true, false):
		if l.get_parent() is PanelContainer and l.get_parent() != ui.ai.tip_box:
			out.append(UiKit.plain((l as Label).text).replace(UiKit.WJ, ""))
	return out


func _symbols(tag: String) -> void:
	await _unmet()
	var need_crane := int(Sim.settle_data().by.crane.need)
	var need_swan := int(Sim.settle_data().by.swan.need)
	var view := Rect2(Vector2.ZERO, ui.ai.sheet.get_viewport_rect().size).grow(1.0)
	# 두루미: 그림 하나와 칸 다섯, 셋이 참
	var nb := _need("crane")
	ok(nb != null, tag + ": 두루미 줄에 조건 기호")
	if nb == null:
		return
	var p := _pips("crane")
	eq([p.need, p.filled(), p.day, p.ok], [need_crane, 3, false, false], tag + ": 칸 다섯 가운데 셋이 참")
	ok(nb.find_child("NeedIcon", true, false) != null, tag + ": 조건의 그림")
	var row := _row("crane")
	var nr := nb.get_global_rect()
	ok(row.get_global_rect().grow(1.0).encloses(nr), tag + ": 기호가 줄 안에 있음")
	ok(view.encloses(Rect2(nr.position.x, 0.0, nr.size.x, 1.0)), tag + ": 기호가 화면 옆으로 나가지 않음")
	var marks: Control = nb.find_child("Marks", true, false)
	ok(nr.grow(1.0).encloses(marks.get_global_rect()), tag + ": 그림과 칸이 잘리지 않음 " + str(marks.get_global_rect()) + " / " + str(nr))
	var bar: Control = row.find_child("Comfort", true, false)
	ok(bar != null and nr.position.y >= bar.get_global_rect().end.y - 0.5, tag + ": 기호는 편안함 막대 아래")
	near((bar as UiKit.Comfort).value, 1.0, 1e-6, tag + ": 편안함 막대는 가득 찬 채")
	eq(Game.sim.stage("crane"), 2, tag + ": 조건이 안 맞아 머묾")
	# 황새: 0칸, 큰고니: 날은 둥근 점
	var ps := _pips("stork")
	eq([ps.filled(), ps.ok], [0, false], tag + ": 황새는 물꼬가 없어 빈 칸")
	var pw := _pips("swan")
	eq([pw.need, pw.filled(), pw.day], [need_swan, 1, true], tag + ": 큰고니는 점 셋 가운데 하나")
	# 조건이 없는 이웃, 고르지 않은 줄의 글
	for sp in GameUi.shown_species("field"):
		if not Sim.settle_data().by.has(sp.id):
			ok(_need(sp.id) == null, tag + ": " + str(sp.name) + " 줄에는 기호가 없음")
	# 누르면 말풍선(줄은 고르지 않음)
	nb.pressed.emit()
	await frames(3)
	eq(str(ui.state.sel_sp), "", tag + ": 기호를 눌러도 줄이 펼쳐지지 않음")
	ok(is_instance_valid(ui.ai.tip_box), tag + ": 말풍선이 뜸")
	var texts := _tip_texts()
	ok(texts.size() == 2 and texts[0] == "깃들려면 " + UiAiNeed.line(Game.sim.settle_need("crane")), tag + ": 말풍선의 조건 글 " + str(texts))
	ok(texts.size() == 2 and texts[1] == str(Sim.settle_data().by.crane.why), tag + ": 말풍선의 근거 한 줄")
	ok(texts.size() > 0 and texts[0].contains("5칸") and texts[0].contains("지금 3칸"), tag + ": 숫자가 글에 있음")
	eq(Array(_tip_stamps()), [str(Game.content.words.BASIS.literature)], tag + ": 근거 한 줄 앞에 연구 도장")
	if is_instance_valid(ui.ai.tip_box):
		var tr: Rect2 = ui.ai.tip_box.get_global_rect()
		ok(view.encloses(tr), tag + ": 말풍선이 화면 안 " + str(tr))
		ok(tr.size.x <= ui.ai.sheet.size.x + 1.0, tag + ": 말풍선이 창보다 넓지 않음")
	eq(nb.tooltip_text, texts[0] if texts.size() > 0 else "", tag + ": PC는 올려놓으면 같은 글")
	nb.pressed.emit()
	await frames(2)
	ok(not is_instance_valid(ui.ai.tip_box), tag + ": 다시 누르면 닫힘")
	# 조건이 맞으면: 두루미는 깃듦(막대와 기호가 사라짐), 황새는 칸이 다 차고 표시
	_leave(need_crane)
	var Z: Dictionary = Game.state.z.field
	var k := 0
	for key in Z.tiles:
		if Z.tiles[key] in Game.content.zone("field").item.watergate.placeOn and k < int(Sim.settle_data().by.stork.need):
			Z.items[key] = {"watergate": 1}
			k += 1
	ui.ai.refresh()
	await frames(3)
	eq(Game.sim.stage("crane"), 3, tag + ": 조건이 맞아 깃듦")
	ok(_need("crane") == null, tag + ": 깃듦이 되면 기호가 없음")
	var ps2 := _pips("stork")
	ok(ps2 != null and ps2.ok and ps2.filled() == ps2.need, tag + ": 황새는 칸이 다 차고 표시가 붙음")
	eq(Game.sim.stage("stork"), 2, tag + ": 황새는 편안함이 모자라 머묾")


func test_폰_조건_기호와_말풍선() -> bool:
	await _boot(UiLayout.PHONE, Vector2i(1200, 540), true, true)
	await _symbols("폰")
	await _done()
	return true


func test_PC_조건_기호와_말풍선() -> bool:
	await _boot(UiLayout.PC, Vector2i(1280, 720), true, false)
	await _symbols("PC")
	await _done()
	return true


func test_꺼져_있으면_기호가_없음() -> bool:
	await _boot(UiLayout.PHONE, Vector2i(1200, 540), false, true)
	await _unmet()
	eq(Game.sim.stage("crane"), 3, "끈 채로는 편안함 100이면 깃듦")
	for sp in GameUi.shown_species("field"):
		ok(_need(sp.id) == null, str(sp.name) + ": 기호가 없음")
	ui.ai.open_basis("stork")
	await frames(6)
	ok(ui.ai.basis.find_child("NeedBasis", true, false) == null, "근거 창에도 조건이 없음")
	await _done()
	return true


func test_글_줄인_꼴은_문장_하나까지() -> bool:
	await _boot(UiLayout.PHONE, Vector2i(1200, 540), true, true)
	await _unmet()
	for sp in GameUi.shown_species("field"):
		var row := _row(sp.id)
		if row != null:
			eq(Array(_sentences(row, str(sp.name))), [], str(sp.name) + ": 고르지 않은 줄에는 문장이 없음")
	ui.ai._pick("crane")
	await _wait_busy()
	var on_row := _row("crane")
	ok(on_row.find_child("ComfortCap", true, false) == null, "막대의 뜻은 한 겹 뒤")
	ok(on_row.find_child("PlanNote", true, false) == null, "계획의 설명 세 줄은 한 겹 뒤")
	ok(_need("crane") != null, "고른 줄에도 조건은 기호로")
	var st := _sentences(on_row, "두루미")
	ok(st.size() <= 1, "고른 줄의 문장은 하나까지 " + str(st))
	var bar: Control = on_row.find_child("Comfort", true, false)
	eq(bar.tooltip_text, UiAiPanel.COMFORT_CAP, "막대의 뜻은 올려놓으면")
	# 계획 세우기를 길게 누르면 설명
	var go: Button = on_row.find_child("PlanGo", true, false)
	ok(go != null, "계획 세우기 단추")
	if go != null:
		ui.ai.open_tip("plan_note")
		await frames(2)
		eq(Array(_tip_texts()), UiAiPanel.plan_note_lines(), "길게 누르면 설명 세 줄")
		ui.ai.close_tip()
		# 계획의 답: 한 문장과 칸 단추, 나머지 줄은 "자세히"
		ui.ai._ask_plan("field", "crane")
		for i in 600:
			await frames(1)
			if ui.ai._plan.res != null:
				break
		ui.refresh()
		await frames(4)
		on_row = _row("crane")
		var res: Dictionary = ui.ai._plan.res if ui.ai._plan.res != null else {}
		ok(not res.is_empty(), "계획의 답이 옴")
		var lines := UiAiPanel.plan_lines(res, "field", "crane", on_row.find_child("HintChip", true, false) != null)
		st = _sentences(on_row, "두루미")
		eq(Array(st), _plan_shown(res, lines), "답이 온 뒤에는 답의 한 문장(찾았으면 드는 돈까지)")
		var all: Button = on_row.find_child("PlanAll", true, false)
		eq(all != null, lines.size() > 1, "나머지 줄이 있으면 자세히 단추")
		if all != null:
			all.pressed.emit()
			await frames(2)
			eq(_tip_texts().size(), lines.size(), "자세히를 누르면 답의 모든 줄")
			ui.ai.close_tip()
		# 찾은 답(대조 꼴. tests/test_ui_plan.gd 의 것): 드는 돈은 "자세히" 뒤가 아니라 밖에 보임
		var found := {"ok": true, "reason": "", "budget": 3, "used": 3, "up": true, "cost": 9.0,
			"moves": [{"from": "wood", "to": "paddy", "n": 2}, {"from": "grass", "to": "marsh", "n": 1}],
			"species": {"crane": {"before": 0, "after": 1}, "stork": {"before": 0, "after": 1}, "mallard": {"before": 2, "after": 2}}}
		ui.ai._plan = {"key": ui.ai._plan_key("field", "crane", Game.rules.counts("field")), "busy": false, "res": found}
		ui.refresh()
		await frames(4)
		on_row = _row("crane")
		lines = UiAiPanel.plan_lines(found, "field", "crane", on_row.find_child("HintChip", true, false) != null)
		eq(UiAiPanel.plan_cost(found, lines), 2, "찾은 답에는 드는 돈 줄이 있음")
		eq(UiAiPanel.plan_cost({"ok": false, "reason": "no_gain"}, ["가", "나", "다"]), -1, "못 찾은 답에는 없음")
		eq(Array(_sentences(on_row, "두루미")), ["숲 2칸을 논으로, 풀밭 1칸을 습지로 바꾸면 '보통'으로 올라요.", "돈이 9 들어요."], "찾은 답은 한 문장과 드는 돈")
		var cost: Label = on_row.find_child("PlanCost", true, false)
		ok(cost != null and cost.is_visible_in_tree(), "드는 돈이 밖에 보임")
		# "자세히": 눌린 꼴의 안쪽 여백을 빼고도 글이 다 들어감(여백이 눌린 꼴에만 있어 "자세"로 잘렸음). 손을 뗀 뒤에 올려놓은 꼴(흰 네모)이 남지 않음
		all = on_row.find_child("PlanAll", true, false)
		ok(all != null, "찾은 답의 자세히 단추")
		if all != null:
			var tw := all.get_theme_font("font").get_string_size(all.text, HORIZONTAL_ALIGNMENT_LEFT, -1, all.get_theme_font_size("font_size")).x
			for mode in ["normal", "hover", "pressed"]:
				var sb := all.get_theme_stylebox(mode)
				var room := all.size.x - sb.get_margin(SIDE_LEFT) - sb.get_margin(SIDE_RIGHT)
				ok(room >= tw - 0.5, "자세히의 글이 %s 꼴에서 다 들어감: 자리 %.1f, 글 %.1f" % [mode, room, tw])
			ok(all.get_theme_stylebox("hover") is StyleBoxEmpty, "손가락 화면에서는 올려놓은 꼴이 비어 있음")
			ok(not (all.get_theme_stylebox("pressed") is StyleBoxEmpty), "누르는 동안의 꼴은 그대로")
			all.pressed.emit()
			await frames(2)
			eq(_tip_texts().size(), lines.size(), "찾은 답도 자세히를 누르면 모든 줄(드는 돈 포함)")
			ui.ai.close_tip()
	# 근거 창: 조건 글, 근거, 방향은 문헌 숫자는 게임 값, 출처, 그리고 상자 밖으로 보낸 글
	ui.ai.open_basis("crane")
	await frames(8)
	var bz: Control = ui.ai.basis
	var nl: Label = bz.find_child("NeedLine", true, false)
	ok(nl != null and UiKit.plain(nl.text).replace(UiKit.WJ, "").contains("볏짚 남긴 논 5칸"), "근거 창의 조건 글")
	var nn: Label = bz.find_child("NeedNote", true, false)
	ok(nn != null and UiKit.plain(nn.text).replace(UiKit.WJ, "").contains("방향은 연구"), "까닭 창에 방향은 연구, 숫자는 게임 값")
	ok(bz.find_child("NeedSource", true, false) != null, "근거 창의 출처")
	ok(bz.find_child("ComfortNote", true, false) != null, "근거 창에 막대의 뜻")
	ok(bz.find_child("PlanNoteBasis", true, false) != null, "근거 창에 계획의 설명")
	await _done()
	return true


func test_글_꼴은_1_0_그대로() -> bool:
	await _boot(UiLayout.PHONE, Vector2i(1200, 540), false, false)
	await _unmet()
	Game.state.comfort.crane = 80
	ui.ai._pick("crane")
	await _wait_busy()
	var on_row := _row("crane")
	ok(on_row.find_child("ComfortCap", true, false) != null, "막대의 뜻 한 줄이 그대로")
	ok(on_row.find_child("PlanNote", true, false) != null, "계획의 설명 세 줄이 그대로")
	ok(on_row.find_child("PlanAll", true, false) == null, "자세히 단추는 없음")
	ui.ai.open_basis("crane")
	await frames(8)
	ok(ui.ai.basis.find_child("ComfortNote", true, false) == null and ui.ai.basis.find_child("PlanNoteBasis", true, false) == null, "근거 창도 그대로")
	await _done()
	return true


func test_냇가의_기호와_문장_하나() -> bool:
	eq(UiAiPanel.first_sentence("물가 숲이 모자라요. (수달이 숨는다) 마을이 많아 꺼려요."), "물가 숲이 모자라요.", "여러 문장이면 첫 문장")
	eq(UiAiPanel.first_sentence("이런 땅은 본 적이 없어요."), "이런 땅은 본 적이 없어요.", "한 문장이면 그대로")
	await _boot(UiLayout.PHONE, Vector2i(1200, 540), true, true)
	var S: Dictionary = Game.state
	S.z.stream.open = true
	Game.sim.set_zone("stream")
	var by: Dictionary = Sim.settle_data().by
	var ids := ["eoreumchi", "gamdol", "otter"]
	for id in ids:
		S.met[id] = 1
		S.rec[id] = 2
		S.comfort[id] = 80
	S.z.stream.items = {}
	ui.state.sel_sp = ""
	ui.relayout()
	await frames(4)
	for id in ids:
		var p := _pips(id)
		ok(p != null, str(id) + ": 냇가의 어려운 발길 줄에 조건 기호")
		if p != null:
			eq([p.need, p.day], [int(by[id].need), false], str(id) + ": 칸 수는 자료대로")
			var nd: Dictionary = Game.sim.settle_need(id)
			eq(p.filled(), mini(int(nd.have), int(nd.need)), str(id) + ": 찬 칸은 지금 값만큼")
	for sp in GameUi.shown_species("stream"):
		if not by.has(sp.id):
			ok(_need(sp.id) == null, str(sp.name) + ": 조건이 없는 줄에는 기호가 없음")
		var row := _row(sp.id)
		if row != null:
			eq(Array(_sentences(row, str(sp.name))), [], str(sp.name) + ": 고르지 않은 줄에는 문장이 없음")
	for id in ids:
		ui.ai._pick(id)
		await _wait_busy()
		var st := _sentences(_row(id), str(Game.content.sp[id].name))
		ok(st.size() <= 1, str(id) + ": 고른 줄의 문장은 하나까지 " + str(st))
		if st.size() == 1:
			eq(st[0], UiAiPanel.first_sentence(st[0]), str(id) + ": 그 글은 한 문장")
		ui.ai._pick(id)
		await frames(3)
	await _done()
	return true


## 편안함은 다 찼고 조건만 남은 이웃: "돌봄을 놓아 보세요"를 내지 않음(편안함은 이미 100이라 돌봄으로는 안 됨)
func _only_need_left(compact: bool) -> void:
	await _boot(UiLayout.PHONE, Vector2i(1200, 540), true, compact)
	var S: Dictionary = Game.state
	S.z.stream.open = true
	Game.sim.set_zone("stream")
	S.money = 600
	for id in ["eoreumchi", "gamdol", "otter"]:
		S.met[id] = 1
		S.rec[id] = 2
	S.comfort.gamdol = 100
	Game.sim.apply("stream", "-3,0", {"t": "tile", "id": "riffle"})
	Game.sim.apply("stream", "2,0", {"t": "tile", "id": "riffle"})
	var nd: Dictionary = Game.sim.settle_need("gamdol")
	ok(bool(nd.wait), "감돌고기: 편안함 100, 조건 %s/%s" % [str(nd.have), str(nd.need)])
	ui.state.sel_sp = ""
	ui.relayout()
	await frames(4)
	ui.ai._pick("gamdol")
	await _wait_busy()
	var row := _row("gamdol")
	var st := _sentences(row, str(Game.content.sp.gamdol.name))
	for t in st:
		ok(not t.contains("돌봄"), "조건만 남았으면 돌봄을 권하지 않음: " + t)
	var say := row.find_child("NeedSay", true, false) as Label
	if compact:
		eq(Array(st), [], "글 줄인 꼴: 문장 없이 기호가 말함")
		ok(say == null, "글 줄인 꼴: 조건 글은 기호를 눌러야 나옴")
		ok(_pips("gamdol") != null, "글 줄인 꼴: 조건 기호는 있음")
	else:
		ok(say != null, "글 꼴: 조건을 한 줄로 말함")
		if say != null:
			eq(UiKit.plain(say.text).replace(UiKit.WJ, "").strip_edges(), "깃들려면 " + UiAiNeed.line(nd), "글 꼴: 깃들려면 무엇이 얼마")
	await _done()


func test_조건만_남으면_돌봄을_권하지_않음() -> bool:
	await _only_need_left(true)
	await _only_need_left(false)
	return true
