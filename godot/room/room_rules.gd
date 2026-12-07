class_name RoomRules
extends RefCounted
## 집에서만 하는 일의 규칙(G13). 웹 판 room.js 의 규칙 몫을 노드 없이 옮김. 장면 없이 시험이 돎.
## - 벽에 사진 걸기: 하루 한 장(같은 날 다시 고르면 그날의 사진을 바꿈), 두 줄에 perRow 장씩 열 장, 다 차면 내릴 사진을 고름
## - 흔들의자로 쉬기: 다음 때까지 restSpeed(12)배로 시간이 흐름. 건너뛰지 않음
## - 문: 집 칸의 앞에서 문 쪽으로 door 만큼 나간 자리, doorR 안에서 집 쪽을 보면 들어갈 수 있음
## 저장은 Game.state.house.wall(칸마다 {id, sp, sc, st, y, d}). 사진 그림은 저장에 넣지 않음(user://photos)
## 돈, 편안함, 단계, 도감 기록은 건드리지 않음(웹 판과 같음)


## 벽의 칸 수(줄 둘 x 줄마다 perRow)
static func cap() -> int:
	return int(RoomCfg.house().perRow) * 2


static func per_row() -> int:
	return int(RoomCfg.house().perRow)


## 저장의 벽 배열(없으면 만듦). 빠진 칸은 null
static func wall(state: Dictionary) -> Array:
	if not state.has("house") or not (state.house is Dictionary) or not (state.house.get("wall") is Array):
		state["house"] = {"wall": []}
	return state.house.wall


## 오늘(그 해의 그 날)에 건 사진인가
static func is_today(state: Dictionary, rec: Variant) -> bool:
	return rec is Dictionary and int(rec.get("y", -1)) == int(state.get("year", 0)) and int(rec.get("d", -1)) == int(state.get("day", 0))


## 벽에 걸린 사진 수
static func count(state: Dictionary) -> int:
	var n := 0
	for r in wall(state):
		if r != null:
			n += 1
	return n


## 오늘 건 사진의 칸(없으면 -1)
static func today_slot(state: Dictionary) -> int:
	var w := wall(state)
	for i in w.size():
		if is_today(state, w[i]):
			return i
	return -1


## 칸을 정해 주지 않고 걸 때 들어갈 칸: 오늘 건 것이 있으면 그 자리(바꿈), 없으면 빈 첫 칸(끝), 가득 차면 -1(내릴 사진을 골라야 함)
static func free_slot(state: Dictionary) -> int:
	var t := today_slot(state)
	if t >= 0:
		return t
	var w := wall(state)
	if w.size() < cap():
		return w.size()
	return -1


## 가장 오래된 칸(내릴 사진으로 먼저 권함)
static func oldest(state: Dictionary) -> int:
	var w := wall(state)
	var best := -1
	var best_v := 0
	for i in w.size():
		var r = w[i]
		if r == null:
			continue
		var v := int(r.get("y", 0)) * 100 + int(r.get("d", 0))
		if best < 0 or v < best_v:
			best = i
			best_v = v
	return best


## 사진 하나를 건다. photo 는 {id, sp, sc, st}. slot 이 -1 이면 free_slot. 가득 차서 칸을 못 정하면 -1(걸지 않음), 걸었으면 그 칸
## 한 칸이 이미 있는 칸이면 바꿈. 저장은 부르는 쪽이 함(Game.store.save_now)
static func hang(state: Dictionary, photo: Dictionary, slot: int = -1) -> int:
	var w := wall(state)
	var s := slot if slot >= 0 else free_slot(state)
	if s < 0 or s >= cap():
		return -1
	while w.size() <= s:
		w.append(null)
	w[s] = {"id": photo.id, "sp": photo.sp, "sc": photo.get("sc", ""), "st": int(photo.get("st", 0)), "y": int(state.year), "d": int(state.day)}
	return s


## 벽의 칸 i 가 어느 줄(0 위, 1 아래)의 몇째인지
static func row_of(i: int) -> int:
	return 0 if i < per_row() else 1


