class_name LessonCase
extends TestCase
## 해 보기 시험의 바탕(test_ui_tutorial_lessons.gd, test_ui_tutorial_lessons_day.gd): 하나마다 처음 마주칠 때 뜨고, 하면 끝나고, 미루면 사라져 목록에 남고, 목록에서 다시 할 수 있고,
## 저장했다 열어도 이어짐. 옛 저장(1.0, 1.1.0)도 그대로 열림. 장면은 손으로 넘김(tutorial.frame)

const DT := 0.1

var main: Node
var ui: GameUi
var w: WalkMode
var tend: Node
var L: UiLessons


func _boot(input: String = "") -> void:
	UiLessons.on_in_tests = true
	UiLayout.override_kind = UiLayout.PHONE
	GameUi.test_bars_folded = 0
	main = add_node((load("res://main.tscn") as PackedScene).instantiate())
	await frames(2)
	ui = main.get_node("UI")
	L = ui.lessons
	Game._set_input_kind(input if input != "" else Game.INPUT_TOUCH)
	Game.new_game("", "")
	Game.state.tut = {"done": true, "step": 0}
	Game.state.clock = Game.sim.phase_start("day") + 1.0
	Game.sim.reset_phase()
	Game.set_mode(Game.MODE_WALK)
	await frames(2)
	w = main.get_node("Modes/Walk")
	tend = main.get_node("Modes/Tend")
	w.switch.finish()
	Game.sim.paused = true
	main.get_node("Actors").set_process(false)
	w.set_process(false)
	_away()
	ui.tutorial.set_process(false)
	L.gap = 0.0


## 이 시험이 보지 않는 해 보기는 해 본 것으로(하나만 봄)
func _only(key: String) -> void:
	for k in L.keys():
		if k != key:
			L._put("done", k)
		elif L._les().get("done") is Dictionary:
			L._les().done.erase(k)
	Game.state.tut = {"done": true, "step": 0}


## 다른 것(폐비닐, 이웃)에서 떨어진 자리
func _away() -> void:
	_z().trash = []
	_z().traces = []


func _z() -> Dictionary:
	return Game.state.z[Game.state.zone]


func _end() -> void:
	UiLessons.on_in_tests = false
	UiLayout.override_kind = ""
	GameUi.test_bars_folded = -1
	RoomPhotos.set_source(null)
	Game._set_input_kind(Game.INPUT_PC)
	Game.sim.clock_max = -1.0
	Game.sim.paused = false
	Game.sim.speed = 1.0
	main.queue_free()
	await frames(2)


func _go(sec: float) -> void:
	for i in int(ceil(sec / DT)):
		ui.tutorial.frame(DT)


func _said() -> String:
	return ui.tutorial.said() if ui.tutorial.visible else ""


func _line(key: String, k: String, i: int = 1) -> String:
	var a: Array = UiTutorialWords.LESSONS[key].lines[k]
	return str(a[mini(i, a.size() - 1)])


## 끝난 뒤: 해 본 것으로 적히고 한 줄이 잠깐 떴다 사라지고, 다시 저절로 뜨지 않음
func _finished(key: String) -> void:
	eq(L.now(), "", key + ": 끝남")
	ok(L.done(key), key + ": 해 본 것으로 적힘")
	eq(_said(), UiTutorialWords.LESSON_DONE, key + ": 끝났다는 한 줄")
	_go(4.0)
	eq(_said(), "", key + ": 한 줄이 사라짐")
	L.gap = 0.0
	_go(2.0)
	ok(L.now() != key, key + ": 다시 저절로 뜨지 않음")


## 뜬 뒤: 나중에로 사라지고 목록에 안 해 본 것으로 남고, 저절로 다시 안 뜨고, 목록에서 다시 시작함
func _putting_off(key: String, again: String = "") -> void:
	eq(L.now(), key, key + ": 떴음")
	eq(ui.tutorial.skip_btn.text, UiTutorialWords.LESSON_LATER, key + ": 나중에 단추")
	ui.tutorial.skip_btn.pressed.emit()
	eq(_said(), "", key + ": 나중에로 사라짐")
	ok(not L.tried(key), key + ": 안 해 본 것으로 남음")
	L.gap = 0.0
	_go(2.0)
	eq(L.now(), "", key + ": 미룬 것은 저절로 다시 안 뜸")
	await _from_list(key, false)
	# 저장했다 열어도 이어짐: 같은 글로 바꿔 끼움
	var said := _said()
	_reopen()
	_go(0.2)
	eq(L.now(), key, key + ": 저장을 다시 열어도 하던 것")
	eq(_said(), said if again == "" else again, key + ": 같은 걸음의 말")


