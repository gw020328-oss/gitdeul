class_name UiSettings
extends UiSheet
## 설정(웹 판 UI.settings). 첫 판 몫: 걷는 방식, 그래픽, 소리, 둘러보는 빠르기, 이름, 첫 아침 다시 보기, 처음부터 다시.
## 네모난 글자 칸 없이 수첩의 항목 줄, 붓 자국·연필 밑줄 선택, 밑줄 기입란으로 짜임.
## 걷는 방식은 기기 설정 controls/walk_mode(Settings.WALK_TAP, WALK_STICKS. modes/walk/README.md). 처음은 누른 곳으로 걷기.
## 웹 판의 파일 내보내기와 "이 데모에 대하여"는 뺌(앱에 맞지 않고, 다른 구역 이야기가 들어 있어서).
## 맨 아래 판 줄(Version)을 일곱 번 누르면 팀 열쇠가 켜지고 꺼짐(이 판이 teamTools를 둘 때만. Game.set_team_key).
## 켜면 '팀 도구' 묶음: 아침으로 넘기기, 돈 +50, 시간 빠르기(Sim.dev_speed). 쓰면 그 판에 flags.team_key를 남김.

const QUALITY_PHONE := [["phone_low", "낮음"], ["phone_mid", "보통"]]
const QUALITY_PC := [["pc_low", "낮음"], ["pc_mid", "보통"], ["pc_high", "높음"]]

var keeper_edit: LineEdit
var park_edit: LineEdit
var confirm_reset := false
## 판 줄을 누른 횟수(일곱 번이면 팀 열쇠를 켜고 끔)
var version_taps := 0
## 바깥 주소를 여는 손(Error를 돌려줌). 시험이 바꿔 끼움(시험에서 진짜로 열면 브라우저가 뜸)
var opener: Callable = OS.shell_open
const TEAM_TAPS := 7
const TEAM_SPEEDS := [["1", "1배"], ["4", "4배"], ["12", "12배"]]


func title() -> String:
	return "설정"


func _init() -> void:
	compact = true


## 굴린 자리 지키기. 고르는 단추나 팀 열쇠로 창을 다시 채워도 맨 위로 튀지 않게(12월 8일 폰 시험: 일곱째 누름 뒤 맨 위로 튀어
## 다음 누름이 '느리게'에 닿음). 팀 열쇠를 켜고 끄면 화면 틀을 다시 지어 이 창도 새로 열리므로 static에 남김. -1 없음, -2 맨 아래
static var _keep_scroll := -1
var _fresh := false


func open() -> void:
	var vp := get_viewport_rect().size
	compact_w = (0.56 if vp.x >= 2100.0 else 0.66) if (ui != null and ui.is_phone()) else 0.52
	_fresh = true
	super.open()


func rebuild() -> void:
	var at := -1
	if not _fresh and scroll != null and is_instance_valid(scroll):
		at = scroll.scroll_vertical
	_fresh = false
	if _keep_scroll != -1:
		at = _keep_scroll
		_keep_scroll = -1
	super.rebuild()
	if at != -1:
		_restore_scroll(at)


func _restore_scroll(at: int) -> void:
	var sc := scroll
	# 작은 창(_place_compact)의 높이가 정해진 뒤에 굴림(바로 하면 아직 굴릴 길이가 없음)
	for i in 3:
		await get_tree().process_frame
		if not is_instance_valid(sc) or sc != scroll:
			return
		sc.scroll_vertical = int(sc.get_v_scroll_bar().max_value) if at == -2 else at


