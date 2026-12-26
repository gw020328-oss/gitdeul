class_name UiSurveyHud
extends Control
## 걷는 화면의 흔적 조사(GD-46, 1.1). 글 없이 기호와 그림만.
##   수첩: 위 띠 오른쪽 단추 줄 아래에 수첩 기호와 점 다섯. 안 낸 기록(Survey.pending) 수만큼 참(다섯을 넘으면 옆에 수)
##   돋보기: 손이 닿는(3m) 흔적 위에 돋보기 원. 살피는 동안 원 둘레의 고리가 참(바라보기의 고리와 같은 그림). PC 는 가장 가까운 흔적의 원 아래에 G
##   단추(오른쪽 아래, 걷는 단추 줄 위): 손가락이면 손이 닿는 흔적이 있을 때 돋보기 단추. 탐조대 안이고 안 낸 기록이 있으면 조사함 단추(PC 도. 안에 G)
##   내는 순간: 수첩에서 카드들이 조사함 단추로 날아 들어가고, 가운데에 동전과 숫자(지원금이 나오면 둘째 줄로 동전과 숫자)
## 걷는 화면의 살피기와 내기는 modes/walk/walk_survey.gd(walk.survey). 이 파일은 그것을 읽고 단추로 부르기만 함.
## 기록 카드(살핀 순간 뜨는 사진 한 장)는 trace_card.gd, 날아갈 자리는 book_center()

const FLY_T := 0.55
const POP_T := 2.2

var ui: GameUi
var m: Dictionary
var _mg: Rect2
var book: PanelContainer
var pips: _Pips
var more: Label
var btn: Button
var btn_key: Label
var overlay: _Overlay
var _btn_kind := ""
var _walk_bound: Object = null
## 내는 순간의 그림: {t 지난 초, n 카드 수, m 돈, g 지원금, from, to}
var fx := {}
## 시험이 읽음: 마지막으로 낸 답
var last_submit: Dictionary = {}


func setup(u: GameUi, metrics: Dictionary, mg: Rect2) -> void:
	ui = u
	m = metrics
	_mg = mg
	name = "SurveyHud"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_FULL_RECT)
	overlay = _Overlay.new()
	overlay.hud = self
	overlay.name = "Marks"
	overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(overlay)
	book = PanelContainer.new()
	book.name = "Notebook"
	book.theme_type_variation = "Card"
	# 누르면 "해 본 것" 목록(GD-46). 사진기를 든 동안은 찍는 손이 걸리지 않게 받지 않음(_process)
	book.mouse_filter = Control.MOUSE_FILTER_STOP
	book.tooltip_text = UiTutorialWords.LIST_TITLE
	book.gui_input.connect(_book_input)
	add_child(book)
	var row := UiKit.hbox(float(m.gap) * 0.5)
	book.add_child(row)
	row.add_child(UiKit.icon("notebook", float(m.icon), NotebookTheme.C.ink))
	pips = _Pips.new()
	pips.name = "Pips"
	pips.s = float(m.icon) * 0.42
	pips.custom_minimum_size = Vector2(5 * pips.s * 1.45, float(m.icon))
	row.add_child(pips)
	more = UiKit.label("", "Small")
	more.name = "More"
	more.visible = false
	row.add_child(more)
	btn = UiKit.button("", "magnifier", m, "")
	btn.name = "SurveyButton"
	btn.expand_icon = true
	btn.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	btn.visible = false
	btn.pressed.connect(_on_btn)
	add_child(btn)
	btn_key = UiKit.label("G", "Key")
	btn_key.name = "Key"
	btn_key.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	btn.add_child(btn_key)
	_place.call_deferred()


func _place() -> void:
	if not is_inside_tree():
		return
	var vp := get_viewport_rect().size
	book.reset_size()
	var bs := book.get_combined_minimum_size()
	book.size = bs
	var right_x := vp.x - _mg.size.x
	var y := _mg.position.y + float(m.top_h) + float(m.gap)
	book.position = Vector2(right_x - bs.x, y)
	var side := float(m.walk_btn) if float(m.walk_btn) > 0 else float(m.btn) * 1.4
	btn.custom_minimum_size = Vector2(side, side)
	btn.size = btn.custom_minimum_size
	btn.add_theme_constant_override("icon_max_width", int(side * 0.62))
	var by := vp.y - _mg.size.y - side
	var wb: UiWalkBar = ui.walkbar
	if wb != null and wb.buttons != null and wb.buttons.visible and wb.buttons.get_child_count() > 0:
		by = wb.buttons.position.y - float(m.gap) * 1.2 - side
	elif wb != null and wb.hint != null and wb.hint.visible:
		by = wb.hint.position.y + wb.hint.size.y - side
	btn.position = Vector2(right_x - side, by)
	btn_key.add_theme_font_size_override("font_size", int(m.small))
	btn_key.position = Vector2(side - float(m.small) * 1.1, side - float(m.small) * 1.5)


