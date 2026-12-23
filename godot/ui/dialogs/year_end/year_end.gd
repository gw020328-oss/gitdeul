class_name UiYearEnd
extends UiSheet
## 한 해의 끝(웹 판 GD.on('yearEnd')). 이번 해의 기록, 이름을 지은 자리, 모은 돈과 수확, 다음 해로.
## 맨 위에 구역의 처음 모습과 지금 모습을 테이프로 붙인 사진처럼 나란히 두고, 아래에 수첩 기록과 셈, 붓 자국 단추를 둠.
## 첫 판은 한 구역이라 구역 칸은 뺌. Bus.year_end(summary) 가 오면 엶.

var summary: Dictionary = {}
## 이번 창의 두 판({} 면 없음)과 찍은 그림(없으면 납작한 판)
var _first := {}
var _now := {}
var _pics := {}


func _init() -> void:
	closable = false
	compact = true
	compact_w = 0.54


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


## 처음과 지금 한 줄(테이프로 붙인 사진 두 장 + 손글씨 캡션, 별도 테두리 없음)
func _pair() -> Control:
	var row := UiKit.hbox(float(m.gap) * 1.4)
	row.name = "Change"
	# 높이는 창의 너비에서 바로 정함. 제 너비를 따라 바꾸면 굴림 막대가 생겼다 없어지며 끝없이 다시 잡힘
	var vp := get_viewport_rect().size
	var w := vp.x * (compact_w + (0.08 if ui.is_phone() else 0.0)) - float(m.pad) * 2.0 - float(m.gap) * 1.4
	var h := roundf(minf(w * 0.5 * ZoneShot.PAIR.y / ZoneShot.PAIR.x, vp.y * 0.28))
	for ki in 2:
		var k := "first" if ki == 0 else "now"
		var board: Dictionary = _first if k == "first" else _now
		var col := UiKit.vbox(float(m.gap) * 0.3)
		col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var frame := Control.new()
		frame.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		frame.custom_minimum_size.y = h
		frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
		if board.is_empty():
			var p := PanelContainer.new()
			p.name = "NoFirst"
			p.theme_type_variation = "Card"
			p.set_anchors_preset(Control.PRESET_FULL_RECT)
			var l := UiKit.label("처음 모습이 없어요", "Small")
			l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			p.add_child(l)
			frame.add_child(p)
		else:
			var art := UiMap.ZoneArt.new()
			art.name = "Art_" + k
			art.ui = ui
			art.zone = str(Game.state.zone)
			art.own = true
			art.board = board
			art.pic = _pics.get(k)
			art.set_anchors_preset(Control.PRESET_FULL_RECT)
			frame.add_child(art)
		# 사진 위 가장자리에 살짝 비스듬히 붙인 마스킹 테이프 조각만(테두리 없음)
		var tape := PhotoTape.new(-0.07 if ki == 0 else 0.06)
		tape.set_anchors_preset(Control.PRESET_FULL_RECT)
		frame.add_child(tape)
		col.add_child(frame)
		var cap := UiKit.label("처음" if k == "first" else "지금", "Note", NotebookTheme.C.ink_2)
		cap.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		col.add_child(cap)
		row.add_child(col)
	return row


func _fill(b: VBoxContainer) -> void:
	b.add_child(RuleLine.new(true, 6.0))
	b.add_child(_pair())
	b.add_child(RuleLine.new(false, 6.0))
	var g := GridContainer.new()
	g.name = "Rows"
	g.columns = 3
	g.add_theme_constant_override("h_separation", int(m.gap) * 2)
	g.add_theme_constant_override("v_separation", int(m.gap) / 2)
	b.add_child(g)
	var shown := GameUi.shown_zone_ids()
	var rows: Array = (summary.get("rows", []) as Array).filter(func(r): return str(r.get("zone", "field")) in shown)
	if rows.is_empty():
		g.add_child(UiKit.label("아직 만난 이웃이 없어요", "Small", NotebookTheme.C.ink_2))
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
		b.add_child(UiKit.para("이름을 지은 자리: " + ", ".join(PackedStringArray(names.map(func(n): return str(n.name)))), "Small"))
	b.add_child(RuleLine.new(false, 6.0))
	var mh := UiKit.hbox(float(m.gap) * 0.6)
	var ic := UiKit.icon("coin", float(m.icon) * 0.85, NotebookTheme.C.coin)
	ic.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	mh.add_child(ic)
	mh.add_child(UiKit.label("모은 돈 " + Num.js_str(summary.get("money", 0)), "Title"))
	mh.add_child(UiKit.label("· 수확 수입 +" + Num.js_str(summary.get("crop", 0)), "Small", NotebookTheme.C.ink_2))
	mh.add_child(_basis_mark("game"))
	b.add_child(mh)
	b.add_child(UiKit.para("깃들었던 이웃은 땅이 머물 만하게 남아 있으면 다음 해 첫 며칠 안에 돌아와요. 도감의 기록과 자리의 이름은 그대로 남아요.", "Small"))


## 네모 테두리 없는 기울어진 잉크 밑줄 꼬리표
func _basis_mark(kind: String) -> Control:
	var words: Dictionary = Game.content.words.get("BASIS", {}) if Game.content != null else {}
	var col: Color = NotebookTheme.C.b_game
	var wrap := MarginContainer.new()
	wrap.add_theme_constant_override("margin_left", 4)
	wrap.add_theme_constant_override("margin_right", 4)
	wrap.add_theme_constant_override("margin_bottom", 4)
	wrap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	wrap.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	wrap.add_child(UiKit.label(str(words.get(kind, kind)), "Small", col))
	var ul := InkUnderline.new(col)
	ul.set_anchors_preset(Control.PRESET_FULL_RECT)
	ul.show_behind_parent = true
	wrap.add_child(ul)
	wrap.rotation_degrees = NotebookTheme.TILT
	return wrap