func _from_list(key: String, was: bool) -> void:
	ui.open_lessons()
	ok(ui.lesson_list.visible, key + ": 목록이 열림")
	var r := ui.lesson_list.find_child("Row_" + key, true, false)
	ok(r != null, key + ": 목록에 있음")
	ok(r.find_child("Tried" if was else "NotYet", true, false) != null, key + ": 해 봤는지 표시")
	(r.find_child("Pick", true, false) as Button).pressed.emit()
	r = ui.lesson_list.body.find_child("Row_" + key, true, false)
	var go := r.find_child("Go", true, false) as Button
	ok(go != null, key + ": 해 보기 단추")
	if go != null:
		eq(go.text, UiTutorialWords.LIST_AGAIN if was else UiTutorialWords.LIST_GO, key + ": 단추의 말")
		go.pressed.emit()
	ok(not ui.modal_open(), key + ": 목록이 닫힘")
	_go(0.1)
	eq(L.now(), key, key + ": 목록에서 시작함")
	await frames(1)


func _hit_btn(text: String) -> void:
	eq(ui.tutorial.act_btn.text, text, "읽고 누르는 단추")
	ok(ui.tutorial.act_btn.visible, "단추가 보임")
	ui.tutorial.act_btn.pressed.emit()
	_go(0.1)


func _stand(p: Vector2, off: float) -> void:
	w.pos = p + Vector2(0, off)
	w.yaw = 0.0


## 가짜 이웃 하나(그룹 actors)를 앞쪽 d 미터에
func _bird(d: float) -> Node3D:
	for a in tree.get_nodes_in_group("actors"):
		a.gone = true
	var a := FakeBird.new()
	main.add_child(a)
	a.add_to_group("actors")
	var f := Vector2(-sin(w.yaw), -cos(w.yaw))
	a.global_position = Vector3(w.pos.x + f.x * d, 0, w.pos.y + f.y * d)
	return a


class FakeBird:
	extends Node3D
	var sp := "wfgoose"
	var move := "ground"
	var gone := false
	var state := "idle"


## 다른 구역을 열고 그리로 감(덮는 막 없이). 땅도 그 구역으로 지음
func _zone_to(zid: String) -> void:
	Game.sim.team_open(zid)
	Game.set_mode(Game.MODE_TEND)
	Game.sim.set_zone(zid)
	main.get_node("World").build(zid)
	Game.set_mode(Game.MODE_WALK)
	await frames(2)
	w.switch.finish()
	w.set_process(false)
	ui.tutorial.set_process(false)
	_away()
	_z().here = {}
	_go(0.1)
	L.gap = 0.0


func _tend_mode() -> void:
	Game.set_mode(Game.MODE_TEND)
	await frames(2)
	ui.tutorial.set_process(false)


func _use(tool: Dictionary, on: Array) -> void:
	tend.set_tool_dict(tool)
	tend.ask_here = false
	for k in _z().tiles:
		if on.is_empty() or _z().tiles[k] in on:
			tend._begin_stroke()
			var r: Dictionary = tend.use_cell(k)
			tend._end_stroke()
			if r.get("ok", false):
				return
	ok(false, "쓸 칸이 없음 " + str(tool))


## 저장 글로 썼다가 읽음(Store.load 와 같은 길). 하던 판의 자료가 새 것으로 바뀜
func _reopen(change: Callable = Callable()) -> void:
	var was := Game.state
	var d: Dictionary = Num.parse_json(Game.store.to_text(), true)
	if change.is_valid():
		change.call(d)
	Game.store.S = Game.store.patch(d)
	ok(not is_same(was, Game.state), "저장을 새로 읽음")
