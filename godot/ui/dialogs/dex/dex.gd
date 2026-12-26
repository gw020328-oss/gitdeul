class_name UiDex
extends UiSheet
## 도감(웹 판 UI.dex). 열린 구역이 둘 이상이면 위에 구역 갈래(열린 구역만). 첫 판은 겨울 들녘 일곱 종만(갈래 없음). 사진첩 탭은 없음.
## 왼쪽: 이웃 목록(세 단계 표시, 이름, 와 있음). 오른쪽: 고른 이웃의 표지와 단계마다의 기록, 머묾을 적으면 실제 이야기.
## 까닭과 그날의 땅, 실제 이야기는 접어 둠(웹 판과 같음).

## 초대 카드의 까닭을 봄(해 보기가 들음)
signal why_shown

const STK := ["", "visit", "stay", "settle"]

var sel := ""
## 보는 구역(비면 지금 구역)
var dex_zone := ""
var _open := {}


func _init() -> void:
	wide = true


func title() -> String:
	var s: Dictionary = Game.state
	var park := str(s.get("park", "")) if Num.truthy(s.get("park")) else "깃들 보호구역"
	return park + " 도감" + (" · " + UiIntro.keeper_line(str(s.keeper)) if Num.truthy(s.get("keeper")) else "")


## 보는 구역. 열린 구역이 아니면 지금 구역
func _zid() -> String:
	if dex_zone != "" and dex_zone in GameUi.open_zone_ids():
		return dex_zone
	return ui.zone_id()


## 보는 구역(첫 판은 들녘). 이웃은 이 판에 든 것만(Game.visible_species)
func _zone() -> Dictionary:
	var z: Dictionary = Game.content.zone(_zid()).duplicate()
	z.species = GameUi.shown_species(_zid())
	return z


func _fill(b: VBoxContainer) -> void:
	var s: Dictionary = Game.state
	var z := _zone()
	var total := 0.0
	for sp in z.species:
		total += float(s.rec.get(sp.id, 0))
	var zs := GameUi.open_zone_ids()
	if zs.size() > 1:
		var tabs := UiKit.hbox(float(m.gap) * 0.5)
		tabs.name = "ZoneTabs"
		b.add_child(tabs)
		for zid in zs:
			var t := UiKit.button(str(Game.content.zone(zid).name), UiKit.ZONE_ICON.get(zid, "hex"), m, "ChipOn" if zid == _zid() else "Flat")
			t.name = "ZoneTab_" + zid
			var id: String = zid
			t.pressed.connect(func():
				dex_zone = id
				sel = ""
				rebuild())
			tabs.add_child(t)
	var cnt := UiKit.label("적은 기록 " + Num.js_str(total) + " / " + str(z.species.size() * 3), "Small")
	cnt.name = "Count"
	b.add_child(cnt)
	var phone := ui.is_phone()
	var row := UiKit.hbox(float(m.gap) * 2.0)
	b.add_child(row)
	var lst := UiKit.vbox(2)
	lst.name = "List"
	lst.custom_minimum_size.x = float(m.body) * (9.0 if phone else 11.0)
	row.add_child(lst)
	var Z: Dictionary = s.z[_zid()]
	for sp in z.species:
		lst.add_child(_list_row(sp, Z))
	var det := UiKit.vbox(m.gap)
	det.name = "Detail"
	det.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(det)
	if sel == "" or not z.species.any(func(x): return x.id == sel):
		var p := UiKit.para("왼쪽에서 이웃을 고르세요.", "Small")
		p.name = "Pick"
		det.add_child(p)
		det.add_child(_legend())
	else:
		_detail(det, Game.content.sp[sel])


