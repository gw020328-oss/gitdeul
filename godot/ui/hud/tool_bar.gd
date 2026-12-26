class_name UiToolBar
extends PanelContainer
## 가꾸는 화면의 도구 칸(웹 판 #pal). 아래 가운데.
## 갈래 셋(칸, 돌봄, 벌이)과 그 갈래의 칩, 되돌리기. 칩을 누르면 가꾸는 화면(G3)이 그 도구를 듦. 다시 누르면 내려놓음.
## 폰은 칩에 이름만, PC는 개수를 작게 붙이고 마우스를 올리면 풀이. 꾸밈은 첫 판에서 뺌.
## 칩마다 한 번에 드는 돈을 숫자와 동전 기호로 붙임(폰, PC 모두. 고르기 전에 값이 보이게). 칠하는 동안과 칠한 뒤에는 되돌리기 옆에 이번 붓에 쓴 돈.
## 왼쪽 끝의 '접기'를 누르면 띠가 단추 하나(Fold)로 줄고, 든 도구 이름만 작게 남음. 다시 누르면 펴짐(GameUi.set_bars_folded).

const MARK_K := 1.05  # 칸 기호의 크기(배치의 icon 의 배)
const C_POOR := Color("9a3b2c")
## 갈래 단추의 풀이(무엇을 하는 갈래인지)
const TAB_TIPS := {
	"tile": "칸: 땅의 종류를 바꿔요. 이웃마다 좋아하는 땅이 달라요.",
	"care": "돌봄: 칸에 놓는 물건(물꼬, 푯말 같은 것). 종류마다 하나만 놓아도 이 구역 이웃 모두가 날마다 더 편안해져요.",
	"earn": "벌이: 돈 되는 칸을 짓거나 작은 벌이를 해요. 대신 이웃의 먹이터가 줄어요.",
	"decor": "꾸밈: 보호구역을 내 손으로 꾸며요. " + DECOR_TOLD,
}
## 꾸밈 갈래의 풀이(처음 열 때 알림, 갈래 단추 풀이)
const DECOR_TOLD := "이웃을 돕는 꾸밈(초록)은 가까이 머무는 이웃을 조금 더 편안하게 해요. 나머지 꾸밈(갈색)은 보기만 좋아요. 이웃의 예보와는 상관이 없어요."
const C_HABITAT := Color("7c9a58")
const C_DECOR := Color("b08a5e")
static var _decor_told := false
const CARE_TOLD := "칸에 놓는 물건이에요. 종류마다 하나만 놓아도 이 구역 이웃 모두가 날마다 더 편안해져요. 도구를 고르면 하는 일과 놓을 곳이 떠요."
## 이번에 켠 뒤로 돌봄 풀이를 띄웠는가
static var _care_told := false
## "글 줄인 화면" 스위치. 1.1부터 기본으로 켬(GD-67). 켜면 칸 칩 아래에 아이콘 한 줄(UiTileIcons)이 붙고 칸의 문장은 한 겹 뒤로 감.
## 끄는 길: 실행할 때 -- --full-ui (글을 다 보이던 1.0의 화면). 시험은 이 값을 바꿔 봄
static var compact := true
const TABS := [["tile", "칸", "hex"], ["care", "돌봄", "sprout"], ["earn", "벌이", "coin"], ["decor", "꾸밈", "flower"]]

var ui: GameUi
var m: Dictionary
var chips: HBoxContainer
var scroll: ScrollContainer
var undo_btn: Button
var info: Label
var fold_btn: Button
var _mg: Rect2
## 띠를 알아보게 하는 테두리가 뜬 뒤의 초. 0보다 작으면 없음
var _nudge_t := -1.0
## 비면 띠 전체, 아니면 이 이름의 칩만(flash)
var _nudge_at := ""
const NUDGE := 0.8


func setup(u: GameUi, metrics: Dictionary, mg: Rect2) -> void:
	ui = u
	m = metrics
	_mg = mg
	name = "ToolBar"
	theme_type_variation = "Card"
	# GD-46: 네모 판 대신 넓은 붓으로 한 번 그은 자국
	var sb := UiShape.brush(m, Color(NotebookTheme.C.paper, 0.93), 71)
	sb.cap_k = 0.24
	sb.content_margin_left = float(m.gap) * 1.1
	sb.content_margin_right = float(m.gap) * 1.1
	sb.content_margin_top = float(m.gap) * 0.7
	sb.content_margin_bottom = float(m.gap) * 0.7
	sb.grow = Vector2(0.0, float(m.gap) * 0.3)
	add_theme_stylebox_override("panel", sb)
	mouse_filter = Control.MOUSE_FILTER_STOP


