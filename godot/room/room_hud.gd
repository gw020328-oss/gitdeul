class_name RoomHud
extends CanvasLayer
## 집 문 앞과 방 안의 화면 조각(G13). 폰이 먼저임: 손가락으로 누르는 큰 단추.
## - 문 앞(걷는 화면): "집에 들어가기" 단추 하나. PC는 R 키도 됨(단추에 키를 적음)
## - 방 안: 왼쪽 아래 "나가기", 아래 가운데 한 줄 안내, 누르는 것 셋(사진 벽, 흔들의자, 침대)에 붙는 작은 꼬리표 단추,
##   쉬는 동안은 "일어나기"
## - 어두워졌다 밝아지는 막(들어가고 나올 때)
## 그림은 화면 틀(G7)의 테마와 크기표(UiLayout.metrics)를 그대로 씀. 걷는 화면 쪽 단추(앉기, 쌍안경)가 방 안에서는 안 보이는 것은
## 화면 틀(ui/hud/walk_bar.gd)이 Bus.room 을 받아 감춰야 함(총괄에 알림).

signal door_pressed
signal leave_pressed
signal stand_pressed
signal tag_pressed(id: String)

const FADE_COLOR := Color(0.1, 0.07, 0.05)

var root: Control
var door_btn: Button
var leave_btn: Button
var stand_btn: Button
var hint: PanelContainer
var hint_lbl: Label
var tags: Dictionary = {}
var fade_rect: ColorRect
var _m: Dictionary = {}
var _inside := false
var _near := false
var _resting := false
var _tag_world: Dictionary = {}
var _cam: Camera3D


func _ready() -> void:
	layer = 8
	root = Control.new()
	root.name = "Root"
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)
	fade_rect = ColorRect.new()
	fade_rect.name = "Fade"
	fade_rect.color = Color(FADE_COLOR, 0.0)
	fade_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	fade_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var fl := CanvasLayer.new()
	fl.name = "FadeLayer"
	fl.layer = 9
	add_child(fl)
	fl.add_child(fade_rect)
	get_viewport().size_changed.connect(rebuild)
	Bus.input_kind.connect(func(_k): rebuild())
	Bus.settings_changed.connect(func(_k, _v): rebuild())
	rebuild()


## 배치(PC, 폰)에 맞춰 다시 지음
func rebuild() -> void:
	if root == null:
		return
	for c in root.get_children():
		root.remove_child(c)
		c.queue_free()
	_m = UiLayout.metrics()
	root.theme = NotebookTheme.build(_m)
	var touch := UiLayout.touch()
	door_btn = _button("집에 들어가기" + ("" if touch else "  R"), "nest", "Primary", float(_m.btn) * 4.2)
	door_btn.name = "Door"
	door_btn.pressed.connect(func(): door_pressed.emit())
	leave_btn = _button("나가기" + ("" if touch else "  R"), "next", "", float(_m.btn) * 2.8)
	leave_btn.name = "Leave"
	leave_btn.pressed.connect(func(): leave_pressed.emit())
	stand_btn = _button("일어나기", "", "Primary", float(_m.btn) * 3.2)
	stand_btn.name = "Stand"
	stand_btn.pressed.connect(func(): stand_pressed.emit())
	for b in [door_btn, leave_btn, stand_btn]:
		root.add_child(b)
	hint = PanelContainer.new()
	hint.name = "Hint"
	hint.theme_type_variation = "Card"
	hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hint_lbl = UiKit.label("사진 벽, 일지, 침대를 눌러요", "Small")
	hint.add_child(hint_lbl)
	root.add_child(hint)
	tags.clear()
	for id in ["wall", "rest", "bed"]:
		var tb := _button(_tag_text(id), "", "", float(_m.btn) * 2.0)
		tb.name = "Tag_" + id
		tb.custom_minimum_size.y = float(_m.btn) * 0.8
		tb.pressed.connect(func(): tag_pressed.emit(id))
		root.add_child(tb)
		tags[id] = tb
	_apply()


func _button(text: String, icon_name: String, variation: String, min_w: float) -> Button:
	var b := UiKit.button(text, icon_name, _m, variation)
	b.custom_minimum_size.x = min_w
	return b


