class_name UiTopBar
extends Control
## 위 띠(웹 판 #topbar): 왼쪽 위 화면 바꾸기 단추, 구역과 날, 하루의 때, 돈. 오른쪽에 잠자리와 창 단추.
## 폰: 구역 이름은 빼고 기호만, 날은 손글씨, 단추는 기호만(잠자리만 글을 붙임).
## 글 줄인 화면(UiToolBar.compact_on, GD-67): PC도 구역 이름과 때 이름(새벽, 낮...)을 빼고 기호(구역 기호, 해/달, 시계 막대)만. 이름은 올려놓으면 나옴.
##   잠자리 단추는 폰처럼 "잠자리" 한 낱말

var ui: GameUi
var m: Dictionary
var mode_btn: Button
var info: PanelContainer
var zmark: TextureRect
var ttl: Label
var day: Label
var clock: UiClock
var phase: Label
var sun: TextureRect
var money: Label
var coin_box: Control
var tide: Button  # 바닷가의 물때(썰물, 밀물). 다른 구역에서는 숨김
var team_tag: Label
var right: HBoxContainer
var sleep_btn: Button
var screen_btns := {}


func setup(u: GameUi, metrics: Dictionary, mg: Rect2) -> void:
	ui = u
	m = metrics
	name = "TopBar"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_TOP_WIDE)
	offset_left = mg.position.x
	offset_right = -mg.size.x
	offset_top = mg.position.y
	offset_bottom = mg.position.y + float(m.top_h)
	var phone := ui.is_phone()
	var h := float(m.btn)

	var row := UiKit.hbox(float(m.gap) * 1.4)
	row.name = "Row"
	row.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(row)

	# 화면 바꾸기(설계 5장: 왼쪽 위 단추). 걷는 화면에서는 "가꾸기"
	var walk := Game.mode == Game.MODE_WALK
	mode_btn = UiKit.button("가꾸기" if walk else "걷기", "hex" if walk else "walk", m)
	mode_btn.name = "ModeButton"
	mode_btn.tooltip_text = "땅 가꾸러 가기 (M)" if walk else "걸으러 가기 (M)"
	mode_btn.custom_minimum_size = Vector2(h * (2.0 if phone else 2.6), h)
	if not phone and not UiLayout.touch():
		mode_btn.text += "  M"
	mode_btn.pressed.connect(_toggle_mode)
	mode_btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	# GD-46: 네모 칸 대신 둥근 종이 한 점에 기호, 글은 바탕 없이 곁에
	UiShape.style_round(mode_btn, m, h * 0.88, -1)
	mode_btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
	row.add_child(mode_btn)

	# 구역, 날, 때, 돈을 담은 종이 한 장
	info = PanelContainer.new()
	info.name = "Info"
	info.theme_type_variation = "Card"
	# GD-46: 날, 때, 돈은 붓으로 한 번 그은 종이빛 자국 위에
	var isb := UiShape.brush(m, Color(NotebookTheme.C.paper, 0.93), 21)
	isb.content_margin_left = float(m.gap) * 2.2
	isb.content_margin_right = float(m.gap) * 2.6
	isb.content_margin_top = 0
	isb.content_margin_bottom = 0
	info.add_theme_stylebox_override("panel", isb)
	info.mouse_filter = Control.MOUSE_FILTER_STOP
	info.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	info.custom_minimum_size.y = h
	row.add_child(info)
	var ir := UiKit.hbox(float(m.gap) * 1.6)
	info.add_child(ir)
	var zb := UiKit.hbox(float(m.gap) * 0.6)
	ir.add_child(zb)
	zmark = UiKit.icon(UiKit.ZONE_ICON.get(ui.zone_id(), "hex"), float(m.icon), NotebookTheme.zone_color(ui.zone_id()))
	zmark.name = "ZoneMark"
	zb.add_child(zmark)
	ttl = UiKit.label("", "Title")
	ttl.name = "ZoneName"
	ttl.visible = not phone
	zb.add_child(ttl)
	day = UiKit.label("", "Note")
	day.name = "Day"
	day.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	zb.add_child(day)

	var tb := UiKit.hbox(float(m.gap) * 0.6)
	ir.add_child(tb)
	sun = UiKit.icon("sun", float(m.icon) * 0.85, NotebookTheme.C.ink_2)
	tb.add_child(sun)
	clock = UiClock.new()
	clock.name = "Clock"
	clock.custom_minimum_size = Vector2(float(m.btn) * (2.2 if phone else 3.4), float(m.small) * 0.6)
	clock.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	tb.add_child(clock)
	phase = UiKit.label("", "Note")
	phase.name = "Phase"
	phase.custom_minimum_size.x = float(m.note) * 2.6
	tb.add_child(phase)
	# 바닷가의 물때(3차 회의 준형 2번). 누르면 왜 중요한지 한 줄
	tide = UiKit.button("", "", m, "Flat")
	tide.name = "Tide"
	tide.focus_mode = Control.FOCUS_NONE
	tide.visible = false
	tide.pressed.connect(func(): Bus.toast.emit(tide.text + "이에요", "썰물에 갯벌이 드러나야 게가 나와요.", 0))
	tb.add_child(tide)

	coin_box = UiKit.hbox(float(m.gap) * 0.5)
	coin_box.name = "Money"
	coin_box.mouse_filter = Control.MOUSE_FILTER_PASS
	ir.add_child(coin_box)
	coin_box.add_child(UiKit.icon("coin", float(m.icon), NotebookTheme.C.coin))
	money = UiKit.label("", "Big")
	money.name = "MoneyValue"
	money.mouse_filter = Control.MOUSE_FILTER_PASS
	coin_box.add_child(money)
	# 팀 열쇠를 켠 동안 늘 보이는 작은 꼬리표(Game.team_key)
	# 켜고 끄면 화면 틀을 다시 지으므로(설정 dev/team_key) 켜 있을 때만 만듦
	team_tag = null
	if Game.team_key():
		team_tag = UiKit.label("팀 열쇠", "Small", NotebookTheme.C.accent)
		team_tag.name = "TeamKey"
		team_tag.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		ir.add_child(team_tag)

	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(spacer)

	# 오른쪽의 창 단추는 바탕 없이 기호만 장면 위에(GD-46). 기호 둘레에 종이빛 번짐. 누르는 크기는 그대로(btn)
	right = UiKit.hbox(float(m.gap) * 0.3)
	right.name = "Right"
	right.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(right)
	sleep_btn = UiKit.button("잠자리" if phone or UiToolBar.compact_on() else "잠자리에 들기", "moon", m, "Primary")
	sleep_btn.name = "SleepButton"
	sleep_btn.tooltip_text = "오늘의 결산을 보고 잠들어요 (Z)"
	sleep_btn.pressed.connect(func(): ui.open_settlement(false))
	right.add_child(sleep_btn)
	# 도감, 설정 같은 창(G11)은 이름이 올라왔을 때만 단추를 보임. 지도는 이 판이 지도를 둘 때만 올라오고, 열린 구역이 둘 이상일 때 보임
	for sid in [["album", "cam", "사진첩 (P)"], ["map", "map", "지도 (T)"], ["dex", "book", "도감 (B)"], ["settings", "set", "설정"]]:
		if not ui.screens.has(sid[0]):
			continue
		var b := UiKit.button("", sid[1], m, "Flat")
		b.name = "Screen_" + sid[0]
		b.tooltip_text = sid[2]
		b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
		UiShape.style_halo(b, m)
		var id: String = sid[0]
		b.pressed.connect(func(): ui.open_screen(id))
		right.add_child(b)
		screen_btns[id] = b


