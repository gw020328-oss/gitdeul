class_name UiTutorialRecap
extends UiSheet
## 첫 아침 끝의 정리 한 장(GD-46). 배운 것 셋과 다음에 해 볼 것 하나. 닫으면 첫 아침이 끝남(UiTutorial._on_recap_closed).
## 뒤의 들녘이 보이게 작은 창(compact). 말은 게임 규칙에서 하는 일만(바라보면 적힘, 칸이 오는 이웃을 바꿈, 예보와 귀띔)

## [기호, 말]
const LEARNED := [
	["eye", "걸으며 둘러보고, 쌍안경으로 가만히 바라보면 도감에 적혀요."],
	["hex", "땅의 칸을 바꾸면 찾아오는 이웃이 달라져요."],
	["sun", "예보와 귀띔을 보면 누가 올지, 무엇을 하면 좋을지 알 수 있어요."],
]
const NEXT := ["sprout", "귀띔대로 칸을 바꾸고, 다음 아침에 누가 왔는지 봐요."]
const TITLE := "첫 아침을 마쳤어요"
const DONE := "마음껏 가꿀게요"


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
	var ic := UiKit.icon(str(r[0]), float(m.icon) * 0.8, NotebookTheme.C.accent)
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
