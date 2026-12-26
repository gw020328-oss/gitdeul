extends "res://tests/walk_hide_rig.gd"
## 숨는 자리에 들어갈 까닭(modes/walk/walk_hide.gd): 1인칭과 쌍안경, 카메라 자리, 보이는 이웃의 이름과 빈 때의 한 줄, 도감 2초(편안함은 3초 그대로), 밖에서의 안내.


func test_1인칭과_쌍안경() -> bool:
	var w: WalkMode = await _rig()
	var h := _spot(w, "hide")
	var win := _win(h)
	_enter(w, h, win + 0.4)
	_run(w, 4.0)
	var fwd := -w.cam.global_transform.basis.z
	w.set_binoc(true)
	_run(w, 1.5)
	ok(fwd.angle_to(-w.cam.global_transform.basis.z) < 0.06, "눈높이에서 쌍안경을 들어도 시선이 그대로 (%.3f)" % fwd.angle_to(-w.cam.global_transform.basis.z))
	near(w.cam.fov, w.cfg.binoc_fov, 0.2, "쌍안경의 시야")
	w.set_binoc(false)
	_run(w, 0.6)
	near(w.cam.fov, WalkHide.FOV, 0.01, "내리면 눈높이로")
	near(w.pitch, -0.04, 1e-4, "3인칭의 각은 간직함")
	w.set_first_person(true)
	_enter(w, h, win + 0.4)
	_run(w, 4.0)
	eq(w.hide_view.k, 0.0, "1인칭은 저절로 옮기지 않음")
	near(w.yaw, win + 0.4, 1e-6, "1인칭은 저절로 돌지 않음")
	near(w.cam.fov, WalkCfg.FOV, 0.01, "1인칭은 당기지 않음")
	_done(w)
	return true


func test_카메라_자리는_제_창을_씀() -> bool:
	for pair in [["stream", "water_cam"], ["coast", "mud_cam"]]:
		var w: WalkMode = await _rig(pair[0])
		var h := _spot(w, pair[1])
		_enter(w, h, _win(h))
		_run(w, 3.0)
		eq(w.hide, pair[1], "그 자리")
		eq(w.hide_view.k, 0.0, pair[1] + ": 큰 화면은 3인칭 그대로")
		_done(w)
	return true


func test_보이는_이웃과_빈_때의_한_줄() -> bool:
	var w: WalkMode = await _rig()
	var bar := UiWalkBar.new()
	var h := _spot(w, "hide")
	var win := _win(h)
	_enter(w, h, win)
	Game.state.z.field.here = {}
	_run(w, 2.0)
	eq(w.hide_view.marks.size(), 0, "아무도 없음")
	eq(w.hide_view.empty_line, WalkHide.EMPTY_MORNING, "아무도 안 왔으면 아침에")
	eq(bar._status_text(w), WalkHide.EMPTY_MORNING, "상태 한 줄로 보임")
	# 와 있지만 아직 때가 아닌 이웃: 그때를 말함
	var late := ""
	for id in Game.content.sp:
		var sp: Dictionary = Game.content.sp[id]
		if sp.zone == "field" and not Num.truthy(sp.hidden) and "dusk" in sp.dayPart and not "day" in sp.dayPart:
			late = id
	if late != "":
		Game.sim.ensure_here("field", late)
		_run(w, 0.5)
		eq(w.hide_view.empty_line, WalkHide.EMPTY_LATER % "해 질 녘", late + ": 나오는 때를 말함")
	else:
		var here: Dictionary = {}
		for id in Game.content.sp:
			if Game.content.sp[id].zone == "field" and "day" in Game.content.sp[id].dayPart and not Num.truthy(Game.content.sp[id].hidden):
				here = {id: {"cell": "0,0"}}
				break
		Game.state.z.field.here = here
		Game.state.clock = 1.0
		if not "dawn" in Game.content.sp[here.keys()[0]].dayPart:
			_run(w, 0.5)
			eq(w.hide_view.empty_line, WalkHide.EMPTY_LATER % "낮", "나오는 때를 말함")
	# 20m 앞(탐조대 밖에서는 이름이 안 뜨는 거리)의 이웃은 보이고, 옆벽 너머는 뺌
	var far := _stand_in(w, "crane", h + _dir(win) * 20.0)
	var side := _stand_in(w, "wfgoose", h + _dir(win + PI * 0.5) * 6.0)
	_run(w, 0.5)
	var seen: Array = w.hide_view.marks.map(func(m): return m.node)
	ok(far in seen, "창밖 20m의 이웃")
	ok(not side in seen, "벽 너머의 이웃은 뺌")
	eq(w.hide_view.empty_line, "", "이웃이 보이면 한 줄이 사라짐")
	eq(bar._status_text(w), UiWalkBar.HIDE_STATUS.hide, "상태 한 줄은 자리의 말")
	w.pos = h + _dir(win + PI) * 4.0
	_run(w, 0.3)
	eq(w.hide_view.marks.size(), 0, "나가면 이름이 사라짐")
	bar.free()
	_done(w)
	return true


func test_도감은_2초_편안함은_3초() -> bool:
	var w: WalkMode = await _rig()
	var h := _spot(w, "hide")
	var win := _win(h)
	_enter(w, h, win)
	var n := _stand_in(w, "crane", h + _dir(win) * 9.0)
	var r0 := float(Game.state.rec.crane)
	_run(w, WalkCfg.STILL_WATCH + 1.8)
	eq(float(Game.state.rec.crane), r0, "2초 전에는 안 적힘")
	_run(w, 0.4)
	eq(float(Game.state.rec.crane), r0 + 1.0, "탐조대 안에서는 2초 만에 적힘")
	_run(w, 5.0)
	eq(float(Game.state.rec.crane), r0 + 1.0, "하루에 한 이웃 한 단계는 그대로")
	# 적을 것이 없는 이웃을 지켜보는 시간은 안에서도 3초
	Game.state.today.watched.erase("crane")
	Game.state.comfort.crane = 20
	w.watch.reset()
	_run(w, 2.8)
	ok(not Num.truthy(Game.state.today.watched.get("crane")), "2.8초에는 아직")
	_run(w, 0.4)
	ok(Num.truthy(Game.state.today.watched.get("crane")), "3초 지켜보면")
	n.get_parent().free()
	w.look_node = null
	_done(w)
	return true


func test_밖에서_하루_한_번_안내() -> bool:
	var w: WalkMode = await _rig()
	var h := _spot(w, "hide")
	var out := h + _dir(_win(h) + PI) * 6.0
	var said := []
	var cb := func(m: String, _s: String, _n: int): said.append(m)
	Bus.toast.connect(cb)
	var line: String = WalkHide.HINTS.hide[0]
	w.hide_view._hint_day = -1
	w.hide_view._been.clear()
	w.pos = out
	_run(w, 5.0)
	eq(said.count(line), 1, "가까이 가면 한 번")
	_run(w, 20.0)
	eq(said.count(line), 1, "같은 날에는 더 안 뜸")
	Game.state.day = int(Game.state.day) + 1
	_run(w, 1.0)
	eq(said.count(line), 2, "다음 날 한 번 더")
	w.pos = h
	_run(w, 0.5)
	w.pos = out
	Game.state.day = int(Game.state.day) + 1
	_run(w, 5.0)
	eq(said.count(line), 2, "한 번 들어가 봤으면 안 뜸")
	Bus.toast.disconnect(cb)
	_done(w)
	return true