func _toggle_mode() -> void:
	var w = ui.walk_node()
	if w != null and w.get("switch") != null:
		w.switch.toggle()
	else:
		Game.set_mode(Game.MODE_TEND if Game.mode == Game.MODE_WALK else Game.MODE_WALK)


func refresh() -> void:
	var s: Dictionary = Game.state
	var zid := ui.zone_id()
	var z: Dictionary = Game.content.zone(zid)
	var Z: Dictionary = s.z[zid]
	var ph: Dictionary = Game.sim.phase()
	var keeper := ""
	if Game.is_zone_done(zid):
		keeper = " · " + str(z.get("keeper", "")) + (" " + str(s.keeper) if Num.truthy(s.get("keeper")) else "")
	ttl.text = str(z.name) + keeper
	# 해 넘김 창이 떠 있는 동안 저장 값은 "한 해의 날 수 + 1"(새해에 1로 돌아감). 보이는 날만 마지막 날에서 멈춤
	var shown := shown_day(float(s.day))
	day.text = Num.js_str(shown) + "일째"
	day.tooltip_text = Num.js_str(s.year) + "해째 " + str(z.season) + " · " + Num.js_str(shown) + "일째 / " + Num.js_str(Game.cfg.yearDays)
	phase.text = str(ph.name)
	sun.texture = UiKit.tex("moon" if ph.id in ["dusk", "night"] else "sun")
	# 글 줄인 화면: 이름은 한 겹 뒤로(구역 기호, 해/달에 올려놓으면 나옴)
	var small := UiToolBar.compact_on()
	ttl.visible = not ui.is_phone() and not small
	phase.visible = not small
	sun.tooltip_text = str(ph.name)
	sun.mouse_filter = Control.MOUSE_FILTER_PASS
	money.text = Num.js_str(s.money)
	var L = s.today.get("income") if s.get("today") != null else null
	var tip := "돈"
	if L != null and L is Dictionary:
		tip += "\n오늘 아침 +" + Num.js_str(L.get("sum", 0)) + "\n기본 " + Num.js_str(L.get("base", 0))
		if Num.truthy(L.get("big")):
			tip += " · 돈 되는 칸 " + Num.js_str(L.big)
		if Num.truthy(L.get("stay")):
			tip += " · 보전 " + Num.js_str(L.stay)
		if Num.truthy(L.get("crop")):
			tip += " · 수확 " + Num.js_str(L.crop)
	coin_box.tooltip_text = tip
	money.tooltip_text = tip
	_tide()
	# 구역 기호와 빛(구역을 넘어가면 바뀜)
	zmark.texture = UiKit.tex(UiKit.ZONE_ICON.get(zid, "hex"))
	zmark.self_modulate = NotebookTheme.zone_color(zid)
	zmark.tooltip_text = str(z.name) + keeper
	zmark.mouse_filter = Control.MOUSE_FILTER_PASS
	if screen_btns.has("map"):
		(screen_btns.map as Button).visible = ui.map_available()
	if team_tag != null:
		team_tag.visible = Game.team_key()
	var can: bool = Game.sim.can_sleep()
	sleep_btn.visible = can
	clock.sleep = can


