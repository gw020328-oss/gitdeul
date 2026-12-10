class_name UiMap
extends UiSheet
## 지도. 이 판의 구역을 한 장씩 큰 카드로 보이고 옆으로 넘겨 고름(GD-46, 3차 회의 민영 "넘겨서 클릭하는 식으로 더 예쁘게", 규원 "스와이프로").
## 카드 한 장: 구역의 판 그림(내가 칠한 칸 그대로), 계절, 깃든 이웃의 수, 다음 구역을 여는 열쇠 이웃과 남은 단계(레퍼런스 스타듀밸리의 꾸러미).
## 아직 안 열린 구역은 잠긴 카드로 보이고 무엇을 하면 열리는지 말함. 넘기기: 손가락이나 마우스로 끌기, 옆 카드 누르기, 아래의 앞뒤 단추와 점,
## 키보드 왼쪽 오른쪽(Q, E), 휠. Enter는 지금 카드의 가기.
## 이 판이 지도를 두고 구역이 둘 이상일 때 열림(GameUi.map_available).
## 팀 열쇠(Game.team_key)를 켜면 안 열린 구역에도 '팀 열쇠로 엶'과 가기 단추가 붙음. 가기를 누르면 열고 감.

## 지금 보는 카드의 차례(열린 채 다시 지어도 그 카드를 지킴)
var _idx := 0
var pager: Pager
var dots: Dots
## 앞서 맞춘 넘기는 칸의 높이(다시 지어도 처음부터 그 높이로)
var _fit_h := 0.0


func _init() -> void:
	wide = true


func title() -> String:
	var s: Dictionary = Game.state
	return (str(s.park) if Num.truthy(s.get("park")) else "깃들 보호구역") + " 지도"


func _fill(b: VBoxContainer) -> void:
	var ids := GameUi.map_zone_ids()
	_idx = clampi(_idx, 0, maxi(0, ids.size() - 1))
	pager = Pager.new()
	pager.name = "Pager"
	pager.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pager.custom_minimum_size = Vector2(0, _fit_h if _fit_h > 0.0 else _pager_h())
	pager.gap = float(m.gap) * 1.5
	b.add_child(pager)
	var cards := Control.new()
	cards.name = "Cards"
	cards.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cards.set_anchors_preset(Control.PRESET_FULL_RECT)
	pager.add_child(cards)
	for zid in ids:
		cards.add_child(_card(zid))
	pager.cards = cards
	pager.pos = float(_idx)
	pager.changed.connect(_on_page)
	# 아래 줄: 앞 단추, 점, 뒤 단추
	var nav := UiKit.hbox(m.gap)
	nav.name = "Nav"
	nav.alignment = BoxContainer.ALIGNMENT_CENTER
	b.add_child(nav)
	var pv := UiKit.button("", "prev", m, "Flat")
	pv.name = "Prev"
	pv.tooltip_text = "앞 구역"
	pv.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	pv.pressed.connect(func(): pager.step(-1))
	nav.add_child(pv)
	dots = Dots.new()
	dots.name = "Dots"
	dots.zones = ids
	dots.cur = _idx
	dots.custom_minimum_size = Vector2(float(m.btn) * 0.5 * ids.size() + float(m.gap), float(m.btn))
	dots.picked.connect(func(i): pager.go_to(i))
	nav.add_child(dots)
	var nx := UiKit.button("", "next", m, "Flat")
	nx.name = "Next"
	nx.tooltip_text = "다음 구역"
	nx.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	nx.pressed.connect(func(): pager.step(1))
	nav.add_child(nx)
	_fit_pager.call_deferred(nav)


## 창이 자리를 잡은 뒤 넘기는 칸의 높이를 굴림 칸에 맞춤(카드 한 장이 굴림 없이 다 보이게)
func _fit_pager(nav: Control) -> void:
	if not is_inside_tree():
		return
	await get_tree().process_frame
	if not is_instance_valid(pager) or not is_instance_valid(scroll) or not is_instance_valid(nav):
		return
	var h := scroll.size.y - nav.get_combined_minimum_size().y - float(m.gap) - 2.0
	_fit_h = maxf(float(m.btn) * 3.0, h)
	pager.custom_minimum_size.y = _fit_h
	pager._layout()
	# 낮은 화면에서 카드의 글이 칸보다 길면 칸을 늘림(굴림 칸이 받음). 글 줄바꿈이 자리 잡은 뒤에 잼
	await get_tree().process_frame
	if not is_instance_valid(pager):
		return
	var tall := 0.0
	# 숨긴 먼 카드는 글 줄바꿈의 너비가 없어 키가 터무니없이 나오므로 보이는 카드만 잼
	for c in pager.cards.get_children():
		if (c as Control).visible:
			tall = maxf(tall, (c as Control).get_combined_minimum_size().y)
	if tall > pager.custom_minimum_size.y + 0.5:
		pager.custom_minimum_size.y = tall
		pager._layout()


