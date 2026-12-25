class_name UiLessons
extends Node
## 해 보기(GD-46, 튜토리얼 넓히기 1차): 첫 아침이 끝난 뒤, 어떤 기능을 처음 마주칠 때 그 자리에서 한 번 해 보는 짧은 안내.
## 해 보기 하나는 표(rows)의 한 줄임. 말과 기호는 words.gd 의 LESSONS 에 같은 열쇠로 둠. 더하는 법은 README.md "해 보기 더하기".
##   key   열쇠(저장, 말, 시험이 함께 씀)
##   where 하는 화면: "walk"(걷는 화면), "tend"(가꾸는 화면), "home"(걷는 화면과 집 안), "any"(집 밖 어디나)
##   due   저절로 뜨는 때. 참이면 처음 마주친 것
##   can   지금 할 수 없는 까닭 한 줄. 할 수 있으면 ""
##   did   저장에 남은 것으로 이미 해 봤음을 앎(옛 저장, 스스로 해 본 사람)
##   steps 걸음들. 걸음 하나는 {line, ok, ...}: ok 가 참이면 그 걸음은 된 것
##         line(말의 열쇠나 열쇠를 돌려주는 것), at(고리를 두를 단추), mark(땅 위 고리의 자리, 미터), btn(읽고 누르는 단추의 말. ok 대신)
##         latch(한 번 되면 되돌아가지 않음. 없으면 그 상태일 때만 된 것: 사진기를 내리면 다시 "사진기를 들어요"), bar(아래 띠를 한 번 폄), when(거짓이면 없는 걸음)
## 이 노드는 GameUi 바로 아래에 살아서 화면 틀을 다시 지어도(relayout) 남음. 종이와 고리는 UiTutorial 의 것을 빌려 씀(say_lesson).
## 막는 것은 없음: 다른 단추, 걷기, 가꾸기는 그대로 됨. 한 번에 하나만 뜸.
## 저장은 Game.state.les = {done:{열쇠:1}, later:{열쇠:1}, ch:{장:1}, now, k, man}. 처음 쓸 때만 생김(Store.fresh 는 그대로)

const FIRST_GAP := 6.0    # 첫 아침을 마치거나 이어서 한 뒤 첫 해 보기까지
const GAP := 20.0         # 하나가 끝나거나 미룬 뒤 다음까지
const DROP := 10.0        # 저절로 뜬 것을 더 할 수 없게 된 채 이만큼 지나면 거둠(안 뜬 것으로)
const NOTE_T := 3.0       # 끝났다는 한 줄
const POLL := 0.5
const NEAR_PHOTO := 12.0
const NEAR_TRASH := 7.0
const NEAR_HIDE := 9.0
const WATCH_T := 1.0
const SIT_T := 4.0

## 시험과 그림 찍기에서는 저절로 뜨지 않음(저장을 끈 판). 해 보기의 시험만 켬
static var on_in_tests := false

var ui: GameUi
var gap := FIRST_GAP
var note_t := 0.0
## 이 해 보기를 하는 동안 일어난 일(걸음의 ok 가 읽음)
var ev := {}
var step_t := 0.0
var _base := {}
var _state_ref: Variant = null
var _poll := 0.0
var _drop_t := 0.0
var _shown := ""
var _rows: Array = []
var _az := INF
var _own := {"look": 0.0, "sit": 0.0, "tab": ""}
## 귀띔 단추로 든 도구와 귀띔이 없던 이웃
var _hint_tool := {}
var _hint_no := {}


func setup(u: GameUi) -> void:
	ui = u
	name = "Lessons"
	_rows = rows()
	Bus.photo.connect(func(info: Dictionary):
		if not info.has("none") and not info.has("ruined"):
			ev.photo = 1)
	Bus.pal_tab.connect(func(t: String): _own.tab = t)


# ---------------------------------------------------------------- 표

