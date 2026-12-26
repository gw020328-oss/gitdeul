class_name UiYearEnd
extends UiSheet
## 한 해의 끝(웹 판 GD.on('yearEnd')). 이번 해의 기록, 이름을 지은 자리, 모은 돈과 수확, 다음 해로.
## 맨 위에 구역의 처음 모습과 지금 모습을 나란히 둠(GD-46 한 해의 변화). 처음 모습은 Game.first_board, 그림은 ZoneShot.shoot_boards.
## 첫 판은 한 구역이라 구역 칸은 뺌. Bus.year_end(summary) 가 오면 엶.

var summary: Dictionary = {}
## 이번 창의 두 판({} 면 없음)과 찍은 그림(없으면 납작한 판)
var _first := {}
var _now := {}
var _pics := {}


func _init() -> void:
	closable = false
	compact = true
	compact_w = 0.5


func title() -> String:
	return Num.js_str(summary.get("year", Game.state.year)) + "해째가 끝났어요"


func show_summary(sum: Dictionary) -> void:
	summary = sum
	var zid := str(Game.state.zone)
	var Z: Dictionary = Game.state.z[zid]
	_first = Game.first_board(zid)
	_now = {"rings": Z.rings, "tiles": Z.tiles, "items": Z.items, "decor": Z.decor, "done": Z.get("done", false)}
	_pics = {}
	open()
	_shoot(zid)


## 두 모습을 찍어 바꿔 끼움. 화면 없는 실행이나 못 찍은 때에는 납작한 판이 그대로 남음
func _shoot(zid: String) -> void:
	var boards := [_now]
	if not _first.is_empty():
		# 처음에는 완성의 솟대도 없음
		boards.append(_first.merged({"done": false}))
	var shots: Array = await ZoneShot.shoot_boards(ui, zid, boards)
	if not is_inside_tree() or shots.is_empty():
		return
	_pics = {"now": shots[0]}
	if shots.size() > 1:
		_pics.first = shots[1]
	for k in _pics:
		var art: UiMap.ZoneArt = find_child("Art_" + k, true, false)
		if art != null:
			art.pic = _pics[k]
			art.queue_redraw()


## 처음과 지금 한 줄
func _pair() -> Control:
	var row := UiKit.hbox(float(m.gap))
	row.name = "Change"
	# 높이는 창의 너비에서 바로 정함. 제 너비를 따라 바꾸면 굴림 막대가 생겼다 없어지며 끝없이 다시 잡힘
	var vp := get_viewport_rect().size
	var w := vp.x * (compact_w + (0.08 if ui.is_phone() else 0.0)) - float(m.pad) * 2.0 - float(m.gap)
	var h := roundf(minf(w * 0.5 * ZoneShot.PAIR.y / ZoneShot.PAIR.x, vp.y * 0.3))
	for k in ["first", "now"]:
		var board: Dictionary = _first if k == "first" else _now
		var col := UiKit.vbox(float(m.gap) * 0.3)
		col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var box := MarginContainer.new()
		box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		box.custom_minimum_size.y = h
		if board.is_empty():
			var p := PanelContainer.new()
			p.name = "NoFirst"
			p.theme_type_variation = "Card"
			var l := UiKit.label("처음 모습이 없어요", "Small")
			l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			p.add_child(l)
			box.add_child(p)
		else:
			var art := UiMap.ZoneArt.new()
			art.name = "Art_" + k
			art.ui = ui
			art.zone = str(Game.state.zone)
			art.own = true
			art.board = board
			art.pic = _pics.get(k)
			box.add_child(art)
		col.add_child(box)
		var cap := UiKit.label("처음" if k == "first" else "지금", "")
		cap.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		col.add_child(cap)
		row.add_child(col)
	return row


func _fill(b: VBoxContainer) -> void:
	b.add_child(_pair())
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
