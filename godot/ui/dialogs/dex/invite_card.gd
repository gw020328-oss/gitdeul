class_name UiInviteCard
extends VBoxContainer
## 도감의 "이렇게 하면 찾아와요" 카드(GD-46). 도감에서 고른 이웃의 그림 칸 아래에 붙음.
## 좋아하는 땅과 꺼리는 것을 글 없이 칸 기호로 보임. 못 만난 이웃에게도 실마리로 보임.
## 자료: res://data/invite_cards.json(꼴은 godot/data/README.md). 길잡이: 이 폴더의 README.md
## 윗줄은 좋아하는 땅과 위 세모, 아랫줄은 꺼리는 것과 아래 세모. 센 것부터. 늘 떠 있는 글자는 없음.
## 글은 한 겹 뒤: PC는 기호에 올려놓으면, 폰은 길게 누르면 문장 하나("논: 낟알을 먹는다."). 문장은 content/species.json 의 why 그대로.

## 자료 파일의 자리. 시험이 다른 파일로 바꿔 볼 수 있게 static var 로 둠
static var data_path := "res://data/invite_cards.json"

## 도감이 넘겨주는 크기 표(m.icon 은 기호 크기, m.gap 은 사이). 폰과 PC가 다름
var m: Dictionary = {}
## 이 카드가 보이는 이웃의 id(예: "wfgoose")
var species_id := ""

## 기호의 까닭이 떴음(올려놓은 풀이, 길게 누른 말풍선). 해 보기(초대 카드)가 들음
signal told

## 못 만난 이웃의 기호를 흐리게 하는 정도
const UNMET_ALPHA := 0.5
## 누른 채 이만큼(기준 화소) 넘게 움직이면 길게 누르기가 아니라 밀기로 침
const MOVE_MAX := 16.0

## 길게 누르기를 재는 타이머와 누른 기호. 카드의 자식이라, 누른 채 도감이 다시 지어지면 함께 지워짐
var _timer: Timer
var _held: Control
var _press_at := Vector2.ZERO


## 카드를 만듦. metrics 는 도감의 m 을 그대로 받음
func _init(metrics: Dictionary = {}) -> void:
	m = metrics                                       # 크기 표를 기억해 둠
	name = "InviteCard"                               # 시험과 그림 찍기가 이 이름으로 찾음
	size_flags_horizontal = Control.SIZE_SHRINK_BEGIN # 옆으로 늘어나지 않고 왼쪽에 붙음
	add_theme_constant_override("separation", int(_gap()))  # 줄과 줄 사이
	_timer = Timer.new()
	_timer.one_shot = true
	_timer.wait_time = UiTileIcons.LONG_SEC
	_timer.timeout.connect(_show_held)
	add_child(_timer, false, Node.INTERNAL_MODE_FRONT)  # 안쪽 자식이라 줄을 세거나 지울 때 끼지 않음
	mouse_filter = Control.MOUSE_FILTER_PASS          # 올려놓기와 누르기를 받되, 도감의 굴림 칸도 밀리게 넘김


## 이 이웃의 카드를 그림. 도감이 부름. 자기 자신을 돌려주어 도감에서 한 줄로 붙일 수 있음
func setup(id: String) -> UiInviteCard:
	species_id = id                    # 어느 이웃인지 기억함
	_clear()                           # 전에 그린 것이 있으면 지움
	var card := card_of(id)            # 자료 파일에서 이 종의 줄을 찾음
	if card.is_empty():                # 자료에 없는 종이면
		visible = false                # 아무것도 안 띄움(카드가 자리도 차지하지 않음)
		return self
	_row("Likes", "Like_", "likes", card.get("likes", []), true)
	_row("Dislikes", "Dislike_", "dislikes", card.get("dislikes", []), false)
	visible = get_child_count() > 0    # 두 목록이 다 비었으면 숨음
	# 못 만난 이웃은 같은 기호를 흐리게(실마리). 만났는지는 도감의 그림 칸과 같은 식
	var met: bool = Num.truthy(Game.state.rec.get(id)) or Num.truthy(Game.state.met.get(id))
	for row in get_children():
		row.modulate.a = 1.0 if met else UNMET_ALPHA
	set_meta("look", "color" if met else "faint")
	return self


