class_name UiWalkBar
extends Control
## 걷는 화면의 아래(설계 5장, 6장).
## 손가락: 오른쪽 아래 큰 단추(기다리기(숨죽이고 앉기), 쌍안경, 사진기가 서면 사진기). PC: 아래 가운데 키 안내 한 줄.
## 둘 다: 쌍안경을 들었거나 탐조대 안, 길 위이면 그 상태를 한 줄로(웹 판 #tag 의 둘째 줄).
## '접기'를 누르면 단추 줄(또는 글쇠 안내)이 단추 하나(Fold)로 줆. 막대와 누른 곳으로 걷기는 걷는 화면(G4)의 것이라 그대로 됨.
## 바라보는 이웃의 이름 카드(12월 10일 회의: 하얀 고리만 차서 렉인 줄 앎, 이름과 오늘 봤는지 모름): 화면 가운데 고리 바로 아래에
##   "두루미 · 머묾" / "가만히 바라보는 중" + 차오르는 막대 / 오늘 이미 적었는지. 걷는 화면의 look_sp, look_mode, obs, look_k 를 읽음(Bus.obs).

## 숨는 자리(world.hide_at 의 이름)마다 상태 한 줄. 없는 이름은 hide 의 글
const HIDE_STATUS := {
	"hide": "탐조대 안 · 이웃 이름이 보이고 도감에 빨리 적혀요",
	"pavilion": "정자 위 · 이웃 이름이 보이고 도감에 빨리 적혀요",
	"water_cam": "물속 카메라 앞 · 물고기가 도감에 빨리 적혀요",
	"mud_cam": "갯벌 카메라 앞 · 게가 도감에 빨리 적혀요",
	"tree_hide": "나무 위 관찰대 · 이웃 이름이 보이고 도감에 빨리 적혀요",
}

## 쌍안경 기호. 민영의 그림(GD-68). GD-46에 그린 ui/theme/binoc.svg 는 규원이 고를 때까지 남겨 둠
const BINOC := preload("res://ui/theme/icons/binoculars.svg")

var ui: GameUi
var m: Dictionary
var _mg: Rect2
var buttons: VBoxContainer
var hint: PanelContainer
var status: Label
var fold_btn: Button
var card: PanelContainer
var card_title: Label
var card_line: Label
var card_bar: _Bar


func setup(u: GameUi, metrics: Dictionary, mg: Rect2) -> void:
	ui = u
	m = metrics
	_mg = mg
	name = "WalkBar"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_FULL_RECT)
	buttons = UiKit.vbox(0)
	buttons.name = "Buttons"
	add_child(buttons)
	hint = PanelContainer.new()
	hint.name = "Keys"
	hint.theme_type_variation = "Card"
	hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(hint)
	status = UiKit.label("", "")
	status.name = "Status"
	status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	status.add_theme_color_override("font_color", Color(1, 0.99, 0.95))
	status.add_theme_color_override("font_outline_color", Color(0.17, 0.15, 0.13, 0.8))
	status.add_theme_constant_override("outline_size", int(m.small) / 3)
	add_child(status)
	card = PanelContainer.new()
	card.name = "WatchCard"
	card.theme_type_variation = "Card"
	card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.visible = false
	add_child(card)
	var cv := UiKit.vbox(float(m.gap) * 0.4)
	cv.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_child(cv)
	card_title = UiKit.label("", "")
	card_title.name = "Name"
	card_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	cv.add_child(card_title)
	card_line = UiKit.label("", "Small")
	card_line.name = "Line"
	card_line.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	cv.add_child(card_line)
	card_bar = _Bar.new()
	card_bar.name = "Bar"
	card_bar.custom_minimum_size = Vector2(float(m.btn) * 3.2, maxf(6.0, float(m.gap) * 0.8))
	cv.add_child(card_bar)
	Bus.obs.connect(_on_obs)


