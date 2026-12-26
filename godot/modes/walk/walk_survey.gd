class_name WalkSurvey
extends RefCounted
## 흔적 살피기와 조사함에 내기(GD-46, 1.1). 걷는 화면(walk.gd)이 장면마다 step 을 부름.
## 살피기: 다가가기만 해서는 찾아지지 않음. 손이 닿는 거리(config survey.reach, 3m) 안의 흔적을
##   PC 는 G(입력 survey), 폰은 흔적(돋보기)을 누르거나 돋보기 단추(ui/hud/survey_hud.gd)로 살핌. 멀리 있는 흔적을 누르면 걸어가서 살핌.
##   살피는 동안(config survey.time, 1.5초) 주인공이 앉는 몸짓을 하고(walk.gd 의 sit_k) 땅의 고리가 참(TraceMarks.set_fill).
##   걷거나 멀어지면 그만둠. 다 차면 규칙의 sim.find_trace 를 그대로 부르고, 찾았으면 수첩에 적음(Survey.add)
## 내기: 탐조대(world.hide_at 이 잡는 자리)에 들어서고 안 낸 기록이 있으면 조사함 단추(화면)나 G 로 냄(Survey.submit)
## 폐비닐은 그대로 다가가면 주움(walk_watch.gd)

## 다 살폈음. out 은 sim.find_trace 의 답, note 는 수첩에 적은 기록
signal done(i: int, out: Dictionary, note: Dictionary)
## 냈음. res 는 Survey.submit 의 답
signal submitted(res: Dictionary)

## 흔적의 돋보기를 손가락으로 누를 때 화면에서 닿는 반지름(화면 높이의 비)
const TAP_R := 0.075
## 누를 수 있는 흔적의 거리(m). 이보다 멀면 화면에 돋보기가 없으니 받지 않음
const TAP_FAR := 15.0

var walk  # WalkMode
var reach := 3.0
var time := 1.5
## 손이 닿는(reach 안) 가장 가까운 안 찾은 흔적의 번호. 없으면 -1
var near_i := -1
## 살피는 중인 흔적. 없으면 -1
var act_i := -1
## 살핀 정도 0~1
var k := 0.0
## 걸어가서 살필 흔적. 없으면 -1
var goal_i := -1


func _init(w) -> void:
	walk = w
	var c := Survey.cfg()
	reach = float(c.get("reach", 3.0))
	time = maxf(0.05, float(c.get("time", 1.5)))


func reset() -> void:
	cancel()
	near_i = -1


func surveying() -> bool:
	return act_i >= 0


func _traces() -> Array:
	var zs = Game.state.get("z", {})
	var Z = zs.get(walk.zone_id) if zs is Dictionary else null
	return Z.get("traces", []) if Z is Dictionary else []


static func trace_xz(t: Dictionary) -> Vector2:
	return Vector2(float(t.get("x", 0.0)), float(t.get("z", 0.0))) * Terrain.U


func _open(i: int) -> bool:
	var tr := _traces()
	return i >= 0 and i < tr.size() and not Num.truthy(tr[i].get("found"))


## 자리 pos 에서 r 안의 가장 가까운 안 찾은 흔적. 없으면 -1
func nearest(pos: Vector2, r: float) -> int:
	var best := -1
	var bd := r
	var tr := _traces()
	for i in tr.size():
		if Num.truthy(tr[i].get("found")):
			continue
		var d := trace_xz(tr[i]).distance_to(pos)
		if d < bd:
			bd = d
			best = i
	return best


## 흔적 i 를 살피기 시작함. 손이 닿지 않거나 이미 찾았으면 거짓
func start(i: int) -> bool:
	if not _open(i) or trace_xz(_traces()[i]).distance_to(walk.pos) > reach:
		return false
	if act_i == i:
		return true
	cancel()
	walk.stop_route()
	walk.set_sit(false)
	walk.set_binoc(false)
	walk.set_cam(false)
	act_i = i
	k = 0.0
	return true


func cancel() -> void:
	if act_i >= 0:
		_fill(act_i, 0.0)
	act_i = -1
	k = 0.0
	goal_i = -1


## PC 의 G: 가까운 흔적을 살피고, 없으면 탐조대에서 냄
func key() -> void:
	if surveying():
		return
	if near_i >= 0 and start(near_i):
		return
	submit()