func _fill(b: VBoxContainer) -> void:
	var s: Dictionary = Game.state
	var phone := ui != null and ui.is_phone()
	var gap := float(m.gap)
	var lbl_w := float(m.body) * (7.2 if phone else 7.6)
	confirm_reset = false

	b.add_child(RuleLine.new(true, 8.0 if phone else 6.0))

	# 1. 조작과 화면
	var walk_col := _row(b, "걷는 방식", lbl_w)
	_seg(walk_col, "WalkMode", [[Settings.WALK_TAP, "누른 곳으로 걷기"], [Settings.WALK_STICKS, "막대로 걷기"]], Game.settings.walk_mode(), func(v): Game.settings.set_value("controls/walk_mode", v))
	# 1인칭으로 걷기(GD-67): 켜고 끄는 단추 하나. 처음은 꺼짐(3인칭 중간 시점). 값은 기기 설정 controls/walk_first
	var fp := WalkMode.first_person()
	var fb := _choice_btn("내 눈으로 보며 걷기", fp)
	fb.name = "WalkFirst"
	fb.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	fb.set_meta("on", fp)
	fb.pressed.connect(func():
		set_first_person(not WalkMode.first_person())
		rebuild())
	walk_col.add_child(fb)

	var gfx_col := _row(b, "화면", lbl_w)
	var q: String = Game.quality_tier()
	_seg(gfx_col, "Quality", QUALITY_PHONE if phone else QUALITY_PC, q, func(v):
		Game.settings.set_value("graphics/quality", v)
		Game.apply_graphics())
	gfx_col.add_child(UiKit.para("화면이 끊기면 낮음으로 바꿔 보세요.", "Small"))

	var snd_col := _row(b, "소리", lbl_w)
	var snd: bool = Num.truthy(s.settings.get("sound", true))
	_seg(snd_col, "Sound", [["on", "켜기"], ["off", "끄기"]], "on" if snd else "off", func(v):
		s.settings.sound = v == "on"
		Game.store.save())

	var look_col := _row(b, "둘러보는 빠르기", lbl_w)
	var look := float(s.settings.get("look", 1))
	var cur := "1"
	if look < 0.8:
		cur = "0.6"
	elif look > 1.2:
		cur = "1.5"
	_seg(look_col, "Look", [["0.6", "느리게"], ["1", "보통"], ["1.5", "빠르게"]], cur, func(v):
		s.settings.look = float(v)
		Game.store.save())

	b.add_child(RuleLine.new(false, 8.0 if phone else 6.0))

	# 2. 이름과 꾸미기
	var name_col := _row(b, "이름", lbl_w)
	var nh := HFlowContainer.new()
	nh.add_theme_constant_override("h_separation", int(gap * 0.9))
	nh.add_theme_constant_override("v_separation", int(gap * 0.6))
	name_col.add_child(nh)
	keeper_edit = _edit(nh, "Keeper", str(s.get("keeper", "")), "지킴이", 10)
	park_edit = _edit(nh, "Park", str(s.get("park", "")), "깃들 보호구역", 14)
	var nb := _action_btn("바꾸기")
	nb.name = "Names"
	nb.pressed.connect(_names)
	nh.add_child(nb)
	# 주인공 꾸미기(GD-67). 창은 겹쳐 띄우지 않으므로 설정을 닫고 엶
	var lb := _action_btn("주인공 꾸미기")
	lb.name = "Dress"  # "Look"은 둘러보는 빠르기 줄의 이름
	lb.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	lb.pressed.connect(open_look)
	name_col.add_child(lb)

	b.add_child(RuleLine.new(false, 8.0 if phone else 6.0))

	# 3. 안내와 알림
	var tut_col := _row(b, "안내", lbl_w)
	var tut_btns := HFlowContainer.new()
	tut_btns.add_theme_constant_override("h_separation", int(gap * 1.0))
	tut_btns.add_theme_constant_override("v_separation", int(gap * 0.6))
	tut_col.add_child(tut_btns)
	var tb := _action_btn("첫 아침 다시 보기")
	tb.name = "Tutorial"
	tb.pressed.connect(func():
		close()
		if ui.tutorial != null:
			ui.tutorial.start(true))
	tut_btns.add_child(tb)
	var lb2 := _action_btn(UiTutorialWords.LIST_TITLE)
	lb2.name = "Lessons"
	lb2.pressed.connect(func():
		close()
		ui.open_lessons())
	tut_btns.add_child(lb2)
	# 오프닝 다시 보기(GD-46). 끝나면 시작 화면에서 "이어서 하기". 집 안에서는 카메라를 방이 쥐고 있어 두지 않음
	if ui.opening != null and not ui.in_room():
		var ob := _action_btn("첫 이야기 다시 보기")
		ob.name = "Opening"
		ob.pressed.connect(func():
			close()
			ui.play_opening(true))
		tut_btns.add_child(ob)
	tut_col.add_child(UiKit.para("첫 아침 안내를 다시 볼 수 있어요. 지금 하던 판은 그대로 두고, 들녘의 새벽으로 돌아가 한 번 더 밟아요.", "Small"))

	var info_col := _row(b, "알림", lbl_w)
	var cb := _action_btn("만든 사람과 출처")
	cb.name = "Credits"
	cb.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	cb.pressed.connect(func():
		close()
		ui.credits.open())
	info_col.add_child(cb)
	# 개인정보 처리방침과 지원: 주소가 정해지기 전(비어 있음)에는 줄이 안 나옴
	_link(info_col, "Privacy", "개인정보 처리방침", privacy_url())
	_link(info_col, "Support", "도움말과 문의", support_url())

	b.add_child(RuleLine.new(false, 8.0 if phone else 6.0))

	# 4. 저장
	var save_col := _row(b, "저장", lbl_w)
	save_col.add_child(UiKit.para("이 기기에 저절로 저장돼요. 앱을 지우면 함께 지워져요.", "Small"))
	var rb := _action_btn("처음부터 다시")
	rb.name = "Reset"
	rb.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	rb.pressed.connect(func():
		if confirm_reset:
			close()
			Game.store.reset()
			Game.store.save_now()
			if ui.intro != null:
				ui.intro.step = "names"
				ui.intro.open()
			return
		confirm_reset = true
		rb.text = "지금까지의 땅, 도감, 돈이 모두 지워져요. 한 번 더 누르면 지워요")
	save_col.add_child(rb)

	if Game.team_key():
		b.add_child(RuleLine.new(false, 8.0 if phone else 6.0))
		_team_tools(b, lbl_w)

	# 판 줄. 팀 기기에서만 일곱 번 눌러 팀 열쇠를 켬(teamTools가 없는 판에서는 그냥 글)
	var vb := UiKit.button(version_text(), "", m, "Flat")
	vb.name = "Version"
	vb.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	vb.add_theme_font_size_override("font_size", int(m.small))
	vb.add_theme_color_override("font_color", NotebookTheme.C.ink_2)
	vb.pressed.connect(_tap_version)
	b.add_child(vb)


