extends TestCase
## 팀 열쇠(12월 8일). 팀 기기에서만 설정 창의 판 줄을 일곱 번 눌러 켬. 켜면 지도 단추가 늘 보이고, 지도에 이 판의 네 구역이 모두 나오며
## 안 열린 구역은 '팀 열쇠로 엶'을 달고 가기를 누르면 열고 감. 설정 창에 팀 도구(아침으로, 돈 +50, 시간 빠르기). 위 띠에 '팀 열쇠' 꼬리표.
## data/release.json의 teamTools가 거짓이거나 없으면 아무것도 보이지 않음(심사 판, 앱 스토어 지침 2.3.1).

var main: Node
var ui: GameUi
var _team0: bool
var _key0: bool


func _boot(team_tools: bool) -> void:
	UiLayout.override_kind = UiLayout.PHONE
	# 앞의 그림 찍기 시험(ui_shots.gd)이 남긴 값을 지움
	GameUi.test_bars_folded = -1
	Game.test_team_key = -1
	main = add_node((load("res://main.tscn") as PackedScene).instantiate())
	await frames(2)
	Game.new_game("", "")
	Game.state.tut = {"done": true, "step": 0}
	_team0 = Game.release.team_tools
	_key0 = bool(Game.settings.get_value("dev/team_key"))
	Game.release.team_tools = team_tools
	Game.set_mode(Game.MODE_TEND)
	ui = tree.get_first_node_in_group("game_ui") as GameUi
	ui.relayout()
	await frames(2)


func _done() -> void:
	if ui.settings.visible:
		ui.settings.close()
	if ui.map.visible:
		ui.map.close()
	Game.release.team_tools = _team0
	Game.settings.set_value("dev/team_key", _key0)
	Game.sim.dev_speed = 1.0
	UiLayout.override_kind = ""
	Game.sim.paused = false
	main.queue_free()
	await frames(2)


func _version() -> Button:
	return ui.settings.find_child("Version", true, false) as Button


func _texts(n: Node) -> String:
	var t := ""
	for c in n.find_children("*", "", true, false):
		if c is Label:
			t += (c as Label).text + "\n"
		elif c is Button:
			t += (c as Button).text + "\n"
	return t


func test_release의_teamTools를_읽음() -> bool:
	var r := Release.load_file()
	ok(r.team_tools, "data/release.json의 teamTools는 참(팀 기기 판)")
	var dir := "user://test_release_team"
	DirAccess.make_dir_recursive_absolute(dir)
	for pair in [["false", false], ["none", false], ["true", true]]:
		var d := {"on": true, "zones": ["field"]}
		if pair[0] == "false":
			d.teamTools = false
		elif pair[0] == "true":
			d.teamTools = true
		var p: String = dir + "/r_" + str(pair[0]) + ".json"
		var f := FileAccess.open(p, FileAccess.WRITE)
		f.store_string(JSON.stringify(d))
		f.close()
		eq(Release.load_file(p).team_tools, pair[1], "teamTools " + str(pair[0]))
		DirAccess.remove_absolute(ProjectSettings.globalize_path(p))
	eq(Release.all_open().team_tools, false, "모두 열림 판에는 팀 도구가 없음")
	return true


