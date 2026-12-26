class_name UiLessons
extends Node
## 해 보기(GD-46, 튜토리얼 넓히기 1차에서 3차): 첫 아침이 끝난 뒤, 어떤 기능을 처음 마주칠 때 그 자리에서 한 번 해 보는 짧은 안내.
## 해 보기 하나는 표(rows)의 한 줄임. 말과 기호는 words.gd 의 LESSONS 에 같은 열쇠로 둠. 더하는 법은 README.md "해 보기 더하기".
##   key   열쇠(저장, 말, 시험이 함께 씀)
##   where 하는 화면: "walk"(걷는 화면), "tend"(가꾸는 화면), "home"(걷는 화면과 집 안), "any"(집 밖 어디나), "dex", "map"(도감, 지도 창 안. 종이가 그 창 위에 뜸)
##   zone  그 구역에서만 되는 것이면 구역의 열쇠. 다른 구역에서는 뜨지 않고, 목록에는 "어디에 가면" 한 줄. 이 판에 없는 구역이면 목록에도 없음(shown)
##   many  구역이 여럿인 판에만 있는 것
##   strict 걸음이 나아간 뒤에도 can 이 까닭을 말하면 거둠(기다리던 이웃이 떠남)
##   due   저절로 뜨는 때. 참이면 처음 마주친 것
##   can   지금 할 수 없는 까닭 한 줄. 할 수 있으면 ""
##   did   저장에 남은 것으로 이미 해 봤음을 앎(옛 저장, 스스로 해 본 사람)
##   steps 걸음들. 걸음 하나는 {line, ok, ...}: ok 가 참이면 그 걸음은 된 것
##         line(말의 열쇠나 열쇠를 돌려주는 것), at(고리를 두를 단추), mark(땅 위 고리의 자리, 미터), btn(읽고 누르는 단추의 말. ok 대신)
##         latch(한 번 되면 되돌아가지 않음. 없으면 그 상태일 때만 된 것: 사진기를 내리면 다시 "사진기를 들어요"), bar(아래 띠를 한 번 폄), when(거짓이면 없는 걸음), where(그 걸음만 다른 화면에서 함. 그리로 이끎)
## 이 노드는 GameUi 바로 아래에 살아서 화면 틀을 다시 지어도(relayout) 남음. 종이와 고리는 UiTutorial 의 것을 빌려 씀(say_lesson).
## 막는 것은 없음: 다른 단추, 걷기, 가꾸기는 그대로 됨. 한 번에 하나만 뜸.
## 저장은 Game.state.les = {done:{열쇠:1}, later:{열쇠:1}, ch:{장:1}, now, k, man}. 처음 쓸 때만 생김(Store.fresh 는 그대로)

const FIRST_GAP := 6.0    # 이어서 한 뒤 첫 해 보기까지
## 첫 아침을 마친 바로 뒤의 숨 돌리기: 이만큼 지나거나, REST_MIN 이 지나고 끝난 자리에서 REST_WALK 미터 넘게 걸어가면 끝
const REST := 60.0
const REST_MIN := 10.0
const REST_WALK := 15.0
const GAP := 20.0         # 하나가 끝나거나 미룬 뒤 다음까지
const DROP := 10.0        # 저절로 뜬 것을 더 할 수 없게 된 채 이만큼 지나면 거둠(안 뜬 것으로)
const NOTE_T := 3.0       # 끝났다는 한 줄
const POLL := 0.5
const NEAR_PHOTO := 12.0
const NEAR_TRASH := 7.0
const NEAR_HIDE := 9.0
const NEAR_TRACE := 8.0
const AHEAD := 25.0       # 보는 쪽에 있으면 이만큼 멀어도 뜸(고리가 화면 안에 들어 있을 때만)
const TIME_NEAR := 130.0  # 이웃이 나올 때까지 남은 시간(초). 앉으면 시간이 열두 배로 가서 10초쯤
const WATCH_T := 1.0
const SIT_T := 4.0

## 시험과 그림 찍기에서는 저절로 뜨지 않음(저장을 끈 판). 해 보기의 시험만 켬
static var on_in_tests := false

var ui: GameUi
var gap := FIRST_GAP
var note_t := 0.0
var rest := 0.0
var _rest_at := Vector2.ZERO
## 이 해 보기를 하는 동안 일어난 일(걸음의 ok 가 읽음)
var ev := {}
var step_t := 0.0
var _base := {}
var _state_ref: Variant = null
var _poll := 0.0
var _zone := ""
var _drop_t := 0.0
var _shown := ""
var _rows: Array = []
var _az := INF
var _own := {"look": 0.0, "sit": 0.0, "meet": 0.0, "tab": ""}
## 귀띔 단추로 든 도구와 귀띔이 없던 이웃
var _hint_tool := {}
var _hint_no := {}
## 이미 본 계획의 답(다시 해 볼 때는 새로 세운 것만 침)
var _plan_was: Variant = null


func setup(u: GameUi) -> void:
	ui = u
	name = "Lessons"
	_rows = rows()
	Bus.photo.connect(func(info: Dictionary):
		if not info.has("none") and not info.has("ruined"):
			ev.photo = 1)
	Bus.pal_tab.connect(func(t: String): _own.tab = t)


# ---------------------------------------------------------------- 표

