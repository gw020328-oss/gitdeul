extends RefCounted
## 장면 차림(tools/shots/sets.json 의 stream_rest_*): 봄 냇가의 둔치, 깊은 물, 물가 숲, 논밭 칸에 쉴 자리를 놓음.
## 3차 회의(나영) "쉴 자리를 놓아도 아무 표시가 없음"의 앞뒤를 견줄 때 씀.

const CELLS := ["1,0", "0,0", "0,-1", "2,-1", "-1,1"]


func shot_setup(_main: Node, _scene: Dictionary) -> void:
	var keys := PackedStringArray()
	Game.state.money = maxf(float(Game.state.money), 200.0)
	for k in CELLS:
		if Game.state.z.stream.items.get(k, {}).get("rest", false):
			continue  # 한 번에 여러 장면을 찍을 때 앞 장면이 이미 놓음(다시 누르면 거둠)
		var r: Dictionary = Game.sim.apply("stream", k, {"t": "item", "id": "rest"})
		if r.get("ok", false):
			keys.append(k)
	Bus.land.emit("stream", keys, false)
