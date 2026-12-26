class_name GameUi
extends CanvasLayer
## 화면의 뿌리(main.tscn 의 UI). 위 띠, 오늘의 소식, AI 패널, 도구 칸, 걷는 화면의 단추, 알림, 결산 창을 놓음.
## 배치(PC, 폰)가 바뀌거나 창 크기, 입력의 갈래가 바뀌면 조각을 다시 지음(relayout). 고른 것은 state 에 남아 이어짐.
## 창을 여는 것은 open_screen(id). 그림 찍기는 ui/dev/ui_shots.gd 가 부름.

## 조각들이 함께 보는 화면의 상태(다시 지어도 남음)
var state := {
	"ai_open": false,       # 폰: AI 서랍이 열렸나. PC: 접혔나의 반대
	"ai_pc_open": true,
	"news_room_open": false, # 집 안에서 소식 서랍을 펼쳤나(들어갈 때마다 접힘)
	"sel_sp": "",           # AI 패널에서 고른 이웃
	"news_open": false,     # 폰: 소식이 펼쳐졌나
	"news_pc_open": true,
	"news_idx": 0,
	"news_seen": "",        # 폰: 소식을 펼쳐 본 날과 구역("해-날-구역"). 그날 그 구역의 숫자는 그 뒤로 감춤
	"tab": "tile",          # 도구 칸의 갈래: tile, care, earn
	"basis_open": false,    # AI 패널의 근거 보기
	"ai_more": false,       # 폰 AI 패널: 펼친 이웃의 "모름" 뒤 둘째 문장부터와 절충 한 줄을 펼쳤나(이웃을 바꾸면 접힘)
}

## 다른 창(G10, G11)이 스스로 이름을 올리는 곳. id -> Callable(열기)
var screens := {}

var root: Control
var m: Dictionary = {}
var top: UiTopBar
var news: UiNewsBox
var ai: UiAiPanel
var tools: UiToolBar
var walkbar: UiWalkBar
## 흔적 조사의 수첩, 돋보기, 조사함 단추(GD-46, ui/hud/survey_hud.gd)
var survey_hud: UiSurveyHud
var toasts: UiToasts
var settlement: UiSettlement
var tutorial: UiTutorial
## 길잡이의 할 일 카드(예보의 길잡이 단추가 엶)
var guide: UiGuide
## 길잡이에 쓰는 발자국을 얻는 순간
var step_gain: UiStepGain
## 해 보기(ui/tutorial/lessons.gd). 다시 지어도 남게 root 밖에 둠
var lessons: UiLessons
var intro: UiIntro
## 오프닝(ui/opening). 다시 지어도 남게 root 밖(이 CanvasLayer 바로 아래)에 둠
var opening: UiOpening
var dex: UiDex
var settings: UiSettings
var year_end: UiYearEnd
var credits: UiCredits
var ending: UiEnding
var name_spot: UiNameSpot
## 주인공 꾸미기(GD-67). 설정 창의 단추로 엶
var look_dlg: UiLook
var map: UiMap
## 사진첩(G10의 창). 이 판이 사진첩을 둘 때만(Game.release.album)
var album: UiAlbum
## 수첩의 "해 본 것" 목록(ui/tutorial/lesson_list.gd)
var lesson_list: UiLessonList
var zone_open: UiZoneOpen
## 구역을 넘어가는 동안(땅이 다시 서는 동안) 덮는 막
var cover: Control
var _going := false
var _going_to := ""
## 창이 열려 있을 때 뒤에 띄울 창(겹쳐 띄우지 않음, 웹 판 UI.modal 의 queue)
var _queue: Array = []
var fade: ColorRect

## 시험이 개발용 띠 잠재우기를 확인할 때만 켬
static var quiet_in_tests := false

var _dirty := true
var _built_key := ""


func _ready() -> void:
	layer = 10
	add_to_group("game_ui")
	root = get_node_or_null("Root")
	if root == null:
		root = Control.new()
		root.name = "Root"
		add_child(root)
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	get_viewport().size_changed.connect(_relayout_unless_typing)
	Bus.input_kind.connect(func(_k): _relayout_unless_typing())
	Bus.settings_changed.connect(_on_settings)
	for s in [Bus.ui, Bus.land, Bus.zone, Bus.morning, Bus.actors, Bus.watched, Bus.record, Bus.objects, Bus.walk_state, Bus.sit, Bus.binoc, Bus.cam, Bus.trace]:
		s.connect(_mark_dirty_any)
	Bus.phase.connect(_on_phase)
	Bus.mode.connect(func(_m): relayout())
	# 집 안에서 V로 사진기를 들면 바로 내림(걷는 화면의 V는 방 안인지 보지 않음. G4에 알림)
	Bus.cam.connect(func(on):
		state.news_cam_open = false
		if on and in_room():
			_lower_cam_in_room.call_deferred())
	# 집 안(G13): 들어가고 나올 때 걷는 아래 줄과 안내 카드를 감추고 되돌림
	Bus.room.connect(func(on):
		state.news_room_open = false
		# 방 안에서는 사진기를 들 수 없음(벽에 걸기만). 든 채 들어가면 내림
		var w = walk_node()
		if on and w != null and bool(w.get("cam_on")):
			w.set_cam(false)
		refresh())
	Bus.toast.connect(_on_toast)
	Bus.morning.connect(_on_morning)
	Bus.night_end.connect(_on_night_end)
	Bus.spooked.connect(_on_spooked)
	Bus.trace.connect(_on_trace)
	Bus.record.connect(_on_record)
	Bus.pal_tab.connect(_on_pal_tab)
	Bus.year_end.connect(_on_year_end)
	Game.zone_completed.connect(_on_zone_completed)
	lessons = UiLessons.new()
	lessons.setup(self)
	add_child(lessons)
	relayout()
	opening = UiOpening.new()
	add_child(opening)
	opening.setup(self)
	# 앱을 켜면 처음 한 번은 오프닝, 그 뒤로는 시작 화면(웹 판 UI.intro). 시험과 도구(--script)에서는 띄우지 않음
	if Game.store != null and not Game.store.disabled:
		if UiOpening.due():
			play_opening.call_deferred(false)
		else:
			intro.show_intro()