## 위에 있을수록 먼저 뜸: 오늘이 지나면 없어지는 것(손님, 이름, 머묾, 흔적)과 자리에 묶인 것(폐비닐, 탐조대, 집)이 먼저, 아무 때나 되는 것(소식, 지도)이 나중
func rows() -> Array:
	return [
		{"key": "travel", "where": "any", "many": true,
			"due": func(): return _next_zone() != "" and ui.map_available() and not bool(_w().cam_on),
			"can": func(): return "" if _next_zone() != "" else _cannot("travel"),
			"did": func(): return _been_out(),
			"steps": [
				{"line": "flip", "where": "map", "at": func(): return _map_turn(), "ok": func(): return ui.map.visible and ui.map.current_zone() == _next_zone()},
				{"line": "go", "where": "map", "at": func(): return _map_go(), "latch": true, "ok": func(): return ui.zone_id() != str(_base.zone)},
			]},
		{"key": "guest", "where": "any",
			"due": func(): return _guest_state() == "waiting" and ui.news.guest.is_visible_in_tree(),
			"can": func(): return "" if _guest_state() == "waiting" else _cannot("guest"),
			"did": func(): return not (Game.state.today.get("guest", {}) as Dictionary).is_empty(),
			"steps": [
				# 어느 쪽을 골라도 끝남. 고르는 것은 사람의 몫이라 두 단추를 함께 두른 종이를 가리킴
				{"line": "choose", "at": func(): return ui.news.guest, "latch": true, "ok": func(): return _guest_state() in ["taken", "sent"]},
			]},
		{"key": "intruder", "where": "any", "many": true,
			"due": func(): return _intruder() and ui.news.guest.is_visible_in_tree(),
			"can": func(): return "" if _intruder() else _cannot("intruder"),
			"did": func(): return _fixed() > 0,
			"steps": [
				# 걷어 내도, 그대로 둔다고 눌러도 끝남
				{"line": func(): return {"stay": "land", "leaving": "land", "spread": "spread"}.get(Game.sim.intruder_status(ui.zone_id()), "choose"), "at": func(): return _in(ui.news.guest, "IntruderFix"), "btn": UiTutorialWords.LESSON_SIDE, "latch": true, "ok": func(): return _fixed() > int(_base.fixed)},
			]},
		{"key": "name", "where": "walk",
			"due": func(): return _stage_sp(3) != "",
			"can": func(): return "" if _stage_sp(3) != "" else _cannot("name"),
			"did": func(): return not (Game.state.get("names", {}) as Dictionary).is_empty(),
			"steps": [
				# 적으면 이름 짓는 창(name_spot)이 저절로 뜸. 이름을 지어야 끝남
				{"line": "watch", "latch": true, "ok": func(): return (Game.state.get("names", {}) as Dictionary).size() > int(_base.get("names", 0))},
			]},
		{"key": "stage", "where": "walk",
			"due": func(): return _stage_sp(2) != "" or _stayed(2) > 0,
			"can": func(): return "" if _stage_sp(2) != "" or _stayed(2) > 0 else _cannot("stage"),
			"steps": [
				{"line": "watch", "latch": true, "ok": func(): return _stayed(2) > int(_base.get("stay", 0)) or (_stage_sp(2) == "" and _stayed(2) > 0)},
				{"line": func(): return "story" if _dex_part("StoryButton") != null else "pick", "where": "dex", "latch": true,
					"at": func(): return _dex_part("StoryButton") if _dex_part("StoryButton") != null else _dex_part("Sp_" + _story_sp()), "ok": func(): return ev.has("story")},
			]},
		{"key": "hidden", "where": "walk", "many": true,
			"due": func(): return _in_reach(_hidden_at(_hidden_sp())),
			"can": func(): return "" if _hidden_sp() != "" else _cannot("hidden"),
			"steps": [
				{"line": "go", "mark": func(): return _hidden_at(_hidden_sp()), "ok": func(): return _hidden_near()},
				{"line": "look", "at": func(): return ui.survey_hud.btn, "latch": true, "ok": func(): return _rec(_goal()) > 0.0},
				{"line": "when", "btn": UiTutorialWords.BTN_GOT},
			]},
		{"key": "time", "where": "walk", "many": true, "strict": true,
			"due": func(): return _late_sp() != "" and _till(_late_sp()) <= TIME_NEAR,
			"can": func(): return "" if _late_sp() != "" else _cannot("time"),
			"steps": [
				{"line": "wait", "bar": true, "at": func(): return _walk_btn("Sit"), "latch": true, "ok": func(): return Game.sim.visible(ui.zone_id(), _goal())},
				{"line": "meet", "latch": true, "ok": func(): return ev.has("met") or _rec(_goal()) > float(_base.rec)},
			]},
		_cam_row("water_cam", "stream", {"line": "look", "btn": UiTutorialWords.BTN_GOT}),
		_cam_row("tree_hide", "forest", {"line": "raise", "bar": true, "latch": true, "at": func(): return _walk_btn("Binoc"), "ok": func(): return bool(_w().binoc)}),
		_cam_row("mud_cam", "coast", {"line": "look", "btn": UiTutorialWords.BTN_GOT}),
		{"key": "trace", "where": "walk",
			"due": func(): return _trace_at(NEAR_TRACE) != Vector2.INF,
			"can": func(): return "" if _trace_at(INF) != Vector2.INF or Survey.pending(Game.state) > 0 else _cannot("trace"),
			"did": func(): return Survey.sent(Game.state) > 0,
			"steps": [
				{"line": "go", "mark": func(): return _trace_at(INF), "ok": func(): return _surveyed() or int(_w().survey.near_i) >= 0 or _w().survey.surveying()},
				{"line": "look", "at": func(): return ui.survey_hud.btn, "latch": true, "ok": func(): return _surveyed()},
				{"line": "carry", "mark": func(): return _box_at(), "ok": func(): return _w().survey.can_submit()},
				# 집에서 일지를 쓰며 내도 냄
				{"line": "send", "at": func(): return ui.survey_hud.btn, "latch": true, "ok": func(): return Survey.sent(Game.state) > int(_base.get("sent", 0))},
			]},
		{"key": "trash", "where": "walk",
			"due": func(): return _trash_at(NEAR_TRASH) != Vector2.INF,
			"can": func(): return "" if _trash_at(INF) != Vector2.INF else _cannot("trash"),
			"did": func(): return _tally("trash") > 0,
			"steps": [
				{"line": "pick", "mark": func(): return _trash_at(INF), "latch": true, "ok": func(): return _more("trash")},
			]},
		{"key": "hide", "where": "walk",
			"due": func(): return _hide_at(NEAR_HIDE) != Vector2.INF,
			"can": func(): return "" if _hide_at(INF) != Vector2.INF else _cannot("hide"),
			"steps": [
				{"line": "go", "mark": func(): return _hide_at(INF), "ok": func(): return str(_w().hide) == "hide"},
				{"line": "sit", "bar": true, "at": func(): return _walk_btn("Sit"), "ok": func(): return bool(_w().sit)},
				{"line": "wait", "latch": true, "ok": func(): return ev.has("sat")},
			]},
		{"key": "wall", "where": "home",
			"due": func(): return ui.in_room() and _photos_today(),
			"can": func(): return _cannot("home") if not _has_house() else ("" if _photos_today() else _cannot("wall")),
			"did": func(): return RoomRules.count(Game.state) > 0,
			"steps": [
				_door_step(), _enter_step(),
				{"line": "hang", "at": func(): return _tag("wall"), "latch": true, "ok": func(): return ev.has("hung")},
			]},
		{"key": "home", "where": "home",
			"due": func(): return bool(_room().get("near")) if _room() != null else false,
			"can": func(): return "" if _has_house() else _cannot("home"),
			"did": func(): return not Journal.pages(Game.state).is_empty(),
			"steps": [
				_door_step(), _enter_step(),
				{"line": func(): return "read" if int(_base.get("wrote", 0)) == 1 else "write", "at": func(): return _tag("rest"), "latch": true,
					"ok": func(): return ev.has("journal") and (int(_base.get("wrote", 0)) == 1 or Journal.written_today(Game.state))},
				# 쓴 뒤 "닫기"를 골라 쉬지 않으면 건너뜀. 쉬는 동안에만 있는 걸음이라 일어나면 저절로 잠자리로
				{"line": "rest", "when": func(): return _room() != null and str(_room().resting) != "", "at": func(): return _room().hud.stand_btn, "latch": true, "ok": func(): return str(_room().resting) == "" and step_t > 0.6},
				{"line": "bed", "at": func(): return _tag("bed"), "btn": UiTutorialWords.BTN_GOT},
			]},
		{"key": "photo", "where": "walk",
			"due": func(): return not _any_near(0.0, NEAR_PHOTO, false).is_empty() and bool(_w().get("cam_ready")),
			"can": func(): return "" if not _actors().is_empty() else _cannot("photo"),
			"did": func(): return PhotoAlbum.count() > 0,
			"steps": [
				{"line": "raise", "bar": true, "at": func(): return _walk_btn("Camera"), "ok": func(): return bool(_w().cam_on)},
				{"line": "shoot", "at": func(): return _photo_btn("Shutter"), "latch": true, "ok": func(): return ev.has("photo")},
				{"line": "stars", "btn": UiTutorialWords.BTN_NEXT},
				{"line": "album", "when": func(): return ui.album_available(), "at": func(): return _top("Screen_album"), "latch": true,
					"ok": func(): return ev.has("album")},
			]},
		{"key": "binoc", "where": "walk",
			"due": func(): return not _any_near(float(_w().cfg.watch_range), float(_w().cfg.watch_range) * WATCH_FAR, true).is_empty(),
			"can": func(): return "" if not _actors().is_empty() else _cannot("binoc"),
			"steps": [
				{"line": "raise", "bar": true, "at": func(): return _walk_btn("Binoc"), "ok": func(): return bool(_w().binoc)},
				{"line": "watch", "latch": true, "ok": func(): return ev.has("looked")},
			]},
		{"key": "watch", "where": "walk",
			"due": func(): return _watch_sp(NEAR_PHOTO) != "",
			"can": func(): return "" if _watch_sp(INF) != "" else _cannot("watch"),
			"did": func(): return _tally("watch") > 0,
			"steps": [
				{"line": "raise", "bar": true, "at": func(): return _walk_btn("Binoc"), "ok": func(): return str(_w().look_mode) == "watch"},
				{"line": "calm", "latch": true, "ok": func(): return _more("watch")},
			]},
		{"key": "invite", "where": "dex",
			"due": func(): return true,
			"can": func(): return "",
			"steps": [
				{"line": "pick", "at": func(): return _dex_part("List"), "ok": func(): return _dex_part("InviteCard") != null},
				{"line": "hold", "at": func(): return _dex_part("InviteCard"), "latch": true, "ok": func(): return ev.has("why")},
			]},
		{"key": "tide", "where": "any", "zone": "coast",
			"due": func(): return ui.top.tide.is_visible_in_tree() and not bool(_w().cam_on),
			"can": func(): return "",
			"steps": [
				{"line": "tap", "at": func(): return ui.top.tide, "latch": true, "ok": func(): return ev.has("tide")},
				{"line": "crab", "btn": UiTutorialWords.BTN_GOT},
			]},
		_item_row("bankgrass", "stream"),
		_item_row("nestbox", "forest"),
		_item_row("channelopen", "coast"),
		{"key": "guard", "where": "tend",
			"due": func(): return true,
			"can": func(): return _guard_can(),
			"did": func(): return _guards() > 0,
			"steps": [
				{"line": "tab", "bar": true, "at": func(): return _tool("Tab_care"), "ok": func(): return ui.state.tab == "care" or _guard_held()},
				{"line": "pick", "bar": true, "at": func(): return _tool("Chips"), "ok": func(): return _guard_held()},
				{"line": func(): return _held_id() if _guard_held() else "pick", "latch": true, "ok": func(): return _guards() > int(_base.get("guards", 0))},
				{"line": "comfort", "at": func(): return ui.ai.tab if not ui.ai._is_open() else _in(ui.ai.sheet, "Comfort"), "btn": UiTutorialWords.BTN_GOT},
			]},
		{"key": "care", "where": "tend",
			"due": func(): return _own.tab == "care" and ui.state.tab == "care",
			"can": func(): return _poor(_care_cost()),
			"did": func(): return _tally("items") > 0,
			"steps": [
				{"line": "tab", "bar": true, "at": func(): return _tool("Tab_care"), "ok": func(): return ui.state.tab == "care" or _held() == "item"},
				{"line": "pick", "bar": true, "at": func(): return _tool("Chips"), "ok": func(): return _held() == "item"},
				{"line": func(): return _held_id() if _held_id() in ["watergate", "rest"] else "place", "latch": true, "ok": func(): return _more("items")},
			]},
		{"key": "decor", "where": "tend",
			"due": func(): return _own.tab == "decor" and ui.state.tab == "decor",
			"can": func(): return _poor(float(_cheap_decor().get("cost", 0))),
			"did": func(): return _decor_count() > 0,
			"steps": [
				{"line": "tab", "bar": true, "at": func(): return _tool("Tab_decor"), "ok": func(): return ui.state.tab == "decor" or _held() == "decor"},
				{"line": "pick", "bar": true, "at": func(): return _tool("Chip_" + str(_cheap_decor().get("id", ""))), "ok": func(): return _held() == "decor"},
				{"line": "place", "latch": true, "ok": func(): return _decor_count() > int(_base.get("decor", 0))},
				{"line": "kinds", "btn": UiTutorialWords.BTN_GOT},
			]},
		{"key": "hint", "where": "tend", "drop": 0.0,
			"due": func(): return _hint_chip() != null and _hint_poor() == "",
			"can": func(): return _hint_can(),
			"steps": [
				{"line": "open", "at": func(): return ui.ai.tab, "ok": func(): return ui.ai._is_open() or _hint_held()},
				{"line": "pick", "at": func(): return _ai_row(), "ok": func(): return _hint_chip() != null or _hint_held()},
				{"line": "chip", "at": func(): return _hint_chip(), "ok": func(): return _hint_held()},
				{"line": "paint", "latch": true, "ok": func(): return ev.has("hinted")},
			]},
		{"key": "plan", "where": "tend", "drop": 0.0,
			"due": func(): return done("hint") and ui.ai._is_open(),
			"can": func(): return _plan_can(),
			"steps": [
				{"line": "open", "at": func(): return ui.ai.tab, "ok": func(): return ui.ai._is_open()},
				{"line": "pick", "at": func(): return _in(ui.ai.sheet, "Row_" + _plan_sp()), "ok": func(): return _plan_part("PlanGo") != null},
				{"line": "plan", "at": func(): return _plan_part("PlanGo"), "latch": true, "ok": func(): return ev.has("planned")},
				# 길이 있으면 여기서 끝나고 길잡이의 카드와 손가락에 맡김. 없을 때만 한 줄 더
				{"line": "read_no", "when": func(): return not bool(ev.get("planned_ok", true)), "at": func(): return _plan_part("PlanAnswer"), "btn": UiTutorialWords.BTN_GOT},
			]},
		{"key": "undo", "where": "tend",
			"due": func(): return _tend().can_undo() and not _tend().undo.in_stroke(),
			"can": func(): return "" if _tend() != null and _tend().can_undo() else _poor(_tile_cost()),
			"steps": [
				{"line": "paint", "bar": true, "at": func(): return _tool("Chips"), "ok": func(): return _tend().can_undo()},
				{"line": "undo", "bar": true, "at": func(): return _tool("Undo"), "latch": true, "ok": func(): return ev.has("undone")},
				{"line": "turn", "latch": true, "ok": func(): return float(ev.get("turn", 0.0)) > 0.25},
			]},
		{"key": "news", "where": "any",
			"due": func(): return _days() > 1 and not (Game.state.today.get("news", []) as Array).is_empty() and not bool(_w().cam_on),
			"can": func(): return "",
			"steps": [
				{"line": "open", "at": func(): return ui.news.head_btn, "ok": func(): return ui.news._open()},
				{"line": "read", "at": func(): return ui.news.came_box if ui.news.came_box.visible else ui.news.card, "btn": UiTutorialWords.BTN_GOT},
			]},
		{"key": "map", "where": "any",
			"due": func(): return _days() > 2 and ui.map_available() and not bool(_w().cam_on),
			"can": func(): return "",
			"did": func(): return _been_out(),
			"steps": [
				{"line": "open", "at": func(): return _top("Screen_map"), "latch": true, "ok": func(): return ev.has("map")},
				{"line": "read", "btn": UiTutorialWords.BTN_GOT},
			]},
	]


