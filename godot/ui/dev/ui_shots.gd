extends RefCounted
## 화면 틀(G7)의 그림 찍기 차림. tools/shots/sets.json 의 ui 묶음이 "setup"으로 부름.
## args: layout("pc", "phone"), input("pc", "touch"), notch(폰의 안전 영역 흉내), open(["ai", "news", "settlement"]), paint(칸 몇 개를 바꿈)
## tut(첫 아침의 차례), tut_fc, tut_done6, tut_t, tut_band, tut_recap, tut_face, tut_near, tut_g, tut_learned(장 꼴의 튜토리얼, ui/tutorial)
## fold(아래 띠를 접음), tool(가꾸기 도구를 듦, 칸 id), team(팀 열쇠를 켬), came(아침 띠에 쓸 온 이웃 id 목록), walk_mode(안내의 걷는 방식)
## launch(실행 인자 목록, 예: ["--touch", "--phone"]): 배치를 덮지 않고 실행 스위치(Game.launch_layout)로 고름. 팀원이 명령으로 띄운 것과 같은 길
## paints(여러 칸을 칠함), more(AI 창의 자세히를 엶), long(견본 긴 글), stroke(든 도구로 논 몇 칸을 한 붓에 칠함: 되돌리기 옆의 "이번에 쓴 돈"을 보임)
## land(내 땅을 배우는 예보를 이 찍기에서만 켬: {종 id: [살펴본 날, 온 날]}. 빈 사전이면 아직 배운 것이 없는 판), land_news(그 소식 한 줄이 나온 아침)
## 사람의 설정 파일은 건드리지 않음(UiLayout.override_*, GameUi.test_bars_folded)

const PHONE_INSETS := Rect2(162, 0, 162, 58)
## long: "모름" 뒤 문장 셋과 절충 한 줄을 이 견본 긴 글로(12월 9일 GD-50 영현의 견본). 게임의 글은 그대로이고 찍는 동안만 UiAiPanel.test_more로 넣음
const LONG_SAMPLE := {
	"unknown": [
		"철원 동송읍의 논과 닮았어요. 물을 댄 논이 넓고 둘레에 갈대밭이 있는 곳이에요.",
		"숲이 이렇게 많은 들녘은 기록에 거의 없어서 AI에게 낯설어요.",
		"판단의 출처: 모델이 배운 것이 아니라 문헌 규칙(겨울 철새 서식지 조사)이에요.",
	],
	"tradeoff": "이 변화는 쇠기러기와 큰기러기에게 불리해요. 논이 줄면 겨울에 먹을 낟알이 줄어요.",
}


