class_name TendOverlay
extends CanvasLayer
## 가꾸는 화면이 판 위에 띄우는 작은 것 둘(3차 회의 피드백).
##   칸 꼬리표(Tag): 든 도구로 그 칸을 바꾸면 드는 돈, 돌아오는 돈, 안 되면 그 까닭. 누름을 받지 않음
##   한 번 묻기(Ask): 이웃이 와 있는 칸을 바꾸려 할 때 "여기 이웃이 있어요. 바꾸면 놀라요"와 단추 둘
## 화면 틀(GameUi)의 테마와 크기를 빌려 씀. 창(층 10)보다 아래인 층 6.

const C_OK := Color("3f5a3a")
const C_BAD := Color("9a3b2c")

var ui: Node = null
var tag: PanelContainer
var tag_label: Label
var ask_box: PanelContainer
var ask_label: Label
var ask_yes: Button
var ask_no: Button
var _on_yes: Callable
var _on_no: Callable


func setup(game_ui: Node) -> void:
	ui = game_ui
	name = "TendOverlay"
	layer = 6
	for c in get_children():
		remove_child(c)
		c.queue_free()
	var m: Dictionary = _m()
	var th: Theme = ui.root.theme if ui != null and ui.get("root") is Control else null
	tag = PanelContainer.new()
	tag.name = "Tag"
	tag.theme = th
	tag.theme_type_variation = "Card"
	tag.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tag.visible = false
	tag_label = Label.new()
	tag_label.theme_type_variation = "Small"
	tag_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tag.add_child(tag_label)
	add_child(tag)
	ask_box = PanelContainer.new()
	ask_box.name = "Ask"
	ask_box.theme = th
	ask_box.theme_type_variation = "Card"
	ask_box.mouse_filter = Control.MOUSE_FILTER_STOP
	ask_box.visible = false
	var v := UiKit.vbox(float(m.get("gap", 8)) * 0.6)
	ask_box.add_child(v)
	ask_label = UiKit.label("", "")
	ask_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(ask_label)
	var h := UiKit.hbox(float(m.get("gap", 8)))
	h.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_child(h)
	ask_no = UiKit.button("두기", "", m)
	ask_no.name = "AskNo"
	ask_no.pressed.connect(func(): _answer(false))
	h.add_child(ask_no)
	ask_yes = UiKit.button("바꾸기", "", m, "Primary")
	ask_yes.name = "AskYes"
	ask_yes.pressed.connect(func(): _answer(true))
	h.add_child(ask_yes)
	add_child(ask_box)


func _m() -> Dictionary:
	if ui != null and ui.get("m") is Dictionary and not (ui.m as Dictionary).is_empty():
		return ui.m
	return {"btn": 64, "gap": 12, "icon": 40}


## 칸 꼬리표를 pos(칸 가운데의 화면 점) 위에 띄움. text가 비면 숨김
func show_tag(text: String, pos: Vector2, bad: bool) -> void:
	if tag == null:
		return
	if text == "" or pos.x < 0:
		tag.visible = false
		return
	tag_label.text = text
	tag_label.add_theme_color_override("font_color", C_BAD if bad else C_OK)
	tag.visible = true
	tag.reset_size()
	tag.size = tag.get_combined_minimum_size()
	_place(tag, pos, float(_m().get("btn", 64)) * 0.55)


func hide_tag() -> void:
	if tag != null:
		tag.visible = false


## 칸 위에 묻기를 띄움. 답하면 on_yes 또는 on_no를 부름
func ask(text: String, pos: Vector2, on_yes: Callable, on_no: Callable = Callable()) -> void:
	if ask_box == null:
		on_yes.call()
		return
	_on_yes = on_yes
	_on_no = on_no
	ask_label.text = text
	ask_box.visible = true
	ask_box.reset_size()
	ask_box.size = ask_box.get_combined_minimum_size()
	_place(ask_box, pos, float(_m().get("btn", 64)) * 0.7)
	hide_tag()


func asking() -> bool:
	return ask_box != null and ask_box.visible


func close_ask() -> void:
	if ask_box != null:
		ask_box.visible = false
	_on_yes = Callable()
	_on_no = Callable()


func _answer(yes: bool) -> void:
	var f := _on_yes if yes else _on_no
	close_ask()
	if f.is_valid():
		f.call()


## 칸 위에 두되 화면 밖으로 나가지 않게
func _place(c: Control, pos: Vector2, lift: float) -> void:
	var vp := get_viewport().get_visible_rect().size
	var p := Vector2(pos.x - c.size.x * 0.5, pos.y - lift - c.size.y)
	if p.y < 8.0:
		p.y = pos.y + lift
	p.x = clampf(p.x, 8.0, maxf(8.0, vp.x - c.size.x - 8.0))
	p.y = clampf(p.y, 8.0, maxf(8.0, vp.y - c.size.y - 8.0))
	c.position = p
