class_name UiSettings
extends UiSheet
## 설정(웹 판 UI.settings). 첫 판 몫: 걷는 방식, 그래픽, 소리, 둘러보는 빠르기, 이름, 첫 아침 다시 보기, 처음부터 다시.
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


## 굴린 자리 지키기. 고르는 단추나 팀 열쇠로 창을 다시 채워도 맨 위로 튀지 않게(12월 8일 폰 시험: 일곱째 누름 뒤 맨 위로 튀어
## 다음 누름이 '느리게'에 닿음). 팀 열쇠를 켜고 끄면 화면 틀을 다시 지어 이 창도 새로 열리므로 static에 남김. -1 없음, -2 맨 아래
static var _keep_scroll := -1
var _fresh := false


func open() -> void:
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
	# 몸의 높이가 정해진 뒤에 굴림(바로 하면 아직 굴릴 길이가 없음)
	for i in 2:
		await get_tree().process_frame
		if not is_instance_valid(sc) or sc != scroll:
			return
		sc.scroll_vertical = int(sc.get_v_scroll_bar().max_value) if at == -2 else at


func _fill(b: VBoxContainer) -> void:
	var s: Dictionary = Game.state
	confirm_reset = false
	_head(b, "걷는 방식")
	_seg(b, "WalkMode", [[Settings.WALK_TAP, "누른 곳으로 걷기"], [Settings.WALK_STICKS, "막대로 걷기"]], Game.settings.walk_mode(), func(v): Game.settings.set_value("controls/walk_mode", v))
	# 1인칭으로 걷기(GD-67): 켜고 끄는 단추 하나. 처음은 꺼짐(3인칭 중간 시점). 값은 기기 설정 controls/walk_first
	var fp := WalkMode.first_person()
	var fb := UiKit.button("1인칭으로 걷기", "", m, "ChipOn" if fp else "")
	fb.name = "WalkFirst"
	fb.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	fb.set_meta("on", fp)
	fb.pressed.connect(func():
		set_first_person(not WalkMode.first_person())
		rebuild())
	b.add_child(fb)
	_head(b, "그래픽")
	var q: String = Game.quality_tier()
	_seg(b, "Quality", QUALITY_PHONE if ui.is_phone() else QUALITY_PC, q, func(v):
		Game.settings.set_value("graphics/quality", v)
		Game.apply_graphics())
	b.add_child(UiKit.para("화면이 끊기면 낮음으로 바꿔 보세요.", "Small"))
	_head(b, "소리")
	var snd: bool = Num.truthy(s.settings.get("sound", true))
	_seg(b, "Sound", [["on", "켜기"], ["off", "끄기"]], "on" if snd else "off", func(v):
		s.settings.sound = v == "on"
		Game.store.save())
	_head(b, "둘러보는 빠르기")
	var look := float(s.settings.get("look", 1))
	var cur := "1"
	if look < 0.8:
		cur = "0.6"
	elif look > 1.2:
		cur = "1.5"
	_seg(b, "Look", [["0.6", "느리게"], ["1", "보통"], ["1.5", "빠르게"]], cur, func(v):
		s.settings.look = float(v)
		Game.store.save())
	_head(b, "이름")
	var nh := UiKit.hbox(m.gap)
	b.add_child(nh)
	keeper_edit = _edit(nh, "Keeper", str(s.get("keeper", "")), "지킴이", 10)
	park_edit = _edit(nh, "Park", str(s.get("park", "")), "깃들 보호구역", 14)
	var nb := UiKit.button("바꾸기", "", m)
	nb.name = "Names"
	nb.pressed.connect(_names)
	nh.add_child(nb)
	# 주인공 꾸미기(GD-67). 창은 겹쳐 띄우지 않으므로 설정을 닫고 엶
	var lb := UiKit.button("주인공 꾸미기", "", m)
	lb.name = "Dress"  # "Look"은 둘러보는 빠르기 줄의 이름
	lb.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	lb.pressed.connect(open_look)
	b.add_child(lb)
	_head(b, "안내")
	b.add_child(UiKit.para("첫 아침 안내를 다시 볼 수 있어요. 지금 하던 판은 그대로 두고, 들녘의 새벽으로 돌아가 한 번 더 밟아요.", "Small"))
	var tb := UiKit.button("첫 아침 다시 보기", "", m)
	tb.name = "Tutorial"
	tb.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	tb.pressed.connect(func():
		close()
		if ui.tutorial != null:
			ui.tutorial.start(true))
	b.add_child(tb)
	# 오프닝 다시 보기(GD-46). 끝나면 시작 화면에서 "이어서 하기". 집 안에서는 카메라를 방이 쥐고 있어 두지 않음
	if ui.opening != null and not ui.in_room():
		var ob := UiKit.button("오프닝 다시 보기", "", m)
		ob.name = "Opening"
		ob.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		ob.pressed.connect(func():
			close()
			ui.play_opening(true))
		b.add_child(ob)
	_head(b, "알림")
	var cb := UiKit.button("만든 사람과 출처", "", m)
	cb.name = "Credits"
	cb.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	cb.pressed.connect(func():
		close()
		ui.credits.open())
	b.add_child(cb)
	# 개인정보 처리방침과 지원: 주소가 정해지기 전(비어 있음)에는 줄이 안 나옴
	_link(b, "Privacy", "개인정보 처리방침", privacy_url())
	_link(b, "Support", "도움말과 문의", support_url())
	_head(b, "저장")
	b.add_child(UiKit.para("이 기기에 저절로 저장돼요. 앱을 지우면 함께 지워져요.", "Small"))
	var rb := UiKit.button("처음부터 다시", "", m)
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
	b.add_child(rb)
	if Game.team_key():
		_team_tools(b)
	# 판 줄. 팀 기기에서만 일곱 번 눌러 팀 열쇠를 켬(teamTools가 없는 판에서는 그냥 글)
	var vb := UiKit.button(version_text(), "", m, "Flat")
	vb.name = "Version"
	vb.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	vb.add_theme_font_size_override("font_size", int(m.small))
	vb.add_theme_color_override("font_color", NotebookTheme.C.ink_2)
	vb.pressed.connect(_tap_version)
	b.add_child(vb)