## 위에 있을수록 먼저 뜸: 자리에 묶인 것(폐비닐, 탐조대, 집)이 먼저, 아무 때나 되는 것(소식, 지도)이 나중
func rows() -> Array:
	return [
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
				{"line": "rest", "at": func(): return _room().hud.stand_btn, "latch": true, "ok": func(): return str(_room().resting) == "" and step_t > 0.6},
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
	if now() == key:
		return true
	return now() == "" and gap <= 1.0 and not tried(key) and not later(key) and (row(key).can as Callable).call() == ""


## 시작함. manual 이면 목록에서 누른 것
func begin(key: String, manual: bool = false) -> void:
	if row(key).is_empty():
		return
	var l := _les_w()
	l.now = key
	l.k = 0
	l.man = 1 if manual else 0
	note_t = 0.0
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
	_base = {"trash": _tally("trash"), "items": _tally("items"), "decor": _decor_count(), "wrote": 1 if Journal.written_today(Game.state) else 0}


func _clear_now() -> void:
	var l := _les_w()
	for k in ["now", "k", "man"]:
		l.erase(k)
	_shown = ""


func complete() -> void:
	_mark_done(now())
	_clear_now()
	note_t = NOTE_T
	gap = GAP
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
	return str((row(key).can as Callable).call())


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
		_own.tab = ""
		_fresh_run()
	_watch(dt)
	if now() != "":
		_run(dt)
		return true
	if note_t > 0.0:
		note_t -= dt
		ui.tutorial.aim(null)
		if note_t <= 0.0:
			ui.tutorial.say("")
		return true
	if not enabled() or ui.modal_open() or (ui.opening != null and ui.opening.playing) or ui.going():
		return false
	gap = maxf(0.0, gap - dt)
	_poll += dt
	if _poll < POLL:
		return false
	_poll = 0.0
	_note_did()
	if gap > 0.0 or ui.tutorial.visible:
		return false
	for r in _rows:
		if done(r.key) or later(r.key) or not _place_ok(r) or (r.where != "tend" and bool(_w().sit)):
			continue
		if bool((r.due as Callable).call()) and (r.can as Callable).call() == "":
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


## 사진을 벽에 걺(room.gd 의 hung)
func on_hung() -> void:
	ev.hung = 1


func _place_ok(r: Dictionary) -> bool:
	var walk := Game.mode == Game.MODE_WALK
	match str(r.where):
		"walk":
			return walk and not ui.in_room()
		"tend":
			return not walk
		"home":
			return walk
	return not ui.in_room()


## 다른 화면에 있을 때 먼저 할 일: [말의 열쇠, 단추]. 맞는 화면이면 빈 배열
func _go_first(r: Dictionary) -> Array:
	if _place_ok(r):
		return []
	if ui.in_room():
		return ["leave", _room().hud.leave_btn]
	return ["tend" if str(r.where) == "tend" else "walk", ui.top.mode_btn]


func _steps(r: Dictionary) -> Array:
	return (r.steps as Array).filter(func(s): return not s.has("when") or bool((s.when as Callable).call()))


func _run(dt: float) -> void:
	var r := row(now())
	var l := _les_w()
	if r.is_empty():
		_clear_now()
		return
	var tut := ui.tutorial
	if ui.modal_open() or ui.going():
		tut.aim(null)
		tut.show_mark_at(Vector2.INF)
		return
	step_t += dt
	var man := Num.truthy(l.get("man"))
	var first := _go_first(r)
	var why: String = (r.can as Callable).call() if first.is_empty() else ""
	# 이미 끝낸 일 때문에 할 수 없게 된 것(마지막 폐비닐을 주움)은 걸음이 먼저 앎
	if first.is_empty():
		_advance(r, l)
		if now() == "":
			return
	var steps := _steps(r)
	if (not man and not first.is_empty()) or (why != "" and int(l.get("k", 0)) == 0):
		_drop_t += dt
		if _drop_t > float(r.get("drop", DROP)):
			drop(why if man else "")
			return
		if not first.is_empty():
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
	var sp := _hint_sp() if now() == "hint" else ""
	return {
		"sp_eul": Text.josa(str(Game.content.sp[sp].name), "을/를") if sp != "" else "",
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


func _open_items() -> Array:
	return (Game.content.zone(ui.zone_id()).items as Array).filter(func(it): return Game.sim.item_open(ui.zone_id(), it.id))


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