## 수첩 기호의 가운데(화면 자리). 기록 카드가 날아가는 곳
func book_center() -> Vector2:
	if book == null:
		return Vector2.ZERO
	return book.get_global_rect().get_center()


func _book_input(e: InputEvent) -> void:
	if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
		book.accept_event()
		ui.open_lessons()


func _walk():
	return ui.walk_node() if ui != null else null


func _process(dt: float) -> void:
	var w = _walk()
	var on: bool = ui != null and ui.walkbar != null and ui.walkbar.visible and w != null and w.get("survey") != null
	visible = on
	if not on:
		return
	if _walk_bound != w.survey:
		_walk_bound = w.survey
		if not w.survey.submitted.is_connected(_on_submitted):
			w.survey.submitted.connect(_on_submitted)
	book.mouse_filter = Control.MOUSE_FILTER_IGNORE if bool(w.cam_on) else Control.MOUSE_FILTER_STOP
	var n := Survey.pending(Game.state)
	if n != pips.full:
		pips.flash = 0.8 if n > pips.full else 0.0
		pips.full = n
		more.visible = n > 5
		more.text = str(n)
		_place()
	if pips.flash > 0.0:
		pips.flash = maxf(0.0, pips.flash - dt)
	pips.queue_redraw()
	# 단추: 살피기(손가락) 또는 내기
	var kind := ""
	var act: bool = w.active() and not bool(w.cam_on)
	if act and w.survey.can_submit() and not w.survey.surveying():
		kind = "submit"
	elif act and UiLayout.touch() and w.survey.near_i >= 0 and not w.survey.surveying():
		kind = "survey"
	if kind != _btn_kind:
		_btn_kind = kind
		btn.visible = kind != ""
		btn.icon = UiKit.tex("survey_box" if kind == "submit" else "magnifier")
		btn.theme_type_variation = "Primary" if kind == "submit" else ""
		btn_key.visible = kind == "submit" and not UiLayout.touch()
		btn_key.add_theme_color_override("font_color", NotebookTheme.C.accent_ink)
		_place()
	if not fx.is_empty():
		fx.t = float(fx.t) + dt
		if float(fx.t) > FLY_T * 2.0 + POP_T:
			fx = {}
	overlay.queue_redraw()


func _on_btn() -> void:
	var w = _walk()
	if w == null:
		return
	if _btn_kind == "submit":
		w.survey.submit()
	elif _btn_kind == "survey":
		w.survey.start(w.survey.near_i)


func _on_submitted(res: Dictionary) -> void:
	last_submit = res
	if not is_inside_tree():
		return
	var to := btn.get_global_rect().get_center() if btn.visible else get_viewport_rect().size * 0.5
	fx = {"t": 0.0, "n": mini(int(res.get("n", 0)), 6), "m": float(res.get("m", 0)), "g": float(res.get("g", 0)), "from": book_center(), "to": to}


## 수첩의 점 다섯
class _Pips:
	extends Control
	var full := 0
	var s := 12.0
	var flash := 0.0

	func _draw() -> void:
		var cy := size.y * 0.5
		for i in 5:
			var c := Vector2(s * 0.75 + i * s * 1.45, cy)
			if i < full:
				var r := s * 0.5 * (1.0 + (0.35 * sin(flash * 12.0) if i == mini(full, 5) - 1 and flash > 0.0 else 0.0))
				draw_circle(c, r, NotebookTheme.C.accent)
			else:
				draw_arc(c, s * 0.42, 0, TAU, 20, NotebookTheme.C.line, maxf(1.5, s * 0.14), true)


