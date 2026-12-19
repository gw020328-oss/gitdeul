class_name UiTraceCard
extends Control
## 흔적을 살핀 순간 뜨는 기록 카드(GD-46, 1.1). 예전의 7초 글 알림을 대신함. 문장 없음.
##   가운데: 흔적 그림(draw_art). 왼쪽 아래: 자리 핀과 날짜 숫자(실제 기록의 세 가지, 사진과 자리와 날짜)
##   오른쪽: 누구의 것인지. 도감에 적힌 이웃이면 얼굴과 이름, 아니면 그림자(같은 얼굴을 검게)
##   오른쪽 아래 귀퉁이: 다녀간 흔적이면 지나간 발자국 기호, 숨은 이웃이면 눈 기호와 나오는 때의 기호(새벽, 낮, 해 질 녘, 밤)
## HOLD 초 뒤 위 띠의 수첩 기호(UiSurveyHud.book_center)로 날아가 사라짐. GameUi 가 Bus.trace 를 받아 pop 을 부름

const HOLD := 2.0
const FLY := 0.5
const PHASE_ICON := {"dawn": "dawn", "day": "sun", "dusk": "dusk", "night": "moon"}

var ui: GameUi
var m: Dictionary
var info: Dictionary = {}
var t := 0.0
var _from := Vector2.ZERO
var _card: PanelContainer
var _art: _Art


## 카드 하나를 띄움. o 는 sim.find_trace 의 답({trace, sp, rec?})
static func pop(u: GameUi, o: Dictionary) -> UiTraceCard:
	for old in u.root.get_children():
		if old is UiTraceCard:
			old.queue_free()
	var c := UiTraceCard.new()
	c.ui = u
	c.m = u.m
	c.info = o
	c.name = "TraceCard"
	u.root.add_child(c)
	c._build()
	return c


func _build() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var tr: Dictionary = info.get("trace", {})
	var sp := str(info.get("sp", tr.get("sp", "")))
	var known := Game.state.has("rec") and float(Game.state.rec.get(sp, 0)) > 0.0
	_card = PanelContainer.new()
	_card.name = "Card"
	_card.theme_type_variation = "Card"
	_card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_card)
	var v := UiKit.vbox(float(m.gap) * 0.6)
	_card.add_child(v)
	var top := UiKit.hbox(float(m.gap))
	v.add_child(top)
	_art = _Art.new()
	_art.name = "Art"
	_art.what = str(tr.get("what", "footprint"))
	_art.kind = str(Game.content.sp[sp].get("kind", "")) if Game.content.sp.has(sp) else ""
	_art.zone = str(Game.state.get("zone", "field"))
	_art.custom_minimum_size = Vector2.ONE * float(m.btn) * (2.4 if UiLayout.is_phone() else 3.4)
	top.add_child(_art)
	var who := UiKit.vbox(float(m.gap) * 0.3)
	who.name = "Who"
	who.alignment = BoxContainer.ALIGNMENT_CENTER
	top.add_child(who)
	var pic := UiPortrait.make(sp, float(m.btn) * (1.5 if UiLayout.is_phone() else 2.1))
	pic.name = "Face" if known else "Shadow"
	pic.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	if not known:
		pic.modulate = Color(0.16, 0.14, 0.12, 0.9)
	who.add_child(pic)
	if known:
		var nm := UiKit.label(WalkWatch.display_name(sp), "Small")
		nm.name = "Name"
		nm.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		who.add_child(nm)
	var foot := UiKit.hbox(float(m.gap) * 0.4)
	foot.name = "Foot"
	v.add_child(foot)
	foot.add_child(UiKit.icon("pin", float(m.icon) * 0.8, NotebookTheme.C.ink_2))
	var day := UiKit.label(Num.js_str(Game.state.get("day", 1)), "")
	day.name = "Day"
	foot.add_child(day)
	var sp_c := Control.new()
	sp_c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sp_c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	foot.add_child(sp_c)
	var marks := UiKit.hbox(float(m.gap) * 0.25)
	marks.name = "Type"
	foot.add_child(marks)
	if str(tr.get("type", "")) == "hidden":
		marks.add_child(UiKit.icon("eye", float(m.icon) * 0.8, NotebookTheme.C.accent))
		var parts: Array = Game.content.sp[sp].get("dayPart", []) if Game.content.sp.has(sp) else []
		if parts.size() < 4:
			for ph in parts:
				if PHASE_ICON.has(ph):
					var ic := UiKit.icon(PHASE_ICON[ph], float(m.icon) * 0.8, NotebookTheme.C.ink_2)
					ic.name = "Phase_" + str(ph)
					marks.add_child(ic)
	else:
		var ic2 := UiKit.icon("track", float(m.icon) * 0.8, NotebookTheme.C.stg_visit)
		ic2.name = "Passed"
		marks.add_child(ic2)
	_card.reset_size()
	var cs := _card.get_combined_minimum_size()
	_card.size = cs
	_card.pivot_offset = cs * 0.5
	var vp := get_viewport_rect().size
	_from = Vector2((vp.x - cs.x) * 0.5, vp.y * 0.2)
	_card.position = _from
	_card.rotation = deg_to_rad(-2.0)
	_card.scale = Vector2.ONE * 0.7
	set_anchors_preset(Control.PRESET_FULL_RECT)