## 넘기는 칸의 높이: 창 안에서 제목 줄과 아래 줄을 뺀 만큼(폰은 한 장이 굴림 없이 다 보이게)
func _pager_h() -> float:
	var vp := get_viewport_rect().size
	var avail := vp.y * 0.86
	if ui.is_phone():
		avail = vp.y - _mg.position.y - _mg.size.y
	var chrome := float(m.btn) * 2.0 + float(m.gap) * 3.0 + float(m.pad) * 2.0 + float(m.title) * 0.6
	return maxf(float(m.btn) * 3.0, avail - chrome)


func _on_page(i: int) -> void:
	_idx = i
	if dots != null:
		dots.cur = i
		dots.queue_redraw()


## 지금 보는 카드의 구역 id
func current_zone() -> String:
	var ids := GameUi.map_zone_ids()
	return str(ids[_idx]) if _idx < ids.size() else ""


## 구역 카드 한 장
func _card(zid: String) -> Control:
	var s: Dictionary = Game.state
	var z: Dictionary = Game.content.zone(zid)
	var here := zid == ui.zone_id()
	var shut := not Num.truthy(s.z.get(zid, {}).get("open"))
	var c := PanelContainer.new()
	c.name = "Zone_" + zid
	c.mouse_filter = Control.MOUSE_FILTER_PASS
	var bg: Color = NotebookTheme.C.paper_2 if shut else NotebookTheme.C.paper_hi
	var edge: Color = NotebookTheme.C.accent if here else NotebookTheme.C.line
	c.add_theme_stylebox_override("panel", NotebookTheme.card(m, bg, edge))
	var row := UiKit.hbox(float(m.gap) * 1.2)
	c.add_child(row)
	var art := ZoneArt.new()
	art.name = "Art"
	art.ui = ui
	art.zone = zid
	art.locked = shut and not Game.team_key()
	art.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	art.size_flags_vertical = Control.SIZE_EXPAND_FILL
	art.size_flags_stretch_ratio = 0.9
	row.add_child(art)
	var v := UiKit.vbox(float(m.gap) * 0.5)
	v.name = "Info"
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.size_flags_stretch_ratio = 1.1
	row.add_child(v)
	# 머리: 구역 기호와 이름, 계절과 지금 여기
	var hd := UiKit.hbox(float(m.gap) * 0.5)
	v.add_child(hd)
	hd.add_child(UiKit.icon(UiKit.ZONE_ICON.get(zid, "hex"), float(m.icon), NotebookTheme.zone_color(zid)))
	var nm := UiKit.label(str(z.name), "Title")
	nm.name = "Name"
	hd.add_child(nm)
	var tags := PackedStringArray([str(z.get("season", "")) + "의 구역"])
	if here:
		tags.append("지금 여기")
	elif shut:
		tags.append("잠겨 있어요")
	var tg := UiKit.label(" · ".join(tags), "Small", NotebookTheme.C.accent if here else NotebookTheme.C.ink_2)
	tg.name = "Tags"
	v.add_child(tg)
	# 깃든 이웃의 수
	var sps := GameUi.shown_species(zid)
	var settled := sps.filter(func(sp): return float(s.rec.get(sp.id, 0)) >= 3).size()
	var cnt := UiKit.hbox(float(m.gap) * 0.4)
	cnt.name = "Count"
	cnt.add_child(UiKit.Stage.new(3, "done" if settled > 0 else "off", float(m.icon) * 0.8))
	var cl := UiKit.label("깃든 이웃 " + str(settled) + " / " + str(sps.size()), "")
	cl.name = "Settled"
	cnt.add_child(cl)
	v.add_child(cnt)
	# 열쇠: 안 열린 구역은 앞 구역의 어려운 발길, 열린 구역은 다음 구역을 여는(또는 완성하는) 어려운 발길
	var prev := _zone_by_order(float(z.get("order", 0)) - 1.0)
	var next := _zone_by_order(float(z.get("order", 0)) + 1.0)
	if shut:
		var how := UiKit.para(str(prev.get("name", "앞 구역")) + "의 어려운 발길 이웃 하나가 깃들면 열려요." if not prev.is_empty() else "아직 열리지 않았어요.", "")
		how.name = "How"
		v.add_child(how)
		if not prev.is_empty():
			v.add_child(_key_rows(prev, true))
	elif Game.is_zone_done(zid):
		var p := UiKit.para("완성했어요. 솟대가 섰어요. 어려운 발길이 모두 깃들었어요.", "")
		p.name = "State"
		v.add_child(p)
	else:
		var next_open := next.is_empty() or Num.truthy(s.z.get(str(next.id), {}).get("open"))
		var head := "완성까지: 어려운 발길이 모두 깃들면 돼요."
		if not next_open:
			head = Text.josa(str(next.name), "을/를") + " 여는 열쇠: 이 가운데 하나가 깃들면 돼요."
		var p2 := UiKit.para(head, "Small")
		p2.name = "State"
		v.add_child(p2)
		v.add_child(_key_rows(z, not next_open))
	var names := PackedStringArray()
	for id in s.get("names", {}):
		var n: Dictionary = s.names[id]
		if str(n.get("zone", "")) == zid:
			names.append(str(n.name))
	if names.size() > 0:
		v.add_child(UiKit.para("이름을 지은 자리: " + ", ".join(names), "Small"))
	var sp := Control.new()
	sp.size_flags_vertical = Control.SIZE_EXPAND_FILL
	sp.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(sp)
	if shut and Game.team_key():
		var tk := UiKit.label("팀 열쇠로 엶", "Small", NotebookTheme.C.ink_2)
		tk.name = "TeamOpen"
		v.add_child(tk)
	if not here and (not shut or Game.team_key()):
		var go := UiKit.button(Text.josa(str(z.name), "으로/로") + " 가기", "", m, "Primary")
		go.name = "Go"
		go.pressed.connect(func(): _go(zid))
		v.add_child(go)
	return c


