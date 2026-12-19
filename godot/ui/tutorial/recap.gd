class_name UiTutorialRecap
extends UiSheet
## 첫 아침 끝의 정리 한 장(GD-46). 배운 것 셋과 다음에 해 볼 것 하나. 닫으면 첫 아침이 끝남(UiTutorial._on_recap_closed).
## 뒤의 들녘이 보이게 작은 창(compact). 말은 게임 규칙에서 하는 일만(바라보면 적힘, 칸이 오는 이웃을 바꿈, 예보와 귀띔)

## 말은 UiTutorialWords(words.gd) 한곳에
const LEARNED := UiTutorialWords.RECAP_LEARNED
const NEXT := UiTutorialWords.RECAP_NEXT
const TITLE := UiTutorialWords.RECAP_TITLE
const DONE := UiTutorialWords.RECAP_DONE


func setup(u: GameUi, metrics: Dictionary, mg: Rect2) -> void:
	super.setup(u, metrics, mg)
	compact = true
	compact_w = 0.5


func title() -> String:
	return TITLE


func _fill(b: VBoxContainer) -> void:
	var h1 := UiKit.label("배운 것", "Small", NotebookTheme.C.accent)
	h1.name = "LearnedHead"
	b.add_child(h1)
	for i in LEARNED.size():
		b.add_child(_row(LEARNED[i], "Learned%d" % i))
	var h2 := UiKit.label("다음에 해 볼 것", "Small", NotebookTheme.C.accent)
	h2.name = "NextHead"
	b.add_child(h2)
	b.add_child(_row(NEXT, "Next"))


func _row(r: Array, nm: String) -> Control:
	var row := UiKit.hbox(float(m.gap) * 0.6)
	row.name = nm
	var ic := UiTutorialWords.glyph(str(r[0]), m)
	ic.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	row.add_child(ic)
	var p := UiKit.para(str(r[1]), "")
	p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(p)
	return row


func buttons() -> Array:
	var d := make_button(DONE, close, true)
	d.name = "Done"
	return [d]