## 도구를 안 들고 땅을 눌렀을 때 띠 둘레에 옅은 테두리가 한 번 천천히 떴다 사라짐(글 없음, 깜빡이지 않음).
## 떠 있는 동안 또 누르면 처음부터 다시 하지 않음(번쩍이지 않게)
func nudge() -> void:
	if not is_visible_in_tree() or _nudge_t >= 0.0:
		return
	_nudge_at = ""
	_nudge_t = 0.0
	queue_redraw()


## 칩 하나를 한 번 반짝임(길잡이가 도구를 바꿔 들었을 때)
func flash(chip_name: String) -> void:
	_nudge_at = chip_name
	_nudge_t = 0.0
	queue_redraw()


func _process(dt: float) -> void:
	if _nudge_t < 0.0:
		return
	_nudge_t += dt
	if _nudge_t >= NUDGE:
		_nudge_t = -1.0
	queue_redraw()


func _draw() -> void:
	if _nudge_t < 0.0:
		return
	var k := sin(PI * clampf(_nudge_t / NUDGE, 0.0, 1.0))
	var sb := StyleBoxFlat.new()
	sb.draw_center = false
	sb.set_corner_radius_all(int(float(m.radius) * 1.6))
	sb.set_border_width_all(maxi(2, int(float(m.border) * 3.0)))
	sb.border_color = Color(NotebookTheme.C.accent, 0.8 * k)
	var r := Rect2(Vector2.ZERO, size)
	if _nudge_at != "":
		var c := find_child(_nudge_at, true, false) as Control
		if c == null:
			return
		r = get_global_transform().affine_inverse() * c.get_global_rect()
	draw_style_box(sb, r.grow(float(m.gap) * 0.45))


func _tend() -> Node:
	return ui.tend_node()


func _tool() -> Dictionary:
	var t = _tend()
	if t == null:
		return {}
	return t.tool if t.get("tool") is Dictionary else {}


## 도구를 듦(AI 패널의 귀띔 칩도 부름). 같은 것을 다시 고르면 내려놓음
func pick(tool: Dictionary) -> void:
	var t = _tend()
	if t == null:
		return
	var cur := _tool()
	var same: bool = cur.get("t") == tool.get("t") and cur.get("id") == tool.get("id")
	# 가꾸는 화면(G3)의 set_tool_dict 하나로 듦. 무리 테두리와 손끝 칸이 따라옴
	t.set_tool_dict({} if same else tool.duplicate())
	# 돌봄 도구를 들면 풀이를 알림으로 띄움(폰은 마우스를 올려 보는 풀이가 없음). 네 구역의 돌봄 도구 모두
	if not same and str(tool.get("t", "")) == "item":
		Bus.toast.emit(TendText.item_head(ui.zone_id(), str(tool.get("id", ""))), TendText.item_desc(ui.zone_id(), str(tool.get("id", ""))), 0)
	if not same and str(tool.get("t", "")) == "decor":
		var dd = Game.content.zone(ui.zone_id()).get("decorBy", {}).get(str(tool.get("id", "")))
		if dd != null:
			var z: Dictionary = Game.content.zone(ui.zone_id())
			Bus.toast.emit(str(dd.name) + " · " + Game.sim.decor_where(z, dd) + "에 놓아요", Game.sim.decor_desc(dd), 0)
	if tool.t == "item":
		ui.state.tab = "care"
	elif tool.t == "decor":
		ui.state.tab = "decor"
	elif tool.t == "small" or _is_money(str(tool.get("id", ""))):
		ui.state.tab = "earn"
	else:
		ui.state.tab = "tile"
	ui.refresh()


func _is_money(id: String) -> bool:
	var z: Dictionary = Game.content.zone(ui.zone_id())
	return z.tile.has(id) and Num.truthy(z.tile[id].get("money"))


