extends TestCase
## AI 판단 창에서 같은 말이 두 번 나오지 않음(12월 8일 폰 시험: 바닷가 달랑게, 점박이물범).
## 까닭 한 줄(Why)이 "모래가 모자라요. ..."인데 그 아래 설명이 "달랑게: 모래가 모자라요. ... 모래를 늘리면 농게가 꺼려요. ..."로 또 나왔음.
## 겹치는 앞부분은 한 번만, 남은 말(절충)은 그대로.
## 12월 11일(3차 회의 민영): 까닭과 설명은 근거 창으로 옮겼으니 근거 창에서 봄. 상자의 고른 줄에는 같은 뜻이 한 번만(이름 줄의 기호와 한 문장)

var main: Node
var ui: GameUi
var _size0: Vector2i


func _boot() -> void:
	_size0 = tree.root.size
	UiLayout.override_kind = UiLayout.PHONE
	main = add_node((load("res://main.tscn") as PackedScene).instantiate())
	ui = main.get_node("UI")
	await frames(2)
	Game.new_game("", "")
	Game.state.tut = {"done": true, "step": 0}
	for zid in ["stream", "forest", "coast"]:
		Game.state.z[zid].open = true
	Game.set_mode(Game.MODE_TEND)
	tree.root.size = Vector2i(1200, 540)
	ui.state.ai_open = true
	ui.relayout()
	await frames(2)


func _done() -> void:
	UiLayout.override_kind = ""
	tree.root.size = _size0
	Game.sim.paused = false
	main.queue_free()
	await frames(2)


func _texts(c: Control) -> PackedStringArray:
	var out := PackedStringArray()
	if c == null:
		return out
	for l in c.find_children("*", "Label", true, false):
		if (l as Label).is_visible_in_tree():
			out.append(UiKit.plain((l as Label).text).replace(UiKit.WJ, ""))
	return out


func test_까닭_한_줄이_두_번_나오지_않음() -> bool:
	await _boot()
	var checked := 0
	var trade := 0
	for zid in ["coast", "stream", "field"]:
		Game.sim.set_zone(zid)
		ui.refresh()
		await frames(2)
		for sp in GameUi.shown_species(zid):
			ui.state.sel_sp = ""
			ui.ai._pick(sp.id)
			for i in 300:
				await frames(1)
				if ui.ai.find_child("Busy", true, false) == null:
					break
			await frames(3)
			var row: Control = ui.ai.find_child("Row_" + sp.id, true, false)
			if row == null:
				continue
			# 상자의 줄: 올 가능성과 머묾의 낱말, 기여표, 까닭(귀띔이 있을 때), 모름의 뒷말은 없음
			var rt := "\n".join(_texts(row))
			ok(not rt.contains("올 가능성") and not rt.contains("머묾 "), zid + " " + str(sp.name) + ": 상자에 가능성 낱말이 없음\n" + rt)
			for nm in ["Contrib", "Why", "Unknown", "Tradeoff", "Explain", "More"]:
				ok(row.find_child(nm, true, false) == null, zid + " " + str(sp.name) + ": 상자에 " + nm + "이 없음")
			ui.ai.open_basis(sp.id)
			await frames(3)
			var bs: Control = ui.ai.basis.find_child("BasisSp", true, false)
			var why_l: Label = bs.find_child("Why", true, false) if bs != null else null
			if why_l == null:
				ui.ai.basis.close()
				continue
			var why := UiKit.plain(why_l.text).replace(UiKit.WJ, "").strip_edges()
			if why.length() < 6:
				ui.ai.basis.close()
				continue
			var lines := _texts(bs)
			var n := 0
			for l in lines:
				if l.contains(why):
					n += 1
			eq(n, 1, zid + " " + str(sp.name) + ": 까닭 한 줄은 근거 창에 한 번만 (" + why + ")\n" + "\n".join(lines))
			checked += 1
			var ex: Label = bs.find_child("Explain", true, false)
			if ex != null and UiKit.plain(ex.text).contains("늘리"):
				ok(not UiKit.plain(ex.text).contains("다 들어줄 수는 없어요"), zid + " " + str(sp.name) + ": 절충 말은 고민 줄에만")
				trade += 1
				ok(not UiKit.plain(ex.text).replace(UiKit.WJ, "").begins_with(str(sp.name) + ":"), zid + " " + str(sp.name) + ": 남은 말은 이름 머리 없이")
			ui.ai.basis.close()
			await frames(1)
	ok(checked >= 6, "살펴본 줄 " + str(checked))
	ok(trade >= 1, "절충 말이 남은 줄을 지남 " + str(trade))
	await _done()
	return true


func test_겹치는_앞부분만_뺌() -> bool:
	eq(UiAiPanel._without_why("달랑게: 모래가 모자라요. 펄이 많아 꺼려요. 모래를 늘리면 농게가 꺼려요.", "달랑게", "모래가 모자라요. 펄이 많아 꺼려요."), "모래를 늘리면 농게가 꺼려요.", "절충만 남음")
	eq(UiAiPanel._without_why("달랑게: 모래가 모자라요.", "달랑게", "모래가 모자라요."), "", "다 겹치면 빈 말")
	eq(UiAiPanel._without_why("습지를 2칸 더 두면 '보통'", "황새", "습지가 더 있으면 좋아요."), "습지를 2칸 더 두면 '보통'", "겹치지 않으면 그대로")
	return true