## 집으로 가는 두 걸음(집과 관찰 일지, 사진 벽이 함께 씀). 집 안이면 둘 다 된 것
func _door_step() -> Dictionary:
	return {"line": "door", "of": "home", "mark": func(): return _door(), "ok": func(): return ui.in_room() or bool(_room().get("near"))}


func _enter_step() -> Dictionary:
	return {"line": "enter", "of": "home", "at": func(): return _room().hud.door_btn, "ok": func(): return ui.in_room()}


## 구역마다 하나 있는 보는 자리에 서 보기(물속 카메라, 나무 위 관찰대, 갯벌 카메라). 열쇠는 world.hide_at 이 돌려주는 이름과 같음
func _cam_row(key: String, zid: String, then: Dictionary) -> Dictionary:
	return {"key": key, "where": "walk", "zone": zid,
		"due": func(): return _in_reach(_cam_at(key)),
		"can": func(): return "",
		"steps": [{"line": "go", "mark": func(): return _cam_at(key), "ok": func(): return str(_w().hide) == key}, then]}


## 구역의 얼굴이 되는 돌봄 하나 놓아 보기. 열쇠는 돌봄의 id 와 같음
func _item_row(id: String, zid: String) -> Dictionary:
	return {"key": id, "where": "tend", "zone": zid,
		"due": func(): return true,
		"can": func(): return _item_can(id),
		"did": func(): return _item_n(zid, id) > 0,
		"steps": [
			{"line": "tab", "of": "guard", "bar": true, "at": func(): return _tool("Tab_care"), "ok": func(): return ui.state.tab == "care" or _held_id() == id},
			{"line": "pick", "bar": true, "at": func(): return _tool("Chip_" + id), "ok": func(): return _held_id() == id},
			{"line": "place", "latch": true, "ok": func(): return _item_n(zid, id) > int(_base.items_n.get(id, 0))},
		]}


## 이 판에 있는 해 보기인가(목록과 저절로 뜨기)
func shown(key: String) -> bool:
	var r := row(key)
	if r.is_empty():
		return false
	var ids := GameUi.shown_zone_ids()
	return (not r.has("zone") or str(r.zone) in ids) and (not bool(r.get("many", false)) or ids.size() > 1)


## 지금 할 수 없는 까닭 한 줄. 할 수 있으면 ""
func _can(r: Dictionary) -> String:
	if _away(r):
		return UiTutorialWords.LESSON_ZONE.format({"zone": str(Game.content.zone(r.zone).name)})
	return str((r.can as Callable).call())


## 다른 구역의 것인가
func _away(r: Dictionary) -> bool:
	return r.has("zone") and str(r.zone) != ui.zone_id()


func row(key: String) -> Dictionary:
	for r in _rows:
		if r.key == key:
			return r
	return {}


func keys() -> Array:
	return _rows.map(func(r): return r.key)


# ---------------------------------------------------------------- 저장

func _les() -> Dictionary:
	var l = Game.state.get("les")
	return l if l is Dictionary else {}


func _les_w() -> Dictionary:
	if not (Game.state.get("les") is Dictionary):
		Game.state.les = {}
	return Game.state.les


func _flag(kind: String, key: String) -> bool:
	var d = _les().get(kind)
	return d is Dictionary and Num.truthy(d.get(key))


func _put(kind: String, key: String) -> void:
	var l := _les_w()
	if not (l.get(kind) is Dictionary):
		l[kind] = {}
	l[kind][key] = 1


func now() -> String:
	return str(_les().get("now", ""))


func done(key: String) -> bool:
	return _flag("done", key)


func later(key: String) -> bool:
	return _flag("later", key)


func _mark_done(key: String) -> void:
	_put("done", key)
	if later(key):
		_les_w().later.erase(key)
	Game.store.save()


## 해 봤는가(목록의 동그라미). 저장에 남은 것으로 드러나면 해 본 것
func tried(key: String) -> bool:
	if done(key):
		return true
	var r := row(key)
	return r.has("did") and bool((r.did as Callable).call())


## 첫 아침의 장(1~5)을 해 봤는가. 장마다 적기 전의 저장은 첫 아침을 마쳤으면 다섯 다 해 본 것
func chapter_done(ch: int) -> bool:
	if _les().get("ch") is Dictionary:
		return _flag("ch", str(ch))
	return Num.truthy(Game.state.get("tut", {}).get("done"))


