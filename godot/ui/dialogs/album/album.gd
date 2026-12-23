class_name UiAlbum
extends UiSheet
## 사진첩(웹 판 UI.dex 의 album 보기, G10). 구역 갈래, 렌즈(끼우기와 사기), 이웃마다 세 장면 칸(장면 사진이 있으면 "그 밖" 넷째 칸).
## 칸을 누르면 큰 사진을 봄. 이웃 이름을 누르면 도감에서 그 이웃을 엶(도감이 있을 때).
## 자료는 PhotoAlbum, 렌즈는 PhotoLens 에서 읽음. 창은 ui.gd(G7)가 만들고 setup 함(바라는 줄은 photo/README.md).

## 큰 사진으로 보는 칸: {sp, slot}. 비면 목록
var big: Dictionary = {}
var album_zone := ""


func _init() -> void:
	wide = true


func title() -> String:
	return "사진첩"


func _zid() -> String:
	if album_zone != "" and album_zone in GameUi.open_zone_ids():
		return album_zone
	return ui.zone_id()


func _fill(b: VBoxContainer) -> void:
	if not big.is_empty():
		_fill_big(b)
		return
	var zs := GameUi.open_zone_ids()
	if zs.size() > 1:
		var tabs := UiKit.hbox(float(m.gap) * 0.5)
		tabs.name = "ZoneTabs"
		b.add_child(tabs)
		for zid in zs:
			var t := UiKit.button(str(Game.content.zone(zid).name), UiKit.ZONE_ICON.get(zid, "hex"), m, "ChipOn" if zid == _zid() else "Flat")
			t.name = "ZoneTab_" + zid
			var id: String = zid
			t.pressed.connect(func() -> void:
				album_zone = id
				rebuild())
			tabs.add_child(t)
	var cnt := UiKit.label("찍은 장면 %d / %d" % [PhotoAlbum.count(), PhotoAlbum.total()], "Small")
	cnt.name = "Count"
	b.add_child(cnt)
	b.add_child(_lens_bar())
	var cards := UiKit.vbox(m.gap)
	cards.name = "Cards"
	cards.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.add_child(cards)
	for sp: Dictionary in GameUi.shown_species(_zid()):
		cards.add_child(_card(sp))
	# 손가락에는 글쇠가 없음. 걷는 화면의 사진기 단추(walk_bar.gd)와 사진기의 둥근 셔터(photo_rig.gd, 글 없이 그림만)를 말함
	var how := "걷기 화면에서 '사진기'를 누르면 사진기를 들어요. 오른쪽 둥근 단추를 누르면 찍어요." if UiLayout.touch() else "V 로 사진기를 들고 누르거나 Space 로 찍어요."
	b.add_child(UiKit.para(how + " 별은 셋이에요. 알맞은 거리, 몸 전체가 담긴 구도, 그 단계에서만 보이는 몸짓. 이웃이 나를 알아채면 몸짓 별이 붙지 않고, 놀라 달아나면 사진을 망쳐요. 종마다 가장 좋은 한 장이 도감 표지가 돼요.", "Small"))
	(b.get_child(-1) as Control).name = "Help"


# ---------------------------------------------------------------- 렌즈

func _lens_bar() -> Control:
	var f := HFlowContainer.new()
	f.name = "Lenses"
	f.add_theme_constant_override("h_separation", int(float(m.gap) * 1.5))
	f.add_theme_constant_override("v_separation", int(float(m.gap) * 0.5))
	f.mouse_filter = Control.MOUSE_FILTER_PASS
	f.add_child(UiKit.icon("cam", float(m.icon), NotebookTheme.C.ink_2))
	for l: Dictionary in PhotoCfg.lenses():
		var id := String(l.id)
		var has := PhotoLens.has(id)
		var cur: bool = PhotoLens.cur_id() == id
		var h := UiKit.hbox(float(m.gap) * 0.5)
		h.name = "Lens_" + id
		h.add_child(UiKit.label(String(l.name) + " " + Num.js_str(l.zoom) + "배", "", NotebookTheme.C.ink if has else NotebookTheme.C.ink_2))
		if has and cur:
			h.add_child(UiKit.label("끼움", "Small", NotebookTheme.C.accent))
		elif has:
			var u := UiKit.button("끼우기", "", m, "Flat")
			u.name = "Use_" + id
			u.pressed.connect(func() -> void:
				PhotoLens.use(id)
				rebuild())
			h.add_child(u)
		else:
			var poor := float(Game.state.money) < float(l.cost)
			var by := UiKit.button(Num.js_str(l.cost) + " 사기", "coin", m, "Flat")
			by.name = "Buy_" + id
			by.modulate = Color(1, 1, 1, 0.6) if poor else Color.WHITE
			by.pressed.connect(func() -> void:
				var r := PhotoLens.buy(id)
				if r.has("msg"):
					Bus.toast.emit(String(r.msg), String(r.get("sub", "")), 2600)
				rebuild())
			h.add_child(by)
		f.add_child(h)
	return f


