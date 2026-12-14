extends TestCase
## GD-64: 가꾸는 화면에서 도감에 적은 이웃이 앉은 칸에 작은 표시(3차 회의 영현 5번, 준형 들녘 3번).
## 안 적은 이웃은 표시하지 않음. 이웃이 비키거나 자리를 옮기면 표시도 바뀜. 묻기는 그대로.

var game: Node
var main: Node
var ui: GameUi
var tend: Node
var _size0: Vector2i


func _boot() -> void:
	game = tree.root.get_node("Game")
	_size0 = tree.root.size
	UiLayout.override_kind = UiLayout.PC
	main = add_node((load("res://main.tscn") as PackedScene).instantiate())
	ui = main.get_node("UI")
	tend = main.get_node("Modes/Tend")
	await frames(2)
	game.new_game()
	game.set_mode(Game.MODE_TEND)
	tree.root.size = Vector2i(1920, 1080)
	ui.relayout()
	game.state.money = 100.0
	tend.undo.clear()
	tend.set_tool("")
	tend._touch_zoom_set = true
	await frames(2)


func _done() -> void:
	tend.set_tool("")
	UiLayout.override_kind = ""
	tree.root.size = _size0
	game.sim.paused = false


func _Z() -> Dictionary:
	return game.state.z.field


## 논 칸 둘을 골라 줌
func _paddies() -> Array:
	var out := []
	for k in _Z().tiles.keys():
		if _Z().tiles[k] == "paddy":
			out.append(k)
			if out.size() == 2:
				break
	return out


func test_적은_이웃만_표시() -> bool:
	await _boot()
	var ks := _paddies()
	_Z().here.clear()
	_Z().here["crane"] = {"cell": ks[0]}
	game.state.rec["crane"] = 0
	game.state.met["crane"] = true
	Bus.actors.emit()
	await frames(1)
	eq(tend.marks.here_keys, [], "와 있기만 한(met) 이웃은 표시 안 함")
	ok(tend.marks.get_node("Here").mesh == null, "그릴 것 없음")
	game.state.rec["crane"] = 1
	Bus.actors.emit()
	await frames(1)
	eq(tend.marks.here_keys, [ks[0]], "도감에 적으면 앉은 칸에 표시")
	ok(tend.marks.get_node("Here").mesh != null, "표시를 그림")
	_done()
	return true


func test_자리를_옮기거나_비키면_따라_바뀜() -> bool:
	await _boot()
	var ks := _paddies()
	_Z().here.clear()
	_Z().here["crane"] = {"cell": ks[0]}
	game.state.rec["crane"] = 1
	Bus.actors.emit()
	await frames(1)
	eq(tend.marks.here_keys, [ks[0]], "처음 자리")
	_Z().here["crane"] = {"cell": ks[1]}
	Bus.morning.emit()
	await frames(1)
	eq(tend.marks.here_keys, [ks[1]], "옮긴 자리로 따라감")
	# 묻기는 그대로 뜨고, 바꾸기를 고르면 이웃이 비켜 표시가 사라짐
	tend.set_tool("marsh")
	tend._begin_stroke()
	var r: Dictionary = tend.use_cell(ks[1])
	tend._end_stroke()
	ok(r.get("ask", false), "표시가 있어도 묻기는 그대로")
	ok(tend.overlay.asking(), "묻기가 뜸")
	tend.overlay.ask_yes.pressed.emit()
	await frames(1)
	ok(Num.truthy(_Z().here.crane.get("away")), "이웃이 비킴")
	eq(tend.marks.here_keys, [], "비키면 표시도 사라짐")
	_done()
	return true


func test_가꾸는_화면을_열면_새로_적은_이웃이_보임() -> bool:
	await _boot()
	var ks := _paddies()
	game.set_mode(Game.MODE_WALK)
	await frames(1)
	_Z().here.clear()
	_Z().here["crane"] = {"cell": ks[0]}
	game.state.rec["crane"] = 1
	game.set_mode(Game.MODE_TEND)
	await frames(1)
	eq(tend.marks.here_keys, [ks[0]], "화면을 바꾸면 다시 깖")
	_done()
	return true