## 오프닝을 틂. 끝나거나 건너뛰면 시작 화면(replay 면 설정에서 다시 보는 것)
func play_opening(replay: bool = false) -> void:
	if opening == null or opening.playing:
		return
	if intro != null and intro.visible:
		intro.close()
	opening.play(replay)


func _on_settings(key: String, _v: Variant) -> void:
	if key.begins_with("ui/") or key == "dev/team_key":
		relayout()


func _on_toast(msg: String, sub: String, ms: int) -> void:
	if toasts != null:
		toasts.push(msg, sub, ms)


func _on_pal_tab(t: String) -> void:
	state.tab = t
	_mark_dirty()


## 구역 완성(G1의 Game.zone_completed). 이미 본 맺음(Game.ending_shown)은 다시 띄우지 않음
func _on_zone_completed(zid: String) -> void:
	Bus.objects.emit()
	show_ending_if_due(zid)


## 완성됐고 아직 안 본 맺음이면 띄움(이어 하기에서도 부름: 맺는 창을 닫기 전에 앱이 꺼졌을 때)
func show_ending_if_due(zid: String) -> void:
	if not (zid in shown_zone_ids()) or not Game.is_zone_done(zid) or Game.ending_shown(zid):
		return
	if ending != null and ending.visible and ending.zone_id == zid:
		return
	queue_sheet(func(): ending.show_done(zid))


## 저장을 읽을 때 규칙이 연 구역(Game.opened_on_load, 들녘만 하던 1.0.0 저장에서 냇가 등)을 한 번 알림.
## 알린 뒤 비우므로 다시 이어 해도 또 뜨지 않음(규칙은 opened_ 깃발이 있으면 다시 열지 않음)
func announce_opened_on_load() -> void:
	var ids: Array = Game.opened_on_load.duplicate()
	Game.opened_on_load = []
	for nz in ids:
		if not (str(nz) in shown_zone_ids()):
			continue
		var zid := str(nz)
		var spid := _key_of(zid)
		queue_sheet(func(): zone_open.show_open(zid, spid))


## 그 구역을 연 이웃: 바로 앞 구역의 어려운 발길 가운데 깃든 첫 이웃
static func _key_of(zid: String) -> String:
	var z: Dictionary = Game.content.zone(zid)
	for o in Game.content.zones:
		if float(o.order) == float(z.order) - 1:
			for h in o.hard:
				if float(Game.state.get("rec", {}).get(h.id, 0)) >= 3:
					return str(h.id)
	return ""


func _on_year_end(sum: Dictionary) -> void:
	if year_end != null:
		year_end.show_summary.call_deferred(sum)


func _mark_dirty() -> void:
	_dirty = true


func _mark_dirty_any(_a = null, _b = null, _c = null) -> void:
	_dirty = true


## 글 칸(이름 짓기 등)에 글을 쓰는 중이면 다시 짓기를 미룸. 다시 지으면 칸이 새로 생겨 쓰던 글과 화면 자판이 사라짐.
## 아이폰의 화면 자판은 글자마다 InputEventKey를 내고(고도 GDTKeyboardInputView), 게임은 글쇠를 PC 입력으로 쳐서
## Bus.input_kind가 울림. 그때 다시 지으면 첫 글자부터 지워짐. 칸에서 손을 떼면(포커스가 나가면) 그때 다시 지음
func _relayout_unless_typing() -> void:
	var f := typing_field()
	if f == null:
		relayout()
		return
	if not f.focus_exited.is_connected(_relayout_after_typing):
		f.focus_exited.connect(_relayout_after_typing, CONNECT_ONE_SHOT)


func _relayout_after_typing() -> void:
	relayout.call_deferred()