func _process(dt: float) -> void:
	t += dt
	if _card == null:
		return
	# 창(결산, 도감 같은 ui_modal)이 열리면 머물지 않고 바로 수첩으로 날아감. 창 위에 겹치지 않게
	if t < HOLD and ui != null and is_instance_valid(ui) and ui.modal_open():
		t = HOLD
	if t < 0.18:
		_card.scale = Vector2.ONE * lerpf(0.7, 1.0, t / 0.18)
		return
	_card.scale = Vector2.ONE
	if t < HOLD:
		return
	var k := clampf((t - HOLD) / FLY, 0.0, 1.0)
	var e := k * k
	var to := Vector2.ZERO
	var hud = ui.get("survey_hud") if ui != null and is_instance_valid(ui) else null
	if hud != null and is_instance_valid(hud) and hud.visible:
		to = hud.book_center()
	else:
		to = Vector2(get_viewport_rect().size.x - float(m.btn), float(m.top_h))
	_card.position = _from.lerp(to - _card.size * 0.5, e)
	_card.scale = Vector2.ONE * lerpf(1.0, 0.12, e)
	_card.modulate.a = 1.0 - 0.6 * e
	if k >= 1.0:
		queue_free()


## 흔적 그림 한 장(땅빛 바탕에 흔적). 결산과 시험도 씀
class _Art:
	extends Control
	var what := "footprint"
	var kind := ""
	var zone := "field"

	func _draw() -> void:
		UiTraceCard.draw_art(self, what, kind, zone, Rect2(Vector2.ZERO, size))


const GROUND := {"field": Color("e6e7e4"), "stream": Color("cfd8bf"), "forest": Color("b9b39a"), "coast": Color("dccfb2")}


## 흔적 그림. ci 위의 rect 안에. 그림은 0~1 칸에 그린 것을 rect 에 맞춤
static func draw_art(ci: CanvasItem, what: String, kind: String, zone: String, rect: Rect2) -> void:
	var s := minf(rect.size.x, rect.size.y)
	var o := rect.position + (rect.size - Vector2(s, s)) * 0.5
	ci.draw_rect(Rect2(o, Vector2(s, s)), GROUND.get(zone, GROUND.field), true)
	ci.draw_rect(Rect2(o, Vector2(s, s)), NotebookTheme.C.line, false, maxf(1.0, s * 0.012))
	var ink := Color("4a3a2a")
	var P := func(x: float, y: float) -> Vector2: return o + Vector2(x, y) * s
	match what:
		"feather":
			_feather(ci, P, s, 0.5, 0.52, -0.6, 1.0)
		"dropping":
			var spots := [[0.4, 0.5], [0.52, 0.44], [0.58, 0.58], [0.46, 0.62], [0.62, 0.48]]
			for q in spots:
				ci.draw_set_transform(P.call(q[0], q[1]), 0.6 if kind == "bird" else 0.0, Vector2(1.6, 1.0) if kind == "bird" else Vector2.ONE)
				ci.draw_circle(Vector2.ZERO, s * 0.045, Color("5a4a2e") if kind == "bird" else Color("4a3a24"))
				ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		"burrow":
			var crab := kind == "crab"
			var k := 0.6 if crab else 1.0
			ci.draw_set_transform(P.call(0.5, 0.55), 0.0, Vector2(1.0, 0.62))
			ci.draw_circle(Vector2.ZERO, s * 0.3 * k, Color("d2bf98") if crab else Color("8d7154"))
			ci.draw_circle(Vector2.ZERO, s * 0.16 * k, Color("1d1813"))
			ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
			for j in (10 if crab else 5):
				var a := TAU * j / (10.0 if crab else 5.0) + 0.3
				ci.draw_circle(P.call(0.5 + cos(a) * 0.36 * k, 0.55 + sin(a) * 0.24 * k), s * (0.018 if crab else 0.03), Color("c9b48c") if crab else Color("8d7154"))
		"nibble":
			ci.draw_line(P.call(0.18, 0.68), P.call(0.82, 0.36), Color("6a4e36"), s * 0.07, true)
			ci.draw_line(P.call(0.46, 0.54), P.call(0.58, 0.48), Color("e2cf9f"), s * 0.075, true)
			ci.draw_line(P.call(0.66, 0.44), P.call(0.74, 0.22), Color("6a4e36"), s * 0.03, true)
			for q in [[0.42, 0.72], [0.55, 0.68], [0.62, 0.74], [0.36, 0.62]]:
				ci.draw_rect(Rect2(P.call(q[0], q[1]), Vector2(s * 0.035, s * 0.02)), Color("d9c59a"), true)
		"tower":
			var rows := [[5, 0.74, 0.085], [4, 0.63, 0.075], [3, 0.53, 0.065], [2, 0.44, 0.055], [1, 0.36, 0.05]]
			var cols := [Color("a29d93"), Color("8c877d"), Color("b7b0a2"), Color("7d786f")]
			for ri in rows.size():
				var n: int = rows[ri][0]
				for j in n:
					var x := 0.5 + (j - (n - 1) * 0.5) * float(rows[ri][2]) * 1.7
					ci.draw_circle(P.call(x, rows[ri][1]), s * float(rows[ri][2]), cols[(j + ri) % 4])
					ci.draw_arc(P.call(x, rows[ri][1]), s * float(rows[ri][2]), 0, TAU, 16, Color(0.3, 0.28, 0.25, 0.6), maxf(1.0, s * 0.008), true)
		"nest":
			ci.draw_set_transform(P.call(0.5, 0.56), 0.0, Vector2(1.0, 0.55))
			ci.draw_circle(Vector2.ZERO, s * 0.32, Color("7b5d3c"))
			ci.draw_circle(Vector2.ZERO, s * 0.2, Color("a78a5e"))
			ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
			for j in 9:
				var a := TAU * j / 9.0
				ci.draw_line(P.call(0.5 + cos(a) * 0.22, 0.56 + sin(a) * 0.12), P.call(0.5 + cos(a + 0.6) * 0.36, 0.56 + sin(a + 0.6) * 0.2), Color("5e452c"), s * 0.012, true)
		"sound":
			ci.draw_circle(P.call(0.5, 0.5), s * 0.04, ink)
			for j in 3:
				var rr := s * (0.12 + j * 0.1)
				ci.draw_arc(P.call(0.5, 0.5), rr, -0.7, 0.7, 16, Color(ink, 1.0 - j * 0.25), s * 0.025, true)
				ci.draw_arc(P.call(0.5, 0.5), rr, PI - 0.7, PI + 0.7, 16, Color(ink, 1.0 - j * 0.25), s * 0.025, true)
		_:
			var c := Color("6f7f97") if zone == "field" else Color("5a4634")
			for j in 5:
				var side := 1.0 if j % 2 == 0 else -1.0
				var p: Vector2 = P.call(0.5 + side * 0.08 + (j - 2) * 0.08, 0.86 - j * 0.17)
				_print(ci, p, s, kind, c, -0.45)