func _tag_text(id: String) -> String:
	match id:
		"wall":
			return "사진 벽"
		"rest":
			return "일어나기" if _resting else ("일지" if Journal.written_today(Game.state) else "일지 쓰기")
		"bed":
			return "잠자리"
	return id


# ---------------------------------------------------------------- 상태

func set_inside(on: bool) -> void:
	_inside = on
	refresh_tags()


func set_near(on: bool) -> void:
	_near = on
	_apply()


func set_resting(on: bool) -> void:
	_resting = on
	refresh_tags()


## 오늘 일지를 썼는지에 따라 꼬리표의 글이 바뀜
func refresh_tags() -> void:
	if tags.has("rest"):
		(tags["rest"] as Button).text = _tag_text("rest")
	_apply()


## 꼬리표가 붙을 방 안의 자리(m). 카메라가 바뀔 때마다 place_tags 로 화면 자리를 다시 셈
func set_tag_anchors(cam: Camera3D, anchors: Dictionary) -> void:
	_cam = cam
	_tag_world = anchors


func _apply() -> void:
	if door_btn == null:
		return
	door_btn.visible = _near and not _inside
	leave_btn.visible = _inside
	stand_btn.visible = _inside and _resting
	hint.visible = _inside and not _resting
	for id in tags:
		(tags[id] as Button).visible = _inside and not (_resting and id != "rest")
	_layout()


func _layout() -> void:
	if door_btn == null or _m.is_empty():
		return
	var vp := get_viewport().get_visible_rect().size
	var mg := UiLayout.margins(get_viewport())
	var gap := float(_m.gap)
	for b in [door_btn, leave_btn, stand_btn]:
		(b as Button).reset_size()
	# 문 앞 단추: 아래 가운데에서 조금 위(걷는 화면의 아래 줄과 겹치지 않게)
	var ds := door_btn.get_combined_minimum_size()
	door_btn.size = ds
	door_btn.position = Vector2((vp.x - ds.x) * 0.5, vp.y - mg.size.y - ds.y - float(_m.btn) * 1.6)
	var ls := leave_btn.get_combined_minimum_size()
	leave_btn.size = ls
	leave_btn.position = Vector2(mg.position.x, vp.y - mg.size.y - ls.y)
	var ss := stand_btn.get_combined_minimum_size()
	stand_btn.size = ss
	stand_btn.position = Vector2((vp.x - ss.x) * 0.5, vp.y - mg.size.y - ss.y)
	hint.reset_size()
	var hs := hint.get_combined_minimum_size()
	hint.size = hs
	hint.position = Vector2((vp.x - hs.x) * 0.5, vp.y - mg.size.y - hs.y)
	place_tags()


## 꼬리표를 화면 자리로
func place_tags() -> void:
	if _cam == null or not is_instance_valid(_cam) or not _cam.is_inside_tree():
		return
	var vp := get_viewport().get_visible_rect().size
	for id in tags:
		var b: Button = tags[id]
		if not _tag_world.has(id):
			continue
		var wp: Vector3 = _tag_world[id]
		if _cam.is_position_behind(wp):
			b.visible = false
			continue
		var p := _cam.unproject_position(wp)
		# 화면 밖에 있는 것의 꼬리표는 가장자리에 붙이지 않고 감춤(누르면 그 방향으로 시점이 돌아가야 하는데 보이지 않음)
		if p.x < 0.0 or p.y < 0.0 or p.x > vp.x or p.y > vp.y:
			b.visible = false
			continue
		b.visible = _inside and not (_resting and id != "rest")
		var s := b.get_combined_minimum_size()
		b.size = s
		b.position = Vector2(clampf(p.x - s.x * 0.5, 8.0, vp.x - s.x - 8.0), clampf(p.y - s.y * 0.5, float(_m.top_h) + 8.0, vp.y - s.y - 8.0))


func _process(_dt: float) -> void:
	if _inside:
		place_tags()


# ---------------------------------------------------------------- 막

## 막을 올렸다(어두워졌다) 내림. 가장 어두울 때 mid 를 부름. sec 이 0 이하면 막 없이 바로 부름
func fade_through(sec: float, mid: Callable) -> void:
	if sec <= 0.0:
		mid.call()
		return
	var tw := create_tween()
	tw.tween_property(fade_rect, "color:a", 1.0, sec)
	tw.tween_callback(mid)
	tw.tween_property(fade_rect, "color:a", 0.0, sec)