## 꽉 찬 초록 네모 대신 초록 붓 자국 + 이중 잉크 밑줄 단추
func buttons() -> Array:
	var b := UiKit.button("다음 해로", "", m, "Flat")
	b.name = "NextYear"
	b.custom_minimum_size.x = maxf(float(m.btn) * 2.6, b.custom_minimum_size.x)
	var empty := StyleBoxEmpty.new()
	empty.content_margin_left = float(m.gap) * 1.2
	empty.content_margin_right = float(m.gap) * 1.2
	empty.content_margin_top = float(m.gap) * 0.35
	empty.content_margin_bottom = float(m.gap) * 0.35
	for st in ["normal", "hover", "pressed", "disabled", "focus", "hover_pressed"]:
		b.add_theme_stylebox_override(st, empty)
	for k in ["font_color", "font_hover_color", "font_pressed_color", "font_hover_pressed_color", "font_focus_color"]:
		b.add_theme_color_override(k, NotebookTheme.C.accent_edge)
	b.add_theme_font_override("font", NotebookTheme.font("title"))
	var bg := BrushNextBg.new()
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.show_behind_parent = true
	b.add_child(bg)
	b.mouse_entered.connect(func():
		bg.hovered = true
		bg.queue_redraw())
	b.mouse_exited.connect(func():
		bg.hovered = false
		bg.queue_redraw())
	b.pressed.connect(_next)
	return [b]


func _next() -> void:
	close()
	var crop = Game.sim.new_year()
	Bus.toast.emit("새 해가 왔어요", "수확으로 돈 +" + Num.js_str(crop) + ". 작은 벌이도 새로 할 수 있어요.", 7000)
	Bus.ui.emit()


## 강조 단추 뒤의 초록 붓 자국 + 이중 잉크 밑줄
class BrushNextBg:
	extends Control
	var hovered := false

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var w := size.x
		var h := size.y
		var C := NotebookTheme.C
		var pad_y := h * 0.12
		var pad_x := w * 0.04
		var pts := PackedVector2Array([
			Vector2(pad_x + 4.0, pad_y + 2.0),
			Vector2(w * 0.34, pad_y - 1.0),
			Vector2(w * 0.72, pad_y + 1.0),
			Vector2(w - pad_x, pad_y + 3.0),
			Vector2(w - pad_x - 3.0, h * 0.52),
			Vector2(w - pad_x - 6.0, h - pad_y - 1.0),
			Vector2(w * 0.64, h - pad_y + 1.0),
			Vector2(w * 0.28, h - pad_y - 1.5),
			Vector2(pad_x, h - pad_y - 3.0),
			Vector2(pad_x + 2.0, h * 0.48),
		])
		draw_colored_polygon(pts, Color(C.lv_high_bg, 0.92 if hovered else 0.78))
		var y := h - maxf(6.0, h * 0.14)
		draw_line(Vector2(w * 0.08, y), Vector2(w * 0.92, y - 1.2), C.accent, maxf(2.4, h * 0.042), true)
		draw_line(Vector2(w * 0.16, y + 3.4), Vector2(w * 0.86, y + 2.4), Color(C.accent, 0.5), maxf(1.2, h * 0.02), true)


## 글자 아래의 기울어진 잉크 밑줄
class InkUnderline:
	extends Control
	var col := Color.BLACK

	func _init(c: Color = Color.BLACK) -> void:
		col = c
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var w := size.x
		var h := size.y
		draw_line(Vector2(1.0, h - 2.0), Vector2(w - 1.0, h - 2.6), Color(col, 0.85), 1.8, true)
		draw_line(Vector2(4.0, h + 0.5), Vector2(w - 4.0, h), Color(col, 0.4), 1.0, true)


## 사진 위 가장자리의 마스킹 테이프 조각(테두리 없음)
class PhotoTape:
	extends Control
	var tilt := 0.0

	func _init(ang: float = 0.0) -> void:
		tilt = ang
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var w := size.x
		var h := size.y
		var tc := Vector2(w * 0.5, 4.0)
		var hw := minf(w * 0.16, 44.0)
		var hh := minf(h * 0.08, 12.0)
		var pts := PackedVector2Array()
		for p in [Vector2(-hw, -hh), Vector2(hw, -hh), Vector2(hw, hh), Vector2(-hw, hh)]:
			pts.append(tc + (p as Vector2).rotated(tilt))
		draw_colored_polygon(pts, NotebookTheme.C.tape)


## 수첩의 연필 가로줄
class RuleLine:
	extends Control
	var double_line := false

	func _init(dbl: bool = false, h: float = 6.0) -> void:
		double_line = dbl
		custom_minimum_size = Vector2(0.0, h)
		size_flags_horizontal = Control.SIZE_EXPAND_FILL
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var w := size.x
		var y := size.y * 0.5
		if double_line:
			draw_line(Vector2(0.0, y - 1.5), Vector2(w, y - 1.2), Color(NotebookTheme.C.ink_2, 0.42), 1.5, true)
			draw_line(Vector2(2.0, y + 2.0), Vector2(w - 2.0, y + 1.8), Color(NotebookTheme.C.line, 0.8), 1.0, true)
		else:
			draw_line(Vector2(0.0, y), Vector2(w, y), Color(NotebookTheme.C.line, 0.55), 1.0, true)
