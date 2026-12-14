extends TestCase
## 바라보는 이웃의 이름 카드와 고르는 규칙(12월 10일 3차 회의).
## 민영: 하얀 고리만 차서 렉인 줄 앎. 준형: 이웃 이름을 모름, 오늘 봤는지 모름, 둘이 겹치면 누구를 보는지 모름.
## 걷는 띠(ui/hud/walk_bar.gd)의 카드에 이름 · 단계, "가만히 바라보는 중"과 차오르는 막대, 오늘 이미 적었는지가 함께 나옴.
## 겹친 이웃은 화면 가운데에 가장 가까운 쪽, 4도 안으로 겹치면 나와 가까운 쪽(WalkWatch.pick). 화면 없이 돎.

const DT := 1.0 / 30.0
const MOVES := ["move_forward", "move_back", "move_left", "move_right", "turn_left", "turn_right", "run"]


## 앞 시험이 눌러 둔 글쇠를 뗌(전체 확인에서 test_ui_intro_typing 이 W 를 누른 채 끝나 몸이 계속 걸었음. 멈춰 서야 차는 바라보기가 0 에 머묾)
func _release() -> void:
	for a in MOVES:
		Input.action_release(a)


func _rig() -> WalkMode:
	_release()
	var main: Node = add_node((load("res://main.tscn") as PackedScene).instantiate())
	main.name = "Main"
	Game.new_game("", "")
	var w: WalkMode = main.get_node("Modes/Walk")
	w.set_process(false)
	Game.set_mode(Game.MODE_WALK)
	await frames(2)
	w.set_process(false)
	w.switch.finish()
	var actors := main.get_node_or_null("Actors")
	if actors != null:
		actors.set_process(false)
	return w


func _done(w: WalkMode) -> void:
	_release()
	Game.set_mode(Game.MODE_TEND)
	w.release_mouse()
	Game.new_game("", "")


func _bar(w: WalkMode) -> UiWalkBar:
	var ui: GameUi = w.get_tree().root.get_node("Main/UI") if w.get_tree().root.has_node("Main/UI") else null
	if ui == null:
		for n in w.get_tree().root.find_children("UI", "", true, false):
			if n is GameUi:
				ui = n
	ui.refresh()
	return ui.walkbar


func _daytime(sp_id: String) -> void:
	var parts: Array = Game.content.sp[sp_id].dayPart
	Game.state.clock = Game.sim.phase_start(String(parts[0])) + 5.0


func _stand_in(w: WalkMode, sp_id: String, p: Vector2) -> Node3D:
	Game.sim.ensure_here("field", sp_id)
	var s := WalkStandIns.new()
	s.top_level = true
	w.add_child(s)
	var n: Node3D = s.add_one(sp_id, p, w.body.ground(p.x, p.y), 0.0)
	# ensure_here 가 세운 진짜 이웃이 딴 곳에서 잡히지 않게 대역만 남김
	for o in w.get_tree().get_nodes_in_group(WalkWatch.ACTOR_GROUP):
		if o != n:
			o.remove_from_group(WalkWatch.ACTOR_GROUP)
	return n


func _open_spot(w: WalkMode, r: float, other: float) -> Array:
	for i in 64:
		var a := TAU * i / 64.0
		var d := Vector2(cos(a), sin(a))
		var p := d * r
		var q := d * other
		if w.body.ok_spot(p.x, p.y) and w.body.ok_spot(q.x, q.y) and w.world.hide_at(p.x, p.y) == "" and w.world.hide_at(q.x, q.y) == "":
			return [p, q]
	return []


func _look_at(w: WalkMode, from: Vector2, to: Vector2) -> void:
	w.pos = from
	var d := (to - from).normalized()
	w.yaw = atan2(-d.x, -d.y)
	w.pitch = -0.05
	w.still_t = 0.0
	w.watch.reset()


func _run(w: WalkMode, sec: float) -> void:
	for i in int(sec / DT):
		w.step(DT)


## 바라보는 쪽에서 deg 도 돌고 dist 떨어진 가짜 이웃
func _fake(sp: String, deg: float, dist: float) -> Dictionary:
	var a := deg_to_rad(deg)
	var f := Vector2(-sin(a), -cos(a)) * dist  # yaw 0 에서 앞은 -z
	return {"x": f.x, "z": f.y, "sp": sp, "move": "walker", "state": "idle", "gone": false, "intruder": false, "guest": false}


func test_겹친_이웃은_가운데에_가까운_쪽() -> bool:
	var wt := WalkWatch.new(WalkCfg.current())
	# 가까이 옆(12도, 3m)과 멀리 가운데(1도, 6m): 가운데 쪽. 예전 규칙(폭 안에서 가장 가까운 이웃)은 옆의 가까운 쪽을 골랐음
	var got: Array = wt.pick([_fake("a", 12.0, 3.0), _fake("b", 1.0, 6.0)], Vector2.ZERO, 0.0, 0.0, false)
	eq(String(got[0].get("sp", "")), "b", "가운데에 가까운 이웃을 고름")
	# 4도 안으로 겹침(2도 6m, 4도 3m): 나와 가까운 쪽
	got = wt.pick([_fake("a", 2.0, 6.0), _fake("b", 4.0, 3.0)], Vector2.ZERO, 0.0, 0.0, false)
	eq(String(got[0].get("sp", "")), "b", "겹치면 나와 가까운 이웃")
	near(float(got[1]), 3.0, 0.01, "고른 이웃까지의 거리")
	# 거리 밖, 날아간 이웃, 불청객은 고르지 않음
	var fly := _fake("c", 0.0, 4.0)
	fly.state = "fly"
	var intr := _fake("d", 0.0, 4.0)
	intr.intruder = true
	got = wt.pick([_fake("a", 0.0, 9.0), fly, intr], Vector2.ZERO, 0.0, 0.0, false)
	ok((got[0] as Dictionary).is_empty(), "거리 밖, 날아간 이웃, 불청객은 고르지 않음")
	return true