## 바깥 주소를 여는 단추. 주소가 비면 줄을 두지 않음. 누르면 바로 아래에 주소도 보여 줌(단추가 죽은 것처럼 보이지 않게)
## iOS는 내보내기 설정의 LSApplicationQueriesSchemes에 https가 있어야 열림(export_presets.cfg)
func _link(b: VBoxContainer, nm: String, text: String, url: String) -> void:
	if url == "":
		return
	var btn := UiKit.button(text, "", m)
	btn.name = nm
	btn.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	btn.tooltip_text = url
	b.add_child(btn)
	var note := UiKit.label("", "Small")
	note.name = nm + "Note"
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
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
func _team_tools(b: VBoxContainer) -> void:
	_head(b, "팀 도구")
	var h := UiKit.hbox(float(m.gap) * 0.5)
	h.name = "TeamTools"
	b.add_child(h)
	var mb := UiKit.button("아침으로 넘기기", "", m)
	mb.name = "TeamMorning"
	mb.pressed.connect(func():
		Game.mark_team_key()
		close()
		ui.sleep_to_morning())
	h.add_child(mb)
	var cb := UiKit.button("돈 +50", "", m)
	cb.name = "TeamMoney"
	cb.pressed.connect(func():
		Game.mark_team_key()
		Game.state.money = Game.state.money + 50
		Game.store.save()
		Bus.ui.emit())
	h.add_child(cb)
	var cur := str(int(Game.sim.dev_speed)) if Game.sim != null else "1"
	b.add_child(UiKit.label("시간 빠르기", "Small"))
	_seg(b, "TeamSpeed", TEAM_SPEEDS, cur, func(v):
		Game.mark_team_key()
		Game.sim.dev_speed = float(v))


## 처리방침과 지원 주소(G1의 Game.release). 비면 그 줄을 숨김
static func privacy_url() -> String:
	return str(Game.release.privacy_url) if Game.release != null else ""


static func support_url() -> String:
	return str(Game.release.support_url) if Game.release != null else ""


func _head(b: VBoxContainer, text: String) -> void:
	var l := UiKit.label(text, "Title")
	l.add_theme_font_size_override("font_size", int(m.body))
	b.add_child(l)


## 고르는 단추 줄(웹 판 .seg)
func _seg(b: VBoxContainer, nm: String, opts: Array, cur: String, cb: Callable) -> void:
	var h := UiKit.hbox(float(m.gap) * 0.5)
	h.name = nm
	b.add_child(h)
	for o in opts:
		var v: String = str(o[0])
		var btn := UiKit.button(str(o[1]), "", m, "ChipOn" if v == cur else "")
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


func _edit(parent: Control, nm: String, val: String, ph: String, mx: int) -> LineEdit:
	var e := LineEdit.new()
	e.name = nm
	e.text = val
	e.placeholder_text = ph
	e.max_length = mx
	e.custom_minimum_size = Vector2(float(m.body) * 7.0, float(m.btn))
	e.add_theme_font_size_override("font_size", int(m.body))
	parent.add_child(e)
	return e


func _names() -> void:
	var s: Dictionary = Game.state
	var k := keeper_edit.text.strip_edges().left(10)
	var p := park_edit.text.strip_edges().left(14)
	s.keeper = k if k != "" else "지킴이"
	s.park = p if p != "" else "깃들 보호구역"
	Game.store.save_now()
	Bus.toast.emit("이름을 바꿨어요", str(s.park) + " · 지킴이 " + str(s.keeper), 0)
	Bus.ui.emit()


func buttons() -> Array:
	return [make_button("닫기", close)]