## 장 적기를 시작함: 이미 첫 아침을 마친 판이면 다섯을 다 적어 두고
func seed_chapters() -> void:
	if _les().get("ch") is Dictionary:
		return
	var all := Num.truthy(Game.state.get("tut", {}).get("done"))
	_les_w().ch = {}
	for i in UiTutorialWords.CHAPTERS.size():
		if all:
			_put("ch", str(i + 1))


func note_chapter(ch: int) -> void:
	seed_chapters()
	_put("ch", str(ch))


# ---------------------------------------------------------------- 시작과 끝

func enabled() -> bool:
	return Game.store != null and (not Game.store.disabled or on_in_tests)


## 지금 이 해 보기가 떠 있거나 곧 뜸(같은 말을 하는 알림을 띄우지 않으려고 도구 칸과 집이 물음)
func covers(key: String) -> bool:
	if not enabled() or ui.tutorial == null or ui.tutorial.active():
		return false
	if now() == key or (key == "care" and (now() == "guard" or now() in ZONE_ITEMS)):
		return true
	return now() == "" and gap <= 1.0 and rest <= 0.0 and not tried(key) and not later(key) and _can(row(key)) == ""


## 첫 아침이 끝남(끝까지 했거나 건너뜀): 첫 해 보기까지 숨을 돌림
func take_rest() -> void:
	rest = REST
	gap = 0.0
	var w = _w()
	_rest_at = w.pos if w != null else Vector2.ZERO


## 숨 돌리는 중이면 참
func _resting(dt: float) -> bool:
	if rest <= 0.0:
		return false
	rest -= dt
	if rest < REST - REST_MIN and (_w().pos as Vector2).distance_to(_rest_at) > REST_WALK:
		rest = 0.0
	return rest > 0.0


## 시작함. manual 이면 목록에서 누른 것
func begin(key: String, manual: bool = false) -> void:
	if row(key).is_empty():
		return
	var l := _les_w()
	l.now = key
	l.k = 0
	l.man = 1 if manual else 0
	# 상대가 되는 이웃을 처음에 정해 둠(때가 지나거나 흔적을 찾은 뒤에도 같은 이웃을 말하게)
	l.sp = _hidden_sp() if key == "hidden" else (_late_sp() if key == "time" else "")
	note_t = 0.0
	if key == "plan" and ui.ai != null:
		# 앞의 답이나 하던 길잡이를 걷어 단추부터 다시
		ui.ai.drop_plan()
		ui.ai.refresh()
	_fresh_run()
	Game.store.save()
	Bus.ui.emit()


## 하는 동안의 셈을 처음으로(시작할 때, 저장을 이어서 열 때)
func _fresh_run() -> void:
	ev = {}
	step_t = 0.0
	_drop_t = 0.0
	_az = INF
	_shown = ""
	_hint_tool = {}
	_hint_no = {}
	_plan_was = ui.ai._plan.res if ui.ai != null else null
	if ui.dex != null:
		# 앞서 펴 둔 이야기를 접어, 다시 해 볼 때도 눌러서 펴게
		for k in ui.dex._open.keys():
			if str(k).ends_with("story"):
				ui.dex._open.erase(k)
	_base = {"trash": _tally("trash"), "items": _tally("items"), "watch": _tally("watch"), "trace": _tally("trace"), "decor": _decor_count(),
		"wrote": 1 if Journal.written_today(Game.state) else 0, "sent": Survey.sent(Game.state), "names": (Game.state.get("names", {}) as Dictionary).size(),
		"stay": _stayed(2), "guards": _guards(), "zone": ui.zone_id(), "fixed": _fixed(), "rec": _rec(_goal()), "items_n": {}}
	for id in ZONE_ITEMS:
		_base.items_n[id] = _item_n(ui.zone_id(), id)


func _clear_now() -> void:
	var l := _les_w()
	for k in ["now", "k", "man", "sp"]:
		l.erase(k)
	_shown = ""


func complete() -> void:
	_mark_done(now())
	_clear_now()
	gap = GAP
	if _guiding():
		# 길잡이의 카드와 손가락이 이어받음. 종이를 겹쳐 띄우지 않음
		note_t = 0.0
		ui.tutorial.say("")
		ui.tutorial.aim(null)
	else:
		note_t = NOTE_T
		ui.tutorial.say_note(UiTutorialWords.LESSON_DONE)
	Game.store.save()
	Bus.ui.emit()


## "나중에": 다시 저절로 뜨지 않음. 수첩 목록에는 안 해 본 것으로 남음(해 본 것을 다시 하다 미루면 해 본 것 그대로)
func put_off() -> void:
	var key := now()
	if key == "":
		return
	if not done(key):
		_put("later", key)
	_clear_now()
	gap = GAP
	ui.tutorial.say("")
	ui.tutorial.aim(null)
	Game.store.save()
	Bus.ui.emit()
	Bus.toast.emit(_pick(UiTutorialWords.LESSON_LATER_TOAST), "", 0)


## 거둠: 해 본 것으로도 미룬 것으로도 적지 않음(다른 화면으로 갔거나 할 수 없게 됨, 첫 아침을 다시 봄)
func drop(why: String = "") -> void:
	if now() == "" and note_t <= 0.0:
		return
	_clear_now()
	note_t = 0.0
	gap = DROP
	if ui.tutorial != null:
		ui.tutorial.say("")
		ui.tutorial.aim(null)
	Game.store.save()
	Bus.ui.emit()
	if why != "":
		Bus.toast.emit(why, "", 0)


## 목록에서 누를 수 있는가. 못 하면 까닭 한 줄
func cannot(key: String) -> String:
	if ui.tutorial != null and ui.tutorial.active():
		return UiTutorialWords.LESSON_FIRST
	return _can(row(key))


# ---------------------------------------------------------------- 한 장면

## UiTutorial.frame 이 첫 아침이 아닐 때 부름. 해 보기가 종이를 쓰는 중이면 참(그동안 한 줄 귀띔은 쉼)
func frame(dt: float) -> bool:
	if not (Game.state.get("today") is Dictionary) or _w() == null:
		return false
	if _state_ref == null or not is_same(_state_ref, Game.state):
		# 새 판, 이어서 하기: 하던 해 보기가 저장에 있으면 그 걸음부터
		_state_ref = Game.state
		note_t = 0.0
		gap = FIRST_GAP
		rest = 0.0
		_own.tab = ""
		_zone = ui.zone_id()
		_fresh_run()
	if _zone != ui.zone_id():
		# 새 구역에 막 왔으면 둘러볼 틈을 줌
		_zone = ui.zone_id()
		gap = maxf(gap, FIRST_GAP)
	_watch(dt)
	if now() != "":
		_run(dt)
		return true
	if note_t > 0.0:
		note_t -= dt
		if not ui.dex.visible and not ui.map.visible:
			ui.tutorial.put_over(null)
		ui.tutorial.place_lesson()
		ui.tutorial.aim(null)
		if note_t <= 0.0:
			ui.tutorial.say("")
		return true
	ui.tutorial.put_over(null)
	var in_dex: bool = ui.dex != null and ui.dex.visible
	if not enabled() or _guiding() or (ui.modal_open() and not in_dex) or (ui.opening != null and ui.opening.playing) or ui.going():
		return false
	gap = maxf(0.0, gap - dt)
	var resting := _resting(dt)
	_poll += dt
	if _poll < POLL:
		return false
	_poll = 0.0
	_note_did()
	if gap > 0.0 or resting or ui.tutorial.visible:
		return false
	for r in _rows:
		if done(r.key) or later(r.key) or not shown(r.key) or not _place_ok(str(r.where)) or in_dex != (r.where == "dex") or (r.where != "tend" and bool(_w().sit)):
			continue
		if not _away(r) and bool((r.due as Callable).call()) and _can(r) == "":
			begin(r.key)
			_run(0.0)
			return true
	return false


## 저장에 드러난 것은 해 본 것으로 적음(옛 저장, 안내 없이 스스로 한 것)
func _note_did() -> void:
	for r in _rows:
		if not done(r.key) and r.has("did") and bool((r.did as Callable).call()):
			_mark_done(r.key)


## 해 보기가 떠 있지 않아도(첫 아침 동안에도) 스스로 한 것을 봄. 저장에 남지 않는 일(쌍안경, 앉기, 지도 열기...)만
func watch(dt: float) -> void:
	if Game.state.get("today") is Dictionary and _w() != null:
		_watch(dt)