## 지금 글을 쓰고 있는 칸(포커스가 있는 LineEdit, TextEdit). 없으면 null
func typing_field() -> Control:
	if not is_inside_tree():
		return null
	var f := get_viewport().gui_get_focus_owner()
	if f != null and (f is LineEdit or f is TextEdit) and f.is_visible_in_tree():
		return f
	return null


## 지금 배치로 조각을 모두 다시 지음
func relayout() -> void:
	if not is_inside_tree():
		return
	m = UiLayout.metrics()
	var vp := get_viewport().get_visible_rect().size
	_built_key = "%s|%s|%s|%s" % [m.kind, UiLayout.touch(), vp, Game.mode]
	root.theme = NotebookTheme.build(m)
	var keep_toasts: Array = toasts.snapshot() if toasts != null else []
	var sett_open := settlement != null and settlement.visible
	var sett_forced := settlement != null and settlement.forced
	var keep := {
		"intro": intro != null and intro.visible, "intro_step": intro.step if intro != null else "title", "intro_typed": intro.typed.duplicate() if intro != null else {},
		"dex": dex != null and dex.visible, "dex_sel": dex.sel if dex != null else "", "dex_zone": dex.dex_zone if dex != null else "",
		"settings": settings != null and settings.visible,
		"map": map != null and map.visible,
		"lesson_list": lesson_list != null and lesson_list.visible, "lesson_sel": lesson_list.sel if lesson_list != null else "",
		"album": album != null and album.visible, "album_zone": album.album_zone if album != null else "",
		"year_end": year_end != null and year_end.visible, "summary": year_end.summary if year_end != null else {},
	}
	# 창 이름을 먼저 올려 위 띠에 단추가 생기게 함(첫 판: 도감, 설정. 지도와 사진첩은 다음 판)
	screens["dex"] = func(): open_dex()
	screens["settings"] = func(): settings.open()
	screens["year_end"] = func(): year_end.show_summary(Game.sim.year_summary())
	screens["intro"] = func(): intro.show_intro()
	screens["credits"] = func(): credits.open()
	screens["lesson_list"] = func(): open_lessons()
	# 지도는 이 판이 지도를 둘 때만(Game.has_map). 단추는 열린 구역이 둘 이상일 때 보임(map_available)
	if Game.has_map() or Game.team_key():
		screens["map"] = func(): open_map()
	else:
		screens.erase("map")
	if album_available():
		screens["album"] = func(): open_album()
	else:
		screens.erase("album")
	var kept: Array[UiSheet] = []
	for c in root.get_children():
		if c is UiSheet and c.is_in_group(UiSheet.KEEP):
			kept.append(c)
			continue
		root.remove_child(c)
		c.queue_free()
	var mg := UiLayout.margins(get_viewport())

	top = UiTopBar.new()
	root.add_child(top)
	top.setup(self, m, mg)

	news = UiNewsBox.new()
	root.add_child(news)
	news.setup(self, m, mg)

	ai = UiAiPanel.new()
	root.add_child(ai)
	ai.setup(self, m, mg)

	tools = UiToolBar.new()
	root.add_child(tools)
	tools.setup(self, m, mg)

	walkbar = UiWalkBar.new()
	root.add_child(walkbar)
	walkbar.setup(self, m, mg)
	survey_hud = UiSurveyHud.new()
	root.add_child(survey_hud)
	survey_hud.setup(self, m, mg)

	tutorial = UiTutorial.new()
	root.add_child(tutorial)
	tutorial.setup(self, m, mg)

	guide = UiGuide.new()
	root.add_child(guide)
	guide.setup(self, m, mg)

	toasts = UiToasts.new()
	root.add_child(toasts)
	toasts.setup(self, m, mg)
	toasts.restore(keep_toasts)

	settlement = UiSettlement.new()
	root.add_child(settlement)
	settlement.setup(self, m, mg)

	dex = UiDex.new()
	dex.name = "Dex"
	root.add_child(dex)
	dex.setup(self, m, mg)
	settings = UiSettings.new()
	settings.name = "Settings"
	root.add_child(settings)
	settings.setup(self, m, mg)
	year_end = UiYearEnd.new()
	year_end.name = "YearEnd"
	root.add_child(year_end)
	year_end.setup(self, m, mg)
	credits = UiCredits.new()
	credits.name = "Credits"
	root.add_child(credits)
	credits.setup(self, m, mg)
	ending = UiEnding.new()
	ending.name = "Ending"
	root.add_child(ending)
	ending.setup(self, m, mg)
	name_spot = UiNameSpot.new()
	name_spot.name = "NameSpot"
	root.add_child(name_spot)
	name_spot.setup(self, m, mg)
	look_dlg = UiLook.new()
	look_dlg.name = "Look"
	root.add_child(look_dlg)
	look_dlg.setup(self, m, mg)
	map = UiMap.new()
	map.name = "Map"
	root.add_child(map)
	map.setup(self, m, mg)
	zone_open = UiZoneOpen.new()
	zone_open.name = "ZoneOpen"
	root.add_child(zone_open)
	zone_open.setup(self, m, mg)
	album = UiAlbum.new()
	album.name = "Album"
	root.add_child(album)
	album.setup(self, m, mg)
	lesson_list = UiLessonList.new()
	lesson_list.name = "LessonList"
	root.add_child(lesson_list)
	lesson_list.setup(self, m, mg)
	intro = UiIntro.new()
	intro.name = "Intro"
	root.add_child(intro)
	intro.setup(self, m, mg)
	for sh in [dex, settings, year_end, credits, ending, name_spot, look_dlg, map, album, zone_open, lesson_list, intro]:
		(sh as UiSheet).closed.connect(_next_queued)

	step_gain = UiStepGain.new()
	root.add_child(step_gain)
	step_gain.setup(self, m, mg)

	fade = ColorRect.new()
	fade.name = "Fade"
	fade.color = Color(0.09, 0.08, 0.07, 0.0)
	fade.set_anchors_preset(Control.PRESET_FULL_RECT)
	fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(fade)
	cover = _make_cover()
	root.add_child(cover)
	for sh in kept:
		root.move_child(sh, -1)
		sh.refit(m, mg)

	_quiet_dev_bars()
	_dirty = false
	refresh()
	if sett_open:
		open_settlement(sett_forced)
	if keep.dex:
		dex.open_dex(keep.dex_sel)
		if keep.dex_zone != "" and keep.dex_zone != dex.dex_zone:
			dex.dex_zone = keep.dex_zone
			dex.rebuild()
	if keep.settings:
		settings.open()
	if keep.map:
		open_map()
	if keep.lesson_list:
		lesson_list.sel = keep.lesson_sel
		lesson_list.open()
	if keep.album and album_available():
		open_album()
		if keep.album_zone != "":
			album.album_zone = keep.album_zone
			album.rebuild()
	if keep.year_end:
		year_end.show_summary(keep.summary)
	if keep.intro:
		intro.step = keep.intro_step
		intro.typed.merge(keep.intro_typed, true)
		intro.open()


