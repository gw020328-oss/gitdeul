class_name PhotoRig
extends Node
## 걷는 화면의 사진기(G10). 웹 판 photo.js 의 PH.shoot, 틀, 결과 카드.
## 걷는 화면(modes/walk, G4)의 파일은 건드리지 않고 그 열린 자리(cam_ready, set_cam, fov)만 씀.
##   - 시작하면 walk.cam_ready 를 참으로 놓아 V 와 사진기 단추가 켜짐
##   - 사진기를 든 동안 시야를 끼운 렌즈의 것으로 덮고(걷는 화면 다음에 돎), 걷는 빠르기에 walkSpeed 를 곱함
##   - 틀, 셔터, 렌즈 칩, 내리기 단추, 결과 카드는 걷는 화면의 단추(layer 5) 위, 창(layer 10) 아래의 자기 층에 그림
## 찍기: Space(shoot), 셔터 단추, PC 에서는 끌지 않은 왼쪽 클릭. 렌즈: 숫자 1 2 3, 휠(zoom_in, zoom_out), 칩.
## 별은 찍는 순간 PhotoJudge 가 정하고, 사진 그림은 그 장면의 3D 화면에서 틀만 오려 저장함(단추와 글은 빼고).
## main.tscn 에 이 장면(photo/photo.tscn)을 Walk 옆에 놓으면 됨(바라는 줄은 photo/README.md).

const LAYER := 6
## 사진기를 들고 이만큼 지난 뒤부터 찍을 수 있음(들어 올리는 동안은 찍히지 않게)
const RAISE_T := 0.25
## 결과 카드가 떠 있는 시간(초)
const CARD_T := 5.0
## 시야가 렌즈를 따라가는 빠르기
const FOV_RATE := 12.0
## 이만큼 끌면 둘러보기이고 찍지 않음(PC 클릭)
const CLICK_SLOP := 10.0

signal shot(info: Dictionary)

var walk: Node
var actors: Node
var layer: CanvasLayer
var root: Control
var frame_ui: Control
var shutter_btn: Button
var close_btn: Button
var chips: HBoxContainer
var card: PanelContainer
var flash: ColorRect
## 마지막으로 찍은 것의 답(시험과 개발 화면이 읽음)
var last: Dictionary = {}

## 화면 크기를 정해 둠(시험, 창 없는 개발 화면). 비면 창의 보이는 크기
var view_override := Vector2.ZERO
## 참이면 사진 그림을 그 자리에서 그려 가져옴(창을 숨겨 그리기를 멈춘 그림 찍기 도구가 씀). 거짓이면 다음 그리기를 기다림
var sync_draw := false
var _cool := 0.0
var _up_t := 0.0
var _busy := false
var _speed0 := {}
var _fov := 52.0
var _card_tw: Tween
var _press := Vector2(-1, -1)
var _chip_btns := {}
var _built_size := Vector2.ZERO


func _ready() -> void:
	process_priority = 10
	layer = CanvasLayer.new()
	layer.name = "PhotoLayer"
	layer.layer = LAYER
	add_child(layer)
	root = Control.new()
	root.name = "Root"
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.visible = false
	layer.add_child(root)
	flash = ColorRect.new()
	flash.name = "Flash"
	flash.color = Color(1, 1, 1, 0)
	flash.set_anchors_preset(Control.PRESET_FULL_RECT)
	flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(flash)
	Bus.cam.connect(_on_cam)
	Bus.lens.connect(_on_lens)
	Bus.morning.connect(_on_morning)
	get_viewport().size_changed.connect(_layout)
	PhotoAlbum.purge()
	_bind()


## 걷는 화면과 이웃 뿌리를 찾아 사진기를 켬(없으면 다음 장면에 다시)
func _bind() -> void:
	if walk == null:
		walk = get_tree().get_first_node_in_group("walk_mode")
	if actors == null:
		actors = get_tree().get_first_node_in_group("actors_root")
	if walk != null:
		walk.cam_ready = true


# ---------------------------------------------------------------- 매 장면

func _process(dt: float) -> void:
	if walk == null or actors == null:
		_bind()
	_cool = maxf(0.0, _cool - dt)
	if walk == null:
		return
	var on: bool = walk.cam_on
	if on:
		_up_t += dt
		_fov += (PhotoLens.fov() - _fov) * minf(1.0, dt * FOV_RATE)
		walk.fov = _fov
		walk.cam.fov = _fov
		# 휠과 모으는 손가락(둘 다 zoom_in, zoom_out 동작)을 한 곳에서 받음
		if Input.is_action_just_pressed("zoom_in"):
			PhotoLens.cycle(1)
		elif Input.is_action_just_pressed("zoom_out"):
			PhotoLens.cycle(-1)
	else:
		_up_t = 0.0
		_fov = walk.fov
	if root.visible != on:
		root.visible = on
		if on:
			_layout()
			_refresh_chips()
	if on and _view() != _built_size:
		_layout()


