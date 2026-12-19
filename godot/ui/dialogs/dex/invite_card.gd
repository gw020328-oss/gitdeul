class_name UiInviteCard
extends VBoxContainer
## 도감의 "이렇게 하면 찾아와요" 카드(GD-46). 도감에서 고른 이웃의 그림 칸 아래에 붙음.
## 좋아하는 땅과 꺼리는 것을 글 없이 칸 기호로 보임. 못 만난 이웃에게도 실마리로 보임.
## 자료: res://data/invite_cards.json(꼴은 godot/data/README.md). 길잡이: 이 폴더의 README.md
## 뼈대는 좋아하는 땅의 첫 기호 하나만 띄움. 나머지는 아래의 "나영: 여기서부터"를 채움.

## 자료 파일의 자리. 시험이 다른 파일로 바꿔 볼 수 있게 static var 로 둠
static var data_path := "res://data/invite_cards.json"

## 도감이 넘겨주는 크기 표(m.icon 은 기호 크기, m.gap 은 사이). 폰과 PC가 다름
var m: Dictionary = {}
## 이 카드가 보이는 이웃의 id(예: "wfgoose")
var species_id := ""


## 카드를 만듦. metrics 는 도감의 m 을 그대로 받음
func _init(metrics: Dictionary = {}) -> void:
	m = metrics                                       # 크기 표를 기억해 둠
	name = "InviteCard"                               # 시험과 그림 찍기가 이 이름으로 찾음
	size_flags_horizontal = Control.SIZE_SHRINK_BEGIN # 옆으로 늘어나지 않고 왼쪽에 붙음
	add_theme_constant_override("separation", int(_gap()))  # 줄과 줄 사이


## 이 이웃의 카드를 그림. 도감이 부름. 자기 자신을 돌려주어 도감에서 한 줄로 붙일 수 있음
func setup(id: String) -> UiInviteCard:
	species_id = id                    # 어느 이웃인지 기억함
	_clear()                           # 전에 그린 것이 있으면 지움
	var card := card_of(id)            # 자료 파일에서 이 종의 줄을 찾음
	if card.is_empty():                # 자료에 없는 종이면
		visible = false                # 아무것도 안 띄움(카드가 자리도 차지하지 않음)
		return self
	visible = true
	var likes: Array = card.get("likes", [])   # 좋아하는 땅(칸 id 목록, 센 것부터)
	var row := UiKit.hbox(_gap())              # 기호를 옆으로 늘어놓는 줄
	row.name = "Likes"
	add_child(row)
	if likes.size() > 0:                        # 좋아하는 땅이 하나라도 있으면
		row.add_child(_tile_mark(str(likes[0]), "Like_"))   # 첫째 기호 하나만 띄움

	# 나영: 여기서부터 ------------------------------------------------------------
	# 차례대로 하나씩 채우고, 하나 할 때마다 그림을 찍어 봄(README.md의 명령).
	# 1. 좋아하는 땅을 다 줄 세우기: 위의 likes[0] 하나 대신 likes 를 for 로 돌며 _tile_mark(…, "Like_")
	# 2. 꺼리는 것 줄: card.get("dislikes", []) 로 "Dislikes" 줄을 하나 더 만들고 _tile_mark(…, "Dislike_")
	# 3. 위와 아래 세모: 줄 끝에 UiTileIcons.Tri.new(true, 크기)(좋아함, 위) 와 UiTileIcons.Tri.new(false, 크기)(꺼림, 아래)
	#    빛깔은 Tri 가 알아서 칠함(UiTileIcons.C_UP, C_DOWN). 새 그림 파일은 만들지 않음
	# 4. 길게 누르면 문장 하나: 가꾸는 화면의 칩과 같은 꼴(ui/hud/tile_icons.gd 의 decorate 아래쪽과 show_balloon).
	#    문장은 새로 짓지 말고 자료에서(예: content/species.json 의 why). 카드에 늘 떠 있는 글자는 두지 않음
	# 5. 못 만난 이웃일 때의 꼴: met(아래 줄)이 false 면 기호를 흐리게(modulate) 하는 식
	#    var met: bool = Num.truthy(Game.state.rec.get(id)) or Num.truthy(Game.state.met.get(id))
	# 나영: 여기까지 --------------------------------------------------------------
	return self


## 칸 기호 하나: 가꾸는 화면의 칸 고르기 칩과 같은 육각형 견본(UiKit.Swatch)
## prefix 는 이름 앞에 붙임("Like_paddy", "Dislike_greenhouse"). 시험이 이 이름으로 찾음
func _tile_mark(tile_id: String, prefix: String) -> Control:
	var s := UiKit.Swatch.new(tile_color(tile_id), _icon())   # 그 칸의 빛깔로 칠한 육각형
	s.name = prefix + tile_id
	s.set_meta("tile", tile_id)                               # 어느 칸인지 적어 둠(시험과 나중의 말풍선이 씀)
	return s


## 그려 둔 기호를 모두 지움
func _clear() -> void:
	for c in get_children():
		remove_child(c)
		c.queue_free()


## 기호 크기. 크기 표가 없으면(시험에서 바로 만들 때) 26
func _icon() -> float:
	return float(m.get("icon", 26)) * 0.8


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