func refresh() -> void:
	for c in get_children():
		remove_child(c)
		c.queue_free()
	var phone := ui.is_phone()
	var row := UiKit.hbox(m.gap)
	add_child(row)
	if ui.bars_folded():
		_fill_folded(row)
		return
	# 첫 아침 안내가 이 띠의 단추를 가리키는 동안에는 접기 단추를 두지 않음(안내가 곧 다시 펴서 죽은 단추가 됨)
	fold_btn = null
	if not (ui.tutorial != null and ui.tutorial.points_at_bar()):
		fold_btn = UiKit.button("접기", "", m, "Flat")
		fold_btn.name = "Fold"
		fold_btn.tooltip_text = "도구 칸을 접어요. 든 도구는 그대로예요."
		fold_btn.pressed.connect(func(): ui.set_bars_folded(true))
		row.add_child(fold_btn)
		row.add_child(_sep())
	# 갈래
	var tabs := UiKit.hbox(float(m.gap) * 0.4)
	row.add_child(tabs)
	for tb in TABS:
		# 꾸밈 갈래는 놓을 것이 있는 구역에만
		if tb[0] == "decor" and Game.content.zone(ui.zone_id()).get("decor", []).is_empty():
			continue
		var b := UiKit.button("" if phone else tb[1], tb[2], m, "Flat")
		if ui.state.tab == tb[0]:
			_mark_tab(b)
		b.name = "Tab_" + tb[0]
		b.tooltip_text = TAB_TIPS.get(tb[0], tb[1])
		if phone:
			b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
			# 갈래가 넷이면(꾸밈) 폰 띠가 넘치지 않게 기호 단추를 좁힘
			if Game.content.zone(ui.zone_id()).get("decor", []).size() > 0:
				b.custom_minimum_size.x = float(m.btn) * 0.7
				b.add_theme_constant_override("icon_max_width", int(float(m.icon) * 0.8))
		var id: String = tb[0]
		b.pressed.connect(func():
			ui.state.tab = id
			# '돌봄'이 무엇인지 모르겠다는 말(3차 회의). 처음 열 때 한 번 풀어 줌
			# 해 보기가 같은 것을 짚어 줄 때는 알림을 겹치지 않음(GD-46)
			var taught: bool = ui.lessons != null and ui.lessons.covers(id)
			if id == "care" and not _care_told and not taught:
				_care_told = true
				Bus.toast.emit("돌봄 도구 · 칸에 놓는 물건", CARE_TOLD, 0)
			if id == "decor" and not _decor_told and not taught:
				_decor_told = true
				Bus.toast.emit("꾸밈 · 이웃의 예보와는 상관이 없어요", DECOR_TOLD, 0)
			Bus.pal_tab.emit(id))
		tabs.add_child(b)
	row.add_child(_sep())
	# 칩
	scroll = ScrollContainer.new()
	scroll.name = "Chips"
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	scroll.mouse_filter = Control.MOUSE_FILTER_PASS
	row.add_child(scroll)
	chips = UiKit.hbox(float(m.gap) * 0.6)
	scroll.add_child(chips)
	_fill_chips()
	row.add_child(_sep())
	# 되돌리기와 바뀐 칸 수
	var t = _tend()
	undo_btn = UiKit.button("되돌리기", "", m, "Slip")
	undo_btn.name = "Undo"
	undo_btn.tooltip_text = "마지막 붓을 되돌려요 (Ctrl+Z)"
	undo_btn.disabled = t == null or not t.can_undo()
	undo_btn.pressed.connect(func():
		var tt = _tend()
		if tt != null:
			tt.undo_last()
		ui.refresh())
	row.add_child(undo_btn)
	info = UiKit.label("", "Small")
	info.name = "Changed"
	info.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	if t != null:
		var si: Dictionary = t.stroke_info()
		if int(si.get("changed", 0)) > 0 and bool(si.get("can_undo", false)):
			info.text = str(si.changed) + "칸 바뀜"
			# 이번 붓에 쓴 돈(위 띠의 남은 돈과 헷갈리지 않게 "이번에"를 붙임)
			var sp = spent()
			if sp != null and absf(float(sp)) > 0.0:
				info.text += "\n이번에 " + Num.js_str(absf(float(sp))) + (" 씀" if float(sp) > 0.0 else " 돌려받음")
	info.visible = info.text != ""
	row.add_child(info)
	_fit()


