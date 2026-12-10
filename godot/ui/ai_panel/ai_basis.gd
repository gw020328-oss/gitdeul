class_name UiAiBasis
extends UiSheet
## AI 판단의 근거 창(3차 회의 민영: "근거 보기 누르면 모달창"). AI 판단 상자 아래의 "근거 보기"로 엶.
## 고른 이웃이 있으면 그 이웃의 판단 근거(올 가능성과 머묾, 까닭, 편안함, 점수 기여표, 모름의 까닭, 절충)를 먼저,
## 그 아래 이 구역의 판단이 무엇으로 되는지(돌봄, 모델과 규칙, 막대 읽는 법).
## 닫기는 제목 옆의 X, 아래의 "닫기" 단추, 뒤로 가기(Esc) 셋. 몸은 UiAiPanel.fill_basis 가 채움(판단의 글과 같은 셈을 씀)

var panel: UiAiPanel
## 근거를 보이는 이웃(비면 구역의 근거만)
var sp_id := ""


func title() -> String:
	if sp_id != "" and Game.content.sp.has(sp_id):
		return str(Game.content.sp[sp_id].name) + " 판단의 근거"
	return "AI 판단의 근거"


func _fill(b: VBoxContainer) -> void:
	if is_instance_valid(panel):
		panel.fill_basis(b, sp_id)


func buttons() -> Array:
	var c := make_button("닫기", close, true)
	c.name = "CloseBottom"
	return [c]


## 이웃 하나(또는 "")의 근거를 엶
func show_for(id: String) -> void:
	sp_id = id
	if ui != null:
		ui.state.basis_open = true
		ui.state.basis_sp = id
	open()


func close() -> void:
	if ui != null:
		ui.state.basis_open = false
	super.close()
