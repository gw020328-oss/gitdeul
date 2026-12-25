class_name ActorAnim
extends RefCounted
## 이웃 모형 하나의 몸짓 섞기. 모형의 AnimationPlayer 위에 AnimationTree 하나를 얹음(설계 8장).
## 몸짓 토막 이름은 G5 의 약속: idle, feed, alert, move, rest, fly. 모형에 없는 이름은 가까운 것으로 대신함.
## 이름이 바뀔 때 0.25초에 걸쳐 섞고, 빠르기(걷는 빠르기에 맞춘 move 의 속도)는 TimeScale 한 마디로 곱함.

const XFADE := 0.25
const FALLBACK := {"rest": "idle", "fly": "move", "feed": "idle", "alert": "idle", "move": "idle", "idle": "idle", "cling": "idle", "cling_alert": "alert", "glide": "move"}

var tree: AnimationTree
var playback: AnimationNodeStateMachinePlayback
var names: PackedStringArray
var current := ""  # 지금 부르는 몸짓(모형에 없으면 대신 쓰는 것이 아니라 부른 이름)
var clip := ""  # 실제로 도는 토막
var _offset := 0.0  # 이 마리의 어긋난 때(초)
var _held_clip := ""  # 멈출 때 돌던 토막과 그 자리(초)
var _held_at := 0.0


## 모형 장면(루트 아래 AnimationPlayer)에 붙임. 몸짓이 없는 모형이면 null
static func attach(model_root: Node, start_offset: float = 0.0) -> ActorAnim:
	var ap := model_root.find_child("AnimationPlayer", true, false) as AnimationPlayer
	if ap == null:
		return null
	var list := ap.get_animation_list()
	if list.is_empty():
		return null
	var an := ActorAnim.new()
	an.names = list
	var sm := AnimationNodeStateMachine.new()
	var k := 0
	for n in list:
		var node := AnimationNodeAnimation.new()
		node.animation = n
		sm.add_node(n, node, Vector2(160.0 * (k % 3), 100.0 * floorf(k / 3.0)))
		k += 1
	for a in list:
		for b in list:
			if a != b:
				var tr := AnimationNodeStateMachineTransition.new()
				tr.xfade_time = XFADE
				sm.add_transition(a, b, tr)
	var bt := AnimationNodeBlendTree.new()
	bt.add_node("sm", sm, Vector2(0, 0))
	bt.add_node("ts", AnimationNodeTimeScale.new(), Vector2(260, 0))
	bt.connect_node("ts", 0, "sm")
	bt.connect_node("output", 0, "ts")
	var t := AnimationTree.new()
	t.name = "ActorTree"
	t.tree_root = bt
	t.anim_player = NodePath("../" + String(ap.name))
	model_root.add_child(t)
	t.active = true
	an.tree = t
	an.playback = t.get("parameters/sm/playback")
	an.clip = "idle" if list.has("idle") else list[0]
	an.playback.start(an.clip)
	an.current = "idle"
	an._offset = start_offset
	t.set("parameters/ts/scale", 1.0)
	if start_offset > 0.0:
		t.advance(start_offset)  # 같은 종이 한꺼번에 같은 몸짓을 하지 않게
	return an


## 몸짓을 부름. speed 는 그 토막을 돌리는 빠르기의 배율
func play(mode: String, speed: float = 1.0) -> void:
	if tree == null:
		return
	if mode != current:
		current = mode
		var want := mode if names.has(mode) else String(FALLBACK.get(mode, "idle"))
		if not names.has(want):
			want = names[0]
		if want != clip:
			clip = want
			playback.travel(want)
	tree.set("parameters/ts/scale", speed)


## 멀거나 안 보이는 이웃은 몸짓을 멈춰 셈을 줄임.
## 나무를 껐다 켜면 상태 기계가 Start 로 돌아가 다음 몸짓을 부를 때까지 굳어 있음(오프닝의 기러기가 날개를 접은 채 내려온 까닭).
## 그래서 다시 켤 때 지금 토막을 이어 돌림. 멈춘 동안 토막이 바뀌었으면 이 마리의 어긋난 때에서 시작함(무리가 한꺼번에 퍼덕이지 않게)
func set_active(on: bool) -> void:
	if tree == null or tree.active == on:
		return
	if not on:
		_held_clip = clip
		_held_at = playback.get_current_play_position()
		tree.active = false
		return
	tree.active = true
	_start_at(_held_at if _held_clip == clip else _offset)


## 섞지 않고 바로 그 몸짓의 at 초로(무리의 때를 어긋나게 할 때)
func jump(mode: String, at: float) -> void:
	play(mode)
	_start_at(at)


func _start_at(at: float) -> void:
	playback.start(clip)
	tree.advance(0.0)  # start 뒤 첫 advance 는 흘린 시간을 버리고 0초에 섬. 한 번 비워 두고 다시 흘림
	tree.advance(at)


## 지금 상태 기계가 있는 토막(시험이 봄)
func node_now() -> String:
	return String(playback.get_current_node()) if playback != null else ""