func _on_obs() -> void:
	if not visible or not is_inside_tree() or not is_instance_valid(ui) or ui.is_queued_for_deletion():
		return
	_card()
	var w = ui.walk_node()
	if w != null and status != null:
		var st := _status_shown(w)
		if st != status.text:
			refresh()


## 바라보는 이웃의 이름 카드를 채우고 화면 가운데 고리 바로 아래에 둠
func _card() -> void:
	var w = ui.walk_node()
	var sp: String = str(w.get("look_sp")) if w != null and w.get("look_sp") != null else ""
	card.visible = sp != "" and bool(w.active())
	var hv: WalkHide = w.get("hide_view") if w != null else null
	if hv != null:
		hv.card = Rect2()
	if not card.visible:
		return
	var mode := str(w.look_mode)
	var st: int = Game.sim.stage(sp) if Game.sim != null else 0
	var stage_nm: String = ["", "들름", "머묾", "깃듦"][clampi(st, 0, 3)]
	card_title.text = WalkWatch.display_name(sp) + (" · " + stage_nm if stage_nm != "" else "")
	var k := 0.0
	var col: Color = NotebookTheme.C.accent
	var line := ""
	if mode == "record":
		var next := clampi(int(float(Game.state.rec.get(sp, 0))) + 1, 1, 3)
		col = NotebookTheme.C[UiKit.STAGE_COLOR[next]]
		k = float(w.obs)
		var what: String = ["", "들름", "머묾", "깃듦"][next]
		line = ("가만히 바라보는 중 · 다 차면 도감에 '%s'이 적혀요" % what) if k > 0.0 else ("멈춰 서서 바라보면 도감에 '%s'이 적혀요" % what)
	elif mode == "watch":
		k = float(w.look_k)
		line = "조용히 지켜보는 중" if k > 0.0 else "이미 적은 이웃이에요. 지켜보면 조금 더 편안해해요"
	elif mode == "calm":
		line = "이미 적은 이웃이에요. 아주 편안히 지내고 있어요"
	else:
		var rec_today := Num.truthy(Game.state.get("today", {}).get("recToday", {}).get(sp))
		line = "오늘 도감에 적었어요" if rec_today else "지켜봤어요. 밤사이 조금 더 편안해져요"
	card_line.text = line
	card_bar.visible = mode == "record" or mode == "watch"
	card_bar.k = k
	card_bar.col = col
	card_bar.queue_redraw()
	card_title.add_theme_font_size_override("font_size", int(m.body))
	card_line.add_theme_font_size_override("font_size", int(m.small))
	card.reset_size()
	var vp := get_viewport_rect().size
	var cs := card.get_combined_minimum_size()
	card.size = cs
	if _third_view(w):
		card.position = card_spot(w, cs, vp)
	else:
		# 1인칭(쌍안경, 사진기를 든 3인칭도): 화면 가운데 고리 바로 아래
		card.position = Vector2((vp.x - cs.x) * 0.5, vp.y * 0.5 + 34.0 + 8.0 + float(m.gap))
	if hv != null:
		hv.card = card.get_rect()


## 3인칭 중간 시점으로 보는 중인가(쌍안경, 사진기를 들어 1인칭으로 옮겨 간 동안은 아님)
func _third_view(w) -> bool:
	if w == null or str(w.get("third")) == "" or w.get("third_rig") == null:
		return false
	return float(w.third_rig.fp_k()) <= 0.5