func _on_cam(on: bool) -> void:
	if walk == null:
		return
	if on:
		_fov = walk.fov
		_up_t = 0.0
		_slow(true)
	else:
		_slow(false)
		_hide_card(true)


## 사진기를 든 동안 걷는 빠르기를 줄임(웹 판 walkSpeed). 렌즈가 망원이면 더 느리게 하지 않음
func _slow(on: bool) -> void:
	var cfg: Variant = walk.get("cfg")
	if cfg == null:
		return
	if on and _speed0.is_empty():
		_speed0 = {"speed": float(cfg.speed), "run": float(cfg.run)}
		cfg.speed = float(cfg.speed) * PhotoCfg.walk_speed()
		cfg.run = float(cfg.run) * PhotoCfg.walk_speed()
	elif not on and not _speed0.is_empty():
		cfg.speed = float(_speed0.speed)
		cfg.run = float(_speed0.run)
		_speed0 = {}


func _on_lens(_id: String) -> void:
	_refresh_chips()


func _on_morning() -> void:
	PhotoAlbum.purge()


func _exit_tree() -> void:
	for pair: Array in [[Bus.cam, _on_cam], [Bus.lens, _on_lens], [Bus.morning, _on_morning]]:
		if (pair[0] as Signal).is_connected(pair[1]):
			(pair[0] as Signal).disconnect(pair[1])
	if walk != null and is_instance_valid(walk) and not _speed0.is_empty():
		_slow(false)


# ---------------------------------------------------------------- 입력

func _input(e: InputEvent) -> void:
	if walk == null or not walk.cam_on:
		return
	if e is InputEventKey:
		var k := e as InputEventKey
		if not k.pressed or k.echo:
			return
		if e.is_action_pressed("shoot"):
			shoot()
		elif e.is_action_pressed("lens_1"):
			_pick(0)
		elif e.is_action_pressed("lens_2"):
			_pick(1)
		elif e.is_action_pressed("lens_3"):
			_pick(2)
	elif e is InputEventMouseButton:
		var b := e as InputEventMouseButton
		if b.device == InputEvent.DEVICE_ID_EMULATION:
			return   # 손가락(마우스로 흉내 낸 것)은 단추로만 찍음
		if b.button_index == MOUSE_BUTTON_LEFT:
			if b.pressed:
				_press = b.position
			elif _press.x >= 0.0:
				var moved := _press.distance_to(b.position)
				_press = Vector2(-1, -1)
				if moved < CLICK_SLOP and not _over_ui(b.position):
					shoot()


func _pick(i: int) -> void:
	var own := PhotoLens.owned()
	if i < own.size():
		PhotoLens.use(String(own[i].id))


func _over_ui(p: Vector2) -> bool:
	for c: Control in [shutter_btn, close_btn, chips, card]:
		if c != null and c.is_visible_in_tree() and c.get_global_rect().has_point(p):
			return true
	# 해 보기의 종이("다음", "나중에")를 누른 것은 찍기가 아님(GD-46)
	var ui := get_tree().get_first_node_in_group("game_ui") as GameUi
	return ui != null and ui.tutorial != null and ui.tutorial.is_visible_in_tree() and ui.tutorial.get_global_rect().has_point(p)


# ---------------------------------------------------------------- 찍기

## 지금 찍을 수 있는가(사진기를 든 지 얼마 안 됨, 방금 찍음, 찍는 중이면 안 됨)
func can_shoot() -> bool:
	return walk != null and walk.cam_on and not _busy and _cool <= 0.0 and _up_t >= RAISE_T


## 지금 카메라로 별을 매김(화면과 저장은 건드리지 않음)
func judge_now() -> Dictionary:
	var view := _view()
	var tele := false
	for l: Dictionary in PhotoLens.owned():
		if float(l.zoom) >= 2.0:
			tele = true
	var list: Array = []
	if actors != null:
		list = actors.list
	return PhotoJudge.judge(walk.cam.global_transform, walk.cam.fov, view, list, walk.world, float(PhotoLens.cur().zoom), tele)


## 셔터. 별은 누른 순간 정하고 그림은 이어지는 장면에서 오려 옴
func shoot() -> void:
	if not can_shoot():
		return
	_busy = true
	_cool = PhotoCfg.cool()
	var res := judge_now()
	_flash()
	var img: Image = null
	if not res.has("none") and not res.has("ruined"):
		img = await grab()
	finish(res, img)
	_busy = false


