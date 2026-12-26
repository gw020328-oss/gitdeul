class_name WalkWatch
extends RefCounted
## 바라보기와 줍기. 웹 판 walk.js 의 WK.interact.
##
## 바라보기: 가만히 0.4초 넘게 서서 이웃을 화면 가운데 가까이 두면 3.5초 뒤 도감에 적힘(Game.sim.record).
##   거리는 2.8 땅 단위(7.56m). 떠 있는 새와 떠서 사냥하는 새는 1.25배. 쌍안경을 들면 3.5배(시야가 좁아 더 가운데에),
##   탐조대 안이면 3배이고 2초(WalkCfg.HIDE_WATCH) 만에 적힘. 적을 수 없는 이웃(오늘 이미 적음, 다음 단계가 아직)을 3초 바라보면 "조용히 지켜봤어요"(Game.sim.watched).
## 고르는 규칙(12월 10일 회의, 겹친 이웃): 거리와 바라보는 폭 안의 이웃 가운데 화면 가운데에 가장 가까운(바라보는 쪽과 각이 가장 작은) 이웃.
##   둘이 TIE(4도) 안으로 겹쳐 보이면 나와 가까운 쪽. 예전에는 폭 안에서 가장 가까운 이웃이라 가운데의 이웃 대신 옆의 가까운 이웃이 잡혔음.
## 바라보는 대상(look_sp)은 적을 수 있든 없든 늘 정함. 걷는 띠(ui/hud/walk_bar.gd)가 이름 카드를, WalkHud 가 머리 위 표시를 그림.
##   look_mode: record(도감에 적을 수 있음, 진행 obs), watch(오늘 아직 안 지켜봄, 진행 look_k), done(오늘 적었거나 지켜봄), calm(적을 것이 없고 편안함도 가득 참. 고리 없음)
## 줍기: 폐비닐에 0.45 땅 단위(1.2m)까지 다가가면 주움. 손가락이면 눌러서도 주움(pick_at).
##   흔적은 다가가기만 해서는 찾아지지 않음(GD-46, 1.1). 살피기는 walk_survey.gd
##
## 이웃은 그룹 "actors" 의 노드. 바라는 꼴(G6): sp, move, state, gone, intruder, guest 와 global_position. modes/walk/README.md

const ACTOR_GROUP := "actors"
const TIE := 0.07  # 라디안(4도). 이보다 가까이 겹친 두 이웃은 나와 가까운 쪽
const WATCH_TIME := 3.0  # 적을 수 없는 이웃을 이만큼 바라보면 "조용히 지켜봤어요"
## 눈길이 막혔는지 보는 것(벽 뒤의 이웃이 바라봐지던 것, 12월 26일)
const SIGHT_STEP := 0.25  # 눈길을 찍어 보는 간격(m)
const SIGHT_EVERY := 0.25  # 같은 이웃의 눈길을 다시 보는 간격(초)
const SIGHT_THIN := 0.5  # 가로 세로가 모두 이보다 작은 상자(기둥, 다리)는 눈길을 가리지 않음
const SIGHT_ON := 0.4  # 이웃이 상자에서 이만큼 안이면 그 위에 올라앉은 것으로 봄(m). 그 상자는 눈길을 가리지 않음

var cfg: WalkCfg
var obs := 0.0  # 바라보기의 진행 0~1
var obs_sp := ""
var look_t := {}  # 적을 수 없는 이웃을 바라본 시간
var look_sp := ""  # 바라보는 대상(가운데에 가장 가까운 이웃). 없으면 ""
var look_node: Node = null  # 그 이웃의 노드(머리 위 표시)
var look_mode := ""  # record, watch, done, calm
var look_k := 0.0  # watch 의 진행 0~1
var _sight := {}  # 이웃 노드의 id -> [본 때(초), 보이는가]
var _clock := 0.0


func _init(c: WalkCfg) -> void:
	cfg = c


func reset() -> void:
	obs = 0.0
	obs_sp = ""
	look_t = {}
	look_sp = ""
	look_node = null
	look_mode = ""
	look_k = 0.0
	_sight = {}


## 눈(from)에서 이웃의 몸(to)까지 벽이나 지붕(탐조대, 정자, 나무 위 관찰대. WalkWalls.CAM_BOXES)이 가로막는가.
## 나무, 바위, 집, 기둥, 울타리는 치지 않음: 높이를 모르는 것까지 막으면 눈에 보이는데 바라봐지지 않는 일이 생김
## (바닷가에서 바위 위의 점박이물범이 그랬음). 이웃이 올라앉은 지붕도 치지 않음
static func blocked(body: WalkBody, from: Vector3, to: Vector3) -> bool:
	if body == null:
		return false
	var span := from.distance_to(to)
	var n := maxi(1, ceili(span / SIGHT_STEP))
	var mid := (from + to) * 0.5
	var boxes := []
	if body.walls != null:
		for b: Dictionary in body.walls.cam_boxes_near(mid.x, mid.z, span * 0.5 + 0.5):
			var sz: Vector3 = (b.box as AABB).size * float(b.k)
			if (sz.x > SIGHT_THIN or sz.z > SIGHT_THIN) and not WalkWalls.in_box(b, to, SIGHT_ON) and not WalkWalls.in_box(b, from, 0.0):
				boxes.append(b)
	for i in range(1, n):
		var q := from.lerp(to, float(i) / float(n))
		for b: Dictionary in boxes:
			if WalkWalls.in_box(b, q, 0.0):
				return true
	return false