## 열쇠 줄: 어려운 발길 이웃마다 세 단계 표시와 남은 단계. any 면 "하나만", 아니면 "모두"
func _key_rows(zone: Dictionary, any: bool) -> Control:
	var s: Dictionary = Game.state
	var box := UiKit.vbox(float(m.gap) * 0.3)
	box.name = "Keys"
	var shown := GameUi.shown_species(str(zone.id)).map(func(x): return str(x.id))
	var hard: Array = zone.get("hard", []).filter(func(h): return str(h.id) in shown)
	# 가장 가까운 이웃이 위로
	hard.sort_custom(func(a, b): return float(s.rec.get(a.id, 0)) > float(s.rec.get(b.id, 0)))
	for h in hard:
		var rec := clampi(int(float(s.rec.get(h.id, 0))), 0, 3)
		var r := UiKit.hbox(float(m.gap) * 0.3)
		r.name = "Key_" + str(h.id)
		for i in [1, 2, 3]:
			r.add_child(UiKit.Stage.new(i, UiKit.stage_state(str(h.id), i), float(m.icon) * 0.95))
		var nl := UiKit.label(str(h.name), "")
		r.add_child(nl)
		var left := 3 - rec
		var rest := UiKit.label("깃들었어요" if left <= 0 else ("깃듦까지 " + ["", "한", "두", "세"][left] + " 단계"), "Small", NotebookTheme.C.stg_settle if left <= 0 else NotebookTheme.C.ink_2)
		rest.name = "Left"
		r.add_child(rest)
		box.add_child(r)
	if hard.size() > 1:
		box.add_child(UiKit.label("하나만 깃들어도 열려요" if any else "모두 깃들어야 해요", "Small", NotebookTheme.C.ink_2))
	return box


func _zone_by_order(o: float) -> Dictionary:
	for zid in GameUi.shown_zone_ids():
		var z: Dictionary = Game.content.zone(zid)
		if float(z.get("order", 0)) == o:
			return z
	return {}