func _process(_dt: float) -> void:
	if top != null:
		top.tick()
	if _dirty:
		_dirty = false
		refresh()


## 보이는 조각의 글을 다시 채움(알림이 오면 다음 장면에 한 번)
func refresh() -> void:
	if not _started():
		for n in [top, news, ai, tools, walkbar, guide]:
			if n != null:
				n.visible = false
		return
	var walk := Game.mode == Game.MODE_WALK
	top.visible = true
	top.refresh()
	# 첫 아침 동안은 소식(손님, 불청객의 종이도 여기에 듦)을 숨김. 그 자리에 안내 종이가 뜸(GD-46)
	news.visible = not (tutorial != null and tutorial.active())
	if news.visible:
		news.refresh()
	ai.visible = not walk
	if ai.visible:
		ai.refresh()
	elif guide != null:
		guide.refresh()
	tools.visible = not walk
	if tools.visible:
		tools.refresh()
	# 집 안에서는 걷는 아래 줄(글쇠 안내, 손가락 단추)을 감춤. 방의 나가기, 꼬리표 단추가 대신함(room_hud.gd)
	walkbar.visible = walk and not in_room()
	if walkbar.visible:
		walkbar.refresh()
	if tutorial != null and in_room():
		tutorial.hide_in_room()


## 아래 띠(가꾸기 도구 칸, 걷기 단추와 글쇠 안내)를 접었는가. 설정(hud/bars_folded)에 남아 다음에 켜도 그대로
func bars_folded() -> bool:
	if test_bars_folded >= 0:
		return test_bars_folded == 1
	return Game.settings != null and bool(Game.settings.get_value("hud/bars_folded"))


## 그림 찍기(ui_shots.gd)가 사람의 설정 파일을 건드리지 않고 접힘을 정할 때. -1이면 설정을 따름
static var test_bars_folded := -1


## 띠를 접거나 폄. 든 도구와 걷는 손가락 조작(막대, 누른 곳으로 걷기)은 그대로
func set_bars_folded(v: bool) -> void:
	if bars_folded() == v:
		return
	if test_bars_folded >= 0:
		test_bars_folded = 1 if v else 0
	elif Game.settings != null:
		Game.settings.set_value("hud/bars_folded", v)
	else:
		return
	refresh()
	if tutorial != null and tutorial.visible:
		tutorial.place_again()


## 집 안(G13의 Room)에 들어가 있는가. Room은 그룹 room_root에 들고 on을 가짐
func in_room() -> bool:
	if not is_inside_tree():
		return false
	var r := get_tree().get_first_node_in_group("room_root")
	return r != null and bool(r.get("on"))


## 집 안에서 잠들면 잠드는 장면(G13의 Room.sleep_scene, 3.2초)을 먼저 보이고 아침으로. 방 밖이면 바로
func _room_node() -> Node:
	if not is_inside_tree():
		return null
	return get_tree().get_first_node_in_group("room_root")


func _lower_cam_in_room() -> void:
	var w = walk_node()
	if w != null and bool(w.get("cam_on")) and in_room():
		w.set_cam(false)