## 접힌 띠: 단추 하나. 든 도구가 있으면 그 빛깔과 이름을 작게 보임
func _fill_folded(row: HBoxContainer) -> void:
	chips = null
	scroll = null
	undo_btn = null
	info = null
	var cur := _tool()
	var nm := tool_name(cur)
	fold_btn = UiKit.button(("펴기 · " + nm) if nm != "" else "도구 펴기", "", m, "")
	fold_btn.name = "Fold"
	fold_btn.tooltip_text = "도구 칸을 다시 펴요."
	if nm != "":
		var s := _mark(cur, _swatch(cur))
		fold_btn.add_child(s)
		fold_btn.text = _room(s) + fold_btn.text
		s.position = Vector2(float(m.gap) * 0.8, (float(m.btn) - s.custom_minimum_size.y) * 0.5)
	fold_btn.pressed.connect(func(): ui.set_bars_folded(false))
	row.add_child(fold_btn)
	set_anchors_preset(Control.PRESET_TOP_LEFT)
	reset_size()
	size = get_combined_minimum_size()
	var vp := get_viewport_rect().size
	position = Vector2((vp.x - size.x) * 0.5, vp.y - _mg.size.y - size.y)


## 든 도구의 이름(접힌 단추에 씀). 없으면 ""
func tool_name(tool: Dictionary) -> String:
	if tool.is_empty():
		return ""
	var z: Dictionary = Game.content.zone(ui.zone_id())
	var id := str(tool.get("id", ""))
	match str(tool.get("t", "")):
		"tile":
			if z.tile.has(id):
				return str(z.tile[id].name)
		"item":
			for it in z.items:
				if str(it.id) == id:
					return str(it.name)
		"small":
			var sm = z.get("earn", {}).get("small")
			if sm is Dictionary:
				return str(sm.name)
		"decor":
			var dd = z.get("decorBy", {}).get(id)
			if dd != null:
				return str(dd.name)
	return ""


func _swatch(tool: Dictionary) -> Color:
	match str(tool.get("t", "")):
		"tile":
			return ui.swatch(str(tool.id))
		"item":
			return NotebookTheme.C.coin.lightened(0.35)
	return Color("d9bf6a")


## 고른 갈래: 네모 테 대신 연필로 두른 동그라미(GD-46)
func _mark_tab(b: Button) -> void:
	for st in UiShape.STATES:
		var sb := UiShape.pencil(m, NotebookTheme.C.ink, Color(NotebookTheme.C.tape, 0.45), 51)
		if ui.is_phone():
			sb.disc = float(m.btn) * 0.74
		else:
			# PC는 기호 옆에 글이 있어 기호에만 두름
			sb.disc = float(m.btn) * 0.8
			sb.side = -1
			sb.content_margin_left = (sb.disc - float(m.icon)) * 0.5
			b.add_theme_constant_override("h_separation", int((sb.disc - float(m.icon)) * 0.5 + float(m.gap) * 0.4))
		b.add_theme_stylebox_override(st, sb)


func _sep() -> Control:
	var s := ColorRect.new()
	s.color = Color(NotebookTheme.C.ink_2, 0.35)
	s.custom_minimum_size = Vector2(maxf(1.0, float(m.border)), float(m.btn) * 0.6)
	s.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	s.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return s


func _chip(tool: Dictionary, sw: Color, label: String, em: String, tip: String, off: bool = false, price = null) -> Button:
	var cur := _tool()
	var on: bool = not tool.is_empty() and cur.get("t") == tool.get("t") and cur.get("id") == tool.get("id")
	# GD-46: 고르지 않은 칩은 상자 없이(Slip, 수첩에 적은 줄), 고른 칩만 테이프(ChipOn)
	var b := UiKit.button(label + ("  " + em if em != "" and not ui.is_phone() else ""), "", m, "ChipOn" if on else "Slip")
	if price != null:
		_price(b, price)
	b.name = "Chip_" + str(tool.get("id", tool.get("t", "")))
	b.tooltip_text = tip
	# 돈이 모자라면 값을 붉게 하고 까닭을 붙임(고르는 것은 막지 않음: 헐어서 돈을 받는 칸도 있음)
	if price != null and not off and float(price) > float(Game.state.get("money", 0)):
		b.set_meta("poor", true)
		b.add_theme_color_override("font_color", C_POOR)
		for k in ["icon_normal_color", "icon_hover_color", "icon_pressed_color", "icon_focus_color", "icon_hover_pressed_color"]:
			b.add_theme_color_override(k, C_POOR)
		b.tooltip_text += "\n" + TendText.poor_text(float(price), float(Game.state.money))
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.disabled = off
	var s := _mark(tool, sw)
	b.add_child(s)
	b.text = _room(s) + b.text
	s.position = Vector2(float(m.gap) * 0.8, (float(m.btn) - s.custom_minimum_size.y) * 0.5)
	if not tool.is_empty():
		b.pressed.connect(func():
			# 길게 눌러 말풍선을 본 뒤 뗀 것은 고르기가 아님
			if b.get_meta("long", false):
				b.set_meta("long", false)
				return
			pick(tool))
	return b