func _list_row(sp: Dictionary, Z: Dictionary) -> Control:
	var s: Dictionary = Game.state
	var b := UiKit.button("", "", m, "ChipOn" if sel == sp.id else "Flat")
	b.name = "Sp_" + sp.id
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	var phone := ui.is_phone()
	var sep := float(m.gap) * 0.5
	# 단계 기호: 폰은 조금 크게(GD-15). PC는 그대로
	var stg := float(m.stg) * (1.0 if phone else 0.8)
	var stages := UiKit.hbox(sep)
	stages.name = "Stages"
	for i in [1, 2, 3]:
		stages.add_child(UiKit.Stage.new(i, UiKit.stage_state(sp.id, i), stg))
	var line := UiKit.hbox(sep)
	var met: bool = Num.truthy(s.rec.get(sp.id)) or Num.truthy(s.met.get(sp.id))
	var nm := UiKit.label(str(sp.name), "", NotebookTheme.C.ink if met else NotebookTheme.C.ink_2)
	nm.add_theme_font_override("font", NotebookTheme.font("title"))
	line.add_child(nm)
	# 폭은 글꼴로 잼. 창에 들기 전이라 get_combined_minimum_size는 테마 글 크기를 모르고 작게 잼(폰에서 ⛰가 칸 밖으로 나가던 까닭)
	var line_w := NotebookTheme.font("title").get_string_size(str(sp.name), HORIZONTAL_ALIGNMENT_LEFT, -1, int(m.body)).x
	if sp.tier == "hard":
		line.add_child(UiKit.icon("peak", float(m.icon) * 0.6, NotebookTheme.C.ink_2))
		line_w += sep + float(m.icon) * 0.6
	if Z.here.has(sp.id):
		var here := ui.ai._here_word(Z, sp) == "지금 와 있어요" if ui.ai != null else true
		line.add_child(UiKit.icon("eye", float(m.icon) * 0.7, NotebookTheme.C.ink if here else NotebookTheme.C.stg_off))
		line_w += sep + float(m.icon) * 0.7
	var stg_w := stg * (0.75 + 0.86 + 1.0) + sep * 2.0
	# 한 줄 그대로 두고 목록 칸이 가장 긴 이름에 맞춰 넓어짐(GD-15. 단계 기호를 아래 줄로 내린 꼴과 그림으로 견줘 고름)
	var box := UiKit.hbox(sep)
	box.add_child(stages)
	box.add_child(line)
	var w := stg_w + sep + line_w
	box.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	box.offset_left = float(m.gap)
	b.add_child(box)
	b.custom_minimum_size = Vector2(w + float(m.gap) * 2.5, float(m.btn))
	var id: String = sp.id
	b.pressed.connect(func():
		sel = id
		rebuild())
	return b


## 그 이웃의 그림 칸. k 는 도감에 적은 단계(0~3)
func _picture(sp: Dictionary, k: int) -> Control:
	var met: bool = k > 0 or Num.truthy(Game.state.met.get(sp.id))
	var edge: Color = NotebookTheme.C.stg_settle if k >= 3 else NotebookTheme.C.line
	var frame := PanelContainer.new()
	frame.name = "Picture"
	frame.add_theme_stylebox_override("panel", NotebookTheme.card(m, NotebookTheme.C.paper_2, edge))
	frame.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	var side := float(m.btn) * (2.4 if ui.is_phone() else 3.2)
	var cov := PhotoAlbum.cover(str(sp.id))
	if met and not cov.is_empty() and PhotoAlbum.has_image(str(cov.id)):
		var tr := TextureRect.new()
		tr.name = "MyPhoto"
		tr.texture = PhotoAlbum.texture(str(cov.id))
		tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		tr.custom_minimum_size = Vector2(side * 1.5, side)
		frame.add_child(tr)
		frame.set_meta("look", "photo")
		return frame
	var pic := UiPortrait.make(str(sp.id), side)
	var look := "color"
	if not met:
		pic.modulate = Color(0.13, 0.12, 0.11)   # 실루엣
		look = "silhouette"
	elif k <= 1:
		pic.modulate = Color(0.62, 0.58, 0.52, 0.75)   # 흐린 윤곽
		look = "faint"
	frame.add_child(pic)
	frame.set_meta("look", look)
	return frame


## 기호 풀이(웹 판 stgLegend, 접지 않고 고르기 전에만 보임)
func _legend() -> Control:
	var v := UiKit.vbox(float(m.gap) * 0.5)
	v.name = "Legend"
	var words: Array = ["", "처음 들렀어요", "며칠째 머물러요", "제 터로 삼았어요"]
	for i in [1, 2, 3]:
		var h := UiKit.hbox(float(m.gap) * 0.6)
		h.add_child(UiKit.Stage.new(i, "done", float(m.stg)))
		h.add_child(UiKit.label(str(Game.content.words.STG[i]) + " " + words[i], "Small"))
		v.add_child(h)
	v.add_child(UiKit.para("왔다고 저절로 적히지 않아요. 단계마다 찾아가 바라봐야 적혀요.", "Small"))
	return v