## 장면마다: 시계 막대의 바늘
func tick() -> void:
	_tide()
	if clock != null and Game.sim != null and Game.state.get("clock") != null:
		clock.at = float(Game.state.clock) / float(Game.cfg.dayLen)
		clock.queue_redraw()


## 위 띠에 보이는 날: 한 해의 날 수(Game.cfg.yearDays)를 넘지 않음.
## 마지막 날 밤을 넘기면 저장 값(state.day)은 하루 더 가 있고(core/sim.gd), 해 넘김 창을 닫아 새해가 되면 1로 돌아감.
## 그 사이에 "15일째"가 보였음(12월 26일). 저장 값과 물때 셈은 그대로 두고 보이는 글만 멈춤
static func shown_day(day: float) -> float:
	var last := float(Game.cfg.get("yearDays", 0.0))
	return minf(day, last) if last > 0.0 else day


## 바닷가에서만 물때를 보임(Tide.is_low: 물이 가운데보다 낮으면 썰물. 그때 펄의 게 구멍이 드러남)
func _tide() -> void:
	if tide == null:
		return
	var on: bool = ui.zone_id() == "coast" and Game.state.get("day") != null
	tide.visible = on
	if on:
		# 하루의 처음(가꾸는 화면의 아침)에는 시계가 없을 수 있음. 그때는 그날의 처음 때로 셈
		var c: Variant = Game.state.get("clock")
		var clk := float(c) if c != null else 0.0
		var low := Tide.is_low(float(Game.state.day), clk, float(Game.cfg.dayLen))
		var t := "썰물" if low else "밀물"
		if tide.text != t:
			tide.text = t
			tide.tooltip_text = t + " · 썰물에 갯벌이 드러나야 게가 나와요."


## 하루의 때 막대(웹 판 #clk): 새벽, 낮, 해 질 녘, 밤의 띠와 지금 바늘
class UiClock:
	extends Control
	var at := 0.0
	var sleep := false

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var C := NotebookTheme.C
		var w := size.x
		var h := size.y
		var a := 0.0
		var cols := {"dawn": C.t_dawn, "day": C.t_day, "dusk": C.t_dusk, "night": C.t_night}
		for p in Game.cfg.phases:
			var b := float(p.until)
			draw_rect(Rect2(w * a, 0, w * (b - a), h), cols.get(p.id, C.line))
			a = b
		# 네모 테 대신 밑의 연필 줄 하나(GD-46)
		draw_line(Vector2(-2, h + 2), Vector2(w + 2, h + 1), Color(C.ink_2, 0.6), 2.0, true)
		var x := w * clampf(at, 0.0, 1.0)
		var nw := maxf(3.0, h * 0.4)
		draw_rect(Rect2(x - nw * 0.5, -h * 0.45, nw, h * 1.9), C.accent if sleep else C.ink)
