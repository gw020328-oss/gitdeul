extends LessonCase
## 1차와 2차의 해 보기 스물이 다른 세 구역에서도 되는지(GD-46, 3차). 구역마다 목록에서 하나씩 시작해 끝까지 하고,
## 그 구역에서 못 하는 것은 까닭 한 줄이 나오고 시작해도 멈추지 않고 거둬지는지 봄. 저절로 뜨는 때는 저마다의 시험이 봄(여기서는 자리에 묶인 것만)

## 구역마다 못 하는 것: 집은 들녘에만, 예보의 귀띔과 계획과 푯말도 들녘에만, 폐비닐도 들녘에만. 냇가에는 탐조대가 없음(물속 카메라가 그 자리)
const FIELD_ONLY := ["wall", "home", "guard", "hint", "plan", "trash"]
const OLD := ["guest", "name", "stage", "trace", "trash", "hide", "wall", "home", "photo", "binoc", "watch", "invite", "guard", "care", "decor", "hint", "plan", "undo", "news", "map"]
const SPS := {"stream": "mandarin", "forest": "chipmunk", "coast": "heron"}


func _start(zid: String, key: String) -> void:
	var sp: String = SPS[zid]
	Game.set_mode(Game.MODE_WALK)
	w.switch.finish()
	w.hide = ""
	w.look_sp = ""
	w.look_mode = ""
	w.set_sit(false)
	w.set_binoc(false)
	w.set_cam(false)
	tend.set_tool_dict({})
	Game.state.money = 100
	Game.state.day = 5
	Game.state.clock = Game.sim.phase_start("day") + 5.0
	var Z := _z()
	Z.here = {sp: {"cell": "0,0"}}
	Z.guest = null
	Z.traces = []
	Game.state.met[sp] = true
	Game.state.names = {}
	Game.state.today.recToday = {}
	Game.state.today.watched = {}
	Game.state.today.guest = {}
	Game.state.today.news = [{"id": "x", "text": "소식"}]
	Game.state.rec[sp] = {"name": 2, "stage": 1}.get(key, 1)
	Game.state.comfort[sp] = {"name": 100.0, "stage": 55.0}.get(key, 30.0)
	Game.state.recInfo[sp] = [{"k": 1, "year": 1, "day": 1, "why": "", "land": ""}, {"k": 2, "year": 1, "day": 2, "why": "", "land": ""}]
	_bird(8.0).sp = sp
	if key == "guest":
		Z.guest = {"state": "waiting"}
	if key == "trace":
		var p: Vector2 = w.pos + Vector2(1, 0)
		Z.traces = [{"sp": sp, "type": "passed", "what": "footprint", "cell": "0,0", "x": p.x / 2.7, "z": p.y / 2.7, "found": false}]
	ui.refresh()
	await frames(1)
	ui.tutorial.set_process(false)