## 이웃 하나가 눈에 보이는가(몸 가운데나 머리 가운데 하나라도). SIGHT_EVERY 초 동안은 앞에 본 것을 씀
func sees(a: Dictionary, sight: Dictionary) -> bool:
	var body = sight.get("body")
	if body == null or a.get("node") == null:
		return true
	var id: int = (a.node as Object).get_instance_id()
	var got: Array = _sight.get(id, [])
	if not got.is_empty() and _clock - float(got[0]) < SIGHT_EVERY:
		return bool(got[1])
	var top := maxf(float(a.get("top", 0.0)), 0.3)
	var eye := Vector3(float(sight.x), float(sight.eye_y), float(sight.z))
	var y := float(a.get("y", 0.0))
	var ok := not blocked(body, eye, Vector3(a.x, y + top * 0.5, a.z)) or not blocked(body, eye, Vector3(a.x, y + top * 0.95, a.z))
	_sight[id] = [_clock, ok]
	return ok


## 이웃 노드의 정보(미터). 없는 값은 비움
static func info(a: Node) -> Dictionary:
	var p: Vector3 = a.global_position if a is Node3D else Vector3.ZERO
	return {
		"x": p.x, "z": p.z, "y": p.y, "top": maxf(float(a.get("h")) if a.get("h") != null else 0.0, float(a.get("size")) if a.get("size") != null else 0.0),
		"sp": String(a.get("sp")) if a.get("sp") != null else "",
		"move": String(a.get("move")) if a.get("move") != null else "",
		"state": String(a.get("state")) if a.get("state") != null else "",
		"gone": bool(a.get("gone")) if a.get("gone") != null else false,
		"intruder": bool(a.get("intruder")) if a.get("intruder") != null else false,
		"guest": bool(a.get("guest")) if a.get("guest") != null else false,
		"node": a,
	}


## 이웃의 몸 가운데(바라보기 고리, 쌍안경을 들 때 화면 가운데로 삼는 자리)
static func body_mid(n: Node3D) -> Vector3:
	var top := maxf(float(n.get("h")) if n.get("h") != null else 0.0, float(n.get("size")) if n.get("size") != null else 0.0)
	return n.global_position + Vector3(0.0, maxf(top, 0.3) * 0.5, 0.0)


## 이웃의 발(물낯)에서 머리끝까지(m). 모르면 0. 큰고니의 size 는 물 위로 보이는 키보다 커서 h 를 먼저 씀
static func head_h(n: Node3D) -> float:
	var h := float(n.get("h")) if n.get("h") != null else 0.0
	return h if h > 0.0 or n.get("size") == null else float(n.get("size"))


## 바라보는 대상 고르기: 거리 안, 바라보는 폭 안의 이웃 가운데 가운데에 가장 가까운 이웃(겹치면 가까운 쪽). [정보 사전, 거리] 또는 [{}, 0]
## look 을 주면({pitch 올려다보는 각, eye_y 눈높이, half 세로 시야의 반. 라디안과 m) 위아래도 봄: 이웃의 몸이 화면 세로 안에 걸쳐야 함.
## 비우면 예전처럼 좌우와 거리만 봄(3인칭 중간 시점은 화면 가운데가 사람이라 비움)
## sight 를 주면({body 걷는 몸, x, z 사람 자리, eye_y 눈높이}) 벽이나 지붕 뒤의 이웃은 고르지 않음
func pick(list: Array, pos: Vector2, yaw: float, binoc: float, hide: bool, look: Dictionary = {}, sight: Dictionary = {}) -> Array:
	var f := Vector2(-sin(yaw), -cos(yaw))
	var bin := binoc > 0.8
	var far := maxf(cfg.binoc_range if bin else 1.0, cfg.hide_range if hide else 1.0)
	var cone := WalkCfg.CONE_BINOC if bin else WalkCfg.CONE
	var cands := []  # [각, 거리, 정보]
	var ba := INF
	for a: Dictionary in list:
		if a.gone or a.intruder or a.guest or a.state == "away" or a.state == "fly" or a.sp == "":
			continue
		var d := Vector2(a.x, a.z) - pos
		var l := d.length()
		var range_m := cfg.watch_range * (WalkCfg.FLOAT_RANGE if a.move == "floater" or a.move == "hover" else 1.0) * far
		var c := d.dot(f) / maxf(l, 1e-6)
		if l >= range_m or c <= cone:
			continue
		if not look.is_empty():
			var half_body := maxf(float(a.get("top", 0.0)), 0.3) * 0.5
			var elev := atan2(float(a.get("y", 0.0)) + half_body - float(look.eye_y), maxf(l, 0.01))
			if absf(elev - float(look.pitch)) > float(look.half) + atan2(half_body, maxf(l, 0.01)):
				continue
		var ang := acos(clampf(c, -1.0, 1.0))
		cands.append([ang, l, a])
		ba = minf(ba, ang)
	# 고른 이웃이 벽 뒤라 안 보이면 빼고 다시 고름(sight 에 body 가 있을 때만)
	while true:
		var best := {}
		var bd := INF
		var bi := -1
		for i in cands.size():
			var cd: Array = cands[i]
			if float(cd[0]) <= ba + TIE and float(cd[1]) < bd:
				bd = cd[1]
				best = cd[2]
				bi = i
		if best.is_empty() or not sight.has("body") or sees(best, sight):
			return [best, bd if not best.is_empty() else 0.0]
		cands.remove_at(bi)
		ba = INF
		for cd: Array in cands:
			ba = minf(ba, float(cd[0]))
	return [{}, 0.0]


