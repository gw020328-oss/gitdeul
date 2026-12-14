extends TestCase
## 판의 글. 둘로 봄.
## 첫 판(들녘만 담았던 TestFlight 1.0.0, tests/fixtures/core/release_first.json을 시험 안에서만 씀):
##   앱 안의 모든 글에서 다른 구역의 이름과 "준비 중"이 0건. 1 스크립트의 글(따옴표 안), 2 첫 판 구역의 내용 자료,
##   3 실제로 끝까지 놀며 화면과 알림에 나온 글. 맺음(구역 완성), 이름 짓기, 만든 사람과 출처, 설정의 처리방침 줄도 여기서 봄.
## 네 구역 판(data/release.json, 12월 6일): 들녘을 완성하면 냇가가 열렸다는 창이 먼저, 이어 들녘의 맺는 창(웹 판 글).
##   판 전체의 맺는 글은 네 구역이 다 완성된 뒤에만. 들녘만 하던 저장을 읽어 냇가가 열리면 열렸다는 창을 한 번 띄움.

const BANNED := ["봄 냇가", "여름 숲", "가을 바닷가", "냇가", "바닷가", "준비 중"]
## 스크립트를 훑을 폴더(화면에 글을 내는 곳). tests, tools 는 뺌
const DIRS := ["res://ui", "res://modes", "res://actors", "res://core", "res://world", "res://input"]

var game: Node
var main: Node
var ui: GameUi
var _settings0: Variant
var _toasts := PackedStringArray()
var _release0: Release

const FIRST := "res://tests/fixtures/core/release_first.json"


## 이 시험 안에서만 판의 설정을 바꿈(data/release.json은 그대로)
func _use(r: Release) -> void:
	game = tree.root.get_node("Game")
	if _release0 == null:
		_release0 = game.release
	game.release = r
	game.sim.release = r


func _use_first() -> void:
	_use(Release.load_file(FIRST))


func _restore_release() -> void:
	if _release0 != null:
		game.release = _release0
		game.sim.release = _release0


func _hits(text: String) -> PackedStringArray:
	var out := PackedStringArray()
	for w in BANNED:
		if text.contains(w):
			out.append(w)
	return out


func _gd_files(dir: String, out: Array) -> void:
	var d := DirAccess.open(dir)
	if d == null:
		return
	for f in d.get_files():
		if f.ends_with(".gd"):
			out.append(dir.path_join(f))
	for sub in d.get_directories():
		_gd_files(dir.path_join(sub), out)


func test_스크립트의_글() -> bool:
	var files := []
	for d in DIRS:
		_gd_files(d, files)
	ok(files.size() > 20, "스크립트를 찾음 (%d)" % files.size())
	var re := RegEx.new()
	re.compile("\"((?:[^\"\\\\\\n]|\\\\.)*)\"")
	var found := PackedStringArray()
	for f in files:
		var lines := FileAccess.get_file_as_string(f).split("\n")
		for i in lines.size():
			var code: String = lines[i]
			var hash := code.find("#")
			if hash >= 0 and not code.substr(0, hash).contains("\""):
				code = code.substr(0, hash)
			for mt in re.search_all(code):
				var h := _hits(mt.get_string(1))
				if h.size() > 0:
					found.append("%s:%d %s" % [f, i + 1, mt.get_string(1).left(60)])
	eq(found.size(), 0, "스크립트의 글에 다른 구역과 준비 중이 없음 " + str(found))
	return true


## 자료를 훑음. 출처와 확인 기록(이름이 From, Sources, CheckedOn 으로 끝나는 칸)은 화면 글이 아니라 뺌
func _walk(v: Variant, path: String, found: PackedStringArray) -> void:
	if v is Dictionary:
		for k in v:
			var ks := str(k)
			if ks.ends_with("From") or ks.ends_with("Sources") or ks.ends_with("CheckedOn") or ks == "from" or ks == "sources" or ks == "when":
				continue
			_walk(v[k], path + "." + ks, found)
	elif v is Array:
		for i in (v as Array).size():
			_walk(v[i], path + "[%d]" % i, found)
	elif v is String:
		if _hits(v).size() > 0:
			found.append(path + " " + str(v).left(50))