## 3D 화면에서 틀을 오려 저장 크기로 줄임. 창이 없으면(시험) 빈 회색 그림
func grab() -> Image:
	var size := PhotoCfg.thumb()
	var view := _view()
	if DisplayServer.get_name() == "headless":
		return _blank(size)
	var vp := get_viewport()
	var old := vp.canvas_cull_mask
	vp.canvas_cull_mask = 0   # 단추와 글은 빼고 3D 만
	if sync_draw:
		RenderingServer.force_draw(false)
	else:
		await RenderingServer.frame_post_draw
	var full := vp.get_texture().get_image()
	vp.canvas_cull_mask = old
	var k := float(full.get_width()) / view.x
	var F := PhotoJudge.frame(view)
	var r := Rect2i(int(F.position.x * k), int(F.position.y * k), int(F.size.x * k), int(F.size.y * k))
	r = r.intersection(Rect2i(Vector2i.ZERO, full.get_size()))
	var crop := full.get_region(r)
	crop.convert(Image.FORMAT_RGB8)
	crop.resize(size.x, size.y, Image.INTERPOLATE_LANCZOS)
	return crop


func _blank(size: Vector2i) -> Image:
	var im := Image.create(size.x, size.y, false, Image.FORMAT_RGB8)
	im.fill(Color(0.55, 0.58, 0.55))
	return im


## 찍은 결과를 사진첩에 넣고 알림과 카드를 냄. res 는 judge_now 의 답, img 는 저장할 그림(망친 사진과 빈 틀은 null)
func finish(res: Dictionary, img: Image) -> Dictionary:
	var kept: Dictionary = {}
	if not res.has("none") and not res.has("ruined") and img != null:
		kept = PhotoAlbum.keep(res, img)
	var info := res.duplicate()
	info["kept"] = kept
	last = info
	Bus.photo.emit(info)
	shot.emit(info)
	_show_card(info, img)
	return info


# ---------------------------------------------------------------- 화면

func _view() -> Vector2:
	return view_override if view_override.x > 0.0 else get_viewport().get_visible_rect().size


func _phone() -> bool:
	return UiLayout.kind() == UiLayout.PHONE


## 화면 틀(G7)과 같은 크기표(UiLayout.metrics)에서 이 장치의 크기를 정함: s 는 누르는 것 높이(btn)를 기준 배율로
func _sizes() -> Dictionary:
	var m := UiLayout.metrics()
	return {"m": m, "phone": _phone(), "s": float(m.btn) / 96.0 * (1.0 if _phone() else 1.5), "fs": int(m.body), "btn": float(m.btn)}


## 위 띠 오른쪽 밑에 붙는 기록 수첩(UiSurveyHud.book)의 바로 아래 높이. 내리기 단추가 수첩에 덮이지 않게 함
func _below_book(m: Dictionary) -> float:
	var top := UiLayout.margins(get_viewport()).position.y + float(m.top_h) + float(m.gap)
	return top + float(m.icon) + root.theme.get_stylebox("panel", "Card").get_minimum_size().y + float(m.gap)


## 양옆 가장자리에서 띄울 너비. 노치나 카메라 구멍이 있는 폰은 다른 화면의 단추와 같은 여백(UiLayout.margins)까지 들이고,
## 안전 여백이 0이면 want 그대로. 안전 여백은 양옆이 늘 같음(UiLayout.insets)
func _side(want: float) -> float:
	var vp := get_viewport()
	return maxf(want, UiLayout.margins(vp).position.x) if UiLayout.insets(vp).position.x > 0.0 else want


func _flash() -> void:
	flash.color = Color(1, 1, 1, 0.55)
	var tw := create_tween()
	tw.tween_property(flash, "color:a", 0.0, 0.25)