## 사진첩을 두는 판인가(data/release.json 의 album, 모두 열림 판은 참)
func album_available() -> bool:
	return Game.release != null and bool(Game.release.album)


## 사진첩 창을 엶(위 띠 단추, P, screens["album"])
func open_album() -> void:
	if album == null or not album_available():
		return
	album.big = {}
	# 열 때는 지금 구역(도감의 open_dex 와 같음). 앞서 고른 구역 갈래에 머물면 방금 찍은 사진이 안 보였음(3차 회의 나영)
	album.album_zone = ""
	album.open()


## 수첩의 "해 본 것" 목록을 엶(걷는 화면의 수첩, 설정의 안내 줄)
func open_lessons() -> void:
	if lesson_list != null and _started() and not modal_open():
		lesson_list.sel = ""
		lesson_list.open()


func _started() -> bool:
	return Game.sim != null and Num.truthy(Game.state.get("started")) and Game.state.get("today") != null


## 화면에 보이는 구역 id. 이 판에 든 구역은 G1의 Game.visible_zones() 한 곳에서만 읽음(첫 판은 들녘)
static func shown_zone_ids() -> Array:
	return Game.visible_zones().map(func(z): return z.id)


## 이 판에 든 구역 가운데 열린 것(지도, 도감의 구역 갈래, 결산의 다른 구역). 안 열린 구역은 어디에도 그리지 않음
static func open_zone_ids() -> Array:
	var zs: Dictionary = Game.state.get("z", {})
	return shown_zone_ids().filter(func(id): return zs.has(id) and Num.truthy(zs[id].get("open")))


## 지금 구역에서 화면에 보이는 이웃(Game.visible_species() 가운데 그 구역 것)
static func shown_species(zone_id: String) -> Array:
	return Game.visible_species().filter(func(sp): return sp.zone == zone_id)


func is_phone() -> bool:
	return m.get("kind", "pc") == UiLayout.PHONE


func zone_id() -> String:
	return str(Game.state.get("zone", "field"))


## 가꾸는 화면(G3)
func tend_node() -> Node:
	return get_node_or_null("/root/Main/Modes/Tend")


## 걷는 화면(G4)
func walk_node() -> Node:
	return get_tree().get_first_node_in_group("walk_mode")


## 웹 판 visuals.js 의 칸 견본 빛깔(sw). 가꾸는 화면(G3)의 표에 없는 칸(들녘 밖)에만 씀
const WEB_SWATCH := {
	"riffle": "a9c7c9", "pool": "4f8496", "bankwood": "6f9a5c", "farm": "c9b56a", "village": "c2b6a2", "weir": "9a9a96",
	"broadleaf": "5f9a4e", "conifer": "3f6f4c", "valley": "7fb0b8", "rock": "9d978c", "clearing": "bfa56f",
	"mud": "8a7b6c", "mixed": "b9a888", "sand": "e2cf9f", "channel": "6f9fb0", "dune": "ead9a8", "farmflat": "8fa3a8",
	"riparian": "6f9a5c", "farmland": "c9b56a", "bank": "cdc6a0", "meadow": "a9c26a", "creek": "6f9fb0", "saltpan": "dcdedb",
}


## 칸의 견본 빛깔(가꾸는 화면이 그리는 빛깔과 같게). 그 표에 없는 칸은 웹 판의 빛깔
func swatch(id: String) -> Color:
	var t = tend_node()
	var known = t.get_script().get_script_constant_map().get("SWATCH") if t != null and t.get_script() != null else null
	if t != null and t.has_method("swatch") and (not (known is Dictionary) or (known as Dictionary).has(id)):
		return t.swatch(id)
	if WEB_SWATCH.has(id):
		return Color(WEB_SWATCH[id])
	if t != null and t.has_method("swatch"):
		return t.swatch(id)
	return NotebookTheme.C.line


# ---------------------------------------------------------------- 창

## 결산 창을 엶(잠자리 단추, Z, 밤이 깊음)
func open_settlement(forced: bool = false) -> void:
	if settlement == null or not _started():
		return
	if not forced and not Game.sim.can_sleep():
		return
	settlement.open(forced)


func modal_open() -> bool:
	for n in get_tree().get_nodes_in_group("ui_modal"):
		if n is CanvasItem and (n as CanvasItem).is_visible_in_tree():
			return true
	return false


## 잠들고 다음 아침으로(웹 판 UI.fadeTo + SIM.nextMorning)
func sleep_to_morning() -> void:
	Game.sim.paused = true
	var r := _room_node()
	if r != null and in_room() and r.has_method("sleep_scene"):
		if bool(r.call("sleep_scene", _fade_to_morning)):
			return
	_fade_to_morning()