func shot_setup(main: Node, scene: Dictionary) -> void:
	var a: Dictionary = scene.get("args", {})
	var tree := main.get_tree()
	var game: Node = tree.root.get_node("Game")
	UiLayout.override_kind = str(a.get("layout", "pc"))
	game.launch_layout = ""
	if "launch" in a:
		UiLayout.override_kind = ""
		game.launch_layout = game.layout_from_args(PackedStringArray(a.launch), OS.is_debug_build())
	UiLayout.use_override_insets = bool(a.get("notch", false))
	UiLayout.override_insets = PHONE_INSETS if UiLayout.use_override_insets else Rect2()
	if not Num.truthy(game.state.get("started")) or a.has("land"):
		game.new_game("지킴이", "보호구역")
	game.sim.paused = true
	game.sim.speed = 0
	var ui: GameUi = main.get_node("UI")
	# zones: 네 구역 설정(이 찍기 안에서만)으로 바꾸고 그 구역들을 엶. here: 그 구역에 가 있음
	var zs: Array = a.get("zones", [])
	if zs.size() > 0:
		var r := Release.all_open()
		r.on = true
		game.release = r
		game.sim.release = r
		for zid in zs:
			game.state.z[zid].open = true
			game.state.flags["opened_" + zid] = true
		# 다른 구역으로 가기: 앞 장면이 열어 둔 구역이 남아 있으면 가리키는 곳이 달라짐
		if str(a.get("lesson", "")) == "travel":
			for zid in game.state.z:
				if zid != "field" and not zs.has(zid):
					game.state.z[zid].open = false
	# 장면이 한 과정 안에서 이어 찍히므로 구역을 늘 장면의 구역으로 맞춤
	var here := str(a.get("here", scene.get("zone", "field")))
	if Num.truthy(game.state.z.get(here, {}).get("open")) and game.state.zone != here:
		game.sim.set_zone(here)
	if int(a.get("paint", 0)) > 0:
		game.state.money = 200
		var n := 0
		var keys: Array = game.state.z.field.tiles.keys()
		keys.sort()
		for k in keys:
			if n >= int(a.paint):
				break
			if game.state.z.field.tiles[k] == "paddy":
				if game.sim.apply("field", k, {"t": "tile", "id": "marsh"}).get("ok", false):
					n += 1
	# paints: [[칸 id, 몇 칸], ...] 논을 차례로 그 칸으로 바꿈(기여표의 보통 판: 습지와 물)
	for pk in a.get("paints", []):
		game.state.money = maxf(float(game.state.money), 200.0)
		var pn := 0
		var pkeys: Array = game.state.z.field.tiles.keys()
		pkeys.sort()
		for k in pkeys:
			if pn >= int(pk[1]):
				break
			if game.state.z.field.tiles[k] == "paddy" and game.sim.apply("field", k, {"t": "tile", "id": str(pk[0])}).get("ok", false):
				pn += 1
	# tiles: [[이 땅, 저 땅으로, 몇 칸], ...] 새 판에서 그 땅 곁의 칸부터 바꿈(부르는 길 찾기의 판)
	if "tiles" in a:
		game.new_game("지킴이", "보호구역")
		game.sim.paused = true
	for tk in a.get("tiles", []):
		var bk: Array = game.state.z.field.tiles.keys().filter(func(k): return game.state.z.field.tiles[k] == str(tk[0]))
		bk.sort_custom(func(x, y): return _next_to(game, x, str(tk[1])) > _next_to(game, y, str(tk[1])) or (_next_to(game, x, str(tk[1])) == _next_to(game, y, str(tk[1])) and x < y))
		for i in mini(int(tk[2]), bk.size()):
			game.state.money = 200.0
			game.sim.apply("field", bk[i], {"t": "tile", "id": str(tk[1])})
	# land: 성격은 0으로 두고 증거만 넣음. 다른 장면에는 남지 않게 늘 새로 맞춤
	LandLearn.test_on = 1 if a.has("land") else -1
	game.state.erase(LandLearn.KEY)
	if a.has("land"):
		LandLearn.ensure(game.state, game.content, 0)
		var lv: Dictionary = game.sim.levels(here)
		for sid in a.land:
			var ev := {"n": [0, 0, 0], "k": [0, 0, 0]}
			ev.n[int(lv[sid])] = int(a.land[sid][0])
			ev.k[int(lv[sid])] = int(a.land[sid][1])
			game.state.land.ev[sid] = ev
		if bool(a.get("land_news", false)):
			game.state.today.news = game.sim.make_news()
	GameUi.test_bars_folded = 1 if bool(a.get("fold", false)) else 0
	Game.test_team_key = 1 if bool(a.get("team", false)) else 0
	if bool(a.get("team", false)):
		game.release.team_tools = true
	UiAiPanel.test_more = LONG_SAMPLE if bool(a.get("long", false)) else {}
	if "tool" in a and ui.tend_node() != null:
		ui.tend_node().set_tool_dict({"t": "tile", "id": str(a.tool)})
		if int(a.get("stroke", 0)) > 0:
			var t = ui.tend_node()
			game.state.money = maxf(float(game.state.money), 60.0)
			t._begin_stroke()
			var keys: Array = game.state.z[here].tiles.keys()
			keys.sort()
			var k := 0
			for key in keys:
				if k >= int(a.stroke):
					break
				if game.state.z[here].tiles[key] == "paddy" and t.use_cell(key).get("ok", false):
					k += 1
			t._end_stroke()
	game._set_input_kind(str(a.get("input", "pc")))
	if "tab" in a:
		ui.state.tab = str(a.tab)
	# seen: 그 이웃을 오늘 한 번 적음(오늘 온 이웃 줄의 눈 기호를 보일 때)
	for sid in a.get("seen", []):
		game.sim.record(str(sid))
	var opens: Array = a.get("open", [])
	ui.state.ai_open = "ai" in opens
	ui.state.news_open = "news" in opens
	if "pick" in a:
		ui.state.sel_sp = str(a.pick)
	ui.state.ai_more = bool(a.get("more", false))
	ui.relayout()
	await tree.process_frame
	if "pick" in a:
		ui.refresh()
		for i in 120:
			if ui.ai.find_child("Busy", true, false) == null:
				break
			await tree.process_frame
	# plan: 길잡이. "before" 단추가 있는 예보, "after" 길잡이를 시작함(plan_paint 만큼 짚은 칸을 누름. 다 누르면 "다 됐어요"에서 멈춤).
	# 길이 없는 때는 money 를 적게 주면 됨(진짜 답). money 로 가진 돈을 맞춤
	if "plan" in a and "pick" in a:
		if "money" in a:
			game.state.money = float(a.money)
		game.state.erase("guide")
		if "steps" in a:
			game.state.guide = {"n": int(a.steps)}
		ui.ai.drop_plan()
		ui.refresh()
		if str(a.plan) != "before":
			ui.ai._ask_plan(str(game.state.zone), str(a.pick))
			for i in 900:
				await tree.process_frame
				if ui.ai._plan.res != null:
					break
			ui.guide.set_process(false)
			for i in int(a.get("plan_paint", 0)) if ui.ai._plan.get("steps") != null else 0:
				var open: Array = ui.ai._plan.steps.open_slots()
				if open.is_empty():
					break
				var t = ui.tend_node()
				t._tap_plan(t.cell_screen_pos(open[0].cell))
				for j in 6:
					await tree.process_frame
		await tree.process_frame
	if "settlement" in opens:
		ui.open_settlement(true)
	# basis: AI 판단의 근거 창을 엶(고른 이웃 pick 의 근거. 3차 회의 민영)
	if bool(a.get("basis", false)):
		ui.ai.open_basis(str(a.get("pick", "")))
		for i in 4:
			await tree.process_frame
	# 남은 창(G11): screen 은 intro, names, dex, settings, year_end. tut 는 첫 아침의 차례
	var scr := str(a.get("screen", ""))
	UiTutorial.test_walk_mode = str(a.get("walk_mode", ""))
	if int(a.get("tut", 0)) > 0:
		# tut_fc: 예보 장의 걸음(0~3. 칸 둘과 볏짚을 마친 판으로). tut_done6: 칸 둘을 바꾼 판(볏짚 차례). tut_t: 차례에 든 뒤의 초(귀띔)
		# tut_band: 장 제목 띠를 띄움. tut_recap: 정리 한 장을 엶
		var fc := int(a.get("tut_fc", -1))
		var tiles := float(game.state.get("tally", {}).get("tiles", 0))
		var painted := fc >= 0 or bool(a.get("tut_done6", false))
		game.state.tut = {"done": false, "step": int(a.tut), "day0": game.state.day, "year0": game.state.year, "t0": tiles - 2.0 if painted else tiles, "straw": "left" if fc >= 0 else "", "ai": false, "fc": fc, "dex": 0, "g": {}}
		# tut_g: 이미 배운 기호의 열쇠 목록, tut_learned: 기호를 모두 배운 판(기호 카드 없이 안내 줄만)
		for gk in a.get("tut_g", []):
			game.state.tut.g = game.state.tut.get("g", {})
			game.state.tut.g[str(gk)] = 1
		if bool(a.get("tut_learned", false)):
			game.state.tut.g = {}
			for g in UiTutorialWords.GLYPHS:
				game.state.tut.g[str(g.key)] = 1
		ui.tutorial._enter(int(a.tut))
		ui.tutorial.t = float(a.get("tut_t", 0.0))
		# tut_face: 지킴이가 쇠기러기 논(땅 위의 고리) 쪽을 봄
		var tw = ui.walk_node()
		if bool(a.get("tut_face", false)) and tw != null:
			var tv: Vector2 = ui.tutorial._goose_spot() - tw.pos
			# tut_near: 논 가까이(땅 단위 둘 반)에 세움
			if bool(a.get("tut_near", false)):
				tw.pos = ui.tutorial._goose_spot() - tv.normalized() * 2.5 * UiTutorial.U
				tv = ui.tutorial._goose_spot() - tw.pos
			tw.yaw = atan2(-tv.x, -tv.y)
		ui.state.tut_band = 0 if bool(a.get("tut_band", false)) else ui.tutorial.chapter()
		ui.tutorial.frame(0.1)
		if bool(a.get("tut_band", false)):
			ui.tutorial._band_t = 1.0e6   # 찍는 동안 띠가 걷히지 않게
		if bool(a.get("tut_recap", false)):
			ui.tutorial.recap.open()
	else:
		game.state.tut.done = true
		ui.tutorial.say("")
	# lesson: 해 보기 하나를 띄움(lesson_k: 굳은 걸음 수). 그 해 보기가 뜨는 자리와 판으로 맞춤. 장면이 이어 찍히므로 앞의 것을 먼저 거둠
	ui.lessons.drop()
	game.state.erase("les")
	if a.has("lesson"):
		await _lesson(ui, game, tree, str(a.lesson), int(a.get("lesson_k", 0)))
	match scr:
		"lesson_list":
			# 몇 가지를 해 본 판. 고른 줄은 lesson_sel
			game.state.z[game.state.zone].guest = null
			game.state.names.clear()
			game.state.comfort.clear()
			for k in ["photo", "binoc", "care", "home", "hint", "trace", "watch"]:
				ui.lessons._put("done", k)
			ui.open_lessons()
			ui.lesson_list.sel = str(a.get("lesson_sel", ""))
			ui.lesson_list.rebuild()
			for i in 3:
				await tree.process_frame
			ui.lesson_list.scroll.scroll_vertical = int(a.get("lesson_scroll", 0))
		"intro":
			ui.intro.show_intro()
		"names":
			ui.intro.step = "names"
			ui.intro.open()
		"dex":
			_rec_to(game, 2)
			# dex_sp: 그 이웃을 두 단계까지 적고 집어 엶(긴 이름 보기, GD-15). park: 보호구역 이름
			var dsp := str(a.get("dex_sp", "wfgoose"))
			if a.has("park"):
				game.state.park = str(a.park)
			while float(game.state.rec.get(dsp, 0)) < 2:
				game.sim.record(dsp)
			ui.dex.open_dex(dsp)
		"settings":
			ui.settings.open()
			if bool(a.get("team", false)):
				# 팀 도구와 판 줄은 창의 맨 아래
				await tree.process_frame
				await tree.process_frame
				ui.settings.scroll.scroll_vertical = 100000
		"look":
			# 주인공 꾸미기 창(GD-67): 설정의 "주인공 꾸미기" 단추와 같은 길로 엶
			ui.settings.open_look()
		"credits":
			ui.credits.open()
		"ending":
			ui.ending.show_done("field")
		"map":
			# recs: 이웃마다 도감 단계를 그만큼 적음(열쇠 줄의 남은 단계를 보일 때). map_page: 그 차례의 카드로 넘김
			for sid in a.get("recs", {}):
				while float(game.state.rec.get(sid, 0)) < float(a.recs[sid]):
					game.sim.record(str(sid))
			ui.open_map()
			if "map_page" in a:
				await tree.process_frame
				ui.map.pager.go_to(int(a.map_page), false)
		"zone_open":
			ui.zone_open.show_open("stream", "crane")
		"name":
			ui.name_spot.ask({"sp": "crane", "name": {"suggest": "두루미 쉼터"}})
		"year_end":
			_rec_to(game, 1)
			# year: "grown"은 한 해 가꾼 판(한 바퀴 넓히고 꾸밈까지), "nofirst"는 거기서 처음 모습이 없는 옛 저장
			if "year" in a:
				_grow_year(game)
				if str(a.year) == "nofirst":
					game.state.first.erase(game.state.zone)
			ui.year_end.show_summary(game.sim.year_summary())
			if "year" in a:
				while not ZoneShot.busy and ui.year_end._pics.is_empty():
					await tree.process_frame
				while ZoneShot.busy:
					await tree.process_frame
				print("YEAR_PAIR build_ms=%.0f pics=%d" % [ZoneShot.pair_ms, ui.year_end._pics.size()])
	if scr == "" and int(a.get("tut", 0)) == 0 and not a.has("lesson"):
		# 아침 띠: 실제 놀이와 같은 머리글(GameUi.morning_head)을 오늘 그 구역에 온 이웃(오늘의 소식 칸과 같은 자료)으로 지음
		var came: Array = a.get("came", game.state.today.get("came", {}).get(str(game.state.zone), []))
		if not ui.guide.visible:
			ui.toasts.push(Num.js_str(game.state.day) + "일째 아침 · " + ui.morning_head(came), "", 60000, "morning")
	await tree.process_frame
	if ui.tutorial.visible:
		ui.tutorial._place()
	# ai_scroll: AI 창의 굴림을 그만큼 내림(폰에서 펼친 줄 아래의 막대를 보일 때. 손으로 굴린 것과 같음)
	if "ai_scroll" in a:
		for i in 4:
			await tree.process_frame
		var y := int(a.ai_scroll)
		# "detail"이면 기여표 자세히의 위가 창 위에 오게
		var d: Control = ui.ai.find_child("ContribDetail", true, false)
		if str(a.ai_scroll) == "detail" and d != null:
			y = int(d.get_global_rect().position.y - ui.ai.rows_box.get_global_rect().position.y) - int(ui.ai.m.gap) * 4
		ui.ai.scroll.scroll_vertical = y
		await tree.process_frame