func test_일곱_번_눌러_켜고_끔() -> bool:
	await _boot(true)
	eq(Game.team_key(), false, "처음은 꺼짐")
	ui.open_screen("settings")
	await frames(2)
	var v := _version()
	ok(v != null and v.text.begins_with("깃들"), "판 줄")
	ok(ui.settings.find_child("TeamTools", true, false) == null, "꺼져 있으면 팀 도구가 없음")
	for i in 6:
		_version().pressed.emit()
	eq(Game.team_key(), false, "여섯 번으로는 켜지지 않음")
	var toasts := []
	var cb := func(msg, _s, _ms): toasts.append(msg)
	Bus.toast.connect(cb)
	_version().pressed.emit()
	await frames(2)
	eq(Game.team_key(), true, "일곱 번 누르면 켜짐")
	ok("팀 열쇠를 켰어요" in toasts, "켰다는 알림 " + str(toasts))
	eq(Game.settings.get_value("dev/team_key"), true, "설정에 남음")
	var cfg := ConfigFile.new()
	cfg.load(Game.settings.path)
	eq(cfg.get_value("dev", "team_key", false), true, "settings.cfg에 [dev] team_key")
	ok(ui.settings.find_child("TeamTools", true, false) != null, "켜면 팀 도구 묶음")
	ok(ui.settings.find_child("TeamSpeed", true, false) != null, "시간 빠르기")
	ok(ui.top.team_tag != null and ui.top.team_tag.is_visible_in_tree(), "위 띠에 팀 열쇠 꼬리표")
	# 시간 빠르기
	(ui.settings.find_child("TeamSpeed_12", true, false) as Button).pressed.emit()
	await frames(1)
	eq(Game.sim.dev_speed, 12.0, "시간 12배")
	ok(Num.truthy(Game.state.flags.get("team_key")), "쓰면 판에 flags.team_key")
	# 돈 +50
	var m0: float = float(Game.state.money)
	(ui.settings.find_child("TeamMoney", true, false) as Button).pressed.emit()
	eq(float(Game.state.money), m0 + 50.0, "돈 +50")
	# 다시 일곱 번이면 꺼짐
	for i in 7:
		_version().pressed.emit()
	await frames(2)
	eq(Game.team_key(), false, "다시 일곱 번 누르면 꺼짐")
	ok("팀 열쇠를 껐어요" in toasts, "껐다는 알림")
	eq(Game.sim.dev_speed, 1.0, "끄면 시간 빠르기가 돌아옴")
	ok(ui.settings.find_child("TeamTools", true, false) == null, "끄면 팀 도구가 사라짐")
	Bus.toast.disconnect(cb)
	await _done()
	return true


func test_아침으로_넘기기() -> bool:
	await _boot(true)
	Game.set_team_key(true)
	await frames(2)
	var day0 := int(Game.state.day)
	ui.open_screen("settings")
	await frames(2)
	(ui.settings.find_child("TeamMorning", true, false) as Button).pressed.emit()
	for i in 90:
		await frames(1)
		if int(Game.state.day) != day0:
			break
	eq(int(Game.state.day), day0 + 1, "다음 아침")
	ok(Num.truthy(Game.state.flags.get("team_key")), "판에 flags.team_key")
	await _done()
	return true


func test_안_열린_구역으로_감() -> bool:
	await _boot(true)
	eq(GameUi.open_zone_ids(), ["field"], "들녘만 열림")
	ok(ui.map_available(), "열쇠 없이도 지도 단추(안 열린 구역은 잠긴 카드)")
	ui.open_map()
	await frames(2)
	ok(ui.map.find_child("Zone_stream", true, false).find_child("Go", true, false) == null, "열쇠 없이는 잠긴 카드에 가기가 없음")
	ui.map.close()
	Game.set_team_key(true)
	await frames(2)
	ok(ui.map_available(), "열쇠를 켜면 지도 단추가 늘 보임")
	var mb = ui.top.screen_btns.get("map")
	ok(mb != null and (mb as Button).visible, "위 띠의 지도 단추")
	ui.open_map()
	await frames(2)
	ok(ui.map.visible, "지도가 열림")
	for zid in ["field", "stream", "forest", "coast"]:
		var c := ui.map.find_child("Zone_" + zid, true, false)
		ok(c != null, zid + ": 지도의 구역 카드")
		if c != null and zid != "field":
			ok(c.find_child("TeamOpen", true, false) != null, zid + ": 팀 열쇠로 엶")
			ok(c.find_child("Go", true, false) != null, zid + ": 가기")
	ok(ui.map.find_child("Zone_field", true, false).find_child("TeamOpen", true, false) == null, "열린 들녘에는 붙지 않음")
	var go: Button = ui.map.find_child("Zone_stream", true, false).find_child("Go", true, false)
	go.pressed.emit()
	for i in 120:
		await frames(1)
		if not ui._going and ui.zone_id() == "stream":
			break
	ok(Num.truthy(Game.state.z.stream.open), "냇가가 열림")
	ok(Num.truthy(Game.state.flags.get("opened_stream")), "opened_stream")
	ok(Num.truthy(Game.state.flags.get("team_key")), "판에 flags.team_key")
	eq(ui.zone_id(), "stream", "냇가로 옴")
	ok(not ui.zone_open.visible, "구역이 열렸다는 창은 띄우지 않음")
	ok(Game.state.today.get("came", {}).has("stream") or Game.state.z.stream.here.size() > 0, "그날의 이웃이 옴")
	await _done()
	return true