## 돋보기 원, 살피는 고리, 내는 순간의 그림
class _Overlay:
	extends Control
	var hud: UiSurveyHud

	func _draw() -> void:
		var w = hud._walk()
		if w == null or w.get("survey") == null:
			return
		var sv: WalkSurvey = w.survey
		var tm = w.world.get("trace_marks") if w.world != null else null
		var cam: Camera3D = w.cam
		var m: Dictionary = hud.m
		var r := float(m.icon) * 0.78
		if tm != null and cam != null and w.active() and not bool(w.cam_on):
			var tr: Array = sv._traces()
			for i in tr.size():
				if Num.truthy(tr[i].get("found")):
					continue
				var close: bool = WalkSurvey.trace_xz(tr[i]).distance_to(w.pos) <= sv.reach
				if not close and i != sv.act_i:
					continue
				var top: Vector3 = tm.top_of(i)
				if top == Vector3.INF or cam.is_position_behind(top):
					continue
				var p := cam.unproject_position(top)
				_disc(p, r, i == sv.act_i, sv.k)
				if i == sv.near_i and not sv.surveying() and not UiLayout.touch():
					_key(p + Vector2(0, r * 1.75), "G")
		_fx(m)

	func _disc(p: Vector2, r: float, on: bool, k: float) -> void:
		draw_circle(p + Vector2(0, r * 0.12), r * 1.06, NotebookTheme.C.shadow)
		draw_circle(p, r, NotebookTheme.C.paper_hi)
		draw_arc(p, r, 0, TAU, 40, NotebookTheme.C.ink, maxf(2.0, r * 0.08), true)
		var tex := UiKit.tex("magnifier")
		var s := r * 1.25
		draw_texture_rect(tex, Rect2(p - Vector2(s, s) * 0.5, Vector2(s, s)), false, NotebookTheme.C.ink)
		if on:
			var rr := r * 1.32
			var wd := maxf(5.0, r * 0.2)
			draw_arc(p, rr, 0, TAU, 48, Color(0.1, 0.09, 0.08, 0.35), wd + 3.0, true)
			draw_arc(p, rr, 0, TAU, 48, Color(1, 1, 1, 0.3), wd, true)
			draw_arc(p, rr, -PI / 2, -PI / 2 + TAU * clampf(k, 0.0, 1.0), 48, Color(1, 0.95, 0.8, 0.98), wd + 1.0, true)

	func _key(p: Vector2, t: String) -> void:
		var font := NotebookTheme.font("body")
		var fs := int(hud.m.small)
		var tw := font.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		var box := Rect2(p - Vector2(tw * 0.5 + fs * 0.45, fs * 0.75), Vector2(tw + fs * 0.9, fs * 1.5))
		draw_rect(box, NotebookTheme.C.paper, true)
		draw_rect(box, NotebookTheme.C.line, false, 1.5)
		draw_string(font, Vector2(box.position.x + fs * 0.45, box.position.y + fs * 1.1), t, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, NotebookTheme.C.ink)

	func _fx(m: Dictionary) -> void:
		var fx: Dictionary = hud.fx
		if fx.is_empty():
			return
		var t := float(fx.t)
		var n := int(fx.n)
		var cw := float(m.icon) * 0.9
		for j in n:
			var lt := clampf((t - j * 0.08) / FLY_T, 0.0, 1.0)
			if lt <= 0.0 or lt >= 1.0:
				continue
			var e := lt * lt * (3.0 - 2.0 * lt)
			var p: Vector2 = (fx.from as Vector2).lerp(fx.to, e) + Vector2(0, -sin(e * PI) * cw * 2.0)
			var sz := Vector2(cw, cw * 1.3) * (1.0 - 0.4 * e)
			draw_set_transform(p, (j - n * 0.5) * 0.12, Vector2.ONE)
			draw_rect(Rect2(-sz * 0.5, sz), NotebookTheme.C.paper_hi, true)
			draw_rect(Rect2(-sz * 0.5, sz), NotebookTheme.C.ink_2, false, 2.0)
			draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		var pt := t - FLY_T
		if pt <= 0.0:
			return
		var a := clampf(pt / 0.25, 0.0, 1.0) * clampf((POP_T + FLY_T - pt) / 0.5, 0.0, 1.0)
		var vp := get_viewport_rect().size
		var c := Vector2(vp.x * 0.5, vp.y * 0.36 - minf(pt, 1.0) * float(m.btn) * 0.4)
		var lines := [float(fx.m)]
		if float(fx.g) > 0.0:
			lines.append(float(fx.g))
		var font := NotebookTheme.font("title")
		var fs := int(float(m.title) * 1.6)
		var ic := float(fs) * 1.05
		for li in lines.size():
			var txt := "+" + Num.js_str(lines[li])
			var tw := font.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
			var row_w := ic + float(m.gap) * 0.5 + tw
			var o := c + Vector2(-row_w * 0.5, li * fs * 1.35)
			var pad := float(m.gap)
			var box := Rect2(o + Vector2(-pad, -fs * 0.95), Vector2(row_w + pad * 2.0, fs * 1.3))
			draw_rect(box, Color(NotebookTheme.C.paper_hi, 0.92 * a), true)
			draw_rect(box, Color(NotebookTheme.C.line, a), false, 2.0)
			if li == 1:
				# 지원금 줄: 작은 점 다섯이 다 참
				var ps := ic * 0.18
				for q in 5:
					draw_circle(o + Vector2(ic * 0.1 + q * ps * 1.1, -fs * 0.82), ps * 0.4, Color(NotebookTheme.C.accent, a))
			draw_texture_rect(UiKit.tex("coin"), Rect2(o + Vector2(0, -fs * 0.78), Vector2(ic, ic)), false, Color(NotebookTheme.C.coin, a))
			draw_string(font, o + Vector2(ic + float(m.gap) * 0.5, 0), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(NotebookTheme.C.ink, a))
