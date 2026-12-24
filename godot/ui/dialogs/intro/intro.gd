class_name UiIntro
extends UiSheet
## 시작 화면과 이름 짓기(웹 판 UI.intro, index.html 의 #intro).
## 1 제목과 부제, 시작하기(저장이 있으면 이어서 하기, 처음부터 다시). 2 이름 짓기(비워 두면 '지킴이', '깃들 보호구역').
## 새로 시작하면 첫 아침에 쇠기러기가 반드시 오게 하고(웹 판 startDay({ensure})) 첫 아침 안내를 엶.

const KEEPER := "지킴이"
const PARK := "깃들 보호구역"

var step := "title"   # title, names
var armed := false
var keeper_edit: LineEdit
var park_edit: LineEdit
## 쓰던 이름(창을 다시 지어도 남음)
var typed := {"Keeper": "", "Park": ""}


func _init() -> void:
	closable = false
	# 뒤의 들녘이 보이게 왼쪽에 내용만큼의 창
	compact = true
	compact_side = "left"
	compact_w = 0.4


func title() -> String:
	return "" if step == "title" else "이름을 지어 주세요"


## 첫 화면은 단추를 제목 아래 왼쪽에 둠(종이 창의 오른쪽 아래가 아니라)
func rebuild() -> void:
	super.rebuild()
	if btn_row != null:
		btn_row.alignment = BoxContainer.ALIGNMENT_BEGIN if step == "title" else BoxContainer.ALIGNMENT_END


func show_intro() -> void:
	step = "title"
	armed = false
	open()


func _fill(b: VBoxContainer) -> void:
	_title_look(step == "title")
	if step == "title":
		# 게임의 첫 화면(GD-46, 3차 회의 영현 "상자처럼 나오지 말고 진짜 게임처럼"): 종이 상자 없이 들녘 위에 큰 제목과 부제,
		# 무엇을 하는 게임인지 세 걸음(가꾸기, 찾아옴, 깃듦)을 그림과 짧은 말로
		var paper: Color = NotebookTheme.C.paper_hi
		var t := UiKit.label("깃들", "Title", paper)
		t.name = "GameTitle"
		t.add_theme_font_size_override("font_size", int(m.title) * 3)
		_shade(t, 0.55)
		b.add_child(t)
		var st := UiKit.para("사라져 가는 생명들이 깃드는 나만의 보호구역", "")
		st.add_theme_color_override("font_color", paper)
		st.add_theme_font_override("font", NotebookTheme.font("title"))
		_shade(st, 0.5)
		b.add_child(st)
		var how := UiKit.hbox(float(m.gap) * 1.6)
		how.name = "How"
		b.add_child(how)
		for w in [["sprout", "땅을 가꾸면"], ["bird", "이웃이 찾아와"], ["feather", "깃들어요"]]:
			var it := UiKit.hbox(float(m.gap) * 0.4)
			var ic := UiKit.icon(str(w[0]), float(m.icon) * 1.1, paper)
			ic.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			it.add_child(ic)
			var l := UiKit.label(str(w[1]), "", paper)
			_shade(l, 0.5)
			it.add_child(l)
			how.add_child(it)
		if _has_save():
			var s: Dictionary = Game.state
			var sv := UiKit.para("저장된 기록: " + (str(s.park) + ", " if Num.truthy(s.get("park")) else "") + Num.js_str(s.year) + "해째 " + Num.js_str(s.day) + "일째, 돈 " + Num.js_str(s.money) + ".", "Small")
			sv.name = "SaveInfo"
			sv.add_theme_color_override("font_color", Color(paper, 0.85))
			_shade(sv, 0.5)
			b.add_child(sv)
		return
	b.add_child(UiKit.para("비워 두고 넘어가도 돼요. 설정에서 언제든 고칠 수 있어요.", "Small"))
	keeper_edit = _edit(b, "지킴이 이름", KEEPER, 10, "Keeper")
	park_edit = _edit(b, "보호구역 이름", PARK, 14, "Park")


func _edit(b: VBoxContainer, label: String, ph: String, mx: int, nm: String) -> LineEdit:
	b.add_child(UiKit.label(label, "Small"))
	var e := LineEdit.new()
	e.name = nm
	e.placeholder_text = ph
	e.max_length = mx
	e.custom_minimum_size = Vector2(float(m.body) * 12.0, float(m.btn))
	e.add_theme_font_size_override("font_size", int(m.body))
	e.text = str(typed.get(nm, ""))
	e.text_changed.connect(func(t): typed[nm] = t)
	# 자판의 '완료'(Enter): 지킴이 칸이면 보호구역 칸으로, 보호구역 칸이면 시작
	e.text_submitted.connect(func(_t):
		if nm == "Keeper" and park_edit != null and is_instance_valid(park_edit):
			park_edit.grab_focus()
		else:
			_go())
	b.add_child(e)
	return e