## 그 칸 곁에 있는 그 땅의 수
func _next_to(game: Node, k: String, land: String) -> int:
	return Hex.neighbors(k).filter(func(o): return game.state.z.field.tiles.get(o, "") == land).size()


func _lesson(ui: GameUi, game: Node, tree: SceneTree, key: String, k: int) -> void:
	var w = ui.walk_node()
	var room = tree.get_first_node_in_group("room_root")
	var Z: Dictionary = game.state.z[game.state.zone]
	game.state.money = maxf(60.0, float(game.state.money))
	# 게임의 시계도 낮으로(새벽이면 낮에만 나오는 쇠기러기가 숨음). 앞 장면에서 만든 손님은 보냄
	game.state.clock = game.sim.phase_start("day") + 1.0
	game.sim.reset_phase()
	Z.guest = null
	Z.intruder = null
	ui.toasts.drop_kind("morning")
	# 놀이에서처럼 해 보기가 짚는 것은 알림이 겹치지 않게
	UiLessons.on_in_tests = true
	ui.lessons.begin(key, true)
	var face := func(p: Vector2, d: float):
		w.pos = p + (w.pos - p).normalized() * d
		w.yaw = atan2(-(p.x - w.pos.x), -(p.y - w.pos.y))
	match key:
		"trash":
			var f := Vector2(-sin(w.yaw), -cos(w.yaw))
			var p: Vector2 = (w.pos + f * 5.0) / UiTutorial.U
			Z.trash = [{"x": p.x, "z": p.y}]
			Bus.objects.emit()
		"hide":
			face.call(ui.lessons._hide_at(INF), 7.0)
			if k > 0:
				w.pos = ui.lessons._hide_at(INF)
				w.hide = "hide"
		"photo", "binoc", "watch", "stage", "name":
			# 며칠 뒤의 판: 바라볼 이웃이 앞에 서 있음. 들름까지 적음(watch), 머물기 시작함(stage), 깃듦(name)
			if key in ["watch", "stage", "name"]:
				var c: float = {"watch": 30.0, "stage": 55.0, "name": 100.0}[key]
				_grown(game, "wfgoose", 2 if key == "name" else 1, c)
			if key == "stage" and k > 0:
				_grown(game, "wfgoose", 1, 55.0)
				game.sim.record("wfgoose")
				ui.toasts.drop_kind("rec")
			if (key == "photo" and k > 0) or (key == "watch" and k > 0):
				w.set_cam(key == "photo")
				w.set_binoc(key == "watch")
		"invite":
			_grown(game, "wfgoose", 1, 30.0)
		"trace":
			var f := Vector2(-sin(w.yaw), -cos(w.yaw))
			var p: Vector2 = (w.pos + f * (2.4 if k == 1 else 5.0)) / UiTutorial.U
			Z.traces = [{"sp": "crane", "type": "passed", "what": "footprint", "cell": WorldHex.at_k(p.x, p.y), "x": p.x, "z": p.y, "found": k > 1}]
			game.state.erase("survey")
			if k > 1:
				Survey.add(game.state, Z.traces[0], str(game.state.zone))
				face.call(ui.lessons._box_at(), 7.0)
			if k > 2:
				w.pos = ui.lessons._box_at()
				w.hide = "hide"
				w.yaw = atan2(w.pos.x, w.pos.y)   # 창 쪽(판의 가운데)
			Bus.objects.emit()
		"water_cam", "tree_hide", "mud_cam":
			# 그 자리에서 조금 떨어져 바라봄. 1이면 그 자리에 섬(tree_hide 는 쌍안경을 들기 전)
			var at: Vector2 = ui.lessons._cam_at(key)
			face.call(at, 6.0 if k < 1 else 0.0)
			if k > 0:
				w.pos = at
				w.hide = key
				w.yaw = atan2(at.x, at.y)
		"hidden":
			var hid := {"stream": "otter", "forest": "badger"}[str(game.state.zone)] as String
			Z.here[hid] = {"cell": "0,0"}
			game.state.met[hid] = true
			var f := Vector2(-sin(w.yaw), -cos(w.yaw))
			var p: Vector2 = (w.pos + f * (2.4 if k == 1 else 5.0)) / UiTutorial.U
			Z.traces = [{"sp": hid, "type": "hidden", "what": game.content.sp[hid].traces[0], "cell": WorldHex.at_k(p.x, p.y), "x": p.x, "z": p.y, "found": false}]
			game.state.rec[hid] = 0
			Bus.objects.emit()
		"time":
			Z.here["flyingsquirrel"] = {"cell": "0,0"}
			game.state.met["flyingsquirrel"] = true
			game.state.clock = game.sim.phase_start("dusk") + (-60.0 if k < 1 else 1.0)
			game.sim.reset_phase()
		"intruder":
			game.state.day = 6
			Z.intruder = {"id": {"stream": "bass", "forest": "sika", "coast": "spartina"}[str(game.state.zone)], "days": 1}
			Bus.actors.emit()
		"tide":
			# 첫날 한낮은 썰물
			game.state.day = 1
			game.state.clock = 0.4 * float(game.cfg.dayLen)
		"bankgrass", "nestbox", "channelopen":
			ui.state.tab = "care" if k > 0 else "tile"
			ui.state.ai_open = false
			if k > 1:
				ui.tend_node().set_tool_dict({"t": "item", "id": key})
		"travel":
			game.state.day = 6
		"guest":
			game.state.day = 6
			Z.guest = {"state": "waiting"}
			game.state.today.guest = {}
		"home", "wall":
			RoomPhotos.set_source(RoomPhotos.fake(3))
			var d := RoomRules.door_spot(game.state)
			w.pos = Vector2(d.x, d.z)
			w.yaw = float(d.yaw)
			if key == "wall" or k > 0:
				room.enter_now()
		"plan":
			ui.state.ai_open = true
			ui.ai._plan = {"key": "", "busy": false, "res": null}
			ui.state.sel_sp = ui.lessons._plan_sp()
			ui.refresh()
			for i in 600:
				await tree.process_frame
				if ui.lessons._plan_part("PlanGo") != null:
					break
		"guard":
			# 어려운 발길 이웃을 적어 푯말과 가림막이 열린 판. lesson_k 1은 돌봄을 연 때, 2는 푯말을 든 때, 3은 놓은 뒤
			game.state.flags.careOpen = true
			ui.state.tab = "care" if k > 0 else "tile"
			ui.state.ai_open = false
			if k == 2:
				ui.tend_node().set_tool_dict({"t": "item", "id": "sign"})
		"hint":
			ui.state.ai_open = true
			for sp in ui.lessons._hint_list():
				ui.state.sel_sp = sp
				ui.refresh()
				for i in 600:
					await tree.process_frame
					if not bool(ui.ai._exp.busy):
						break
				ui.refresh()
				if ui.lessons._hint_chip() != null:
					break
		"undo":
			var t = ui.tend_node()
			t.ask_here = false
			t.set_tool_dict({"t": "tile", "id": "marsh"})
			for c in Z.tiles:
				if Z.tiles[c] == "paddy":
					t._begin_stroke()
					t.use_cell(c)
					t._end_stroke()
					break
		"care", "decor":
			ui.state.tab = key
			if key == "care" and k < 0:
				ui.tend_node().set_tool_dict({"t": "item", "id": "watergate"})
		"news":
			game.state.day = 2
			ui.state.news_open = k > 0
	ui.refresh()
	await tree.process_frame
	ui.lessons.begin(key, true)
	# 굳지 않는 걸음(그 자리에 서 있음, 도구를 듦)은 판의 모습에서 저절로 드러남
	var soft := key in ["travel", "water_cam", "tree_hide", "mud_cam", "bankgrass", "nestbox", "channelopen"]
	ui.lessons._les_w().k = 0 if soft else (mini(maxi(0, k), 1) if key == "stage" else maxi(0, k))
	if key == "plan" and k > 2:
		# 길이 없다는 답과 그때의 한 줄
		var sid := str(ui.state.sel_sp)
		ui.ai._plan = {"key": ui.ai._plan_key("field", sid, game.rules.counts("field")), "busy": false, "res": {"ok": false, "reason": "money", "lack": 2.0}}
		ui.lessons.ev = {"planned_ok": false}
		ui.lessons._plan_was = ui.ai._plan.res
		ui.lessons._les_w().k = 3
		ui.ai.refresh()
	if key == "hidden" and k > 1:
		game.state.rec[ui.lessons._goal()] = 1
		Z.traces = []
		Bus.objects.emit()
	if key == "travel" and k > 0:
		ui.open_map()
		for i in 6:
			await tree.process_frame
		if k > 1:
			ui.map.pager.go_to(1)
			for i in 40:
				await tree.process_frame
		ui.tutorial.frame(0.1)
		for i in 4:
			await tree.process_frame
	if key == "invite" or (key == "stage" and k == 2):
		ui.dex.open_dex("wfgoose")
		for i in 4:
			await tree.process_frame
		ui.tutorial.frame(0.1)
		for i in 4:
			await tree.process_frame
	if key == "photo" and k == 2:
		for i in 4:
			await tree.process_frame
		# 찍은 사진의 카드 곁에서 별의 뜻을 말하는 걸음
		tree.root.get_node("Main/Photo")._show_card({"sp": "wfgoose", "st": 2, "tip": "조금 더 가까이 가 봐요.", "kept": {}}, null)
	if key in ["photo", "binoc", "watch", "stage", "name"]:
		_stand_neighbours(game, tree, w, 11.0 if key == "binoc" or (key == "watch" and k > 0) else 4.8)
	for i in 4:
		await tree.process_frame
	ui.tutorial.frame(0.1)
	UiLessons.on_in_tests = false