func test_이름_카드에_이름과_바라보는_중과_오늘_적음() -> bool:
	var w: WalkMode = await _rig()
	var bar := _bar(w)
	_daytime("crane")
	var sp: Array = _open_spot(w, 4.0, 10.0)
	ok(sp.size() == 2, "설 자리가 있음")
	var crane := _stand_in(w, "crane", sp[1])
	ok(Game.sim.can_record("field", "crane"), "두루미를 적을 수 있음")
	_look_at(w, sp[0], sp[1])
	_run(w, 0.2)  # 아직 가만히 선 지 0.4초가 안 됨
	ok(bar.card.visible, "바라보는 이웃의 카드가 보임")
	eq(bar.card_title.text, "두루미 · 들름", "카드의 이름과 단계")
	eq(bar.card_line.text, "멈춰 서서 바라보면 도감에 '들름'이 적혀요", "아직 안 찼을 때의 말")
	eq(w.look_node, crane, "바라보는 대상의 노드(머리 위 표시)")
	_run(w, 1.5)
	ok(bar.card_line.text.begins_with("가만히 바라보는 중"), "바라보는 중이라는 말 (%s)" % bar.card_line.text)
	ok(bar.card_bar.visible and bar.card_bar.k > 0.2, "막대가 차오름 (%.2f)" % bar.card_bar.k)
	_run(w, 2.5)
	eq(float(Game.state.rec.crane), 1.0, "다 차면 도감에 적힘")
	eq(w.look_mode, "done", "적은 뒤에는 done")
	eq(bar.card_line.text, "오늘 도감에 적었어요", "오늘 적었는지가 카드에 나옴")
	ok(not bar.card_bar.visible, "적은 뒤에는 막대를 감춤")
	# 딴 곳을 보면 카드가 사라짐
	w.yaw += deg_to_rad(90)
	_run(w, 0.2)
	ok(not bar.card.visible, "딴 곳을 보면 카드가 사라짐")
	_done(w)
	return true


func test_적을_것이_없으면_조용히_지켜보기() -> bool:
	var w: WalkMode = await _rig()
	var bar := _bar(w)
	_daytime("crane")
	var sp: Array = _open_spot(w, 4.0, 10.0)
	_stand_in(w, "crane", sp[1])
	Game.state.rec.crane = 1  # 들름을 이미 적음. 머묾은 아직
	ok(not Game.sim.can_record("field", "crane"), "적을 것이 없음")
	_look_at(w, sp[0], sp[1])
	_run(w, 1.5)
	eq(w.look_mode, "watch", "watch")
	eq(bar.card_line.text, "조용히 지켜보는 중", "지켜보는 중이라는 말")
	ok(bar.card_bar.k > 0.2, "지켜보기 막대가 차오름 (%.2f)" % bar.card_bar.k)
	var toasts := []
	var cb := func(msg, _sub, _k): toasts.append(msg)
	Bus.toast.connect(cb)
	_run(w, 2.5)
	Bus.toast.disconnect(cb)
	ok(toasts.has("조용히 지켜봤어요"), "3초 지켜보면 조용히 지켜봤어요")
	eq(bar.card_line.text, "지켜봤어요. 밤사이 조금 더 편안해져요", "지켜본 뒤 무엇이 달라지는지 카드에 나옴")
	# 쌍안경 글: 적을 것이 없으면 "가만히 바라보면 도감에 적혀요"를 붙이지 않음
	w.set_binoc(true)
	bar.refresh()
	eq(bar.status.text, "쌍안경으로 보는 중", "적을 것이 없으면 쌍안경 글이 짧음")
	_done(w)
	return true


func test_편안함이_가득한_이웃은_고리를_채우지_않음() -> bool:
	var w: WalkMode = await _rig()
	var bar := _bar(w)
	_daytime("crane")
	var sp: Array = _open_spot(w, 4.0, 10.0)
	_stand_in(w, "crane", sp[1])
	Game.state.rec.crane = 3
	Game.state.comfort.crane = 100
	_look_at(w, sp[0], sp[1])
	_run(w, 1.5)
	eq(w.look_mode, "calm", "calm")
	eq(w.look_k, 0.0, "고리가 차지 않음")
	ok(not bar.card_bar.visible, "막대도 없음")
	eq(bar.card_line.text, "이미 적은 이웃이에요. 아주 편안히 지내고 있어요", "까닭 한 줄")
	_done(w)
	return true
