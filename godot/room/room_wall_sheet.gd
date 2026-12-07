class_name RoomWallSheet
extends UiSheet
## 사진 벽 창(G13). 웹 판 room.js 의 wallOpen/wallHtml.
## - 오늘 찍은 사진 가운데 한 장을 골라 건다(하루 한 장. 같은 날 다시 고르면 그날의 사진을 바꿈)
## - 벽이 두 줄 열 장으로 가득 차 있으면 내릴 사진을 고름(가장 오래된 것을 먼저 권함)
## - 오늘 찍은 사진이 없으면 그렇게 알리고 지금 걸린 벽만 보여 줌
## 규칙은 RoomRules, 사진은 RoomPhotos 로 읽음. 건 뒤의 일(카메라, 알림, 저장)은 room.gd 가 함(hang 콜백).

## 사진을 걸라고 청함: (photo: Dictionary, slot: int). slot 이 -1 이면 규칙이 칸을 정함
signal hang_requested(photo: Dictionary, slot: int)

var room: RoomRoot
## "pick"(오늘 후보를 고름) 또는 "swap"(내릴 사진을 고름)
var mode := "pick"
var chosen: Dictionary = {}


func _init() -> void:
	wide = false


func title() -> String:
	return "사진 벽"


func buttons() -> Array:
	var b := make_button("닫기", close)
	b.name = "Close2"
	return [b]


## 창을 엶. 후보가 있으면 고르는 모양, 없으면 "오늘 찍은 사진이 없어요"
func show_wall() -> void:
	mode = "pick"
	chosen = {}
	open()


func _fill(b: VBoxContainer) -> void:
	var state: Dictionary = Game.state
	var tree := get_tree()
	if mode == "swap":
		b.add_child(UiKit.para("벽이 다 찼어요. 내릴 사진을 골라요.", ""))
		b.add_child(_grid(_wall_cards(true)))
		return
	var cands := RoomPhotos.today(tree)
	var hung := RoomRules.today_slot(state)
	if cands.is_empty():
		var lbl := UiKit.para("오늘 찍은 사진이 없어요. 걷는 화면에서 사진기로 찍어 와요.", "")
		lbl.name = "NoPhoto"
		b.add_child(lbl)
	else:
		var hint := "오늘 건 사진을 바꿔요." if hung >= 0 else "오늘 찍은 사진 가운데 한 장을 걸어요."
		b.add_child(UiKit.para(hint, ""))
		var cards := []
		for r in cands:
			cards.append(_card(r, func(): _pick(r), hung >= 0 and Dictionary(RoomRules.wall(state)[hung]).get("id", "") == r.id))
		var g := _grid(cards)
		g.name = "Candidates"
		b.add_child(g)
	var n := RoomRules.count(state)
	b.add_child(UiKit.label("벽 %d / %d" % [n, RoomRules.cap()], "Title"))
	if n == 0:
		var e := UiKit.para("아직 걸린 사진이 없어요.", "Note")
		e.name = "EmptyWall"
		b.add_child(e)
	else:
		b.add_child(_grid(_wall_cards(false)))


func _pick(r: Dictionary) -> void:
	chosen = r
	var state: Dictionary = Game.state
	if RoomRules.free_slot(state) < 0:
		mode = "swap"
		rebuild()
		return
	close()
	hang_requested.emit(r, -1)


func _swap(slot: int) -> void:
	if chosen.is_empty():
		return
	var r := chosen
	close()
	hang_requested.emit(r, slot)


func _wall_cards(pickable: bool) -> Array:
	var state: Dictionary = Game.state
	var w := RoomRules.wall(state)
	var old := RoomRules.oldest(state)
	var out := []
	for i in w.size():
		if w[i] == null:
			continue
		var r: Dictionary = w[i]
		var extra := "가장 오래됨" if (pickable and i == old) else ""
		var slot := i
		out.append(_card(r, (func(): _swap(slot)) if pickable else Callable(), false, extra))
	return out


## 사진 카드 하나. cb 가 비면 누를 수 없는 그림
func _card(r: Dictionary, cb: Callable, covered: bool, extra: String = "") -> Control:
	var b := Button.new()
	b.focus_mode = Control.FOCUS_NONE
	b.name = "Card_" + String(r.id)
	b.mouse_filter = Control.MOUSE_FILTER_STOP if cb.is_valid() else Control.MOUSE_FILTER_IGNORE
	var tex := RoomPhotos.texture(get_tree(), String(r.id))
	var s := float(m.btn) / 48.0  # 배치마다의 크기(PC 1, 폰 2)
	b.custom_minimum_size = Vector2(216.0 * s * 0.8, 144.0 * s * 0.8 + float(m.btn) * 1.1)
	if tex != null:
		b.icon = tex
		b.expand_icon = true
		b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
		b.vertical_icon_alignment = VERTICAL_ALIGNMENT_TOP
	var txt := RoomPhotos.species_name(String(r.sp))
	if int(r.get("st", 0)) > 0:
		txt += " · 별 %d" % int(r.st)
	if covered:
		txt += " · 걸림"
	if extra != "":
		txt += "\n" + extra
	b.text = txt
	b.add_theme_font_size_override("font_size", int(m.small))
	b.clip_text = true
	if tex == null:
		b.modulate = Color(0.85, 0.88, 0.92)
	if cb.is_valid():
		b.pressed.connect(cb)
	return b


func _grid(cards: Array) -> Control:
	var f := HFlowContainer.new()
	f.add_theme_constant_override("h_separation", int(m.gap))
	f.add_theme_constant_override("v_separation", int(m.gap))
	f.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for c in cards:
		f.add_child(c)
	return f