func _watch(dt: float) -> void:
	var w = _w()
	var walk := Game.mode == Game.MODE_WALK and not ui.in_room()
	_own.look = float(_own.look) + dt if walk and bool(w.binoc) and str(w.look_sp) != "" else 0.0
	if float(_own.look) > WATCH_T:
		_seen("binoc", "looked")
	_own.sit = float(_own.sit) + dt if walk and bool(w.sit) and str(w.hide) == "hide" else 0.0
	if float(_own.sit) > SIT_T:
		_seen("hide", "sat")
	_own.meet = float(_own.meet) + dt if walk and now() == "time" and int(_les().get("k", 0)) > 0 and str(w.look_sp) == _goal() else 0.0
	if float(_own.meet) > WATCH_T:
		ev.met = 1
	if ui.map != null and ui.map.visible:
		_seen("map", "map")
	if ui.album != null and ui.album.visible:
		ev.album = 1
	if ui.news != null and ui.news.is_visible_in_tree() and ui.news._small_head() and ui.news._open():
		_seen("news", "news")
	var r := _room()
	if r != null and is_instance_valid(r.journal_sheet) and r.journal_sheet.visible:
		ev.journal = 1
	_bind()
	if ui.dex != null and ui.dex.visible and _dex_part("StoryText") != null:
		_seen("stage", "story")
	var res = ui.ai._plan.res if ui.ai != null else null
	# 발자국이 없다는 답은 해 본 것이 아님
	if res != null and not is_same(res, _plan_was) and str(res.get("reason", "")) != "no_step":
		_plan_was = res
		ev.planned_ok = Num.truthy(res.get("ok"))
		_seen("plan", "planned")
	var t = _tend()
	if t != null and Game.mode == Game.MODE_TEND:
		var az := float(t.az)
		if _az != INF:
			ev.turn = float(ev.get("turn", 0.0)) + absf(wrapf(az - _az, -PI, PI))
		_az = az


## 가꾸는 화면과 방의 알림을 이음(그 둘은 화면 틀보다 늦게 섬)
func _bind() -> void:
	var t = _tend()
	if t != null and not t.undone.is_connected(on_undone):
		t.undone.connect(on_undone)
		t.used.connect(on_used)
	var r := _room()
	if r != null and not r.hung.is_connected(on_hung):
		r.hung.connect(on_hung)
	if ui.top != null and ui.top.tide != null and not ui.top.tide.pressed.is_connected(on_tide):
		ui.top.tide.pressed.connect(on_tide)
	if ui.dex != null and not ui.dex.why_shown.is_connected(on_why):
		ui.dex.why_shown.connect(on_why)


## 떠 있는 해 보기의 일이면 그 걸음에 적고, 떠 있지 않으면 해 본 것으로 적음
func _seen(key: String, what: String) -> void:
	if now() == key:
		ev[what] = 1
	elif enabled() and not done(key):
		_mark_done(key)


## 가꾸는 화면이 칸을 되돌렸음(tend.gd 의 undone)
func on_undone() -> void:
	_seen("undo", "undone")


## 가꾸는 화면이 한 칸에 도구를 씀(tend.gd 의 used)
func on_used(tool: Dictionary) -> void:
	if not _hint_tool.is_empty() and tool.get("t") == _hint_tool.get("t") and tool.get("id") == _hint_tool.get("id"):
		_seen("hint", "hinted")


## 예보의 귀띔 단추를 누름(ai_panel.gd)
func on_hint(tool: Dictionary) -> void:
	_hint_tool = tool.duplicate()


## 처음 해 보는 길잡이인가(발자국이 없어도 한 번은 엶. 목록에서 다시 할 때는 발자국을 씀)
func guide_gift() -> bool:
	return now() == "plan" and not done("plan")


## 길잡이가 시작함(ai_panel.gd). 짚어 주는 것은 한 번에 하나라, 하던 다른 해 보기는 거둠
func on_guide() -> void:
	if now() != "plan":
		drop()


## 길잡이의 카드가 떠 있는가. 그동안에는 새 해 보기가 뜨지 않음
func _guiding() -> bool:
	return ui.guide != null and ui.guide.visible


## 도감의 초대 카드에서 까닭을 봄(dex.gd 의 why_shown)
func on_why() -> void:
	_seen("invite", "why")


## 위 띠의 물때를 누름
func on_tide() -> void:
	_seen("tide", "tide")


## 사진을 벽에 걺(room.gd 의 hung)
func on_hung() -> void:
	ev.hung = 1


func _place_ok(where: String) -> bool:
	var walk := Game.mode == Game.MODE_WALK
	match where:
		"dex":
			return ui.dex != null and ui.dex.visible
		"map":
			return ui.map != null and ui.map.visible
		"walk":
			return walk and not ui.in_room()
		"tend":
			return not walk
		"home":
			return walk
	return not ui.in_room()


## 다른 화면에 있을 때 먼저 할 일: [말의 열쇠, 단추]. 맞는 화면이면 빈 배열
func _go_first(where: String) -> Array:
	if _place_ok(where):
		return []
	if where == "dex":
		return ["dex", _top("Screen_dex")]
	if where == "map":
		return ["map", _top("Screen_map")]
	if ui.in_room():
		return ["leave", _room().hud.leave_btn]
	return ["tend" if where == "tend" else "walk", ui.top.mode_btn]


func _steps(r: Dictionary) -> Array:
	return (r.steps as Array).filter(func(s): return not s.has("when") or bool((s.when as Callable).call()))


func _run(dt: float) -> void:
	var r := row(now())
	var l := _les_w()
	if r.is_empty():
		_clear_now()
		return
	var tut := ui.tutorial
	var here: Dictionary = _steps(r)[_cur(_steps(r), l)]
	var where := str(here.get("where", r.where))
	var over: UiSheet = {"dex": ui.dex, "map": ui.map}.get(where)
	if over != null and not over.visible:
		over = null
	tut.put_over(over)
	if (ui.modal_open() and over == null) or ui.going():
		tut.aim(null)
		tut.show_mark_at(Vector2.INF)
		return
	step_t += dt
	# 걸음이 제 화면을 가지면(머묾을 적은 뒤의 도감) 저절로 뜬 것도 그리로 이끎
	var man := Num.truthy(l.get("man")) or here.has("where")
	# 굳는 걸음이 이미 됐으면 화면이 바뀌었어도 이끌 것이 없음(지도에서 건너와 지도가 닫힘)
	var first := [] if _next_ok(r, l) else _go_first(where)
	var why: String = _can(r) if first.is_empty() or _away(r) else ""
	# 이미 끝낸 일 때문에 할 수 없게 된 것(마지막 폐비닐을 주움)은 걸음이 먼저 앎
	if first.is_empty():
		var was := int(l.get("k", 0))
		_advance(r, l)
		if now() == "":
			return
		if int(l.get("k", 0)) != was:
			# 다음 걸음은 다른 화면의 것일 수 있어 처음부터 다시 봄
			_run(0.0)
			return
	var steps := _steps(r)
	if (not man and not first.is_empty()) or (why != "" and (int(l.get("k", 0)) == 0 or _away(r) or bool(r.get("strict", false)))):
		_drop_t += dt
		if _drop_t > float(r.get("drop", DROP)):
			drop(why if man else "")
			return
		if not first.is_empty() and not man:
			# 저절로 뜬 것은 다른 화면으로 가면 조용히 숨었다가 곧 돌아오면 이어짐
			tut.say("")
			tut.aim(null)
			tut.show_mark_at(Vector2.INF)
			_shown = ""
			return
	else:
		_drop_t = 0.0
	var i := _cur(steps, l)
	if not first.is_empty():
		_say(r, steps, i, _pick(UiTutorialWords.LESSON_GO[first[0]]), "", "go_" + str(first[0]))
		tut.aim(first[1])
		tut.show_mark_at(Vector2.INF)
		return
	var st: Dictionary = steps[i]
	var lk: String = st.line if st.line is String else str((st.line as Callable).call())
	var text := _pick(UiTutorialWords.LESSONS[st.get("of", r.key)].lines[lk]).format(_args())
	var fresh := _say(r, steps, i, text, str(st.get("btn", "")), lk)
	var target: Control = (st.at as Callable).call() if st.has("at") else null
	if bool(st.get("bar", false)):
		if fresh and ui.bars_folded():
			ui.set_bars_folded(false)
		if ui.bars_folded():
			target = _fold_btn()
	if over != null and over == ui.dex and target != null:
		target = _dex_show(target, fresh)
	if st.has("btn") and target == null:
		target = tut.act_btn
	tut.aim(target)
	tut.show_mark_at((st.mark as Callable).call() if st.has("mark") else Vector2.INF)


## 지금 보일 걸음: 굳은 걸음(l.k) 다음부터 아직 안 된 첫 걸음
func _cur(steps: Array, l: Dictionary) -> int:
	var i := int(l.get("k", 0))
	while i < steps.size() - 1 and steps[i].has("ok") and not Num.truthy(steps[i].get("latch")) and bool((steps[i].ok as Callable).call()):
		i += 1
	return mini(i, steps.size() - 1)