## 한 줄: 칸 기호를 센 것부터 늘어놓고 끝에 세모(위는 좋아함, 아래는 꺼림). 목록이 비면 줄을 만들지 않음
func _row(row_name: String, prefix: String, key: String, tiles: Array, up: bool) -> void:
	if tiles.is_empty():
		return
	var row := UiKit.hbox(_gap() * 1.5)
	row.name = row_name
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE    # 누름은 카드가 한꺼번에 받음
	for t in tiles:
		var mark := _tile_mark(str(t), prefix)
		mark.set_meta("line", line_of(species_id, key, str(t)))
		row.add_child(mark)
	var tri := UiTileIcons.Tri.new(up, _icon() * 0.6)
	tri.name = "TriUp" if up else "TriDown"
	row.add_child(tri)
	add_child(row)


## 기호 하나의 문장: "논: 낟알을 먹는다." 까닭(why)이 없으면 칸 이름만
static func line_of(id: String, key: String, tile_id: String) -> String:
	var sp: Dictionary = Game.content.sp.get(id, {})
	if sp.is_empty():
		return ""
	var tile: Dictionary = Game.content.zone(str(sp.zone)).tile.get(tile_id, {})
	var tile_name := str(tile.get("name", ""))
	for l in sp.get(key, []):
		if l is Dictionary and str(l.get("tile", "")) == tile_id and str(l.get("why", "")) != "":
			return tile_name + ": " + str(l.why).trim_suffix(".") + "."
	return tile_name


## 카드 안의 자리에서 가장 가까운 기호. 기호 하나 크기보다 멀면 null
## 기호가 손가락보다 작아서, 기호마다 받지 않고 카드가 받아 가까운 것을 고름
func mark_at(at: Vector2) -> Control:
	var best: Control = null
	var best_d := _icon()
	var p := get_global_transform() * at
	for row in get_children():
		for c in row.get_children():
			if not c.has_meta("tile"):
				continue
			var r: Rect2 = (c as Control).get_global_rect()
			var d := p.distance_to(p.clamp(r.position, r.end))
			if d < best_d:
				best = c
				best_d = d
	return best


## PC: 올려놓으면 뜨는 풀이
func _get_tooltip(at: Vector2) -> String:
	var mark := mark_at(at)
	return str(mark.get_meta("line")) if mark != null else ""


## 풀이가 실제로 뜨는 때를 알림. 꼴은 엔진의 것 그대로(null)
func _make_custom_tooltip(_text: String) -> Object:
	told.emit()
	return null


## 폰: 길게 누르면 말풍선(가꾸는 화면의 칩과 같은 시간, 같은 꼴). 손을 떼거나 밀면 닫힘
func _gui_input(e: InputEvent) -> void:
	if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT:
		_release()
		if e.pressed:
			_press_at = e.global_position
			_held = mark_at(e.position)
			if _held != null:
				_timer.start()
	elif e is InputEventMouseMotion and e.button_mask & MOUSE_BUTTON_MASK_LEFT:
		if _press_at.distance_to(e.global_position) > MOVE_MAX:
			_release()


func _show_held() -> void:
	var host := _host()
	if host != null and is_instance_valid(_held) and is_visible_in_tree():
		UiTileIcons.show_balloon(_held, str(_held.get_meta("line")), m, host)
		told.emit()


## 누르기가 끝남: 기다리던 것을 무르고, 떠 있는 말풍선을 닫음
func _release() -> void:
	_timer.stop()
	UiTileIcons.hide_balloon(_host())


## 말풍선이 붙을 자리의 형제: 도감 창의 종이. 말풍선은 종이 위에 뜨고 창과 함께 사라짐
func _host() -> Control:
	var n := get_parent()
	while n != null and not (n is UiSheet):
		n = n.get_parent()
	return (n as UiSheet).sheet if n != null else null