## 수첩 한 줄: 왼쪽에 항목 이름(고정 폭), 오른쪽에 단추와 안내를 담을 세로 칸
func _row(b: VBoxContainer, head: String, lbl_w: float) -> VBoxContainer:
	var h := UiKit.hbox(float(m.gap) * 1.2)
	b.add_child(h)
	var l := UiKit.label(head, "Title", NotebookTheme.C.ink_2)
	l.add_theme_font_size_override("font_size", int(m.body))
	l.custom_minimum_size = Vector2(lbl_w, float(m.btn))
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	h.add_child(l)
	var col := UiKit.vbox(float(m.gap) * 0.65)
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(col)
	return col


## 네모 칸 없는 선택 단추: 고른 것은 테이프빛 붓 자국 + 먹빛 밑줄, 안 고른 것은 조용한 글씨
func _choice_btn(text: String, on: bool) -> Button:
	var b := UiKit.button(text, "", m, "Flat")
	var empty := StyleBoxEmpty.new()
	empty.content_margin_left = float(m.gap) * 0.9
	empty.content_margin_right = float(m.gap) * 0.9
	empty.content_margin_top = float(m.gap) * 0.35
	empty.content_margin_bottom = float(m.gap) * 0.35
	for st in ["normal", "hover", "pressed", "disabled", "focus", "hover_pressed"]:
		b.add_theme_stylebox_override(st, empty)
	var col: Color = NotebookTheme.C.ink if on else NotebookTheme.C.ink_2
	for k in ["font_color", "font_hover_color", "font_pressed_color", "font_hover_pressed_color", "font_focus_color"]:
		b.add_theme_color_override(k, col)
	if on:
		b.add_theme_font_override("font", NotebookTheme.font("title"))
	var bg := NoteBtnBg.new("on" if on else "off")
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.show_behind_parent = true
	b.add_child(bg)
	b.mouse_entered.connect(func():
		bg.hovered = true
		bg.queue_redraw())
	b.mouse_exited.connect(func():
		bg.hovered = false
		bg.queue_redraw())
	return b