## 걷는 이의 앞 far 미터에 쇠기러기 셋을 세움(하루의 규칙과 상관없이 그림에만). 앞 장면의 것은 치움
func _stand_neighbours(game: Node, tree: SceneTree, w: Node, far: float) -> void:
	var actors: ActorsRoot = tree.root.get_node("Main/Actors")
	for a in actors.list.duplicate():
		if a.has_meta("shot"):
			actors.list.erase(a)
			a.queue_free()
	game.state.met["wfgoose"] = true
	var f := Vector2(-sin(w.yaw), -cos(w.yaw))
	var r := Vector2(cos(w.yaw), -sin(w.yaw))
	for i in 3:
		var p: Vector2 = w.pos + f * (far + [0.0, 1.0, 0.4][i]) + r * [0.4, -1.1, 1.9][i]
		var a := actors.spawn_one("wfgoose", "bird", "ground", "0,0", i, 1)
		a.set_meta("shot", true)
		for q in ["p", "home", "spot", "tgt"]:
			a.set(q, p)
		a.yaw = w.yaw + [1.2, -1.4, 0.7][i]
		a.state = "feed"
		a.place()
	actors.set_process(false)


## 며칠 지난 판: 그 이웃이 낮에 와 있고 앞선 날에 k단계까지 적었음
func _grown(game: Node, id: String, k: int, comfort: float) -> void:
	var s: Dictionary = game.state
	s.day = 6
	var Z: Dictionary = s.z[s.zone]
	if not Z.here.has(id):
		Z.here[id] = {"cell": "0,0"}
	Z.here[id].erase("away")
	s.met[id] = true
	s.rec[id] = k
	s.comfort[id] = comfort
	s.names.erase(id)
	s.recInfo[id] = range(1, k + 1).map(func(i): return {"k": i, "year": 1, "day": i + 1, "why": "논이 넓어 낟알이 많아요", "land": "논 14"})
	s.today.recToday = {}
	s.today.watched = {}