func _go(zid: String) -> void:
	var shut := not Num.truthy(Game.state.z.get(zid, {}).get("open"))
	close()
	if shut:
		ui.team_go(zid)
	else:
		ui.go_zone(zid)


func buttons() -> Array:
	return []


func open_map() -> void:
	if not ui.map_available():
		return
	_idx = maxi(0, GameUi.map_zone_ids().find(ui.zone_id()))
	Bus.map_open.emit()
	# 지금 구역의 전경을 새로 찍음(뒤에서 작은 그림 한 장. 다 찍히면 그 카드만 다시 그림)
	ZoneShot.shoot(ui, ui.zone_id(), _on_shot)
	open()


func _on_shot(zid: String) -> void:
	if not visible or pager == null or pager.cards == null:
		return
	var c := pager.cards.get_node_or_null("Zone_" + zid)
	var art: Control = c.find_child("Art", true, false) if c != null else null
	if art != null:
		art.queue_redraw()


## 키보드로 넘기기(왼쪽 오른쪽 화살표, Q, E), Enter로 가기
func _unhandled_input(e: InputEvent) -> void:
	if visible and pager != null and e is InputEventKey and e.is_pressed():
		var d := 0
		if e.is_action_pressed("ui_left", false, true) or e.is_action_pressed("turn_left", false, true):
			d = -1
		elif e.is_action_pressed("ui_right", false, true) or e.is_action_pressed("turn_right", false, true):
			d = 1
		if d != 0:
			pager.step(d)
			get_viewport().set_input_as_handled()
			return
		if e.is_action_pressed("ui_accept", false, true):
			var card := pager.current_card()
			var go: Button = card.find_child("Go", false, false) as Button if card != null else null
			if go == null and card != null:
				go = card.find_child("Go", true, false) as Button
			if go != null:
				go.pressed.emit()
			get_viewport().set_input_as_handled()
			return
	super._unhandled_input(e)


## 넘기는 칸: 카드를 가로로 늘어놓고 지금 카드는 가운데 크게, 옆 카드는 조금 작고 옅게 걸쳐 보임
class Pager:
	extends Control
	signal changed(i: int)
	var cards: Control
	## 지금 자리(실수. 끄는 동안 카드 사이)
	var pos := 0.0
	var gap := 24.0
	var _press := false
	var _moved := false
	var _start := Vector2.ZERO
	var _pos0 := 0.0
	var _vel := 0.0
	var _tw: Tween
	var _wheel_t := 0

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_STOP
		clip_contents = true
		resized.connect(_layout)
		_layout.call_deferred()

	func count() -> int:
		return cards.get_child_count() if cards != null else 0

	func index() -> int:
		return clampi(roundi(pos), 0, maxi(0, count() - 1))

	func current_card() -> Control:
		return cards.get_child(index()) as Control if count() > 0 else null

	func card_w() -> float:
		var k := 0.8 if count() > 1 else 1.0
		return size.x * k

	func step(d: int) -> void:
		go_to(index() + d)

	func go_to(i: int, animate: bool = true) -> void:
		i = clampi(i, 0, maxi(0, count() - 1))
		if _tw != null and _tw.is_valid():
			_tw.kill()
		if not animate or not is_inside_tree():
			pos = float(i)
			_layout()
		else:
			_tw = create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
			_tw.tween_method(func(p: float):
				pos = p
				_layout(), pos, float(i), 0.28)
		changed.emit(i)

	func _layout() -> void:
		if cards == null:
			return
		var cw := card_w()
		var n := count()
		for i in n:
			var c := cards.get_child(i) as Control
			var d := float(i) - pos
			c.size = Vector2(cw, size.y)
			c.position = Vector2(size.x * 0.5 + d * (cw + gap) - cw * 0.5, 0.0)
			var a := clampf(absf(d), 0.0, 1.0)
			var sc := lerpf(1.0, 0.88, a)
			c.pivot_offset = c.size * 0.5
			c.scale = Vector2(sc, sc)
			c.modulate.a = lerpf(1.0, 0.6, a)
			# 카드 하나 넘게 떨어진 것은 그리지 않음(누름도 받지 않게)
			c.visible = absf(d) < 1.6

	func _gui_input(e: InputEvent) -> void:
		if e is InputEventMouseButton:
			var mb := e as InputEventMouseButton
			if mb.button_index == MOUSE_BUTTON_LEFT:
				if mb.pressed:
					_press = true
					_moved = false
					_start = mb.position
					_pos0 = pos
					_vel = 0.0
					if _tw != null and _tw.is_valid():
						_tw.kill()
				elif _press:
					_press = false
					if _moved:
						_release()
						accept_event()
					else:
						_tap(mb.position)
			elif mb.pressed and mb.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_LEFT, MOUSE_BUTTON_WHEEL_DOWN, MOUSE_BUTTON_WHEEL_RIGHT]:
				# 휠 한 번에 한 장(트랙패드처럼 잇달아 오면 0.25초에 한 번만)
				var now := Time.get_ticks_msec()
				if now - _wheel_t > 250:
					_wheel_t = now
					step(-1 if mb.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_LEFT] else 1)
				accept_event()
		elif e is InputEventMouseMotion and _press:
			var mm := e as InputEventMouseMotion
			var dx := mm.position.x - _start.x
			if not _moved and absf(dx) > maxf(12.0, size.x * 0.015):
				_moved = true
			if _moved:
				var unit := card_w() + gap
				pos = clampf(_pos0 - dx / unit, -0.35, float(count() - 1) + 0.35)
				_vel = mm.velocity.x
				_layout()
				accept_event()

	func _release() -> void:
		var unit := card_w() + gap
		var t := roundi(pos)
		# 빠르게 튕기면 반 장을 못 넘겨도 다음 장으로
		if absf(_vel) > unit * 1.2:
			t = roundi(_pos0) + (-1 if _vel > 0.0 else 1)
		go_to(clampi(t, roundi(_pos0) - 1, roundi(_pos0) + 1))

	## 옆 카드를 누르면 그 카드로
	func _tap(p: Vector2) -> void:
		var cw := card_w()
		var x0 := size.x * 0.5 - cw * 0.5
		if p.x < x0:
			step(-1)
		elif p.x > x0 + cw:
			step(1)


