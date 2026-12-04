extends TestCase
## 손가락과 마우스를 따로 받는 약속. 손가락 하나가 닿으면 고도는 UI 단추를 위해 흉내 낸 마우스 사건도 냄.
## 그 사건은 device가 InputEvent.DEVICE_ID_EMULATION(-1)이라, 3D 몸짓 읽개(input/, G3)는 이것을 버리고
## 손가락은 InputEventScreenTouch/Drag로, 마우스는 device가 -1이 아닌 InputEventMouse로만 받음.


class Catcher extends Node:
	var seen: Array = []
	func _input(e: InputEvent) -> void:
		seen.append(e)


func test_손가락은_흉내_마우스를_함께_냄() -> bool:
	var c := add_node(Catcher.new()) as Catcher
	var t := InputEventScreenTouch.new()
	t.index = 0
	t.position = Vector2(400, 300)
	t.pressed = true
	Input.parse_input_event(t)
	await frames(2)
	var touch := c.seen.filter(func(e): return e is InputEventScreenTouch)
	var mouse := c.seen.filter(func(e): return e is InputEventMouseButton)
	eq(touch.size(), 1, "손가락 사건 하나")
	eq(mouse.size(), 1, "흉내 낸 마우스 사건 하나")
	if mouse.size() == 1:
		eq(mouse[0].device, InputEvent.DEVICE_ID_EMULATION, "흉내 낸 사건의 device")
	var up := t.duplicate() as InputEventScreenTouch
	up.pressed = false
	Input.parse_input_event(up)
	await frames(2)
	return true


func test_마지막_입력의_갈래() -> bool:
	var game := tree.root.get_node("Game")
	var bus := tree.root.get_node("Bus")
	var before: String = game.input_kind
	game._set_input_kind("pc")
	var got := []
	var on_kind := func(k): got.append(k)
	bus.input_kind.connect(on_kind)
	var t := InputEventScreenTouch.new()
	t.position = Vector2(100, 100)
	t.pressed = true
	Input.parse_input_event(t)
	await frames(2)
	eq(game.input_kind, "touch", "손가락이 닿으면 touch")
	var up := t.duplicate() as InputEventScreenTouch
	up.pressed = false
	Input.parse_input_event(up)
	await frames(2)
	eq(game.input_kind, "touch", "손가락이 낸 흉내 마우스로는 바뀌지 않음")
	var k := InputEventKey.new()
	k.physical_keycode = KEY_W
	k.pressed = true
	Input.parse_input_event(k)
	await frames(2)
	eq(game.input_kind, "pc", "키를 누르면 pc")
	var ku := k.duplicate() as InputEventKey
	ku.pressed = false
	Input.parse_input_event(ku)
	await frames(1)
	bus.input_kind.disconnect(on_kind)
	eq(got, ["touch", "pc"], "Bus.input_kind가 바뀔 때마다 감")
	game._set_input_kind(before)
	return true


func test_손가락_흉내_스위치() -> bool:
	var game := tree.root.get_node("Game")
	game.set_touch_emulation(true)
	ok(Input.emulate_touch_from_mouse, "켜짐")
	eq(game.input_kind, "touch", "켜면 touch")
	var m := InputEventMouseMotion.new()
	m.position = Vector2(10, 10)
	eq(game.input_kind_of(m), "", "켜진 동안 마우스는 PC로 치지 않음")
	game.set_touch_emulation(false)
	ok(not Input.emulate_touch_from_mouse, "꺼짐")
	eq(game.input_kind_of(m), "pc", "끄면 마우스는 pc")
	return true