## 3인칭의 이름 카드 자리(GD-67). 사람 모형을 덮지 않게:
##   1) 이웃의 머리 위 세모(WalkHud._draw_target) 바로 위. 이웃이 카메라 뒤거나 없으면 위 띠 아래 가운데
##   2) 화면 안(위 띠 아래, 아래 줄과 상태 글 위, 노치 여백 안)으로 당김
##   3) 사람 모형의 화면 네모와 겹치면 이웃이 있는 쪽 옆으로, 그래도 겹치면 사람 머리 위로 비킴
##   4) 폰의 오른쪽 아래 단추 묶음과 겹치면 왼쪽으로 비킴
func card_spot(w, cs: Vector2, vp: Vector2) -> Vector2:
	var g := float(m.gap)
	var lo := Vector2(_mg.position.x + g, _mg.position.y + float(m.top_h) + g)
	var bottom := vp.y - _mg.size.y
	if hint != null and hint.visible:
		bottom = minf(bottom, hint.position.y)
	if status != null and status.visible:
		bottom = minf(bottom, status.position.y)
	var hi := Vector2(vp.x - _mg.size.x - g - cs.x, bottom - g - cs.y)
	hi = hi.max(lo)
	var head := _head_screen(w)
	var p: Vector2
	if head.x == INF:
		p = Vector2((vp.x - cs.x) * 0.5, lo.y)
	else:
		p = Vector2(head.x - cs.x * 0.5, head.y - 14.0 - g - cs.y)
	p = p.clamp(lo, hi)
	# 위 가운데의 알림 카드 묶음(아침 소식, "걷는 법" 같은 안내)과 겹치면(PC에서 카드가 알림 뒤에 숨었음)
	# 먼저 묶음의 옆(이웃이 있는 쪽)으로, 옆에 자리가 없으면 묶음 아래로. 아래로만 내리면 바로 밑의 이웃을 덮음
	# 해 보기의 종이도 같음: 이 카드의 차오르는 막대를 보며 하는 걸음이 있어 덮이면 안 됨
	for tr: Rect2 in [_toasts_rect(), _lesson_rect()]:
		if tr.has_area() and Rect2(p, cs).intersects(tr):
			var hx := head.x if head.x != INF else p.x + cs.x * 0.5
			var sx := tr.end.x + g if hx >= tr.get_center().x else tr.position.x - g - cs.x
			var q := Vector2(sx, p.y).clamp(lo, hi)
			if Rect2(q, cs).intersects(tr):
				q = Vector2(p.x, tr.end.y + g).clamp(lo, hi)
			p = q
	var body := avatar_rect(w)
	if body.has_area() and Rect2(p, cs).intersects(body):
		var cx := head.x if head.x != INF else vp.x * 0.5
		var side := body.position.x - g - cs.x if cx < body.get_center().x else body.end.x + g
		var q := Vector2(side, p.y).clamp(lo, hi)
		if Rect2(q, cs).intersects(body):
			q = Vector2(p.x, body.position.y - g - cs.y).clamp(lo, hi)
		p = q
	if buttons != null and buttons.visible:
		var br := Rect2(buttons.position, buttons.size)
		if Rect2(p, cs).intersects(br):
			p.x = clampf(br.position.x - g - cs.x, lo.x, hi.x)
	return p


## 알림 카드 묶음(UiToasts)에서 보이는 카드들을 합친 화면 네모. 묶음 상자 자체는 화면 아래까지 길어서 카드만 셈. 카드가 없으면 빈 네모
func _toasts_rect() -> Rect2:
	var t: Control = ui.toasts if ui != null and is_instance_valid(ui.toasts) else null
	if t == null or not t.is_visible_in_tree():
		return Rect2()
	var r := Rect2()
	for c in t.get_children():
		if c is Control and (c as Control).is_visible_in_tree() and (c as Control).size.y > 0.0:
			var cr := (c as Control).get_global_rect()
			r = cr if not r.has_area() else r.merge(cr)
	return r


## 떠 있는 해 보기 종이의 화면 네모. 없으면 빈 네모
func _lesson_rect() -> Rect2:
	var t: Control = ui.tutorial if ui != null and is_instance_valid(ui.tutorial) else null
	if t == null or not t.is_visible_in_tree() or not bool(t.get("_lesson")):
		return Rect2()
	return t.get_global_rect()