## 쇠기러기를 도감에 k단계까지 적음(장면마다 같은 그림이 나오게, 이미 적었으면 더 적지 않음)
func _rec_to(game: Node, k: int) -> void:
	while float(game.state.rec.get("wfgoose", 0)) < k:
		game.sim.record("wfgoose")


## 한 해 가꾼 들녘: 한 바퀴 넓히고, 물과 습지를 한쪽에 모으고, 꾸밈 몇 개
func _grow_year(game: Node) -> void:
	var zid := str(game.state.zone)
	game.state.money = 5000.0
	game.sim.expand(zid)
	var Z: Dictionary = game.state.z[zid]
	var keys: Array = Z.tiles.keys()
	keys.sort_custom(func(x, y): return Hex.center_k(x).distance_squared_to(Vector2(1.5, 1.5)) < Hex.center_k(y).distance_squared_to(Vector2(1.5, 1.5)))
	var n := 0
	for k in keys:
		if not Z.tiles[k] in ["paddy", "grass"]:
			continue
		var id := "water" if n < 5 else ("marsh" if n < 12 else ("reed" if n < 15 else ""))
		if id == "":
			break
		game.state.money = 5000.0
		if game.sim.apply(zid, k, {"t": "tile", "id": id}).get("ok", false):
			n += 1
	var dec := ["ricestack", "fence", "bench", "perch", "ricestack", "fence"]
	for k in keys:
		if dec.is_empty():
			break
		var def: Dictionary = game.content.zone(zid).get("decorBy", {}).get(dec[0], {})
		if not Z.decor.has(k) and Z.tiles[k] in ["paddy", "grass"] and (Z.tiles[k] in def.placeOn or "*" in def.placeOn):
			Z.decor[k] = dec.pop_front()
	Bus.land.emit(zid, PackedStringArray(), true)