static func _print(ci: CanvasItem, p: Vector2, s: float, kind: String, c: Color, rot: float) -> void:
	ci.draw_set_transform(p, rot, Vector2.ONE)
	match kind:
		"bird":
			for a in [-0.6, 0.0, 0.6]:
				ci.draw_line(Vector2.ZERO, Vector2(sin(a), -cos(a)) * s * 0.075, c, s * 0.018, true)
			ci.draw_line(Vector2.ZERO, Vector2(0, s * 0.03), c, s * 0.016, true)
		"crab":
			for k in 3:
				ci.draw_circle(Vector2(k * s * 0.025 - s * 0.025, 0), s * 0.01, c)
		_:
			ci.draw_set_transform(p, rot, Vector2(0.8, 1.0))
			ci.draw_circle(Vector2.ZERO, s * 0.035, c)
			ci.draw_set_transform(p, rot, Vector2.ONE)
			for a in [-0.75, -0.25, 0.25, 0.75]:
				ci.draw_circle(Vector2(sin(a), -cos(a)) * s * 0.055, s * 0.013, c)
	ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


static func _feather(ci: CanvasItem, P: Callable, s: float, cx: float, cy: float, rot: float, k: float) -> void:
	var c: Vector2 = P.call(cx, cy)
	ci.draw_set_transform(c, rot, Vector2.ONE * k)
	var L := s * 0.36
	var vane := PackedVector2Array()
	for j in 13:
		var u := float(j) / 12.0
		vane.append(Vector2(sin(u * PI) * s * 0.075 + s * 0.01, -L + u * 2.0 * L * 0.9))
	for j in 13:
		var u := 1.0 - float(j) / 12.0
		vane.append(Vector2(-sin(u * PI) * s * 0.06, -L + u * 2.0 * L * 0.9))
	ci.draw_colored_polygon(vane, Color("b8ab96"))
	var tip := PackedVector2Array()
	for q in vane:
		if q.y < -L * 0.45:
			tip.append(q)
	if tip.size() > 2:
		ci.draw_colored_polygon(tip, Color("3d3630"))
	ci.draw_line(Vector2(0, -L), Vector2(0, L), Color("f4efe4"), maxf(1.5, s * 0.012), true)
	ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