func _build() -> void:
	for c in root.get_children():
		root.remove_child(c)
		c.queue_free()
	_chip_btns = {}
	var view := _view()
	_built_size = view
	var z := _sizes()
	var phone: bool = z.phone
	var s: float = z.s
	var fs: int = z.fs
	root.theme = NotebookTheme.build(z.m)
	frame_ui = _Frame.new()
	frame_ui.name = "Frame"
	frame_ui.set_anchors_preset(Control.PRESET_FULL_RECT)
	frame_ui.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(frame_ui)
	# 셔터: 오른쪽 가운데의 둥근 단추
	var d := (130.0 if phone else 110.0) * s
	shutter_btn = Button.new()
	shutter_btn.name = "Shutter"
	shutter_btn.focus_mode = Control.FOCUS_NONE
	shutter_btn.custom_minimum_size = Vector2(d, d)
	shutter_btn.size = Vector2(d, d)
	shutter_btn.set_anchors_preset(Control.PRESET_CENTER_RIGHT)
	var right := _side(40.0 * s)
	shutter_btn.offset_left = -d - right
	shutter_btn.offset_right = -right
	shutter_btn.offset_top = -d / 2.0
	shutter_btn.offset_bottom = d / 2.0
	for st in ["normal", "hover", "pressed", "focus", "disabled"]:
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color(1, 0.98, 0.93, 0.92 if st != "pressed" else 0.7)
		sb.set_corner_radius_all(int(d / 2.0))
		sb.set_border_width_all(int(6.0 * s))
		sb.border_color = Color(0.64, 0.25, 0.16)
		shutter_btn.add_theme_stylebox_override(st, sb)
	shutter_btn.icon = UiKit.tex("cam")
	shutter_btn.expand_icon = true
	shutter_btn.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	shutter_btn.add_theme_constant_override("icon_max_width", int(d * 0.5))
	shutter_btn.add_theme_color_override("icon_normal_color", Color(0.64, 0.25, 0.16))
	shutter_btn.pressed.connect(shoot)
	root.add_child(shutter_btn)
	# 내리기: 오른쪽 위
	close_btn = Button.new()
	close_btn.name = "Lower"
	close_btn.text = "내리기"
	close_btn.focus_mode = Control.FOCUS_NONE
	close_btn.custom_minimum_size = Vector2(float(z.btn) * 2.0, float(z.btn))
	close_btn.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	close_btn.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	close_btn.offset_right = -_side(36.0 * s)
	close_btn.offset_top = _below_book(z.m)
	close_btn.pressed.connect(func() -> void: walk.set_cam(false))
	root.add_child(close_btn)
	# 렌즈 칩: 왼쪽 가운데
	chips = HBoxContainer.new()
	chips.name = "Lenses"
	chips.add_theme_constant_override("separation", int(12.0 * s))
	chips.set_anchors_preset(Control.PRESET_CENTER_LEFT)
	chips.offset_left = _side(36.0 * s)
	chips.offset_top = 90.0 * s
	root.add_child(chips)
	for l: Dictionary in PhotoCfg.lenses():
		var b := Button.new()
		b.name = "Lens_" + String(l.id)
		b.text = String(l.name).replace(" 렌즈", "")
		b.focus_mode = Control.FOCUS_NONE
		b.custom_minimum_size = Vector2(float(z.btn) * 1.5, float(z.btn))
		var id := String(l.id)
		b.pressed.connect(func() -> void: PhotoLens.use(id))
		chips.add_child(b)
		_chip_btns[id] = b
	card = PanelContainer.new()
	card.name = "Card"
	card.visible = false
	card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.set_anchors_preset(Control.PRESET_TOP_LEFT)
	card.offset_left = _side(24.0 * s)
	card.offset_top = (250.0 if phone else 190.0) * s   # 위 띠(가꾸기, 시계, 돈) 아래
	var sb2 := StyleBoxFlat.new()
	sb2.bg_color = Color(0.97, 0.945, 0.89, 0.95)
	sb2.set_corner_radius_all(int(10.0 * s))
	sb2.set_content_margin_all(14.0 * s)
	sb2.shadow_size = int(8.0 * s)
	sb2.shadow_color = Color(0.27, 0.2, 0.1, 0.25)
	card.add_theme_stylebox_override("panel", sb2)
	root.add_child(card)
	_refresh_chips()


func _layout() -> void:
	if root == null:
		return
	_build()
	if frame_ui != null:
		frame_ui.queue_redraw()


func _refresh_chips() -> void:
	if chips == null:
		return
	var own: Array = PhotoLens.owned()
	var ids: Array = own.map(func(l: Dictionary) -> String: return String(l.id))
	for id: String in _chip_btns:
		var b: Button = _chip_btns[id]
		b.visible = ids.has(id) and ids.size() > 1
		var cur: bool = id == PhotoLens.cur_id()
		if cur:
			b.theme_type_variation = "ChipOn"
			for st in ["normal", "hover", "pressed", "focus"]:
				b.remove_theme_stylebox_override(st)
		else:
			b.theme_type_variation = ""
			for st in ["normal", "hover", "pressed", "focus"]:
				var sb := StyleBoxFlat.new()
				sb.bg_color = Color(NotebookTheme.C.paper_hi, 0.92)
				sb.border_color = NotebookTheme.C.line
				sb.set_border_width_all(2)
				sb.set_corner_radius_all(10)
				sb.set_content_margin_all(10)
				b.add_theme_stylebox_override(st, sb)