## 심사 판(teamTools 거짓): 설정이 켜져 있어도 꺼진 것. 일곱 번 눌러도, 지도, 설정 창, 꼬리표 어디에도 나오지 않음
func test_teamTools가_거짓이면_아무것도_없음() -> bool:
	await _boot(false)
	Game.settings.set_value("dev/team_key", true)
	ui.relayout()
	await frames(2)
	eq(Game.team_key(), false, "설정이 켜져 있어도 꺼진 것")
	eq(Game.set_team_key(true), false, "켤 수 없음")
	ok(not ui.map.visible, "지도가 저절로 뜨지 않음")
	ok(ui.top.team_tag == null or not ui.top.team_tag.is_visible_in_tree(), "꼬리표 없음")
	ok(not _texts(ui).contains("팀 열쇠"), "화면 어디에도 팀 열쇠 글이 없음")
	ui.open_screen("settings")
	await frames(2)
	var toasts := []
	var cb := func(msg, _s, _ms): toasts.append(msg)
	Bus.toast.connect(cb)
	for i in 14:
		_version().pressed.emit()
	await frames(2)
	Bus.toast.disconnect(cb)
	eq(Game.team_key(), false, "일곱 번 눌러도 꺼진 것")
	eq(toasts.filter(func(t): return str(t).contains("팀 열쇠")).size(), 0, "알림 없음")
	ok(ui.settings.find_child("TeamTools", true, false) == null, "설정 창에 팀 도구 없음")
	ok(not _texts(ui.settings).contains("팀 도구"), "팀 도구 글 없음")
	ui.settings.close()
	# 지도: 구역 둘을 연 판에서도 안 열린 구역은 그리지 않음
	Game.state.z.stream.open = true
	ui.relayout()
	await frames(2)
	ui.open_map()
	await frames(2)
	ok(ui.map.visible, "열린 구역이 둘이면 지도가 열림")
	for zid in ["forest", "coast"]:
		var lc: Node = ui.map.find_child("Zone_" + zid, true, false)
		ok(lc != null and lc.find_child("Go", true, false) == null, "안 열린 구역은 잠긴 카드(가기 없음): " + zid)
	ok(not _texts(ui.map).contains("팀 열쇠"), "지도에 팀 열쇠 글 없음")
	await _done()
	return true


## 일곱째 누름 뒤 창이 맨 위로 튀지 않음(12월 8일 폰 시험). 판 줄이 보이는 맨 아래에 머물고, 같은 자리를 다시 누르면 판 줄이 받음
func test_켜고_꺼도_판_줄이_보이는_자리에_머묾() -> bool:
	await _boot(true)
	tree.root.size = Vector2i(1200, 540)
	ui.relayout()
	await frames(2)
	ui.open_screen("settings")
	await frames(3)
	var sc: ScrollContainer = ui.settings.scroll
	sc.scroll_vertical = int(sc.get_v_scroll_bar().max_value)
	await frames(2)
	ok(sc.scroll_vertical > 0, "길어서 굴릴 수 있음")
	for round in ["켬", "끔"]:
		for i in 7:
			_version().pressed.emit()
		await frames(5)
		var v := _version()
		var s2: ScrollContainer = ui.settings.scroll
		ok(ui.settings.visible, round + ": 창이 열려 있음")
		ok(s2.scroll_vertical > 0, round + ": 맨 위로 튀지 않음 " + str(s2.scroll_vertical))
		var bar := s2.get_v_scroll_bar()
		ok(absf(float(s2.scroll_vertical) - (bar.max_value - bar.page)) <= 1.0, round + ": 맨 아래 " + str(s2.scroll_vertical) + " / " + str(bar.max_value - bar.page))
		ok(s2.get_global_rect().grow(1.0).encloses(v.get_global_rect()), round + ": 판 줄이 보임")
	# 고르는 단추로 다시 채워도 굴린 자리 그대로
	var s3: ScrollContainer = ui.settings.scroll
	var at := s3.scroll_vertical
	var look: Button = ui.settings.find_child("Look_1", true, false)
	ok(look != null, "둘러보는 빠르기 단추")
	if look != null:
		look.pressed.emit()
		await frames(4)
		eq(ui.settings.scroll.scroll_vertical, at, "다시 채워도 굴린 자리")
	# 새로 열면 맨 위부터
	ui.settings.close()
	ui.open_screen("settings")
	await frames(4)
	eq(ui.settings.scroll.scroll_vertical, 0, "새로 열면 맨 위")
	tree.root.size = Vector2i(1920, 1080)
	await _done()
	return true