func _fade_to_morning() -> void:
	if not is_inside_tree():
		return
	Game.sim.paused = true
	var tw := create_tween()
	tw.tween_property(fade, "color:a", 1.0, 0.35)
	tw.tween_callback(func():
		var r: String = str(Game.sim.next_morning())
		if r == "yearEnd":
			if year_end != null:
				pass   # Bus.year_end 가 한 해의 끝 창을 엶
			else:
				# 한 해의 끝 창(G11)이 서기 전까지는 바로 새 해로
				var crop = Game.sim.new_year()
				Bus.toast.emit("새 해가 왔어요", "수확으로 돈 +" + Num.js_str(crop) + ". 작은 벌이도 새로 할 수 있어요.", 7000)
		Game.sim.paused = modal_open()
		_mark_dirty())
	tw.tween_property(fade, "color:a", 0.0, 0.35)


## 창 하나를 엶. 그림 찍기는 ui/dev/ui_shots.gd 가 이것을 부름.
## 찍기 도구의 UI.show_screen 자리는 G8의 시험(test_tools_scene.gd)이 "없음"을 기대해서 아직 이 이름으로 둠(보고에 적음)
func open_screen(screen_id: String) -> void:
	match screen_id:
		"", "none":
			pass
		"settlement":
			open_settlement(true)
		"ai_open":
			state.ai_open = true
			state.ai_pc_open = true
			relayout()
		"news_open":
			state.news_open = true
			relayout()
		_:
			if screens.has(screen_id):
				(screens[screen_id] as Callable).call()


## 다른 창(G11의 도감, 설정 등)이 이름을 올림. 올라오면 위 띠에 그 단추가 보임
func register_screen(screen_id: String, open_fn: Callable) -> void:
	screens[screen_id] = open_fn
	relayout()


func _unhandled_input(e: InputEvent) -> void:
	if not _started():
		return
	# exact_match: Ctrl+Z(되돌리기)가 Z(잠자리)로 잡히지 않게
	if e.is_action_pressed("sleep", false, true) and Game.sim.can_sleep() and not modal_open():
		open_settlement(false)
		get_viewport().set_input_as_handled()
	elif e.is_action_pressed("open_dex", false, true) and not modal_open():
		open_dex()
		get_viewport().set_input_as_handled()
	elif e.is_action_pressed("open_map", false, true) and not modal_open() and map_available():
		open_map()
		get_viewport().set_input_as_handled()
	elif e.is_action_pressed("open_album", false, true) and not modal_open() and album_available():
		open_album()
		get_viewport().set_input_as_handled()
	elif e.is_action_pressed("back", false, true) and settlement != null and settlement.visible and not settlement.forced:
		settlement.close()
		get_viewport().set_input_as_handled()


# ---------------------------------------------------------------- 알림(웹 판 ui.js 의 GD.on 들)

func _on_phase(ph: String) -> void:
	match ph:
		"dusk": Bus.toast.emit("해 질 녘이에요", "이제 잘 수 있어요.", 0)
		"night": Bus.toast.emit("밤이 됐어요", "", 0)
		"day": Bus.toast.emit("날이 밝았어요", "", 0)
	_mark_dirty()


var _last_came := {}


## 아침 띠의 머리글. came: 오늘 그 구역에 온 이웃(오늘의 소식 칸과 같은 자료). prev: 어제 띠를 띄울 때의 came(없으면 null)
func morning_head(came: Array, prev = null) -> String:
	var fresh: Array = came.filter(func(id): return not (id in prev)) if prev != null else came
	if fresh.size() > 0:
		return Text.josa(name_list(fresh, 3), "이/가") + " 새로 왔어요"
	if came.size() > 0:
		return "어제 온 이웃이 그대로 있어요"
	return "아무도 오지 않았어요"


func _on_morning() -> void:
	if tutorial != null and tutorial.quiet_morning():
		_mark_dirty()
		return
	var s: Dictionary = Game.state
	var T: Dictionary = s.today
	var zid := zone_id()
	var came: Array = T.get("came", {}).get(zid, [])
	var head := morning_head(came, _last_came.get(zid))
	_last_came[zid] = came.duplicate()
	state.news_idx = 0
	var lines := PackedStringArray()
	for id in T.get("back", []):
		var nm = s.get("names", {}).get(id)
		if nm != null and nm.zone == zid:
			var nn: String = nm.name
			lines.append(Text.josa(Game.content.sp[id].name, "이/가") + " '" + nn + "'" + Text.josa(nn, "으로/로").substr(nn.length()) + " 돌아왔어요")
	if toasts:
		toasts.push(Num.js_str(s.day) + "일째 아침 · " + head, "\n".join(lines), 15000, "morning")
	_mark_dirty()


func _on_night_end() -> void:
	Bus.toast.emit("밤이 깊었어요", "오늘을 마무리해요.", 0)
	open_settlement(true)


func _on_spooked(sp: String) -> void:
	Bus.toast.emit("너무 가까이 갔어요", Text.josa(Game.content.sp[sp].name, "이/가") + " 놀라 물러났어요. 오늘은 편안함이 깎여요. 천천히 다가가세요.", 0)


## 흔적을 살핌: 글 알림 대신 기록 카드 한 장(GD-46, ui/hud/trace_card.gd). 카드는 수첩 기호로 날아감
func _on_trace(o: Dictionary) -> void:
	UiTraceCard.pop(self, o)