func _detail(det: VBoxContainer, sp: Dictionary) -> void:
	var s: Dictionary = Game.state
	var W: Dictionary = Game.content.words
	var k := int(float(s.rec.get(sp.id, 0)))
	var info: Array = s.recInfo.get(sp.id, [])
	# 그림(3차 회의 나영 "실루엣이 채워지는 도감"): 못 본 이웃은 검은 실루엣, 들르면 흐린 윤곽, 머물면 빛깔, 깃들면 테두리.
	# 내가 찍은 사진이 있으면 그 사진(사진첩의 표지)
	det.add_child(_picture(sp, k))
	# 이렇게 하면 찾아와요 카드(GD-46, invite_card.gd): 좋아하는 땅과 꺼리는 것을 칸 기호로. 자료에 없는 종이면 숨음
	var card := UiInviteCard.new(m).setup(str(sp.id))
	card.told.connect(func(): why_shown.emit())
	det.add_child(card)
	# 표지
	var hd := UiKit.hbox(m.gap)
	det.add_child(hd)
	var nm := UiKit.label(str(sp.name), "Title")
	nm.name = "Name"
	hd.add_child(nm)
	if sp.get("sci"):
		var sci := UiKit.label(str(sp.sci), "Small")
		sci.add_theme_font_override("font", NotebookTheme.font("title"))
		hd.add_child(sci)
	det.add_child(UiKit.para(str(W.TIER[sp.tier]) + " · " + str(W.TIER_LINE[sp.tier]), "Small"))
	var badges: Array = sp.get("badges", [])
	if badges.size() > 0:
		var bh := UiKit.hbox(float(m.gap) * 0.6)
		for bd in badges:
			var l := UiKit.label(str(bd), "Small", NotebookTheme.C.stamp)
			bh.add_child(l)
		det.add_child(bh)
	# 근거 도장: 폰은 본문 크기로(GD-15). PC는 그대로
	var bv := "" if ui.is_phone() else "Small"
	var bl := UiKit.hbox(float(m.gap) * 0.5)
	bl.name = "Basis"
	bl.add_child(UiKit.label("올지", bv))
	for kk in ui.ai._sp_basis(sp.id, _zid()):
		bl.add_child(UiKit.stamp(kk, m, bv))
	bl.add_child(UiKit.label("머물지", bv))
	bl.add_child(UiKit.stamp("model", m, bv))
	bl.add_child(UiKit.stamp("literature", m, bv))
	det.add_child(bl)
	var nmd = s.names.get(sp.id)
	if nmd is Dictionary:
		var what := "깃든 이웃의 이름 " if str(nmd.get("kind", "spot")) == "neighbor" else "깃든 자리의 이름 "
		var nml := UiKit.para(what + str(nmd.name) + " (" + Num.js_str(nmd.y) + "해째 " + Num.js_str(nmd.d) + "일째)", "")
		nml.name = "GivenName"
		det.add_child(nml)
	if Num.truthy(s.traceRec.get(sp.id)):
		det.add_child(UiKit.label("찾은 흔적: " + Num.js_str(s.traceRec[sp.id]) + "번", "Small"))
	# 단계마다의 기록
	var scenes: Array = [sp.stages.visit, sp.stages.stay, sp.stages.settle]
	for i in [1, 2, 3]:
		det.add_child(_cell(sp, i, info, scenes))
		if i == 2:
			var r2 := _rec(info, 2)
			if not r2.is_empty():
				det.add_child(_story(sp))
	if k < 2:
		det.add_child(UiKit.para("실제 이야기는 머묾을 적으면 열려요.", "Small"))


## 저장에 적힌 글을 쉬운 말로(GD-46). 저장의 꼴은 웹 판과 같아야 해서 저장은 그대로 두고 보일 때만 바꿈. 앞 판에서 적은 까닭에도 옛말이 남아 있음
static func _plain(t: String) -> String:
	return t.replace("모델이 둘레의 땅으로 판단해요", "예보는 둘레의 땅을 보고 내다봐요").replace("모델은 ", "예보는 ").replace("오기 쉽다고 봐요", "잘 온다고 봐요").replace("번 바꿈, 아이템 ", "번 바꿈, 돌봄 ")


func _rec(info: Array, i: int) -> Dictionary:
	for r in info:
		if int(r.get("k", 0)) == i:
			return r
	return {}


