class_name UiNameSpot
extends UiSheet
## 깃듦 축하와 이름 짓기(웹 판 record 의 o.name). 3차 회의 준형 "깃듦 성공했는데 생각보다 기쁘지 않다" 뒤로 화면 가득 띄움.
## 이웃의 모습, 이름, 무엇이 맞아서 깃들었는지 한 줄. 그다음 이름 하나를 지음.
## 새와 젖먹이동물은 처음 깃든 그 한 마리의 이름, 물고기와 게와 풀은 깃든 자리의 이름(Sim.name_kind).
## 이름은 Game.state.names[종].name, 이웃 이름이면 names[종].kind = "neighbor"(Sim.name_neighbor). 꼴이 없으면 자리 이름(옛 저장도). 팻말이 서고 도감에 남음.

var info: Dictionary = {}
var edit: LineEdit


func _init() -> void:
	closable = false
	wide = true


func title() -> String:
	return ""


func ask(o: Dictionary) -> void:
	info = o
	open()


## 이웃 이름인가(아니면 자리 이름)
func _neighbor() -> bool:
	return Sim.name_kind(Game.content.sp[info.sp]) == "neighbor"


## 무엇이 맞아서 깃들었는지 한 줄: 깃듦을 적을 때의 근거(rules.why). 없으면 오래 편안했다는 말
static func why_line(sp_id: String) -> String:
	var rows: Array = Game.state.get("recInfo", {}).get(sp_id, [])
	for i in range(rows.size() - 1, -1, -1):
		var r: Dictionary = rows[i]
		if int(r.get("k", 0)) == 3:
			var w := str(r.get("why", "")).strip_edges()
			if w != "":
				return w if w.ends_with(".") else w + "."
			break
	return "이 땅에서 오래 편안했어요."


func _fill(b: VBoxContainer) -> void:
	var s: Dictionary = Game.state
	var sp: Dictionary = Game.content.sp[info.sp]
	var nb := _neighbor()
	var row := UiKit.hbox(float(m.gap) * 2.0)
	row.name = "Joy"
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	b.add_child(row)
	# 왼쪽: 이웃의 모습
	var frame := PanelContainer.new()
	frame.theme_type_variation = "Card"
	frame.add_theme_stylebox_override("panel", NotebookTheme.card(m, NotebookTheme.C.paper_2, NotebookTheme.C.stg_settle))
	# 그림은 창 높이의 절반 남짓(작은 창이면 아래가 비어 보였음)
	var side := clampf(get_viewport().get_visible_rect().size.y * 0.55, float(m.btn) * 3.0, float(m.btn) * 7.0)
	frame.add_child(UiPortrait.make(str(info.sp), side))
	row.add_child(frame)
	# 오른쪽: 이름, 깃든 날, 까닭, 이름 짓기
	var v := UiKit.vbox(float(m.gap) * 0.8)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_child(v)
	var h := UiKit.hbox(float(m.gap) * 0.6)
	h.add_child(UiKit.Stage.new(3, "done", float(m.stg) * 1.3))
	h.add_child(UiKit.label(str(Game.content.words.STG[3]) + " · " + Num.js_str(s.year) + "해째 " + Num.js_str(s.day) + "일째", "Note", NotebookTheme.C.stg_settle))
	v.add_child(h)
	var big := UiKit.label(Text.josa(str(sp.name), "이/가") + " 깃들었어요", "Big")
	big.name = "Headline"
	big.add_theme_font_size_override("font_size", int(float(m.big) * 1.5))
	v.add_child(big)
	var why := UiKit.para(why_line(str(info.sp)), "")
	why.name = "Why"
	v.add_child(why)
	var ask_line := "처음 깃든 이 한 마리에게 이름을 지어 주세요. 바라볼 때와 도감에 이 이름이 보여요." if nb \
		else "깃든 자리에 이름을 지어 주세요. 팻말이 서고 도감에 남아요."
	v.add_child(UiKit.para(ask_line, "Small"))
	edit = LineEdit.new()
	edit.name = "SpotName"
	edit.max_length = 12
	edit.text = str(info.get("name", {}).get("suggest", ""))
	if nb:
		edit.text = ""
		edit.placeholder_text = Sim.neighbor_suggest(sp)
	edit.custom_minimum_size = Vector2(float(m.body) * 10.0, float(m.btn))
	edit.add_theme_font_size_override("font_size", int(m.body))
	edit.text_submitted.connect(func(_t): _go())
	v.add_child(edit)


func buttons() -> Array:
	var b := make_button("이 이름으로 짓기", _go, true)
	b.name = "Name"
	return [b]


func _go() -> void:
	var nm: String = Game.sim.name_neighbor(info.sp, edit.text) if _neighbor() else Game.sim.name_spot(info.sp, edit.text)
	close()
	if _neighbor():
		Bus.toast.emit(Text.josa(nm, "이/가") + " 이웃이 됐어요", "", 0)
	else:
		Bus.toast.emit("'" + nm + "' 팻말을 세웠어요", "", 0)
	Bus.objects.emit()