## 바라보는 이웃의 머리 위 세모의 끝(화면). 없거나 카메라 뒤면 INF
func _head_screen(w) -> Vector2:
	var n = w.get("look_node")
	var cam = w.get("cam")
	if n == null or not is_instance_valid(n) or not (n is Node3D) or cam == null:
		return Vector2(INF, INF)
	var top := maxf(float(n.get("h")) if n.get("h") != null else 0.0, float(n.get("size")) if n.get("size") != null else 0.0)
	var p3: Vector3 = (n as Node3D).global_position + Vector3(0.0, maxf(top, 0.3) + 0.25, 0.0)
	if cam.is_position_behind(p3):
		return Vector2(INF, INF)
	return cam.unproject_position(p3)


## 사람 모형이 화면에서 차지하는 네모(발부터 키 1.8m, 폭은 키의 반). 모형이 없으면 빈 네모
func avatar_rect(w) -> Rect2:
	var av = w.third_rig.avatar if w.get("third_rig") != null else null
	var cam = w.get("cam")
	if av == null or not is_instance_valid(av) or cam == null or w.hide_view.k > 0.0 and not (av as Node3D).visible:
		return Rect2()
	var foot: Vector3 = (av as Node3D).global_position
	var top := foot + Vector3(0.0, 1.8, 0.0)
	if cam.is_position_behind(foot) or cam.is_position_behind(top):
		return Rect2()
	var a: Vector2 = cam.unproject_position(foot)
	var b: Vector2 = cam.unproject_position(top)
	var h := absf(a.y - b.y)
	var g := float(m.gap)
	return Rect2(Vector2(a.x - h * 0.25, minf(a.y, b.y)), Vector2(h * 0.5, h)).grow(g * 0.5)


## 상태 한 줄. 쌍안경의 "가만히 바라보면 도감에 적혀요"는 지금 적을 수 있는 이웃이 있을 때만(12월 10일 회의: 이미 본 이웃에게도 떠서 계속 보게 됨)
func _status_text(w) -> String:
	if w == null:
		return ""
	if bool(w.binoc):
		return "쌍안경으로 보는 중 · 가만히 바라보면 도감에 적혀요" if _any_recordable(w) else "쌍안경으로 보는 중"
	if str(w.hide) != "":
		if w.hide_view.empty_line != "":
			return w.hide_view.empty_line
		return str(HIDE_STATUS.get(str(w.hide), HIDE_STATUS.hide))
	if bool(w.sit):
		return "숨죽이고 기다리는 중 · 시간이 빨리 가요"
	if bool(w.on_path):
		return "길 위 · 이웃이 덜 놀라요"
	return ""


## 화면에 띄우는 상태 글. 글 줄인 화면이면 " · " 앞의 이름 토막만(풀이는 튜토리얼과 도감에서 배움)
func _status_shown(w) -> String:
	var st := _status_text(w)
	if UiToolBar.compact_on():
		return st.get_slice(" · ", 0)
	return st


## 첫 아침(튜토리얼)을 마쳤는가. 1.0의 저장도 시작한 판이면 참으로 채워짐(store.gd)
static func tut_done() -> bool:
	var t = Game.state.get("tut") if Game.state != null else null
	return t is Dictionary and Num.truthy(t.get("done"))


## PC 글쇠 안내가 접혔는가: 사람이 접었거나(hud/bars_folded), 글 줄인 화면에서 첫 아침을 마친 사람은 이 판을 켤 때 접힌 채로 시작(펴면 그대로)
func _keys_folded() -> bool:
	if ui.bars_folded():
		return true
	return UiToolBar.compact_on() and tut_done() and not bool(ui.state.get("walk_keys_open", false))


## 이 구역에 지금 도감에 적을 수 있는 이웃이 있는가
func _any_recordable(w) -> bool:
	if Game.sim == null or Game.content == null:
		return false
	var zid := str(w.zone_id)
	var Z = Game.state.get("z", {}).get(zid)
	if Z == null:
		return false
	for sp in Z.here:
		if Game.sim.can_record(zid, str(sp)):
			return true
	return false