func _notification(what: int) -> void:
	# 굴림 칸이 밀리기 시작하거나 창이 닫히면 말풍선도 닫음
	if what == NOTIFICATION_SCROLL_BEGIN or (what == NOTIFICATION_VISIBILITY_CHANGED and is_inside_tree() and not is_visible_in_tree()):
		_drop()


## 말풍선이 뜬 채 도감이 다시 지어질 때
func _exit_tree() -> void:
	_drop()


## _release 와 같되, 창째로 바뀌는 중에는 떼어 낼 수 없어 지우기만 맡김
func _drop() -> void:
	_timer.stop()
	var host := _host()
	var old := host.get_parent().get_node_or_null("Balloon") if host != null else null
	if old != null:
		old.queue_free()


## 칸 기호 하나: 가꾸는 화면의 칸 고르기 칩과 같은 육각형 견본(UiKit.Swatch)에 테두리를 두른 것
## prefix 는 이름 앞에 붙임("Like_paddy", "Dislike_greenhouse"). 시험이 이 이름으로 찾음
func _tile_mark(tile_id: String, prefix: String) -> Control:
	var s := Mark.new(tile_color(tile_id), _icon())           # 그 칸의 빛깔로 칠한 육각형
	s.name = prefix + tile_id
	s.set_meta("tile", tile_id)                               # 어느 칸인지 적어 둠(시험과 말풍선이 씀)
	return s


## 그려 둔 기호를 모두 지움
func _clear() -> void:
	for c in get_children():
		remove_child(c)
		c.queue_free()


## 기호 크기. 폰은 손가락으로 고르기 좋게 조금 크게. 크기 표가 없으면(시험에서 바로 만들 때) 26
func _icon() -> float:
	return float(m.get("icon", 26)) * (1.0 if m.get("kind") == UiLayout.PHONE else 0.8)


## 기호 사이. 크기 표가 없으면 10
func _gap() -> float:
	return float(m.get("gap", 10)) * 0.4


## 칸의 빛깔. 가꾸는 화면의 칩과 같은 빛깔(GameUi.swatch 와 같은 차례: 가꾸는 화면의 표, 없으면 웹 판의 표, 그래도 없으면 회색)
static func tile_color(tile_id: String) -> Color:
	if TendMode.SWATCH.has(tile_id):
		return TendMode.swatch(tile_id)
	return Color(GameUi.WEB_SWATCH.get(tile_id, "bbbbbb"))


## 자료 파일에서 그 종의 줄. 없으면 빈 사전
static func card_of(id: String) -> Dictionary:
	var row = load_all().get(id, {})
	return row if row is Dictionary else {}


## 자료 파일 전체(종 id 마다 한 줄). 파일이 없거나 비었거나 깨졌으면 빈 사전(도감은 그대로 열림)
static func load_all() -> Dictionary:
	if not FileAccess.file_exists(data_path):        # 파일이 없음
		return {}
	var text := FileAccess.get_file_as_string(data_path)
	var data = Num.parse_json(text)                  # 깨진 글이면 null(오류 줄을 내지 않음)
	if not (data is Dictionary):                     # 비었거나 깨짐
		return {}
	var sp = data.get("species", {})
	return sp if sp is Dictionary else {}


## 테두리를 두른 육각형. 비닐하우스와 염전처럼 흰 칸이 도감의 종이 빛에 묻히지 않게
class Mark:
	extends UiKit.Swatch

	func _draw() -> void:
		super._draw()
		var w := size.x
		var h := size.y
		var pts := PackedVector2Array([Vector2(w * 0.5, 0), Vector2(w, h * 0.25), Vector2(w, h * 0.75), Vector2(w * 0.5, h), Vector2(0, h * 0.75), Vector2(0, h * 0.25), Vector2(w * 0.5, 0)])
		draw_polyline(pts, Color(NotebookTheme.C.ink, 0.55), maxf(1.0, h / 18.0), true)