## 손가락으로 화면을 누름: 흔적(모형이나 그 위 돋보기) 가까이를 눌렀으면 살핌. 멀면 걸어가서 살핌. 받았으면 참
func tap(screen: Vector2) -> bool:
	var cam: Camera3D = walk.cam
	var i := -1
	if cam != null and cam.is_inside_tree():
		var vh: float = walk.get_viewport().get_visible_rect().size.y
		var bd := TAP_R * vh
		var tm = _marks()
		var tr := _traces()
		for j in tr.size():
			if Num.truthy(tr[j].get("found")):
				continue
			var p := trace_xz(tr[j])
			if p.distance_to(walk.pos) > TAP_FAR:
				continue
			var top: Vector3 = tm.top_of(j) if tm != null else Vector3.INF
			for q in [top, Vector3(p.x, walk.body.ground(p.x, p.y), p.y)]:
				if q == Vector3.INF or cam.is_position_behind(q):
					continue
				var d := cam.unproject_position(q).distance_to(screen)
				if d < bd:
					bd = d
					i = j
	if i < 0:
		var hit: Vector2 = walk.ground_hit(screen)
		if hit.x != INF:
			var j := nearest(hit, 0.9)
			if j >= 0 and trace_xz(_traces()[j]).distance_to(walk.pos) <= TAP_FAR:
				i = j
	if i < 0:
		return false
	if start(i):
		return true
	# 손이 닿지 않음: 걸어가서 살핌
	if walk.walk_to(trace_xz(_traces()[i]), false):
		goal_i = i
		return true
	return false


## 탐조대에서 냄. 낸 것이 있으면 Survey.submit 의 답, 아니면 빈 사전
func submit() -> Dictionary:
	if not Survey.can_submit_at(Game.state, str(walk.hide)):
		return {}
	var res := Survey.submit(Game.state)
	if Game.store != null:
		Game.store.save()
	Bus.ui.emit()
	submitted.emit(res)
	Bus.footprint.emit(res.step)
	return res


## 지금 낼 수 있는가(탐조대 안이고 안 낸 기록이 있음)
func can_submit() -> bool:
	return Survey.can_submit_at(Game.state, str(walk.hide))


func step(dt: float, act: bool) -> void:
	near_i = nearest(walk.pos, reach) if act else -1
	if goal_i >= 0:
		if not _open(goal_i) or not act:
			goal_i = -1
		elif trace_xz(_traces()[goal_i]).distance_to(walk.pos) <= reach * 0.5 or not walk.routing():
			var g := goal_i
			goal_i = -1
			if trace_xz(_traces()[g]).distance_to(walk.pos) <= reach:
				start(g)
				return  # 이 장면은 걸어온 장면이라(moving) 다음 장면부터 셈
	if act_i < 0:
		return
	if not act or bool(walk.moving) or not _open(act_i) or trace_xz(_traces()[act_i]).distance_to(walk.pos) > reach * 1.2:
		cancel()
		return
	k += dt / time
	_fill(act_i, k)
	_face(trace_xz(_traces()[act_i]), dt)
	if k < 1.0:
		return
	var i := act_i
	act_i = -1
	k = 0.0
	var zid: String = walk.zone_id
	var out = Game.sim.find_trace(zid, i) if Game.sim != null else null
	if out == null:
		_fill(i, 0.0)
		return
	var note := Survey.add(Game.state, out.trace, zid)
	if Game.store != null:
		Game.store.save()
	done.emit(i, out, note)


## 3인칭 모형이 흔적 쪽을 봄
func _face(p: Vector2, dt: float) -> void:
	var av = walk.third_rig.avatar if walk.third_rig != null else null
	if av == null:
		return
	var d: Vector2 = p - walk.pos
	if d.length() < 0.05:
		return
	var want := atan2(-d.x, -d.y)
	av.face += angle_difference(float(av.face), want) * minf(1.0, dt * 6.0)


func _marks():
	var w = walk.world
	return w.get("trace_marks") if w != null else null


func _fill(i: int, v: float) -> void:
	var tm = _marks()
	if tm != null and is_instance_valid(tm):
		tm.set_fill(i, v)