func _hide_card(now: bool) -> void:
	if _card_tw != null:
		_card_tw.kill()
	if card == null:
		return
	if now:
		card.visible = false
	else:
		_card_tw = create_tween()
		_card_tw.tween_property(card, "modulate:a", 0.0, 0.4)
		_card_tw.tween_callback(func() -> void: card.visible = false)


func _show_card(info: Dictionary, img: Image) -> void:
	if card == null:
		_build()
	for c in card.get_children():
		card.remove_child(c)
		c.queue_free()
	var z := _sizes()
	var phone: bool = z.phone
	var s: float = z.s
	var fs: int = z.fs
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", int(16.0 * s))
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_child(row)
	if img != null:
		var tr := TextureRect.new()
		tr.texture = ImageTexture.create_from_image(img)
		tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		var w := (190.0 if phone else 220.0) * s
		tr.custom_minimum_size = Vector2(w, w / 1.5)
		tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(tr)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", int(6.0 * s))
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(col)
	var ink: Color = NotebookTheme.C.ink
	if info.has("none"):
		col.add_child(_lbl("틀 안에 이웃이 없어요", fs, ink))
	elif info.has("ruined"):
		col.add_child(_lbl(_sp_name(String(info.sp)), fs, ink))
		col.add_child(_lbl(String(info.tip), int(fs * 0.85), NotebookTheme.C.stamp))
	else:
		col.add_child(_lbl(_sp_name(String(info.sp)), fs, ink))
		var scene: Variant = info.get("scene")
		col.add_child(_lbl(String((scene as Dictionary).name) if scene is Dictionary else "그 밖", int(fs * 0.85), NotebookTheme.C.ink_2))
		col.add_child(PhotoStars.row(int(info.st), 34.0 * s))
		var kept: Dictionary = info.get("kept", {})
		var note := ""
		if kept.is_empty():
			note = "사진첩엔 더 좋은 사진이 있어요" if int(info.st) > 0 else ""
		elif bool(kept.get("first", false)):
			note = "새 사진이에요"
		elif bool(kept.get("cover", false)):
			note = "표지가 바뀌었어요"
		else:
			note = "사진첩에 넣었어요"
		if note != "":
			col.add_child(_lbl(note, int(fs * 0.8), NotebookTheme.C.accent))
		if String(info.tip) != "":
			col.add_child(_lbl(String(info.tip), int(fs * 0.8), NotebookTheme.C.ink_2))
	card.visible = true
	card.modulate.a = 1.0
	if _card_tw != null:
		_card_tw.kill()
	_card_tw = create_tween()
	_card_tw.tween_interval(CARD_T)
	_card_tw.tween_property(card, "modulate:a", 0.0, 0.4)
	_card_tw.tween_callback(func() -> void: card.visible = false)


func _lbl(t: String, fs: int, c: Color) -> Label:
	var l := Label.new()
	l.text = t
	l.add_theme_font_size_override("font_size", fs)
	l.add_theme_color_override("font_color", c)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


static func _sp_name(sp_id: String) -> String:
	if Game.content != null and Game.content.sp.has(sp_id):
		return String(Game.content.sp[sp_id].name)
	return sp_id


## 3:2 틀의 네 모서리와 틀 밖의 옅은 어둠
class _Frame extends Control:
	func _draw() -> void:
		var view := get_viewport_rect().size
		var F := PhotoJudge.frame(view)
		var dim := Color(0.1, 0.09, 0.08, 0.22)
		draw_rect(Rect2(0, 0, view.x, F.position.y), dim)
		draw_rect(Rect2(0, F.end.y, view.x, view.y - F.end.y), dim)
		draw_rect(Rect2(0, F.position.y, F.position.x, F.size.y), dim)
		draw_rect(Rect2(F.end.x, F.position.y, view.x - F.end.x, F.size.y), dim)
		var c := Color(1, 0.98, 0.92, 0.95)
		var L := F.size.y * 0.09
		var w := maxf(3.0, view.y / 180.0)
		var pts := [F.position, Vector2(F.end.x, F.position.y), F.end, Vector2(F.position.x, F.end.y)]
		var dx := [1.0, -1.0, -1.0, 1.0]
		var dy := [1.0, 1.0, -1.0, -1.0]
		for i in 4:
			var p: Vector2 = pts[i]
			draw_line(p, p + Vector2(L * float(dx[i]), 0), c, w)
			draw_line(p, p + Vector2(0, L * float(dy[i])), c, w)
		draw_circle(F.get_center(), w * 0.9, c)