## 네모 칸 없는 행동 단추: 글씨 아래 연필 밑줄
func _action_btn(text: String) -> Button:
	var b := UiKit.button(text, "", m, "Flat")
	var empty := StyleBoxEmpty.new()
	empty.content_margin_left = float(m.gap) * 0.8
	empty.content_margin_right = float(m.gap) * 0.8
	empty.content_margin_top = float(m.gap) * 0.35
	empty.content_margin_bottom = float(m.gap) * 0.35
	for st in ["normal", "hover", "pressed", "disabled", "focus", "hover_pressed"]:
		b.add_theme_stylebox_override(st, empty)
	for k in ["font_color", "font_hover_color", "font_pressed_color", "font_hover_pressed_color", "font_focus_color"]:
		b.add_theme_color_override(k, NotebookTheme.C.ink)
	var bg := NoteBtnBg.new("action")
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.show_behind_parent = true
	b.add_child(bg)
	b.mouse_entered.connect(func():
		bg.hovered = true
		bg.queue_redraw())
	b.mouse_exited.connect(func():
		bg.hovered = false
		bg.queue_redraw())
	return b


## 바깥 주소를 여는 단추. 주소가 비면 줄을 두지 않음. 누르면 바로 아래에 주소도 보여 줌(단추가 죽은 것처럼 보이지 않게)
## iOS는 내보내기 설정의 LSApplicationQueriesSchemes에 https가 있어야 열림(export_presets.cfg)
func _link(b: VBoxContainer, nm: String, text: String, url: String) -> void:
	if url == "":
		return
	var btn := _action_btn(text)
	btn.name = nm
	btn.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	btn.tooltip_text = url
	b.add_child(btn)
	var note := UiKit.label("", "Small")
	note.name = nm + "Note"
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	note.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	note.visible = false
	b.add_child(note)
	btn.pressed.connect(func(): _open_link(url, note))


func _open_link(url: String, note: Label) -> void:
	var err: int = opener.call(url)
	print("설정: 주소 열기 %s, 반환값 %d(%s)" % [url, err, error_string(err)])
	# 고도는 여는 일의 끝을 보지 않아 OK여도 안 열릴 수 있음. 그래서 주소는 늘 보여 줌
	note.text = ("주소:\n" if err == OK else "열지 못했어요. 주소:\n") + url
	note.visible = true
	# 화면 아래쪽에서 눌러도 안내가 보이게 굴림
	await get_tree().process_frame
	if is_instance_valid(note) and scroll != null and is_instance_valid(scroll):
		scroll.ensure_control_visible(note)


## 판 줄의 글: 이름과 판 번호
static func version_text() -> String:
	var v := str(ProjectSettings.get_setting("application/config/version", ""))
	return "깃들" + (" " + v if v != "" else "")