func test_첫_판_구역의_내용_자료() -> bool:
	_use_first()
	var found := PackedStringArray()
	for zid in GameUi.shown_zone_ids():
		var z: Dictionary = game.content.zone(zid)
		for key in ["name", "season", "dilemma", "aiSays", "hardReason", "title", "keeper", "tiles", "items", "earn"]:
			_walk(z.get(key), zid + "." + key, found)
		for sp in z.species:
			_walk(sp, "sp." + str(sp.id), found)
	var news = JSON.parse_string(FileAccess.get_file_as_string("res://data/content/news.json"))
	for n in news.news:
		if n.zone == "*" or n.zone in GameUi.shown_zone_ids():
			_walk(n, "news." + str(n.id), found)
	for k in ["TIER", "TIER_LINE", "LV", "STG", "TRACE", "BASIS"]:
		_walk(game.content.words[k], "words." + k, found)
	_walk(UiCredits.data(), "credits", found)
	eq(found.size(), 0, "첫 판 구역의 자료에 다른 구역과 준비 중이 없음 " + str(found))
	_restore_release()
	return true


func _visible_text() -> String:
	var out := PackedStringArray()
	for c in ui.root.find_children("*", "Control", true, false):
		var ctl := c as Control
		if not ctl.is_visible_in_tree():
			continue
		if ctl is Label:
			out.append(UiKit.plain((ctl as Label).text))
		elif ctl is Button:
			out.append((ctl as Button).text)
	return "\n".join(out)


func _check_screen(where: String) -> void:
	await frames(2)
	var h := _hits(_visible_text())
	eq(h.size(), 0, where + ": 화면에 다른 구역과 준비 중이 없음 " + str(h))


func _on_toast(msg: String, sub: String, _ms: int) -> void:
	_toasts.append(msg + " " + sub)


func test_끝까지_놀며_나온_글() -> bool:
	_use_first()
	_settings0 = ShotKit.use_temp_settings(tree)
	UiLayout.override_kind = UiLayout.PHONE
	main = add_node((load("res://main.tscn") as PackedScene).instantiate())
	ui = main.get_node("UI")
	await frames(2)
	Bus.toast.connect(_on_toast)
	ui.intro.start_new("누리", "")
	ui.tutorial.finish(true)
	await _check_screen("첫 화면")
	# 어려운 발길 셋을 차례로 깃들게 함(첫 깃듦에서 규칙은 다음 구역을 엶. 화면은 말하지 않아야 함)
	var z: Dictionary = game.content.zone("field")
	var hard: Array = z.hard
	ok(hard.size() == 3, "어려운 발길 셋")
	for sp in hard:
		game.sim.ensure_here("field", sp.id)
		for i in 3:
			game.sim.record(sp.id)
			await frames(1)
			# 이름 짓기 창이 뜨면 지음
			while ui.name_spot.visible:
				await _check_screen("이름 짓기 " + str(sp.id))
				(ui.name_spot.find_child("Name", true, false) as Button).pressed.emit()
				await frames(2)
	await frames(2)
	ok(Num.truthy(game.state.z.field.get("done")), "구역 완성")
	ok(ui.ending.visible, "맺는 창")
	var want_title: String = str(game.release.ending_title) if str(game.release.ending_title) != "" else "겨울 들녘을 완성했어요"
	eq(ui.ending.title_lbl.text, want_title, "맺는 창의 제목(이 판의 설정이 먼저, 비면 웹 판 글)")
	ok(ui.ending.find_child("Sotdae", true, false) != null, "솟대")
	ok(_visible_text().contains("완성은 끝이 아니에요"), "맺는 글")
	if str(game.release.ending_text) == "":
		ok(_visible_text().contains("들머리에 솟대가 섰어요"), "맺는 글이 비면 웹 판 글")
	await _check_screen("맺는 창")
	(ui.ending.find_child("Continue", true, false) as Button).pressed.emit()
	await frames(2)
	ok(not ui.ending.visible, "계속 가꾸기")
	ok(game.ending_shown("field"), "닫으면 맺음을 봤다고 저장에 남음(Game.ending_seen)")
	ok(not game.sim.paused, "맺은 뒤에도 시간이 감(계속 놀 수 있음)")
	await _check_screen("맺은 뒤")
	# 결산, 도감, 설정, 만든 사람과 출처, 한 해의 끝
	game.state.clock = game.sim.phase_start("dusk") + 1.0
	ui.open_settlement(true)
	await _check_screen("결산")
	ui.settlement.close()
	ui.dex.open_dex("crane")
	await _check_screen("도감")
	ui.dex.close()
	ui.settings.open()
	await _check_screen("설정")
	ok(ui.settings.find_child("Credits", true, false) != null, "설정에 만든 사람과 출처")
	eq(ui.settings.find_child("Privacy", true, false) == null, UiSettings.privacy_url() == "", "처리방침 줄은 주소가 있을 때만")
	eq(ui.settings.find_child("Support", true, false) == null, UiSettings.support_url() == "", "도움말과 문의 줄은 주소가 있을 때만")
	(ui.settings.find_child("Credits", true, false) as Button).pressed.emit()
	await frames(2)
	ok(ui.credits.visible, "만든 사람과 출처")
	var ct := _visible_text()
	ok(ct.contains("doi.org/10.15468/dl.mkjcs3"), "GBIF 인용")
	ok(ct.contains("Meshy"), "모형 표기")
	ok(ct.contains("Open Font License"), "글꼴 OFL")
	ok(ct.contains("Godot") and ct.contains("MIT"), "고도 엔진 MIT")
	ok(ct.contains("국립생태원"), "이웃 이야기의 출처")
	await _check_screen("출처")
	(ui.credits.find_child("Fold_godot", true, false) as Button).pressed.emit()
	await _check_screen("엔진 알림")
	ui.credits.close()
	Bus.year_end.emit(game.sim.year_summary())
	await frames(2)
	await _check_screen("한 해의 끝")
	ui.year_end.close()
	var th := _hits("\n".join(_toasts))
	eq(th.size(), 0, "알림에 다른 구역과 준비 중이 없음 " + str(th))
	ok(_toasts.size() > 3, "알림을 모음 (%d)" % _toasts.size())
	Bus.toast.disconnect(_on_toast)
	UiLayout.override_kind = ""
	game.sim.paused = false
	ShotKit.restore_settings(tree, _settings0)
	_restore_release()
	return true


