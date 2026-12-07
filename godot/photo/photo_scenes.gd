class_name PhotoScenes
extends RefCounted
## 종마다 들름, 머묾, 깃듦의 장면 칸(웹 판 photo.js 의 PH.scenes, byMove).
## 장면표(data/config.json 의 photo.scenes)에 있는 종은 그것을, 없는 종은 움직임의 갈래로 정함.
## 갈래는 웹 판 표(ActorCfg.MOVE, KIND_MOVE)를 그대로 씀. 고도에서 구역마다 새로 둔 움직임(ZONE_MOVE)이 아니라서 웹 판 장면과 같음.

const NAME := {"scan": "고개 들기", "feed": "먹이 찾기", "stroll": "느긋하게 걷기", "rest": "쉬기", "any": "모습", "perch": "앉아 있기"}


## 종의 장면 셋: [{stage: 1~3, t, name, n?, k?}]
static func of(sp_id: String) -> Array:
	var table: Dictionary = PhotoCfg.raw().get("scenes", {})
	var list: Array = []
	if table.has(sp_id):
		list = table[sp_id]
	else:
		list = _by_move(sp_id)
	var out: Array = []
	for i in list.size():
		var d: Dictionary = (list[i] as Dictionary).duplicate()
		d["stage"] = i + 1
		out.append(d)
	return out


## 장면 하나. slot 은 1~3. 없으면 {}
static func scene(sp_id: String, slot: int) -> Dictionary:
	var list := of(sp_id)
	return list[slot - 1] if slot >= 1 and slot <= list.size() else {}


## 장면 이름(사진첩 칸의 글). slot 0(장면 없는 사진)은 "그 밖".
## slot 은 정수이거나 정수로 읽히는 글("3")이어도 됨(집의 벽 G13 이 글로 넘김). 읽을 수 없으면 ""
static func name_of(sp_id: String, slot: Variant) -> String:
	if slot is String and not (slot as String).is_valid_int():
		return ""
	var n := int(slot)
	if n <= 0:
		return "그 밖"
	return String(scene(sp_id, n).get("name", ""))


static func _by_move(sp_id: String) -> Array:
	var kind := "bird"
	if Game.content != null and Game.content.sp.has(sp_id):
		kind = String(Game.content.sp[sp_id].kind)
	var mv := String(ActorCfg.MOVE.get(sp_id, ActorCfg.KIND_MOVE.get(kind, "ground")))
	var n: Array = ActorCfg.COUNT.get(sp_id, ActorCfg.COUNT.get(kind, [1, 1, 2]))
	if kind == "plant":
		return [{"t": "grow", "k": 1, "name": "싹"}, {"t": "grow", "k": 2, "name": "자람"}, {"t": "grow", "k": 3, "name": "군락"}]
	if mv == "swim":
		return [{"t": "any", "name": "헤엄"}, {"t": "group", "n": n[1], "name": "떼"}, {"t": "group", "n": n[2], "name": "큰 떼"}]
	if mv == "perch" or mv == "lounger":
		return [{"t": "any", "name": NAME.perch if mv == "perch" else NAME.any}, {"t": "rest", "name": "쉬기"}, _grp(n, 2, "함께" if int(n[2]) == 2 else "가족")]
	if mv == "floater":
		return [{"t": "scan", "name": NAME.scan}, {"t": "feed", "name": NAME.feed}, _grp(n, 2)]
	if mv == "walker":
		return [{"t": "scan", "name": NAME.scan}, {"t": "stroll", "name": NAME.stroll}, _grp(n, 2)]
	return [{"t": "scan", "name": NAME.scan}, {"t": "rest", "name": "쉬기"}, _grp(n, 2)]


## 한 화면에 n 마리 이상이면 무리 장면, 아니면 쉬기
static func _grp(n: Array, k: int, nm: String = "") -> Dictionary:
	if int(n[k]) >= 2:
		return {"t": "group", "n": n[k], "name": nm if nm != "" else ("함께" if int(n[k]) == 2 else "무리")}
	return {"t": "rest", "name": "쉬기"}