## 도감을 엶(위 띠의 단추, 글쇠). 새로 적은 이웃이 있거나 고른 이웃이 없으면 지금 구역에서 마지막에 적은 이웃을 골라 엶
func open_dex() -> void:
	var last := _last_recorded(zone_id())
	var fresh: bool = last != "" and str(state.get("dex_fresh", "")) == last
	state.erase("dex_fresh")
	# 다른 구역에서 고른 이웃은 고르지 않은 것으로 침
	var none: bool = dex.sel == "" or str(Game.content.sp[dex.sel].zone) != zone_id()
	dex.open_dex(last if fresh or none else "")


## 그 구역에서 마지막에 도감에 적은 이웃(이번에 켠 뒤 적은 것, 없으면 저장의 가장 늦은 날). 없으면 ""
func _last_recorded(zid: String) -> String:
	var now := str(state.get("dex_last", ""))
	if now != "" and Num.truthy(Game.state.rec.get(now)) and str(Game.content.sp[now].zone) == zid:
		return now
	var best := ""
	var when := -1.0
	for sp: Dictionary in Game.content.zone(zid).species:
		for info in Game.state.get("recInfo", {}).get(sp.id, []):
			if info is Dictionary:
				var d := float(info.get("year", 0)) * 1000.0 + float(info.get("day", 0))
				if d > when:
					when = d
					best = str(sp.id)
	return best


func _on_record(o: Dictionary) -> void:
	state.dex_last = str(o.sp)
	state.dex_fresh = str(o.sp)
	var sp: Dictionary = Game.content.sp[o.sp]
	var k := int(o.k)
	var scenes: Array = [sp.stages.visit, sp.stages.stay, sp.stages.settle]
	var scene: String = str(scenes[k - 1]) if k >= 1 and k <= 3 else ""
	var sub := (scene.trim_suffix(".") + ". " if scene != "" else "") + "돈 +" + Num.js_str(o.gain) + "."
	if "care" in o.get("events", []):
		sub += " 푯말과 가림막을 살 수 있게 됐어요."
	if k == 1:
		sub += " " + str(Game.content.words.TIER_LINE[sp.tier]) + "."
	if toasts:
		toasts.push(sp.name + "의 " + str(Game.content.words.STG[k]) + "을 도감에 적었어요", sub, 8000, "rec", k)
	# 깃든 자리에 이름 짓기, 다음 구역이 열림(이 판에 든 구역이고 자료가 있을 때만. 첫 판은 규칙이 열지 않음)
	if o.get("name") is Dictionary:
		queue_sheet(func(): name_spot.ask(o))
	for ev in o.get("events", []):
		if ev is Dictionary and ev.has("open") and Num.truthy(ev.get("ready")) and str(ev.open) in shown_zone_ids():
			var nz := str(ev.open)
			var spid := str(o.sp)
			queue_sheet(func(): zone_open.show_open(nz, spid))
	# 구역 완성의 맺음은 Game.zone_completed 로 옴(_on_zone_completed)


## 창을 띄움. 다른 창이 열려 있으면 그 창이 닫힌 뒤에
func queue_sheet(fn: Callable) -> void:
	if modal_open():
		_queue.append(fn)
	else:
		fn.call()


func _next_queued() -> void:
	if _queue.is_empty() or modal_open():
		return
	var fn: Callable = _queue.pop_front()
	fn.call_deferred()


func name_list(ids: Array, mx: int) -> String:
	var nm: Array = ids.map(func(id): return Game.content.sp[id].name)
	if nm.size() > mx:
		return ", ".join(PackedStringArray(nm.slice(0, mx))) + " 외 " + str(nm.size() - mx) + "종"
	return ", ".join(PackedStringArray(nm))


# ---------------------------------------------------------------- 개발용 띠 잠재우기(임시)

## 걷는 화면(G4)의 개발용 단추가 이 화면과 겹치지 않게 숨김. 가꾸는 화면(G3)의 개발용 띠는 처음부터 꺼져 있어 빠짐.
## G4가 끄는 스위치를 두면 이 함수를 지움(보고에 적음). 파일은 건드리지 않고 장면 안의 노드만 숨김
## 시험 달리개(tests/run.gd) 아래에서는 하지 않음: 그 세션들의 시험이 자기 개발용 단추를 누르며 확인하기 때문
func _quiet_dev_bars() -> void:
	var ml := Engine.get_main_loop()
	if ml != null and ml.get_script() != null and str(ml.get_script().resource_path) == "res://tests/run.gd" and not quiet_in_tests:
		return
	var w = walk_node()
	if w != null:
		var hud = w.get("hud")
		if hud != null:
			for key in ["buttons", "hint", "dev_box"]:
				var c = hud.get(key)
				if c is Control and c.get_parent() != null and c.get_parent().name != "G7Hidden":
					var hold: Control = c.get_parent().get_node_or_null("G7Hidden")
					if hold == null:
						hold = Control.new()
						hold.name = "G7Hidden"
						hold.visible = false
						hold.mouse_filter = Control.MOUSE_FILTER_IGNORE
						c.get_parent().add_child(hold)
					c.reparent(hold, false)
		var sw = w.get("switch")
		if sw != null and sw.get("button") is Button:
			(sw.button as Button).visible = false