## 한 장면. pos 사람 자리, yaw 바라보는 쪽, still 가만히 선 시간, binoc 쌍안경(0~1), hide 탐조대 안.
## 바뀌었으면 참(Bus.obs 를 보냄)
func step(dt: float, list: Array, pos: Vector2, yaw: float, still: float, binoc: float, hide: bool, zone_id: String, look: Dictionary = {}, sight: Dictionary = {}) -> bool:
	var sim = Game.sim
	var before := [obs, obs_sp, look_sp, look_mode, snappedf(look_k, 0.01)]
	var tgt := ""
	var any := ""
	_clock += dt
	var got := pick(list, pos, yaw, binoc, hide, look, sight)
	var a: Dictionary = got[0]
	look_sp = String(a.get("sp", ""))
	look_node = a.get("node") if not a.is_empty() else null
	var can := look_sp != "" and sim != null and sim.can_record(zone_id, look_sp)
	var seen_today := look_sp != "" and Num.truthy(Game.state.get("today", {}).get("watched", {}).get(look_sp))
	look_mode = "" if look_sp == "" else ("record" if can else ("done" if seen_today or sim == null else "watch"))
	# 편안함이 가득(100) 찬 이웃은 지켜봐도 더 오르지 않으므로 고리를 채우지 않음
	if look_mode == "watch" and float(Game.state.get("comfort", {}).get(look_sp, 0)) >= 100.0:
		look_mode = "calm"
	if still > WalkCfg.STILL_WATCH and look_sp != "":
		any = look_sp
		tgt = look_sp if can else ""
	if tgt != "":
		if obs_sp != tgt:
			obs_sp = tgt
			obs = 0.0
		obs += dt / (minf(WalkCfg.HIDE_WATCH, cfg.watch_time) if hide else cfg.watch_time)
		if obs >= 1.0:
			obs = 0.0
			obs_sp = ""
			sim.record(tgt)
			look_mode = "done"
	else:
		obs = maxf(0.0, obs - dt * 0.8)
		if obs == 0.0:
			obs_sp = ""
		if any != "" and look_mode == "watch":
			look_t[any] = float(look_t.get(any, 0.0)) + dt
			if look_t[any] > WATCH_TIME:
				look_t[any] = 0.0
				if sim.watched(any):
					look_mode = "done"
					var nm: String = Game.content.sp[any].name if Game.content != null and Game.content.sp.has(any) else any
					Bus.toast.emit("조용히 지켜봤어요", Text.josa(nm, "이/가") + " 조금 더 편안해해요.", 0)
	look_k = clampf(float(look_t.get(look_sp, 0.0)) / WATCH_TIME, 0.0, 1.0) if look_mode == "watch" else 0.0
	return before != [obs, obs_sp, look_sp, look_mode, snappedf(look_k, 0.01)]


## 이웃을 부르는 이름: 종 이름. 이웃에게 지은 이름이 생기면(G7) 여기서 "지은 이름(종 이름)"으로 붙임
static func display_name(sp_id: String) -> String:
	if Game.content == null or not Game.content.sp.has(sp_id):
		return sp_id
	return String(Game.content.sp[sp_id].name)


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
	return got


## 손가락으로 누른 땅의 자리(hit) 가까이에 폐비닐이 있고 사람이 reach 안에 있으면 주움
func pick_at(hit: Vector2, pos: Vector2, zone_id: String, reach: float) -> bool:
	var Z = _zone_state(zone_id)
	if Z == null:
		return false
	var near_hit := false
	for t: Dictionary in Z.get("trash", []):
		if Num.truthy(t.get("got")):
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
