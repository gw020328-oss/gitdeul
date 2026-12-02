class_name WalkWatch
extends RefCounted
## 바라보기와 줍기. 웹 판 walk.js 의 WK.interact.
##
## 바라보기: 가만히 0.4초 넘게 서서 이웃을 화면 가운데 가까이 두면 3.5초 뒤 도감에 적힘(Game.sim.record).
##   거리는 2.8 땅 단위(7.56m). 떠 있는 새와 떠서 사냥하는 새는 1.25배. 쌍안경을 들면 3.5배(시야가 좁아 더 가운데에),
##   탐조대 안이면 3배. 적을 수 없는 이웃(오늘 이미 적음, 다음 단계가 아직)을 3초 바라보면 "조용히 지켜봤어요"(Game.sim.watched).
## 줍기: 흔적과 폐비닐에 0.45 땅 단위(1.2m)까지 다가가면 주움. 손가락이면 눌러서도 주움(pick_at).
##
## 이웃은 그룹 "actors" 의 노드. 바라는 꼴(G6): sp, move, state, gone, intruder, guest 와 global_position. modes/walk/README.md

const ACTOR_GROUP := "actors"

var cfg: WalkCfg
var obs := 0.0  # 바라보기의 진행 0~1
var obs_sp := ""
var look_t := {}  # 적을 수 없는 이웃을 바라본 시간


func _init(c: WalkCfg) -> void:
	cfg = c


func reset() -> void:
	obs = 0.0
	obs_sp = ""
	look_t = {}


## 이웃 노드의 정보(미터). 없는 값은 비움
static func info(a: Node) -> Dictionary:
	var p: Vector3 = a.global_position if a is Node3D else Vector3.ZERO
	return {
		"x": p.x, "z": p.z, "sp": String(a.get("sp")) if a.get("sp") != null else "",
		"move": String(a.get("move")) if a.get("move") != null else "",
		"state": String(a.get("state")) if a.get("state") != null else "",
		"gone": bool(a.get("gone")) if a.get("gone") != null else false,
		"intruder": bool(a.get("intruder")) if a.get("intruder") != null else false,
		"guest": bool(a.get("guest")) if a.get("guest") != null else false,
	}


## 한 장면. pos 사람 자리, yaw 바라보는 쪽, still 가만히 선 시간, binoc 쌍안경(0~1), hide 탐조대 안.
## 바뀌었으면 참(Bus.obs 를 보냄)
func step(dt: float, list: Array, pos: Vector2, yaw: float, still: float, binoc: float, hide: bool, zone_id: String) -> bool:
	var sim = Game.sim
	var before := obs
	var before_sp := obs_sp
	var tgt := ""
	var any := ""
	if still > WalkCfg.STILL_WATCH:
		var f := Vector2(-sin(yaw), -cos(yaw))
		var bin := binoc > 0.8
		var far := maxf(cfg.binoc_range if bin else 1.0, cfg.hide_range if hide else 1.0)
		var cone := WalkCfg.CONE_BINOC if bin else WalkCfg.CONE
		var bd := 1e9
		for a: Dictionary in list:
			if a.gone or a.intruder or a.guest or a.state == "away" or a.state == "fly" or a.sp == "":
				continue
			var d := Vector2(a.x, a.z) - pos
			var l := d.length()
			var range_m := cfg.watch_range * (WalkCfg.FLOAT_RANGE if a.move == "floater" or a.move == "hover" else 1.0) * far
			if l < range_m and l < bd and d.dot(f) / maxf(l, 1e-6) > cone:
				bd = l
				any = a.sp
				tgt = a.sp if sim != null and sim.can_record(zone_id, a.sp) else ""
	if tgt != "":
		if obs_sp != tgt:
			obs_sp = tgt
			obs = 0.0
		obs += dt / cfg.watch_time
		if obs >= 1.0:
			obs = 0.0
			obs_sp = ""
			sim.record(tgt)
	else:
		obs = maxf(0.0, obs - dt * 0.8)
		if obs == 0.0:
			obs_sp = ""
		if any != "" and sim != null and not Num.truthy(Game.state.get("today", {}).get("watched", {}).get(any)):
			look_t[any] = float(look_t.get(any, 0.0)) + dt
			if look_t[any] > 3.0:
				look_t[any] = 0.0
				if sim.watched(any):
					var nm: String = Game.content.sp[any].name if Game.content != null and Game.content.sp.has(any) else any
					Bus.toast.emit("조용히 지켜봤어요", Text.josa(nm, "이/가") + " 조금 더 편안해해요.", 0)
	return before != obs or before_sp != obs_sp


## 다가가서 줍기. 주운 것이 있으면 참
func pick_near(pos: Vector2, zone_id: String, reach: float = -1.0) -> bool:
	var r := cfg.pick if reach < 0.0 else reach
	var Z = _zone_state(zone_id)
	if Z == null or Game.sim == null:
		return false
	var got := false
	var trash: Array = Z.get("trash", [])
	for i in trash.size():
		var t: Dictionary = trash[i]
		if not Num.truthy(t.get("got")) and (Vector2(float(t.x), float(t.z)) * Terrain.U).distance_to(pos) < r:
			if Game.sim.pick_trash(zone_id, i):
				got = true
				var inc = Game.cfg.get("income", {}).get("trash", 1)
				Bus.toast.emit("폐비닐을 주웠어요 · 돈 +" + Num.js_str(float(inc)), "들판이 깨끗해졌어요. 와 있는 이웃이 조금 더 편안해해요.", 0)
	var traces: Array = Z.get("traces", [])
	for i in traces.size():
		var t: Dictionary = traces[i]
		if not Num.truthy(t.get("found")) and (Vector2(float(t.x), float(t.z)) * Terrain.U).distance_to(pos) < r:
			if Game.sim.find_trace(zone_id, i) != null:
				got = true
	return got


## 손가락으로 누른 땅의 자리(hit) 가까이에 흔적이나 폐비닐이 있고 사람이 reach 안에 있으면 주움
func pick_at(hit: Vector2, pos: Vector2, zone_id: String, reach: float) -> bool:
	var Z = _zone_state(zone_id)
	if Z == null:
		return false
	var near_hit := false
	for arr_name in ["trash", "traces"]:
		for t: Dictionary in Z.get(arr_name, []):
			if Num.truthy(t.get("got")) or Num.truthy(t.get("found")):
				continue
			var p := Vector2(float(t.x), float(t.z)) * Terrain.U
			if p.distance_to(hit) < 0.9 and p.distance_to(pos) < reach:
				near_hit = true
	if not near_hit:
		return false
	return pick_near(hit, zone_id, 0.9)


func _zone_state(zone_id: String):
	var zs = Game.state.get("z", {})
	return zs.get(zone_id) if zs is Dictionary else null