## 다음에 굳을 걸음이 이미 됐는가
func _next_ok(r: Dictionary, l: Dictionary) -> bool:
	var steps := _steps(r)
	for i in range(int(l.get("k", 0)), steps.size()):
		if not steps[i].has("ok"):
			return false
		if Num.truthy(steps[i].get("latch")):
			return bool((steps[i].ok as Callable).call())
	return false


## 된 걸음을 굳힘. 다 되면 끝
func _advance(r: Dictionary, l: Dictionary) -> void:
	var steps := _steps(r)
	for _n in steps.size():
		# 다음 굳는 걸음까지는 그 앞의 상태 걸음을 건너뛰고도 됨(되돌리면 "칠하기"는 다시 안 된 것이 되지만 되돌리기는 했음)
		var j := int(l.get("k", 0))
		while j < steps.size() and steps[j].has("ok") and not Num.truthy(steps[j].get("latch")):
			j += 1
		if j >= steps.size() or not steps[j].has("ok") or not bool((steps[j].ok as Callable).call()):
			return
		_pass(j, steps.size())
		if now() == "":
			return


func _pass(i: int, n: int) -> void:
	if i + 1 >= n:
		complete()
		return
	_les_w().k = i + 1
	step_t = 0.0
	Game.store.save()


## 읽고 누르는 걸음의 단추
func _on_btn() -> void:
	var r := row(now())
	if r.is_empty():
		return
	var steps := _steps(r)
	_pass(_cur(steps, _les()), steps.size())


## 종이에 말함. 새 걸음이면 참
func _say(r: Dictionary, steps: Array, i: int, text: String, btn: String, id: String) -> bool:
	var key := "%s|%d|%s" % [r.key, i, id]
	var fresh := key != _shown
	if fresh:
		_shown = key
		step_t = 0.0
	ui.tutorial.say_lesson(str(UiTutorialWords.LESSONS[r.key].name), i, steps.size(), text, btn, _on_btn, UiTutorialWords.LESSONS[r.key].icon)
	return fresh


# ---------------------------------------------------------------- 말

func _pick(line: Array) -> String:
	return str(line[mini(1 if _touch() else 0, line.size() - 1)])


func _touch() -> bool:
	return UiLayout.touch() or ui.is_phone()


func _args() -> Dictionary:
	var sp := ""
	match now():
		"hint": sp = _hint_sp()
		"plan": sp = _plan_sp()
		"watch": sp = _watch_sp(INF)
		"name": sp = _stage_sp(3)
		"stage": sp = _stage_sp(2) if int(_les().get("k", 0)) == 0 else _story_sp()
		"hidden", "time": sp = _goal()
	var zone := str(Game.content.zone(_next_zone()).name) if now() == "travel" and _next_zone() != "" else ""
	return {
		"zone_eul": Text.josa(zone, "을/를"), "zone_ro": Text.josa(zone, "으로/로"), "box": _box_name(),
		"sp_eun": Text.josa(str(Game.content.sp[sp].name), "은/는") if sp != "" else "", "when": _when(sp),
		"left": Num.js_str(Game.cfg.comfort.intruderLeft), "tide": ui.top.tide.text,
		"gain": Num.js_str(Game.cfg.income.guest), "hit": Num.js_str(Game.sim.guest_hit_preview(ui.zone_id())) if now() == "guest" else "",
		"sp_eul": Text.josa(str(Game.content.sp[sp].name), "을/를") if sp != "" else UiTutorialWords.LESSON_SOMEONE,
		"items": ", ".join(PackedStringArray(_open_items().map(func(it): return str(it.name)))),
		"item_eul": Text.josa(ui.tools.tool_name(_tool_now()), "을/를") if _held() == "item" else "",
		"decor_eul": Text.josa(str(_cheap_decor().get("name", "")), "을/를"),
	}


func _cannot(key: String) -> String:
	return str(UiTutorialWords.LESSONS[key].cannot)


func _poor(cost: float) -> String:
	return "" if cost <= float(Game.state.get("money", 0)) else UiTutorialWords.LESSON_POOR.format({"n": Num.js_str(cost)})


# ---------------------------------------------------------------- 게임에서 읽는 것

const WATCH_FAR := 3.5   # 쌍안경으로 바라볼 수 있는 거리(맨눈의 배)


func _w() -> Node:
	return ui.walk_node()


func _tend() -> Node:
	return ui.tend_node()


func _room() -> Node:
	return get_tree().get_first_node_in_group("room_root")


func _world() -> Node:
	return _w().get("world")


func _z() -> Dictionary:
	return Game.state.z[ui.zone_id()]


func _days() -> int:
	return (int(Game.state.year) - 1) * 1000 + int(Game.state.day)


func _tally(k: String) -> float:
	var t = Game.state.get("tally")
	return float(t.get(k, 0)) if t is Dictionary else 0.0


func _more(k: String) -> bool:
	return _tally(k) > float(_base.get(k, 0))


## 지금 보이는 이웃들(날아가는 것은 뺌)
func _actors() -> Array:
	return get_tree().get_nodes_in_group("actors").filter(func(a): return a is Node3D and not bool(a.get("gone")) and str(a.get("state")) != "fly" and Game.content.sp.has(str(a.get("sp"))))


## 나에게서 lo~hi 미터에 있는 이웃. front 면 보는 쪽(좌우 45도)만
func _any_near(lo: float, hi: float, front: bool) -> Array:
	var w = _w()
	var look := Vector2(-sin(float(w.yaw)), -cos(float(w.yaw)))
	return _actors().filter(func(a):
		var v: Vector2 = Vector2(a.global_position.x, a.global_position.z) - w.pos
		return v.length() >= lo and v.length() <= hi and (not front or v.normalized().dot(look) > 0.7))


func _closest(list: Array, r: float) -> Vector2:
	var best := Vector2.INF
	var d := r
	for p: Vector2 in list:
		var l: float = p.distance_to(_w().pos)
		if l <= d:
			d = l
			best = p
	return best


func _trash_at(r: float) -> Vector2:
	return _closest((_z().get("trash", []) as Array).filter(func(o): return not Num.truthy(o.get("got"))).map(func(o): return Vector2(float(o.x), float(o.z)) * UiTutorial.U), r)


func _hide_at(r: float) -> Vector2:
	var world = _world()
	if world == null or str(world.zone_id) != ui.zone_id():
		return Vector2.INF
	return _closest((world.hide_spots() as Array).filter(func(p): return world.hide_at(p.x, p.y) == "hide"), r)


func _has_house() -> bool:
	return RoomRules.has_house(ui.zone_id()) and not RoomRules.door_spot(Game.state).is_empty()


func _door() -> Vector2:
	var d := RoomRules.door_spot(Game.state)
	return Vector2(float(d.x), float(d.z)) if not d.is_empty() else Vector2.INF


func _photos_today() -> bool:
	return not RoomPhotos.today(get_tree()).is_empty()


## 다른 구역에 가 본 적이 있는가(지도를 써 봤음)
func _been_out() -> bool:
	if ui.zone_id() != "field":
		return true
	for id in Game.state.get("rec", {}):
		if Num.truthy(Game.state.rec[id]) and Game.content.sp.has(id) and str(Game.content.sp[id].zone) != "field":
			return true
	return false


func _tool_now() -> Dictionary:
	var t = _tend()
	return t.tool if t != null and t.tool is Dictionary else {}


func _held() -> String:
	return str(_tool_now().get("t", ""))


func _held_id() -> String:
	return str(_tool_now().get("id", ""))


## 돌봄의 물건. 푯말과 가림막은 따로 해 보므로(guard) 뺌
func _open_items() -> Array:
	return (Game.content.zone(ui.zone_id()).items as Array).filter(func(it): return Game.sim.item_open(ui.zone_id(), it.id) and not str(it.id) in GUARDS)


## 돌봄 하나를 놓는 데 드는 가장 적은 돈(가진 것이 있으면 0)
func _care_cost() -> float:
	var c := INF
	for it in _open_items():
		c = minf(c, 0.0 if float(_z().get("stock", {}).get(it.id, 0)) > 0 else Game.sim.item_cost(ui.zone_id(), it.id))
	return c


func _tile_cost() -> float:
	var c := INF
	for t in Game.content.zone(ui.zone_id()).paintTiles:
		if not Num.truthy(t.get("money")):
			c = minf(c, Game.sim.tile_cost(ui.zone_id(), t.id))
	return c


func _decor_count() -> int:
	return (_z().get("decor", {}) as Dictionary).size() if _z().get("decor") is Dictionary else 0


