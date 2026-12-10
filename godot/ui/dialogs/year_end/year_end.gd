class_name UiYearEnd
extends UiSheet
## 한 해의 끝(웹 판 GD.on('yearEnd')). 이번 해의 기록, 이름을 지은 자리, 모은 돈과 수확, 다음 해로.
## 첫 판은 한 구역이라 구역 칸은 뺌. Bus.year_end(summary) 가 오면 엶.

var summary: Dictionary = {}


func _init() -> void:
	closable = false
	compact = true
	compact_w = 0.5


func title() -> String:
	return Num.js_str(summary.get("year", Game.state.year)) + "해째가 끝났어요"


func show_summary(sum: Dictionary) -> void:
	summary = sum
	open()


func _fill(b: VBoxContainer) -> void:
	b.add_child(UiKit.para("철새와 여름새가 떠났어요. 이번 해의 기록이에요.", ""))
	var g := GridContainer.new()
	g.name = "Rows"
	g.columns = 3
	g.add_theme_constant_override("h_separation", int(m.gap) * 2)
	g.add_theme_constant_override("v_separation", int(m.gap) / 2)
	b.add_child(g)
	var shown := GameUi.shown_zone_ids()
	var rows: Array = (summary.get("rows", []) as Array).filter(func(r): return str(r.get("zone", "field")) in shown)
	if rows.is_empty():
		g.add_child(UiKit.label("아직 만난 이웃이 없어요", ""))
		g.add_child(Control.new())
		g.add_child(Control.new())
	for r in rows:
		var sp: Dictionary = Game.content.sp[r.sp]
		g.add_child(UiKit.label(str(sp.name), ""))
		var st := int(r.get("stage", 0))
		var rec := int(float(r.get("rec", 0)) if r.get("rec") != null else 0)
		var h := UiKit.hbox(float(m.gap) * 0.4)
		if st > 0:
			h.add_child(UiKit.Stage.new(st, "done" if rec >= st else "due", float(m.stg)))
			h.add_child(UiKit.label(str(Game.content.words.STG[st]), "Small"))
		else:
			h.add_child(UiKit.label("오지 않음", "Small"))
		g.add_child(h)
		var h2 := UiKit.hbox(2)
		for i in [1, 2, 3]:
			h2.add_child(UiKit.Stage.new(i, "done" if rec >= i else ("due" if st >= i else "off"), float(m.stg) * 0.8))
		g.add_child(h2)
	var names: Array = summary.get("names", [])
	if names.size() > 0:
		b.add_child(UiKit.para("이름을 지은 자리: " + ", ".join(PackedStringArray(names.map(func(n): return str(n.name)))), ""))
	var mh := UiKit.hbox(float(m.gap) * 0.5)
	mh.add_child(UiKit.label("모은 돈 " + Num.js_str(summary.get("money", 0)) + " · 수확 수입 +" + Num.js_str(summary.get("crop", 0)), ""))
	mh.add_child(UiKit.stamp("game", m))
	b.add_child(mh)
	b.add_child(UiKit.para("깃들었던 이웃은 땅이 머물 만하게 남아 있으면 다음 해 첫 며칠 안에 돌아와요. 돌아올 가능성도 예보가 알려 줘요. 도감의 기록과 자리의 이름은 그대로 남아요.", "Small"))


func buttons() -> Array:
	var b := make_button("다음 해로", _next, true)
	b.name = "NextYear"
	return [b]


func _next() -> void:
	close()
	var crop = Game.sim.new_year()
	Bus.toast.emit("새 해가 왔어요", "수확으로 돈 +" + Num.js_str(crop) + ". 작은 벌이도 새로 할 수 있어요.", 7000)
	Bus.ui.emit()