func _tap_version() -> void:
	if Game.release == null or not Game.release.team_tools:
		version_taps = 0
		return
	version_taps += 1
	if version_taps < TEAM_TAPS:
		return
	version_taps = 0
	var on := not Game.team_key()
	# 다시 열린 창에서도 판 줄이 보이는 맨 아래에 머묾
	_keep_scroll = -2
	if Game.set_team_key(on):
		Bus.toast.emit("팀 열쇠를 켰어요" if on else "팀 열쇠를 껐어요", "", 0)
		# 설정이 바뀌면 화면 틀을 다시 지으며 이 창도 새로 열림(GameUi._on_settings). 남아 있을 때만 다시 채움
		if is_inside_tree():
			rebuild()
	else:
		_keep_scroll = -1


## 팀 도구(팀 열쇠를 켰을 때만): 아침으로 넘기기, 돈 +50, 시간 빠르기
func _team_tools(b: VBoxContainer, lbl_w: float) -> void:
	var col := _row(b, "팀 도구", lbl_w)
	var h := UiKit.hbox(float(m.gap) * 0.8)
	h.name = "TeamTools"
	col.add_child(h)
	var mb := _action_btn("아침으로 넘기기")
	mb.name = "TeamMorning"
	mb.pressed.connect(func():
		Game.mark_team_key()
		close()
		ui.sleep_to_morning())
	h.add_child(mb)
	var cb := _action_btn("돈 +50")
	cb.name = "TeamMoney"
	cb.pressed.connect(func():
		Game.mark_team_key()
		Game.state.money = Game.state.money + 50
		Game.store.save()
		Bus.ui.emit())
	h.add_child(cb)
	var cur := str(int(Game.sim.dev_speed)) if Game.sim != null else "1"
	col.add_child(UiKit.label("시간 빠르기", "Small"))
	_seg(col, "TeamSpeed", TEAM_SPEEDS, cur, func(v):
		Game.mark_team_key()
		Game.sim.dev_speed = float(v))


## 처리방침과 지원 주소(G1의 Game.release). 비면 그 줄을 숨김
static func privacy_url() -> String:
	return str(Game.release.privacy_url) if Game.release != null else ""


static func support_url() -> String:
	return str(Game.release.support_url) if Game.release != null else ""


## 고르는 줄(네모 칸 없이 붓 자국과 밑줄로 고름을 보임)
func _seg(b: VBoxContainer, nm: String, opts: Array, cur: String, cb: Callable) -> void:
	var h := UiKit.hbox(float(m.gap) * 0.8)
	h.name = nm
	b.add_child(h)
	for o in opts:
		var v: String = str(o[0])
		var btn := _choice_btn(str(o[1]), v == cur)
		btn.name = nm + "_" + v
		btn.pressed.connect(func():
			cb.call(v)
			rebuild())
		h.add_child(btn)


## "1인칭으로 걷기"를 켜고 끔. 걷는 화면이 있으면 그쪽(set_first_person)이 설정에 쓰고 곧바로 따름. 없으면(시험 등) 설정에만 씀
func set_first_person(on: bool) -> void:
	var w = ui.walk_node()
	if w != null and w.has_method("set_first_person"):
		w.set_first_person(on)
	elif Game.settings != null:
		Game.settings.set_value(WalkMode.FIRST_KEY, on)


## 꾸미기 창을 지금 값으로 엶. 받는 쪽은 걷는 화면의 set_look(모형에 입히고 저장). 걷는 화면이 없으면 저장에만(Game.store.set_avatar_look)
func open_look() -> void:
	var dlg: UiLook = ui.look_dlg
	if dlg == null:
		return
	close()
	for c in dlg.picked.get_connections():
		dlg.picked.disconnect(c.callable)
	var w = ui.walk_node()
	if w != null and w.has_method("set_look"):
		dlg.picked.connect(w.set_look)
		dlg.open_with(w.get_look())
	else:
		dlg.picked.connect(func(l: Dictionary): Game.store.set_avatar_look(l))
		dlg.open_with(Game.store.avatar_look())