func _cell(sp: Dictionary, i: int, info: Array, scenes: Array) -> Control:
	var r := _rec(info, i)
	var state := "done" if not r.is_empty() else UiKit.stage_state(sp.id, i)
	var pc := PanelContainer.new()
	pc.name = "Stage" + str(i)
	pc.theme_type_variation = "RowOn" if state == "done" else "Row"
	pc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var v := UiKit.vbox(float(m.gap) * 0.4)
	pc.add_child(v)
	var h := UiKit.hbox(float(m.gap) * 0.6)
	v.add_child(h)
	h.add_child(UiKit.Stage.new(i, state, float(m.stg)))
	var col: Color = NotebookTheme.C[UiKit.STAGE_COLOR[i]] if state != "off" else NotebookTheme.C.ink_2
	var sn := UiKit.label(str(Game.content.words.STG[i]), "", col)
	if i > 1:
		sn.add_theme_font_override("font", NotebookTheme.font("title"))
	h.add_child(sn)
	if not r.is_empty():
		h.add_child(UiKit.label(Num.js_str(r.year) + "해째 " + Num.js_str(r.day) + "일째", "Note", NotebookTheme.C.ink_2))
	elif state == "due":
		h.add_child(UiKit.label("아직 안 적었어요", "Small"))
	if r.is_empty():
		v.add_child(UiKit.para("찾아가 바라보면 적혀요" if state == "due" else "아직이에요", "Small"))
		return pc
	if scenes[i - 1]:
		v.add_child(UiKit.para(str(scenes[i - 1]), ""))
	var key: String = str(sp.id) + str(i)
	# 누를 수 있게 보이도록 테두리 있는 기본 단추(GD-15). 다른 Flat 단추는 그대로
	var more := UiKit.button("자세히" if not _open.get(key, false) else "접기", "", m)
	more.custom_minimum_size = Vector2(float(m.btn) * 1.6, float(m.btn) * 0.75)
	more.name = "More" + str(i)
	more.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	more.mouse_filter = Control.MOUSE_FILTER_STOP
	var cell_name := "Stage" + str(i)
	more.pressed.connect(func():
		_open[key] = not _open.get(key, false)
		rebuild()
		# 펼친 칸의 아래 끝까지 보이게(아래쪽 칸을 펼치면 글이 굴림 칸 밖에 생김)
		if _open.get(key, false):
			_reveal.call_deferred(cell_name))
	v.add_child(more)
	if _open.get(key, false):
		if i < 3:
			v.add_child(UiKit.para(("온 까닭 " if i == 1 else "머문 까닭 ") + _plain(str(r.get("why", ""))), "Small"))
			v.add_child(UiKit.para("그날의 내 땅 " + str(r.get("land", "")), "Small"))
		else:
			v.add_child(UiKit.para("깃들기까지 " + Num.js_str(r.get("days", 0)) + "일", "Small"))
			v.add_child(UiKit.para("그동안 내가 한 일 " + _plain(str(r.get("did", ""))), "Small"))
	return pc


## 이름의 칸이 굴림 칸 안에 다 보이게 굴림(다시 지은 굴림 자리가 돌아온 뒤)
func _reveal(cell_name: String) -> void:
	await get_tree().process_frame
	await get_tree().process_frame
	if not is_instance_valid(scroll) or not visible:
		return
	var c: Control = body.find_child(cell_name, true, false) if is_instance_valid(body) else null
	if c != null:
		scroll.ensure_control_visible(c)


## 실제 이야기(접음). 글은 고치지 않음(민영의 GD-36)
func _story(sp: Dictionary) -> Control:
	var v := UiKit.vbox(float(m.gap) * 0.4)
	v.name = "Story"
	var key: String = str(sp.id) + "story"
	var b := UiKit.button("실제 이야기", "book", m, "ChipOn" if _open.get(key, false) else "")
	b.name = "StoryButton"
	b.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	b.pressed.connect(func():
		_open[key] = not _open.get(key, false)
		rebuild())
	v.add_child(b)
	if _open.get(key, false):
		var st: Dictionary = sp.get("story", {})
		var txt := UiKit.para(str(st.get("text", "")), "")
		txt.name = "StoryText"
		v.add_child(txt)
		var src: Array = st.get("sources", [])
		if src.size() > 0:
			var names := PackedStringArray()
			for u in src:
				var us := str(u)
				if us.begins_with("http"):
					us = us.replace("https://", "").replace("http://", "").trim_prefix("www.").get_slice("/", 0)
				names.append(us)
			v.add_child(UiKit.para("출처 " + " · ".join(names), "Small"))
	return v


func buttons() -> Array:
	return [make_button("닫기", close)]


func open_dex(sp_id: String = "") -> void:
	# 열 때는 지금 구역. 이웃을 집어 열면 그 이웃의 구역
	dex_zone = ""
	if sp_id != "":
		sel = sp_id
		if Game.content.sp.has(sp_id):
			dex_zone = str(Game.content.sp[sp_id].zone)
	open()
