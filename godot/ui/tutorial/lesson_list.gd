class_name UiLessonList
extends UiSheet
## 수첩의 "해 본 것" 목록(GD-46). 첫 아침 다섯 장과 해 보기를 갈래별로 한 줄씩: 기호, 이름, 해 봤는지(채운 동그라미, 빈 동그라미).
## 줄을 누르면 풀이 한 줄과 "해 보기/다시 해 보기"가 나오고, 지금 할 수 없으면 단추 대신 무엇이 있어야 하는지 한 줄.
## 줄은 UiLessons.rows 와 words.gd 의 LESSONS 에서 읽으므로 해 보기를 더하면 저절로 늘어남. 여는 곳: 걷는 화면의 수첩, 설정의 안내 줄

## 고른 줄의 열쇠. 첫 아침의 장은 "ch1"~"ch5"
var sel := ""


func title() -> String:
	return UiTutorialWords.LIST_TITLE


func _fill(b: VBoxContainer) -> void:
	for g in UiTutorialWords.LESSON_GROUPS:
		var ks: Array = []
		if g[0] == "first":
			ks = range(1, UiTutorialWords.CHAPTERS.size() + 1).map(func(i): return "ch%d" % i)
		else:
			# 목록의 차례는 말의 표를 따름(뜨는 차례와 다름)
			ks = UiTutorialWords.LESSONS.keys().filter(func(k): return UiTutorialWords.LESSONS[k].group == g[0] and ui.lessons.shown(k))
		if ks.is_empty():
			continue
		b.add_child(UiKit.label(g[1], "Title", NotebookTheme.C.ink_2))
		var grid := GridContainer.new()
		grid.name = "Group_" + str(g[0])
		grid.columns = 2
		grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		grid.add_theme_constant_override("h_separation", int(float(m.gap) * 1.5))
		grid.add_theme_constant_override("v_separation", int(float(m.gap) * 0.5))
		b.add_child(grid)
		for k in ks:
			grid.add_child(_line(str(k)))


static func chapter_of(key: String) -> int:
	return int(key.substr(2)) if key.begins_with("ch") else 0


func name_of(key: String) -> String:
	var ch := chapter_of(key)
	return str(UiTutorialWords.CHAPTERS[ch - 1]) if ch > 0 else str(UiTutorialWords.LESSONS[key].name)


func tried(key: String) -> bool:
	var ch := chapter_of(key)
	return ui.lessons.chapter_done(ch) if ch > 0 else ui.lessons.tried(key)


func _line(key: String) -> Control:
	var ch := chapter_of(key)
	var on := key == sel
	var pc := PanelContainer.new()
	pc.name = "Row_" + key
	pc.theme_type_variation = "RowOn" if on else "Row"
	pc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pc.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	var v := UiKit.vbox(float(m.gap) * 0.5)
	pc.add_child(v)
	var pick := UiKit.button(name_of(key), str(UiTutorialWords.CHAPTER_ICONS[ch - 1] if ch > 0 else UiTutorialWords.LESSONS[key].icon), m, "Flat")
	pick.name = "Pick"
	pick.alignment = HORIZONTAL_ALIGNMENT_LEFT
	pick.pressed.connect(func():
		sel = "" if sel == key else key
		rebuild())
	v.add_child(pick)
	var dot := Dot.new()
	dot.name = "Tried" if tried(key) else "NotYet"
	dot.on = tried(key)
	dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	dot.set_anchors_and_offsets_preset(Control.PRESET_RIGHT_WIDE)
	dot.offset_left = -float(m.icon) * 1.1
	pick.add_child(dot)
	if on:
		v.add_child(UiKit.para(str(UiTutorialWords.CHAPTER_TELL[ch - 1] if ch > 0 else UiTutorialWords.LESSONS[key].tell), "Small"))
		var why := cannot(key)
		if why != "":
			var l := UiKit.para(why, "Small")
			l.name = "Why"
			# 틀렸다는 뜻으로 읽히지 않게 붉은 도장 빛 대신 갈색
			l.add_theme_color_override("font_color", NotebookTheme.C.stg_visit)
			v.add_child(l)
		else:
			var go := make_button(UiTutorialWords.LIST_AGAIN if tried(key) else UiTutorialWords.LIST_GO, func(): start(key), true)
			go.name = "Go"
			go.size_flags_horizontal = Control.SIZE_SHRINK_END
			v.add_child(go)
	return pc


func cannot(key: String) -> String:
	if chapter_of(key) == 0:
		return ui.lessons.cannot(key)
	return UiTutorialWords.LESSON_FIRST if ui.tutorial.active() else ""


func start(key: String) -> void:
	close()
	var ch := chapter_of(key)
	if ch > 0:
		ui.tutorial.start(true, ch)
	else:
		ui.lessons.begin(key, true)


## 해 봤는지: 수첩의 점과 같은 채운 동그라미, 빈 동그라미
class Dot:
	extends Control
	var on := false

	func _draw() -> void:
		var r := size.x * 0.28
		var c := Vector2(size.x * 0.5, size.y * 0.5)
		if on:
			draw_circle(c, r, NotebookTheme.C.accent)
		else:
			draw_arc(c, r * 0.9, 0, TAU, 24, NotebookTheme.C.line, maxf(1.5, r * 0.3), true)