func refresh() -> void:
	var w = ui.walk_node()
	var touch := UiLayout.touch()
	var vp := get_viewport_rect().size
	for c in buttons.get_children():
		buttons.remove_child(c)
		c.queue_free()
	for c in hint.get_children():
		hint.remove_child(c)
		c.queue_free()
	# 사진기를 든 동안은 사진기 장치(G10, 층 6)가 셔터, 렌즈, 내리기 단추를 그림. 같은 오른쪽 아래에 겹치지 않게 걷는 단추를 감춤
	buttons.visible = touch and w != null and not bool(w.get("cam_on"))
	hint.visible = not touch
	var sit: bool = w != null and bool(w.sit)
	var binoc: bool = w != null and bool(w.binoc)
	var folded := ui.bars_folded()
	fold_btn = null
	if buttons.visible and folded:
		fold_btn = _fold_button("단추 펴기", false)
		buttons.add_child(fold_btn)
		buttons.reset_size()
		buttons.position = vp - Vector2(_mg.size.x, _mg.size.y) - buttons.get_combined_minimum_size()
	elif buttons.visible:
		var bw := float(m.walk_btn) if float(m.walk_btn) > 0 else float(m.btn) * 1.4
		# GD-46: 네모 칸 대신 오른쪽 끝에 둥근 종이 한 점(기호), 글은 바탕 없이 그 왼쪽에. 누르는 크기는 그대로(두 배 너비)
		var bs := _round("일어서기" if sit else "기다리기", UiKit.tex("eye"), sit, bw, 31)
		bs.name = "Sit"
		bs.pressed.connect(func():
			w.set_sit(not w.sit)
			refresh())
		buttons.add_child(bs)
		var bb := _round("쌍안경 내리기" if binoc else "쌍안경", BINOC, binoc, bw, 32)
		bb.name = "Binoc"
		bb.pressed.connect(func():
			w.set_binoc(not w.binoc)
			refresh())
		buttons.add_child(bb)
		if bool(w.get("cam_ready")):
			var bc := _round("사진기", UiKit.tex("cam"), bool(w.cam_on), bw, 33)
			bc.name = "Camera"
			bc.pressed.connect(func():
				w.set_cam(not w.cam_on)
				refresh())
			buttons.add_child(bc)
		fold_btn = _fold_button("접기", true)
		fold_btn.size_flags_horizontal = Control.SIZE_SHRINK_END
		buttons.add_child(fold_btn)
		buttons.reset_size()
		buttons.position = vp - Vector2(_mg.size.x, _mg.size.y) - buttons.get_combined_minimum_size()
	var keys_folded := _keys_folded()
	var small := UiToolBar.compact_on()
	if hint.visible and keys_folded:
		# 접힌 글쇠 안내: 단추 하나. 글쇠는 그대로 들음. 글 줄인 화면은 글쇠 기호 하나
		fold_btn = _fold_button("" if small else "키 안내 펴기", false)
		if small:
			fold_btn.icon = UiKit.tex("walk")
			fold_btn.text = "?"
		hint.add_child(fold_btn)
		hint.reset_size()
		var fs := hint.get_combined_minimum_size()
		hint.size = fs
		hint.position = Vector2((vp.x - fs.x) * 0.5, vp.y - _mg.size.y - fs.y)
	elif hint.visible:
		var row := UiKit.hbox(float(m.gap) * 1.4)
		hint.add_child(row)
		# [글쇠, 낱말, 기호]. 글 줄인 화면은 낱말 대신 기호(낱말은 올려놓으면). 기호 가운데 쌍안경, 기다리기, 뛰기는 자리표시(민영에게 그림을 부탁함)
		var keys := [["W A S D", "걷기", "walk"], ["F", "쌍안경", "eye"], ["C", "일어서기" if sit else "기다리기", "nest"], ["Shift", "뛰기", "track"], ["M", "가꾸기", "hex"]]
		if w != null and bool(w.get("cam_ready")):
			keys.insert(2, ["V", "사진기", "cam"])
		for k in keys:
			var h := UiKit.hbox(float(m.gap) * 0.4)
			h.name = "Key_" + str(k[0]).replace(" ", "")
			h.add_child(_kbd(k[0]))
			if small:
				var ic := UiKit.icon(k[2], float(m.icon) * 0.7, NotebookTheme.C.ink)
				ic.size_flags_vertical = Control.SIZE_SHRINK_CENTER
				h.add_child(ic)
				h.tooltip_text = str(k[1])
				h.mouse_filter = Control.MOUSE_FILTER_PASS
			else:
				h.add_child(UiKit.label(k[1], "Small"))
			row.add_child(h)
		fold_btn = _fold_button("접기", true)
		row.add_child(fold_btn)
		hint.reset_size()
		var hs := hint.get_combined_minimum_size()
		hint.size = hs
		hint.position = Vector2((vp.x - hs.x) * 0.5, vp.y - _mg.size.y - hs.y)
	# 상태 한 줄
	var st := _status_shown(w)
	status.text = st
	status.visible = st != ""
	# 숨는 자리의 글은 밝은 창밖과 창턱 위에 놓이므로 어두운 바탕을 옅게 깖
	if w != null and str(w.hide) != "":
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color(0.17, 0.15, 0.13, 0.62)
		sb.set_corner_radius_all(int(m.gap))
		sb.set_content_margin_all(float(m.gap) * 0.5)
		sb.content_margin_left = float(m.gap) * 1.5
		sb.content_margin_right = float(m.gap) * 1.5
		status.add_theme_stylebox_override("normal", sb)
	else:
		status.remove_theme_stylebox_override("normal")
	status.add_theme_font_size_override("font_size", int(m.body))
	status.reset_size()
	var ss := status.get_combined_minimum_size()
	var above := (hint.position.y if hint.visible else vp.y - _mg.size.y) - float(m.gap)
	status.size = ss
	status.position = Vector2((vp.x - ss.x) * 0.5, above - ss.y)
	_card()