# ---------------------------------------------------------------- 지도와 구역 넘어가기

## 지도 단추와 T 키가 듣는가: 이 판이 지도를 두고(Game.has_map), 이 판의 구역이 둘 이상이고, 첫 아침이 끝났을 때
func map_available() -> bool:
	if not _started():
		return false
	# 팀 열쇠를 켜면 지도 단추가 늘 보임(이 판의 구역 모두로 갈 수 있음)
	if Game.team_key():
		return true
	if not Game.has_map():
		return false
	if tutorial != null and tutorial.active():
		return false
	# 안 열린 구역도 잠긴 카드로 보이므로(무엇을 하면 열리는지), 이 판에 구역이 둘 이상이면 들녘만 열렸어도 지도가 열림(GD-46, 3차 회의)
	return shown_zone_ids().size() > 1


func open_map() -> void:
	if map != null and not modal_open():
		map.open_map()


## 지도에 그릴 구역: 이 판의 구역 모두(안 열린 구역은 잠긴 카드). 팀 열쇠를 켜면 안 열린 구역에도 가기 단추(가면서 엶)
static func map_zone_ids() -> Array:
	return shown_zone_ids()


## 팀 열쇠로 구역에 감. 안 열렸으면 규칙의 다음 구역 열기와 같게 엶(구역이 열렸다는 창은 띄우지 않음)
func team_go(zid: String) -> void:
	if not Game.team_key():
		return
	Game.sim.team_open(zid)
	Game.mark_team_key()
	go_zone(zid)


## 다른 구역으로 넘어감(웹 판 GD.goZone): 어둡게 덮고, 구역을 바꾸고, 땅을 다시 지은 뒤 걷어 냄
func go_zone(zid: String) -> void:
	if _going or zid == zone_id() or not (zid in open_zone_ids()):
		return
	_going = true
	_going_to = zid
	Game.sim.paused = true
	var z: Dictionary = Game.content.zone(zid)
	_fill_cover(cover)
	cover.visible = true
	cover.modulate.a = 0.0
	var tw := create_tween()
	tw.tween_property(cover, "modulate:a", 1.0, 0.35)
	await tw.finished
	await get_tree().process_frame
	if Game.mode != Game.MODE_TEND:
		Game.set_mode(Game.MODE_TEND)
	Game.sim.set_zone(zid)
	# 땅을 다시 지음. 구역이 바뀌면 G2의 World가 스스로 짓게 되면(Bus.zone) 여기는 건너뜀
	var w = get_node_or_null("/root/Main/World")
	if w != null and w.has_method("build") and str(w.get("zone_id")) != zid:
		w.build(zid)
	await get_tree().process_frame
	# 앞 구역의 아침 띠는 걷음(옮긴 구역의 오늘의 소식과 다른 말을 하지 않게)
	if toasts != null:
		toasts.drop_kind("morning")
	Bus.toast.emit(str(z.name) + "에 왔어요", "", 0)
	_mark_dirty()
	var tw2 := create_tween()
	tw2.tween_property(cover, "modulate:a", 0.0, 0.35)
	await tw2.finished
	cover.visible = false
	Game.sim.paused = modal_open()
	_going = false
	_going_to = ""


func going() -> bool:
	return _going


## 넘어가는 동안의 막: 어두운 바탕 가운데 구역 기호와 이름
func _make_cover() -> Control:
	var c := Control.new()
	c.name = "ZoneCover"
	c.set_anchors_preset(Control.PRESET_FULL_RECT)
	c.mouse_filter = Control.MOUSE_FILTER_STOP
	c.visible = _going
	var bg := ColorRect.new()
	bg.color = Color(0.09, 0.08, 0.07, 1.0)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.add_child(bg)
	var box := UiKit.vbox(m.gap)
	box.name = "Box"
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.set_anchors_preset(Control.PRESET_FULL_RECT)
	c.add_child(box)
	var ic := UiKit.icon("hex", float(m.btn) * 1.2, NotebookTheme.C.paper)
	ic.name = "Icon"
	ic.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	box.add_child(ic)
	var nm := UiKit.label("", "Title", NotebookTheme.C.paper)
	nm.name = "Name"
	nm.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(nm)
	_fill_cover(c)
	return c


func _fill_cover(c: Control) -> void:
	if _going_to == "":
		return
	var ic := c.get_node("Box/Icon") as TextureRect
	ic.texture = UiKit.tex(UiKit.ZONE_ICON.get(_going_to, "hex"))
	ic.self_modulate = NotebookTheme.zone_color(_going_to).lightened(0.3)
	(c.get_node("Box/Name") as Label).text = str(Game.content.zone(_going_to).name)