## 그 해 보기를 실제로 하는 것만큼 함
func _do(zid: String, key: String) -> void:
	var sp: String = SPS[zid]
	match key:
		"guest":
			(ui.news.guest.find_child("GuestSend", true, false) as Button).pressed.emit()
		"name":
			Game.sim.record(sp)
			await frames(1)
			ok(ui.name_spot.visible, zid + ": 이름 짓는 창")
			ui.name_spot._go()
		"stage":
			Game.sim.record(sp)
			_go(0.1)
			ui.dex.open_dex(sp)
			await frames(3)
			_go(0.1)
			ok(ui.dex.body.find_child("StoryButton", true, false) != null, zid + ": 실제 이야기가 있음")
			(ui.dex.body.find_child("StoryButton", true, false) as Button).pressed.emit()
			await frames(1)
			_go(0.1)
			ui.dex.close()
		"trace":
			w.survey.step(DT, true)
			ok(w.survey.start(0), zid + ": 살피기 시작")
			for i in 20:
				w.survey.step(DT, true)
			_go(0.1)
			eq(_said(), "수첩에 적었으니 땅 위 고리를 따라 %s로 가요." % ("물속 카메라" if zid == "stream" else "탐조대"), zid + ": 낼 자리의 이름")
			var b := L._box_at()
			ok(b != Vector2.INF, zid + ": 낼 자리가 있음")
			w.pos = b
			w.hide = w.world.hide_at(b.x, b.y)
			ok(w.hide != "", zid + ": 그 자리가 숨는 자리")
			_go(0.1)
			eq(_said(), _line("trace", "send"), zid + ": 내기")
			ok(not w.survey.submit().is_empty(), zid + ": 냄")
		"hide":
			var h := L._hide_at(INF)
			w.pos = h
			w.hide = w.world.hide_at(h.x, h.y)
			w.set_sit(true)
			_go(5.0)
		"photo":
			w.set_cam(true)
			await frames(1)
			_go(0.1)
			Bus.photo.emit({"sp": sp, "stars": 2})
			_go(0.1)
			_hit_btn(UiTutorialWords.BTN_NEXT)
			w.set_cam(false)
			ui.open_album()
			_go(0.1)
			ui.album.close()
		"binoc":
			w.set_binoc(true)
			w.look_sp = sp
			_go(1.5)
		"watch":
			w.look_sp = sp
			w.look_mode = "watch"
			_go(0.1)
			Game.sim.watched(sp)
		"invite":
			ui.dex.open_dex(sp)
			await frames(3)
			_go(0.1)
			var card = ui.dex.body.find_child("InviteCard", true, false)
			ok(card != null, zid + ": 초대 카드가 있음")
			card.told.emit()
			_go(0.1)
			ui.dex.close()
		"care":
			await _tend_mode()
			_use({"t": "item", "id": "rest"}, [])
		"decor":
			await _tend_mode()
			_use({"t": "decor", "id": L._cheap_decor().id}, [])
			_go(0.1)
			_hit_btn(UiTutorialWords.BTN_GOT)
		"undo":
			await _tend_mode()
			_use({"t": "tile", "id": Game.content.zone(zid).paintTiles[0].id}, [])
			_go(0.1)
			ui.tools.undo_btn.pressed.emit()
			await frames(1)
			_go(0.1)
			tend.turn(0.4)
		"news":
			ui.state.news_open = true
			ui.refresh()
			_go(0.1)
			_hit_btn(UiTutorialWords.BTN_GOT)
		"map":
			ui.open_map()
			_go(0.1)
			ui.map.close()
			_go(0.1)
			_hit_btn(UiTutorialWords.BTN_GOT)
	_go(0.2)


func _all(zid: String) -> void:
	await _boot()
	Game.release = Release.all_open()
	Game.sim.release = Game.release
	await _zone_to(zid)
	ui.relayout()
	ui.tutorial.set_process(false)
	var no := FIELD_ONLY.duplicate()
	if zid == "stream":
		no.append("hide")
	for key in OLD:
		L._les_w().done = {}
		for k in L.keys():
			if k != key:
				L._put("done", k)
		await _start(zid, key)
		L.begin(key, true)
		_go(0.2)
		if key in no:
			var why := L.cannot(key)
			ok(why != "" and not why.contains("{") and not why.contains("inf"), "%s %s: 못 하는 까닭 %s" % [zid, key, why])
			if key in ["guard", "hint", "plan", "wall", "home"]:
				ok(why.contains("겨울 들녘"), "%s %s: 들녘에서 된다고 말함" % [zid, key])
			# 저절로도 안 뜨고, 어찌어찌 시작해도 거둬짐
			_go(11.0)
			if L._place_ok(str(L.row(key).where)):
				eq(L.now(), "", "%s %s: 멈춰 있지 않고 거둠" % [zid, key])
			L.drop()
			L.note_t = 0.0
			L.gap = 0.0
			_go(2.0)
			ok(L.now() != key, "%s %s: 저절로 안 뜸" % [zid, key])
			await _tend_mode()
			L.gap = 0.0
			ui.state.ai_open = true
			ui.refresh()
			_go(2.0)
			ok(L.now() != key, "%s %s: 가꾸는 화면에서도 안 뜸" % [zid, key])
			ui.state.ai_open = false
			ui.refresh()
			continue
		eq(L.cannot(key), "", "%s %s: 할 수 있음" % [zid, key])
		eq(L.now(), key, "%s %s: 시작함" % [zid, key])
		ok(_said() != "" and not _said().contains("{") and not _said().contains("inf"), "%s %s: 말이 비지 않음 %s" % [zid, key, _said()])
		await _do(zid, key)
		ok(L.done(key) and L.now() == "", "%s %s: 끝까지 됨 (남은 말 %s)" % [zid, key, _said()])
		_go(4.0)
	Game.release = Release.load_file()
	Game.sim.release = Game.release
	await _end()


func test_냇가() -> bool:
	await _all("stream")
	return true


func test_숲() -> bool:
	await _all("forest")
	return true


func test_바닷가() -> bool:
	await _all("coast")
	return true
