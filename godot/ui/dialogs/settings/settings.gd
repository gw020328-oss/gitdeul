class_name UiSettings
extends UiSheet
## 설정(웹 판 UI.settings). 첫 판 몫: 걷는 방식, 그래픽, 소리, 둘러보는 빠르기, 이름, 첫 아침 다시 보기, 처음부터 다시.
## 걷는 방식은 기기 설정 controls/walk_mode(Settings.WALK_TAP, WALK_STICKS. modes/walk/README.md). 처음은 누른 곳으로 걷기.
## 웹 판의 파일 내보내기와 "이 데모에 대하여"는 뺌(앱에 맞지 않고, 다른 구역 이야기가 들어 있어서).

const QUALITY_PHONE := [["phone_low", "낮음"], ["phone_mid", "보통"]]
const QUALITY_PC := [["pc_low", "낮음"], ["pc_mid", "보통"], ["pc_high", "높음"]]

var keeper_edit: LineEdit
var park_edit: LineEdit
var confirm_reset := false


func title() -> String:
	return "설정"


func _fill(b: VBoxContainer) -> void:
	var s: Dictionary = Game.state
	confirm_reset = false
	_head(b, "걷는 방식")
	_seg(b, "WalkMode", [[Settings.WALK_TAP, "누른 곳으로 걷기"], [Settings.WALK_STICKS, "막대로 걷기"]], Game.settings.walk_mode(), func(v): Game.settings.set_value("controls/walk_mode", v))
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
	_head(b, "알림")
	var cb := UiKit.button("만든 사람과 출처", "", m)
	cb.name = "Credits"
	cb.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	cb.pressed.connect(func():
		close()
		ui.credits.open())
	b.add_child(cb)
	# 개인정보 처리방침과 지원: 주소가 정해지기 전(비어 있음)에는 줄이 안 나옴
	var url := privacy_url()
	if url != "":
		var pb := UiKit.button("개인정보 처리방침", "", m)
		pb.name = "Privacy"
		pb.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		pb.tooltip_text = url
		pb.pressed.connect(func(): OS.shell_open(url))
		b.add_child(pb)
	var surl := support_url()
	if surl != "":
		var sb := UiKit.button("도움말과 문의", "", m)
		sb.name = "Support"
		sb.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		sb.tooltip_text = surl
		sb.pressed.connect(func(): OS.shell_open(surl))
		b.add_child(sb)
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