## 몇째 카드인지 보이는 점. 지금 카드는 길게, 안 열린 구역은 속이 빈 점. 누르면 그 카드로
class Dots:
	extends Control
	signal picked(i: int)
	var zones: Array = []
	var cur := 0

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_STOP

	func _slot() -> float:
		return size.x / maxf(1.0, zones.size())

	func _draw() -> void:
		var C := NotebookTheme.C
		var r := minf(_slot() * 0.16, size.y * 0.12)
		for i in zones.size():
			var zid: String = zones[i]
			var c := Vector2(_slot() * (i + 0.5), size.y * 0.5)
			var col := NotebookTheme.zone_color(zid)
			var shut := not Num.truthy(Game.state.z.get(zid, {}).get("open"))
			if i == cur:
				draw_rect(Rect2(c.x - r * 2.2, c.y - r, r * 4.4, r * 2.0), col)
				draw_circle(Vector2(c.x - r * 2.2, c.y), r, col)
				draw_circle(Vector2(c.x + r * 2.2, c.y), r, col)
			elif shut:
				draw_arc(c, r * 0.85, 0, TAU, 24, Color(C.ink_2, 0.6), maxf(1.5, r * 0.3), true)
			else:
				draw_circle(c, r, Color(col, 0.55))

	func _gui_input(e: InputEvent) -> void:
		if e is InputEventMouseButton and (e as InputEventMouseButton).pressed and (e as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
			picked.emit(clampi(int((e as InputEventMouseButton).position.x / _slot()), 0, zones.size() - 1))
			accept_event()


## 구역 그림: 찍어 둔 전경(ZoneShot)이 있으면 그것. 없으면 구역 빛깔의 바탕 위에 내가 칠한 판(큰 육각형 안의 칸)과 이름을 지은 자리. 잠긴 구역은 빛을 빼고 자물쇠를 그림
class ZoneArt:
	extends Control
	var ui: GameUi
	var zone := ""
	var locked := false
	## 한 해의 변화가 씀: 지금 판 대신 그릴 판과, 찍어 둔 전경 대신 쓸 그림. own이면 지도의 전경을 쓰지 않음
	var own := false
	var board := {}
	var pic: Texture2D = null

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		resized.connect(queue_redraw)

	func _gray(c: Color) -> Color:
		var l := c.get_luminance()
		return Color(l, l, l).lerp(Color(NotebookTheme.C.paper_2), 0.35) if locked else c

	func _draw() -> void:
		var C := NotebookTheme.C
		var zc := NotebookTheme.zone_color(zone)
		# 바탕: 위는 옅게, 아래는 짙게(하늘과 땅)
		var top := _gray(zc.lerp(C.paper_hi, 0.72))
		var bot := _gray(zc.lerp(C.paper, 0.35))
		var cols := PackedColorArray([top, top, bot, bot])
		var rect := PackedVector2Array([Vector2.ZERO, Vector2(size.x, 0), size, Vector2(0, size.y)])
		draw_polygon(rect, cols)
		# 찍어 둔 전경이 있으면 그것을 꽉 차게(넘치는 쪽을 잘라) 그림. 잠긴 구역과 아직 안 찍힌 구역은 아래의 납작한 판
		var photo: Texture2D = pic if own else (null if locked else ZoneShot.texture(zone))
		if photo != null:
			var ts := photo.get_size()
			var k := maxf(size.x / ts.x, size.y / ts.y)
			var src_sz := size / k
			draw_texture_rect_region(photo, Rect2(Vector2.ZERO, size), Rect2((ts - src_sz) * 0.5, src_sz))
			var fr := PackedVector2Array([Vector2.ZERO, Vector2(size.x, 0), size, Vector2(0, size.y), Vector2.ZERO])
			draw_polyline(fr, Color(zc, 0.8), maxf(2.0, size.x * 0.006))
			return
		# 구퉁이의 큰 구역 기호(옅게)
		var ic := UiKit.tex(UiKit.ZONE_ICON.get(zone, "hex"))
		var isz := minf(size.x, size.y) * 0.34
		draw_texture_rect(ic, Rect2(Vector2(size.x - isz * 1.05, size.y * 0.04), Vector2(isz, isz)), false, Color(C.paper_hi, 0.35))
		# 판: 큰 육각형 안에 칸
		var s: Dictionary = Game.state
		var Z: Dictionary = board if own else s.z.get(zone, {})
		var sq3 := sqrt(3.0)
		var c := size * 0.5 + Vector2(0, size.y * 0.04)
		var rb := minf(size.x * 0.5, size.y * 0.5 / (sq3 * 0.5)) * 0.84
		var pts := Hex.corners(c.x, c.y, rb, true)
		# 그림자
		var sh := PackedVector2Array()
		for p in pts:
			sh.append(p + Vector2(0, rb * 0.06))
		draw_colored_polygon(sh, Color(C.shadow, 0.5))
		draw_colored_polygon(pts, _gray(zc.lerp(C.paper, 0.55)))
		var rings := float(Z.get("rings", 3))
		var rr := rb * 0.92 / (sq3 * (rings + 0.5))
		var kk := rr / Hex.R()
		var tiles: Dictionary = Z.get("tiles", {})
		for key in tiles:
			var p: Vector2 = Hex.center_k(key) * kk + c
			draw_colored_polygon(Hex.corners(p.x, p.y, rr * 0.94, false), _gray(ui.swatch(str(tiles[key]))))
		var ring := pts.duplicate()
		ring.append(pts[0])
		draw_polyline(ring, _gray(zc), maxf(2.0, rb * 0.025), true)
		if own:
			return
		if not locked:
			for id in s.get("names", {}):
				var nm: Dictionary = s.names[id]
				if str(nm.get("zone", "")) != zone or not nm.has("cell"):
					continue
				var q: Vector2 = Hex.center_k(str(nm.cell)) * kk + c
				draw_circle(q, maxf(3.0, rr * 0.45), Color.WHITE)
				draw_circle(q, maxf(2.0, rr * 0.32), Color("b8623e"))
			return
		# 자물쇠: 고리와 몸통
		var lw := rb * 0.36
		var body := Rect2(c.x - lw * 0.5, c.y - lw * 0.1, lw, lw * 0.8)
		draw_arc(Vector2(c.x, body.position.y), lw * 0.3, PI, TAU, 24, C.ink_2, lw * 0.11, true)
		draw_rect(body, C.ink_2)
		draw_circle(Vector2(c.x, body.position.y + lw * 0.34), lw * 0.09, C.paper_2)