## 둥근 기호 단추(걷는 화면). 동그라미는 btn 크기, 누르는 자리는 bw 의 두 배 너비
func _round(text: String, icon: Texture2D, on: bool, bw: float, s: int) -> Button:
	var b := UiKit.button(text, "", m)
	b.icon = icon
	b.icon_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	b.alignment = HORIZONTAL_ALIGNMENT_RIGHT
	b.custom_minimum_size = Vector2(bw * 2.0, bw)
	UiShape.style_round(b, m, float(m.btn), 1, on, s)
	return b


## 접기 단추(펴진 띠의 끝)와 펴기 단추(접힌 띠의 전부)
func _fold_button(text: String, fold: bool) -> Button:
	var b := UiKit.button(text, "", m, "Flat" if fold else "")
	b.name = "Fold"
	UiShape.style_text(b, m)
	b.tooltip_text = "아래 단추를 접어요. 걷기와 둘러보기는 그대로예요." if fold else "아래 단추를 다시 펴요."
	b.pressed.connect(func():
		# 첫 아침을 마친 사람의 글쇠 안내는 설정과 따로 접혀 시작함(_keys_folded). 펴면 이 판 동안은 펴 둠
		ui.state.walk_keys_open = not fold
		if ui.bars_folded() != fold:
			ui.set_bars_folded(fold)
		else:
			refresh())
	return b


## 글쇠 이름(웹 판 kbd). GD-46: 네모 칸 없이 굵은 글자로만
func _kbd(text: String) -> Control:
	var l := UiKit.label(text, "Key", NotebookTheme.C.ink)
	l.add_theme_font_override("font", NotebookTheme.font("title"))
	return l


## 바라보기의 차오르는 막대
class _Bar:
	extends Control
	var k := 0.0
	var col := Color(0.23, 0.42, 0.29)

	func _draw() -> void:
		var r := Rect2(Vector2.ZERO, size)
		draw_rect(r, Color(NotebookTheme.C.line, 0.55), true)
		if k > 0.0:
			draw_rect(Rect2(Vector2.ZERO, Vector2(size.x * clampf(k, 0.0, 1.0), size.y)), col, true)