## 칩과 접힌 단추 앞의 견본. 칸이면 칸 기호(GD-68), 아니면 빛깔 육각형
func _mark(tool: Dictionary, sw: Color) -> UiKit.Swatch:
	var id := str(tool.get("id", ""))
	if str(tool.get("t", "")) == "tile" and UiTileIcons.has_mark(id):
		return UiTileIcons.Mark.new(id, sw, float(m.icon) * MARK_K)
	return UiKit.Swatch.new(sw, float(m.icon) * 0.62)


## 견본이 앉을 만큼 글 앞에 두는 빈칸
func _room(s: Control) -> String:
	if s is UiTileIcons.Mark:
		return "      " if ui.is_phone() else "       "
	return "    " if ui.is_phone() else "     "


## 글 줄인 화면이 켜졌는가(스위치 또는 실행 인자). -- --full-ui 가 있으면 늘 꺼짐. -- --compact-ui 는 예전 인자라 그대로 받음
## 소식 줄(news_box.gd), 위 띠(top_bar.gd), 걷는 화면 아래 줄(walk_bar.gd)도 이것 하나를 봄
static func compact_on() -> bool:
	var args := OS.get_cmdline_user_args()
	if "--full-ui" in args:
		return false
	return compact or tut_compact or "--compact-ui" in args


## 첫 아침(튜토리얼) 동안 켬(UiTutorial._compact). 칸 칩 아래 기호를 튜토리얼에서 배우게(GD-46). compact 의 기본값은 그대로
static var tut_compact := false


## 칩 끝에 값: 숫자와 동전 기호(Price). 글은 "이름  값" 꼴이고 기호는 단추의 오른쪽 기호 자리에 둠
func _price(b: Button, price) -> void:
	b.text += (" " if ui.is_phone() else " · ") + Num.js_str(price)
	b.icon = UiKit.tex("coin")
	b.icon_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	b.add_theme_constant_override("icon_max_width", int(float(m.icon) * 0.62))
	b.add_theme_constant_override("h_separation", int(float(m.gap) * 0.3))
	for k in ["icon_normal_color", "icon_hover_color", "icon_pressed_color", "icon_focus_color", "icon_hover_pressed_color"]:
		b.add_theme_color_override(k, NotebookTheme.C.coin)
	b.set_meta("price", price)


## 이번 붓(칠하는 중이면 지금 붓, 끝났으면 마지막 붓)에 든 돈. 돌려받았으면 음수. 알 수 없으면 null
func spent() -> Variant:
	var t = _tend()
	if t == null or not (t.get("undo") is Object):
		return null
	var u = t.undo
	var base = null
	if u.in_stroke():
		base = u._open.get("money")
	elif u.can_undo():
		base = u.stack.back().get("money")
	if base == null:
		return null
	return float(base) - float(Game.state.money)


