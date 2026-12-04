class_name UiNameSpot
extends UiSheet
## 깃든 자리에 이름 짓기(웹 판 record 의 o.name). 이웃이 아니라 땅의 이름. 팻말이 서고 도감에 남음.

var info: Dictionary = {}
var edit: LineEdit


func _init() -> void:
	closable = false
	compact = true
	compact_w = 0.5


func title() -> String:
	if info.is_empty():
		return ""
	return Text.josa(str(Game.content.sp[info.sp].name), "이/가") + " 깃들었어요"


func ask(o: Dictionary) -> void:
	info = o
	open()


func _fill(b: VBoxContainer) -> void:
	var s: Dictionary = Game.state
	var sp: Dictionary = Game.content.sp[info.sp]
	var h := UiKit.hbox(float(m.gap) * 0.6)
	h.add_child(UiKit.Stage.new(3, "done", float(m.stg) * 1.3))
	h.add_child(UiKit.label(str(Game.content.words.STG[3]) + " · " + Num.js_str(s.year) + "해째 " + Num.js_str(s.day) + "일째", "Note", NotebookTheme.C.stg_settle))
	b.add_child(h)
	b.add_child(UiKit.para(Text.josa(str(sp.name), "이/가") + " 이 땅을 제 터로 삼았어요. 깃든 자리에 이름을 지어 주세요. 이웃이 아니라 땅의 이름이에요. 팻말이 서고, 도감에 남아요.", ""))
	edit = LineEdit.new()
	edit.name = "SpotName"
	edit.max_length = 12
	edit.text = str(info.get("name", {}).get("suggest", ""))
	edit.custom_minimum_size = Vector2(float(m.body) * 10.0, float(m.btn))
	edit.add_theme_font_size_override("font_size", int(m.body))
	edit.text_submitted.connect(func(_t): _go())
	b.add_child(edit)


func buttons() -> Array:
	var b := make_button("이 이름으로 짓기", _go, true)
	b.name = "Name"
	return [b]


func _go() -> void:
	var nm: String = Game.sim.name_spot(info.sp, edit.text)
	close()
	Bus.toast.emit("'" + nm + "' 팻말을 세웠어요", "", 0)
	Bus.objects.emit()