## 이 구역에서 가장 싼 꾸밈 {id, name, cost}. 없으면 빈 것
func _cheap_decor() -> Dictionary:
	var best := {}
	for d in Game.content.zone(ui.zone_id()).get("decor", []):
		if Num.truthy(d.get("hidden")):
			continue
		var c := float(Num.or_(Game.cfg.decorCost, d.id, 3))
		if best.is_empty() or c < float(best.cost):
			best = {"id": d.id, "name": d.name, "cost": c}
	return best


# 귀띔

## 귀띔이 나올 만한 이웃(예보에서 아직 높음이 아니고 모름이 아님). 귀띔이 없던 이웃은 건너뜀
func _hint_list() -> Array:
	var zid := ui.zone_id()
	var z: Dictionary = Game.content.zone(zid)
	if str(z.get("aiDetail", "")) != "count" or ui.ai == null:
		return []
	return ui.ai._rows(zid, z, Game.rules.counts(zid)).filter(func(r): return not r.silent and int(r.L) < 2 and not _hint_no.has(r.id)).map(func(r): return str(r.id))


## 누르라고 할 이웃. 이미 골랐는데 셈이 끝나도 귀띔 단추가 없으면 다음 이웃
func _hint_sp() -> String:
	var sel := str(ui.state.sel_sp)
	var ls := _hint_list()
	if sel in ls and ui.ai._is_open() and step_t > 0.5 and not bool(ui.ai._exp.busy) and str(ui.ai._exp.sp) == sel and _hint_chip() == null:
		_hint_no[sel] = 1
		ls.erase(sel)
	return "" if ls.is_empty() else str(ls[0])


func _hint_can() -> String:
	if str(Game.content.zone(ui.zone_id()).get("aiDetail", "")) != "count":
		return UiTutorialWords.LESSON_FIELD
	if _hint_held() or _hint_chip() != null:
		return _hint_poor()
	return _cannot("hint") if _hint_list().is_empty() else _poor(_tile_cost())


## 예보에 떠 있는 귀띔 단추. "줄이라"는 귀띔(-)은 한 칸 칠하기로 끝나지 않아 뺌
func _hint_chip() -> Button:
	if ui.ai == null or not ui.ai.sheet.is_visible_in_tree():
		return null
	var c := ui.ai.sheet.find_child("HintChip", true, false) as Button
	return c if c != null and c.is_visible_in_tree() and not bool(c.get_meta("less", false)) else null


func _hint_poor() -> String:
	var t: Dictionary = _hint_tool if _hint_held() else (_hint_chip().get_meta("tool", {}) if _hint_chip() != null else {})
	if t.is_empty() or not Num.truthy(t.get("id")):
		return ""
	return _poor(Game.sim.item_cost(ui.zone_id(), t.id) if t.t == "item" else Game.sim.tile_cost(ui.zone_id(), t.id))


func _hint_held() -> bool:
	return not _hint_tool.is_empty() and _held() == str(_hint_tool.t) and _held_id() == str(_hint_tool.id)


# 손님, 흔적, 단계(2차)

const GUARDS := ["sign", "blind"]


func _guest_state() -> String:
	var g = _z().get("guest")
	return str(g.get("state", "")) if g is Dictionary else ""


func _trace_at(r: float) -> Vector2:
	return _closest((_z().get("traces", []) as Array).filter(func(o): return not Num.truthy(o.get("found"))).map(func(o): return WalkSurvey.trace_xz(o)), r)


## 이번에 흔적을 살폈거나, 살필 흔적은 없는데 안 낸 기록이 있음
func _surveyed() -> bool:
	return _more("trace") or (_trace_at(INF) == Vector2.INF and Survey.pending(Game.state) > 0)


func _box_at() -> Vector2:
	var world = _world()
	return _closest(world.hide_spots(), INF) if world != null and str(world.zone_id) == ui.zone_id() else Vector2.INF


## 지금 바라보면 k 단계(2 머묾, 3 깃듦)가 적히는 이웃. 바라보는 중인 이웃이 먼저. 없으면 ""
func _stage_sp(k: int) -> String:
	var zid := ui.zone_id()
	var ls: Array = GameUi.shown_species(zid).map(func(sp): return str(sp.id)).filter(func(id):
		return int(float(Game.state.rec.get(id, 0))) == k - 1 and Game.sim.stage(id) >= k and Game.sim.can_record(zid, id))
	if ls.is_empty():
		return ""
	return str(_w().look_sp) if str(_w().look_sp) in ls else str(ls[0])


## 이 구역에서 k 단계까지 적은 이웃의 수
func _stayed(k: int) -> int:
	return GameUi.shown_species(ui.zone_id()).filter(func(sp): return float(Game.state.rec.get(sp.id, 0)) >= k).size()


## 실제 이야기를 볼 이웃: 도감에서 고른 이웃이 머묾을 적었으면 그 이웃, 아니면 이 구역에서 머묾을 적은 이웃
func _story_sp() -> String:
	var ls: Array = GameUi.shown_species(ui.zone_id()).map(func(sp): return str(sp.id)).filter(func(id): return float(Game.state.rec.get(id, 0)) >= 2.0)
	if ls.is_empty():
		return ""
	return ui.dex.sel if ui.dex.sel in ls else str(ls[-1])


## 전에 적었고 오늘 지켜보면 편안해하는 이웃(WalkWatch 의 look_mode "watch"가 될 이웃)이 r 미터 안에. 가까운 것부터. 없으면 ""
func _watch_sp(r: float) -> String:
	var zid := ui.zone_id()
	var best := ""
	var d := r
	for a in _actors():
		var id := str(a.sp)
		var l: float = Vector2(a.global_position.x, a.global_position.z).distance_to(_w().pos)
		if l <= d and Num.truthy(Game.state.rec.get(id)) and Game.sim.visible(zid, id) and not Game.sim.can_record(zid, id) \
				and not Num.truthy(Game.state.today.watched.get(id)) and float(Game.state.comfort.get(id, 0)) < 100.0:
			d = l
			best = id
	return best


## 놓은 푯말과 가림막의 수
func _guards() -> int:
	var n := 0
	var items = _z().get("items")
	for cell in (items.values() if items is Dictionary else []):
		for g in GUARDS:
			if cell is Dictionary and Num.truthy(cell.get(g)):
				n += 1
	return n


func _guard_held() -> bool:
	return _held() == "item" and _held_id() in GUARDS


func _guard_can() -> String:
	var zid := ui.zone_id()
	var its: Array = (Game.content.zone(zid).items as Array).filter(func(it): return str(it.id) in GUARDS)
	if its.is_empty():
		return UiTutorialWords.LESSON_FIELD
	if not its.any(func(it): return Game.sim.item_open(zid, it.id)):
		return _cannot("guard")
	var own: bool = its.any(func(it): return float(_z().get("stock", {}).get(it.id, 0)) > 0)
	return "" if own else _poor(Game.sim.item_cost(zid, its[0].id))


# 다른 구역(3차)

const ZONE_ITEMS := ["bankgrass", "nestbox", "channelopen"]


## 건너가 볼 구역: 열린 구역 가운데 지금 구역이 아닌 가장 나중 것. 없으면 ""
func _next_zone() -> String:
	var here := str(_base.get("zone", ui.zone_id())) if now() == "travel" else ui.zone_id()
	var ids := GameUi.open_zone_ids().filter(func(z): return str(z) != here)
	return "" if ids.is_empty() else str(ids[-1])


## 지도에서 그 구역의 카드가 있는 쪽으로 넘기는 단추
func _map_turn() -> Control:
	var ids := GameUi.map_zone_ids()
	return _in(ui.map.body, "Prev" if ids.find(_next_zone()) < ids.find(ui.map.current_zone()) else "Next")


func _map_go() -> Control:
	return _in(_in(ui.map.body, "Zone_" + _next_zone()), "Go")


## 가까이 있거나, 조금 멀어도 보는 쪽에 있어 고리가 보이는 자리
func _in_reach(p: Vector2) -> bool:
	if p == Vector2.INF:
		return false
	var v: Vector2 = p - _w().pos
	var look := Vector2(-sin(float(_w().yaw)), -cos(float(_w().yaw)))
	return v.length() <= NEAR_HIDE or (v.length() <= AHEAD and v.normalized().dot(look) > 0.85)


## 구역만의 보는 자리(미터). 이 구역에 없으면 INF
func _cam_at(nm: String) -> Vector2:
	var world = _world()
	if world == null or str(world.zone_id) != ui.zone_id():
		return Vector2.INF
	match nm:
		"tree_hide":
			return world.zone.tree_hide_m() if world.zone.has_method("tree_hide_m") else Vector2.INF
		"mud_cam":
			return world.zone.mud_cam_m() if world.zone.has_method("mud_cam_m") else Vector2.INF
	return _closest((world.hide_spots() as Array).filter(func(p): return world.hide_at(p.x, p.y) == nm), INF)