## 웹 판 palette() 의 칩들
func _fill_chips() -> void:
	var zid := ui.zone_id()
	var z: Dictionary = Game.content.zone(zid)
	var Z: Dictionary = Game.state.z[zid]
	var n: Dictionary = Game.rules.counts(zid)
	var cfg: Dictionary = Game.cfg
	match str(ui.state.tab):
		"tile":
			for t in z.paintTiles:
				if Num.truthy(t.get("money")):
					continue
				var tip: String = TendText.tile_desc(zid, t.id)
				var c := _chip({"t": "tile", "id": t.id}, ui.swatch(t.id), str(t.name), Num.js_str(Rules.g(n, t.id)) + "칸", tip, false, Game.sim.tile_cost(zid, t.id))
				chips.add_child(c)
				# 칩이 줄에 든 뒤에 꾸밈(테마의 칩 모양을 읽어야 함)
				if compact_on():
					UiTileIcons.decorate(c, zid, t.id, m, self)
		"care":
			for it in z.items:
				var open: bool = Game.sim.item_open(zid, it.id)
				var st := float(Z.stock.get(it.id, 0))
				var tip: String = str(it.name) + ": " + TendText.item_desc(zid, it.id).replace("\n", " ")
				# 가진 것이 있으면 놓을 때 돈이 들지 않으므로 값을 0으로 보임
				chips.add_child(_chip({"t": "item", "id": it.id}, NotebookTheme.C.coin.lightened(0.35), str(it.name), Num.js_str(Rules.g(n, "@" + it.id)) + "개" + (" · 가진 것 " + Num.js_str(st) if st > 0 else ""), tip, not open, 0.0 if st > 0 else Game.sim.item_cost(zid, it.id)))
		"earn":
			for t in z.tiles:
				if Num.truthy(t.get("money")):
					var tip: String = TendText.tile_desc(zid, t.id)
					var c := _chip({"t": "tile", "id": t.id}, ui.swatch(t.id), str(t.name), "매일 +" + Num.js_str(cfg.income.big), tip, false, Game.sim.tile_cost(zid, t.id))
					chips.add_child(c)
					# 칩이 줄에 든 뒤에 꾸밈(테마의 칩 모양을 읽어야 함)
					if compact_on():
						UiTileIcons.decorate(c, zid, t.id, m, self)
			var sm = z.get("earn", {}).get("small")
			if sm is Dictionary:
				var left := Rules.g(n, "soldable") - Rules.g(n, "sold")
				chips.add_child(_chip({"t": "small"}, Color("d9bf6a"), str(sm.name), "남은 칸 " + Num.js_str(left), str(sm.name) + "는 한 칸에 한 해 한 번, 돈 +" + Num.js_str(cfg.income.small) + ". 남기면 먹이가 돼요."))
			var ec = Game.sim.expand_cost(zid)
			var b := _chip({}, Color("c9d6c2"), "땅 넓히기", "다 넓혔어요" if ec == null else "", "땅을 한 둘레 넓혀요." + ("" if ec == null else " 돈 " + Num.js_str(ec) + "."), ec == null, ec)
			b.name = "Chip_expand"
			b.pressed.connect(_expand)
			chips.add_child(b)
		"decor":
			var Zd: Dictionary = Z.get("decor", {})
			for d in z.get("decor", []):
				if Num.truthy(d.get("hidden")):
					continue
				var cnt := Zd.values().count(d.id)
				var hab: bool = Game.sim.decor_on(d)
				var tip: String = str(d.name) + " · " + Game.sim.decor_where(z, d) + "에 놓아요. " + Game.sim.decor_desc(d)
				chips.add_child(_chip({"t": "decor", "id": d.id}, C_HABITAT if hab else C_DECOR, str(d.name), Num.js_str(cnt) + "개", tip, false, float(Num.or_(cfg.decorCost, d.id, 3))))


func _expand() -> void:
	var r: Dictionary = Game.sim.expand(ui.zone_id())
	Bus.toast.emit(str(r.get("msg", "")), str(r.get("sub", "")), 0)
	Bus.ui.emit()


## 아래 가운데에 놓고, 칩이 넘치면 칩만 옆으로 굴림
func _fit() -> void:
	var vp := get_viewport_rect().size
	var avail := vp.x - _mg.position.x - _mg.size.x
	var whole := get_combined_minimum_size().x
	var chips_w := chips.get_combined_minimum_size().x
	scroll.custom_minimum_size = Vector2(chips_w, maxf(float(m.btn), chips.get_combined_minimum_size().y))
	whole = get_combined_minimum_size().x
	if whole > avail:
		scroll.custom_minimum_size.x = maxf(float(m.btn), chips_w - (whole - avail))
	set_anchors_preset(Control.PRESET_TOP_LEFT)
	size = get_combined_minimum_size()
	position = Vector2((vp.x - size.x) * 0.5, vp.y - _mg.size.y - size.y)
	# 왼쪽 여백(노치) 안으로 들어가지 않게
	position.x = clampf(position.x, _mg.position.x, maxf(_mg.position.x, vp.x - _mg.size.x - size.x))
