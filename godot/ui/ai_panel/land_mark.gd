class_name UiLandMark
extends RefCounted
## 예보 창의 "내 땅" 표시와 까닭 보기의 줄(GD-46). 글과 셈은 core/land_learn.gd. 꺼져 있거나 아직 뚜렷하지 않으면 아무것도 붙이지 않음


## 이웃 줄의 머리(막대 바로 앞)에 작은 표시. 예보가 "모름"이면 견줄 것이 없어 붙이지 않음
static func add_to(row: BoxContainer, r: Dictionary) -> void:
	if bool(r.silent) or not LandLearn.active(Game.state):
		return
	var dir := int(LandLearn.said(Game.state, Game.content.sp[r.id]).dir)
	if dir == 0:
		return
	var l := UiKit.label(LandLearn.mark_text(dir), "Small", NotebookTheme.C.link if dir > 0 else NotebookTheme.C.stamp)
	l.name = "LandMark"
	l.tooltip_text = LandLearn.mark_tip(dir)
	l.mouse_filter = Control.MOUSE_FILTER_PASS
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	row.add_child(l)


## 까닭 창의 그 이웃 몫에 한 줄
static func add_why(box: VBoxContainer, r: Dictionary) -> void:
	if bool(r.silent) or not LandLearn.active(Game.state):
		return
	var t := LandLearn.why_line(Game.state, Game.content.sp[r.id])
	if t != "":
		var l := UiKit.para(t, "Small")
		l.name = "LandWhy"
		box.add_child(l)


## 까닭 창의 구역 몫 아래에 이 땅의 성격을 모아 보임
static func add_zone(box: VBoxContainer, zid: String) -> void:
	var lines := LandLearn.zone_lines(Game.state, GameUi.shown_species(zid))
	for i in lines.size():
		var l := UiKit.para(str(lines[i]), "Small")
		l.name = "LandZone%d" % i
		box.add_child(l)