## 네모 테두리 없는 수첩 밑줄 기입란
func _edit(parent: Control, nm: String, val: String, ph: String, mx: int) -> LineEdit:
	var e := LineEdit.new()
	e.name = nm
	e.text = val
	e.placeholder_text = ph
	e.max_length = mx
	e.custom_minimum_size = Vector2(float(m.body) * 7.0, float(m.btn))
	e.add_theme_font_size_override("font_size", int(m.body))
	var bw := maxi(2, int(m.border))
	var norm := StyleBoxFlat.new()
	norm.bg_color = Color(0.0, 0.0, 0.0, 0.0)
	norm.border_color = Color(NotebookTheme.C.ink_2, 0.55)
	norm.border_width_bottom = bw
	norm.content_margin_left = 4.0
	norm.content_margin_right = 4.0
	norm.content_margin_bottom = 4.0
	var foc := norm.duplicate() as StyleBoxFlat
	foc.border_color = NotebookTheme.C.accent
	foc.border_width_bottom = bw + 1
	e.add_theme_stylebox_override("normal", norm)
	e.add_theme_stylebox_override("focus", foc)
	parent.add_child(e)
	return e


func _names() -> void:
	var s: Dictionary = Game.state
	var k := keeper_edit.text.strip_edges().left(10)
	var p := park_edit.text.strip_edges().left(14)
	s.keeper = k if k != "" else UiIntro.KEEPER
	s.park = p if p != "" else "깃들 보호구역"
	Game.store.save_now()
	Bus.toast.emit("이름을 바꿨어요", str(s.park) + " · " + UiIntro.keeper_line(str(s.keeper)), 0)
	Bus.ui.emit()


func buttons() -> Array:
	var b := _action_btn("닫기")
	b.custom_minimum_size.x = maxf(float(m.btn) * 2.4, b.custom_minimum_size.x)
	b.pressed.connect(close)
	return [b]


## 선택·행동 단추 뒤의 붓 자국과 연필 밑줄(네모 테두리 없음)
class NoteBtnBg:
	extends Control
	var kind := "off"  # "on", "off", "action"
	var hovered := false

	func _init(k: String = "off") -> void:
		kind = k
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var w := size.x
		var h := size.y
		var C := NotebookTheme.C
		if kind == "on":
			# 고른 항목: 테이프빛 수채화 붓 자국 + 아래 먹빛 밑줄
			draw_colored_polygon(_brush_poly(w, h), Color(C.tape, 0.65 if hovered else 0.52))
			var y := h - maxf(6.0, h * 0.16)
			draw_line(Vector2(w * 0.08, y), Vector2(w * 0.92, y - 1.0), C.ink, maxf(2.2, h * 0.036), true)
		elif kind == "action":
			if hovered:
				draw_colored_polygon(_brush_poly(w, h), Color(C.tape, 0.35))
			var y := h - maxf(6.0, h * 0.16)
			draw_line(Vector2(w * 0.06, y), Vector2(w * 0.94, y - 0.8), Color(C.ink_2, 0.68), maxf(1.5, h * 0.024), true)
		else:
			if hovered:
				var y := h - maxf(6.0, h * 0.16)
				draw_line(Vector2(w * 0.10, y), Vector2(w * 0.90, y - 0.5), Color(C.ink_2, 0.38), maxf(1.2, h * 0.02), true)

	func _brush_poly(w: float, h: float) -> PackedVector2Array:
		var pad_y := h * 0.16
		var pad_x := w * 0.03
		return PackedVector2Array([
			Vector2(pad_x + 4.0, pad_y + 2.0),
			Vector2(w * 0.38, pad_y - 1.0),
			Vector2(w * 0.74, pad_y + 1.0),
			Vector2(w - pad_x, pad_y + 3.0),
			Vector2(w - pad_x - 3.0, h * 0.52),
			Vector2(w - pad_x - 5.0, h - pad_y - 1.0),
			Vector2(w * 0.62, h - pad_y + 1.0),
			Vector2(w * 0.28, h - pad_y - 1.2),
			Vector2(pad_x, h - pad_y - 2.5),
			Vector2(pad_x + 2.0, h * 0.48),
		])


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