# ---------------------------------------------------------------- 이웃 카드

func _card(sp: Dictionary) -> Control:
	var id := String(sp.id)
	var al := PhotoAlbum.slots_of(id)
	var st: int = Game.sim.stage(id)
	var met: bool = st > 0 or Num.truthy(Game.state.met.get(id))
	var card := PanelContainer.new()
	card.name = "Card_" + id
	card.theme_type_variation = "Card"
	card.modulate = Color(1, 1, 1, 1.0 if met else 0.7)
	var v := UiKit.vbox(float(m.gap) * 0.6)
	card.add_child(v)
	var hd := UiKit.hbox(float(m.gap) * 0.6)
	v.add_child(hd)
	var nm := Button.new()
	nm.name = "Name"
	nm.text = String(sp.name)
	nm.flat = true
	nm.focus_mode = Control.FOCUS_NONE
	nm.alignment = HORIZONTAL_ALIGNMENT_LEFT
	nm.tooltip_text = "눌러서 도감 보기"
	nm.add_theme_font_override("font", NotebookTheme.font("title"))
	nm.add_theme_font_size_override("font_size", int(m.body))
	nm.add_theme_color_override("font_color", NotebookTheme.C.ink)
	nm.pressed.connect(func() -> void: _to_dex(id))
	hd.add_child(nm)
	if String(sp.get("tier", "")) == "hard":
		hd.add_child(UiKit.icon("peak", float(m.icon) * 0.6, NotebookTheme.C.ink_2))
	var cov := PhotoAlbum.cover(id)
	if not cov.is_empty():
		hd.add_child(_stars(int(cov.st), float(m.icon) * 0.75))
	var slots := [1, 2, 3] + ([0] if al.has("0") else [])
	var cols := 4
	var w := _slot_w(cols)
	var row := UiKit.hbox(float(m.gap) * 0.6)
	row.name = "Slots"
	v.add_child(row)
	for slot: int in slots:
		row.add_child(_slot(id, slot, al.get(str(slot), {}), st, w, not cov.is_empty() and al.has(str(slot)) and cov.id == al[str(slot)].id))
	return card


## 칸 하나의 너비(화소): 창 안쪽을 cols 칸으로 나눔
func _slot_w(cols: int) -> float:
	var vp := get_viewport_rect().size
	var avail := vp.x - _mg.position.x - _mg.size.x - float(m.pad) * 4.0 if ui.is_phone() else vp.x * 0.7 - float(m.pad) * 4.0
	return clampf((avail - float(m.gap) * 0.6 * float(cols - 1)) / float(cols), 110.0, 400.0)