## 조사함이 있는 자리를 부르는 말(냇가에는 탐조대가 없고 물속 카메라가 그 자리를 맡음)
func _box_name() -> String:
	var world = _world()
	var nm = world.zone.get("hide_name") if world != null and world.zone != null else null
	return str(UiTutorialWords.BOX.get(str(nm) if nm != null else "hide", UiTutorialWords.BOX.hide))


## 처음에 정해 둔 상대 이웃(숨은 이웃 찾기, 때에 맞춰 찾기). 없으면 ""
func _goal() -> String:
	return str(_les().get("sp", ""))


func _rec(sp: String) -> float:
	return float(Game.state.rec.get(sp, 0)) if sp != "" else 0.0


## 흔적으로만 만날 수 있는, 아직 안 만난 이웃. 정해 둔 이웃이 있으면 그 이웃(찾은 뒤에도)
func _hidden_sp() -> String:
	if now() == "hidden" and _goal() != "" and (_hidden_at(_goal()) != Vector2.INF or _rec(_goal()) > 0.0):
		return _goal()
	var best := ""
	var d := INF
	for t in _z().get("traces", []):
		if str(t.type) != "hidden" or Num.truthy(t.get("found")) or not Num.truthy(Game.content.sp[t.sp].hidden) or _rec(str(t.sp)) > 0.0 or not _z().here.has(t.sp):
			continue
		var l: float = WalkSurvey.trace_xz(t).distance_to(_w().pos)
		if l < d:
			d = l
			best = str(t.sp)
	return best


func _hidden_at(sp: String) -> Vector2:
	return _closest((_z().get("traces", []) as Array).filter(func(t): return str(t.sp) == sp and str(t.type) == "hidden" and not Num.truthy(t.get("found"))).map(func(t): return WalkSurvey.trace_xz(t)), INF)


## 그 흔적에 손이 닿거나 살피는 중
func _hidden_near() -> bool:
	var s = _w().survey
	var i := int(s.act_i) if s.surveying() else int(s.near_i)
	var tr: Array = _z().get("traces", [])
	return i >= 0 and i < tr.size() and str(tr[i].sp) == _hidden_sp()


## 그 이웃이 오늘 다음에 나올 때까지 남은 시간(초). 지금 나와 있으면 0, 오늘은 더 안 나오면 INF
func _till(sp: String) -> float:
	if Game.sim.visible(ui.zone_id(), sp):
		return 0.0
	var best := INF
	for p in Game.content.sp[sp].dayPart:
		var d: float = Game.sim.phase_start(str(p)) - float(Game.state.clock)
		if d > 0.0:
			best = minf(best, d)
	return best


## 와 있지만 아직 나올 때가 아닌 이웃 가운데 가장 먼저 나올 이웃. 정해 둔 이웃이 있으면 그 이웃. 없으면 ""
func _late_sp() -> String:
	var here: Dictionary = _z().here
	var ok_sp := func(id: String) -> bool:
		return here.has(id) and not Num.truthy(here[id].get("away")) and not (Num.truthy(Game.content.sp[id].hidden) and _rec(id) <= 0.0) and _till(id) < INF
	if now() == "time" and _goal() != "":
		return _goal() if ok_sp.call(_goal()) else ""
	var best := ""
	var d := INF
	for id in here:
		if not Game.content.sp.has(id) or not ok_sp.call(str(id)):
			continue
		var t := _till(str(id))
		if t > 0.0 and t < d:
			d = t
			best = str(id)
	return best


## 그 이웃이 나오는 때: "밤", "해 질 녘과 밤"
func _when(sp: String) -> String:
	if sp == "":
		return ""
	var ns: Array = (Game.cfg.phases as Array).filter(func(p): return p.id in Game.content.sp[sp].dayPart).map(func(p): return str(p.name))
	if ns.size() < 2:
		return "".join(PackedStringArray(ns))
	return ", ".join(PackedStringArray(ns.slice(0, -2) + [Text.josa(ns[-2], "과/와") + " " + ns[-1]]))


func _intruder() -> bool:
	return _z().get("intruder") is Dictionary


func _fixed() -> int:
	return (Game.state.today.get("fixed", []) as Array).size()


func _item_n(zid: String, id: String) -> int:
	var items = Game.state.z.get(zid, {}).get("items")
	return (items as Dictionary).values().filter(func(c): return c is Dictionary and Num.truthy(c.get(id))).size() if items is Dictionary else 0


## 돌봄 하나를 놓을 수 있는가: 놓을 칸과 돈
func _item_can(id: String) -> String:
	var zid := ui.zone_id()
	var def = Game.content.zone(zid).item.get(id)
	if def == null:
		return ""
	var free: bool = (_z().tiles as Dictionary).keys().any(func(k): return _z().tiles[k] in def.placeOn and not Num.truthy(_z().items.get(k, {}).get(id)))
	if not free:
		return UiTutorialWords.LESSON_SPOT.format({"tile": str(Game.content.zone(zid).tile[def.placeOn[0]].name)})
	return "" if float(_z().get("stock", {}).get(id, 0)) > 0 else _poor(Game.sim.item_cost(zid, id))


# 계획

## 길잡이를 열어 볼 만한 이웃: 아직 '높음'이 아닌 이웃 가운데 고른 이웃이 먼저. 없으면 ""
func _plan_sp() -> String:
	var zid := ui.zone_id()
	var ls: Array = ui.ai._rows(zid, Game.content.zone(zid), Game.rules.counts(zid)).filter(func(r): return not (r.unk or r.usp or r.silent) and int(r.L) < 2 and UiAiPanel.plan_available(zid, str(r.id)))
	for r in ls:
		if str(r.id) == str(ui.state.sel_sp):
			return str(r.id)
	return str(ls[0].id) if not ls.is_empty() else ""


func _plan_can() -> String:
	if ui.ai == null or not ui.zone_id() == "field":
		return UiTutorialWords.LESSON_FIELD
	var sp := _plan_sp()
	if sp == "":
		return _cannot("plan")
	# 해 본 뒤 목록에서 다시 할 때는 발자국이 있어야 함(하는 중에는 막지 않음)
	return UiPlanLook.NO_STEP if done("plan") and now() != "plan" and not GuideSteps.can_open(Game.state, sp) else ""


func _plan_part(nm: String) -> Control:
	var c := _in(ui.ai.sheet, nm)
	return c if c != null and c.is_visible_in_tree() else null


# 도감

func _dex_part(nm: String) -> Control:
	if ui.dex == null or not ui.dex.visible or not is_instance_valid(ui.dex.body):
		return null
	var c := _in(ui.dex.body, nm)
	return c if c != null and c.is_visible_in_tree() else null


## 도감의 굴림 칸 밖에 있는 것은 새 걸음에 들 때 한 번 굴려 보이고, 다 보일 때만 고리를 두름
func _dex_show(c: Control, fresh: bool) -> Control:
	var sc := ui.dex.scroll
	if not is_instance_valid(sc) or not sc.is_ancestor_of(c):
		return c
	if fresh:
		_dex_roll.call_deferred(sc, c)
	var a := sc.get_global_rect()
	var r := c.get_global_rect()
	return c if r.position.y >= a.position.y - 1.0 and (r.end.y <= a.end.y + 1.0 or r.size.y > a.size.y) else null


func _dex_roll(sc: ScrollContainer, c: Control) -> void:
	await get_tree().process_frame
	await get_tree().process_frame
	if is_instance_valid(sc) and is_instance_valid(c) and sc.is_ancestor_of(c):
		sc.ensure_control_visible(c)


# 단추

func _in(root: Node, nm: String) -> Control:
	if root == null or not is_instance_valid(root):
		return null
	return root.find_child(nm, true, false) as Control


func _top(nm: String) -> Control:
	return _in(ui.top, nm)


func _tool(nm: String) -> Control:
	return _in(ui.tools, nm)


## 걷는 화면의 단추. 글쇠로 하는 배치에는 단추가 없어 글쇠 안내를 가리킴(접혀 있으면 가리키지 않음. 말에 글쇠가 있음)
func _walk_btn(nm: String) -> Control:
	var b := _in(ui.walkbar.buttons, nm) if ui.walkbar.buttons.visible else null
	return b if b != null or _touch() or ui.walkbar._keys_folded() else ui.walkbar.hint


func _fold_btn() -> Control:
	return ui.walkbar.fold_btn if Game.mode == Game.MODE_WALK else ui.tools.fold_btn


func _tag(id: String) -> Control:
	return _room().hud.tags.get(id)


func _ai_row() -> Control:
	return _in(ui.ai.sheet, "Row_" + _hint_sp())


func _photo_btn(nm: String) -> Control:
	var rig := ui.get_node_or_null("/root/Main/Photo")
	if rig == null:
		return null
	return _in(rig.get("root"), nm)