static func col_of(i: int) -> int:
	return i % per_row()


## 칸 i 의 자리(방 안 m). 줄을 따라 실이 살짝 처짐. 웹 판 slotPos
static func slot_pos(i: int) -> Vector3:
	var n := per_row()
	var t := (float(col_of(i)) + 0.5) / float(n)
	var y: float = RoomCfg.PHOTO_Y[row_of(i)]
	var x := RoomCfg.photo_x0() + (RoomCfg.photo_x1() - RoomCfg.photo_x0()) * t
	return Vector3(x, y - 0.05 * sin(t * PI) - 0.022, RoomCfg.z0() + 0.022)


## 실에 걸린 사진의 기울기(칸마다 조금씩 다르게. 웹 판의 수)
static func slot_tilt(i: int) -> float:
	return float((i * 7919) % 11 - 5) * 0.012


# ---------------------------------------------------------------- 쉬기

## 지금 때의 다음 때(없으면 빈 사전: 밤이 깊음). 웹 판 nextPhase
static func next_phase(sim: Sim) -> Dictionary:
	var ph: Dictionary = sim.phase()
	var P: Array = sim.CFG.phases
	for i in P.size():
		if String(P[i].id) == String(ph.id):
			if i < P.size() - 1:
				return P[i + 1]
			return {}
	return {}


## 쉬는 빠르기(배)
static func rest_speed() -> float:
	return float(RoomCfg.house().restSpeed)


## 잠드는 장면의 길이(초)
static func sleep_scene_sec() -> float:
	return float(RoomCfg.house().sleepScene)


# ---------------------------------------------------------------- 문

## 들어갈 수 있는 집이 있는 구역인가(config.json house.zones). 지금은 겨울 들녘
static func has_house(zone_id: String) -> bool:
	return zone_id in RoomCfg.house().zones


## 그 구역의 집이 선 칸 열쇠(없으면 "")
static func house_key(state: Dictionary) -> String:
	var z := String(state.get("zone", ""))
	if not has_house(z) or not state.get("z", {}).has(z):
		return ""
	var tiles: Dictionary = state.z[z].tiles
	var keys: Array = tiles.keys()
	keys.sort()
	for k in keys:
		if String(tiles[k]) == "house":
			return String(k)
	return ""


## 문 앞에 서는 자리(m). {"x","z","hx","hz","yaw"}: 집 가운데 hx,hz 에서 문 쪽으로 door 만큼. yaw 는 문을 바라보는 시선(고도의 걷는 화면 yaw). 집이 없으면 빈 사전
static func door_spot(state: Dictionary) -> Dictionary:
	var k := house_key(state)
	if k == "":
		return {}
	var c := WorldHex.center_k(k) * Terrain.U
	var d := float(RoomCfg.house().door) * Terrain.U
	var a := RoomCfg.HOUSE_FACE
	var spot := Vector2(c.x + sin(a) * d, c.y + cos(a) * d)
	# 문 앞에서 집을 보는 시선: 걷는 화면의 앞은 (-sin yaw, -cos yaw)이므로 집 쪽 = spot -> c
	var to_house := c - spot
	return {"x": spot.x, "z": spot.y, "hx": c.x, "hz": c.y, "yaw": atan2(-to_house.x, -to_house.y)}


## 문 앞에 서서 집 쪽을 보고 있는가(웹 판 nearDoor 의 자리 셈). pos 는 걷는 화면의 자리(m), yaw 는 시선
static func near_door(state: Dictionary, pos: Vector2, yaw: float) -> bool:
	var d := door_spot(state)
	if d.is_empty():
		return false
	var r := float(RoomCfg.house().doorR) * Terrain.U
	if pos.distance_to(Vector2(d.x, d.z)) > r:
		return false
	var f := Vector2(-sin(yaw), -cos(yaw))
	var h := Vector2(d.hx - pos.x, d.hz - pos.y)
	var l := maxf(h.length(), 1e-6)
	return f.dot(h) / l > 0.25