## 글 뒤의 그늘(밝은 땅 위에서도 읽히게)
func _shade(l: Label, a: float) -> void:
	l.add_theme_color_override("font_shadow_color", Color(0.1, 0.08, 0.06, a))
	l.add_theme_constant_override("shadow_offset_x", 0)
	l.add_theme_constant_override("shadow_offset_y", maxi(1, int(m.border) * 2))
	l.add_theme_constant_override("shadow_outline_size", maxi(2, int(m.gap) / 2))


## 첫 화면이면 종이 상자를 걷고 왼쪽에서 오른쪽으로 옅어지는 그늘을 깜. 이름 짓기는 본디 종이 창
func _title_look(on: bool) -> void:
	compact_w = 0.5 if on else 0.4
	sheet.remove_theme_stylebox_override("panel")
	if on:
		sheet.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	var shade: TextureRect = get_node_or_null("TitleShade")
	if shade == null:
		shade = TextureRect.new()
		shade.name = "TitleShade"
		shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
		shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		shade.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		shade.stretch_mode = TextureRect.STRETCH_SCALE
		var g := Gradient.new()
		g.set_color(0, Color(0.12, 0.1, 0.08, 0.78))
		g.set_color(1, Color(0.12, 0.1, 0.08, 0.0))
		g.add_point(0.55, Color(0.12, 0.1, 0.08, 0.45))
		var gt := GradientTexture2D.new()
		gt.gradient = g
		gt.width = 256
		gt.height = 4
		shade.texture = gt
		add_child(shade)
		move_child(shade, 1)
	shade.visible = on


func buttons() -> Array:
	if step == "names":
		return [make_button("시작하기", _go, true)]
	if _has_save():
		var again := make_button("처음부터 다시", Callable(), false)
		again.name = "Again"
		again.pressed.connect(func():
			if armed:
				_ask_names()
				return
			armed = true
			again.text = "기록을 지우고 시작하려면 한 번 더 누르세요")
		var cont := make_button("이어서 하기", _continue, true)
		cont.name = "Continue"
		cont.custom_minimum_size.x = float(m.btn) * 4.0
		return [again, cont]
	var start := make_button("시작하기", _ask_names, true)
	start.name = "Start"
	start.custom_minimum_size.x = float(m.btn) * 4.0
	return [start]


func _has_save() -> bool:
	return Num.truthy(Game.state.get("started")) or Game.has_save()


func _ask_names() -> void:
	step = "names"
	rebuild()


func _continue() -> void:
	close()
	if not Num.truthy(Game.state.get("started")):
		Game.continue_game()
	Game.sim.paused = false
	Bus.toast.emit(Num.js_str(Game.state.year) + "해째 " + Num.js_str(Game.state.day) + "일째를 이어서 해요", "", 0)
	if ui.tutorial != null:
		ui.tutorial.resume()
	# 맺는 창을 닫기 전에 앱이 꺼졌으면 다시 보임(이미 봤으면 안 뜸)
	for zid in GameUi.shown_zone_ids():
		ui.show_ending_if_due(zid)
	# 들녘만 하던 저장을 읽을 때 규칙이 연 구역을 한 번 알림
	ui.announce_opened_on_load()


func _alive(e: LineEdit) -> bool:
	return e != null and is_instance_valid(e) and not e.is_queued_for_deletion()


## 이름을 받아 새 판을 엶
func _go() -> void:
	var k := (keeper_edit.text if _alive(keeper_edit) else str(typed.Keeper)).strip_edges().left(10)
	var p := (park_edit.text if _alive(park_edit) else str(typed.Park)).strip_edges().left(14)
	close()
	start_new(k if k != "" else KEEPER, p if p != "" else PARK)


## 글에 붙일 "지킴이 누리". 이름을 비워 기본값이면 "지킴이"를 한 번만 말함
static func keeper_line(nm: String) -> String:
	return KEEPER if nm == "" or nm == KEEPER else KEEPER + " " + nm


func start_new(keeper: String, park: String) -> void:
	Game.new_game(keeper, park)
	# 첫 아침에는 잦은 발길의 쇠기러기가 반드시 옴(웹 판 SIM.startDay({ ensure: ['wfgoose'] }))
	Game.sim.ensure_here("field", UiTutorial.SP)
	Bus.actors.emit()
	Game.sim.paused = false
	if ui.tutorial != null and not Num.truthy(Game.state.tut.get("done")):
		ui.tutorial.start(false)
	Bus.ui.emit()