func test_손님_안내는_놓인_것에_맞음() -> bool:
	game = tree.root.get_node("Game")
	main = add_node((load("res://main.tscn") as PackedScene).instantiate())
	ui = main.get_node("UI")
	await frames(2)
	game.new_game()
	var Z: Dictionary = game.state.z.field
	Z.guest = {"state": "waiting"}
	var items := (game.content.zone("field").items as Array).map(func(i): return i.id)
	ok("sign" in items and "blind" in items, "들녘 아이템 id 는 sign, blind")
	# 가림막만
	var key := ""
	for k in Z.tiles:
		if Z.tiles[k] == "grass" or Z.tiles[k] == "paddy":
			key = k
			break
	Z.items[key] = {"blind": 1}
	ui.refresh()
	await frames(1)
	var t := _visible_text()
	ok(t.contains("가림막 덕에 덜 깎여요") and not t.contains("푯말 덕에"), "가림막만 놓으면 가림막 덕")
	Z.items.erase(key)
	Z.guest = {}
	return true



## 어려운 발길 셋을 깃들게 해 구역을 완성함. 이름 짓기 창은 지어 닫음
func _complete() -> void:
	for sp in game.content.zone("field").hard:
		game.sim.ensure_here("field", sp.id)
		for i in 3:
			game.sim.record(sp.id)
			await frames(1)
			while ui.name_spot.visible:
				(ui.name_spot.find_child("Name", true, false) as Button).pressed.emit()
				await frames(2)


func _boot_ui() -> void:
	game = tree.root.get_node("Game")
	main = add_node((load("res://main.tscn") as PackedScene).instantiate())
	ui = main.get_node("UI")
	await frames(2)