func _slot(sp_id: String, slot: int, rec: Dictionary, st: int, w: float, is_cover: bool) -> Control:
	var state := "on" if not rec.is_empty() else ("due" if slot > 0 and st >= slot else "off")
	var b := Button.new()
	b.name = "Slot_%s_%d" % [sp_id, slot]
	b.flat = true
	b.focus_mode = Control.FOCUS_NONE
	b.disabled = rec.is_empty()
	b.custom_minimum_size = Vector2(w, 0)
	b.tooltip_text = (PhotoScenes.name_of(sp_id, slot) + (" · " + _when(rec) if not rec.is_empty() else ""))
	b.pressed.connect(func() -> void:
		big = {"sp": sp_id, "slot": slot}
		rebuild())
	var v := UiKit.vbox(2)
	v.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(v)
	var ph := Panel.new()
	ph.custom_minimum_size = Vector2(w, w / 1.5)
	ph.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sb := StyleBoxFlat.new()
	sb.bg_color = NotebookTheme.C.paper_2 if state != "on" else NotebookTheme.C.line
	sb.set_corner_radius_all(int(float(m.gap) * 0.5))
	if is_cover:
		sb.set_border_width_all(3)
		sb.border_color = NotebookTheme.C.stamp
	elif state == "due":
		sb.set_border_width_all(2)
		sb.border_color = NotebookTheme.C.accent
	ph.add_theme_stylebox_override("panel", sb)
	v.add_child(ph)
	var tex := PhotoAlbum.texture(String(rec.id)) if not rec.is_empty() else null
	if tex != null:
		var tr := TextureRect.new()
		tr.texture = tex
		tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		tr.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
		ph.add_child(tr)
	elif not rec.is_empty():
		var ic := UiKit.icon("cam", float(m.icon), NotebookTheme.C.ink_2)
		ic.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
		ph.add_child(ic)
	var cap := UiKit.hbox(float(m.gap) * 0.3)
	cap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(cap)
	if slot > 0:
		cap.add_child(UiKit.Stage.new(slot, "done" if not rec.is_empty() else state, float(m.stg) * 0.7))
	var l := UiKit.label(PhotoScenes.name_of(sp_id, slot), "Small", NotebookTheme.C.ink if state != "off" else NotebookTheme.C.stg_off)
	l.clip_text = true
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cap.add_child(l)
	var sr := _stars(int(rec.st) if not rec.is_empty() else 0, float(m.icon) * 0.55) if not rec.is_empty() else UiKit.label("지금 찍을 수 있어요" if state == "due" else "", "Small", NotebookTheme.C.accent)
	v.add_child(sr)
	var hh := float(ph.custom_minimum_size.y) + float(m.small) * 2.6 + float(m.icon) * 0.6
	b.custom_minimum_size.y = hh
	return b


func _stars(n: int, size: float) -> Control:
	return PhotoStars.row(n, size)


func _when(rec: Dictionary) -> String:
	return "%d년째 %d일" % [int(rec.get("y", 0)), int(rec.get("d", 0))]


func _to_dex(sp_id: String) -> void:
	if ui.dex == null:
		return
	close()
	ui.dex.open_dex(sp_id)


# ---------------------------------------------------------------- 큰 사진

func _fill_big(b: VBoxContainer) -> void:
	var sp_id := String(big.sp)
	var slot := int(big.slot)
	var rec := PhotoAlbum.at(sp_id, slot)
	var back := UiKit.button("사진첩으로", "prev", m, "Flat")
	back.name = "Back"
	back.pressed.connect(func() -> void:
		big = {}
		rebuild())
	b.add_child(back)
	if rec.is_empty():
		big = {}
		return
	var hd := UiKit.hbox(m.gap)
	hd.name = "BigHead"
	b.add_child(hd)
	var nm := UiKit.label(String(Game.content.sp[sp_id].name) + " · " + PhotoScenes.name_of(sp_id, slot), "Title")
	nm.name = "BigName"
	hd.add_child(nm)
	hd.add_child(_stars(int(rec.st), float(m.icon)))
	var cov := PhotoAlbum.cover(sp_id)
	var meta := _when(rec) + " · " + String(PhotoCfg.lens(String(rec.get("lens", "base"))).name)
	if not cov.is_empty() and cov.id == rec.id:
		meta += " · 도감 표지"
	b.add_child(UiKit.label(meta, "Small", NotebookTheme.C.ink_2))
	var tex := PhotoAlbum.texture(String(rec.id))
	if tex != null:
		var vp := get_viewport_rect().size
		var hmax := vp.y - float(m.body) * 11.0 - _mg.position.y - _mg.size.y
		var w := minf(hmax * 1.5, vp.x * 0.6)
		var tr := TextureRect.new()
		tr.name = "BigPhoto"
		tr.texture = tex
		tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		tr.custom_minimum_size = Vector2(w, w / 1.5)
		b.add_child(tr)