func test_다시_열어도_맺는_창이_또_뜨지_않음() -> bool:
	_use_first()
	await _boot_ui()
	ui.intro.start_new("누리", "")
	ui.tutorial.finish(true)
	await _complete()
	await frames(2)
	ok(ui.ending.visible, "완성하면 맺는 창")
	(ui.ending.find_child("Continue", true, false) as Button).pressed.emit()
	await frames(2)
	ok(game.ending_shown("field"), "봤다고 남음")
	# 저장을 다시 읽어 이어 하는 것처럼: 새 화면을 짓고 이어서 하기
	var saved: String = JSON.stringify(game.state)
	main.queue_free()
	await frames(2)
	await _boot_ui()
	game.state.merge(JSON.parse_string(saved), true)
	ok(game.is_zone_done("field") and game.ending_shown("field"), "다시 읽은 판: 완성, 맺음 봤음")
	ui.intro.show_intro()
	await frames(1)
	ui.intro._continue()
	await frames(3)
	ok(not ui.ending.visible, "이어 해도 맺는 창이 또 뜨지 않음")
	# 맺는 창을 닫기 전에 꺼졌던 판이면 이어 할 때 다시 보임
	game.state.flags.erase("ending_field")
	ui.intro.show_intro()
	await frames(1)
	ui.intro._continue()
	await frames(3)
	ok(ui.ending.visible, "닫기 전에 꺼졌으면 이어 할 때 맺는 창")
	(ui.ending.find_child("Continue", true, false) as Button).pressed.emit()
	await frames(1)
	game.sim.paused = false
	_restore_release()
	return true


func test_다른_구역이_열린_저장에서도_들녘만() -> bool:
	_use_first()
	await _boot_ui()
	ui.intro.start_new("누리", "")
	ui.tutorial.finish(true)
	# 웹 판에서 내보낸 저장처럼 다른 구역이 모두 열려 있음(G1의 _fit_release 를 거치지 않은 채로)
	for zid in game.state.z:
		game.state.z[zid].open = true
		game.state.flags["opened_" + zid] = true
	var hidden_names := PackedStringArray()
	var shown_ids: Array = game.visible_species().map(func(x): return x.id)
	for sp in game.content.allsp:
		if not (sp.id in shown_ids) and not (str(sp.name) in ["두루미", "황새", "큰고니", "황조롱이", "큰기러기", "쇠기러기", "청둥오리"]):
			hidden_names.append(str(sp.name))
	ok(hidden_names.size() > 10, "다른 구역의 이웃 이름을 모음 (%d)" % hidden_names.size())
	var screens := {
		"AI 패널": func(): ui.state.ai_pc_open = true; ui.refresh(),
		"결산": func(): ui.open_settlement(true),
		"도감": func(): ui.dex.open_dex(),
		"출처": func(): ui.credits.open(),
		"한 해의 끝": func(): Bus.year_end.emit(game.sim.year_summary()),
	}
	for nm in screens:
		(screens[nm] as Callable).call()
		await frames(3)
		var t := _visible_text()
		var h := _hits(t)
		var leak := PackedStringArray()
		for n in hidden_names:
			if t.contains(n):
				leak.append(n)
		eq(h.size(), 0, nm + ": 다른 구역 이름 없음 " + str(h))
		eq(leak.size(), 0, nm + ": 다른 구역의 이웃 없음 " + str(leak))
		for sh in [ui.settlement, ui.dex, ui.credits, ui.year_end]:
			if sh.visible:
				sh.visible = false
	eq(game.visible_zones().size(), 1, "보이는 구역은 들녘 하나")
	game.sim.paused = false
	_restore_release()
	return true


# ---------------------------------------------------------------- 네 구역 판

## 구역 하나의 어려운 발길을 모두 깃들게 함. 이름 짓기 창은 지어 닫고, 열렸다는 창과 맺는 창은 그대로 둠
func _complete_zone(zid: String) -> void:
	for sp in game.content.zone(zid).hard:
		game.sim.ensure_here(zid, sp.id)
		for i in 3:
			game.sim.record(sp.id)
			await frames(1)
			while ui.name_spot.visible:
				(ui.name_spot.find_child("Name", true, false) as Button).pressed.emit()
				await frames(2)


## 뜬 창을 차례로 닫으며(열림 창은 계속 가꾸기, 이름 짓기는 지음) 맺는 창이 뜰 때까지 감. 본 열림 창의 구역을 돌려줌
func _until_ending() -> Array:
	var opened := []
	for i in 30:
		if ui.ending.visible:
			break
		if ui.zone_open.visible:
			opened.append(ui.zone_open.zone_id)
			(ui.zone_open.find_child("Keep", true, false) as Button).pressed.emit()
		elif ui.name_spot.visible:
			(ui.name_spot.find_child("Name", true, false) as Button).pressed.emit()
		await frames(2)
	return opened


func test_네_구역_판의_열림과_맺음() -> bool:
	_use(Release.load_file())
	await _boot_ui()
	ui.intro.start_new("누리", "")
	ui.tutorial.finish(true)
	eq(game.release.zones.size(), 4, "네 구역 판")
	await _complete_zone("field")
	await frames(2)
	ok(game.is_zone_done("field"), "들녘 완성")
	ok(ui.zone_open.visible and ui.zone_open.zone_id == "stream", "냇가가 열렸다는 창이 먼저")
	ok(not ui.ending.visible, "맺는 창은 그 뒤")
	var seen: Array = await _until_ending()
	eq(seen, ["stream"], "열림 창은 냇가 한 번")
	ok(ui.ending.visible, "열림 창을 닫으면 들녘의 맺는 창")
	ok(not game.all_zones_done(), "판 전체는 아직")
	eq(ui.ending.title_lbl.text, "겨울 들녘을 완성했어요", "구역 맺음은 웹 판 글")
	(ui.ending.find_child("Continue", true, false) as Button).pressed.emit()
	await frames(2)
	# 나머지 구역도 완성: 숲, 바닷가는 앞 구역이 깃들면 차례로 열림
	for zid in ["stream", "forest", "coast"]:
		ok(Num.truthy(game.state.z[zid].open), zid + ": 열려 있음")
		await _complete_zone(zid)
		await frames(2)
		await _until_ending()
		ok(ui.ending.visible, zid + ": 맺는 창")
		var last: bool = zid == "coast"
		var want := "보호구역이 자리 잡았어요" if last else Text.josa(str(game.content.zone(zid).name), "을/를") + " 완성했어요"
		eq(ui.ending.title_lbl.text, want, zid + ": 맺는 창의 제목")
		(ui.ending.find_child("Continue", true, false) as Button).pressed.emit()
		await frames(2)
	ok(game.all_zones_done(), "네 구역이 모두 완성")
	game.sim.paused = false
	_restore_release()
	return true


func test_들녘만_하던_저장에서_냇가가_열리면_한_번_알림() -> bool:
	_use(Release.load_file())
	await _boot_ui()
	ui.intro.start_new("누리", "")
	ui.tutorial.finish(true)
	# 1.0.0 저장처럼: 들녘의 어려운 발길 하나가 깃들었고 냇가는 닫혀 있음(규칙이 열기 전)
	var key: Dictionary = game.content.zone("field").hard[0]
	game.state.rec[key.id] = 3
	for zid in ["stream", "forest", "coast"]:
		game.state.z[zid].open = false
		game.state.flags.erase("opened_" + zid)
	game.opened_on_load = game.sim.fit_release()
	eq(game.opened_on_load, ["stream"], "저장을 읽을 때 규칙이 냇가를 엶")
	ui.intro.show_intro()
	await frames(1)
	ui.intro._continue()
	await frames(3)
	ok(ui.zone_open.visible, "이어 하면 냇가가 열렸다는 창")
	eq(ui.zone_open.title_lbl.text, "봄 냇가가 열렸어요", "열림 창의 제목")
	ok(_visible_text().contains(Text.josa(str(key.name), "이/가") + " 깃들었어요"), "연 이웃의 이름")
	(ui.zone_open.find_child("Keep", true, false) as Button).pressed.emit()
	await frames(2)
	ok(game.opened_on_load.is_empty(), "알린 뒤 비움")
	ui.intro.show_intro()
	await frames(1)
	ui.intro._continue()
	await frames(3)
	ok(not ui.zone_open.visible, "다시 이어 해도 또 뜨지 않음")
	game.sim.paused = false
	_restore_release()
	return true
